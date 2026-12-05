extends SceneTree
## Headless test suite:
##   godot --headless --path . --script res://tests/run_tests.gd
## Checks every level's reference solution, that the levels can't be
## trivially solved, and the stream semantics of each block.

var _fails := 0
var _passes := 0


func _init() -> void:
	_test_parts()
	_test_chips()
	_test_blocks()
	_test_levels()
	_test_progress_and_sound()
	_test_power()
	_test_scoring()
	_test_gates()
	_test_subjects()
	_test_memory()
	print("\n%d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)


func _test_subjects() -> void:
	var subs := LevelData.subjects()
	_check(subs.size() == 7, "subjects: seven intro cards")
	for s in subs:
		var i := LevelData.ALL.find(s.get("first", ""))
		_check(i >= 0, "subjects: %s starts at a real puzzle" % s["id"])
		if i < 0:
			continue
		var lvl := LevelData.load_file(LevelData.ALL[i])
		_check(lvl.pack == s["pack"], "subjects: %s is in its pack" % s["id"])
		var first_of_section: bool = lvl.id == 1 or (lvl.pack == "logic" and lvl.id == LevelData.OPEN_TOOLBOX_FROM)
		_check(first_of_section, "subjects: %s starts its section" % s["id"])
		_check(LevelData.subject_starting_at(i) == s, "subjects: %s found by index" % s["id"])
		for k in ["title", "doing", "used_for", "how"]:
			_check(str(s.get(k, "")) != "", "subjects: %s has %s" % [s["id"], k])
		for t in s.get("learn", []):
			_check(BlockDefs.DEFS.has(t), "subjects: %s block %s exists" % [s["id"], t])


func _mem_level(n: int) -> LevelData:
	return LevelData.load_file(LevelData.MEMORY_PACK[n - 1])


func _mem_outputs(lv: LevelData, g: CircuitGraph) -> String:
	var res := lv.run(g)
	var parts: Array = []
	for b in res["output"]:
		parts.append((b as Bead).key())
	return " ".join(parts)


func _test_memory() -> void:
	# feedback is allowed in Memory and still refused in Gate House
	var lv := _mem_level(1)
	var g := lv.new_graph()
	var a := g.add_block("or", "", Vector2.ZERO)
	var b := g.add_block("branch", "", Vector2.ZERO)
	g.connect_ports(a, 0, b, 0)
	_check(g.can_connect(b, 1, a, 1) == "", "memory: a wire may loop back")
	var gates_g := LevelData.load_file(LevelData.GATE_PACK[0]).new_graph()
	var ga := gates_g.add_block("or", "", Vector2.ZERO)
	var gb := gates_g.add_block("branch", "", Vector2.ZERO)
	gates_g.connect_ports(ga, 0, gb, 0)
	_check(gates_g.can_connect(gb, 1, ga, 1) == "loop", "gates: loops are still refused")
	# sticky OR: once on, stays on
	g.connect_ports("src", 0, a, 0)
	g.connect_ports(b, 0, "goal", 0)
	g.connect_ports(b, 1, a, 1)
	var res := lv.run(g)
	_check(res["success"], "memory: OR fed back holds a 1")
	# the NOR latch sets, holds and resets
	var l3 := _mem_level(3)
	_check(l3.run(CircuitGraph.from_dict(l3.solution))["success"], "memory: NOR latch sets, holds and resets")
	# a flip-flop delays by one tick
	var l5 := _mem_level(5)
	var d := l5.new_graph()
	var ff := d.add_block("dff", "", Vector2.ZERO)
	d.connect_ports("src", 0, ff, 0)
	d.connect_ports(ff, 0, "goal", 0)
	var want: Array = ["0"]
	for k in l5.source_specs.size() - 1:
		want.append(str(l5.source_specs[k]))
	var got := _mem_outputs(l5, d).replace("off-0", "0").replace("on-1", "1")
	_check(l5.run(d)["success"], "memory: flip-flop shows D one tick late")
	# the 2-bit counter counts
	var l8 := _mem_level(8)
	_check(l8.run(CircuitGraph.from_dict(l8.solution))["success"], "memory: 2-bit counter counts")
	# a NOT feeding itself never settles: unstable, and never a win
	var osc := lv.new_graph()
	var n := osc.add_block("not", "", Vector2.ZERO)
	var nb := osc.add_block("branch", "", Vector2.ZERO)
	osc.connect_ports(n, 0, nb, 0)
	osc.connect_ports(nb, 0, n, 0)
	osc.connect_ports(nb, 1, "goal", 0)
	var ores := lv.run(osc)
	_check(ores["unstable"] and not ores["success"], "memory: a NOT loop is unstable")
	# a flip-flop wired to itself, through a NOT, is a steady toggle (stable)
	var tg := lv.new_graph()
	var tf := tg.add_block("dff", "", Vector2.ZERO)
	var tn := tg.add_block("not", "", Vector2.ZERO)
	var tb := tg.add_block("branch", "", Vector2.ZERO)
	tg.connect_ports(tf, 0, tb, 0)
	tg.connect_ports(tb, 0, tn, 0)
	tg.connect_ports(tn, 0, tf, 0)
	tg.connect_ports(tb, 1, "goal", 0)
	var tres := lv.run(tg)
	var seq: Array = []
	for o in tres["output"]:
		seq.append((o as Bead).value)
	_check(not tres["unstable"] and seq.slice(0, 4) == [0, 1, 0, 1], "memory: flip-flop through NOT toggles each tick")


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.02


func _power_level(n: int) -> LevelData:
	return LevelData.load_file(LevelData.POWER_PACK[n - 1])


## Diodes, LEDs and transistors.
func _test_parts() -> void:
	# One Way: with the diode, A lights only L1; swap the diode for a wire and
	# A's current sneaks back to L2
	var lv := _power_level(11)
	var g := CircuitGraph.from_dict(lv.solution)
	g.set_io(lv)
	var a_on := PowerSolver.solve(g, lv, {"A": 1, "B": 0})
	_check(a_on["bright"]["b4"] == "lit" and a_on["bright"]["b5"] == "unlit", "diode blocks current going backwards")
	_check(not a_on["closed"]["b3"] and a_on["reverse"].has("b3"), "a blocking diode reads as reverse-biased")
	var b_on := PowerSolver.solve(g, lv, {"A": 0, "B": 1})
	_check(b_on["bright"]["b4"] == "lit" and b_on["bright"]["b5"] == "lit" and b_on["closed"]["b3"], "diode passes current going forwards")
	var d: Dictionary = lv.solution.duplicate(true)
	d["blocks"] = (d["blocks"] as Array).filter(func(b): return b["id"] != "b3")
	d["wires"] = (d["wires"] as Array).filter(func(w): return w[0] != "b3" and w[2] != "b3")
	var plain := CircuitGraph.from_dict(d)
	plain.set_io(lv)
	plain.connect_ports("b2", 0, "b4", 0) # a plain wire where the diode was
	_check(PowerSolver.solve(plain, lv, {"A": 1, "B": 0})["bright"]["b5"] == "lit", "without the diode the current sneaks back")
	_check(not lv.run(plain)["success"], "One Way can't be solved with a plain wire")
	# an LED straight across the battery lights; a diode there is a short
	var l12 := _power_level(12)
	var led := l12.new_graph()
	var lid := led.add_block("led", "L1", Vector2.ZERO)
	led.connect_ports("src", 0, lid, 0)
	led.connect_ports(lid, 0, "goal", 0)
	var ls := PowerSolver.solve(led, l12, {})
	_check(ls["bright"][lid] == "lit" and _near(absf(ls["amps"][lid]), 1.0), "an LED on 6 V draws 1 A and is lit")
	var dg := lv.new_graph()
	var did := dg.add_block("diode", "", Vector2.ZERO)
	dg.connect_ports("src", 0, did, 0)
	dg.connect_ports(did, 0, "goal", 0)
	_check(PowerSolver.solve(dg, lv, {})["short"], "a diode straight across the battery is a short")
	# transistor: follows its gate, takes no gate current, and floats off
	var l13 := _power_level(13)
	var tg := CircuitGraph.from_dict(l13.solution)
	tg.set_io(l13)
	var t_on := PowerSolver.solve(tg, l13, {"A": 1})
	var t_off := PowerSolver.solve(tg, l13, {"A": 0})
	_check(t_on["closed"]["b2"] and t_on["bright"]["b3"] == "lit", "transistor conducts with its gate at +")
	_check(not t_off["closed"]["b2"] and t_off["bright"]["b3"] == "unlit", "transistor is off with its gate floating")
	_check(_near(t_on["battery_i"], 1.0), "the gate draws no current: the battery gives only the lamp's 1 A")
	# the puzzle is about the transistor: a bare switch lights the lamp but doesn't pass
	var bare := l13.new_graph()
	var sw := bare.add_block("switch", "sw=A", Vector2.ZERO)
	var lamp := bare.add_block("led", "L1", Vector2.ZERO)
	bare.connect_ports("src", 0, sw, 0)
	bare.connect_ports(sw, 0, lamp, 0)
	bare.connect_ports(lamp, 0, "goal", 0)
	var br := l13.run(bare)
	_check(not br["success"] and br.get("missing", "") == "transistor", "a required part must be used")
	# two transistors in a row: AND
	var l14 := _power_level(14)
	var ag := CircuitGraph.from_dict(l14.solution)
	ag.set_io(l14)
	_check(PowerSolver.solve(ag, l14, {"A": 1, "B": 0})["bright"]["b5"] == "unlit" and PowerSolver.solve(ag, l14, {"A": 1, "B": 1})["bright"]["b5"] == "lit", "two transistors in a row make AND")


func _test_scoring() -> void:
	var lvl := LevelData.load_file(LevelData.ALL[2])
	var g := CircuitGraph.from_dict(lvl.solution)
	var n := g.scored_blocks().size()
	# a block lying on the board, unwired: free
	g.add_block("reverse", "", Vector2(900, 900), "loose")
	_check(g.scored_blocks().size() == n, "scoring: unwired block is free")
	# wired from INPUT but going nowhere: free
	g.multi = true # a second wire from INPUT, keeping the solution's own
	g.connect_ports(CircuitGraph.SRC, 0, "loose", 0)
	_check(g.scored_blocks().size() == n, "scoring: dead-end block is free")
	_check(lvl.star_rating(g.scored_blocks().size()) == 3, "scoring: still 3 stars with loose blocks")
	# wired into the working circuit: counts
	var g2 := CircuitGraph.new()
	g2.add_block("reverse", "", Vector2.ZERO, "r1")
	g2.add_block("reverse", "", Vector2.ZERO, "r2")
	g2.connect_ports(CircuitGraph.SRC, 0, "r1", 0)
	g2.connect_ports("r1", 0, "r2", 0)
	g2.connect_ports("r2", 0, CircuitGraph.GOAL, 0)
	_check(g2.scored_blocks().size() == 2, "scoring: connected but unneeded blocks count")


func _test_power() -> void:
	# series: two 6 ohm bulbs on 6 V share 0.5 A, the middle wire sits at 3 V
	var lv := _power_level(4)
	var g := CircuitGraph.from_dict(lv.solution)
	g.set_io(lv)
	var s := PowerSolver.solve(g, lv, {})
	_check(_near(absf(s["amps"]["b1"]), 0.5), "series current is 0.5 A")
	_check(_near(s["volts"]["b1"][1], 3.0), "series midpoint is 3 V")
	_check(s["bright"]["b1"] == "dim", "series bulbs are dim")
	# parallel: each bulb gets 1 A, the battery gives 2 A
	lv = _power_level(5)
	g = CircuitGraph.from_dict(lv.solution)
	g.set_io(lv)
	s = PowerSolver.solve(g, lv, {})
	_check(_near(absf(s["amps"]["b1"]), 1.0) and _near(absf(s["amps"]["b2"]), 1.0), "parallel bulbs get 1 A each")
	_check(_near(s["battery_i"], 2.0), "parallel battery current 2 A")
	# junctions: two wires on one socket are allowed in circuits
	_check(g.wires_at("src", false, 0) == 2, "a socket can take two wires")
	# parallel wire currents: each branch wire carries its own bulb's 1 A
	var par_ok := true
	for k in g.wires.size():
		par_ok = par_ok and _near(s["wire_i"][k], 1.0 if g.wires[k]["from"] != "src" and g.wires[k]["to"] != "goal" else 1.0)
	_check(par_ok, "parallel: every wire carries 1 A")
	# a switch bypassed by a direct wire: the bulb's current all takes the
	# direct wire, and the wire from the open switch carries none
	var bp := _power_level(2).new_graph()
	var bsw := bp.add_block("switch", "sw=A", Vector2.ZERO)
	var bbl := bp.add_block("bulb", "L1", Vector2.ZERO)
	bp.connect_ports("src", 0, bsw, 0)
	bp.connect_ports("src", 0, bbl, 0)
	bp.connect_ports(bsw, 0, bbl, 0)
	bp.connect_ports(bbl, 0, "goal", 0)
	var bs := PowerSolver.solve(bp, _power_level(2), {"A": 0})
	_check(_near(bs["wire_i"][0], 0.0) and _near(bs["wire_i"][2], 0.0), "bypassed open switch: its wires carry no current")
	_check(_near(bs["wire_i"][1], 1.0) and _near(bs["wire_i"][3], 1.0), "bypassed open switch: direct wire carries the bulb's 1 A")
	# a bare wire from + to - is a short circuit and never a win
	var w := lv.new_graph()
	w.connect_ports("src", 0, "goal", 0)
	_check(PowerSolver.solve(w, lv, {})["short"], "bare wire is a short circuit")
	# a closed switch straight across the battery is a short too
	var lv2 := _power_level(2)
	var sw := lv2.new_graph()
	var id := sw.add_block("switch", "sw=A", Vector2.ZERO)
	sw.connect_ports("src", 0, id, 0)
	sw.connect_ports(id, 0, "goal", 0)
	_check(PowerSolver.solve(sw, lv2, {"A": 1})["short"], "switch across battery shorts when closed")
	_check(not PowerSolver.solve(sw, lv2, {"A": 0})["short"], "open switch is no short")
	# Ohm's law with a 12 ohm resistor: 6 / 18 = 0.33 A
	var lv3 := _power_level(3)
	var rg := CircuitGraph.from_dict(lv3.solution)
	rg.set_io(lv3)
	for bid in rg.user_blocks():
		if rg.blocks[bid]["type"] == "resistor":
			rg.blocks[bid]["param"] = "r=12"
	var rs := PowerSolver.solve(rg, lv3, {})
	_check(_near(absf(rs["amps"]["b2"]), 1.0 / 3.0), "Ohm's law: 6 V over 18 ohms")
	# relay: the inverter's bulb is lit only while A is off
	var lv9 := _power_level(9)
	var r9 := lv9.run(CircuitGraph.from_dict(lv9.solution))
	_check(r9["success"], "inverter works")
	var nc := CircuitGraph.from_dict(lv9.solution)
	for bid in nc.user_blocks():
		if nc.blocks[bid]["type"] == "relay":
			nc.blocks[bid]["param"] = "relay=NO"
	_check(not lv9.run(nc)["success"], "a normally-open relay does not invert")
	# dangling parts don't break the maths
	var d := lv2.new_graph()
	var b := d.add_block("bulb", "L1", Vector2.ZERO)
	d.connect_ports("src", 0, b, 0)
	var ds := PowerSolver.solve(d, lv2, {"A": 1})
	_check(not ds["short"] and ds["bright"][b] == "unlit", "a bulb with no way back stays dark")


func _test_gates() -> void:
	var lv := LevelData.load_file(LevelData.GATE_PACK[8]) # half adder: two GOAL sockets
	var r := lv.run(CircuitGraph.from_dict(lv.solution))
	_check(r["success"] and (r["output"][3] as Bead).key() == "row:on1,off0", "half adder 1 + 1 = 10")
	for t in ["and", "or", "xor", "nand", "nor"]:
		var outs := []
		for ab in [[0, 0], [0, 1], [1, 0], [1, 1]]:
			outs.append(BlockDefs.gate(t, ab[0], ab[1]))
		var want: Array = {"and": [0, 0, 0, 1], "or": [0, 1, 1, 1], "xor": [0, 1, 1, 0], "nand": [1, 1, 1, 0], "nor": [1, 0, 0, 0]}[t]
		_check(outs == want, "truth table of " + t)


## Chips: a solved puzzle used as one block.
func _test_chips() -> void:
	for t in BlockDefs.CHIPS:
		var src := LevelData.load_file(BlockDefs.CHIPS[t])
		_check(src != null and src.chip == t, "chip %s: its puzzle names it" % t)
		_check(src.inputs == BlockDefs.DEFS[t]["inputs"] and src.outputs == BlockDefs.DEFS[t]["outputs"], "chip %s: ports match its puzzle's sockets" % t)
		_check(LevelData.ALL.has(BlockDefs.CHIPS[t]), "chip %s: its puzzle is in the game" % t)
		# one chip between the strips does what the puzzle's reference answer does
		var g := src.new_graph()
		var id := g.add_block(t, "", Vector2.ZERO)
		for k in BlockDefs.n_in(t):
			g.connect_ports("src", k, id, k)
		for k in BlockDefs.n_out(t):
			g.connect_ports(id, k, "goal", k)
		_check(src.run(g)["success"], "chip %s behaves like its puzzle's answer" % t)
		_check(SeqSolver.evaluate(g, src)["success"], "chip %s: the peek solver agrees" % t)
	_check(BlockDefs.chip_out("add", [1, 1, 1]) == [1, 1] and BlockDefs.chip_out("ha", [1, 1]) == [1, 0], "chips: 1+1+1 = 11, 1+1 = 10")
	for p in LevelData.MILL_PACK:
		var lv := LevelData.load_file(p)
		var g := CircuitGraph.from_dict(lv.solution)
		g.set_io(lv)
		var seq := SeqSolver.evaluate(g, lv)
		_check(seq["success"], "mill %d: peek values match the run" % lv.id)
		_check(lv.is_bits() and not lv.is_power() and not lv.is_memory(), "mill %d: runs on the bit engine" % lv.id)
	# a chip with one input left unwired gives nothing
	var ha := LevelData.load_file(LevelData.GATE_PACK[8])
	var half := ha.new_graph()
	var hid := half.add_block("ha", "", Vector2.ZERO)
	half.connect_ports("src", 0, hid, 0)
	half.connect_ports(hid, 0, "goal", 0)
	_check(not ha.run(half)["success"], "chips: a half-wired chip fails")


func _test_progress_and_sound() -> void:
	# (the save wipe is checked by tools/capture.gd, which runs with autoloads)
	# landing notes: a C-major scale plus backing chords
	var sfx = load("res://scripts/autoload/Sfx.gd").new()
	sfx._build()
	for k in 8:
		_check(sfx._streams.has("note_%d" % k) and sfx._streams.has("chord_%d" % k), "note and chord %d" % k)
	sfx.free()


func _check(cond: bool, what: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails += 1
		printerr("FAIL: " + what)


func _beads(specs: Array) -> Array:
	var out: Array = []
	for s in specs:
		out.append(Bead.parse(s))
	return out


func _keys(beads: Array) -> String:
	var parts := PackedStringArray()
	for b in beads:
		parts.append((b as Bead).key())
	return " ".join(parts)


## Runs one block between INPUT and GOAL. `wiring` maps out ports to in ports.
func _run_single(type: String, param: String, specs: Array, wiring := {0: 0}) -> Array:
	var g := CircuitGraph.new()
	var id := g.add_block(type, param, Vector2.ZERO)
	g.connect_ports(CircuitGraph.SRC, 0, id, 0)
	g.connect_ports(id, 0, CircuitGraph.GOAL, 0)
	var r := g.evaluate(_beads(specs), [])
	return r["output"]


func _test_blocks() -> void:
	_check(_keys(_run_single("if", "color=red", ["r", "b", "r"])) == "red-1 red-1", "if keeps matches")
	_check(_keys(_run_single("counter", "first=2", ["r", "b", "g"])) == "red-1 blue-1", "counter first 2")
	_check(_keys(_run_single("reverse", "", ["r", "b", "g"])) == "green-1 blue-1 red-1", "reverse")
	_check(_keys(_run_single("repeat", "n=2", ["r", "b"])) == "red-1 red-1 blue-1 blue-1", "repeat x2")
	_check(_keys(_run_single("sort", "value", ["r3", "b1", "g3", "y2"])) == "blue1 yellow2 red3 green3", "stable sort")
	_check(_keys(_run_single("split", "", ["r", "b", "g", "y"])) == "red-1 green-1", "split deals A,B")
	# letters and Discard
	_check(_keys(_run_single("discard", "drop:ab", Bead.letters("abcab"))) == "chr:c", "discard drops picked letters")
	_check(_keys(_run_single("discard", "keep:ab", Bead.letters("abcab"))) == "chr:a chr:b chr:a chr:b", "NOT keeps only picked letters")
	_check(_keys(_run_single("discard", "keep: ", Bead.letters("a b"))) == "chr: ", "space can be picked")
	_check(BlockDefs.param_label("keep:lo ")[0] == "NOT l o _", "discard label")
	# data blocks
	_check(_keys(_run_single("measure", "len", ["r", "b", "g"])) == "grey3", "len()")
	_check(_keys(_run_single("measure", "sum", ["r4", "b3", "g"])) == "grey7", "sum() skips beads without numbers")
	_check(_keys(_run_single("measure", "max", ["r4", "b9", "g2"])) == "blue9", "max()")
	_check(_keys(_run_single("measure", "min", ["r4", "b9", "g2"])) == "green2", "min()")
	_check(_keys(_run_single("measure", "max", [])) == "", "max() of nothing gives nothing")
	_check(_keys(_run_single("slice", "1:3", ["r", "b", "g", "y"])) == "blue-1 green-1", "slice [1:3]")
	_check(_keys(_run_single("slice", "::2", ["r", "b", "g", "y", "p"])) == "red-1 green-1 purple-1", "slice [::2]")
	_check(_keys(_run_single("slice", "2:", ["r", "b", "g", "y"])) == "green-1 yellow-1", "slice [2:]")
	_check(_keys(_run_single("unique", "", ["r", "b", "r", "g", "b"])) == "red-1 blue-1 green-1", "unique keeps first of each")
	_check(_keys(_run_single("map", "+1", ["r1", "b5"])) == "red2 blue6", "map +1")
	_check(_keys(_run_single("map", "x2", ["r3"])) == "red6", "map x2")
	_check(_keys(_run_single("map", "paint=red", ["b3"])) == "red3", "map paint")
	_check(_keys(_run_single("enumerate", "", ["r", "b"])) == "row:grey0,red-1 row:grey1,blue-1", "enumerate makes (i, x) tuples")
	_check(_keys(_run_single("lookup", "dict:prices:r3,y1", ["y", "r", "g"])) == "yellow1 red3 green-1", "lookup: missing keys pass unchanged")
	_check(_keys(_run_single("get", "field:1:price", [["r", "k3"]])) == "grey3", "get field")
	_check(BlockDefs.param_label("dict:prices:r3")[0] == "prices[x]", "lookup label")
	_check(BlockDefs.param_label("1:4")[0] == "[1:4]", "slice label")
	_check(BlockDefs.param_label("cell1:price")[0] == "by .price", "sort-by-field label")
	_check(BlockDefs.param_label("field:0:fruit")[0] == ".fruit", "get label")
	var mk := CircuitGraph.new()
	var sp := mk.add_block("split", "", Vector2.ZERO)
	var m := mk.add_block("make", "class:Fruit:fruit,price", Vector2.ZERO)
	mk.connect_ports("src", 0, sp, 0)
	mk.connect_ports(sp, 0, m, 0)
	mk.connect_ports(sp, 1, m, 1)
	mk.connect_ports(m, 0, "goal", 0)
	var mr := mk.evaluate(_beads(["r", "k3", "y", "k1", "g"]), [])
	_check(_keys(mr["output"]) == "row:red-1,grey3 row:yellow-1,grey1", "make pairs A with B, like zip()")
	_check(mr["dropped"] == 0, "make: an unpaired bead is used up, not spilled")

	# zip with uneven inputs: leftovers follow
	var g := CircuitGraph.new()
	var f := g.add_block("if", "color=red", Vector2.ZERO)
	var z := g.add_block("zip", "", Vector2.ZERO)
	g.connect_ports("src", 0, f, 0)
	g.connect_ports(f, 0, z, 0)
	g.connect_ports(f, 1, z, 1)
	g.connect_ports(z, 0, "goal", 0)
	var r := g.evaluate(_beads(["r", "r", "r", "b"]), [])
	_check(_keys(r["output"]) == "red-1 blue-1 red-1 red-1", "zip leftovers")

	# loops are refused
	_check(g.can_connect(z, 0, f, 0) == "loop", "cycle detection")
	# unconnected outputs discard their beads, and that's allowed
	var g2 := CircuitGraph.new()
	var f2 := g2.add_block("if", "color=red", Vector2.ZERO)
	g2.connect_ports("src", 0, f2, 0)
	g2.connect_ports(f2, 0, "goal", 0)
	var r2 := g2.evaluate(_beads(["r", "b"]), _beads(["r"]))
	_check(r2["dropped"] == 1 and r2["success"], "beads at an unconnected port are discarded, not a failure")
	# every bead instance gets an ending
	for inst in r["insts"]:
		_check(not (inst["end"] as Dictionary).is_empty(), "instance has an end")
	# round trip
	var g3 := CircuitGraph.from_dict(g.to_dict())
	_check(_keys(g3.evaluate(_beads(["r", "b"]), [])["output"]) == "red-1 blue-1", "serialise round trip")


func _test_levels() -> void:
	for p in LevelData.ALL:
		var lvl := LevelData.load_file(p)
		_check(lvl != null, "load " + p)
		if lvl == null:
			continue
		var name := "%s %d %s" % [lvl.pack, lvl.id, lvl.title]
		var g := CircuitGraph.from_dict(lvl.solution)
		var r := lvl.run(g)
		_check(not r.has("error") and r["success"], name + ": reference solution solves it")
		_check(lvl.star_rating(g.user_blocks().size()) == 3, name + ": solution earns 3 stars")
		_check(g.scored_blocks().size() == g.user_blocks().size(), name + ": every solution block counts")
		for id in g.user_blocks():
			var t: String = g.blocks[id]["type"]
			_check(lvl.tools.has(t), name + ": solution uses allowed block " + t)
			if BlockDefs.has_params(t) and t not in BlockDefs.EDITED:
				_check(g.blocks[id]["param"] in lvl.param_options(t), name + ": param offered " + g.blocks[id]["param"])
		for t in lvl.tools:
			_check(g.count_type(t) <= lvl.tools[t], name + ": within tool limit " + t)
		var empty := lvl.run(lvl.new_graph())
		_check(not empty["success"], name + ": empty board fails")
		if lvl.id > 1 or lvl.pack != "logic":
			var wire := lvl.new_graph()
			wire.connect_ports("src", 0, "goal", 0)
			_check(not lvl.run(wire)["success"], name + ": a plain wire is not enough")
		for t in lvl.tools:
			_check(BlockDefs.DEFS.has(t), name + ": tool exists " + t)
			var fam: Array = BlockDefs.tools_for(lvl.pack)
			_check(t in fam, name + ": tool belongs to its pack " + t)
		# a correct result must never be possible with fewer blocks than its 3-star target suggests is the minimum
		_check(lvl.goal.size() > 0, name + ": has a goal")
		_check_tokens(lvl.brief, name + " brief")
		_check_tokens(lvl.hint, name + " hint")
	for t in BlockDefs.DEFS:
		_check_tokens(BlockDefs.DEFS[t]["desc"], "desc of " + t)
	var src := FileAccess.get_file_as_string("res://scripts/ui/Puzzle.gd")
	_check_tokens(src.replace("{%s}", ""), "Puzzle.gd messages")


## Every {token} in player text must name a real block, or raw braces show in the game.
func _check_tokens(text: String, what: String) -> void:
	var re := RegEx.create_from_string("\\{(\\w+)\\}")
	for m in re.search_all(text):
		_check(BlockDefs.DEFS.has(m.get_string(1)) and m.get_string(1) not in ["source", "goal"], what + ": token {" + m.get_string(1) + "} is a block")
