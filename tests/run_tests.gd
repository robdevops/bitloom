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
	_test_saves()
	_test_level_lists()
	_test_power()
	_test_settling()
	_test_scoring()
	_test_gates()
	_test_fanout()
	_test_subjects()
	_test_memory()
	_test_level_samples()
	_test_puzzle_messages()
	# the Stage uses the autoloads, which only exist once _init has returned
	call_deferred("_finish")


func _finish() -> void:
	_test_stage()
	_test_stage_fanout()
	_test_arithmetic_pack()
	_test_word_wires()
	print("\n%d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)


## One output feeding several inputs (Logic Gates, Arithmetic, Memory).
func _test_fanout() -> void:
	# Logic Gates: A and B each feed an XOR and an AND, straight from the INPUT strip
	var ha := LevelData.load_file(LevelData.GATE_PACK[8])
	_check(ha.has_fanout(), "fan-out: Logic Gates sockets can feed several wires")
	var g := _circuit(ha, [["x", "xor", ""], ["a", "and", ""]],
		[["src", 0, "x", 0], ["src", 1, "x", 1], ["src", 0, "a", 0], ["src", 1, "a", 1], ["x", 0, "goal", 1], ["a", 0, "goal", 0]])
	_check(g.wires.size() == 6 and g.wires_from("src", 0).size() == 2, "fan-out: a second wire from an INPUT socket keeps the first")
	var r := ha.run(g)
	_check(LevelData.solved(r) and ha.star_rating(g.scored_blocks().size()) == 3, "fan-out: two gates make the half adder, for three stars")
	# every wire out of a fanned-out socket carries every bead, at the same moment
	var per_wire := {}
	var starts := {}
	for inst in r["insts"]:
		for e in inst["events"]:
			per_wire[e["wire"]] = int(per_wire.get(e["wire"], 0)) + 1
			if g.wires[e["wire"]]["from"] == "src" and g.wires[e["wire"]]["fp"] == 0:
				starts[e["wire"]] = starts.get(e["wire"], []) + [e["t0"]]
	var all_wires := true
	for i in g.wires.size():
		all_wires = all_wires and int(per_wire.get(i, 0)) == ha.source_specs.size()
	_check(all_wires, "fan-out: a bead travels down every wire that leaves a socket")
	var w0: Array = g.wires_from("src", 0)
	_check(starts[w0[0]] == starts[w0[1]], "fan-out: the copies leave together")
	_check(SeqSolver.evaluate(g, ha)["success"], "fan-out: the peek values agree with the run")
	# a gate's output fans out too: one XOR to both GOAL sockets
	var both := _circuit(ha, [["x", "xor", ""]], [["src", 0, "x", 0], ["src", 1, "x", 1], ["x", 0, "goal", 0], ["x", 0, "goal", 1]])
	var out: Array = []
	for b in ha.run(both)["output"]:
		out.append((b as Bead).key())
	_check(out == ["row:off0,off0", "row:on1,on1", "row:on1,on1", "row:off0,off0"], "fan-out: one output feeds both GOAL sockets the same bit")
	# an input still takes one wire: a second one replaces the first
	var one := ha.new_graph()
	var oid := one.add_block("not", "", Vector2.ZERO)
	one.connect_ports("src", 0, oid, 0)
	one.connect_ports("src", 1, oid, 0)
	_check(one.wires.size() == 1 and one.wires[0]["fp"] == 1, "fan-out: an input socket still takes exactly one wire")
	one.connect_ports("src", 1, oid, 0)
	_check(one.wires.size() == 1, "fan-out: the same wire laid twice is one wire")
	# loops are still refused where they were
	_check(both.can_connect("x", 0, "x", 1) == "loop", "fan-out: Logic Gates still refuses a loop")
	# Arithmetic: a chip's output fans out, and so does an INPUT socket
	var inc := LevelData.load_file("res://levels/mill/04_add_one.json")
	var ig := CircuitGraph.from_dict(inc.solution)
	_check(LevelData.solved(inc.run(ig)), "fan-out: Add One runs A0 into a NOT and a chip")
	var mill := LevelData.load_file("res://levels/mill/01_place_value.json")
	var mg := _circuit(mill, [["h", "ha", ""]], [["src", 0, "h", 0], ["src", 1, "h", 1], ["h", 0, "goal", 0], ["h", 0, "goal", 1]])
	var mout: Array = []
	for b in mill.run(mg)["output"]:
		mout.append((b as Bead).key())
	_check(mout == ["row:off0,off0", "row:off0,off0", "row:off0,off0", "row:on1,on1"], "fan-out: a chip's output feeds two sockets")
	# Memory: the flip-flop's Q feeds the GOAL and its own XOR
	var tog := LevelData.load_file("res://levels/memory/07_toggle.json")
	var tg := _circuit(tog, [["x", "xor", ""], ["d", "dff", ""]], [["src", 0, "x", 0], ["x", 0, "d", 0], ["d", 0, "goal", 0], ["d", 0, "x", 1]])
	var tr := tog.run(tg)
	_check(LevelData.solved(tr) and tog.star_rating(tg.scored_blocks().size()) == 3, "fan-out: Memory toggle with Q wired two ways")
	var same := true
	for m in tr["moments"]:
		same = same and m["wire_v"][2] == m["wire_v"][3]
	_check(same, "fan-out: both wires from Q show the same bit every tick")
	# Coding is unchanged: one wire per output, the newer one replaces the older
	var code := LevelData.load_file(LevelData.LOGIC_PACK[3])
	_check(not code.has_fanout(), "fan-out: Coding keeps one wire per socket")
	var cg := code.new_graph()
	var c1 := cg.add_block("reverse", "", Vector2.ZERO)
	var c2 := cg.add_block("reverse", "", Vector2.ZERO)
	cg.connect_ports("src", 0, c1, 0)
	cg.connect_ports("src", 0, c2, 0)
	_check(cg.wires.size() == 1 and cg.wires[0]["to"] == c2, "fan-out: Coding refuses a second wire from one output")
	# even a saved board with two wires on one output sends its beads down one
	var forced := CircuitGraph.from_dict({"blocks": [], "wires": [["src", 0, "goal", 0], ["src", 0, "goal", 0]]})
	var fr := code.run(forced)
	_check((fr["output"] as Array).size() == code.source_specs.size(), "fan-out: Coding beads are never copied by a wire")
	# the three circuit packs no longer have a Branch, and every answer is the
	# reference count exactly
	for path in LevelData.GATE_PACK + LevelData.MILL_PACK + LevelData.MEMORY_PACK:
		var lv := LevelData.load_file(path)
		var name := str(path).get_file()
		var sol := CircuitGraph.from_dict(lv.solution)
		_check(not lv.tools.has("branch") and sol.count_type("branch") == 0, name + ": no Branch on the toolbar or in the answer")
		_check(not lv.brief.contains("{branch}") and not lv.hint.contains("{branch}"), name + ": no card text asks for a Branch")
		_check(lv.stars[0] == sol.user_blocks().size() and lv.stars[1] == lv.stars[0] + 1, name + ": stars are the answer's count, and one more")
		var used := 0
		for t in lv.tools:
			used += int(lv.tools[t])
		if not SPARE.has(path):
			_check(used == sol.user_blocks().size(), name + ": the toolbar holds exactly the answer's parts")
		_check(LevelData.solved(lv.run(sol)) and lv.star_rating(sol.scored_blocks().size()) == 3, name + ": the answer earns three stars")
	for pack in ["gates", "mill", "memory"]:
		_check(not ("branch" in BlockDefs.tools_for(pack)), "fan-out: no Branch among the %s parts" % pack)
	# a board saved before the change still loads and runs with its Branch
	var xor_lv := LevelData.load_file(LevelData.GATE_PACK[6])
	var old := CircuitGraph.from_dict({"blocks": [
		{"id": "b1", "type": "branch", "param": "", "x": 0, "y": 0}, {"id": "b2", "type": "branch", "param": "", "x": 0, "y": 0},
		{"id": "b3", "type": "or", "param": "", "x": 0, "y": 0}, {"id": "b4", "type": "and", "param": "", "x": 0, "y": 0},
		{"id": "b5", "type": "not", "param": "", "x": 0, "y": 0}, {"id": "b6", "type": "and", "param": "", "x": 0, "y": 0}],
		"wires": [["src", 0, "b1", 0], ["src", 1, "b2", 0], ["b1", 0, "b3", 0], ["b2", 0, "b3", 1], ["b1", 1, "b4", 0], ["b2", 1, "b4", 1],
			["b4", 0, "b5", 0], ["b3", 0, "b6", 0], ["b5", 0, "b6", 1], ["b6", 0, "goal", 0]]})
	_check(LevelData.solved(xor_lv.run(old)), "fan-out: an old saved board with Branch parts still runs")
	_check(xor_lv.star_rating(old.scored_blocks().size()) == 1, "fan-out: the old six-part answer now scores one star")
	# Reusing an input is free now, so wrong wirings that used to be impossible
	# can be built. Each of these fitted every row before its puzzle was changed.
	var two := LevelData.load_file("res://levels/mill/02_two_columns.json")
	var copy_a1 := _circuit(two, [["h", "ha", ""], ["a", "add", ""]],
		[["src", 1, "h", 0], ["src", 3, "h", 1], ["src", 0, "a", 0], ["src", 2, "a", 1], ["h", 0, "a", 2],
		["h", 1, "goal", 2], ["a", 1, "goal", 1], ["src", 0, "goal", 0]])
	_check(not two.run(copy_a1)["success"], "fan-out: Two Columns turns away A1 wired straight to S2")
	var ripple := LevelData.load_file("res://levels/mill/03_ripple_carry.json")
	var three_chips := _circuit(ripple, [["c0", "ha", ""], ["c1", "add", ""], ["c2", "add", ""]],
		[["src", 0, "c0", 0], ["src", 4, "c0", 1], ["src", 0, "c1", 0], ["src", 2, "c1", 1], ["src", 3, "c1", 2],
		["src", 2, "c2", 0], ["src", 6, "c2", 1], ["src", 7, "c2", 2],
		["src", 4, "goal", 0], ["c1", 0, "goal", 1], ["src", 6, "goal", 2], ["c2", 1, "goal", 3], ["c0", 1, "goal", 4]])
	var rip := ripple.run(three_chips)
	_check(rip["success"] and rip.get("shortcut", "") == "check" and not LevelData.solved(rip), "fan-out: Ripple Carry's hidden sums catch a three-chip circuit that fits the six shown")
	_check(ripple.checks.size() == 4 and ripple.shortcut_note != "", "fan-out: Ripple Carry has hidden sums and its own note")
	var unit := LevelData.load_file("res://levels/mill/08_add_or_subtract.json")
	var wrong_carry := _circuit(unit, [["x1", "xor", ""], ["x2", "xor", ""], ["a1", "add", ""], ["a2", "add", ""]],
		[["src", 1, "x1", 0], ["src", 2, "x1", 1], ["src", 2, "x2", 0], ["src", 4, "x2", 1],
		["src", 0, "a1", 0], ["src", 4, "a1", 1], ["x1", 0, "a1", 2],
		["src", 4, "a2", 0], ["x2", 0, "a2", 1], ["a1", 0, "a2", 2], ["a2", 0, "goal", 0], ["x2", 0, "goal", 1]])
	_check(not unit.run(wrong_carry)["success"], "fan-out: Add or Subtract turns away a carry worked out from the wrong bits")
	var reg := LevelData.load_file(LevelData.MEMORY_PACK[8])
	var no_load := _circuit(reg, [["a", "and", ""], ["n", "not", ""], ["c", "and", ""], ["o", "or", ""], ["f", "dff", ""]],
		[["src", 0, "a", 0], ["o", 0, "a", 1], ["src", 0, "n", 0], ["n", 0, "c", 0], ["f", 0, "c", 1],
		["a", 0, "o", 0], ["c", 0, "o", 1], ["src", 0, "f", 0], ["o", 0, "goal", 0]])
	_check(not reg.run(no_load)["success"], "fan-out: Load and Hold turns away a circuit that never looks at L")


## The board: a used output starts another wire in the gate packs only.
## The Arithmetic pack (id "mill"): the opener, the plain-number labels on
## the strips, and the pack's name.
func _test_arithmetic_pack() -> void:
	_check(LevelData.PACK_NAMES["mill"] == "Arithmetic", "arithmetic: the mill pack is called Arithmetic")
	var files: Array = []
	var titles := {}
	for i in LevelData.MILL_PACK.size():
		var lv := LevelData.load_file(LevelData.MILL_PACK[i])
		files.append((LevelData.MILL_PACK[i] as String).get_file())
		_check(lv.id == i + 1, "arithmetic: %s is numbered %d" % [lv.title, i + 1])
		_check(not titles.has(lv.title), "arithmetic: only one puzzle is called %s" % lv.title)
		titles[lv.title] = true
		for text in [lv.brief, lv.hint, str(lv.table.get("caption", ""))]:
			_check(not (text as String).contains("Number Mill"), "arithmetic: %s does not use the old pack name" % lv.title)
	_check(files == ["00_double_it.json", "01_place_value.json", "02_two_columns.json", "03_ripple_carry.json", "04_add_one.json",
		"05_below_zero.json", "06_take_away.json", "07_same_number.json", "08_add_or_subtract.json", "09_word_wires.json"],
		"arithmetic: the opener, the eight earlier puzzles under their old file names, then Word Wires")
	# saves are keyed by file name, so the earlier puzzles keep their stars
	var GS = load("res://scripts/autoload/Game.gd")
	_check(GS.key_of(LevelData.MILL_PACK[1]) == "mill/01_place_value" and GS.key_of(LevelData.MILL_PACK[8]) == "mill/08_add_or_subtract", "arithmetic: save keys of the earlier puzzles are unchanged")
	_check(not LevelData.V4_ORDER.has(LevelData.MILL_PACK[0]), "arithmetic: the frozen version-4 order does not gain the opener")
	var subj := LevelData.subject_for("mill", 0)
	_check(subj.get("first", "") == LevelData.MILL_PACK[0] and subj.get("title", "") == "Arithmetic", "arithmetic: the intro card opens on the first puzzle, under the new name")
	_check((subj.get("table", {}) as Dictionary).get("heads", []) == ["8", "4", "2", "1", "number"], "arithmetic: the intro card keeps its 8 4 2 1 table")
	for s in LevelData.subjects():
		_check(not JSON.stringify(s).contains("Number Mill"), "arithmetic: intro card %s does not use the old pack name" % s.get("id", ""))

	# the opener: four wires and no gates
	var dbl := LevelData.load_file(LevelData.MILL_PACK[0])
	_check(dbl.title == "Double It" and dbl.tools.is_empty() and dbl.stars[0] == 0, "double it: no gates on the toolbar, target 0")
	_check(dbl.inputs == ["0", "A2", "A1", "A0"] and dbl.outputs == ["Q3", "Q2", "Q1", "Q0"], "double it: a steady 0 and three bits in, four bits out")
	var zero_ok := true
	var doubles := true
	for k in dbl.source_specs.size():
		var row: Array = dbl.source_specs[k]
		var want: Array = dbl.goal_specs[k]
		if str(row[0]) != "0":
			zero_ok = false
		var a := int(row[1]) * 4 + int(row[2]) * 2 + int(row[3])
		if int(want[0]) * 8 + int(want[1]) * 4 + int(want[2]) * 2 + int(want[3]) != a * 2:
			doubles = false
	_check(zero_ok, "double it: the socket marked 0 gives 0 on every row")
	_check(doubles, "double it: every GOAL row is twice its INPUT row")
	var ref := CircuitGraph.from_dict(dbl.solution)
	var rr := dbl.run(ref)
	_check(LevelData.solved(rr) and dbl.star_rating(ref.scored_blocks().size()) == 3, "double it: the four wires earn three stars")
	_check(SeqSolver.evaluate(ref, dbl)["success"], "double it: the peek solver agrees")
	var open_q0 := _circuit(dbl, [], [["src", 1, "goal", 0], ["src", 2, "goal", 1], ["src", 3, "goal", 2]])
	_check(not dbl.run(open_q0)["success"], "double it: Q0 left unwired is not a 0")
	# every way of wiring the four INPUT sockets to the four GOAL sockets
	var passing := 0
	for n in 256:
		var wires: Array = []
		for q in 4:
			wires.append(["src", (n >> (q * 2)) & 3, "goal", q])
		if dbl.run(_circuit(dbl, [], wires))["success"]:
			passing += 1
	_check(passing == 1, "double it: only one of the 256 wirings passes")

	# plain-number labels: one per row, and true to the bits they sit under
	for path in LevelData.MILL_PACK:
		var lv := LevelData.load_file(path)
		_check(lv.has_labels(), "labels: %s has them" % lv.title)
		_check((lv.labels.get("in", []) as Array).size() == lv.source_specs.size() and (lv.labels.get("out", []) as Array).size() == lv.goal_specs.size(), "labels: %s has one for every row" % lv.title)
		var ok := true
		for k in lv.goal_specs.size():
			var lab := lv.row_label(false, k)
			if lab == "" or lab == "yes" or lab == "no":
				continue
			var spec: Array = lv.goal_specs[k]
			var v := 0
			var size := 1
			for j in spec.size():
				# a word cell ("W9") is worth as many columns as its socket is wide
				var cell := str(spec[j])
				var w: int = maxi(1, int((lv.widths.get("out", []) as Array)[j])) if cell.begins_with("W") else 1
				v = (v << w) + (int(cell.substr(1)) if cell.begins_with("W") else int(cell))
				size <<= w
			# "5 \u2192 1": the real answer, then what the word keeps of it
			var parts := lab.split(" \u2192 ")
			var said := int(parts[0].replace("\u2212", "-"))
			if posmod(said, size) != v or (parts.size() > 1 and int(parts[1]) != v) or (parts.size() == 1 and (said >= size or said < -size / 2)):
				ok = false
		_check(ok, "labels: %s GOAL labels match the GOAL bits" % lv.title)
	for lv in [LevelData.load_file(LevelData.GATE_PACK[0]), LevelData.load_file(LevelData.MEMORY_PACK[0]), LevelData.load_file(LevelData.POWER_PACK[0])]:
		_check(not lv.has_labels(), "labels: %s %d has none" % [lv.pack, lv.id])
	var two := LevelData.load_file("res://levels/mill/02_two_columns.json")
	_check(two.row_label(true, 3) == "1 + 3" and two.row_label(false, 3) == "4" and two.row_sum(3) == "1 + 3  \u2192  4", "labels: Two Columns row 4 reads 1 + 3 and 4")
	var take := LevelData.load_file("res://levels/mill/06_take_away.json")
	_check(take.row_label(true, 5) == "1 \u2212 2" and take.row_label(false, 5) == "\u22121", "labels: Take Away shows 1 \u2212 2 as \u22121")
	var same := LevelData.load_file("res://levels/mill/07_same_number.json")
	_check(same.row_label(true, 0) == "0 = 0?" and same.row_label(false, 0) == "yes" and same.row_label(false, 2) == "no", "labels: Same Number? answers yes or no")
	var pv := LevelData.load_file("res://levels/mill/01_place_value.json")
	_check(pv.row_label(true, 3) == "3" and pv.row_label(false, 3) == "", "labels: Place Value names the number, and its yes/no outputs carry no number")
	_check(two.row_label(true, 99) == "" and two.row_label(false, -1) == "", "labels: a row that is not there has no label")

	# on the board: under the row, clear of the ring, the letters and the sockets
	var save := "user://progress_stage_test.cfg"
	root.get_node("Game").use_save_file(save)
	var plain = _stage_on(LevelData.GATE_PACK[1])
	_check(plain.strip_h == plain.STRIP_H, "labels: a strip with no labels keeps its height")
	plain.free()
	for width in [1188.0, 420.0]:
		for path in LevelData.MILL_PACK:
			var st = _stage_on(path)
			st.size = Vector2(width, 666)
			var name := "%s at width %d" % [st.level.title, int(width)]
			_check(st.strip_h == st.STRIP_H + st.LABEL_H, "labels: %s has a taller strip" % name)
			var r: float = st._bead_r()
			var clear := true
			var fits := true
			for top in [true, false]:
				var beads: Array = st.level.source_preview() if top else st.level.goal
				var fs: int = st.row_label_size(top)
				var gap: float = absf((st.source_slot_pos(1) if top else st.goal_slot_pos(1)).x - (st.source_slot_pos(0) if top else st.goal_slot_pos(0)).x)
				for i in beads.size():
					var c: Vector2 = st.source_slot_pos(i) if top else st.goal_slot_pos(i)
					var lp: Vector2 = st.row_label_pos(c, beads[i], r)
					var half_h := fs * 0.5 + 1.0
					# below the peek ring (5 px out from the row, 3 px thick)
					if lp.y - half_h < c.y + Art.bead_extent(beads[i], r).y * 0.5 + 5.0:
						clear = false
					# inside the strip's panel, and above the INPUT sockets
					var floor_y: float = (st.src_port().y - st.PORT_R) if top else (st.size.y - 5.0)
					if lp.y + half_h > floor_y:
						clear = false
					if fs < 11 and Art.text_width(st.level.row_label(top, i), fs, Art.bold()) > gap:
						fits = false
					if width > 1000.0 and (fs != 11 or Art.text_width(st.level.row_label(top, i), fs, Art.bold()) > gap - 6.0):
						fits = false
				# the rows did not move on the INPUT strip, so the letters above are as before
				if top and not is_equal_approx(st.source_slot_pos(0).y, st.STRIP_H * 0.5 - 2):
					clear = false
			_check(clear, "labels: %s sit clear of the ring, the letters and the sockets" % name)
			_check(fits, "labels: %s do not run into each other" % name)
			st.free()
	var st2 = _stage_on("res://levels/mill/02_two_columns.json")
	st2.peek = 3
	_check(st2._peek_hint() == "step 4:  1 + 3  \u2192  4", "labels: a peeked step shows its sum beside the step number")
	st2.free()
	var st3 = _stage_on("res://levels/mill/03_ripple_carry.json")
	st3.peek = 3
	_check(st3._peek_hint() == "step 4", "labels: with no room for the sum the step number stays")
	st3.free()
	DirAccess.remove_absolute(save)


## Word wires: one thick wire carries a 4-bit word, sockets are word-typed or
## bit-typed, and the ADD4 chip is the Ripple Carry circuit as one component.
func _test_word_wires() -> void:
	var ww := LevelData.load_file("res://levels/mill/09_word_wires.json")
	var ripple := LevelData.load_file("res://levels/mill/03_ripple_carry.json")
	_check(LevelData.MILL_PACK[LevelData.MILL_PACK.size() - 1] == ww.path and ww.title == "Word Wires", "word wires: it is the last Arithmetic puzzle")
	_check(ripple.chip == "add4" and BlockDefs.CHIPS["add4"] == ripple.path, "word wires: solving Ripple Carry makes the ADD4 chip")
	_check(ww.tools == {"add4": 1} and ww.stars == [1, 2] and ww.new_blocks == ["add4"], "word wires: the toolbar holds the one chip, target 1")
	_check(ww.widths == {"in": [4.0, 4.0], "out": [0.0, 4.0]} and ww.inputs == ["A", "B"] and ww.outputs == ["Co", "S"], "word wires: A, B and S are words, Co is a bit")
	# a word bead
	var wb := Bead.parse("W9")
	_check(wb.is_word() and not wb.is_bit() and wb.value == 9 and wb.describe() == "9" and wb.key() == Bead.word(9).key(), "word wires: W9 is a word holding 9")
	_check(not Bead.bit(1).is_word() and not Bead.number(9).is_word() and Bead.number(9).key() != wb.key(), "word wires: a bit and a Coding number are not words")
	# every row is a true sum: Co is worth 16
	var true_rows := true
	for k in ww.source_specs.size():
		var a := int(str(ww.source_specs[k][0]).substr(1))
		var b := int(str(ww.source_specs[k][1]).substr(1))
		var total := int(str(ww.goal_specs[k][0])) * 16 + int(str(ww.goal_specs[k][1]).substr(1))
		if a > 15 or b > 15 or total != a + b or ww.row_label(true, k) != "%d + %d" % [a, b] or ww.row_label(false, k) != str(a + b):
			true_rows = false
	_check(true_rows, "word wires: every GOAL row and label is A + B, with Co worth 16")
	# the reference: one chip, four wires, three stars
	var ref := CircuitGraph.from_dict(ww.solution)
	var rr := ww.run(ref)
	_check(LevelData.solved(rr) and ref.scored_blocks().size() == 1 and ww.star_rating(1) == 3, "word wires: the reference earns three stars with one chip")
	_check((rr["output"][2] as Bead).key() == "row:on1,word1", "word wires: 9 + 8 gives Co 1 and S 1")
	var seq := SeqSolver.evaluate(ref, ww)
	_check(seq["success"] and seq["moments"][2]["wire_v"] == [9, 8, 1, 1], "word wires: peek reads 9 and 8 in, carry 1 and sum 1 out")
	# sockets are typed: thick fits thick, thin fits thin
	_check(ref.port_width("src", false, 0) == 4 and ref.port_width("goal", true, 0) == 0 and ref.port_width("goal", true, 1) == 4
		and ref.port_width("b1", true, 1) == 4 and ref.port_width("b1", false, 0) == 0 and ref.port_width("b1", false, 1) == 4, "word wires: socket widths")
	_check(ref.wire_width(0) == 4 and ref.wire_width(2) == 0 and ref.wire_width(3) == 4, "word wires: wires from word sockets are thick, the carry's is thin")
	_check(ref.can_connect("b1", 1, "goal", 0) == "width" and ref.can_connect("b1", 0, "goal", 1) == "width" and ref.can_connect("src", 0, "goal", 0) == "width",
		"word wires: a thick wire is refused by a bit socket, and a thin one by a word socket")
	_check(ref.can_connect("src", 0, "goal", 1) == "" and ref.can_connect("b1", 0, "goal", 0) == "" and ref.can_connect("src", 1, "b1", 0) == "", "word wires: matching sockets join")
	# every other puzzle has bit sockets only, so nothing is refused for width
	var no_words := true
	for p in LevelData.ALL:
		if p == ww.path:
			continue
		var lv := LevelData.load_file(p)
		if lv == null:
			continue
		if not lv.widths.is_empty() or lv.tools.has("add4"):
			no_words = false
		var g := lv.new_graph()
		if not g.src_w.is_empty() or not g.goal_w.is_empty():
			no_words = false
	_check(no_words, "word wires: no other puzzle has a word socket or the ADD4 chip")
	for t in BlockDefs.DEFS:
		if t != "add4":
			_check(not BlockDefs.DEFS[t].has("in_w") and BlockDefs.port_width(t, true, 0) == 0 and BlockDefs.port_width(t, false, 0) == 0, "word wires: %s has bit sockets only" % t)
	# trick circuits: every wiring the sockets allow. Each chip input takes A,
	# B or nothing; S takes A, B, the chip's S or nothing; Co the chip's Co or
	# nothing. Only A and B into the chip (either way round) passes.
	var passing: Array = []
	for ca in 3:
		for cb in 3:
			for gs in 4:
				for gc in 2:
					var wires: Array = []
					if ca > 0:
						wires.append(["src", ca - 1, "c", 0])
					if cb > 0:
						wires.append(["src", cb - 1, "c", 1])
					if gs == 3:
						wires.append(["c", 1, "goal", 1])
					elif gs > 0:
						wires.append(["src", gs - 1, "goal", 1])
					if gc == 1:
						wires.append(["c", 0, "goal", 0])
					var g := _circuit(ww, [["c", "add4", ""]], wires)
					var legal := true
					for w in g.wires:
						if g.can_connect(w["from"], w["fp"], w["to"], w["tp"]) == "width":
							legal = false
					if legal and ww.run(g)["success"]:
						passing.append([ca, cb, gs, gc])
	_check(passing == [[1, 2, 3, 1], [2, 1, 3, 1]], "word wires: of the 72 wirings the sockets allow, only A + B through the chip passes")
	# the chip is the Ripple Carry circuit: the same answer for all 256 sums
	var rg := CircuitGraph.from_dict(ripple.solution)
	rg.set_io(ripple)
	var same := true
	for a in 16:
		for b in 16:
			var row: Array = []
			for k in range(3, -1, -1):
				row.append(str((a >> k) & 1))
			for k in range(3, -1, -1):
				row.append(str((b >> k) & 1))
			var out: Array = rg.evaluate([Bead.parse(row)], [])["output"]
			var total := 0
			if out.size() == 1:
				for c in (out[0] as Bead).cells:
					total = total * 2 + int(c["v"])
			var chip: Array = BlockDefs.chip_out("add4", [a, b])
			if out.size() != 1 or chip[0] * 16 + chip[1] != total or total != a + b:
				same = false
	_check(same, "word wires: ADD4 gives what the Ripple Carry reference gives, for all 256 sums")
	# a mismatched wire forced in (an old save, the fuzzer) fails without a crash
	var forced := _circuit(ww, [["c", "add4", ""]], [["src", 0, "c", 0], ["src", 1, "c", 1], ["c", 1, "goal", 0], ["c", 0, "goal", 1]])
	_check(not ww.run(forced)["success"] and not SeqSolver.evaluate(forced, ww)["success"], "word wires: crossed outputs fail")
	# on the board
	var st = _stage_on(ww.path)
	_check(st.word_tag(9, 4) == "9 (1001)" and st.word_tag(0, 4) == "0 (0000)", "word wires: a peeked thick wire reads as its number and its bits")
	_check(st.wire_thickness(4) > st.wire_thickness(0) * 1.5, "word wires: a word wire is drawn thick")
	st.add_block("add4", Vector2(500, 300))
	var cid: String = st.graph.user_blocks()[0]
	var said: Array = []
	st.message.connect(func(m): said.append(m))
	st._join({"from": cid, "fp": 1}, {"id": CircuitGraph.GOAL, "idx": 0, "io": "in"})
	_check(st.graph.wires.is_empty() and said.size() == 1 and (said[0] as String).contains("thick socket"), "word wires: the board refuses a thick wire into the Co socket, and says why")
	st._join({"from": cid, "fp": 0}, {"id": CircuitGraph.GOAL, "idx": 1, "io": "in"})
	_check(st.graph.wires.is_empty() and said.size() == 2 and (said[1] as String).contains("thin wire"), "word wires: the board refuses a thin wire into the S socket, and says why")
	st._join({"from": cid, "fp": 1}, {"id": CircuitGraph.GOAL, "idx": 1, "io": "in"})
	st._join({"from": CircuitGraph.SRC, "fp": 0}, {"id": cid, "idx": 0, "io": "in"})
	_check(st.graph.wires.size() == 2 and said.size() == 2, "word wires: matching sockets join on the board")
	st.peek = 2
	_check(st._peek_hint() == "step 3:  9 + 8  \u2192  17", "word wires: a peeked step shows its sum")
	st.free()


func _test_stage_fanout() -> void:
	var save := "user://progress_stage_test.cfg"
	root.get_node("Game").use_save_file(save)
	for case in [[LevelData.GATE_PACK[8], true], [LevelData.MEMORY_PACK[0], true], ["res://levels/mill/01_place_value.json", true], [LevelData.LOGIC_PACK[3], false]]:
		var st = _stage_on(case[0])
		var g: CircuitGraph = st.graph
		var name: String = str(case[0]).get_file()
		var type: String = st.level.tool_types()[0]
		st.add_block(type, Vector2(400, 300))
		st.add_block(type, Vector2(760, 300))
		var ids: Array = g.user_blocks()
		var from: Vector2 = st.src_port(0)
		# drag INPUT to the first part, then INPUT again to the second
		for id in ids:
			var to: Vector2 = st.port_pos(id, true, 0)
			st._press(from)
			st._motion(to)
			st._release(to)
		if case[1]:
			_check(g.wires_from("src", 0).size() == 2, "stage %s: dragging from a used output adds a second wire" % name)
			# and by taps: tap the socket, then tap where the wire goes
			var gp: Vector2 = st.goal_port(0)
			st._press(from)
			st._release(from)
			_check(g.wires_from("src", 0).size() == 2 and st._tap_wire != null, "stage %s: tapping a used output keeps its wires" % name)
			st._press(gp)
			st._release(gp)
			_check(g.wires_from("src", 0).size() == 3, "stage %s: a tapped third wire joins the other two" % name)
			# pulling a wire off its input end removes just that one
			var in_p: Vector2 = st.port_pos(ids[0], true, 0)
			st._press(in_p)
			st._motion(Vector2(600, 500))
			st._release(Vector2(600, 500))
			_check(g.wires_from("src", 0).size() == 2 and g.wire_to(ids[0], 0) < 0, "stage %s: dragging a wire off its input removes only that wire" % name)
			# an input still swaps: a new wire into a used input replaces the old
			var before: int = g.wires.size()
			st._press(st.src_port(0))
			st._motion(st.port_pos(ids[1], true, 0))
			st._release(st.port_pos(ids[1], true, 0))
			_check(g.wires.size() == before, "stage %s: an input socket keeps one wire" % name)
		else:
			_check(g.wires.size() == 1 and g.wires[0]["to"] == ids[1], "stage %s: Coding moves the wire instead of adding one" % name)
		st.free()
	DirAccess.remove_absolute(save)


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
	var b := g.add_block("not", "", Vector2.ZERO)
	g.connect_ports(a, 0, b, 0)
	_check(g.can_connect(b, 0, a, 1) == "" and g.can_connect(a, 0, a, 1) == "", "memory: a wire may loop back")
	g.remove_block(b)
	var gates_g := LevelData.load_file(LevelData.GATE_PACK[0]).new_graph()
	var ga := gates_g.add_block("or", "", Vector2.ZERO)
	var gb := gates_g.add_block("not", "", Vector2.ZERO)
	gates_g.connect_ports(ga, 0, gb, 0)
	_check(gates_g.can_connect(gb, 0, ga, 1) == "loop" and gates_g.can_connect(ga, 0, ga, 1) == "loop", "gates: loops are still refused")
	# sticky OR: once on, stays on. Its output feeds the GOAL and itself.
	g.connect_ports("src", 0, a, 0)
	g.connect_ports(a, 0, "goal", 0)
	g.connect_ports(a, 0, a, 1)
	_check(g.wires.size() == 3, "memory: one output feeds two wires")
	var res := lv.run(g)
	_check(res["success"], "memory: OR fed back holds a 1")
	_check(lv.star_rating(g.scored_blocks().size()) == 3 and g.scored_blocks().size() == 1, "memory: the one-gate loop earns three stars")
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
	var got := _mem_outputs(l5, d).replace("off0", "0").replace("on1", "1")
	_check(l5.run(d)["success"], "memory: flip-flop shows D one tick late")
	_check(got == " ".join(want), "memory: flip-flop output is the input moved one tick on")
	# the 2-bit counter counts
	var l8 := _mem_level(8)
	_check(l8.run(CircuitGraph.from_dict(l8.solution))["success"], "memory: 2-bit counter counts")
	# a NOT feeding itself never settles: unstable, and never a win
	var osc := lv.new_graph()
	var n := osc.add_block("not", "", Vector2.ZERO)
	osc.connect_ports(n, 0, n, 0)
	osc.connect_ports(n, 0, "goal", 0)
	var ores := lv.run(osc)
	_check(ores["unstable"] and not ores["success"], "memory: a NOT loop is unstable")
	# a flip-flop wired to itself, through a NOT, is a steady toggle (stable)
	var tg := lv.new_graph()
	var tf := tg.add_block("dff", "", Vector2.ZERO)
	var tn := tg.add_block("not", "", Vector2.ZERO)
	tg.connect_ports(tf, 0, tn, 0)
	tg.connect_ports(tn, 0, tf, 0)
	tg.connect_ports(tf, 0, "goal", 0)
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
	var lv := _power_level(9)
	var g := CircuitGraph.from_dict(lv.solution)
	g.set_io(lv)
	var a_on := PowerSolver.solve(g, lv, {"A": 1, "B": 0})
	_check(a_on["bright"]["b4"] == "lit" and a_on["bright"]["b5"] == "unlit", "diode blocks current going backwards")
	_check(not a_on["closed"]["b3"] and a_on["across"]["b3"] < 0.0, "a blocking diode reads as reverse-biased")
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
	var l12 := _power_level(10)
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
	_check(br["success"] and br.get("shortcut", "") == "transistor" and not LevelData.solved(br), "a shortcut round the lesson's part matches the goal but is not a pass")
	_check(l13.star_rating(2, true) == 0 and l13.star_rating(3) == 3 and l13.star_rating(l13.stars[1]) >= 2 and l13.star_rating(99) == 1, "stars: none for a shortcut, 3 on target, 2 near it, 1 well over")
	# two transistors in a row: AND
	var l14 := _power_level(14)
	var ag := CircuitGraph.from_dict(l14.solution)
	ag.set_io(l14)
	_check(PowerSolver.solve(ag, l14, {"A": 1, "B": 0})["bright"]["b5"] == "unlit" and PowerSolver.solve(ag, l14, {"A": 1, "B": 1})["bright"]["b5"] == "lit", "two transistors in a row make AND")


## How relays, diodes and transistors settle.
func _test_settling() -> void:
	# a buzzer: the relay's own contact feeds its coil, so it never comes to rest
	var l9 := _power_level(11)
	var bz := l9.new_graph()
	bz.add_block("relay", "relay=NC", Vector2.ZERO, "r")
	bz.add_block("bulb", "L1", Vector2.ZERO, "b")
	bz.connect_ports("src", 0, "r", 1)
	bz.connect_ports("r", 1, "r", 0)
	bz.connect_ports("r", 0, "goal", 0)
	bz.connect_ports("r", 1, "b", 0)
	bz.connect_ports("b", 0, "goal", 0)
	var bs := PowerSolver.solve(bz, l9, {"A": 0})
	_check(bs["unstable"] and not bs["short"], "settling: a buzzer is unstable")
	var coil_on: bool = absf(bs["coil"]["r"]) >= PowerSolver.PULL_AMPS - 1e-6
	_check(bs["contact"]["r"] == (absf(bs["amps"].get("r", 0.0)) > 1e-6), "settling: a buzzer's contact matches its current")
	_check(coil_on == bs["contact"]["r"] and (bs["bright"]["b"] == "lit") == bs["contact"]["r"], "settling: a buzzer's coil and lamp match its contact")
	var bres := l9.run(bz)
	var no_slot := true
	for ok in bres["slots"]:
		no_slot = no_slot and not ok
	_check(bres["unstable"] and not bres["success"] and no_slot and bres["moments"][0]["unstable"], "settling: a buzzer fails every step")
	var good := l9.run(CircuitGraph.from_dict(l9.solution))
	_check(not good["unstable"] and not good["moments"][0]["unstable"], "settling: the inverter is stable")
	# a transistor that pulls its own gate down flips for ever too
	var r6 := LevelData.load_file(LevelData.RELAY_PACK[5])
	var sb := r6.new_graph()
	sb.add_block("resistor", "r=2", Vector2.ZERO, "x")
	sb.add_block("transistor", "", Vector2.ZERO, "t")
	sb.add_block("bulb", "Q", Vector2.ZERO, "b")
	sb.connect_ports("src", 0, "x", 0)
	sb.connect_ports("x", 0, "t", 1)
	sb.connect_ports("x", 0, "t", 0)
	sb.connect_ports("t", 0, "goal", 0)
	sb.connect_ports("x", 0, "b", 0)
	sb.connect_ports("b", 0, "goal", 0)
	var ss := PowerSolver.solve(sb, r6, {"A": 0})
	_check(ss["unstable"], "settling: a transistor on its own gate is unstable")
	_check(ss["closed"]["t"] == (absf(ss["amps"].get("t", 0.0)) > 1e-6), "settling: an unstable transistor's state matches its current")
	# a short that only shows up on the way to the settled state is not a short:
	# T2 is always on and holds T1's gate down, so T1 never conducts
	var r7 := LevelData.load_file(LevelData.RELAY_PACK[6])
	var tt := r7.new_graph()
	tt.add_block("resistor", "r=6", Vector2.ZERO, "x")
	tt.add_block("transistor", "", Vector2.ZERO, "t2")
	tt.add_block("transistor", "", Vector2.ZERO, "t1")
	tt.connect_ports("src", 0, "x", 0)
	tt.connect_ports("x", 0, "t2", 1)
	tt.connect_ports("t2", 0, "goal", 0)
	tt.connect_ports("src", 0, "t2", 0)
	tt.connect_ports("x", 0, "t1", 0)
	tt.connect_ports("src", 0, "t1", 1)
	tt.connect_ports("t1", 0, "goal", 0)
	var ts := PowerSolver.solve(tt, r7, {"A": 0, "B": 0})
	_check(not ts["short"] and not ts["unstable"], "settling: a passing short is not reported")
	_check(_near(ts["battery_i"], 1.0) and ts["closed"]["t2"] and not ts["closed"]["t1"], "settling: the held-down transistor stays off and 1 A flows")
	# a bare wire across the battery is still a short, and it is not unstable
	var w := r7.new_graph()
	w.connect_ports("src", 0, "goal", 0)
	var ws := PowerSolver.solve(w, r7, {"A": 0, "B": 0})
	_check(ws["short"] and not ws["unstable"], "settling: a bare wire is a short, not unstable")
	# four coils in one series loop carry the same current, so they all agree
	var r8 := LevelData.load_file(LevelData.RELAY_PACK[7])
	var cg := r8.new_graph()
	var prev := "src"
	for k in 4:
		var rid := "r%d" % k
		cg.add_block("relay", "relay=NO", Vector2.ZERO, rid)
		cg.connect_ports(prev, 0, rid, 0)
		prev = rid
	cg.connect_ports(prev, 0, "goal", 0)
	var cs := PowerSolver.solve(cg, r8, {"A": 0, "B": 0})
	var same := true
	for k in 4:
		same = same and cs["contact"]["r%d" % k] == cs["contact"]["r0"]
	_check(same and cs["contact"]["r0"] and not cs["unstable"], "settling: four coils in series all pull in")
	# a diode with a loose end carries nothing, so it does not read as conducting
	var l11 := _power_level(9)
	var dd := l11.new_graph()
	dd.add_block("diode", "", Vector2.ZERO, "d")
	dd.connect_ports("src", 0, "d", 0)
	var ds := PowerSolver.solve(dd, l11, {"A": 0, "B": 0})
	_check(not ds["closed"]["d"] and not ds["unstable"], "settling: a dangling diode is not conducting")
	dd.add_block("switch", "sw=A", Vector2.ZERO, "s")
	dd.connect_ports("d", 0, "s", 0)
	dd.connect_ports("s", 0, "goal", 0)
	_check(not PowerSolver.solve(dd, l11, {"A": 0, "B": 0})["closed"]["d"], "settling: a diode before an open switch is not conducting")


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
		par_ok = par_ok and _near(s["wire_i"][k], 1.0)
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
	var lv9 := _power_level(11)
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
		if t in BlockDefs.WORD_CHIPS:
			# its sockets are its puzzle's, gathered into words: see _test_word_wires
			_check(LevelData.ALL.has(BlockDefs.CHIPS[t]), "chip %s: its puzzle is in the game" % t)
			continue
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
	# (the save wipe is checked by tools/capture.gd, which runs with autoloads;
	# saving and loading are in _test_saves)
	# landing notes: a C-major scale plus backing chords
	var sfx = load("res://scripts/autoload/Sfx.gd").new()
	sfx._build()
	for k in 8:
		_check(sfx._streams.has("note_%d" % k) and sfx._streams.has("chord_%d" % k), "note and chord %d" % k)
	for nm in ["click", "tap", "detent", "clunk", "relay", "tick", "tock", "wire_off"]:
		var clip: AudioStreamWAV = sfx._streams.get(nm)
		_check(clip != null and clip.mix_rate == sfx.CLICK_RATE and clip.get_length() < 0.12, "click sound %s is short and crisp" % nm)
	# a dial spinning back: one built run for each count of positions passed
	_check(sfx.dial_run_name(1) == "detent" and sfx.dial_run_name(2) == "dial_run_2" and sfx.dial_run_name(4) == "dial_run_4", "dial run: one click for each position passed")
	_check(sfx.dial_run_name(20) == "dial_run_%d" % sfx.RUN_MAX, "dial run: very long dials use the longest run")
	var one_len: float = (sfx._streams["detent"] as AudioStreamWAV).get_length()
	for n in range(2, sfx.RUN_MAX + 1):
		var run: AudioStreamWAV = sfx._streams.get("dial_run_%d" % n)
		_check(run != null and absf(run.get_length() - ((n - 1) * sfx.RUN_GAP + one_len)) < 0.002, "dial run %d: clicks %s s apart" % [n, sfx.RUN_GAP])
	sfx.free()


## A save file as an old version wrote it: entries under puzzle positions.
func _old_save(version: int, stars: Dictionary, fails := {}, briefs := {}) -> ConfigFile:
	var cfg := ConfigFile.new()
	for k in stars:
		cfg.set_value("stars", str(k), stars[k])
	for k in fails:
		cfg.set_value("fails", str(k), fails[k])
	for k in briefs:
		cfg.set_value("briefs", str(k), briefs[k])
	if version > 1:
		cfg.set_value("settings", "save_version", version) # version 1 wrote none
	return cfg


## The promise made to the player on the shortcut card is "this solution will
## not work in every circumstance", so the three-star answer must be the
## general one. Checked for every puzzle with a required part:
##  - the reference answer uses the part and earns three stars;
##  - in it, each switch is a signal: it feeds only control inputs (a relay's
##    coil, a transistor's gate), and no two switches share one;
##  - the toolbar holds no part the reference answer doesn't use.
## SPARE lists the puzzles allowed spare parts, each for a stated reason.
const SPARE := {}


func _test_general_solutions() -> void:
	for path in LevelData.ALL:
		var lvl := LevelData.load_file(path)
		var name := str(path).get_file()
		var sol := CircuitGraph.from_dict(lvl.solution)
		var used := {}
		for id in sol.user_blocks():
			var t: String = sol.blocks[id]["type"]
			used[t] = int(used.get(t, 0)) + 1
		if not SPARE.has(path):
			var spare := ""
			for t in lvl.tools:
				if int(lvl.tools[t]) < 99 and int(lvl.tools[t]) > int(used.get(t, 0)):
					spare = t
			_check(spare == "", "%s: no spare %s on the toolbar" % [name, spare])
		if not lvl.checks.is_empty():
			_check(LevelData.solved(lvl.run(sol)), name + ": the reference answer passes every hidden check")
			_check(lvl.shortcut_note != "", name + ": a puzzle with hidden checks has its own shortcut note")
			_check_tokens(lvl.shortcut_note, name + " shortcut note")
		if lvl.require.is_empty():
			continue
		var res := lvl.run(sol)
		_check(res["success"] and not res.has("shortcut"), name + ": the reference answer is not a shortcut")
		_check(lvl.star_rating(sol.scored_blocks().size(), res.has("shortcut")) == 3, name + ": the reference answer earns three stars")
		var fed := {}
		var general := true
		for w in sol.wires:
			if not sol.blocks.has(w["from"]) or sol.blocks[w["from"]]["type"] != "switch":
				continue
			var to_type: String = sol.blocks[w["to"]]["type"] if sol.blocks.has(w["to"]) else ""
			var key := "%s:%d" % [w["to"], w["tp"]]
			if not (to_type in ["relay", "transistor"]) or int(w["tp"]) != 0 or fed.has(key):
				general = false
			fed[key] = true
		_check(general, name + ": each switch only works a coil or gate of its own (a general solution)")


## A circuit from lists: blocks as [id, type, param], wires as [from, fp, to, tp].
func _circuit(lvl: LevelData, blocks: Array, wires: Array) -> CircuitGraph:
	var g := lvl.new_graph()
	for b in blocks:
		g.add_block(b[1], b[2], Vector2.ZERO, b[0])
	for w in wires:
		g.connect_ports(w[0], w[1], w[2], w[3])
	return g


func _permutations(items: Array) -> Array:
	if items.size() <= 1:
		return [items]
	var out: Array = []
	for i in items.size():
		var rest := items.duplicate()
		rest.remove_at(i)
		for p in _permutations(rest):
			out.append([items[i]] + p)
	return out


## Routes the level audit found (docs/SCORING_AUDIT.md), kept as tests.
func _test_audit_routes() -> void:
	var coils := [["src", 0, "s1", 0], ["src", 0, "s2", 0]]
	# AND from Relays: the switches in the lamp's loop, with two relays wired in but idle
	var r_and := LevelData.load_file(LevelData.RELAY_PACK[1])
	var padded := _circuit(r_and, [["s1", "switch", "sw=A"], ["s2", "switch", "sw=B"], ["r1", "relay", "relay=NC"], ["r2", "relay", "relay=NC"], ["q", "bulb", "Q"]],
		[["src", 0, "s1", 0], ["s1", 0, "s2", 0], ["s2", 0, "r1", 1], ["r1", 1, "r2", 1], ["r2", 1, "q", 0], ["q", 0, "goal", 0]])
	var pr := r_and.run(padded)
	_check(pr["success"] and pr.get("shortcut", "") == "relay", "audit: idle relays don't hide a switch in the lamp's loop")
	# the same gate with each switch on the minus side of its coil is still general
	var low := _circuit(r_and, [["s1", "switch", "sw=A"], ["s2", "switch", "sw=B"], ["r1", "relay", "relay=NO"], ["r2", "relay", "relay=NO"], ["q", "bulb", "Q"]],
		[["src", 0, "r1", 0], ["r1", 0, "s1", 0], ["s1", 0, "goal", 0], ["src", 0, "r2", 0], ["r2", 0, "s2", 0], ["s2", 0, "goal", 0],
		["src", 0, "r1", 1], ["r1", 1, "r2", 1], ["r2", 1, "q", 0], ["q", 0, "goal", 0]])
	var lr := r_and.run(low)
	_check(lr["success"] and not lr.has("shortcut"), "audit: a switch on the minus side of its own coil is general")
	# NOR from Relays: both switches on one coil, a second relay idle
	var r_nor := LevelData.load_file(LevelData.RELAY_PACK[4])
	var one := _circuit(r_nor, [["s1", "switch", "sw=A"], ["s2", "switch", "sw=B"], ["r1", "relay", "relay=NC"], ["r2", "relay", "relay=NC"], ["q", "bulb", "Q"]],
		coils + [["s1", 0, "r1", 0], ["s2", 0, "r1", 0], ["r1", 0, "goal", 0], ["src", 0, "r1", 1], ["r1", 1, "r2", 1], ["r2", 1, "q", 0], ["q", 0, "goal", 0]])
	var nr := r_nor.run(one)
	_check(nr["success"] and nr.get("shortcut", "") == "relay", "audit: two switches on one coil is a shortcut")
	# Transistor NOT: the switch pulls the lamp's wire down itself, the transistor idle
	var r_not := LevelData.load_file(LevelData.RELAY_PACK[5])
	var sw_down := _circuit(r_not, [["s1", "switch", "sw=A"], ["res", "resistor", "r=2"], ["t1", "transistor", ""], ["q", "bulb", "Q"]],
		[["src", 0, "res", 0], ["res", 0, "q", 0], ["q", 0, "goal", 0], ["res", 0, "s1", 0], ["s1", 0, "t1", 1], ["src", 0, "t1", 0], ["t1", 0, "goal", 0]])
	var sr := r_not.run(sw_down)
	_check(not sr["success"] or sr.get("shortcut", "") == "transistor", "audit: a switch doing the transistor's job is a shortcut")
	# a short circuit names only the wires it runs along (a player's circuit:
	# the switch joins + to a wire that runs past the bulb straight to -)
	var shorted := _circuit(r_not, [["s", "switch", "sw=A"], ["q", "bulb", "Q"], ["res", "resistor", "r=2"], ["t", "transistor", ""]],
		[["src", 0, "s", 0], ["src", 0, "q", 0], ["s", 0, "t", 0], ["s", 0, "res", 0], ["q", 0, "res", 0], ["q", 0, "goal", 0],
		["res", 0, "t", 1], ["res", 0, "goal", 0], ["t", 0, "goal", 0]])
	shorted.set_io(r_not)
	var sm: Dictionary = PowerSolver.solve(shorted, r_not, {"A": 1})
	var sw_ids: Array = sm.get("short_wires", [])
	sw_ids.sort()
	_check(sm["short"] and sw_ids == [0, 3, 4, 5], "short circuit: only the wires on the shorted path are marked")
	var how_many := LevelData.load_file("res://levels/data/12_how_many.json")
	var free := _circuit(how_many, [["b1", "measure", "len"], ["b2", "map", "+1"], ["b3", "map", "+1"], ["b4", "map", "x2"]],
		[["b1", 0, "b2", 0], ["b2", 0, "b3", 0], ["b3", 0, "b4", 0], ["b4", 0, "goal", 0]])
	_check(not how_many.run(free)["success"], "audit: no answer from parts that never touch the INPUT")
	_check(free.scored_blocks().size() == 4, "audit: every part feeding the GOAL is counted")
	# Gated Latch: the answer must not depend on the order the parts were placed in
	var latch := LevelData.load_file(LevelData.MEMORY_PACK[3])
	var parts: Array = latch.solution["blocks"]
	var all_pass := true
	for order in _permutations(range(parts.size())):
		var d := {"blocks": [], "wires": latch.solution["wires"]}
		for i in order:
			d["blocks"].append(parts[i])
		all_pass = all_pass and latch.run(CircuitGraph.from_dict(d))["success"]
	_check(all_pass, "audit: the gated latch passes in every placement order")
	# and so does every other Memory answer, now that outputs fan out
	for mpath in LevelData.MEMORY_PACK:
		var ml := LevelData.load_file(mpath)
		var mparts: Array = ml.solution["blocks"]
		var m_ok := true
		for order in _permutations(range(mparts.size())):
			var md := {"blocks": [], "wires": ml.solution["wires"]}
			for i in order:
				md["blocks"].append(mparts[i])
			m_ok = m_ok and LevelData.solved(ml.run(CircuitGraph.from_dict(md)))
		_check(m_ok, "audit: %s passes in every placement order" % str(mpath).get_file())
	# Spot the Rise: circuits that only pulse while a key is held are not edge detectors
	var rise := LevelData.load_file(LevelData.MEMORY_PACK[9])
	var pulse := _circuit(rise, [["b1", "and", ""], ["b3", "dff", ""], ["b4", "not", ""]],
		[["src", 0, "b1", 0], ["b1", 0, "goal", 0], ["b1", 0, "b3", 0], ["b3", 0, "b4", 0], ["b4", 0, "b1", 1]])
	_check(not rise.run(pulse)["success"], "audit: a pulsing circuit is not an edge detector")
	var toggle := _circuit(rise, [["b1", "dff", ""], ["b3", "not", ""], ["b4", "and", ""]],
		[["b1", 0, "b3", 0], ["b3", 0, "b1", 0], ["b1", 0, "b4", 1], ["src", 0, "b4", 0], ["b4", 0, "goal", 0]])
	_check(not rise.run(toggle)["success"], "audit: a free-running toggle is not an edge detector")


func _test_saves() -> void:
	_test_general_solutions()
	_test_audit_routes()
	# small screens shorten the relay's label
	BlockDefs.compact = true
	_check(BlockDefs.param_label("relay=NO")[0] == "NO" and BlockDefs.param_label("relay=NC")[0] == "NC", "compact: a relay shows NO and NC")
	BlockDefs.compact = false
	_check(BlockDefs.param_label("relay=NC")[0] == "normally closed", "roomy: a relay shows the full words")
	_check(BlockDefs.is_compact(800) and not BlockDefs.is_compact(1280), "compact: windows under 1000 pixels wide")
	var GameScript = load("res://scripts/autoload/Game.gd")
	_check(GameScript.key_of("res://levels/power/11_inverter.json") == "power/11_inverter", "saves: key_of is the level file name")
	_check(GameScript.key_of("res://levels/data/12_how_many.json") == "data/12_how_many", "saves: key_of keeps the folder")
	# the frozen version-4 order must not follow the live pack lists
	var v4: Array = LevelData.V4_ORDER
	_check(v4.size() == 51, "saves: version 4 had 51 puzzles")
	_check(v4[0] == "res://levels/logic/01_hello_wire.json", "saves: v4 position 0")
	_check(v4[1] == "res://levels/logic/02_secret_message.json", "saves: v4 position 1")
	_check(v4[12] == "res://levels/data/13_high_score.json", "saves: v4 position 12")
	_check(v4[14] == "res://levels/data/15_slice.json", "saves: v4 position 14")
	_check(v4[21] == "res://levels/gates/01_flip_it.json", "saves: v4 position 21")
	_check(v4[31] == "res://levels/power/01_first_light.json", "saves: v4 position 31")
	_check(v4[40] == "res://levels/power/10_changeover.json", "saves: v4 position 40")
	_check(v4[41] == "res://levels/memory/01_stay_on.json", "saves: v4 position 41")
	_check(v4[50] == "res://levels/memory/10_spot_the_rise.json", "saves: v4 position 50")
	# version 1: Secret Message did not exist, so positions from 1 up move on one
	var c1 := _old_save(1, {0: 3, 1: 2, 9: 1}, {1: 4}, {0: true, 2: true})
	c1.set_value("boards", "0", "{}")
	c1.set_value("settings", "sound", false)
	GameScript._migrate(c1)
	_check(c1.get_value("stars", "logic/01_hello_wire", 0) == 3, "saves v1: first puzzle keeps its stars")
	_check(c1.get_value("stars", "logic/03_only_red", 0) == 2, "saves v1: old puzzle 2 is Only Red")
	_check(c1.get_value("stars", "logic/11_spreadsheet", 0) == 1, "saves v1: old puzzle 10 is Spreadsheet")
	_check(not c1.has_section_key("stars", "logic/02_secret_message"), "saves v1: Secret Message has no stars")
	_check(c1.get_section_keys("stars").size() == 3, "saves v1: no star is lost or added")
	_check(c1.get_value("fails", "logic/03_only_red", 0) == 4, "saves v1: failed runs move with the puzzle")
	_check(c1.has_section_key("briefs", "logic/01_hello_wire") and c1.has_section_key("briefs", "logic/04_reds_first") and c1.get_section_keys("briefs").size() == 2, "saves v1: opened help cards move with the puzzle")
	_check(not c1.has_section("boards"), "saves v1: saved circuits are dropped")
	_check(c1.get_value("settings", "sound") == false, "saves v1: settings are kept")
	# version 2: positions already count Secret Message
	var c2 := _old_save(2, {0: 3, 1: 2, 15: 1}, {15: 2}, {16: true})
	c2.set_value("boards", "0", "{}")
	GameScript._migrate(c2)
	_check(c2.get_value("stars", "logic/01_hello_wire", 0) == 3 and c2.get_value("stars", "logic/02_secret_message", 0) == 2, "saves v2: positions stay put")
	_check(c2.get_value("stars", "data/13_high_score", 0) == 1, "saves v2: High Score moved up with its stars")
	_check(c2.get_value("fails", "data/13_high_score", 0) == 2, "saves v2: and with its failed runs")
	_check(c2.has_section_key("briefs", "data/14_add_it_up"), "saves v2: Add It Up moved up with its help card")
	_check(not c2.has_section("boards"), "saves v2: saved circuits are dropped")
	# version 3: the same reorder, no circuits to drop
	var c3 := _old_save(3, {15: 2, 16: 3, 12: 1, 13: 2, 14: 3, 17: 1})
	GameScript._migrate(c3)
	_check(c3.get_value("stars", "data/13_high_score", 0) == 2 and c3.get_value("stars", "data/14_add_it_up", 0) == 3, "saves v3: High Score and Add It Up move up")
	_check(c3.get_value("stars", "data/15_slice", 0) == 1 and c3.get_value("stars", "data/16_where", 0) == 2 and c3.get_value("stars", "data/17_no_repeats", 0) == 3, "saves v3: the three they passed move down")
	_check(c3.get_value("stars", "data/18_level_up", 0) == 1 and c3.get_section_keys("stars").size() == 6, "saves v3: the rest stay put")
	# version 4: positions become file names
	var c4 := _old_save(4, {12: 1, 21: 2, 41: 3, 50: 1, 51: 3}, {40: 5}, {31: true})
	GameScript._migrate(c4)
	_check(c4.get_value("stars", "data/13_high_score", 0) == 1 and c4.get_value("stars", "gates/01_flip_it", 0) == 2, "saves v4: positions become file names")
	_check(c4.get_value("stars", "memory/01_stay_on", 0) == 3 and c4.get_value("stars", "memory/10_spot_the_rise", 0) == 1, "saves v4: Memory followed Electronics")
	_check(c4.get_section_keys("stars").size() == 4, "saves v4: a position past the end is dropped")
	_check(c4.get_value("fails", "power/12_changeover", 0) == 5 and c4.has_section_key("briefs", "power/01_first_light"), "saves v4: failed runs and help cards too")
	# version 5: four Electronics files were renamed when the diode puzzles moved up
	var c56 := ConfigFile.new()
	c56.set_value("stars", "power/11_one_way", 3)
	c56.set_value("stars", "power/09_inverter", 2)
	c56.set_value("stars", "power/12_either_lamp", 1)
	c56.set_value("stars", "relay/08_relay_xor", 3)
	c56.set_value("fails", "power/10_changeover", 4)
	c56.set_value("settings", "save_version", 5)
	GameScript._migrate(c56)
	_check(c56.get_value("stars", "power/09_one_way", 0) == 3 and c56.get_value("stars", "power/11_inverter", 0) == 2 and c56.get_value("stars", "power/10_either_lamp", 0) == 1, "saves v5: stars follow the renamed files")
	_check(not c56.has_section_key("stars", "power/11_one_way") and not c56.has_section_key("stars", "power/09_inverter"), "saves v5: the old names are gone")
	_check(c56.get_value("fails", "power/12_changeover", 0) == 4 and c56.get_value("stars", "relay/08_relay_xor", 0) == 3, "saves v5: failed runs move too, other puzzles stay")
	# the current version is left alone
	var c5 := ConfigFile.new()
	c5.set_value("stars", "relay/01_relay_not", 3)
	c5.set_value("settings", "save_version", GameScript.SAVE_VERSION)
	GameScript._migrate(c5)
	_check(c5.get_section_keys("stars") == PackedStringArray(["relay/01_relay_not"]), "saves v5: nothing to migrate")
	_test_save_file(GameScript)


## Loads and saves through a Game node of its own, on a test file.
func _test_save_file(GameScript) -> void:
	var path := "user://progress_test.cfg"
	var g = GameScript.new() # not in the tree, so _ready never reads the real save
	for p in LevelData.ALL:
		g.levels.append(LevelData.load_file(p))
	var gates0: int = g.pack_start("gates")
	# a solved puzzle is open even when the one before it has no stars
	_check(g.is_unlocked(gates0) and not g.is_unlocked(gates0 + 1) and not g.is_unlocked(gates0 + 2), "unlock: only the first puzzle of a pack starts open")
	g._stars[gates0 + 2] = 3
	_check(g.is_unlocked(gates0 + 2), "unlock: a solved puzzle is open")
	_check(not g.is_unlocked(gates0 + 1), "unlock: the unsolved one before it stays locked")
	_check(g.is_unlocked(gates0 + 3), "unlock: the next puzzle opens")
	g._stars.clear()
	var cfg := ConfigFile.new()
	cfg.set_value("stars", "gates/01_flip_it", 2)
	cfg.set_value("stars", "future/01_new_pack", 3) # from a newer build
	cfg.set_value("fails", "future/01_new_pack", 4)
	cfg.set_value("fails", "gates/02_both_keys", 1)
	cfg.set_value("briefs", "future/02_other", true)
	cfg.set_value("intros", "gates", true)
	cfg.set_value("settings", "tutorial_done", true)
	cfg.set_value("settings", "tips_seen", ["peek"])
	cfg.set_value("settings", "save_version", GameScript.SAVE_VERSION)
	cfg.save(path)
	g.use_save_file(path)
	_check(g.get_stars(gates0) == 2 and g.total_stars() == 2, "save file: stars load by file name")
	_check(g.fails(gates0 + 1) == 1 and g.intro_seen("gates") and g.tutorial_done and g.tips_seen.has("peek"), "save file: the rest loads")
	g.set_stars(gates0, 3) # saves
	var back := ConfigFile.new()
	_check(back.load(path) == OK, "save file: written")
	_check(back.get_value("stars", "gates/01_flip_it", 0) == 3, "save file: new stars are written")
	_check(back.get_value("stars", "future/01_new_pack", 0) == 3 and back.get_value("fails", "future/01_new_pack", 0) == 4 and back.get_value("briefs", "future/02_other", false) == true, "save file: entries for unknown puzzles are written back")
	_check(back.get_value("settings", "save_version", 0) == GameScript.SAVE_VERSION, "save file: version is written")
	g.reset_progress()
	back = ConfigFile.new()
	back.load(path)
	_check(g.total_stars() == 0 and not back.has_section("stars") and not back.has_section("fails") and not back.has_section("briefs"), "save file: reset forgets unknown puzzles too")
	# a save that will not load is copied aside before it is overwritten
	# (Godot prints one "ConfigFile parse error" here: that is the test)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[stars]\ngates/01_flip_it=")
	f.close()
	DirAccess.remove_absolute(path + ".bad")
	g.use_save_file(path)
	_check(g.total_stars() == 0, "save file: a broken save loads as empty")
	_check(FileAccess.file_exists(path + ".bad") and FileAccess.get_file_as_string(path + ".bad") == "[stars]\ngates/01_flip_it=", "save file: a broken save is copied to .bad")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + ".bad")
	g.free()


