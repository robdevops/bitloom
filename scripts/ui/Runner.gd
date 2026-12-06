class_name Runner
extends RefCounted
## Plays back an evaluated circuit as an animation: beads leave the INPUT
## strip, glide along wires, wait inside blocks that need every bead
## (Sort, Reverse...) and drop into goal slots.

const LEAD := 0.3 ## seconds to move from the INPUT strip to the INPUT socket
const LAND := 0.3 ## seconds to drop from the GOAL socket into a slot
const QUEUE_HOLD := 0.45 ## holds longer than this show beads queued inside the block

var stage # Stage
var res: Dictionary
var insts: Array
var t := 0.0
var speed := 1.0
var end_t := 0.0
var finished := false

var landed := {} # slot -> {"bead", "ok", "t"}
var states: Array = [] # per instance, computed each frame
var hot := {} # wire index -> true while a bead is on it

var _events: Array = []
var _ev := 0
var _wires := {} # wire index -> {"pts", "cum", "len"}
var _src_of := {} # source slot -> instance index


func _init(s, r: Dictionary) -> void:
	stage = s
	res = r
	insts = r["insts"]
	for i in stage.graph.wires.size():
		var pts: PackedVector2Array = stage.wire_pts(i)
		var cum := PackedFloat32Array([0.0])
		for k in range(1, pts.size()):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		_wires[i] = {"pts": pts, "cum": cum, "len": cum[cum.size() - 1]}
	for i in insts.size():
		var inst: Dictionary = insts[i]
		if inst["src"] >= 0:
			_src_of[inst["src"]] = i
			_events.append({"t": inst["spawn_t"] - LEAD, "kind": "leave", "n": inst["src"]})
		elif not inst.get("fan", false):
			# (a copy leaving a fanned-out socket is the same bead on another
			# wire, not a new one: no pop, no sound of its own)
			_events.append({"t": inst["spawn_t"], "kind": "spawn", "block": inst["spawn"]})
		for e in inst["events"]:
			var from: String = stage.graph.wires[e["wire"]]["from"]
			if from != CircuitGraph.SRC:
				_events.append({"t": e["t0"], "kind": "pass", "block": from})
		# every bead must finish its trip before the run can end, including
		# ones used up inside a block or left waiting at an unwired socket
		for e in inst["events"]:
			end_t = maxf(end_t, float(e.get("t1", e["t0"])) + 0.4)
		var end: Dictionary = inst["end"]
		match end.get("kind", ""):
			"absorb":
				end_t = maxf(end_t, end["t"] + 0.3)
			"goal":
				var slot: int = end["slot"]
				var ok: bool = slot < (res["slots"] as Array).size() and res["slots"][slot]
				_events.append({"t": end["t"] + LAND, "kind": "land", "slot": slot, "i": i, "ok": ok})
				end_t = maxf(end_t, end["t"] + LAND)
			"merge":
				end_t = maxf(end_t, end["t"] + LAND)
			"bin":
				_events.append({"t": end["t"], "kind": "bin", "i": i})
				end_t = maxf(end_t, end["t"] + 0.3)
			"drop":
				_events.append({"t": end["t"], "kind": "drop", "i": i})
				end_t = maxf(end_t, end["t"] + 0.7)
	_events.sort_custom(func(a, b): return a["t"] < b["t"])
	end_t += 0.35


func update(dt: float) -> void:
	t += dt * speed
	while _ev < _events.size() and _events[_ev]["t"] <= t:
		_fire(_events[_ev])
		_ev += 1
	if t >= end_t:
		finished = true
	_compute_states()


func source_left(slot: int) -> bool:
	if not _src_of.has(slot):
		return false
	return t >= insts[_src_of[slot]]["spawn_t"] - LEAD


func _fire(e: Dictionary) -> void:
	match e["kind"]:
		"leave":
			Sfx.play("step", 0.75 + 0.03 * e["n"], -8.0)
		"spawn":
			Sfx.play("spawn", 1.0, -6.0)
			stage.pulse_block(e["block"])
		"pass":
			stage.pulse_block(e["block"])
		"land":
			var inst: Dictionary = insts[e["i"]]
			var out: Array = res["output"]
			# with several GOAL sockets the slot shows the whole result row
			var bead: Bead = out[e["slot"]] if e["slot"] < out.size() else inst["bead"]
			landed[e["slot"]] = {"bead": bead, "ok": e["ok"], "t": t}
			var pos: Vector2 = stage.goal_slot_pos(e["slot"])
			if e["ok"]:
				Sfx.play_landing(e["slot"])
				stage.burst(pos, Art.bead_color(bead.color if not bead.is_row() else "on"), 12)
				stage.ring(pos, Art.GOOD)
			else:
				Sfx.play("wrong")
				stage.ring(pos, Art.BAD)
				stage.shake(6.0)
		"bin":
			Sfx.play("bin", 1.0, -3.0)
			var inst: Dictionary = insts[e["i"]]
			stage.pulse_block(inst["end"]["block"])
		"drop":
			# no wire: the bead is discarded quietly, like an unused value
			Sfx.play("bin", 1.3, -9.0)


func _sample(wi: int, k: float) -> Vector2:
	var w: Dictionary = _wires[wi]
	var target: float = clampf(k, 0.0, 1.0) * w["len"]
	var cum: PackedFloat32Array = w["cum"]
	var pts: PackedVector2Array = w["pts"]
	var j := cum.bsearch(target)
	if j <= 0:
		return pts[0]
	if j >= pts.size():
		return pts[pts.size() - 1]
	var seg := cum[j] - cum[j - 1]
	var f := 0.0 if seg <= 0.0 else (target - cum[j - 1]) / seg
	return pts[j - 1].lerp(pts[j], f)


