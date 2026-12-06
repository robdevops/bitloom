class_name PowerSolver
extends RefCounted
## The Power Plant's physics: a DC circuit solver.
##
## The INPUT socket is the battery's + terminal and the GOAL socket its -
## terminal. Wires are ideal (zero ohms), so every group of joined terminals
## is one electrical node. Bulbs, resistors and relay coils are resistors;
## closed switches and relay contacts are nearly zero ohms; open ones are
## gaps. Node voltages come from nodal analysis (Kirchhoff's current law,
## solved with Gaussian elimination), and every current from Ohm's law.
## Relays are settled by iterating: a coil's current decides its contact.
## Diodes, LEDs and transistors settle the same way: a diode conducts while
## current runs forwards through it, and a transistor conducts while its gate
## sits above half the battery's voltage (the gate itself takes no current).
## A circuit that keeps flipping (a buzzer: a relay that cuts its own coil) never
## settles. That step is marked "unstable" and fails, like a short circuit.
##
## Every step is solved on its own, starting with every relay at rest. Nothing
## carries over from the step before, so a relay cannot hold itself on from one
## step to the next. That keeps the rows of a truth table independent of order.
##
## Each step ("moment") of a puzzle sets the switches from one INPUT-strip row,
## and the bulbs' brightness is compared with the GOAL strip.

const CLOSED_OHMS := 0.01 ## a closed switch or contact: a very small resistance
const SHORT_AMPS := 20.0 ## more than this from the battery is a short circuit
const LIT_WATTS := 3.0 ## a 6 ohm bulb at about 0.7 A or more is fully lit
const DIM_WATTS := 0.25 ## at about 0.2 A or more it glows dimly
const PULL_AMPS := 0.25 ## a relay coil needs this much current to pull in
const GATE_ON := 0.5 ## a transistor conducts with its gate above this share of the battery
const PASSES := 24 ## tries at settling relays, diodes and transistors
const LEAK := 1e-9 ## keeps the maths solvable when part of a circuit is left dangling


## Runs every moment of a puzzle. Same result shape as CircuitGraph.evaluate,
## plus "moments" for the animation.
static func evaluate(g: CircuitGraph, level) -> Dictionary:
	var moments: Array = []
	var output: Array = []
	var any_short := false
	var any_unstable := false
	for spec in level.source_specs:
		var m := solve(g, level, switches_of(level, Bead.parse(spec)))
		moments.append(m)
		any_short = any_short or m["short"]
		any_unstable = any_unstable or m["unstable"]
		output.append(m["result"])
	var slots: Array = []
	var all_ok: bool = output.size() == level.goal.size() and not any_short and not any_unstable
	for k in maxi(output.size(), level.goal.size()):
		var ok: bool = k < output.size() and k < level.goal.size() and (output[k] as Bead).key() == (level.goal[k] as Bead).key()
		ok = ok and k < moments.size() and not moments[k]["short"] and not moments[k]["unstable"]
		slots.append(ok)
		all_ok = all_ok and ok
	return {"power": true, "moments": moments, "output": output, "slots": slots, "success": all_ok,
		"insts": [], "dropped": 0, "short": any_short, "unstable": any_unstable}


## Which switches are on in one INPUT-strip row: {"A": 1, "B": 0}.
static func switches_of(level, row: Bead) -> Dictionary:
	var out := {}
	var cells := row.as_cells()
	for k in level.inputs.size():
		out[level.inputs[k]] = 1 if k < cells.size() and int(cells[k]["v"]) == 1 else 0
	return out


