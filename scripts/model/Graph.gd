class_name CircuitGraph
extends RefCounted
## A circuit: blocks joined by wires, from the INPUT strip to the GOAL strip.
##
## Evaluation treats every block as a pure function from input bead streams
## to output bead streams, run in topological order. Alongside the result it
## records when and along which wire every bead travels, so the UI can
## replay the run as an animation. Pure logic with no scene dependencies,
## so it can be unit tested headless.

const SRC := "src"
const GOAL := "goal"
const START_T := 0.55 ## when the first bead leaves the INPUT strip
const GAP := 0.3 ## minimum spacing between beads leaving one port
const DELAY := 0.22 ## time a bead spends inside a streaming block

var blocks: Dictionary = {} # id -> {"type", "param", "pos": Vector2 (board coords)}
var wires: Array = [] # [{"from", "fp", "to", "tp"}]
var _next := 1
## Sockets on the INPUT and GOAL strips (Gate House puzzles have several).
var n_src := 1
var n_goal := 1
## Power Plant: a socket can take several wires (a junction), like real wiring.
var multi := false
## Logic Gates, Arithmetic and Memory: an output socket can feed several
## wires, as a real wire junction does. Every wire carries the same value. An
## input socket still takes one wire. Coding keeps one wire per socket.
var fanout := false
## Memory: wires may loop back (feedback), since that's how circuits remember.
var allow_loops := false
## Arithmetic's last puzzle: how many bits wide each INPUT and GOAL socket
## is. 0 (or no entry) is an ordinary one-bit socket; 4 takes a thick wire
## carrying a 4-bit word. Empty on every other puzzle.
var src_w: Array = []
var goal_w: Array = []


func set_io(level) -> void:
	n_src = level.n_in_ports()
	n_goal = level.n_out_ports()
	multi = level.is_power()
	fanout = level.has_fanout()
	allow_loops = level.is_memory()
	src_w = level.widths.get("in", [])
	goal_w = level.widths.get("out", [])


func ports_in(id: String) -> int:
	if id == GOAL:
		return n_goal
	return BlockDefs.n_in(blocks[id]["type"]) if blocks.has(id) else 0


func ports_out(id: String) -> int:
	if id == SRC:
		return n_src
	return BlockDefs.n_out(blocks[id]["type"]) if blocks.has(id) else 0


## How many bits wide a socket is: 0 for one bit, 4 for a 4-bit word.
func port_width(id: String, is_input: bool, port: int) -> int:
	if id == SRC or id == GOAL:
		var arr := goal_w if id == GOAL else src_w
		return int(arr[port]) if port >= 0 and port < arr.size() else 0
	return BlockDefs.port_width(blocks[id]["type"], is_input, port) if blocks.has(id) else 0


## True where the wire carries a word (it leaves a word socket): drawn thick.
func wire_width(i: int) -> int:
	var w: Dictionary = wires[i]
	return port_width(w["from"], false, w["fp"])


func _init() -> void:
	blocks[SRC] = {"type": "source", "param": "", "pos": Vector2.ZERO}
	blocks[GOAL] = {"type": "goal", "param": "", "pos": Vector2.ZERO}


# ---------------------------------------------------------------- editing

func add_block(type: String, param: String, pos: Vector2, id: String = "") -> String:
	if id == "":
		while blocks.has("b%d" % _next):
			_next += 1
		id = "b%d" % _next
		_next += 1
	blocks[id] = {"type": type, "param": param, "pos": pos}
	return id


func remove_block(id: String) -> void:
	if id == SRC or id == GOAL:
		return
	blocks.erase(id)
	wires = wires.filter(func(w): return w["from"] != id and w["to"] != id)


func clear() -> void:
	for id in user_blocks():
		blocks.erase(id)
	wires.clear()


func user_blocks() -> Array:
	var out: Array = []
	for id in blocks:
		if id != SRC and id != GOAL:
			out.append(id)
	return out


## The blocks that count towards the score: those on a wired path from INPUT to
## GOAL. Blocks left lying about, or wired up but going nowhere, change nothing,
## so they cost nothing; every block in the working circuit counts.
func scored_blocks() -> Array:
	var fwd := {SRC: true}
	var back := {GOAL: true}
	var grew := true
	while grew:
		grew = false
		for w in wires:
			if fwd.has(w["from"]) and not fwd.has(w["to"]):
				fwd[w["to"]] = true
				grew = true
			if back.has(w["to"]) and not back.has(w["from"]):
				back[w["from"]] = true
				grew = true
	var out: Array = []
	for id in user_blocks():
		# Everything that feeds the GOAL counts, even with nothing wired into
		# it: an unwired NOT is a constant 1 doing real work, and no answer may
		# be built for free from parts that never touch the INPUT.
		if back.has(id):
			out.append(id)
	return out