## The level files on disk, the pack lists and each level's own pack and id
## must agree, or a puzzle goes missing or lands under the wrong tab.
func _test_level_lists() -> void:
	var on_disk: Array = []
	for d in DirAccess.get_directories_at("res://levels"):
		for f in DirAccess.get_files_at("res://levels/" + d):
			if f.ends_with(".json"):
				on_disk.append("res://levels/%s/%s" % [d, f])
	for p in on_disk:
		_check(p in LevelData.ALL, "level lists: %s is in a pack list" % p)
	for p in LevelData.ALL:
		_check(p in on_disk, "level lists: %s exists" % p)
		_check(LevelData.ALL.count(p) == 1, "level lists: %s is listed once" % p)
	var lists := {
		"logic": LevelData.LOGIC_PACK, "gates": LevelData.GATE_PACK, "power": LevelData.POWER_PACK,
		"relay": LevelData.RELAY_PACK, "mill": LevelData.MILL_PACK, "memory": LevelData.MEMORY_PACK,
	}
	var listed := 0
	for pack in lists:
		_check(pack in LevelData.PACKS, "level lists: %s has a tab" % pack)
		var list: Array = lists[pack]
		listed += list.size()
		for k in list.size():
			var lvl := LevelData.load_file(list[k])
			if lvl == null:
				_check(false, "level lists: %s loads" % list[k])
				continue
			_check(lvl.pack == pack, "level lists: %s says it is in %s" % [list[k], pack])
			_check(lvl.id == k + 1, "level lists: %s is number %d of its pack" % [list[k], k + 1])
	_check(listed == LevelData.ALL.size(), "level lists: every pack list is part of ALL")
	for pack in LevelData.PACKS:
		_check(lists.has(pack) and not lists[pack].is_empty(), "level lists: %s has puzzles" % pack)
		_check(LevelData.PACK_NAMES.has(pack), "level lists: %s has a name" % pack)
	# a pack's puzzles sit together in ALL: unlocking walks them in order
	var seen := {}
	var last := ""
	for p in LevelData.ALL:
		var lvl := LevelData.load_file(p)
		if lvl == null:
			continue
		if lvl.pack != last:
			_check(not seen.has(lvl.pack), "level lists: %s puzzles sit together" % lvl.pack)
			seen[lvl.pack] = true
			last = lvl.pack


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
		_check(lvl.goal.size() > 0, name + ": has a goal")
		_check_tokens(lvl.brief, name + " brief")
		_check_tokens(lvl.hint, name + " hint")
		_check_tokens(lvl.sums, name + " sums")
	for t in BlockDefs.DEFS:
		_check_tokens(BlockDefs.DEFS[t]["desc"], "desc of " + t)
	var src := FileAccess.get_file_as_string("res://scripts/ui/Puzzle.gd")
	_check_tokens(src.replace("{%s}", ""), "Puzzle.gd messages")
	_check_tokens(FileAccess.get_file_as_string("res://scripts/ui/PuzzleLogic.gd").replace("{%s}", ""), "PuzzleLogic.gd messages")


