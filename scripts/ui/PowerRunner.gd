class_name PowerRunner
extends RefCounted
## Plays back a Power Plant run. Each INPUT-strip row is one moment: the
## switches take their positions, charge flows along the wires (faster where
## more current flows), the bulbs light up, and the bulbs' state drops into
## that moment's GOAL slot. Same interface the Stage uses for Runner.

const START := 0.4
const STEP := 1.5 ## seconds per moment
const LAND_AT := 0.95 ## into a moment, when its result lands

var stage # Stage
var res: Dictionary
var insts: Array = [] # unused: no beads travel in a circuit
var states: Array = []
var hot := {}
var landed := {}
var t := 0.0
var speed := 1.0
var end_t := 0.0
var finished := false

var _moment := -1
var _landed_n := 0
var _wires := {}


func _init(s, r: Dictionary) -> void:
	stage = s
	res = r
	var n: int = (r["moments"] as Array).size()
	end_t = START + n * STEP + 0.3
	for i in stage.graph.wires.size():
		var pts: PackedVector2Array = stage.wire_pts(i)
		var cum := PackedFloat32Array([0.0])
		for k in range(1, pts.size()):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		_wires[i] = {"pts": pts, "cum": cum, "len": cum[cum.size() - 1]}


func update(dt: float) -> void:
	t += dt * speed
	var moments: Array = res["moments"]
	var k := int(floor((t - START) / STEP))
	if k >= 0 and k < moments.size() and k != _moment:
		_moment = k
		var m: Dictionary = moments[k]
		stage.show_power(m)
		# a relay that changes over is heard: armature, then contact
		var was: Dictionary = moments[k - 1].get("closed", {}) if k > 0 else {}
		var now: Dictionary = m.get("closed", {})
		var relay_moved := false
		for id in now:
			if stage.graph.blocks.has(id) and stage.graph.blocks[id]["type"] == "relay" and now[id] != was.get(id, now[id] if k == 0 else not now[id]):
				relay_moved = true
		# switches: a higher tick when one turns on, a lower tock when they
		# only turn off (before the first step every switch counts as off)
		var turned_on := false
		var turned_off := false
		var switches := 0
		for id in now:
			if stage.graph.blocks.has(id) and stage.graph.blocks[id]["type"] == "switch":
				switches += 1
				var before: bool = was.get(id, false)
				turned_on = turned_on or (now[id] and not before)
				turned_off = turned_off or (before and not now[id])
		if turned_on or (switches == 0 and k == 0):
			Sfx.play("tick", 1.0, -3.0)
		elif turned_off:
			Sfx.play("tock", 1.0, -3.0)
		if relay_moved:
			Sfx.play("relay", 0.9, -5.0)
		if m["short"]:
			Sfx.play("error")
			Sfx.play("spill", 1.4, -2.0)
			stage.burst(stage.src_port(), Art.BAD, 50)
			stage.burst(stage.goal_port(), Art.BAD, 50)
			stage.burst(stage.src_port(), Color.WHITE, 30)
			stage.burst(stage.goal_port(), Art.BEADS["on"], 30)
			stage.shake(14.0)
		elif (m["bright"] as Dictionary).values().has("lit") or (m["bright"] as Dictionary).values().has("dim"):
			Sfx.play("plug", 1.4, -6.0)
	while _landed_n < moments.size() and t >= START + _landed_n * STEP + LAND_AT:
		_land(_landed_n)
		_landed_n += 1
	if t >= end_t:
		finished = true


func source_left(slot: int) -> bool:
	return t >= START + slot * STEP


func _land(k: int) -> void:
	var ok: bool = k < (res["slots"] as Array).size() and res["slots"][k]
	var bead: Bead = res["output"][k]
	landed[k] = {"bead": bead, "ok": ok, "t": t}
	var pos: Vector2 = stage.goal_slot_pos(k)
	if ok:
		Sfx.play_landing(k)
		stage.burst(pos, Art.BEADS["on"], 12)
		stage.ring(pos, Art.GOOD)
	else:
		Sfx.play("wrong")
		stage.ring(pos, Art.BAD)
		stage.shake(5.0)


## Charge flowing along the wires: dots that move faster with more current.
func draw_overlay(ci: CanvasItem) -> void:
	if _moment < 0:
		return
	var m: Dictionary = res["moments"][_moment]
	if m["short"]:
		return
	var amps_of: Array = m["wire_i"]
	for i in _wires:
		if i >= amps_of.size():
			continue
		var amps: float = amps_of[i]
		if amps < 0.05:
			continue
		var w: Dictionary = _wires[i]
		var length: float = w["len"]
		var spacing := 22.0
		var offset := fmod(t * (50.0 + amps * 140.0), spacing)
		var d := offset
		while d < length:
			var p := _at(w, d)
			ci.draw_circle(p, 3.2, Color(Art.BEADS["on"], 0.9), true, -1.0, true)
			d += spacing


func _at(w: Dictionary, dist: float) -> Vector2:
	var cum: PackedFloat32Array = w["cum"]
	var pts: PackedVector2Array = w["pts"]
	var j := cum.bsearch(dist)
	if j <= 0:
		return pts[0]
	if j >= pts.size():
		return pts[pts.size() - 1]
	var seg := cum[j] - cum[j - 1]
	var f := 0.0 if seg <= 0.0 else (dist - cum[j - 1]) / seg
	return pts[j - 1].lerp(pts[j], f)