func count_type(t: String) -> int:
	var n := 0
	for id in blocks:
		if blocks[id]["type"] == t:
			n += 1
	return n


func wire_from(id: String, port: int) -> int:
	for i in wires.size():
		if wires[i]["from"] == id and wires[i]["fp"] == port:
			return i
	return -1


## The wires that leave an output socket. One at most, except where sockets
## fan out (the gate packs).
func wires_from(id: String, port: int) -> Array:
	var out: Array = []
	for i in wires.size():
		if wires[i]["from"] == id and wires[i]["fp"] == port:
			out.append(i)
			if not fanout:
				break
	return out


func wire_to(id: String, port: int) -> int:
	for i in wires.size():
		if wires[i]["to"] == id and wires[i]["tp"] == port:
			return i
	return -1


## True if `b` can be reached from `a` by following wires.
func reaches(a: String, b: String) -> bool:
	var stack: Array = [a]
	var seen := {}
	while not stack.is_empty():
		var n: String = stack.pop_back()
		if n == b:
			return true
		if seen.has(n):
			continue
		seen[n] = true
		for w in wires:
			if w["from"] == n:
				stack.append(w["to"])
	return false


## "" if the wire is allowed, otherwise the reason it is not.
## "width": a thick word wire and a one-bit socket (or the other way round)
## do not fit each other. "loop": the wire would feed a part back into itself.
func can_connect(from: String, fp: int, to: String, tp: int) -> String:
	if port_width(from, false, fp) != port_width(to, true, tp):
		return "width"
	if allow_loops:
		return ""
	if from == to or reaches(to, from):
		return "loop"
	return ""


## Each port holds at most one wire, so connecting replaces older wires.
## In circuits (multi) sockets are junctions: wires add up instead. In the
## gate packs (fanout) only the input end is replaced.
func connect_ports(from: String, fp: int, to: String, tp: int) -> void:
	if multi:
		wires = wires.filter(func(w): return not (w["from"] == from and w["fp"] == fp and w["to"] == to and w["tp"] == tp))
	elif fanout:
		# an output may feed many inputs; an input listens to one output only
		wires = wires.filter(func(w): return not (w["to"] == to and w["tp"] == tp))
	else:
		wires = wires.filter(func(w): return not ((w["from"] == from and w["fp"] == fp) or (w["to"] == to and w["tp"] == tp)))
	wires.append({"from": from, "fp": fp, "to": to, "tp": tp})


func wires_at(id: String, is_input: bool, port: int) -> int:
	var n := 0
	for w in wires:
		if (is_input and w["to"] == id and w["tp"] == port) or (not is_input and w["from"] == id and w["fp"] == port):
			n += 1
	return n


func topo_order() -> Array:
	var indeg := {}
	for id in blocks:
		indeg[id] = 0
	for w in wires:
		indeg[w["to"]] += 1
	var queue: Array = []
	for id in blocks:
		if indeg[id] == 0:
			queue.append(id)
	var out: Array = []
	while not queue.is_empty():
		var n: String = queue.pop_front()
		out.append(n)
		for w in wires:
			if w["from"] == n:
				indeg[w["to"]] -= 1
				if indeg[w["to"]] == 0:
					queue.append(w["to"])
	return out if out.size() == blocks.size() else []


# ------------------------------------------------------------- evaluation