## Solves the circuit for one moment.
## Returns {short, unstable, bright: {id: state}, amps: {id: A}, volts: {id: [Vin, Vout]},
##          closed: {id: bool}, wire_v: Array (NAN = not connected), wire_i: Array, battery_i, result: Bead}
static func solve(g: CircuitGraph, level, on: Dictionary) -> Dictionary:
	var ids: Array = g.user_blocks()
	# relay contacts start where an unpowered relay leaves them, then settle
	var contact := {}
	for id in ids:
		match g.blocks[id]["type"]:
			"relay":
				contact[id] = g.blocks[id]["param"] == "relay=NC"
			"diode", "led", "transistor":
				contact[id] = false # conducting or not
	var s := {}
	var settled := false
	for pass_n in PASSES:
		s = _solve_once(g, level, on, contact)
		# + wired straight to -: no part can change that, so stop here. Any
		# other short may only be a state on the way, so keep settling.
		if is_inf(s["battery_i"]):
			settled = true
			break
		var before := contact.duplicate()
		var changed := false
		for id in contact:
			var want := false
			match g.blocks[id]["type"]:
				"relay":
					# the margin keeps coils in one series loop in agreement:
					# the leak makes their currents differ by a few billionths
					var pulled: bool = absf(s["coil"].get(id, 0.0)) >= PULL_AMPS - 1e-6
					want = pulled != (g.blocks[id]["param"] == "relay=NC")
				"transistor":
					want = float(s["gate_v"].get(id, 0.0)) > level.battery * GATE_ON
				_:
					# a diode keeps conducting while current runs forwards, and
					# starts when the voltage across it pushes forwards
					if contact[id]:
						want = float(s["amps"].get(id, 0.0)) > -1e-6
					else:
						want = float(s["across"].get(id, 0.0)) > 0.01
			if want != contact[id]:
				contact[id] = want
				changed = true
		if not changed:
			settled = true
			break
		if pass_n == PASSES - 1:
			# out of tries: show the state that was just solved, not the next flip
			contact = before
	# it never came to rest: the parts keep switching each other on and off
	s["unstable"] = not settled
	s["contact"] = contact
	# bulbs and the result bead
	var bright := {}
	for id in ids:
		var t: String = g.blocks[id]["type"]
		if t == "transistor":
			s["closed"][id] = contact[id] and not s["short"]
		elif t == "diode" or t == "led":
			# with a loose end it carries nothing, so it is not conducting
			s["closed"][id] = contact[id] and not s["short"] and absf(s["amps"].get(id, 0.0)) > 1e-6
		if t in BlockDefs.LAMPS:
			var amps: float = 0.0 if s["short"] else absf(s["amps"].get(id, 0.0))
			var watts := amps * amps * BlockDefs.ohms(t, "")
			bright[id] = "lit" if watts >= LIT_WATTS else ("dim" if watts >= DIM_WATTS else "unlit")
	s["bright"] = bright
	var cells: Array = []
	for name in level.outputs:
		var best := "unlit"
		for id in bright:
			if g.blocks[id]["param"] == name:
				if bright[id] == "lit" or (bright[id] == "dim" and best == "unlit"):
					best = bright[id]
		cells.append(best)
	if cells.size() == 1:
		s["result"] = Bead.bulb(cells[0])
	else:
		var row: Array = []
		for c in cells:
			row.append({"c": c, "v": -1})
		s["result"] = Bead.row(row)
	return s


static func _key(id: String, is_input: bool, port: int) -> String:
	if id == CircuitGraph.SRC:
		return "+"
	if id == CircuitGraph.GOAL:
		return "-"
	return "%s:%s%d" % [id, "i" if is_input else "o", port]


## The wires a short circuit runs along: the path from + to - that meets no
## resistance (wires, closed switches and contacts, a transistor that is on).
## Found by joining everything with next to no resistance and then cutting
## off the dead ends, so side branches that carry nothing are left out.
static func _short_wires(g: CircuitGraph, parts: Array) -> Array:
	var edges: Array = [] # [terminal, terminal, wire index or -1 for a part]
	for i in g.wires.size():
		var w: Dictionary = g.wires[i]
		var a := "+" if w["from"] == CircuitGraph.SRC else _key(w["from"], false, w["fp"])
		var b := "-" if w["to"] == CircuitGraph.GOAL else _key(w["to"], true, w["tp"])
		edges.append([a, b, i])
	for part in parts:
		if float(part[4]) <= CLOSED_OHMS * 2.0:
			edges.append([part[2], part[3], -1])
	var alive: Array = []
	for e in edges:
		alive.append(true)
	var cut := true
	while cut:
		cut = false
		var degree := {}
		for k in edges.size():
			if alive[k]:
				for t in [edges[k][0], edges[k][1]]:
					degree[t] = int(degree.get(t, 0)) + 1
		for k in edges.size():
			if not alive[k]:
				continue
			for t in [edges[k][0], edges[k][1]]:
				if t != "+" and t != "-" and int(degree[t]) == 1:
					alive[k] = false
					cut = true
	var out: Array = []
	for k in edges.size():
		if alive[k] and int(edges[k][2]) >= 0:
			out.append(edges[k][2])
	return out


static func _find(uf: Dictionary, k: String) -> String:
	if not uf.has(k):
		uf[k] = k
	while uf[k] != k:
		uf[k] = uf[uf[k]]
		k = uf[k]
	return k