## The parts of the puzzle screen's messages and layout that run without the game.
## A Stage on a level, sized like the board at the base window.
func _stage_on(path: String):
	var lv := LevelData.load_file(path)
	var st = load("res://scripts/ui/Stage.gd").new()
	st.size = Vector2(1188, 666)
	root.add_child(st)
	st.setup(lv, lv.new_graph())
	return st


func _test_stage() -> void:
	# first-time tips save progress: keep that away from the player's file
	var save := "user://progress_stage_test.cfg"
	root.get_node("Game").use_save_file(save)
	# switch letters stay unique, like lamp names: a new switch takes the next
	# free letter, and changing one to a letter in use swaps the two
	var sw = _stage_on(LevelData.POWER_PACK[6]) # Both Switches: A and B
	sw.add_block_auto("switch")
	sw.add_block_auto("switch")
	var sids: Array = sw.graph.user_blocks()
	_check(sw.graph.blocks[sids[0]]["param"] == "sw=A" and sw.graph.blocks[sids[1]]["param"] == "sw=B", "switches: the second one dropped in is B")
	# tapped pieces land on the emptier half, clear of each other
	var half_w: float = sw.size.x * 0.5
	var c0: float = sw.nodes[sids[0]].position.x + sw.nodes[sids[0]].size.x * 0.5
	var c1: float = sw.nodes[sids[1]].position.x + sw.nodes[sids[1]].size.x * 0.5
	_check((c0 < half_w) != (c1 < half_w), "auto-place: the second piece goes to the other half of the board")
	sw.add_block_auto("bulb")
	sw.add_block_auto("bulb")
	var clear := true
	var all_ids: Array = sw.graph.user_blocks()
	for i in all_ids.size():
		for j in i:
			var ra := Rect2(sw.nodes[all_ids[i]].position, sw.nodes[all_ids[i]].size)
			if ra.grow(8).intersects(Rect2(sw.nodes[all_ids[j]].position, sw.nodes[all_ids[j]].size)):
				clear = false
	_check(clear, "auto-place: four pieces dropped in do not touch")
	sw._cycle_param(sids[0])
	_check(sw.graph.blocks[sids[0]]["param"] == "sw=B" and sw.graph.blocks[sids[1]]["param"] == "sw=A", "switches: changing A to B swaps the other to A")
	sw.queue_free()
	# a held wire end is dropped when its block goes, so it can't be joined
	var st = _stage_on(LevelData.GATE_PACK[0])
	var g: CircuitGraph = st.graph
	var type: String = st.level.tool_types()[0]
	for how in ["clear", "delete"]:
		st.add_block(type, Vector2(500, 300))
		var id: String = g.user_blocks()[0]
		var out_p: Vector2 = st.port_pos(id, false, 0)
		st._press(out_p)
		st._release(out_p)
		_check(st._tap_wire != null and st._tap_wire.get("from") == id, "stage: a tapped socket holds a wire end (%s)" % how)
		st._motion(st.port_pos(id, true, 0))
		if how == "clear":
			st.clear_all()
		else:
			st.delete_block(id)
		_check(st._tap_wire == null and st._hover_port == null, "stage: %s drops a wire end held from a deleted block" % how)
		var gp: Vector2 = st.goal_port(0)
		st._press(gp)
		st._release(gp)
		var dangling := false
		for w in g.wires:
			if not g.blocks.has(w["from"]) or not g.blocks.has(w["to"]):
				dangling = true
		_check(not dangling, "stage: no wire from a deleted block after %s" % how)
		st._tap_wire = null
		st._drag_wire = null
	# _join itself refuses an end whose block is gone
	st._join({"from": "b999", "fp": 0}, {"id": CircuitGraph.GOAL, "idx": 0, "io": "in"})
	_check(g.wires.is_empty(), "stage: joining from a missing block does nothing")
	# a held or dragged block is forgotten when it is deleted
	st.add_block(type, Vector2(500, 300))
	var hid: String = g.user_blocks()[0]
	st._held_block = {"id": hid}
	st.clear_all()
	_check(st._held_block == null, "stage: clear drops the held block")
	st.add_block(type, Vector2(500, 300))
	hid = g.user_blocks()[0]
	st._drag_block = {"id": hid, "offset": Vector2.ZERO, "start": Vector2.ZERO, "held": 0.0, "moved": false, "chip": false}
	st.delete_block(hid)
	_check(st._drag_block == null, "stage: delete drops the dragged block")
	# a held block only shows the delete state beside the board, not by the top bar
	st.add_block(type, Vector2(500, 300))
	hid = g.user_blocks()[0]
	st._held_block = {"id": hid}
	st.move_held(Vector2(-40, -30))
	_check(not st.trash_hover, "stage: no delete state over the top bar")
	st.move_held(Vector2(-40, 200))
	_check(st.trash_hover, "stage: delete state over the toolbar")
	st.clear_all()
	st.free()
	# every part of a wide INPUT row peeks, and rows never answer for each other
	for path in LevelData.MILL_PACK + LevelData.GATE_PACK + LevelData.MEMORY_PACK:
		var s2 = _stage_on(path)
		var src: Array = s2.level.source_preview()
		var name: String = path.get_file()
		if s2.level.can_peek() and not src.is_empty() and (src[0] as Bead).is_row():
			var ok := true
			for i in src.size():
				var c: Vector2 = s2.source_slot_pos(i)
				var half: float = Art.bead_extent(src[i], s2._bead_r()).x * 0.5
				var gap: float = absf(s2.source_slot_pos(1).x - s2.source_slot_pos(0).x) * 0.5 if src.size() > 1 else INF
				for x in [c.x - minf(half, gap) + 1.0, c.x, c.x + minf(half, gap) - 1.0]:
					if s2._bead_at(Vector2(x, c.y)) != i:
						ok = false
			_check(ok, "stage: %s rows peek across their whole width" % name)
		# the strip hint is left out when the rows reach under it
		if not src.is_empty():
			var last_end: float = s2.source_slot_pos(src.size() - 1).x + Art.bead_extent(src[src.size() - 1], s2._bead_r()).x * 0.5
			var all_fit := true
			for pk in [-1, 0]:
				s2.peek = pk
				var hint: String = s2._peek_hint()
				if hint != "" and s2.size.x - 22.0 - Art.text_width(hint, 13, Art.bold()) < last_end:
					all_fit = false
			s2.peek = -1
			_check(all_fit, "stage: %s strip hint clears the bead rows" % name)
		s2.free()
	var wide = _stage_on("res://levels/mill/03_ripple_carry.json")
	_check(wide._peek_hint() == "", "stage: ripple carry has no room for the long hint")
	wide.peek = 0
	_check(wide._peek_hint() == "step 1", "stage: ripple carry still names the peeked step")
	wide.free()
	var roomy = _stage_on(LevelData.GATE_PACK[0])
	_check(roomy._peek_hint() == "point at a bead to see every wire", "stage: a short strip keeps its hint")
	roomy.free()
	DirAccess.remove_absolute(save)


