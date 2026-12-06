class_name SeqSolver
extends RefCounted
## The Memory pack's simulation: gates with feedback, run one tick at a time.
##
## Each INPUT-strip row is one tick. In a tick the INPUT bits are set, then
## every gate is worked out again and again from its current inputs until
## nothing changes ("settles"). Values carry over from the tick before, which
## is what lets a latch hold on to a bit. Flip-Flops are the clocked memory:
## during a tick each one shows what it stored at the end of the last tick,
## and once the tick has settled it stores whatever is on its D input.
## Everything starts at 0. An input with no wire reads 0.
##
## A loop that never settles (a NOT feeding itself) is "unstable": it flips
## forever. That's an oscillator, and the run fails with an explanation.

const MAX_PASSES := 64


static func _key(id: String, port: int) -> String:
	return "%s:%d" % [id, port]


## Runs every tick of a puzzle. Same result shape as PowerSolver.evaluate.
static func evaluate(g: CircuitGraph, level) -> Dictionary:
	var bits := {} # output port key -> 0/1, carried from tick to tick
	var stored := {} # flip-flop id -> stored bit
	for id in g.user_blocks():
		if g.blocks[id]["type"] == "dff":
			stored[id] = 0
	var feed := _feeds(g)
	var moments: Array = []
	var output: Array = []
	var any_unstable := false
	for spec in level.source_specs:
		var row := _row_bits(spec, g.n_src)
		var m := _tick(g, level, row, bits, stored, feed)
		moments.append(m)
		output.append(m["result"])
		any_unstable = any_unstable or m["unstable"]
	var slots: Array = []
	var all_ok: bool = output.size() == level.goal.size() and not any_unstable
	for k in maxi(output.size(), level.goal.size()):
		var ok: bool = k < output.size() and k < level.goal.size() and (output[k] as Bead).key() == (level.goal[k] as Bead).key()
		ok = ok and k < moments.size() and not moments[k]["unstable"]
		slots.append(ok)
		all_ok = all_ok and ok
	return {"memory": true, "moments": moments, "output": output, "slots": slots, "success": all_ok,
		"insts": [], "dropped": 0, "unstable": any_unstable}


## The order gates are worked out in: each after the gates that feed it,
## walking back from the GOAL and then from each flip-flop's input, with loops
## cut where they come round again. It follows the wiring alone, so the same
## circuit gives the same answer whatever order its parts were placed in.
static func _order(g: CircuitGraph, feed: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	var roots: Array = [CircuitGraph.GOAL]
	var n := 0
	while n < roots.size():
		_visit(g, feed, roots[n], seen, out, roots)
		n += 1
	for id in g.user_blocks(): # parts that reach neither the GOAL nor a flip-flop
		if not seen.has(id) and g.blocks[id]["type"] != "dff":
			out.append(id)
	return out


static func _visit(g: CircuitGraph, feed: Dictionary, id: String, seen: Dictionary, out: Array, roots: Array) -> void:
	var n_in: int = g.n_goal if id == CircuitGraph.GOAL else BlockDefs.n_in(g.blocks[id]["type"])
	for p in n_in:
		var src: String = feed.get(_key(id, p), "")
		if src == "":
			continue
		var from := src.get_slice(":", 0)
		if from == CircuitGraph.SRC or seen.has(from) or not g.blocks.has(from):
			continue
		seen[from] = true
		if g.blocks[from]["type"] == "dff":
			roots.append(from) # its output is stored: its input is worked out later
			continue
		_visit(g, feed, from, seen, out, roots)
		out.append(from)


## Which output port feeds each input port: "id:in" -> "id:out" key.
static func _feeds(g: CircuitGraph) -> Dictionary:
	var feed := {}
	for w in g.wires:
		feed[_key(w["to"], w["tp"])] = _key(w["from"], w["fp"])
	return feed


## One IN-strip row as bits, one per INPUT socket.
static func _row_bits(spec, n: int) -> Array:
	var out: Array = []
	if spec is Array:
		for c in spec:
			out.append(_cell_value(str(c)))
	else:
		out.append(_cell_value(str(spec)))
	while out.size() < n:
		out.append(0)
	return out


## A bit ("1" or "0"), or a whole word as its number ("W9" is 9).
static func _cell_value(c: String) -> int:
	if c.begins_with("W"):
		return int(c.substr(1))
	return 1 if c == "1" else 0


static func _tick(g: CircuitGraph, level, row: Array, bits: Dictionary, stored: Dictionary, feed: Dictionary) -> Dictionary:
	for k in row.size():
		bits[_key(CircuitGraph.SRC, k)] = row[k]
	var shown := stored.duplicate() # what each flip-flop shows this tick
	for id in stored:
		bits[_key(id, 0)] = stored[id]
	var read := func(id: String, port: int) -> int:
		var src: String = feed.get(_key(id, port), "")
		return int(bits.get(src, 0)) if src != "" else 0
	var order := _order(g, feed)
	var unstable := true
	for pass_n in MAX_PASSES:
		var changed := false
		for id in order:
			var t: String = g.blocks[id]["type"]
			var outs: Array = []
			match t:
				"dff":
					continue
				"not":
					outs = [1 - read.call(id, 0)]
				"branch":
					var v: int = read.call(id, 0)
					outs = [v, v]
				_:
					if BlockDefs.is_chip(t):
						var cin: Array = []
						for p in BlockDefs.n_in(t):
							cin.append(read.call(id, p))
						outs = BlockDefs.chip_out(t, cin)
					else:
						outs = [BlockDefs.gate(t, read.call(id, 0), read.call(id, 1))]
			for p in outs.size():
				var k := _key(id, p)
				if int(bits.get(k, 0)) != outs[p]:
					bits[k] = outs[p]
					changed = true
		if not changed:
			unstable = false
			break
	# the GOAL sockets, read once the tick has settled
	var cells: Array = []
	for j in g.n_goal:
		var gv: int = read.call(CircuitGraph.GOAL, j)
		cells.append("W%d" % gv if g.port_width(CircuitGraph.GOAL, true, j) > 0 else str(gv))
	var result: Bead = Bead.parse(cells if cells.size() > 1 else cells[0])
	# the clock edge: every flip-flop stores its D input
	for id in stored:
		stored[id] = read.call(id, 0)
	var wire_v: Array = []
	for w in g.wires:
		wire_v.append(int(bits.get(_key(w["from"], w["fp"]), 0)))
	return {"bits": bits.duplicate(), "wire_v": wire_v, "shown": shown, "stored": stored.duplicate(),
		"unstable": unstable, "result": result, "short": false}
