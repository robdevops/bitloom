class_name Stage
extends Control
## The breadboard. It holds the INPUT strip (top), the board with its blocks
## and wires, and the GOAL strip (bottom, ghosted target beads).
## All pointer input is handled here, so it behaves the same with a mouse
## or a finger:
##   drag from a socket       -> lay a wire (drag onto a used input to re-route)
##   tap a wire               -> remove it
##   drag a block             -> move it; drop it on the toolbar to delete
##   right-click              -> delete a block (desktop shortcut)
##   tap a block's label      -> change its question / setting

signal edited
signal message(text: String)
signal run_reset
signal edit_requested(id: String) ## a block set up in a dialog was tapped

const STRIP_H := 68.0
## Extra strip height on a puzzle whose rows carry a plain-number label
## ("2 + 3" under the INPUT row, "5" under the GOAL row).
const LABEL_H := 14.0
## This puzzle's strip height: STRIP_H, plus LABEL_H when rows are labelled.
var strip_h := STRIP_H
## The INPUT/GOAL step being peeked at (pointer over its bead, or a finger
## held on it): every wire then shows its 1/0 for that step. -1 = none.
var peek := -1
const GRID := 24.0
const SNAP := 12.0
const PORT_R := 9.0
const PORT_HIT := 30.0
const BEAD_R := 14.0

var level: LevelData
var graph: CircuitGraph
var nodes := {} # id -> BlockNode
var runner = null # Runner or PowerRunner while a run plays
## Power Plant: the live solution shown on the board (volts, glowing bulbs).
var power_view: Dictionary = {}
var flagged := {} # bulb block id -> what was wrong with it in the failed run
## Memory: the bits of one tick (live preview of tick 1, or the run's tick).
var bit_view: Dictionary = {}
var trash_hover := false

var _overlay: Control
var _drag_wire = null
## Tap-to-wire: a socket that was tapped (not dragged) holds one end of a
## wire until the next tap lands on a socket it can join, or anywhere else.
var _tap_wire = null
var _tap_pos := Vector2.ZERO # the loose end of a held wire: follows the pointer
var _press_done := false # this press already did its job; ignore its release
var _drag_block = null
## Tap-to-move: a block tapped once (not on its setting) is held and follows
## the pointer until the next tap puts it down.
var _held_block = null
var _new_drag = null
var _hover_port = null
var _fx: Array = []
var _shake := 0.0
var _src_pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	resized.connect(_layout_nodes)


func setup(lvl: LevelData, g: CircuitGraph) -> void:
	level = lvl
	graph = g
	_tap_wire = null
	_held_block = null
	peek = -1
	strip_h = STRIP_H + (LABEL_H if level.has_labels() else 0.0)
	graph.set_io(level)
	if not edited.is_connected(_refresh_power):
		edited.connect(_refresh_power)
	if not edited.is_connected(_refresh_bits):
		edited.connect(_refresh_bits)
	if not edited.is_connected(_refresh_peek):
		edited.connect(_refresh_peek)
	if not edited.is_connected(_clear_result):
		edited.connect(_clear_result)
	for n in nodes.values():
		n.queue_free()
	nodes.clear()
	for id in graph.user_blocks():
		_make_node(id)
	_layout_nodes()
	_refresh_power()
	_refresh_bits()


## Re-solves the circuit for the first INPUT-strip row, so the tags and bulbs
## respond while the player builds, not only during a run.
func _refresh_power() -> void:
	if level == null or not level.is_power() or peek >= 0:
		return
	var first: Bead = level.source_preview()[0] if not level.source_preview().is_empty() else Bead.bit(1)
	show_power(PowerSolver.solve(graph, level, PowerSolver.switches_of(level, first)))


## Memory: works out tick 1 so the 1/0 tags respond while the player builds.
func _refresh_bits() -> void:
	if level == null or not level.is_memory() or peek >= 0:
		return
	var res := SeqSolver.evaluate(graph, level)
	var ms: Array = res["moments"]
	show_bits(ms[0] if not ms.is_empty() else {})


## Which step's bead is under p in the INPUT or GOAL strip, else -1.
func _bead_at(p: Vector2) -> int:
	if level == null or not level.can_peek() or (p.y > strip_h and p.y < size.y - strip_h):
		return -1
	var top := p.y <= strip_h
	var count := level.source_preview().size() if top else _goal_count()
	var r := _bead_r()
	var beads: Array = level.source_preview() if top else level.goal
	# slots can be squeezed together, so a row never reaches past half the gap
	var half_gap := INF
	if count > 1:
		half_gap = absf((source_slot_pos(1) if top else goal_slot_pos(1)).x - (source_slot_pos(0) if top else goal_slot_pos(0)).x) * 0.5
	for i in count:
		var c := source_slot_pos(i) if top else goal_slot_pos(i)
		var b: Bead = beads[mini(i, beads.size() - 1)] if not beads.is_empty() else null
		if b != null and b.is_row():
			# a row answers over its whole width, like the outline drawn around it
			var ext := Art.bead_extent(b, r)
			if absf(p.x - c.x) <= minf(ext.x * 0.5 + 6.0, half_gap) and absf(p.y - c.y) <= ext.y * 0.5 + 6.0:
				return i
		elif p.distance_to(c) <= r + 10.0:
			return i
	return -1


## The words at the right of the INPUT strip, or "" when the bead rows leave
## no room for them.
func _peek_hint() -> String:
	if level == null or level.is_power() or not level.can_peek():
		return ""
	var long_hint := "each bead = one tick  \u00b7  point at one to peek" if level.is_memory() else "point at a bead to see every wire"
	var hint := (("tick %d" if level.is_memory() else "step %d") % (peek + 1)) if peek >= 0 else long_hint
	var src := level.source_preview()
	if src.is_empty():
		return hint
	var last_end := source_slot_pos(src.size() - 1).x + Art.bead_extent(src[src.size() - 1], _bead_r()).x * 0.5
	# the peeked step's sum in plain numbers, when there is room for it
	var sum := level.row_sum(peek) if peek >= 0 else ""
	if sum != "":
		var full := hint + ":  " + sum
		if size.x - 8.0 - 14.0 - Art.text_width(full, 13, Art.bold()) >= last_end + 8.0:
			return full
	var hint_start := size.x - 8.0 - 14.0 - Art.text_width(hint, 13, Art.bold())
	return hint if hint_start >= last_end + 8.0 else ""


## Peeks at step i (-1 stops peeking), unless a run is playing.
func set_peek(i: int) -> void:
	if i >= 0 and is_busy():
		i = -1
	if i == peek:
		return
	peek = i
	_refresh_peek()
	queue_redraw()


## Shows every wire's value for the peeked step, or puts the usual view back.
func _refresh_peek() -> void:
	if level == null:
		return
	if peek < 0:
		if level.is_power():
			_refresh_power()
		elif level.is_memory():
			_refresh_bits()
		else:
			show_bits({})
		return
	if level.is_power():
		var src := level.source_preview()
		var b: Bead = src[mini(peek, src.size() - 1)] if not src.is_empty() else Bead.bit(1)
		show_power(PowerSolver.solve(graph, level, PowerSolver.switches_of(level, b)))
		return
	var ms: Array = SeqSolver.evaluate(graph, level).get("moments", [])
	show_bits(ms[peek] if peek < ms.size() else {})


func show_bits(view: Dictionary) -> void:
	bit_view = view
	var shown: Dictionary = view.get("shown", {})
	for id in nodes:
		var n: BlockNode = nodes[id]
		n.bit = int(shown.get(id, 0)) if n.type == "dff" else -1


func show_power(view: Dictionary) -> void:
	power_view = view
	for id in nodes:
		var n: BlockNode = nodes[id]
		n.glow = view.get("bright", {}).get(id, "")
		n.closed = bool(view.get("closed", {}).get(id, view.get("contact", {}).get(id, false)))


## True only while a run is playing. A finished run's results stay on the
## board, but the player can build again straight away (an edit clears them).
func is_busy() -> bool:
	return runner != null and not runner.finished


# ------------------------------------------------------------ coordinates

func to_stage(p: Vector2) -> Vector2:
	return Vector2(size.x * 0.5 + p.x, strip_h + p.y)


