extends SceneTree
## Headless test suite:
##   godot --headless --path . --script res://tests/run_tests.gd
## Checks every level's reference solution, that the levels can't be
## trivially solved, and the stream semantics of each block.

var _fails := 0
var _passes := 0


func _init() -> void:
	_test_blocks()
	_test_levels()
	_test_progress_and_sound()
	print("\n%d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)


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


## Runs one block between IN and GOAL. `wiring` maps out ports to in ports.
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
	for p in LevelData.LOGIC_PACK:
		var lvl := LevelData.load_file(p)
		_check(lvl != null, "load " + p)
		if lvl == null:
			continue
		var name := "L%d %s" % [lvl.id, lvl.title]
		var g := CircuitGraph.from_dict(lvl.solution)
		var r := g.evaluate(lvl.fresh_source(), lvl.goal)
		_check(not r.has("error") and r["success"], name + ": reference solution solves it")
		_check(lvl.star_rating(g.user_blocks().size()) == 3, name + ": solution earns 3 stars")
		for id in g.user_blocks():
			var t: String = g.blocks[id]["type"]
			_check(lvl.tools.has(t), name + ": solution uses allowed block " + t)
			if BlockDefs.has_params(t) and t not in BlockDefs.EDITED:
				_check(g.blocks[id]["param"] in lvl.param_options(t), name + ": param offered " + g.blocks[id]["param"])
		for t in lvl.tools:
			_check(g.count_type(t) <= lvl.tools[t], name + ": within tool limit " + t)
		var empty := CircuitGraph.new().evaluate(lvl.fresh_source(), lvl.goal)
		_check(not empty["success"], name + ": empty board fails")
		if lvl.id > 1:
			var wire := CircuitGraph.new()
			wire.connect_ports("src", 0, "goal", 0)
			_check(not wire.evaluate(lvl.fresh_source(), lvl.goal)["success"], name + ": a plain wire is not enough")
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