## Runs the circuit.
## `travel` maps wire index -> seconds a bead takes to cross it (visual only).
## Returns {"error": "loop"} or a result with:
##   output: Array[Bead] that reached the goal, in order
##   slots: Array[bool], per goal slot, whether it is correct
##   dropped: number of beads discarded at unconnected ports (allowed: like
##            a value a program never uses, they are simply thrown away)
##   success: bool
##   insts: per bead instance {bead, spawn, spawn_port, spawn_t, src, events, end}
func evaluate(source: Array, goal: Array, travel: Dictionary = {}) -> Dictionary:
	var order := topo_order()
	if order.is_empty():
		return {"error": "loop"}

	var insts: Array = []
	var inputs := {}
	for id in blocks:
		var ports: Array = []
		for k in ports_in(id):
			ports.append([])
		inputs[id] = ports
	var output: Array = []
	var dropped := 0

	for id in order:
		var type: String = blocks[id]["type"]
		var param: String = blocks[id]["param"]
		var ins: Array = inputs[id]
		var outs: Array = []
		for k in ports_out(id):
			outs.append([])

		match type:
			"source":
				for k in source.size():
					var sb: Bead = source[k]
					if n_src > 1:
						# each socket carries one column of the row (A, B, C...)
						var cells := sb.as_cells()
						for j in n_src:
							var part := Bead.from_cell(cells[j]) if j < cells.size() else Bead.bit(0)
							insts.append(_inst(part, SRC, k))
							insts[insts.size() - 1]["spawn_port"] = j
							outs[j].append({"i": insts.size() - 1, "ready": START_T + k * GAP})
					else:
						insts.append(_inst(sb, SRC, k))
						outs[0].append({"i": insts.size() - 1, "ready": START_T + k * GAP})
			"goal":
				if n_goal == 1:
					for item in ins[0]:
						insts[item["i"]]["end"] = {"kind": "goal", "slot": output.size(), "t": item["t"]}
						output.append(insts[item["i"]]["bead"])
				else:
					# one result row per step: the k-th bead from every socket
					var rows := 0
					for p in n_goal:
						rows = maxi(rows, (ins[p] as Array).size())
					for k in rows:
						var cells: Array = []
						var last_p := -1
						var last_t := -INF
						for p in n_goal:
							if k < (ins[p] as Array).size():
								var item: Dictionary = ins[p][k]
								cells.append((insts[item["i"]]["bead"] as Bead).as_cells()[0])
								if item["t"] >= last_t:
									last_t = item["t"]
									last_p = p
							else:
								cells.append({"c": "grey", "v": -1})
						for p in n_goal:
							if k < (ins[p] as Array).size():
								var item: Dictionary = ins[p][k]
								# the last part to arrive completes the slot; the others merge into it
								insts[item["i"]]["end"] = {"kind": "goal" if p == last_p else "merge", "slot": k, "t": item["t"]}
						output.append(Bead.row(cells))
			"if":
				for item in ins[0]:
					var p := 0 if BlockDefs.test(param, insts[item["i"]]["bead"]) else 1
					outs[p].append(_ready(item))
			"counter":
				var n := BlockDefs.param_int(param)
				for k in ins[0].size():
					outs[0 if k < n else 1].append(_ready(ins[0][k]))
			"split":
				for k in ins[0].size():
					outs[k % 2].append(_ready(ins[0][k]))
			"join":
				for port in 2:
					for item in ins[port]:
						outs[0].append(_ready(item))
			"zip":
				var a: Array = ins[0]
				var c: Array = ins[1]
				for k in maxi(a.size(), c.size()):
					if k < a.size():
						outs[0].append(_ready(a[k]))
					if k < c.size():
						outs[0].append(_ready(c[k]))
			"reverse":
				var tt := _latest(ins[0]) + DELAY
				for k in range(ins[0].size() - 1, -1, -1):
					outs[0].append({"i": ins[0][k]["i"], "ready": tt})
			"sort":
				var items: Array = []
				for k in ins[0].size():
					var i: int = ins[0][k]["i"]
					items.append({"i": i, "k": BlockDefs.sort_key(param, insts[i]["bead"]), "n": k})
				items.sort_custom(func(x, y): return x["k"] < y["k"] or (x["k"] == y["k"] and x["n"] < y["n"]))
				var tt := _latest(ins[0]) + DELAY
				for item in items:
					outs[0].append({"i": item["i"], "ready": tt})
			"repeat":
				var n := BlockDefs.param_int(param)
				for item in ins[0]:
					outs[0].append(_ready(item))
					for c in n - 1:
						insts.append(_inst((insts[item["i"]]["bead"] as Bead).clone(), id, -1))
						outs[0].append({"i": insts.size() - 1, "ready": item["t"] + DELAY})

			"discard":
				for item in ins[0]:
					if BlockDefs.discards(param, insts[item["i"]]["bead"]):
						insts[item["i"]]["end"] = {"kind": "bin", "block": id, "t": item["t"]}
					else:
						outs[0].append(_ready(item))
			"slice":
				var keep := BlockDefs.slice_indices(param, ins[0].size())
				for k in ins[0].size():
					if k in keep:
						outs[0].append(_ready(ins[0][k]))
					else:
						_absorb(insts, ins[0][k], id)
			"unique":
				var seen := {}
				for item in ins[0]:
					var key := (insts[item["i"]]["bead"] as Bead).key()
					if seen.has(key):
						_absorb(insts, item, id)
					else:
						seen[key] = true
						outs[0].append(_ready(item))
			"measure":
				var beads: Array[Bead] = []
				for item in ins[0]:
					beads.append(insts[item["i"]]["bead"])
					_absorb(insts, item, id)
				# with nothing wired in there is nothing to measure: no free 0
				var made := _measure(param, beads) if wire_to(id, 0) >= 0 else null
				if made != null:
					insts.append(_inst(made, id, -1))
					outs[0].append({"i": insts.size() - 1, "ready": _latest(ins[0]) + DELAY})
			"map", "lookup", "get", "enumerate":
				for k in ins[0].size():
					var item: Dictionary = ins[0][k]
					var b: Bead = insts[item["i"]]["bead"]
					var made: Bead
					match type:
						"map":
							made = BlockDefs.mapped(param, b)
						"lookup":
							made = b.clone()
							var d := BlockDefs.dict_of(param)
							if not b.is_row() and d.has(b.color):
								made.value = d[b.color]
						"get":
							made = b.clone()
							var f := BlockDefs.field_index(param.get_slice(":", 1))
							if b.is_row() and f < b.cells.size():
								made = Bead.from_cell(b.cells[f])
						"enumerate":
							made = Bead.row([{"c": "grey", "v": k}] + b.as_cells())
					_absorb(insts, item, id)
					insts.append(_inst(made, id, -1))
					outs[0].append({"i": insts.size() - 1, "ready": item["t"] + DELAY})
			"not":
				for item in ins[0]:
					var b: Bead = insts[item["i"]]["bead"]
					_absorb(insts, item, id)
					insts.append(_inst(Bead.bit(BlockDefs.gate("not", b.bit_value(), 0)), id, -1))
					outs[0].append({"i": insts.size() - 1, "ready": item["t"] + DELAY})
			"and", "or", "xor", "nand", "nor":
				# bit k of A meets bit k of B, in lock-step
				var a: Array = ins[0]
				var c: Array = ins[1]
				for k in maxi(a.size(), c.size()):
					if k < a.size() and k < c.size():
						var v := BlockDefs.gate(type, (insts[a[k]["i"]]["bead"] as Bead).bit_value(), (insts[c[k]["i"]]["bead"] as Bead).bit_value())
						_absorb(insts, a[k], id)
						_absorb(insts, c[k], id)
						insts.append(_inst(Bead.bit(v), id, -1))
						outs[0].append({"i": insts.size() - 1, "ready": maxf(a[k]["t"], c[k]["t"]) + DELAY})
					else:
						_absorb(insts, a[k] if k < a.size() else c[k], id)
			"ha", "add", "add4":
				# a chip: bit k of every input meets, and one bit leaves each output
				# (on a word socket, a whole word arrives or leaves as one number)
				var longest := 0
				var shortest := 1 << 30
				for port in ins:
					longest = maxi(longest, (port as Array).size())
					shortest = mini(shortest, (port as Array).size())
				for k in longest:
					var t_in := 0.0
					var bits_in: Array = []
					for pi in ins.size():
						var port: Array = ins[pi]
						if k < port.size():
							_absorb(insts, port[k], id)
							t_in = maxf(t_in, port[k]["t"])
							var b_in: Bead = insts[port[k]["i"]]["bead"]
							bits_in.append(maxi(b_in.value, 0) if BlockDefs.port_width(type, true, pi) > 0 else b_in.bit_value())
					if k >= shortest:
						continue
					var made_bits := BlockDefs.chip_out(type, bits_in)
					for p in outs.size():
						insts.append(_inst(Bead.word(made_bits[p]) if BlockDefs.port_width(type, false, p) > 0 else Bead.bit(made_bits[p]), id, -1))
						insts[insts.size() - 1]["spawn_port"] = p
						outs[p].append({"i": insts.size() - 1, "ready": t_in + DELAY})
			"branch":
				for item in ins[0]:
					outs[0].append(_ready(item))
					insts.append(_inst((insts[item["i"]]["bead"] as Bead).clone(), id, -1))
					insts[insts.size() - 1]["spawn_port"] = 1
					outs[1].append({"i": insts.size() - 1, "ready": item["t"] + DELAY})
			"make":
				var a: Array = ins[0]
				var c: Array = ins[1]
				for k in maxi(a.size(), c.size()):
					if k < a.size() and k < c.size():
						var obj := Bead.row((insts[a[k]["i"]]["bead"] as Bead).as_cells() + (insts[c[k]["i"]]["bead"] as Bead).as_cells())
						_absorb(insts, a[k], id)
						_absorb(insts, c[k], id)
						insts.append(_inst(obj, id, -1))
						outs[0].append({"i": insts.size() - 1, "ready": maxf(a[k]["t"], c[k]["t"]) + DELAY})
					else:
						# like Python's zip(), leftovers without a partner are dropped
						_absorb(insts, a[k] if k < a.size() else c[k], id)

		# Send each output stream down its wire, one bead at a time. Where a
		# socket fans out, a copy of the bead sets off down every other wire
		# at the same moment: a junction puts the same value on each of them.
		for p in outs.size():
			var leaving := wires_from(id, p)
			var last := -INF
			for item in outs[p]:
				var tt: float = maxf(item["ready"], last + GAP)
				last = tt
				var inst: Dictionary = insts[item["i"]]
				if inst["spawn"] == id and (inst["events"] as Array).is_empty():
					inst["spawn_t"] = tt
				if leaving.is_empty():
					inst["end"] = {"kind": "drop", "block": id, "port": p, "t": tt}
					dropped += 1
					continue
				for n in leaving.size():
					var wi: int = leaving[n]
					var i: int = item["i"]
					if n > 0:
						var copy := _inst((inst["bead"] as Bead).clone(), id, -1)
						copy["spawn_port"] = p
						copy["spawn_t"] = tt
						copy["fan"] = true
						insts.append(copy)
						i = insts.size() - 1
					var dur: float = travel.get(wi, 0.6)
					insts[i]["events"].append({"wire": wi, "t0": tt, "t1": tt + dur})
					var w: Dictionary = wires[wi]
					var target: Array = inputs[w["to"]]
					if w["tp"] < target.size():
						target[w["tp"]].append({"i": i, "t": tt + dur})

	var slots: Array = []
	var all_ok := output.size() == goal.size()
	for k in maxi(output.size(), goal.size()):
		var ok: bool = k < output.size() and k < goal.size() and (output[k] as Bead).key() == (goal[k] as Bead).key()
		slots.append(ok)
		if not ok:
			all_ok = false
	return {
		"insts": insts, "output": output, "slots": slots, "dropped": dropped,
		"success": all_ok,
	}