func to_board(p: Vector2) -> Vector2:
	return Vector2(p.x - size.x * 0.5, p.y - strip_h)


const SOCKET_GAP := 92.0 ## spacing of several INPUT or GOAL sockets


func src_port(j := 0) -> Vector2:
	var n := graph.n_src if graph != null else 1
	return Vector2(size.x * 0.5 + (j - (n - 1) * 0.5) * SOCKET_GAP, strip_h - 6)


func goal_port(j := 0) -> Vector2:
	var n := graph.n_goal if graph != null else 1
	return Vector2(size.x * 0.5 + (j - (n - 1) * 0.5) * SOCKET_GAP, size.y - strip_h + 6)


func port_pos(id: String, is_input: bool, idx: int) -> Vector2:
	if id == CircuitGraph.SRC:
		return src_port(idx)
	if id == CircuitGraph.GOAL:
		return goal_port(idx)
	var n: BlockNode = nodes[id]
	return n.position + n.port_local(is_input, idx)


func _slots(beads: Array, count: int, y: float) -> Array:
	var out: Array = []
	if count <= 0:
		return out
	var step := 40.0
	if not beads.is_empty() and (beads[0] as Bead).is_row():
		step = Art.row_size((beads[0] as Bead).cells.size(), BEAD_R * 0.85).x + 8.0
	step = minf(step, (size.x - 140.0) / count)
	var x0 := size.x * 0.5 - step * (count - 1) * 0.5
	for i in count:
		out.append(Vector2(x0 + step * i, y))
	return out


func source_slot_pos(i: int) -> Vector2:
	var src := level.source_preview()
	var s := _slots(src, src.size(), STRIP_H * 0.5 - 2)
	return s[i] if i < s.size() else src_port()


func _goal_count() -> int:
	var n := level.goal.size()
	if runner != null:
		n = maxi(n, (runner.res["output"] as Array).size())
	return n


func goal_slot_pos(i: int) -> Vector2:
	var s := _slots(level.goal, _goal_count(), size.y - STRIP_H * 0.5 + 2 - (strip_h - STRIP_H))
	return s[i] if i < s.size() else goal_port()


func _bead_r() -> float:
	return BEAD_R * 0.85 if not level.goal.is_empty() and (level.goal[0] as Bead).is_row() else BEAD_R


func wire_pts(i: int) -> PackedVector2Array:
	var w: Dictionary = graph.wires[i]
	return Art.wire_points(port_pos(w["from"], false, w["fp"]), port_pos(w["to"], true, w["tp"]), 36, graph.fanout)


# ------------------------------------------------------------------ nodes

func _make_node(id: String) -> BlockNode:
	var b: Dictionary = graph.blocks[id]
	var n := BlockNode.new()
	n.setup(id, b["type"], b["param"])
	add_child(n)
	move_child(_overlay, -1)
	nodes[id] = n
	n.position = to_stage(b["pos"])
	return n


func _layout_nodes() -> void:
	var compact := BlockDefs.is_compact(get_window().size.x) if is_inside_tree() else false
	if compact != BlockDefs.compact:
		BlockDefs.compact = compact
		for c in get_children():
			if c is BlockNode:
				c.queue_redraw()
	if graph == null:
		return
	for id in nodes:
		nodes[id].position = _clamp_pos(to_stage(graph.blocks[id]["pos"]), nodes[id].size)


func _clamp_pos(p: Vector2, sz: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, 10.0, maxf(10.0, size.x - sz.x - 10.0)),
		clampf(p.y, strip_h + 18.0, maxf(strip_h + 18.0, size.y - strip_h - sz.y - 18.0)))


func _snap(p: Vector2, sz: Vector2) -> Vector2:
	var b := to_board(_clamp_pos(p, sz))
	b = Vector2(roundf(b.x / SNAP) * SNAP, roundf(b.y / SNAP) * SNAP)
	return _clamp_pos(to_stage(b), sz)


## The setting a new block starts with. Bulbs take the next name not on the
## board yet (L1, then L2...), so each one dropped in is a different bulb.
func _first_param(type: String, opts: Array) -> String:
	if not BlockDefs.has_params(type) or opts.is_empty():
		return ""
	var group := _name_group(type)
	if not group.is_empty():
		var used := {}
		for id in graph.user_blocks():
			if graph.blocks[id]["type"] in group:
				used[graph.blocks[id]["param"]] = true
		for o in opts:
			if not used.has(o):
				return o
	return opts[0]


func add_block(type: String, stage_pos: Vector2) -> void:
	var opts := level.param_options(type)
	var sz := BlockNode.size_for(type)
	var p := _snap(stage_pos, sz)
	var id := graph.add_block(type, _first_param(type, opts), to_board(p))
	var n := _make_node(id)
	n.position = p
	n.pop_in()
	Sfx.play("tick")
	edited.emit()


## Tap on a toolbar button: the piece is placed for the player (see auto_place).
func add_block_auto(type: String) -> void:
	add_block(type, auto_place(type))


## Where a piece tapped on the toolbar lands: on the half of the board (left
## or right of the middle) that holds fewer pieces, at the spot in that half
## furthest from every other piece and from the half's edges, which is the
## middle of its largest open space.
func auto_place(type: String) -> Vector2:
	var sz := BlockNode.size_for(type)
	var mid := size.x * 0.5
	var left := 0
	var right := 0
	for n in nodes.values():
		if n.position.x + n.size.x * 0.5 < mid:
			left += 1
		else:
			right += 1
	var lo := _clamp_pos(Vector2.ZERO, sz)
	var hi := _clamp_pos(size, sz)
	var x0 := lo.x
	var x1 := hi.x
	# a half must be wide enough to hold the piece; a narrow phone board is one space
	if mid - 12.0 - sz.x >= lo.x:
		if left <= right:
			x1 = mid - 12.0 - sz.x
		else:
			x0 = mid + 12.0
	var best := Vector2((x0 + x1) * 0.5, (lo.y + hi.y) * 0.5)
	var best_room := -INF
	var y := lo.y
	while y <= hi.y:
		var x := x0
		while x <= x1:
			var r := Rect2(Vector2(x, y), sz)
			var room := minf(minf(x - x0, x1 - x), minf(y - lo.y, hi.y - y)) + 40.0
			for n in nodes.values():
				var o := Rect2(n.position, n.size)
				var dx := maxf(maxf(o.position.x - r.end.x, r.position.x - o.end.x), 0.0)
				var dy := maxf(maxf(o.position.y - r.end.y, r.position.y - o.end.y), 0.0)
				room = minf(room, -1.0 if r.intersects(o) else Vector2(dx, dy).length())
			if room > best_room:
				best_room = room
				best = Vector2(x, y)
			x += SNAP * 2.0
		y += SNAP * 2.0
	return _snap(best, sz)


func delete_block(id: String) -> void:
	if not nodes.has(id):
		return
	var n: BlockNode = nodes[id]
	burst(n.position + n.size * 0.5, Art.CATS[BlockDefs.get_def(n.type)["cat"]], 16)
	n.vanish()
	nodes.erase(id)
	graph.remove_block(id)
	_forget_block(id)
	Sfx.play("clunk")
	edited.emit()


## Drops anything in hand that names a block that is gone, so a held wire end
## can't be joined to it later.
func _forget_block(id: String) -> void:
	if _tap_wire != null and _tap_wire.get("from", _tap_wire.get("to")) == id:
		_tap_wire = null
	if _drag_wire != null and _drag_wire.get("from", _drag_wire.get("to")) == id:
		_drag_wire = null
	if _hover_port != null and _hover_port.get("id", "") == id:
		_hover_port = null
	if _held_block != null and _held_block["id"] == id:
		_held_block = null
		trash_hover = false
	if _drag_block != null and _drag_block["id"] == id:
		_drag_block = null
		trash_hover = false


func clear_all() -> void:
	for id in nodes.keys():
		var n: BlockNode = nodes[id]
		n.vanish()
		_forget_block(id)
	nodes.clear()
	graph.clear()
	Sfx.play("whoosh")
	edited.emit()


func pulse_block(id: String) -> void:
	if id == CircuitGraph.SRC:
		_src_pulse = 1.0
	elif nodes.has(id):
		nodes[id].pulse()


# ---------------------------------------------------------------- running