static func _solve_once(g: CircuitGraph, level, on: Dictionary, contact: Dictionary) -> Dictionary:
	var uf := {}
	_find(uf, "+")
	_find(uf, "-")
	for w in g.wires:
		var a := _find(uf, _key(w["from"], false, w["fp"]))
		var b := _find(uf, _key(w["to"], true, w["tp"]))
		if a != b:
			uf[a] = b
	# parts as resistors between terminals: [block id, part, in terminal, out terminal, ohms]
	var parts: Array = []
	# terminals whose voltage is needed even when nothing conducts there: a
	# transistor's gate, and both ends of a diode that is blocking
	var sensed: Array = []
	for id in g.user_blocks():
		var t: String = g.blocks[id]["type"]
		var p: String = g.blocks[id]["param"]
		match t:
			"bulb", "resistor":
				parts.append([id, "main", _key(id, true, 0), _key(id, false, 0), BlockDefs.ohms(t, p)])
			"switch":
				if on.get(p.substr(3), 0) == 1:
					parts.append([id, "main", _key(id, true, 0), _key(id, false, 0), CLOSED_OHMS])
			"relay":
				parts.append([id, "coil", _key(id, true, 0), _key(id, false, 0), BlockDefs.COIL_OHMS])
				if contact.get(id, false):
					parts.append([id, "contact", _key(id, true, 1), _key(id, false, 1), CLOSED_OHMS])
			"diode", "led":
				sensed.append(_key(id, true, 0))
				sensed.append(_key(id, false, 0))
				if contact.get(id, false):
					parts.append([id, "main", _key(id, true, 0), _key(id, false, 0), CLOSED_OHMS if t == "diode" else BlockDefs.LED_OHMS])
			"transistor":
				for term in [_key(id, true, 0), _key(id, true, 1), _key(id, false, 0)]:
					sensed.append(term)
				if contact.get(id, false):
					parts.append([id, "main", _key(id, true, 1), _key(id, false, 0), CLOSED_OHMS])
	var plus := _find(uf, "+")
	var minus := _find(uf, "-")
	var out := {"short": false, "amps": {}, "coil": {}, "volts": {}, "closed": {}, "wire_v": [], "wire_i": [], "battery_i": 0.0,
		"gate_v": {}, "across": {}}
	for id in g.user_blocks():
		if g.blocks[id]["type"] == "switch":
			out["closed"][id] = on.get(str(g.blocks[id]["param"]).substr(3), 0) == 1
	if plus == minus:
		# a bare wire from + to -: all the current takes the easy way round
		out["short"] = true
		out["battery_i"] = INF
		for w in g.wires:
			out["wire_v"].append(NAN)
			out["wire_i"].append(SHORT_AMPS)
		out["short_wires"] = _short_wires(g, parts)
		return out

	# number the unknown nodes (everything but + and -)
	var index := {}
	var roots: Array = []
	for part in parts:
		for term in [part[2], part[3]]:
			var r := _find(uf, term)
			if r != plus and r != minus and not index.has(r):
				index[r] = roots.size()
				roots.append(r)
	for term in sensed:
		var r := _find(uf, term)
		if r != plus and r != minus and not index.has(r):
			index[r] = roots.size()
			roots.append(r)
	var n := roots.size()
	var mat: Array = []
	var rhs: Array = []
	for i in n:
		var row: Array = []
		row.resize(n)
		row.fill(0.0)
		row[i] = LEAK
		mat.append(row)
		rhs.append(0.0)
	var vbat: float = level.battery
	for part in parts:
		var a := _find(uf, part[2])
		var b := _find(uf, part[3])
		if a == b:
			continue
		var gk: float = 1.0 / float(part[4])
		for pair in [[a, b], [b, a]]:
			var x: String = pair[0]
			var y: String = pair[1]
			if not index.has(x):
				continue
			var i: int = index[x]
			mat[i][i] += gk
			if index.has(y):
				mat[i][index[y]] -= gk
			elif y == plus:
				rhs[i] += gk * vbat
	var sol := _gauss(mat, rhs)
	var volt := func(r: String) -> float:
		if r == plus:
			return vbat
		if r == minus:
			return 0.0
		return sol[index[r]] if index.has(r) else NAN

	# which nodes are joined to the battery at all (for the voltage tags)
	var live := {plus: true, minus: true}
	var grew := true
	while grew:
		grew = false
		for part in parts:
			var a := _find(uf, part[2])
			var b := _find(uf, part[3])
			if live.has(a) != live.has(b):
				live[a] = true
				live[b] = true
				grew = true

	for part in parts:
		var a := _find(uf, part[2])
		var b := _find(uf, part[3])
		var va: float = volt.call(a)
		var vb: float = volt.call(b)
		var amps := 0.0 if a == b else (va - vb) / float(part[4])
		if part[1] == "coil":
			out["coil"][part[0]] = amps
		else:
			out["amps"][part[0]] = amps
		out["volts"][part[0] + (":c" if part[1] == "coil" else "")] = [va, vb]
		if a == plus:
			out["battery_i"] += amps
		elif b == plus:
			out["battery_i"] -= amps
	out["short"] = absf(out["battery_i"]) > SHORT_AMPS
	for id in g.user_blocks():
		var t: String = g.blocks[id]["type"]
		if t == "transistor":
			out["gate_v"][id] = volt.call(_find(uf, _key(id, true, 0)))
		elif t == "diode" or t == "led":
			var dv: float = volt.call(_find(uf, _key(id, true, 0))) - volt.call(_find(uf, _key(id, false, 0)))
			out["across"][id] = dv
	# what a multimeter would read at each part's two ends (black probe on -):
	# open switches and contacts too, since that's where a meter shows the gap
	var term_v := {}
	for id in g.user_blocks():
		var t: String = g.blocks[id]["type"]
		# [suffix, input socket, output socket] for each path through the part
		var pairs: Array = [["", 0, 0]]
		if t == "relay":
			pairs = [[":c", 0, 0], [":k", 1, 1]]
		elif t == "transistor":
			pairs = [["", 1, 0], [":g", 0, 0]]
		for pr in pairs:
			var vs: Array = []
			for is_in in [true, false]:
				var r := _find(uf, _key(id, is_in, pr[1] if is_in else pr[2]))
				vs.append(volt.call(r) if live.has(r) and (index.has(r) or r == plus or r == minus) else NAN)
			term_v[id + pr[0]] = vs
	out["term_v"] = term_v
	for w in g.wires:
		var r := _find(uf, _key(w["from"], false, w["fp"]))
		out["wire_v"].append(volt.call(r) if live.has(r) and (index.has(r) or r == plus or r == minus) else NAN)
	out["wire_i"] = _wire_currents(g, parts, out["amps"], out["coil"], out["battery_i"])
	if out["short"]:
		out["short_wires"] = _short_wires(g, parts)
	return out