func _test_puzzle_messages() -> void:
	var PL = load("res://scripts/ui/PuzzleLogic.gd")
	# a chip with an empty input socket is named, with the socket
	var m2 := LevelData.load_file("res://levels/mill/02_two_columns.json")
	var g := m2.new_graph()
	var a := g.add_block("add", "", Vector2.ZERO)
	g.connect_ports("src", 0, a, 0)
	g.connect_ports("src", 2, a, 1)
	g.connect_ports(a, 0, "goal", 0)
	var why: String = PL.unwired_reason(g)
	_check(not m2.run(g)["success"] and why.begins_with("The {add} has nothing wired into its Ci socket"), "messages: an unwired chip input is named")
	_check_tokens(why, "unwired input message")
	g.connect_ports("src", 1, a, 2)
	_check(PL.unwired_reason(g) == "", "messages: a fully wired chip is not blamed")
	# a block that is not wired towards the GOAL is left out
	var spare := g.add_block("and", "", Vector2.ZERO)
	g.connect_ports("src", 3, spare, 0)
	_check(PL.unwired_reason(g) == "", "messages: a loose block's empty socket is not blamed")
	var sol := CircuitGraph.from_dict(m2.solution)
	sol.set_io(m2)
	_check(PL.unwired_reason(sol) == "", "messages: the reference answer has no empty socket")
	# a buzzer is found, and the step it happens in
	var l9 := _power_level(11)
	var bz := l9.new_graph()
	bz.add_block("relay", "relay=NC", Vector2.ZERO, "r")
	bz.add_block("bulb", "L1", Vector2.ZERO, "b")
	bz.connect_ports("src", 0, "r", 1)
	bz.connect_ports("r", 1, "r", 0)
	bz.connect_ports("r", 0, "goal", 0)
	bz.connect_ports("r", 1, "b", 0)
	bz.connect_ports("b", 0, "goal", 0)
	_check(PL.unstable_step(l9.run(bz)["moments"]) == 0, "messages: a buzzer's first unstable step is found")
	var ok9 := CircuitGraph.from_dict(l9.solution)
	ok9.set_io(l9)
	_check(PL.unstable_step(l9.run(ok9)["moments"]) == -1, "messages: a settled circuit has no unstable step")
	# the switch is only named when there is just one
	_check(PL.via_switch([]) == "" and PL.via_switch(["A"]) == " through switch A", "messages: one switch is named")
	_check(PL.via_switch(["A", "B"]) == " through a switch", "messages: with two switches none is named")
	# a held block is deleted over the toolbar, not over the Back button above it
	_check(PL.in_toolbar(Vector2(40, 300), 92.0, 54.0) and not PL.in_toolbar(Vector2(32, 27), 92.0, 54.0), "toolbar delete leaves the top bar alone")
	_check(not PL.in_toolbar(Vector2(200, 300), 92.0, 54.0), "toolbar delete stops at the toolbar's edge")
	# the ? card: short text keeps its height, long text is capped so the card fits
	_check(PL.brief_scroll_height(300.0, 720.0) == 300.0, "? card: short text is not stretched or cut")
	_check(PL.brief_scroll_height(800.0, 720.0) + PL.BRIEF_CHROME <= 720.0, "? card: long text leaves room for the button")
	_check(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Android Back does not quit by itself")


## Every {token} in player text must name a real block, or raw braces show in the game.
func _check_tokens(text: String, what: String) -> void:
	var re := RegEx.create_from_string("\\{(\\w+)\\}")
	for m in re.search_all(text):
		_check(BlockDefs.DEFS.has(m.get_string(1)) and m.get_string(1) not in ["source", "goal"], what + ": token {" + m.get_string(1) + "} is a block")


## Cheap wrong circuits that used to slip past a level's samples or "require".
func _test_level_samples() -> void:
	# Memory: a NOT with nothing wired in is a constant 1, and it still counts
	var m1 := LevelData.load_file(LevelData.MEMORY_PACK[0])
	var cg := m1.new_graph()
	var cn := cg.add_block("not", "", Vector2.ZERO)
	cg.connect_ports(cn, 0, "goal", 0)
	_check(cg.scored_blocks() == [cn], "memory: an unwired NOT feeding the GOAL is scored")
	# a required part must be wired in: one lying loose on the board doesn't count
	var l13 := _power_level(13)
	var lg := l13.new_graph()
	lg.add_block("switch", "sw=A", Vector2.ZERO, "sw")
	lg.add_block("led", "L1", Vector2.ZERO, "lamp")
	lg.add_block("transistor", "", Vector2.ZERO, "loose")
	lg.connect_ports("src", 0, "sw", 0)
	lg.connect_ports("sw", 0, "lamp", 0)
	lg.connect_ports("lamp", 0, "goal", 0)
	var lr := l13.run(lg)
	_check(lr["success"] and lr.get("shortcut", "") == "transistor", "samples: a loose required part does not count")
	_check(l13.missing_part(CircuitGraph.from_dict(l13.solution)) == "", "samples: the wired-in transistor does count")
	# relay XOR: the two-relay answer lets a switch carry the lamp's current, so
	# it is a shortcut with the puzzle's own note, not a pass
	var r8 := LevelData.load_file(LevelData.RELAY_PACK[7])
	var xg := r8.new_graph()
	xg.add_block("switch", "sw=A", Vector2.ZERO, "sa")
	xg.add_block("switch", "sw=B", Vector2.ZERO, "sb")
	xg.add_block("relay", "relay=NC", Vector2.ZERO, "ra")
	xg.add_block("relay", "relay=NC", Vector2.ZERO, "rb")
	xg.add_block("bulb", "Q", Vector2.ZERO, "q")
	for w in [["src", 0, "sa", 0], ["sa", 0, "ra", 0], ["ra", 0, "goal", 0], ["sa", 0, "rb", 1], ["rb", 1, "q", 0],
			["src", 0, "sb", 0], ["sb", 0, "rb", 0], ["rb", 0, "goal", 0], ["sb", 0, "ra", 1], ["ra", 1, "q", 0], ["q", 0, "goal", 0]]:
		xg.connect_ports(w[0], w[1], w[2], w[3])
	var xr := r8.run(xg)
	_check(xr["success"] and xr.get("shortcut", "") == "relay" and not LevelData.solved(xr), "samples: the two-relay XOR is a shortcut, not a pass")
	_check(r8.shortcut_why("relay") == r8.shortcut_note and r8.shortcut_note.contains("two jobs"), "samples: the XOR shortcut card uses the puzzle's own note")
	# Load and Hold: next = D OR NOT L has no hold loop and must fail
	var m9 := _mem_level(9)
	var hg := m9.new_graph()
	hg.add_block("not", "", Vector2.ZERO, "n")
	hg.add_block("or", "", Vector2.ZERO, "o")
	hg.add_block("dff", "", Vector2.ZERO, "f")
	for w in [["src", 1, "n", 0], ["src", 0, "o", 0], ["n", 0, "o", 1], ["o", 0, "f", 0], ["f", 0, "goal", 0]]:
		hg.connect_ports(w[0], w[1], w[2], w[3])
	_check(not m9.run(hg)["success"], "samples: Load and Hold checks a held 0")
	# Spot the Rise: NOT of A one tick ago is not an edge detector
	var m10 := _mem_level(10)
	var eg := m10.new_graph()
	eg.add_block("not", "", Vector2.ZERO, "n")
	eg.add_block("dff", "", Vector2.ZERO, "f")
	for w in [["src", 0, "n", 0], ["n", 0, "f", 0], ["f", 0, "goal", 0]]:
		eg.connect_ports(w[0], w[1], w[2], w[3])
	_check(not m10.run(eg)["success"], "samples: Spot the Rise holds A at 0 for two ticks")
	# Arithmetic: the rows that rule out the short wrong circuits are in the samples
	var want := {3: ["00010011"], 7: ["0011"], 8: ["01101", "00100"]}
	for i in want:
		var ml := LevelData.load_file(LevelData.MILL_PACK[i])
		var rows: Array = []
		for spec in ml.source_specs:
			rows.append("".join(PackedStringArray(spec as Array)))
		for r in want[i]:
			_check(rows.has(r), "samples: %s shows row %s" % [ml.title, r])