func start_run(speed: float) -> Dictionary:
	var travel := {}
	for i in graph.wires.size():
		var pts := wire_pts(i)
		var length := 0.0
		for k in range(1, pts.size()):
			length += pts[k].distance_to(pts[k - 1])
		travel[i] = clampf(length / 430.0, 0.3, 1.3)
	var res := level.run(graph, travel)
	if res.has("error"):
		return res
	if res.get("power", false):
		runner = PowerRunner.new(self, res)
	elif res.get("memory", false):
		runner = TickRunner.new(self, res)
	else:
		runner = Runner.new(self, res)
	runner.speed = speed
	return res


func stop_run() -> void:
	runner = null
	flagged.clear()
	peek = -1
	_refresh_power()
	_refresh_bits()


# ------------------------------------------------------------------ input

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press(e.position)
			else:
				_release(e.position)
				if e.device == InputEvent.DEVICE_ID_EMULATION:
					set_peek(-1) # a finger lifted: no hover to keep the peek
			accept_event()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			_reset_if_running()
			var id := _node_at(e.position)
			if id != "":
				delete_block(id)
			else:
				var wi := _wire_at(e.position)
				if wi >= 0:
					_remove_wire(wi, e.position)
			accept_event()
	elif e is InputEventMouseMotion:
		_motion(e.position)
		# like a tooltip: pointing at a bead peeks, moving off hides it
		set_peek(_bead_at(e.position) if _drag_wire == null and _drag_block == null and _held_block == null and _tap_wire == null else -1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		set_peek(-1)


## A press during a run stops it. A finished run's results stay on the board
## until the circuit itself changes (see _clear_result).
func _reset_if_running() -> void:
	if runner != null and not runner.finished:
		stop_run()
		run_reset.emit()


func _clear_result() -> void:
	if runner != null:
		stop_run()
		run_reset.emit()


func _port_at(p: Vector2, want := "") -> Dictionary:
	var best := {}
	var best_d := PORT_HIT
	# Blocks are small: inside a block's body only a press right on a port
	# counts, so taps and drags on the block itself still reach the block.
	var under := _node_at(p) if want == "" else ""
	if under != "":
		var body := Rect2(nodes[under].position, nodes[under].size).grow_individual(0, -10, 0, -10)
		if body.has_point(p):
			best_d = PORT_R + 4.0
	var candidates: Array = []
	for j in graph.n_src:
		candidates.append({"id": CircuitGraph.SRC, "io": "out", "idx": j})
	for j in graph.n_goal:
		candidates.append({"id": CircuitGraph.GOAL, "io": "in", "idx": j})
	for id in nodes:
		var t: String = nodes[id].type
		for k in BlockDefs.n_in(t):
			candidates.append({"id": id, "io": "in", "idx": k})
		for k in BlockDefs.n_out(t):
			candidates.append({"id": id, "io": "out", "idx": k})
	for c in candidates:
		if want != "" and c["io"] != want:
			continue
		var d := p.distance_to(port_pos(c["id"], c["io"] == "in", c["idx"]))
		if d < best_d:
			best_d = d
			best = c
	return best


func _node_at(p: Vector2) -> String:
	for i in range(get_child_count() - 1, -1, -1):
		var n = get_child(i)
		if n is BlockNode and nodes.has(n.id) and Rect2(n.position, n.size).grow(2).has_point(p):
			return n.id
	return ""


func _wire_at(p: Vector2) -> int:
	for i in graph.wires.size():
		var pts := wire_pts(i)
		for k in range(1, pts.size()):
			var q := Geometry2D.get_closest_point_to_segment(p, pts[k - 1], pts[k])
			if q.distance_to(p) < 14.0:
				return i
	return -1


func _remove_wire(wi: int, at: Vector2) -> void:
	graph.wires.remove_at(wi)
	Sfx.play("wire_off")
	burst(at, Art.WIRE_HOT, 8)
	edited.emit()


func _press(p: Vector2) -> void:
	_reset_if_running()
	if _held_block == null and _tap_wire == null:
		var bi := _bead_at(p)
		if bi >= 0:
			# a finger held on a bead peeks at it (a mouse already does by hovering)
			_clear_result()
			set_peek(bi)
			_press_done = true
			return
	if _held_block != null:
		var hid: String = _held_block["id"]
		_held_block = null
		_press_done = true
		var hn: BlockNode = nodes.get(hid)
		trash_hover = false
		if hn != null:
			hn.position = p + Vector2(-hn.size.x * 0.5, -hn.size.y * 0.5)
			hn.lifted = false
			hn.doomed = false
			_place_block(hid)
		return
	if _tap_wire != null:
		var end: Dictionary = _tap_wire
		_tap_wire = null
		_hover_port = null
		var target := _port_at(p, "in" if end.has("from") else "out")
		if not target.is_empty() and not (target["id"] == end.get("from", end.get("to")) and target["idx"] == end.get("fp", end.get("tp"))):
			_join(end, target)
			_press_done = true
			return
		Sfx.play("tap", 0.7, -6.0)
		if _port_at(p).is_empty():
			# a tap on the board only cancels: it doesn't also pick up a block
			# or cut a wire under the finger
			_press_done = true
			return
	var port := _port_at(p)
	if not port.is_empty():
		if port["io"] == "out":
			# where a socket can feed several wires (Electronics, and outputs in
			# the gate packs), a used output starts another wire
			var wi := -1 if (graph.multi or graph.fanout) else graph.wire_from(port["id"], port["idx"])
			if wi >= 0:
				graph.wires.remove_at(wi)
				Sfx.play("wire_off")
				edited.emit()
			else:
				Sfx.play("tock")
			_drag_wire = {"from": port["id"], "fp": port["idx"], "pos": p, "start": p}
		else:
			var wi := graph.wire_to(port["id"], port["idx"])
			if wi >= 0:
				var w: Dictionary = graph.wires[wi]
				graph.wires.remove_at(wi)
				Sfx.play("wire_off")
				edited.emit()
				_drag_wire = {"from": w["from"], "fp": w["fp"], "pos": p, "start": p}
			else:
				Sfx.play("tock")
				_drag_wire = {"to": port["id"], "tp": port["idx"], "pos": p, "start": p}
		return
	var id := _node_at(p)
	if id != "":
		var n: BlockNode = nodes[id]
		# a tap on the setting changes it; a tap anywhere else picks the block up
		var on_chip := BlockDefs.has_params(n.type) and n.chip_rect().grow(6).has_point(p - n.position)
		_drag_block = {"id": id, "offset": n.position - p, "start": p, "held": 0.0, "moved": false, "chip": on_chip}
		move_child(n, get_child_count() - 2)
		return
	var wi := _wire_at(p)
	if wi >= 0:
		_remove_wire(wi, p)


func _motion(p: Vector2) -> void:
	if _drag_wire != null:
		_drag_wire["pos"] = p
		_hover_port = _port_at(p, "in" if _drag_wire.has("from") else "out")
	elif _drag_block != null:
		var n: BlockNode = nodes.get(_drag_block["id"])
		if n == null:
			_drag_block = null
			return
		if not _drag_block["moved"] and p.distance_to(_drag_block["start"]) > 10.0:
			_drag_block["moved"] = true
			n.lifted = true
			Sfx.play("tock")
		if _drag_block["moved"]:
			n.position = p + _drag_block["offset"]
			trash_hover = p.x < 0.0
			n.doomed = trash_hover
			n.queue_redraw()
	elif _held_block != null:
		move_held(p)
	elif _tap_wire != null:
		_tap_pos = p
		_hover_port = _port_at(p, "in" if _tap_wire.has("from") else "out")
	else:
		_hover_port = _port_at(p)


func _release(p: Vector2) -> void:
	if _press_done:
		_press_done = false
		return
	if _drag_wire != null:
		var want := "in" if _drag_wire.has("from") else "out"
		var port := _port_at(p, want)
		if not port.is_empty():
			_join(_drag_wire, port)
		elif p.distance_to(_drag_wire["start"]) < 14.0:
			# a tap, not a drag: hold this end until the next tap
			_tap_wire = _drag_wire.duplicate()
			_tap_pos = p
			_tap_wire.erase("pos")
			_tap_wire.erase("start")
			if Game.first_time("tap_wire"):
				message.emit("Now tap the socket this wire should go to, or tap the board to cancel.")
		_drag_wire = null
		_hover_port = null
	elif _drag_block != null:
		var id: String = _drag_block["id"]
		var n: BlockNode = nodes.get(id)
		if n != null:
			n.lifted = false
			n.doomed = false
			if not _drag_block["moved"]:
				if _drag_block["chip"]:
					_cycle_param(id)
				else:
					# a tap: hold it until the next tap puts it down
					_held_block = {"id": id}
					n.lifted = true
					move_child(n, get_child_count() - 2)
					Sfx.play("tock")
					if Game.first_time("tap_move"):
						message.emit("Now tap where it should go.")
			elif p.x < 0.0:
				delete_block(id)
			else:
				_place_block(id)
			n.queue_redraw()
		trash_hover = false
		_drag_block = null


## Lays a wire from a held end (a dragged or tapped socket) to a socket.
func _join(end: Dictionary, port: Dictionary) -> void:
	var from: String
	var fp: int
	var to: String
	var tp: int
	if end.has("from"):
		from = end["from"]
		fp = end["fp"]
		to = port["id"]
		tp = port["idx"]
	else:
		from = port["id"]
		fp = port["idx"]
		to = end["to"]
		tp = end["tp"]
	if not graph.blocks.has(from) or not graph.blocks.has(to):
		return # an end whose block has been deleted
	var refused := graph.can_connect(from, fp, to, tp)
	if refused == "width":
		Sfx.play("error")
		var bits := maxi(graph.port_width(from, false, fp), graph.port_width(to, true, tp))
		if graph.port_width(from, false, fp) > 0:
			message.emit("A thick wire carries %d bits at once, so it only fits a thick socket." % bits)
		else:
			message.emit("That is a thick socket: it takes %d bits at once, on a thick wire. A thin wire carries one bit." % bits)
		return
	if refused != "":
		Sfx.play("error")
		if level.is_power():
			message.emit("Wire downwards, from + towards \u2212: a wire can't loop back up into an earlier part.")
		else:
			message.emit("Circuits flow one way: a wire can't loop back into an earlier %s." % level.part_word(1))
		return
	graph.connect_ports(from, fp, to, tp)
	Sfx.play("tick")
	var at := port_pos(port["id"], port["io"] == "in", port["idx"])
	ring(at, Art.ACCENT)
	burst(at, Art.WIRE_HOT, 6)
	edited.emit()


## How many bits wide the socket at the fixed end of a held wire is.
func _end_width(end: Dictionary) -> int:
	if end.has("from"):
		return graph.port_width(end["from"], false, end["fp"])
	return graph.port_width(end["to"], true, end["tp"])


func is_holding_block() -> bool:
	return _held_block != null


## A held block follows the pointer, and turns red over the toolbar.
func move_held(p: Vector2) -> void:
	var hn: BlockNode = nodes.get(_held_block["id"])
	if hn == null:
		return
	hn.position = p - hn.size * 0.5
	# only beside the board: above it is the top bar, not the toolbar
	trash_hover = p.x < 0.0 and p.y >= 0.0
	hn.doomed = trash_hover
	hn.queue_redraw()


## A tap on the toolbar while a block is held deletes it.
func delete_held() -> void:
	var hid: String = _held_block["id"]
	_held_block = null
	trash_hover = false
	if nodes.has(hid):
		delete_block(hid)


## Settles a moved block onto the grid where it was put down.
func _place_block(id: String) -> void:
	var n: BlockNode = nodes[id]
	var target := _snap(n.position, n.size)
	graph.blocks[id]["pos"] = to_board(target)
	var tw := n.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position", target, 0.12)
	n.land()
	n.queue_redraw()
	Sfx.play("tick")
	edited.emit()


func _cycle_param(id: String) -> void:
	var b: Dictionary = graph.blocks[id]
	if b["type"] in BlockDefs.EDITED:
		Sfx.play("tap")
		edit_requested.emit(id)
		return
	var opts := level.param_options(b["type"])
	var i := opts.find(b["param"])
	var to := (i + 1) % opts.size()
	_rename(id, opts[to])
	# a dial: each setting is a ratchet stop, a little higher than the last.
	# Coming back round to the first setting spins back past every stop, one
	# quick click for each position passed.
	if to == 0 and opts.size() > 2:
		Sfx.play_dial_run(opts.size() - 1)
	else:
		Sfx.play("detent", 1.0 + 0.05 * to)
	edited.emit()


func set_block_param(id: String, p: String) -> void:
	_rename(id, p)
	edited.emit()


## The parts that share one set of names with this one: lamps are named after
## the GOAL strip (L1, L2, Q) and switches after the INPUT strip (A, B). No two
## parts on the board share a name.
func _name_group(type: String) -> Array:
	if type in BlockDefs.LAMPS:
		return BlockDefs.LAMPS
	if type == "switch":
		return ["switch"]
	return []


## Sets a block's param. Lamp and switch names stay unique: a part already
## called that takes this one's old name, so the two swap.
func _rename(id: String, p: String) -> void:
	var b: Dictionary = graph.blocks[id]
	var old: String = b["param"]
	b["param"] = p
	nodes[id].set_param(p)
	var group := _name_group(b["type"])
	if group.is_empty() or old == p:
		return
	for other in graph.user_blocks():
		var ob: Dictionary = graph.blocks[other]
		if other != id and ob["type"] in group and ob["param"] == p:
			ob["param"] = old
			if nodes.has(other):
				nodes[other].set_param(old)
				nodes[other].pulse()


## Dragging a new block out of the toolbar.
func begin_new_drag(type: String, gp: Vector2) -> void:
	_reset_if_running()
	_new_drag = {"type": type, "pos": gp - global_position}


func update_new_drag(gp: Vector2) -> void:
	if _new_drag != null:
		_new_drag["pos"] = gp - global_position


func end_new_drag(gp: Vector2) -> void:
	if _new_drag == null:
		return
	var p := gp - global_position
	var type: String = _new_drag["type"]
	_new_drag = null
	if Rect2(Vector2.ZERO, size).has_point(p):
		var sz := BlockNode.size_for(type)
		add_block(type, p - sz * 0.5)
	else:
		Sfx.play("tock")


# ------------------------------------------------------------- effects

func burst(at: Vector2, col: Color, n := 10) -> void:
	for i in n:
		var a := randf() * TAU
		var sp := randf_range(80.0, 260.0)
		_fx.append({"kind": "spark", "pos": at, "vel": Vector2.from_angle(a) * sp, "life": 0.0, "max": randf_range(0.35, 0.6), "col": col, "size": randf_range(2.5, 5.0)})


## After a failed Electronics run: a red outline and a label on each part
## that went wrong (a bulb, a half-wired relay), so the problem is plain on the
## board, not just in words. marks: block id -> label.
func flag_blocks(marks: Dictionary) -> void:
	flagged.clear()
	for id in marks:
		if nodes.has(id):
			var n: BlockNode = nodes[id]
			flagged[id] = str(marks[id])
			ring(n.position + n.size * 0.5, Art.BAD)


func _draw_flags(ci: CanvasItem) -> void:
	var a := snappedf(0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.008), 0.05)
	for id in flagged:
		if not nodes.has(id):
			continue
		var n: BlockNode = nodes[id]
		var r := Rect2(n.position - Vector2(6, 6), n.size + Vector2(12, 12))
		Art.panel(ci, r, Color(0, 0, 0, 0), 14, Color(Art.BAD, a), 3)
		var t: String = flagged[id]
		_tag(ci, Vector2(r.get_center().x, r.end.y + 24), t.to_upper(), Art.BAD.lightened(0.15), 0)