## The current along each wire. Every terminal takes or gives current (a part
## draws its current in at one end and lets it out at the other; the battery
## pushes it out of + and takes it back at -), and the wires must carry it
## between them. Peeling wires off from the ends of each chain gives each
## wire's share exactly, so a wire to an open switch carries nothing. Wires
## that close a loop of plain wire share nothing (0).
static func _wire_currents(g: CircuitGraph, parts: Array, amps: Dictionary, coil: Dictionary, battery_i: float) -> Array:
	var inj := {"+": battery_i, "-": -battery_i}
	for part in parts:
		var i: float = coil.get(part[0], 0.0) if part[1] == "coil" else amps.get(part[0], 0.0)
		inj[part[2]] = inj.get(part[2], 0.0) - i
		inj[part[3]] = inj.get(part[3], 0.0) + i
	var ends: Array = [] # per wire: [from terminal, to terminal]
	var edges := {} # terminal -> wire indexes still to settle
	for k in g.wires.size():
		var w: Dictionary = g.wires[k]
		var a := _key(w["from"], false, w["fp"])
		var b := _key(w["to"], true, w["tp"])
		ends.append([a, b])
		if a == b:
			continue
		for t in [a, b]:
			if not edges.has(t):
				edges[t] = []
			edges[t].append(k)
	var flow: Array = []
	flow.resize(g.wires.size())
	flow.fill(0.0)
	var grew := true
	while grew:
		grew = false
		for t in edges.keys():
			var list: Array = edges[t]
			if list.size() != 1:
				continue
			var k: int = list[0]
			var other: String = ends[k][1] if ends[k][0] == t else ends[k][0]
			var push: float = inj.get(t, 0.0)
			flow[k] = absf(push)
			inj[other] = inj.get(other, 0.0) + push
			inj[t] = 0.0
			list.clear()
			(edges[other] as Array).erase(k)
			grew = true
	return flow


## Solves mat * x = rhs (partial pivoting). Tiny systems, so plain arrays are fine.
static func _gauss(mat: Array, rhs: Array) -> Array:
	var n := rhs.size()
	var a: Array = []
	for i in n:
		var row: Array = (mat[i] as Array).duplicate()
		row.append(rhs[i])
		a.append(row)
	for c in n:
		var piv := c
		for r in range(c + 1, n):
			if absf(a[r][c]) > absf(a[piv][c]):
				piv = r
		var tmp = a[c]
		a[c] = a[piv]
		a[piv] = tmp
		var d: float = a[c][c]
		if absf(d) < 1e-15:
			continue
		for r in n:
			if r == c:
				continue
			var f: float = a[r][c] / d
			if f == 0.0:
				continue
			for k in range(c, n + 1):
				a[r][k] -= f * a[c][k]
	var x: Array = []
	for i in n:
		x.append(a[i][n] / a[i][i] if absf(a[i][i]) > 1e-15 else 0.0)
	return x
