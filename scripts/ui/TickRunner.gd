class_name TickRunner
extends RefCounted
## Plays back a Memory run. Each INPUT-strip row is one tick: the inputs
## change, the wires settle and show their 1s and 0s, the flip-flops show what
## they hold, and the outputs drop into that tick's GOAL slot. A tick that
## never settles warns the player. Same interface the Stage uses for Runner.

const START := 0.4
const STEP := 1.2 ## seconds per tick
const LAND_AT := 0.8 ## into a tick, when its result lands

var stage # Stage
var res: Dictionary
var insts: Array = [] # unused: no beads travel
var states: Array = []
var hot := {}
var landed := {}
var t := 0.0
var speed := 1.0
var end_t := 0.0
var finished := false

var _tick := -1
var _landed_n := 0


func _init(s, r: Dictionary) -> void:
	stage = s
	res = r
	end_t = START + (r["moments"] as Array).size() * STEP + 0.3


func update(dt: float) -> void:
	t += dt * speed
	var moments: Array = res["moments"]
	var k := int(floor((t - START) / STEP))
	if k >= 0 and k < moments.size() and k != _tick:
		_tick = k
		var m: Dictionary = moments[k]
		stage.show_bits(m)
		Sfx.play("tick", 0.9 + 0.04 * (k % 4), -6.0)
		if m["unstable"]:
			Sfx.play("error")
			stage.shake(6.0)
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


func draw_overlay(_ci: CanvasItem) -> void:
	pass