## A short circuit while powered: hot sparks fly off the shorted wires and
## smoke curls up, for as long as the short lasts.
var _short_smoke_t := 0.0

func _short_fx(delta: float) -> void:
	if runner == null or not level.is_power() or not power_view.get("short", false) or _fx.size() > 700:
		return
	var hot: Array = []
	for i in graph.wires.size():
		var w: Dictionary = graph.wires[i]
		if w["from"] == CircuitGraph.SRC or w["to"] == CircuitGraph.GOAL:
			hot.append(i)
	if power_view.has("short_wires") and not (power_view["short_wires"] as Array).is_empty():
		hot = power_view["short_wires"] # sparks only along the shorted path
	if hot.is_empty():
		return
	for k in 9:
		var pts := wire_pts(hot[randi() % hot.size()])
		var at := pts[randi() % pts.size()]
		var v := Vector2.from_angle(randf() * TAU) * randf_range(120.0, 420.0) + Vector2(0, -120)
		_fx.append({"kind": "zap", "pos": at, "vel": v, "life": 0.0, "max": randf_range(0.25, 0.6),
			"col": [Color.WHITE, Art.BEADS["on"], Color("ffb347")].pick_random(), "size": randf_range(2.5, 4.5)})
	_short_smoke_t -= delta
	if _short_smoke_t <= 0.0:
		_short_smoke_t = 0.03
		var pts := wire_pts(hot[randi() % hot.size()])
		_fx.append({"kind": "smoke", "pos": pts[randi() % pts.size()], "vel": Vector2(randf_range(-20, 20), randf_range(-70, -40)),
			"life": 0.0, "max": randf_range(1.4, 2.4), "size": randf_range(14.0, 26.0), "col": Color(0.72, 0.72, 0.76)})