static func _inst(bead: Bead, spawn: String, src_index: int) -> Dictionary:
	return {"bead": bead, "spawn": spawn, "spawn_port": 0, "spawn_t": 0.0, "src": src_index, "events": [], "end": {}}


## The bead is used up inside a block (it becomes part of something new).
static func _absorb(insts: Array, item: Dictionary, block: String) -> void:
	insts[item["i"]]["end"] = {"kind": "absorb", "block": block, "t": item["t"]}


static func _measure(param: String, beads: Array[Bead]) -> Bead:
	match param:
		"len":
			return Bead.number(beads.size())
		"sum":
			var total := 0
			for b in beads:
				total += maxi(b.value, 0)
			return Bead.number(total)
		"max", "min":
			if beads.is_empty():
				return null
			var best: Bead = beads[0]
			for b in beads:
				var kb := BlockDefs.sort_key("value", b)
				var kbest := BlockDefs.sort_key("value", best)
				if (param == "max" and kb > kbest) or (param == "min" and kb < kbest):
					best = b
			return best.clone()
	return null


static func _ready(item: Dictionary) -> Dictionary:
	return {"i": item["i"], "ready": item["t"] + DELAY}


static func _latest(items: Array) -> float:
	var t := 0.0
	for item in items:
		t = maxf(t, item["t"])
	return t


# ---------------------------------------------------------- serialisation

func to_dict() -> Dictionary:
	var bl: Array = []
	for id in user_blocks():
		var b: Dictionary = blocks[id]
		bl.append({"id": id, "type": b["type"], "param": b["param"], "x": b["pos"].x, "y": b["pos"].y})
	var wl: Array = []
	for w in wires:
		wl.append([w["from"], w["fp"], w["to"], w["tp"]])
	return {"blocks": bl, "wires": wl}


static func from_dict(d: Dictionary) -> CircuitGraph:
	var g := CircuitGraph.new()
	for b in d.get("blocks", []):
		if BlockDefs.DEFS.has(b["type"]):
			g.add_block(b["type"], str(b.get("param", "")), Vector2(b.get("x", 0.0), b.get("y", 0.0)), str(b["id"]))
	for w in d.get("wires", []):
		var from := str(w[0])
		var to := str(w[2])
		if g.blocks.has(from) and g.blocks.has(to):
			g.wires.append({"from": from, "fp": int(w[1]), "to": to, "tp": int(w[3])})
	return g