func _compute_states() -> void:
	states.clear()
	hot.clear()
	var queues := {} # block -> Array of [arrival, instance index]
	for i in insts.size():
		var s := _state(insts[i])
		s["i"] = i
		states.append(s)
		if s.has("hold"):
			if not queues.has(s["hold"]):
				queues[s["hold"]] = []
			queues[s["hold"]].append(s)
	for block in queues:
		var q: Array = queues[block]
		q.sort_custom(func(a, b): return a["arr"] < b["arr"] or (a["arr"] == b["arr"] and a["i"] < b["i"]))
		var node = stage.nodes.get(block)
		if node == null:
			continue
		var m := q.size()
		# queued beads shrink to fit inside the block, and overlap like a stack when there are many
		var ext: Vector2 = Art.bead_extent(insts[q[0]["i"]]["bead"], stage._bead_r())
		var qs := minf(0.62, 22.0 / ext.y)
		var bead_w := ext.x * qs
		var lane: float = node.size.x - 44.0 # right of the icon tile
		var step := minf(bead_w + 3.0, (lane - bead_w) / maxf(1.0, m - 1))
		for j in m:
			var s: Dictionary = q[j]
			var slot: Vector2 = node.position + Vector2(38.0 + lane * 0.5 + (j - (m - 1) * 0.5) * step, node.size.y - 16.0)
			var leave_k := clampf((t - (s["dep"] - 0.22)) / 0.22, 0.0, 1.0)
			var enter_k := clampf((t - s["arr"]) / 0.2, 0.0, 1.0)
			var p: Vector2 = s["in_pos"].lerp(slot, ease(enter_k, -2.0))
			s["pos"] = p.lerp(s["out_pos"], ease(leave_k, -2.0))
			s["scale"] = lerpf(1.0, qs, enter_k) if leave_k <= 0.0 else lerpf(qs, 1.0, leave_k)


func _state(inst: Dictionary) -> Dictionary:
	var evs: Array = inst["events"]
	var st: float = inst["spawn_t"]
	var from_src: bool = inst["src"] >= 0
	if from_src:
		if t < st - LEAD:
			return {}
		if t < st:
			var k := ease((t - (st - LEAD)) / LEAD, -2.0)
			return {"pos": stage.source_slot_pos(inst["src"]).lerp(stage.src_port(inst["spawn_port"]), k), "scale": 1.0}
	elif t < st:
		return {}
	var prev_pos: Vector2 = stage.src_port(inst["spawn_port"]) if from_src else stage.port_pos(inst["spawn"], false, inst["spawn_port"])
	var prev_t := st
	var prev_block: String = inst["spawn"]
	for e in evs:
		if t < e["t0"]:
			var w: Dictionary = stage.graph.wires[e["wire"]]
			return _hold(w["from"], prev_pos, _wires[e["wire"]]["pts"][0], prev_t, e["t0"])
		if t <= e["t1"]:
			var k: float = (t - e["t0"]) / maxf(0.001, e["t1"] - e["t0"])
			hot[e["wire"]] = true
			var sc := 1.0
			if not from_src and e == evs[0] and not inst.get("fan", false):
				sc = clampf((t - e["t0"]) / 0.15, 0.3, 1.0)
			return {"pos": _sample(e["wire"], k), "scale": sc}
		var pts: PackedVector2Array = _wires[e["wire"]]["pts"]
		prev_pos = pts[pts.size() - 1]
		prev_t = e["t1"]
		prev_block = stage.graph.wires[e["wire"]]["to"]
	var end: Dictionary = inst["end"]
	match end.get("kind", ""):
		"goal", "merge":
			var k := clampf((t - end["t"]) / LAND, 0.0, 1.0)
			if k >= 1.0:
				return {}
			return {"pos": prev_pos.lerp(stage.goal_slot_pos(end["slot"]), ease(k, -1.8)), "scale": 1.0}
		"bin":
			var k := clampf((t - end["t"]) / 0.3, 0.0, 1.0)
			if k >= 1.0:
				return {}
			return {"pos": prev_pos + Vector2(0, 26 * k), "scale": 1.0 - 0.8 * k, "alpha": 1.0 - k}
		"absorb":
			# used up inside the block: slide to its middle and fade
			var k := clampf((t - end["t"]) / 0.28, 0.0, 1.0)
			if k >= 1.0 or not stage.nodes.has(end["block"]):
				return {}
			var n = stage.nodes[end["block"]]
			var c: Vector2 = n.position + n.size * 0.5
			return {"pos": prev_pos.lerp(c, ease(k, -1.6)), "scale": 1.0 - 0.7 * k, "alpha": 1.0 - k * k}
		"drop":
			var port: Vector2 = stage.port_pos(end["block"], false, end["port"])
			if t < end["t"]:
				return _hold(end["block"], prev_pos, port, prev_t, end["t"])
			var k: float = (t - end["t"]) / 0.35
			if k >= 1.0:
				return {}
			return {"pos": port + Vector2(0, 14 * k), "scale": 1.0 - 0.6 * k, "alpha": 1.0 - k}
	return {}


## A bead between arriving at a block and leaving it.
func _hold(block: String, in_pos: Vector2, out_pos: Vector2, arr: float, dep: float) -> Dictionary:
	if dep - arr <= QUEUE_HOLD or not stage.nodes.has(block):
		var k := clampf((t - arr) / maxf(0.001, dep - arr), 0.0, 1.0)
		return {"pos": in_pos.lerp(out_pos, ease(k, -1.6)), "scale": 1.0}
	return {"hold": block, "arr": arr, "dep": dep, "in_pos": in_pos, "out_pos": out_pos, "pos": in_pos, "scale": 1.0}