func ring(at: Vector2, col: Color) -> void:
	_fx.append({"kind": "ring", "pos": at, "life": 0.0, "max": 0.45, "col": col})


func confetti() -> void:
	var cols := Art.BEADS.values()
	for i in 110:
		_fx.append({
			"kind": "confetti", "pos": Vector2(randf() * size.x, -20.0 - randf() * 140.0),
			"vel": Vector2(randf_range(-90, 90), randf_range(80, 260)), "life": 0.0, "max": randf_range(2.0, 3.2),
			"col": cols[randi() % cols.size()], "size": randf_range(6, 11), "rot": randf() * TAU, "spin": randf_range(-8, 8)})


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if runner != null:
		runner.update(delta)
	for f in _fx:
		f["life"] += delta
		if f["kind"] == "spark":
			f["pos"] += f["vel"] * delta
			f["vel"] *= 0.9
		elif f["kind"] == "zap":
			f["pos"] += f["vel"] * delta
			f["vel"].y += 600.0 * delta # hot metal falls
		elif f["kind"] == "smoke":
			f["pos"] += f["vel"] * delta
			f["vel"].x += sin(f["life"] * 2.5 + f["size"]) * 30.0 * delta
		elif f["kind"] == "confetti":
			f["pos"] += f["vel"] * delta
			f["vel"].y += 120.0 * delta
			f["vel"].x = sin(f["life"] * 3.0 + f["rot"]) * 60.0
			f["rot"] += f["spin"] * delta
	_short_fx(delta)
	_fx = _fx.filter(func(f): return f["life"] < f["max"])
	_src_pulse = maxf(0.0, _src_pulse - delta * 3.0)
	_shake = maxf(0.0, _shake - delta * 30.0)
	position.x = get_meta("base_x", position.x) if _shake <= 0.0 else get_meta("base_x", position.x) + randf_range(-_shake, _shake)
	queue_redraw()
	_overlay.queue_redraw()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Art.BG)
	# breadboard: dot grid aligned to the snapping grid, with power rails
	var board := Rect2(0, strip_h, w, h - strip_h * 2)
	Art.panel(self, board.grow_individual(-4, 4, -4, 4), Art.BOARD, 20)
	var cx := w * 0.5
	var x0 := cx - floorf(cx / GRID) * GRID
	var y := strip_h + GRID
	var row := 0
	while y < h - strip_h - 6:
		var x := x0
		var col := 0
		while x < w:
			var hi := (col + int(floorf(cx / GRID))) % 5 == 0 and row % 5 == 0
			draw_rect(Rect2(x - 1.5, y - 1.5, 3, 3), Art.DOT_HI if hi else Art.DOT)
			x += GRID
			col += 1
		y += GRID
		row += 1
	draw_line(Vector2(24, strip_h + 12), Vector2(w - 24, strip_h + 12), Color(Art.BAD, 0.22), 2.0)
	draw_line(Vector2(24, h - strip_h - 12), Vector2(w - 24, h - strip_h - 12), Color(Art.BEADS["blue"], 0.22), 2.0)

	_draw_strip(true)
	_draw_strip(false)

	# wires
	for i in graph.wires.size():
		var wd: Dictionary = graph.wires[i]
		var pts := wire_pts(i)
		var col := Art.WIRE
		if wd["from"] != CircuitGraph.SRC:
			var pn := BlockDefs.port_name(graph.blocks[wd["from"]]["type"], false, wd["fp"])
			if pn == "yes":
				col = Art.WIRE_YES
			elif pn == "no":
				col = Art.WIRE_NO
		var is_hot: bool = runner != null and runner.hot.has(i)
		if level.is_power():
			# a wire carrying current glows, more for more amps
			var wi_amps: Array = power_view.get("wire_i", [])
			var amps: float = wi_amps[i] if i < wi_amps.size() else 0.0
			is_hot = amps > 0.05 and not power_view.get("short", false)
			if is_hot:
				draw_polyline(pts, Color(Art.BEADS["on"], clampf(0.08 + amps * 0.12, 0.0, 0.3)), 16.0, true)
			# in a short circuit only the path the short runs along turns red
			# (during a run, and when peeking at a step that shorts)
			var shorted: bool = power_view.get("short", false) and (runner != null or peek >= 0)
			if shorted and power_view.has("short_wires"):
				shorted = i in (power_view["short_wires"] as Array)
			col = Art.BAD if shorted else Art.WIRE
		elif level.is_memory() or peek >= 0:
			# a wire carrying a 1 glows; an unstable tick turns the loop red
			# (a word wire glows when any of its bits is a 1)
			var wv: Array = bit_view.get("wire_v", [])
			is_hot = i < wv.size() and (int(wv[i]) == 1 or (int(wv[i]) != 0 and graph.wire_width(i) > 0))
			if is_hot:
				draw_polyline(pts, Color(Art.BEADS["on"], 0.18), 16.0, true)
			if bit_view.get("unstable", false) and runner != null:
				col = Art.WIRE.lerp(Art.BAD, 0.6)
		elif is_hot:
			draw_polyline(pts, Color(Art.WIRE_HOT, 0.18), 18.0, true)
		var bus := graph.wire_width(i)
		var thick := wire_thickness(bus)
		draw_polyline(pts, Color(0, 0, 0, 0.5), thick + 5.0, true)
		var hot_col := Art.BEADS["on"] if level.is_power() or level.is_memory() or peek >= 0 else Art.WIRE_HOT
		draw_polyline(pts, col.lerp(hot_col, 0.55) if is_hot else col, thick, true)
		draw_polyline(pts, Color(1, 1, 1, 0.12), 2.0, true)
		if bus > 0:
			_draw_bus_mark(pts, bus)


## How thick a wire is drawn: an ordinary wire carries one bit; a word wire
## (a bus) stands for several wires side by side, so it is drawn thick.
const WIRE_W := 6.0
const BUS_W := 13.0

static func wire_thickness(bits: int) -> float:
	return BUS_W if bits > 0 else WIRE_W


## The engineer's mark for a bus: a short slash across the wire with the
## number of wires it stands for.
func _draw_bus_mark(pts: PackedVector2Array, bits: int) -> void:
	if pts.size() < 4:
		return
	var k := pts.size() / 4
	var p := pts[k]
	var dir := (pts[k + 1] - pts[k - 1]).normalized()
	if dir == Vector2.ZERO:
		return
	var across := dir.rotated(PI * 0.5)
	var slash := (across + dir * 0.6).normalized() * (BUS_W * 0.5 + 6.0)
	draw_line(p - slash, p + slash, Art.TEXT, 2.5, true)
	var at := p + across * (BUS_W * 0.5 + 15.0) * (1.0 if across.x <= 0.0 else -1.0)
	Art.text(self, at, str(bits), 12, Art.TEXT, 0, Art.bold())


func _draw_strip(top: bool) -> void:
	var w := size.x
	var rect := Rect2(8, 5, w - 16, strip_h - 11) if top else Rect2(8, size.y - strip_h + 6, w - 16, strip_h - 11)
	Art.panel(self, rect, Art.PANEL, 12, Art.PANEL_LINE, 2, 4)
	var label := "INPUT" if top else "GOAL"
	if level.is_power():
		label = ("SWITCH SEQUENCE" if not level.inputs.is_empty() else "POWER") if top else ("BULBS" if level.tools.has("bulb") or not level.tools.has("led") else "LAMPS")
	var names: Array = level.inputs if top else level.outputs
	if level.is_memory() and names.size() == 1:
		label += ":  " + str(names[0]) # say which letter the beads are
	Art.text(self, Vector2(rect.position.x + 14, rect.get_center().y), label, 13, Art.ACCENT if top else Art.GOLD, -1, Art.bold())
	if top and level.is_power():
		# what the battery is giving right now: its current and power (V x A)
		var draw := "%d V battery" % int(level.battery)
		var bi: float = absf(power_view.get("battery_i", 0.0))
		if power_view.get("short", false):
			draw += "  \u00b7  SHORT!"
		elif not power_view.is_empty():
			draw += "  \u00b7  %s drawn  \u00b7  %s W" % [_amps(bi), _num(bi * level.battery)]
		Art.text(self, Vector2(rect.end.x - 14, rect.get_center().y), draw, 13, Art.BAD if power_view.get("short", false) else (Art.GOLD if bi > 0.0005 else Art.MUTED), 1, Art.bold())
	var hint := _peek_hint() if top else ""
	if hint != "":
		Art.text(self, Vector2(rect.end.x - 14, rect.get_center().y), hint, 13, Art.GOLD if peek >= 0 else Art.MUTED, 1, Art.bold())
	var r := _bead_r()
	# the gold ring marks the peeked step on the INPUT row only
	if peek >= 0 and top and peek < level.source_preview().size():
		var pp := source_slot_pos(peek) if top else goal_slot_pos(peek)
		var pb: Bead = null
		if top:
			pb = level.source_preview()[peek]
		elif not level.goal.is_empty():
			pb = level.goal[mini(peek, level.goal.size() - 1)]
		var ext := (Art.bead_extent(pb, r) if pb != null else Vector2(r, r) * 2.0) + Vector2(10, 10)
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Art.GOLD
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(int(minf(ext.x, ext.y) * 0.5))
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(pp - ext * 0.5, ext))
	if top:
		var src := level.source_preview()
		for i in src.size():
			var p := source_slot_pos(i)
			if runner != null and runner.source_left(i):
				# the bead has left, but keep a ghost so the start is still readable
				_draw_empty_slot(p, src[i], r)
				_draw_source_bead(p, src[i], r, 0.5)
			else:
				_draw_source_bead(p, src[i], r)
			_draw_cell_names(p, src[i], r, level.inputs, i, src.size(), Art.ACCENT)
			_draw_row_label(p, src[i], r, level.row_label(true, i), true, peek == i)
	else:
		for i in _goal_count():
			var p := goal_slot_pos(i)
			if i < level.goal.size():
				_draw_empty_slot(p, level.goal[i], r)
				Art.draw_bead(self, p, level.goal[i], r, 0.5)
			else:
				_draw_empty_slot(p, level.goal[0], r)
			if i < level.goal.size():
				_draw_cell_names(p, level.goal[i], r, level.outputs, i, _goal_count(), Art.GOLD)
				_draw_row_label(p, level.goal[i], r, level.row_label(false, i), false, peek == i)


## Electronics shows each step's switches as switch symbols, not 1s and 0s.
func _draw_source_bead(p: Vector2, b: Bead, r: float, alpha := 1.0) -> void:
	if level.is_power() and not level.inputs.is_empty() and b.is_row():
		Art.draw_switch_row(self, p, b, r, alpha)
	elif level.is_power() and not level.inputs.is_empty() and b.is_bit():
		Art.draw_switch_bead(self, p, b, r, alpha)
	else:
		Art.draw_bead(self, p, b, r, alpha)


## Names above the cells of a row bead (L1, L2 / A, B / Q1, Q0), so it's clear
## which socket each cell belongs to. Every slot when there are few, else the
## first one only.
func _draw_cell_names(p: Vector2, b: Bead, r: float, names: Array, i: int, count: int, col: Color) -> void:
	if not b.is_row() or names.size() != b.cells.size() or (i > 0 and count > 4):
		return
	var top := p.y - Art.row_size(b.cells.size(), r).y * 0.5 - 1.0
	for k in names.size():
		var c := Art.row_cell_pos(p, b.cells.size(), r, k)
		Art.text(self, Vector2(c.x, top - 5), str(names[k]), 10, Color(col, 0.85), 0, Art.bold())


## Where a row's plain-number label is centred: under the bead, clear of the
## peek ring around it and of the column letters above it.
func row_label_pos(p: Vector2, b: Bead, r: float) -> Vector2:
	return Vector2(p.x, p.y + Art.bead_extent(b, r).y * 0.5 + 12.0)


## The label's type size: 11, or smaller when the slots are squeezed together
## on a narrow screen, so neighbouring labels never touch.
func row_label_size(top: bool) -> int:
	var count := level.source_preview().size() if top else level.goal.size()
	if count < 2:
		return 11
	var gap := absf((source_slot_pos(1) if top else goal_slot_pos(1)).x - (source_slot_pos(0) if top else goal_slot_pos(0)).x)
	var widest := 0.0
	for i in count:
		widest = maxf(widest, Art.text_width(level.row_label(top, i), 11, Art.bold()))
	if widest <= 0.0:
		return 11
	return clampi(int(floor(11.0 * (gap - 6.0) / widest)), 7, 11)


## What a row's bits mean as ordinary numbers ("2 + 3", "5"), under the row.
func _draw_row_label(p: Vector2, b: Bead, r: float, label: String, top: bool, lit: bool) -> void:
	if label == "":
		return
	Art.text(self, row_label_pos(p, b, r), label, row_label_size(top), Art.TEXT if lit else Color(Art.ACCENT if top else Art.GOLD, 0.9), 0, Art.bold())


func _draw_empty_slot(p: Vector2, b: Bead, r: float) -> void:
	if b.is_row():
		var sz := Art.row_size(b.cells.size(), r)
		Art.panel(self, Rect2(p - sz * 0.5, sz), Color(0, 0, 0, 0.25), 10, Art.PANEL_LINE, 1)
	else:
		draw_circle(p, r + 2, Color(0, 0, 0, 0.28), true, -1.0, true)
		draw_arc(p, r + 2, 0, TAU, 32, Art.PANEL_LINE, 1.5, true)


## What a multimeter would read, from the live solution. On each wire: its
## voltage (black probe on −) and the current flowing along it. Beside each
## part: its resistance, the voltage across it and the current through it. An
## open switch reads the whole gap across it and 0 A, as a real meter would.
func _draw_power_tags(ci: CanvasItem) -> void:
	var wire_v: Array = power_view.get("wire_v", [])
	var wire_i: Array = power_view.get("wire_i", [])
	var short: bool = power_view.get("short", false)
	var drawn := {}
	for i in graph.wires.size():
		if _drag_wire != null:
			break
		var v: float = wire_v[i] if i < wire_v.size() else NAN
		if is_nan(v):
			continue
		var pts := wire_pts(i)
		var p := pts[pts.size() / 2]
		var key := "%d,%d" % [int(p.x / 30.0), int(p.y / 30.0)]
		if drawn.has(key):
			continue
		drawn[key] = true
		var a: float = wire_i[i] if i < wire_i.size() else 0.0
		# in a short circuit the readings stay up: they show the voltage with
		# nothing to drop across, and which wires carry the runaway current
		if short and i in (power_view.get("short_wires", []) as Array):
			_tag(ci, p + Vector2(10, 0), "%s V · %s" % [_num(v), _amps(a)], Art.BAD.lightened(0.25), -1)
			continue
		_tag(ci, p + Vector2(10, 0), "%s V · %s" % [_num(v), _amps(a)], Art.BEADS["on"] if v > 0.05 else Art.MUTED, -1)
	if not power_view.is_empty() and not (short and wire_v.has(NAN) and not wire_v.any(func(x): return not is_nan(x))):
		_tag(ci, src_port() + Vector2(20, 13), "%s V" % _num(level.battery), Art.BAD.lightened(0.2), -1)
		_tag(ci, goal_port() + Vector2(20, -13), "0 V", Art.BEADS["blue"].lightened(0.3), -1)
	var term_v: Dictionary = power_view.get("term_v", {})
	var amps: Dictionary = power_view.get("amps", {})
	var coil: Dictionary = power_view.get("coil", {})
	for id in nodes:
		var n: BlockNode = nodes[id]
		if n.modulate.a < 0.5:
			continue
		var lines: Array = []
		var key: String = id + (":c" if n.type == "relay" else "")
		var vs: Array = term_v.get(key, [NAN, NAN])
		var across: float = vs[0] - vs[1]
		var ohms := BlockDefs.ohms(n.type, n.param)
		match n.type:
			"switch":
				var closed: bool = power_view.get("closed", {}).get(id, false)
				lines.append("closed" if closed else "open")
			"relay":
				lines.append("coil %s Ω" % _num(ohms))
			"diode":
				lines.append("conducting" if power_view.get("closed", {}).get(id, false) else "blocking")
			"transistor":
				var gv: Array = term_v.get(id + ":g", [NAN, NAN])
				var gate := "" if is_nan(gv[0]) else "  \u00b7  gate %s V" % _num(gv[0])
				lines.append(("on" if power_view.get("closed", {}).get(id, false) else "off") + gate)
			_:
				if ohms > 0.0:
					lines.append("%s Ω" % _num(ohms))
		if not is_nan(across):
			var i: float = coil.get(id, 0.0) if n.type == "relay" else amps.get(id, 0.0)
			var reading := "%s V across · %s" % [_num(absf(across)), _amps(absf(i))]
			if (n.type in BlockDefs.LAMPS or n.type in ["resistor", "relay"]) and not short:
				# power = volts x amps, for every part that turns current into
				# light or heat, so the player can check the sum
				reading += " · %s W" % _watts(absf(across * i))
			lines.append(reading)
		var y0: float = n.size.y * 0.5 - (lines.size() - 1) * 10.0
		for k in lines.size():
			_tag(ci, n.position + Vector2(n.size.x + 4, y0 + k * 20.0), lines[k], Art.MUTED if k == 0 else Art.TEXT, -1)
	if short:
		var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		_tag(ci, Vector2(size.x * 0.5, strip_h + 30), "SHORT CIRCUIT", Color(Art.BAD, 0.6 + 0.4 * a), 0)


## Current as a meter shows it: mA below 1 A.
static func _amps(a: float) -> String:
	a = absf(a)
	if a > PowerSolver.SHORT_AMPS:
		return "over %d A" % int(PowerSolver.SHORT_AMPS) # a short circuit: far more than any part here should carry
	if a < 0.0005:
		return "0 A"
	if a < 0.995:
		return "%d mA" % int(roundf(a * 1000.0))
	return "%s A" % _num(a)


## Memory: a 1 or 0 on every wire, from the tick being shown.
func _draw_bit_tags(ci: CanvasItem) -> void:
	if _drag_wire != null:
		return
	var wv: Array = bit_view.get("wire_v", [])
	var drawn := {}
	for i in graph.wires.size():
		if i >= wv.size():
			break
		var pts := wire_pts(i)
		var p := pts[pts.size() / 2]
		var key := "%d,%d" % [int(p.x / 30.0), int(p.y / 30.0)]
		if drawn.has(key):
			continue
		drawn[key] = true
		var bus := graph.wire_width(i)
		if bus > 0:
			# a word wire: its number, and the bits that spell it
			var v := int(wv[i])
			_tag(ci, p + Vector2(BUS_W * 0.5 + 7.0, 0), word_tag(v, bus), Art.BEADS["on"] if v != 0 else Art.MUTED, -1)
			continue
		var one := int(wv[i]) == 1
		_tag(ci, p + Vector2(10, 0), "1" if one else "0", Art.BEADS["on"] if one else Art.MUTED, -1)
	if bit_view.get("unstable", false) and runner != null:
		var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		_tag(ci, Vector2(size.x * 0.5, strip_h + 30), "NEVER SETTLES", Color(Art.BAD, 0.6 + 0.4 * a), 0)


## A word wire's reading: the number, then its bits, "9 (1001)".
static func word_tag(v: int, bits: int) -> String:
	var s := ""
	for k in range(bits - 1, -1, -1):
		s += "1" if (v >> k) & 1 == 1 else "0"
	return "%d (%s)" % [v, s]


## Watts to check a sum against: 1.125, not 1.1. A closed switch's sliver of
## resistance is rounded away, so 5.98 reads as 6.
static func _watts(w: float) -> String:
	if absf(w - roundf(w)) < maxf(0.012 * w, 0.0005):
		return str(int(roundf(w)))
	var t := "%.3f" % w if absf(w * 1000.0 - roundf(w * 1000.0)) < 0.01 else "%.2f" % w
	return t.rstrip("0").rstrip(".")


static func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(int(roundf(v)))
	return "%.1f" % v


func _tag(ci: CanvasItem, p: Vector2, t: String, col: Color, align: int) -> void:
	var w := Art.text_width(t, 11, Art.bold()) + 10.0
	var x := p.x if align < 0 else p.x - w * 0.5
	Art.panel(ci, Rect2(x, p.y - 9, w, 18), Color(Art.BG, 0.85), 6, Color(col, 0.5), 1)
	Art.text(ci, Vector2(x + 5, p.y), t, 11, col, -1, Art.bold())


## A word socket (bits > 0) is drawn bigger, inside a square outline, so it
## is plain which sockets take a thick wire.
func _draw_port(ci: CanvasItem, p: Vector2, connected: bool, hl: bool, is_input: bool, bits := 0) -> void:
	var r := PORT_R * (1.3 if hl else 1.0)
	if bits > 0:
		r *= 1.1
		var half := r + 3.5
		Art.panel(ci, Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), Color(0, 0, 0, 0.45), 6, Art.ACCENT if hl else Art.BEADS["word"], 2)
	ci.draw_circle(p, r + 4, Color(0, 0, 0, 0.45), true, -1.0, true)
	ci.draw_circle(p, r, Art.ACCENT if hl else (Art.WIRE_HOT if connected else Art.PANEL_HI), true, -1.0, true)
	ci.draw_circle(p, r * 0.45, Art.BG if not connected else Color(1, 1, 1, 0.8), true, -1.0, true)
	if not connected and not hl:
		ci.draw_arc(p, r, 0, TAU, 24, Art.MUTED if is_input else Art.ACCENT, 2.0, true)


## A battery socket drawn as the terminal itself: a red + or a black -.
func _draw_terminal_port(ci: CanvasItem, p: Vector2, hl: bool, plus: bool) -> void:
	var r := PORT_R * (1.5 if hl else 1.25)
	ci.draw_circle(p, r + 4, Color(0, 0, 0, 0.45), true, -1.0, true)
	Art.draw_terminal(ci, p, r, plus)
	if hl:
		ci.draw_arc(p, r + 3, 0, TAU, 32, Art.ACCENT, 2.0, true)


func _draw_overlay() -> void:
	var ci := _overlay
	var hp: Dictionary = _hover_port if _hover_port != null else {}
	# sockets
	for j in graph.n_src:
		var srcp := src_port(j)
		if _src_pulse > 0.0:
			ci.draw_circle(srcp, PORT_R + 10 * _src_pulse, Color(Art.ACCENT, 0.3 * _src_pulse), true, -1.0, true)
		var src_hl: bool = hp.get("id", "") == CircuitGraph.SRC and hp.get("idx", -1) == j
		if level.is_power():
			_draw_terminal_port(ci, srcp, src_hl, true)
		else:
			_draw_port(ci, srcp, graph.wire_from(CircuitGraph.SRC, j) >= 0, src_hl, false, graph.port_width(CircuitGraph.SRC, false, j))
		var name := ""
		if level.is_power():
			name = "+"
		elif (graph.n_src > 1 or level.is_memory()) and j < level.inputs.size():
			name = level.inputs[j]
		if name != "" and name != "+":
			Art.text(ci, srcp + Vector2(16, 13), name, 13, Art.ACCENT, -1, Art.bold())
	for j in graph.n_goal:
		var gp := goal_port(j)
		var goal_hl: bool = hp.get("id", "") == CircuitGraph.GOAL and hp.get("idx", -1) == j
		if level.is_power():
			_draw_terminal_port(ci, gp, goal_hl, false)
		else:
			_draw_port(ci, gp, graph.wire_to(CircuitGraph.GOAL, j) >= 0, goal_hl, true, graph.port_width(CircuitGraph.GOAL, true, j))
		var name := ""
		if level.is_power():
			name = "\u2212"
		elif (graph.n_goal > 1 or level.is_memory()) and j < level.outputs.size():
			name = level.outputs[j]
		if name != "" and not level.is_power():
			Art.text(ci, gp + Vector2(16, -13), name, 13, Art.GOLD, -1, Art.bold())
	if level.is_power():
		_draw_power_tags(ci)
		_draw_flags(ci)
	if level.is_memory() or (peek >= 0 and not level.is_power()):
		_draw_bit_tags(ci)
	for id in nodes:
		var n: BlockNode = nodes[id]
		if n.modulate.a < 0.99 and not n.lifted:
			continue
		for k in BlockDefs.n_in(n.type):
			var is_hl: bool = hp.get("id", "") == id and hp.get("io", "") == "in" and hp.get("idx", -1) == k
			_draw_port(ci, port_pos(id, true, k), graph.wire_to(id, k) >= 0, is_hl, true, BlockDefs.port_width(n.type, true, k))
		for k in BlockDefs.n_out(n.type):
			var is_hl: bool = hp.get("id", "") == id and hp.get("io", "") == "out" and hp.get("idx", -1) == k
			_draw_port(ci, port_pos(id, false, k), graph.wire_from(id, k) >= 0, is_hl, false, BlockDefs.port_width(n.type, false, k))

	# wire being dragged
	if _drag_wire != null:
		var a: Vector2
		var b: Vector2
		if _drag_wire.has("from"):
			a = port_pos(_drag_wire["from"], false, _drag_wire["fp"])
			b = _drag_wire["pos"]
			if not hp.is_empty():
				b = port_pos(hp["id"], true, hp["idx"])
		else:
			b = port_pos(_drag_wire["to"], true, _drag_wire["tp"])
			a = _drag_wire["pos"]
			if not hp.is_empty():
				a = port_pos(hp["id"], false, hp["idx"])
		var pts := Art.wire_points(a, b, 36, graph.fanout)
		var thick := wire_thickness(_end_width(_drag_wire))
		ci.draw_polyline(pts, Color(0, 0, 0, 0.4), thick + 5.0, true)
		ci.draw_polyline(pts, Color(Art.ACCENT, 0.9), thick, true)
		ci.draw_circle(_drag_wire["pos"], 9, Art.ACCENT, true, -1.0, true)

	# a tapped socket holding one end of a wire
	if _tap_wire != null:
		var held: Vector2
		if _tap_wire.has("from"):
			held = port_pos(_tap_wire["from"], false, _tap_wire["fp"])
		else:
			held = port_pos(_tap_wire["to"], true, _tap_wire["tp"])
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)
		ci.draw_arc(held, PORT_R + 6 + 4 * k, 0, TAU, 32, Color(Art.ACCENT, 0.5 + 0.5 * k), 3.0, true)
		# the wire follows the pointer, snapping onto a socket it can join
		var loose := _tap_pos
		if not hp.is_empty():
			loose = port_pos(hp["id"], hp["io"] == "in", hp["idx"])
		if loose.distance_to(held) > PORT_R:
			var pts := Art.wire_points(held, loose, 36, graph.fanout) if _tap_wire.has("from") else Art.wire_points(loose, held, 36, graph.fanout)
			var thick := wire_thickness(_end_width(_tap_wire))
			ci.draw_polyline(pts, Color(0, 0, 0, 0.4), thick + 5.0, true)
			ci.draw_polyline(pts, Color(Art.ACCENT, 0.9), thick, true)
			if hp.is_empty():
				ci.draw_circle(loose, 9, Art.ACCENT, true, -1.0, true)

	# block being dragged out of the toolbar
	if _new_drag != null:
		var sz := BlockNode.size_for(_new_drag["type"])
		var r := Rect2(_new_drag["pos"] - sz * 0.5, sz)
		var cat: Color = Art.CATS[BlockDefs.get_def(_new_drag["type"])["cat"]]
		Art.panel(ci, r, Color(Art.PANEL, 0.85), 10, cat, 2, 10)
		Art.draw_icon(ci, _new_drag["type"], r.position + Vector2(21, sz.y * 0.5), 20 * Art.icon_scale(_new_drag["type"]), cat, 2.6)
		Art.text(ci, r.position + Vector2(38, sz.y * 0.5), BlockDefs.get_def(_new_drag["type"])["name"], 14, Art.TEXT, -1, Art.bold())

	# beads in flight and landed
	var br := _bead_r()
	# the charge dots follow the run's last moment and its wire paths, so hide
	# them while a peek shows another step or a block is being moved
	if runner is PowerRunner and peek < 0 and _held_block == null and _drag_block == null:
		runner.draw_overlay(ci)
	if runner != null:
		for s in runner.states:
			if s.has("pos"):
				var sc: float = s.get("scale", 1.0)
				Art.draw_bead(ci, s["pos"], runner.insts[s["i"]]["bead"], br * sc, s.get("alpha", 1.0))
		for slot in runner.landed:
			var L: Dictionary = runner.landed[slot]
			var p := goal_slot_pos(slot)
			var k := clampf((runner.t - L["t"]) / 0.25, 0.0, 1.0)
			var sc := 1.0 + 0.25 * sin(k * PI)
			Art.draw_bead(ci, p, L["bead"], br * sc)
			if not L["ok"]:
				var ext := Art.bead_extent(L["bead"], br) * 0.5 + Vector2(5, 5)
				ci.draw_arc(p, ext.x if not (L["bead"] as Bead).is_row() else ext.y + 4, 0, TAU, 32, Art.BAD, 3.0, true)
				ci.draw_line(p + Vector2(ext.x - 6, -ext.y - 2), p + Vector2(ext.x + 6, -ext.y + 10), Art.BAD, 3.0, true)
				ci.draw_line(p + Vector2(ext.x + 6, -ext.y - 2), p + Vector2(ext.x - 6, -ext.y + 10), Art.BAD, 3.0, true)
		# empty goal slots after the run ends: show what's missing
		if runner.finished:
			for i in level.goal.size():
				if not runner.landed.has(i):
					var p := goal_slot_pos(i)
					var a := 0.5 + 0.5 * sin(runner.t * 8.0)
					ci.draw_arc(p, br + 5, 0, TAU, 32, Color(Art.BAD, a), 3.0, true)

	# effects
	for f in _fx:
		var k: float = f["life"] / f["max"]
		match f["kind"]:
			"spark":
				ci.draw_circle(f["pos"], f["size"] * (1.0 - k), Color(f["col"], 1.0 - k), true, -1.0, true)
			"zap":
				var tail: Vector2 = f["pos"] - (f["vel"] as Vector2) * 0.05
				ci.draw_line(tail, f["pos"], Color(f["col"], 1.0 - k), f["size"], true)
			"smoke":
				# a soft puff: layered circles, densest in the middle
				var sr: float = f["size"] * (1.0 + 2.2 * k)
				var sa: float = 0.2 * (1.0 - k) * minf(1.0, k * 6.0)
				for q in 4:
					ci.draw_circle(f["pos"], sr * (1.0 - q * 0.22), Color(f["col"], sa), true, -1.0, true)
			"ring":
				ci.draw_arc(f["pos"], 14.0 + 34.0 * ease(k, 0.4), 0, TAU, 36, Color(f["col"], 1.0 - k), 4.0 * (1.0 - k) + 1.0, true)
			"confetti":
				var sz: float = f["size"]
				var xf := Transform2D(f["rot"], f["pos"])
				var pts := PackedVector2Array([xf * Vector2(-sz, -sz * 0.45), xf * Vector2(sz, -sz * 0.45), xf * Vector2(sz, sz * 0.45), xf * Vector2(-sz, sz * 0.45)])
				ci.draw_colored_polygon(pts, Color(f["col"], clampf((1.0 - k) * 3.0, 0.0, 1.0)))
