extends Node
## Drives the real game and saves screenshots (also a smoke test).
##   xvfb-run godot --path . --resolution 1280x720 res://tools/Capture.tscn -- out=/some/dir

var out := "user://shots"
var main


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	# a save file of its own: the player's real progress is never touched
	Game.use_save_file("user://progress_capture.cfg")
	Game.reset_progress()
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _wait(1.2)
	await _shot("01_title")
	# the intro cards are tested on their own further down
	for s in LevelData.subjects():
		Game.mark_intro_seen(s["id"])
	# Electronics puzzles open their ? card on first visit: tested further down
	for i in LevelData.ALL.size():
		Game.mark_brief_seen(i)
	var demo := [3, 3, 2, 3, 1, 3]
	for i in demo.size():
		Game.set_stars(i, demo[i])
	main.show_levels()
	await _wait(1.0)
	await _shot("02_levels")

	main.show_puzzle(0)
	await _wait(0.4)
	main.current.show_tutorial()
	await _wait(1.0)
	await _shot("03_tutorial")
	var code_peek: int = main.current._tutorial.tips.filter(func(t): return str(t["text"]).begins_with("Point at")).size()
	print("CHECK Coding has no peeking: ", code_peek == 0 and not main.current.level.can_peek())
	# tap the dimmed area, away from the Got it button: it closes
	var tut = main.current._tutorial
	var tut_tap := InputEventMouseButton.new()
	tut_tap.button_index = MOUSE_BUTTON_LEFT
	tut_tap.pressed = true
	tut_tap.position = Vector2(30, 30)
	tut._gui_input(tut_tap)
	await _wait(0.5)
	print("CHECK tap anywhere closes the tutorial: ", not is_instance_valid(tut))
	print("CHECK unsolved puzzle shows Next greyed out: ", main.current._btn_next.visible and main.current._btn_next.locked == (Game.get_stars(main.current.index) == 0))
	print("CHECK source strip is called INPUT: ", BlockDefs.get_def("source")["name"] == "INPUT")
	main.show_puzzle(4)
	await _wait(0.8)
	await _shot("03a_help_glow")
	main.current._show_brief()
	await _wait(1.0)
	await _shot("03b_brief")
	print("CHECK ? card has no Show tips: ", _find_text(main.current._dialog, "Show tips") == null and _find_text(main.current._dialog, "Let's build") != null)
	# "So close!" only when one result out of several is wrong
	var fp0 = main.current
	var goal: Array = fp0.level.goal.duplicate()
	var near: Array = goal.duplicate()
	near[0] = Bead.bit(1)
	fp0._result = {"output": near, "slots": []}
	var near_msg: String = fp0._failure_reason()
	var far: Array = []
	for b in goal:
		far.append(Bead.bit(1))
	fp0._result = {"output": far, "slots": []}
	var far_msg: String = fp0._failure_reason()
	print("FEEDBACK near: ", near_msg)
	print("FEEDBACK far: ", far_msg)
	print("CHECK so close only when close: ", goal.size() >= 3 and near_msg.begins_with("So close") and not far_msg.contains("close"))

	# the new letters level: briefing, the Discard editor, then a solved run
	main.show_puzzle(1)
	await _wait(0.6)
	main.current._show_brief()
	await _wait(1.0)
	await _shot("03c_secret_brief")
	var sm = await _open_solved(1)
	sm._edit_discard(sm.graph.user_blocks()[1])
	await _wait(1.0)
	await _shot("03d_discard_editor")
	sm._close_dialog()
	await _wait(0.3)
	sm._on_run()
	await _wait_finished(sm)
	await _wait(1.6)
	await _shot("03e_secret_solved")

	var p = await _open_solved(7)
	await _shot("04_board")
	p._on_run()
	await _wait(2.4)
	await _shot("05_running")
	await _wait_finished(p)
	await _wait(1.6)
	await _shot("06_complete")
	print("CHECK after a win Run stays Run and Next lights up: ", p._state == "won" and p._btn_run.text == "Run" and p._btn_next.visible and not p._btn_next.locked)
	print("CHECK score card has Next: ", _find_text(p._win_banner, "Next") != null)
	var away := InputEventMouseButton.new()
	away.button_index = MOUSE_BUTTON_LEFT
	away.pressed = true
	away.position = Vector2(p.size.x - 60, p.size.y - 60)
	p._input(away)
	await _wait(0.3)
	print("CHECK tap away hides card, Next still active: ", p._win_banner == null and not p._btn_next.locked)
	p.stage.run_reset.emit() # the player edits the solved board
	await _wait(0.2)
	print("CHECK solved puzzle keeps a Next button: ", p._btn_next.visible and not p._btn_next.locked and p._btn_run.text == "Run")
	await _shot("06a_next_after_edit")
	p._on_next()
	await _wait(0.6)
	print("CHECK Next opens the next puzzle: ", main.current.index == 8)
	print("CHECK puzzles open empty: ", main.current.graph.user_blocks().is_empty() and main.current.graph.wires.is_empty())

	# Slice: two steppers instead of preset cycling
	p = await _open_solved(14)
	var slice_id := ""
	for id in p.graph.user_blocks():
		if p.graph.blocks[id]["type"] == "slice":
			slice_id = id
	p._edit_block(slice_id)
	await _wait(0.8)
	var up = _find(p._dialog, "stop up")
	up.pressed.emit()
	await _wait(0.4)
	await _shot("06b_slice_editor")
	print("CHECK slice stop steps 1:4 -> 1:5: ", p.graph.blocks[slice_id]["param"] == "1:5")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	p._dialog.gui_input.emit(tap)
	await _wait(0.1)
	print("CHECK tap outside closes dialog: ", p._dialog == null)
	p._on_clear()
	await _wait(0.4)
	print("CHECK Clear asks first: ", p._dialog != null and not p.graph.user_blocks().is_empty())
	await _shot("03c_clear_ask")
	p._close_dialog()
	await _wait(0.3)
	print("CHECK Keep leaves the board alone: ", p._dialog == null and not p.graph.user_blocks().is_empty())
	p._clear_board()
	print("CHECK confirming Clear empties the board: ", p.graph.user_blocks().is_empty())
	p.toast("A tip")
	await _wait(0.4)
	p._input(tap)
	await _wait(0.3)
	print("CHECK tap dismisses a tip: ", p._toast.modulate.a < 0.05)

	# Level 14 with If before Enumerate: explain why everything went to NO
	main.show_puzzle(15)
	await _wait(0.9)
	p = main.current
	p._close_dialog()
	var wrong := CircuitGraph.from_dict({"blocks": [
		{"id": "b1", "type": "if", "param": "cell1=blue", "x": -58, "y": 30},
		{"id": "b2", "type": "enumerate", "param": "", "x": -58, "y": 160}],
		"wires": [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0]]})
	p.graph = wrong
	p.stage.setup(Game.level(15), wrong)
	p._refresh_tools()
	await _wait(0.3)
	p._on_run()
	await _wait_finished(p)
	await _wait(0.8)
	await _shot("06c_if_before_enumerate")
	print("CHECK explains column test on plain beads: ", p._failure_reason().contains("expects a tuple"))

	var cfg := ConfigFile.new()
	cfg.set_value("stars", "0", 3)
	cfg.set_value("boards", "0", "{}")
	cfg.set_value("settings", "save_version", 2)
	cfg.set_value("settings", "sound", false)
	Game._migrate(cfg)
	print("CHECK old save keeps stars, drops circuits: ", cfg.get_value("stars", Game.key_of(LevelData.V4_ORDER[0])) == 3 and not cfg.has_section("boards") and cfg.get_value("settings", "sound") == false)
	var cfg3 := ConfigFile.new()
	cfg3.set_value("stars", "15", 2)
	cfg3.set_value("stars", "12", 1)
	cfg3.set_value("settings", "save_version", 3)
	Game._migrate(cfg3)
	print("CHECK reorder keeps stars with their puzzle: ", cfg3.get_value("stars", Game.key_of(LevelData.V4_ORDER[12])) == 2 and cfg3.get_value("stars", Game.key_of(LevelData.V4_ORDER[14])) == 1)
	var cfg4 := ConfigFile.new()
	cfg4.set_value("stars", "41", 3) # version 4: position 41 was Memory's first puzzle
	cfg4.set_value("settings", "save_version", 4)
	Game._migrate(cfg4)
	print("CHECK position saves become file-name saves: ", cfg4.get_value("stars", "memory/01_stay_on", 0) == 3 and not cfg4.has_section_key("stars", "41"))

	p = await _open_solved(10)
	p._on_run()
	await _wait(3.2)
	await _shot("07_spreadsheet_running")

	p = await _open_solved(9)
	# break the solution: drop the Reverse so the order comes out wrong
	for id in p.graph.user_blocks():
		if p.graph.blocks[id]["type"] == "reverse":
			p.stage.delete_block(id)
	var sort_id := ""
	for id in p.graph.user_blocks():
		if p.graph.blocks[id]["type"] == "sort":
			sort_id = id
	p.graph.connect_ports(sort_id, 0, "goal", 0)
	await _wait(0.4)
	p._on_run()
	await _wait_finished(p)
	await _wait(0.6)
	await _shot("08_feedback")
	await _wait(7.5)
	print("CHECK failure explanation stays up: ", p._toast.modulate.a > 0.9)
	var poke := InputEventMouseButton.new()
	poke.button_index = MOUSE_BUTTON_LEFT
	poke.pressed = true
	poke.position = Vector2(p.size.x * 0.5, p.size.y * 0.5)
	p._input(poke)
	# tap an empty bit of board (no block, socket or wire there)
	var empty := Vector2(40, p.stage.size.y * 0.5)
	for gy in range(10):
		for gx in range(10):
			var q := Vector2(p.stage.size.x * (0.05 + gx * 0.09), p.stage.size.y * (0.25 + gy * 0.05))
			if p.stage._node_at(q) == "" and p.stage._port_at(q).is_empty() and p.stage._wire_at(q) < 0:
				empty = q
	p.stage._press(empty)
	p.stage._release(empty)
	print("CHECK tap after a failed run clears it and shows the goal: ", p._state == "idle" and p._btn_run.text == "Run" and p.stage.runner == null)
	p._on_run()
	print("CHECK Run after a failed run runs again: ", p._state == "running" and p.stage.runner != null and p.stage.runner.t == 0.0)
	await _wait_finished(p)
	p.stage.edited.emit() # a change to the circuit clears them
	print("CHECK a change clears the results: ", p._state == "idle" and p.stage.runner == null)

	p = await _open_solved(2)
	await _wait(0.4)
	p._on_run()
	await _wait_finished(p)
	await _wait(0.6)
	await _shot("09_discard_run")
	p._btn_hint.pressed.emit()
	await _wait(0.5)
	await _shot("10_hint_toast")
	# Hint is a toggle: a tap while it's open hides it, the next opens it again
	while not Game.hint_unlocked(p.index):
		Game.add_fail(p.index)
	var hint_tap := func():
		var hev := InputEventMouseButton.new()
		hev.button_index = MOUSE_BUTTON_LEFT
		hev.pressed = true
		hev.position = p._btn_hint.get_global_rect().get_center()
		p._input(hev)
		p._btn_hint.pressed.emit()
	p.dismiss_toast()
	await _wait(0.4)
	hint_tap.call()
	await _wait(0.5)
	var h1: bool = p._toast.modulate.a > 0.9 and p._hint_open
	hint_tap.call()
	await _wait(0.5)
	var h2: bool = p._toast.modulate.a < 0.05 and not p._hint_open
	hint_tap.call()
	await _wait(0.5)
	print("CHECK Hint button toggles the hint: ", h1 and h2 and p._toast.modulate.a > 0.9)
	p.dismiss_toast()
	await _wait(0.3)

	p = await _open_solved(11)
	await _shot("11_open_toolbox")
	p = await _open_solved(20)
	p._on_run()
	await _wait(3.4)
	await _shot("12_class_running")
	await _wait_finished(p)
	await _wait(1.6)
	await _shot("13_class_done")
	for i in Game.levels.size():
		Game.set_stars(i, 3 if i < 13 else 0)
	main.show_levels()
	await _wait(0.8)
	await _shot("14_levels_all")
	var ls = main.current
	ls._on_reset()
	ls._on_reset()
	print("CHECK Reset clears stars: ", Game.total_stars() == 0)
	await _wait(0.5)
	await _shot("15_levels_reset")
	print("CHECK Reset forgets the intro cards: ", not Game.intro_seen("gates"))

	# intro cards: first visit to a subject shows one, the second doesn't
	main.show_puzzle(Game.pack_start("power"))
	await _wait(1.0)
	print("CHECK new subject opens with its intro card: ", main.current._intro != null)
	await _shot("16_intro_power")
	main.current._intro.close()
	await _wait(0.4)
	Game.tutorial_done = true
	Game.tips_seen["peek"] = true
	main.show_puzzle(Game.pack_start("power") + 1)
	await _wait(0.8)
	print("CHECK intro card shows only once: ", main.current._intro == null)
	print("CHECK electronics puzzle opens its ? card: ", main.current._dialog != null)
	await _shot("16b_power_brief")
	main.current._close_dialog()
	await _wait(0.3)
	main.show_puzzle(Game.pack_start("power") + 1)
	await _wait(0.8)
	print("CHECK ? card opens again on an unsolved puzzle: ", main.current._dialog != null)
	main.current._close_dialog()
	await _wait(0.3)
	var solved_i: int = Game.pack_start("power") + 1
	Game.set_stars(solved_i, 3)
	main.show_puzzle(solved_i)
	await _wait(0.8)
	print("CHECK ? card stays shut on a solved puzzle: ", main.current._dialog == null)
	Game._stars.erase(solved_i)
	main.show_puzzle(Game.pack_start("memory") + 1)
	await _wait(0.8)
	print("CHECK memory puzzle opens its ? card: ", main.current._dialog != null)
	main.current._close_dialog()
	await _wait(0.3)
	Game.tutorial_done = false
	# the very first puzzle: intro card, then the tips tutorial
	main.show_puzzle(0)
	await _wait(1.0)
	await _shot("17_intro_coding")
	var had_intro: bool = main.current._intro != null and main.current._tutorial == null
	main.current._intro.close()
	await _wait(0.5)
	print("CHECK tutorial follows the first intro card: ", had_intro and main.current._tutorial != null)
	main.current._tutorial.close()
	await _wait(0.3)
	# the level list heading reopens a subject's card
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("gates")
	await _wait(0.3)
	var hr: Rect2 = main.current._section_rects[0]
	var hp := InputEventMouseButton.new()
	hp.button_index = MOUSE_BUTTON_LEFT
	hp.pressed = true
	hp.position = hr.get_center()
	main.current._gui_input(hp)
	await _wait(0.6)
	var cards: Array = main.current.find_children("*", "IntroCard", false, false)
	print("CHECK section heading reopens its intro card: ", cards.size() == 1)
	await _shot("18_intro_gates")
	for c in cards:
		c.close()
	await _wait(0.3)
	for s in LevelData.subjects():
		Game.mark_intro_seen(s["id"])
	for i in LevelData.ALL.size():
		Game.mark_brief_seen(i)
	Game.tutorial_done = true
	Game.tips_seen["peek"] = true
	for i in Game.levels.size():
		Game.set_stars(i, 2 if i % 3 == 0 else 3)

	# Gate House and Power Plant
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("gates")
	await _wait(0.5)
	await _shot("20_gates_levels")
	# a gate's NEW BLOCK card carries its truth table
	main.show_puzzle(Game.pack_start("gates") + 5)
	await _wait(0.6)
	main.current._close_dialog()
	main.current._show_brief()
	await _wait(0.6)
	await _shot("20b_xor_truth_table")
	main.current._close_dialog()
	main.show_puzzle(Game.pack_start("gates"))
	await _wait(0.6)
	main.current._close_dialog()
	main.current._show_brief()
	await _wait(0.6)
	await _shot("20c_not_truth_table")
	main.current._close_dialog()
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("gates")
	await _wait(0.3)
	var g0: int = Game.pack_start("gates")
	# a failed run must play out fully before the failure message appears:
	# OR feeds AND's A socket, AND's B socket is left unwired (nothing lands)
	var fp = await _open_solved(g0 + 1)
	var fg := CircuitGraph.from_dict({"blocks": [
		{"id": "o1", "type": "or", "param": "", "x": -200, "y": 60},
		{"id": "a1", "type": "and", "param": "", "x": 60, "y": 200}],
		"wires": [["src", 0, "o1", 0], ["src", 1, "o1", 1], ["o1", 0, "a1", 0], ["a1", 0, "goal", 0]]})
	fg.set_io(Game.level(g0 + 1))
	fp.graph = fg
	fp.stage.setup(Game.level(g0 + 1), fg)
	await _wait(0.3)
	fp._on_run()
	var last_move := 0.0
	for inst in fp.stage.runner.insts:
		for e in inst["events"]:
			last_move = maxf(last_move, e["t1"])
	var early_toast := false
	var guard := 0
	while fp._state == "running" and guard < 900:
		if fp.stage.runner != null and fp.stage.runner.t < last_move and fp._toast.modulate.a > 0.0:
			early_toast = true
		await get_tree().process_frame
		guard += 1
	print("CHECK failure waits for every bead to stop: ", not early_toast and fp._state != "won" and (fp.stage.runner == null or fp.stage.runner.t >= last_move))
	var gp = await _open_solved(g0 + 8) # half adder
	# the tutorial explains peeking where it works
	gp.show_tutorial()
	await _wait(0.8)
	var peek_tips: int = gp._tutorial.tips.filter(func(t): return str(t["text"]).begins_with("Point at")).size()
	print("CHECK tutorial explains peeking: ", peek_tips == 1)
	await _shot("21a_tutorial_peek")
	gp._tutorial.close()
	await _wait(0.4)
	await _shot("21_half_adder")
	# peek: pointing at a bead shows every wire's value for that step, like a tooltip
	var hst = gp.stage
	var hm := InputEventMouseMotion.new()
	hm.position = hst.source_slot_pos(3)
	hst._gui_input(hm)
	await _wait(0.3)
	var hgood: bool = hst.peek == 3
	var hlv: LevelData = gp.level
	for j in hst.graph.n_goal:
		var wj: int = hst.graph.wire_to(CircuitGraph.GOAL, j)
		var want: int = int(hlv.goal[3].as_cells()[j]["v"])
		hgood = hgood and wj >= 0 and int(hst.bit_view.get("wire_v", [])[wj]) == want
	print("CHECK hovering a bead peeks at every wire: ", hgood)
	await _shot("21b_peek")
	hm = InputEventMouseMotion.new()
	hm.position = hst.goal_slot_pos(1)
	hst._gui_input(hm)
	print("CHECK hovering a GOAL bead peeks too: ", hst.peek == 1)
	hm = InputEventMouseMotion.new()
	hm.position = Vector2(hst.size.x * 0.5, hst.size.y * 0.5)
	hst._gui_input(hm)
	print("CHECK moving off a bead hides the peek: ", hst.peek == -1 and hst.bit_view.is_empty())
	var ht := InputEventMouseButton.new()
	ht.button_index = MOUSE_BUTTON_LEFT
	ht.pressed = true
	ht.device = InputEvent.DEVICE_ID_EMULATION
	ht.position = hst.source_slot_pos(2)
	hst._gui_input(ht)
	var held_ok: bool = hst.peek == 2
	ht = ht.duplicate()
	ht.pressed = false
	hst._gui_input(ht)
	print("CHECK a held finger peeks, lifting hides it: ", held_ok and hst.peek == -1)
	gp._on_run()
	await _wait(2.2)
	await _shot("22_half_adder_running")
	await _wait_finished(gp)
	print("CHECK half adder solves: ", gp._state == "won")
	gp = await _open_solved(g0 + 9)
	await _shot("23_full_adder")
	gp._show_brief()
	await _wait(0.6)
	print("CHECK Full Adder card shows its addition table: ", gp._dialog.find_children("*", "", true, false).any(func(n): return n.get("heads") is Array and n.get("heads") == ["A", "B", "Ci", "Co", "S", "total"]))
	await _shot("23b_full_adder_card")
	gp._close_dialog()
	await _wait(0.3)
	gp = await _open_solved(g0 + 8)
	gp._show_brief()
	await _wait(0.6)
	await _shot("21c_half_adder_card")
	gp._close_dialog()
	await _wait(0.3)
	# fan-out: one socket feeds several wires. Build the XOR by hand, with
	# real presses on the board, the way a player would.
	main.show_puzzle(g0 + 6)
	await _wait(0.9)
	var xp = main.current
	xp._close_dialog()
	await _wait(0.3)
	xp._show_brief()
	await _wait(0.6)
	print("CHECK Build an XOR card says a socket can feed more than one wire: ", xp.level.brief.contains("A socket can feed more than one wire") and not xp.level.tools.has("branch"))
	await _shot("23c_build_xor_card")
	xp._close_dialog()
	await _wait(0.3)
	var xs = xp.stage
	var xmid: float = xs.size.x * 0.5
	for spot in [["or", Vector2(xmid - 260, 190)], ["and", Vector2(xmid + 60, 170)], ["not", Vector2(xmid + 60, 300)], ["and", Vector2(xmid - 100, 410)]]:
		xs.add_block(spot[0], spot[1])
	await _wait(0.4)
	var xi: Array = xs.graph.user_blocks()
	var lay := func(a: Vector2, b: Vector2, by_tap: bool) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = a
		xs._gui_input(ev)
		if by_tap:
			ev = ev.duplicate()
			ev.pressed = false
			xs._gui_input(ev)
			ev = ev.duplicate()
			ev.pressed = true
			ev.position = b
			xs._gui_input(ev)
		else:
			var mv := InputEventMouseMotion.new()
			mv.position = b
			xs._gui_input(mv)
		ev = ev.duplicate()
		ev.pressed = false
		ev.position = b
		xs._gui_input(ev)
	lay.call(xs.src_port(0), xs.port_pos(xi[0], true, 0), false)
	lay.call(xs.src_port(0), xs.port_pos(xi[1], true, 0), false) # a second wire, dragged from the same socket
	print("CHECK dragging from a used socket lays a second wire: ", xs.graph.wires_from("src", 0).size() == 2)
	lay.call(xs.src_port(1), xs.port_pos(xi[0], true, 1), true)
	lay.call(xs.src_port(1), xs.port_pos(xi[1], true, 1), true) # and by taps
	print("CHECK tapping a used socket lays a second wire: ", xs.graph.wires_from("src", 1).size() == 2)
	lay.call(xs.port_pos(xi[1], false, 0), xs.port_pos(xi[2], true, 0), false)
	lay.call(xs.port_pos(xi[0], false, 0), xs.port_pos(xi[3], true, 0), false)
	lay.call(xs.port_pos(xi[2], false, 0), xs.port_pos(xi[3], true, 1), false)
	lay.call(xs.port_pos(xi[3], false, 0), xs.goal_port(0), false)
	# an input still holds one wire: a new one swaps the old one out
	lay.call(xs.src_port(1), xs.port_pos(xi[0], true, 0), false)
	var swapped: bool = xs.graph.wires.size() == 8 and xs.graph.wires_from("src", 0).size() == 1
	lay.call(xs.src_port(0), xs.port_pos(xi[0], true, 0), false)
	lay.call(xs.src_port(1), xs.port_pos(xi[0], true, 1), false)
	print("CHECK an input socket still takes one wire: ", swapped and xs.graph.wires.size() == 8 and xs.graph.wires_from("src", 0).size() == 2)
	xp.dismiss_toast()
	await _wait(0.6)
	await _shot("23d_build_xor_fan_out")
	xp._on_run()
	var fan_a: Array = xs.graph.wires_from("src", 0)
	var both_hot := false
	var xguard := 0
	var xshot := false
	var hot_frames := 0
	while xp._state == "running" and xguard < 900:
		if xs.runner != null and xs.runner.hot.has(fan_a[0]) and xs.runner.hot.has(fan_a[1]):
			hot_frames += 1
			if not xshot and hot_frames == 8:
				xshot = true
				await _shot("23e_build_xor_running")
			both_hot = true
		await get_tree().process_frame
		xguard += 1
	print("CHECK a bit travels down every wire from a fanned-out socket: ", both_hot)
	print("CHECK four gates build the XOR for three stars: ", xp._state == "won" and xs.graph.scored_blocks().size() == 4 and xp.level.star_rating(4) == 3)
	await _wait(0.5)
	var p0: int = Game.pack_start("power")
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("power")
	await _wait(0.5)
	await _shot("24_power_levels")
	var pp = await _open_solved(p0 + 3) # series
	await _shot("25_series_volts")
	pp = await _open_solved(p0 + 4) # parallel
	pp._on_run()
	await _wait(1.4)
	await _shot("26_parallel_running")
	await _wait_finished(pp)
	print("CHECK parallel solves: ", pp._state == "won")
	pp = await _open_solved(p0 + 6) # two switches: the strip shows switch symbols
	pp._show_brief()
	await _wait(0.6)
	await _shot("24c_and_table")
	pp._close_dialog()
	await _wait(0.3)
	var swm := InputEventMouseMotion.new()
	swm.position = pp.stage.source_slot_pos(3)
	pp.stage._gui_input(swm)
	await _wait(0.3)
	print("CHECK peeking a switch step lights its bulbs: ", pp.stage.peek == 3 and pp.stage.power_view.get("battery_i", 0.0) > 0.0)
	await _shot("25b_switch_sequence")
	swm = InputEventMouseMotion.new()
	swm.position = pp.stage.size * 0.5
	pp.stage._gui_input(swm)
	pp = await _open_solved(p0 + 11) # changeover
	pp._on_run()
	await _wait(2.0)
	await _shot("27_changeover_running")
	await _wait_finished(pp)
	print("CHECK changeover solves: ", pp._state == "won")
	# flip the relay the wrong way: the failure names the switches and bulbs
	for id in pp.graph.user_blocks():
		if pp.graph.blocks[id]["type"] == "relay":
			pp.graph.blocks[id]["param"] = "relay=NO"
	pp.stage.setup(pp.level, pp.graph)
	await _wait(0.3)
	pp._on_run()
	await _wait_finished(pp)
	print("FEEDBACK power: ", pp._failure_reason())
	print("CHECK power failure names bulbs: ", pp._failure_reason().begins_with("L1 ") and pp._failure_reason().contains("A o"))
	await _shot("27b_changeover_wrong")
	# a player's real mistake: L2 in series with the coil, so it only gets 3 V
	var sg: CircuitGraph = pp.level.new_graph()
	sg.add_block("switch", "sw=A", Vector2(-200, 60), "b1")
	sg.add_block("bulb", "L2", Vector2(-260, 240), "b2")
	sg.add_block("relay", "relay=NC", Vector2(-58, 200), "b3")
	sg.add_block("bulb", "L1", Vector2(120, 340), "b4")
	for w in [["src", 0, "b1", 0], ["b1", 0, "b3", 0], ["b3", 0, "b2", 0], ["b2", 0, "goal", 0],
			["src", 0, "b3", 1], ["b3", 1, "b4", 0], ["b4", 0, "goal", 0]]:
		sg.connect_ports(w[0], w[1], w[2], w[3])
	pp.graph = sg
	pp.stage.setup(pp.level, sg)
	await _wait(0.3)
	pp._on_run()
	await _wait_finished(pp)
	print("FEEDBACK power series: ", pp._failure_reason())
	print("CHECK too-dim bulb explained: ", pp._failure_reason().begins_with("L2 is too dim"))
	print("CHECK too-dim bulb marked on the board: ", pp.stage.flagged.values().has("L2 too dim"))
	await _shot("27c_changeover_series")
	# a relay missing one of its two circuits says which one
	var good := [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0], ["b1", 0, "b3", 0], ["b3", 0, "goal", 0],
		["src", 0, "b3", 1], ["b3", 1, "b4", 0], ["b4", 0, "goal", 0]]
	var cases := [
		["coil isn't in a loop", "coil not in a loop", [["b3", 0, "goal", 0]], []],
		["coil never gets any current", "coil never powered", [["b1", 0, "b3", 0]], [["b2", 0, "b3", 0]]],
		["switch side isn't in a loop", "switch side not in a loop", [["src", 0, "b3", 1]], []],
	]
	for c in cases:
		var rg: CircuitGraph = pp.level.new_graph()
		rg.add_block("switch", "sw=A", Vector2(-200, 60), "b1")
		rg.add_block("bulb", "L2", Vector2(-260, 240), "b2")
		rg.add_block("relay", "relay=NC", Vector2(-58, 200), "b3")
		rg.add_block("bulb", "L1", Vector2(120, 340), "b4")
		for w in good + c[3]:
			if not (c[2] as Array).has(w):
				rg.connect_ports(w[0], w[1], w[2], w[3])
		pp.graph = rg
		pp.stage.setup(pp.level, rg)
		await _wait(0.2)
		pp._on_run()
		await _wait_finished(pp)
		var why: String = pp._failure_reason()
		print("FEEDBACK relay: ", why)
		print("CHECK relay problem named (%s): " % c[1], why.contains(c[0]) and pp.stage.flagged.get("b3", "") == c[1])
	await _shot("27d_relay_half_wired")
	# bulbs dropped in take the next free name
	var bg: CircuitGraph = pp.level.new_graph()
	pp.graph = bg
	pp.stage.setup(pp.level, bg)
	pp.stage.add_block("bulb", Vector2(300, 300))
	pp.stage.add_block("bulb", Vector2(600, 300))
	var names: Array = []
	for id in bg.user_blocks():
		names.append(bg.blocks[id]["param"])
	print("CHECK bulbs dropped in are named L1, L2: ", names == ["L1", "L2"])
	# tap a socket, then tap another: a wire, no dragging
	var b1: String = bg.user_blocks()[0]
	var sp: Vector2 = pp.stage.src_port(0)
	pp.stage._press(sp)
	pp.stage._release(sp)
	var held: bool = pp.stage._tap_wire != null
	var ip: Vector2 = pp.stage.port_pos(b1, true, 0)
	pp.stage._press(ip)
	pp.stage._release(ip)
	print("CHECK tap, tap lays a wire: ", held and pp.stage._tap_wire == null and bg.wire_to(b1, 0) >= 0)
	# a tap on empty board lets go of a held end
	var bop: Vector2 = pp.stage.port_pos(b1, false, 0)
	pp.stage._press(bop)
	pp.stage._release(bop)
	pp.stage._motion(bop + Vector2(180, 120))
	await _wait(0.2)
	await _shot("29_tap_wire_follows")
	pp.stage._press(Vector2(pp.stage.size.x - 30, pp.stage.size.y * 0.5))
	pp.stage._release(Vector2(pp.stage.size.x - 30, pp.stage.size.y * 0.5))
	print("CHECK tap elsewhere drops a held wire: ", pp.stage._tap_wire == null and bg.wire_from(b1, 0) < 0)
	# tap a block (not its setting) to pick it up, tap again to put it down
	var bn: BlockNode = pp.stage.nodes[b1]
	var grab: Vector2 = bn.position + Vector2(20, bn.size.y * 0.5)
	pp.stage._press(grab)
	pp.stage._release(grab)
	var was_held: bool = pp.stage._held_block != null
	var dest: Vector2 = grab + Vector2(240, 160)
	pp.stage._motion(dest)
	pp.stage._press(dest)
	pp.stage._release(dest)
	await _wait(0.3)
	print("CHECK tap, tap moves a block: ", was_held and pp.stage._held_block == null and bn.position.distance_to(dest - bn.size * 0.5) < 40.0)
	var chip_p: Vector2 = bn.position + bn.chip_rect().get_center()
	var before: String = bg.blocks[b1]["param"]
	pp.stage._press(chip_p)
	pp.stage._release(chip_p)
	print("CHECK tap on a setting still changes it: ", bg.blocks[b1]["param"] != before and pp.stage._held_block == null)
	# a held block tapped onto the toolbar is deleted (and no new block starts)
	var n_before: int = bg.user_blocks().size()
	var hold_at: Vector2 = bn.position + Vector2(20, bn.size.y * 0.5)
	pp.stage._press(hold_at)
	pp.stage._release(hold_at)
	var tb := InputEventMouseButton.new()
	tb.button_index = MOUSE_BUTTON_LEFT
	tb.pressed = true
	tb.position = Vector2(pp.tool_w * 0.5, pp.size.y * 0.35)
	pp._input(tb)
	await _wait(0.3)
	print("CHECK tap on the toolbar deletes a held block: ", not bg.blocks.has(b1) and bg.user_blocks().size() == n_before - 1 and pp.stage._new_drag == null)
	# a dragged block dropped high on the toolbar (not on the bin) is deleted
	var b2: String = bg.user_blocks()[0]
	var bn2: BlockNode = pp.stage.nodes[b2]
	var d0: Vector2 = bn2.position + Vector2(20, bn2.size.y * 0.5)
	pp.stage._press(d0)
	pp.stage._motion(d0 + Vector2(30, 0))
	pp.stage._motion(Vector2(-pp.tool_w * 0.5, 60))
	pp.stage._release(Vector2(-pp.tool_w * 0.5, 60))
	await _wait(0.3)
	print("CHECK drag to the top of the toolbar deletes: ", not bg.blocks.has(b2))
	var gk0: int = Game.pack_start("gates")
	print("CHECK Both Keys and Either Way offer one gate each: ", Game.level(gk0 + 1).tool_types() == ["and"] and Game.level(gk0 + 2).tool_types() == ["or"])
	# a short circuit is caught, explained, and never crashes
	main.show_puzzle(p0 + 1)
	await _wait(0.6)
	pp = main.current
	pp._close_dialog()
	pp.graph.add_block("switch", "sw=A", Vector2(-58, 150), "s1")
	pp.graph.connect_ports("src", 0, "s1", 0)
	pp.graph.connect_ports("s1", 0, "goal", 0)
	pp.stage.setup(Game.level(p0 + 1), pp.graph)
	await _wait(0.3)
	pp._on_run()
	await _wait(2.3)
	var smoke_n: int = pp.stage._fx.filter(func(f): return f["kind"] == "smoke").size()
	var zap_n: int = pp.stage._fx.filter(func(f): return f["kind"] == "zap").size()
	print("CHECK a powered short throws sparks and smoke: ", smoke_n > 5 and zap_n > 20)
	await _shot("28_short_circuit")
	await _wait_finished(pp)
	print("CHECK short circuit explained: ", pp._failure_reason().begins_with("Short circuit"))
	# a short through a closed switch: only its own path turns red, and the
	# readings stay up to show where the voltage has nothing to drop across
	main.show_puzzle(Game.pack_start("relay") + 5)
	await _wait(0.9)
	var shp = main.current
	shp._close_dialog()
	var shg: CircuitGraph = shp.level.new_graph()
	shg.add_block("switch", "sw=A", Vector2(-330, 120), "s")
	shg.add_block("bulb", "Q", Vector2(200, 220), "q")
	shg.add_block("resistor", "r=2", Vector2(-120, 300), "res")
	shg.add_block("transistor", "", Vector2(-400, 460), "t")
	for w in [["src", 0, "s", 0], ["src", 0, "q", 0], ["s", 0, "t", 0], ["s", 0, "res", 0], ["q", 0, "res", 0], ["q", 0, "goal", 0],
			["res", 0, "t", 1], ["res", 0, "goal", 0], ["t", 0, "goal", 0]]:
		shg.connect_ports(w[0], w[1], w[2], w[3])
	shp.graph = shg
	shp.stage.setup(shp.level, shg)
	shp._refresh_tools()
	await _wait(0.4)
	shp._on_run()
	await _wait_finished(shp)
	await _wait(0.5)
	shp.dismiss_toast()
	shp.stage.set_peek(1)
	await _wait(0.4)
	var shw_marked: Array = shp.stage.power_view.get("short_wires", [])
	print("CHECK a short marks only its own path: ", shp.stage.power_view.get("short", false) and shw_marked.size() == 4)
	await _shot("28b_short_path")
	shp.stage.set_peek(-1)

	# new parts: diode, LED and transistor
	pp = await _open_solved(p0 + 8) # One Way
	var dm := InputEventMouseMotion.new()
	dm.position = pp.stage.source_slot_pos(2) # A on, B off: the diode blocks
	pp.stage._gui_input(dm)
	await _wait(0.3)
	await _shot("29a_diode_blocking")
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK One Way solves: ", pp._state == "won")
	pp = await _open_solved(p0 + 9) # Either Lamp
	pp._show_brief()
	await _wait(0.6)
	await _shot("29b_led_card")
	pp._close_dialog()
	pp._on_run()
	await _wait(2.6)
	await _shot("29c_leds_running")
	await _wait_finished(pp)
	print("CHECK Either Lamp solves: ", pp._state == "won")
	pp = await _open_solved(p0 + 12) # No Moving Parts
	pp._show_brief()
	await _wait(0.6)
	await _shot("29d_transistor_card")
	pp._close_dialog()
	pp._on_run()
	await _wait(2.0)
	await _shot("29e_transistor_running")
	await _wait_finished(pp)
	print("CHECK No Moving Parts solves: ", pp._state == "won")
	# a bare switch lights the lamp without the transistor: not a pass:
	# a card says why it is not the general solution
	var scg: CircuitGraph = pp.level.new_graph()
	scg.add_block("switch", "sw=A", Vector2(-120, 120), "s")
	scg.add_block("led", "L1", Vector2(-60, 300), "l")
	scg.connect_ports("src", 0, "s", 0)
	scg.connect_ports("s", 0, "l", 0)
	scg.connect_ports("l", 0, "goal", 0)
	pp.graph = scg
	pp.stage.setup(pp.level, scg)
	pp._refresh_tools()
	await _wait(0.4)
	pp._on_run()
	await _wait_finished(pp)
	await _wait(0.8)
	print("CHECK a shortcut is not a pass, and opens the hint: ", pp._state == "done" and pp._result.get("shortcut", "") == "transistor" and pp._win_banner != null and Game.hint_unlocked(pp.index))
	await _shot("29f_shortcut_card")
	pp._dismiss_win_banner()
	# the gate left unwired is explained and marked
	var tgd: Dictionary = pp.level.solution.duplicate(true)
	tgd["wires"] = (tgd["wires"] as Array).filter(func(w): return not (w[2] == "b2" and w[3] == 0))
	var tgg := CircuitGraph.from_dict(tgd)
	tgg.set_io(pp.level)
	pp.graph = tgg
	pp.stage.setup(pp.level, tgg)
	await _wait(0.3)
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK unwired transistor gate explained: ", pp._failure_reason().begins_with("The transistor's gate isn't wired") and pp.stage.flagged.values().has("gate not wired"))
	await _shot("29f_transistor_gate_unwired")
	pp = await _open_solved(p0 + 13) # Two Transistors
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK Two Transistors solves: ", pp._state == "won")
	await _shot("29g_two_transistors")

	# Relay Room: gates built from relays and transistors
	var r0: int = Game.pack_start("relay")
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("relay")
	await _wait(0.5)
	await _shot("29h_relay_levels")
	pp = await _open_solved(r0 + 1) # AND from relays
	pp._show_brief()
	await _wait(0.6)
	await _shot("29i_relay_and_card")
	pp._close_dialog()
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK relay AND solves: ", pp._state == "won")
	await _shot("29j_relay_and")
	pp = await _open_solved(r0 + 5) # Pull-Up: transistor NOT
	var pum := InputEventMouseMotion.new()
	pum.position = pp.stage.source_slot_pos(1) # A on: the transistor pulls Q's wire down
	pp.stage._gui_input(pum)
	await _wait(0.3)
	await _shot("29k_pull_up_on")
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK Pull-Up solves: ", pp._state == "won")
	# a 6 ohm pull-up shares the voltage, so Q is only dim: explained
	for id in pp.graph.user_blocks():
		if pp.graph.blocks[id]["type"] == "resistor":
			pp.graph.blocks[id]["param"] = "r=6"
	pp.stage.setup(pp.level, pp.graph)
	await _wait(0.3)
	pp._on_run()
	await _wait_finished(pp)
	print("FEEDBACK pull-up: ", pp._failure_reason())
	print("CHECK weak pull-up explained: ", pp._failure_reason().begins_with("Q is too dim"))
	pp = await _open_solved(r0 + 7) # XOR from four relays
	pp._on_run()
	await _wait(2.6)
	await _shot("29l_relay_xor")
	await _wait_finished(pp)
	print("CHECK relay XOR solves: ", pp._state == "won")

	# Chips and Arithmetic (pack id "mill")
	var gc0: int = Game.pack_start("gates")
	var nm0: int = Game.pack_start("mill")
	Game._stars.erase(gc0 + 8)
	Game._stars.erase(gc0 + 9)
	main.show_puzzle(nm0 + 2) # Two Columns, before the adders are solved
	await _wait(0.8)
	pp = main.current
	pp._close_dialog()
	var locked_tb = null
	for ctb in pp._tools:
		if ctb.type == "ha":
			locked_tb = ctb
	print("CHECK a chip is locked until its puzzle is solved: ", locked_tb != null and locked_tb.remaining == 0 and not Game.chip_unlocked("ha"))
	pp._on_tool_empty("ha")
	await _wait(0.5)
	print("CHECK the locked chip says where to build it: ", pp._toast_label.get_parsed_text().contains("Half Adder (Logic Gates 9)"))
	await _shot("29m_chip_locked")
	pp = await _open_solved(gc0 + 8) # Half Adder
	pp._on_run()
	await _wait_finished(pp)
	await _wait(0.6)
	print("CHECK solving the Half Adder makes the HA chip: ", pp._state == "won" and Game.chip_unlocked("ha") and pp.level.chip == "ha" and pp._win_banner != null)
	await _shot("29n_chip_made")
	Game.set_stars(gc0 + 9, 3)
	for k in 9:
		Game.set_stars(nm0 + k, 3 if k != 5 else 2)
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("mill")
	await _wait(0.5)
	await _shot("29o_mill_levels")
	# the Arithmetic intro card carries a table of worked examples, headed 8 4 2 1
	Game._intros.erase("mill")
	main.show_puzzle(nm0)
	await _wait(1.0)
	var mill_intro = main.current._intro
	print("CHECK Arithmetic intro shows the 8 4 2 1 table: ", mill_intro != null and mill_intro.find_children("*", "", true, false).any(func(n): return n.get("heads") is Array and n.get("heads") == ["8", "4", "2", "1", "number"]))
	await _shot("29o2_mill_intro")
	if mill_intro != null:
		mill_intro.close()
	await _wait(0.4)
	# the opener: Double It, four wires and no gates
	pp = main.current
	print("CHECK Arithmetic opens on Double It, with no gates on the toolbar: ", pp.level.title == "Double It" and pp._tools.is_empty() and LevelData.PACK_NAMES["mill"] == "Arithmetic")
	pp._close_dialog()
	pp._show_brief()
	await _wait(0.6)
	print("CHECK Double It card shows its table: ", pp._dialog != null and pp._dialog.find_children("*", "", true, false).any(func(n): return n.get("heads") is Array and (n.get("heads") as Array).has("A × 2")))
	await _shot("29o3_double_it_card")
	pp._close_dialog()
	# with nothing on the toolbar, the tutorial does not say to drag components from it
	pp.show_tutorial()
	await _wait(0.5)
	print("CHECK Double It tutorial has no tip about dragging components: ", pp._tutorial != null and not pp._tutorial.tips.any(func(t): return str(t["text"]).begins_with("Drag")) and pp._tutorial.tips.any(func(t): return str(t["text"]).begins_with("Tap one connector")))
	await _shot("29o3b_double_it_tutorial")
	pp._tutorial.close()
	await _wait(0.3)
	pp._close_dialog()
	# Q0 left without a wire is not a 0
	var dg: CircuitGraph = pp.level.new_graph()
	for dw in [["src", 1, "goal", 0], ["src", 2, "goal", 1], ["src", 3, "goal", 2]]:
		dg.connect_ports(dw[0], dw[1], dw[2], dw[3])
	pp.graph = dg
	pp.stage.setup(pp.level, dg)
	await _wait(0.3)
	pp._on_run()
	await _wait_finished(pp)
	await _wait(0.5)
	print("CHECK Double It: Q0 with no wire is not a pass, and the message says it got nothing: ", pp._state != "won" and pp._failure_reason().contains("Q0 should be 0 but got nothing"))
	print("FEEDBACK double it, Q0 unwired: ", pp._failure_reason())
	await _shot("29o4_double_it_q0_unwired")
	pp = await _open_solved(nm0)
	print("CHECK Double It rows carry plain-number labels: ", pp.stage.strip_h > pp.stage.STRIP_H and pp.level.row_label(true, 3) == "5 × 2" and pp.level.row_label(false, 3) == "10")
	var dmm := InputEventMouseMotion.new()
	dmm.position = pp.stage.source_slot_pos(3)
	pp.stage._gui_input(dmm)
	await _wait(0.3)
	print("CHECK peek names the step's sum in plain numbers: ", pp.stage.peek == 3 and pp.stage._peek_hint().contains("5 × 2") and pp.stage._peek_hint().contains("10"))
	await _shot("29o5_double_it_peek")
	pp.stage.set_peek(-1)
	Game._stars.erase(nm0)
	pp._on_run()
	await _wait(1.6)
	await _shot("29o6_double_it_run")
	await _wait_finished(pp)
	await _wait(0.6)
	print("CHECK Double It solves with four wires for three stars: ", pp._state == "won" and Game.get_stars(nm0) == 3)
	await _shot("29o7_double_it_won")
	main.show_puzzle(nm0 + 2)
	await _wait(0.8)
	pp = main.current
	pp._close_dialog()
	pp._show_brief()
	await _wait(0.6)
	await _shot("29p_two_columns_card")
	pp._close_dialog()
	var chip_tb = null
	for ctb2 in pp._tools:
		if ctb2.type == "ha":
			chip_tb = ctb2
	print("CHECK the chip unlocks in Arithmetic: ", chip_tb != null and chip_tb.remaining == 1)
	pp = await _open_solved(nm0 + 2)
	print("CHECK Two Columns rows read as sums: ", pp.level.row_label(true, 3) == "1 + 3" and pp.level.row_label(false, 3) == "4")
	pp._on_run()
	await _wait(2.2)
	await _shot("29q_two_columns_run")
	await _wait_finished(pp)
	print("CHECK Two Columns solves with chips: ", pp._state == "won")
	pp = await _open_solved(nm0 + 3) # 4-bit ripple adder: the widest strips
	var nmm := InputEventMouseMotion.new()
	nmm.position = pp.stage.source_slot_pos(3)
	pp.stage._gui_input(nmm)
	await _wait(0.3)
	print("CHECK peek shows a chip's outputs: ", pp.stage.peek == 3 and not pp.stage.bit_view.is_empty())
	await _shot("29r_ripple_peek")
	pp.stage.set_peek(-1)
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK Ripple Carry solves: ", pp._state == "won")
	await _shot("29s_ripple_won")
	# with free fan-out, three chips that reuse inputs fit all six shown sums;
	# the hidden sums catch it and the card shows one it gets wrong
	main.show_puzzle(nm0 + 3)
	await _wait(0.9)
	pp = main.current
	pp._close_dialog()
	var rcg: CircuitGraph = pp.level.new_graph()
	rcg.add_block("ha", "", Vector2(-330, 120), "c0")
	rcg.add_block("add", "", Vector2(-60, 260), "c1")
	rcg.add_block("add", "", Vector2(240, 400), "c2")
	for rw in [["src", 0, "c0", 0], ["src", 4, "c0", 1], ["src", 0, "c1", 0], ["src", 2, "c1", 1], ["src", 3, "c1", 2],
			["src", 2, "c2", 0], ["src", 6, "c2", 1], ["src", 7, "c2", 2],
			["src", 4, "goal", 0], ["c1", 0, "goal", 1], ["src", 6, "goal", 2], ["c2", 1, "goal", 3], ["c0", 1, "goal", 4]]:
		rcg.connect_ports(rw[0], rw[1], rw[2], rw[3])
	pp.graph = rcg
	pp.stage.setup(pp.level, rcg)
	pp._refresh_tools()
	await _wait(0.4)
	pp._on_run()
	await _wait_finished(pp)
	await _wait(0.8)
	print("CHECK Ripple Carry: a circuit that only fits the six shown sums is not a pass: ", pp._state == "done" and pp._result.get("shortcut", "") == "check" and pp._win_banner != null)
	await _shot("29s2_ripple_shortcut_card")
	pp._dismiss_win_banner()
	pp = await _open_solved(nm0 + 6) # Take Away: answers below zero
	print("CHECK Take Away labels a row below zero: ", pp.level.row_label(true, 5) == "1 − 2" and pp.level.row_label(false, 5) == "−1")
	await _shot("29s3_take_away_labels")
	pp = await _open_solved(nm0 + 8) # Add or Subtract
	pp._show_brief()
	await _wait(0.6)
	await _shot("29t_add_sub_card")
	pp._close_dialog()
	pp._on_run()
	await _wait_finished(pp)
	print("CHECK Add or Subtract solves: ", pp._state == "won")
	await _shot("29u_add_sub")

	# Word Wires: Ripple Carry becomes the ADD4 chip, joined up with thick wires
	var ww_i: int = nm0 + 9
	Game._stars.erase(nm0 + 3)
	main.show_puzzle(ww_i)
	await _wait(0.9)
	pp = main.current
	pp._close_dialog()
	var add4_tb = null
	for wtb in pp._tools:
		if wtb.type == "add4":
			add4_tb = wtb
	print("CHECK the ADD4 chip is locked until Ripple Carry is solved: ", pp.level.title == "Word Wires" and add4_tb != null and add4_tb.remaining == 0 and not Game.chip_unlocked("add4"))
	pp._on_tool_empty("add4")
	await _wait(0.5)
	print("CHECK the locked ADD4 chip says where to build it: ", pp._toast_label.get_parsed_text().contains("Ripple Carry (Arithmetic 4)"))
	pp = await _open_solved(nm0 + 3)
	pp._on_run()
	await _wait_finished(pp)
	await _wait(0.6)
	print("CHECK solving Ripple Carry makes the ADD4 chip: ", pp._state == "won" and Game.chip_unlocked("add4") and pp.level.chip == "add4" and pp._win_banner != null)
	await _shot("29v_add4_chip_made")
	pp._dismiss_win_banner()
	main.show_puzzle(ww_i)
	await _wait(0.9)
	pp = main.current
	pp._close_dialog()
	pp._show_brief()
	await _wait(0.6)
	await _shot("29w_word_wires_card")
	pp._close_dialog()
	add4_tb = null
	for wtb2 in pp._tools:
		if wtb2.type == "add4":
			add4_tb = wtb2
	print("CHECK the ADD4 chip unlocks in Word Wires: ", add4_tb != null and add4_tb.remaining == 1 and pp._tools.size() == 1)
	# by taps: a thick wire will not go into the one-bit Co socket
	pp.stage.add_block_auto("add4")
	await _wait(0.5)
	var w_id: String = pp.stage.graph.user_blocks()[0]
	var s_out: Vector2 = pp.stage.port_pos(w_id, false, 1)
	pp.stage._press(s_out)
	pp.stage._release(s_out)
	await _wait(0.2)
	pp.stage._press(pp.stage.goal_port(0))
	pp.stage._release(pp.stage.goal_port(0))
	await _wait(0.5)
	print("CHECK a thick wire is refused by a one-bit socket, with a reason: ", pp.stage.graph.wires.is_empty() and pp._toast_label.get_parsed_text().contains("thick socket"))
	await _shot("29x_word_wires_refused")
	pp.stage._press(s_out)
	pp.stage._release(s_out)
	await _wait(0.2)
	pp.stage._press(pp.stage.goal_port(1))
	pp.stage._release(pp.stage.goal_port(1))
	await _wait(0.3)
	print("CHECK a thick wire joins two word sockets by taps: ", pp.stage.graph.wires.size() == 1 and pp.stage.graph.wire_width(0) == 4)
	pp = await _open_solved(ww_i)
	var wmm := InputEventMouseMotion.new()
	wmm.position = pp.stage.source_slot_pos(2)
	pp.stage._gui_input(wmm)
	await _wait(0.3)
	print("CHECK peek shows a word wire's number: ", pp.stage.peek == 2 and pp.stage.bit_view.get("wire_v", []) == [9, 8, 1, 1])
	await _shot("29y_word_wires_peek")
	print("CHECK the peek tip on Word Wires speaks of numbers, not of 1 or 0: ", str(pp._peek_tip()["text"]).contains("the number on every wire"))
	pp.stage.set_peek(-1)
	pp._on_run()
	await _wait(1.5)
	await _shot("29z_word_wires_run")
	await _wait_finished(pp)
	await _wait(0.6)
	print("CHECK Word Wires solves with one chip for three stars: ", pp._state == "won" and Game.get_stars(ww_i) == 3 and pp.stage.graph.scored_blocks().size() == 1)
	await _shot("29z2_word_wires_won")
	pp._dismiss_win_banner()

	# Memory: the list, an SR latch running, the counter, and an unstable loop
	main.show_levels()
	await _wait(0.4)
	main.current.show_pack("memory")
	await _wait(0.5)
	await _shot("30_memory_levels")
	var m0: int = Game.pack_start("memory")
	var mp = await _open_solved(m0 + 1) # Off Switch: its card has an S/R/Q table
	mp._show_brief()
	await _wait(0.6)
	print("CHECK Off Switch card shows the S R Q table: ", mp._dialog != null and mp._dialog.find_children("*", "", true, false).any(func(n): return n.get("heads") is Array and n.get("heads") == ["S", "R", "Q"]))
	await _shot("30b_off_switch_card")
	mp._close_dialog()
	await _wait(0.3)
	mp = await _open_solved(m0 + 2) # SR latch
	await _shot("31_sr_latch")
	mp._on_run()
	await _wait(3.2)
	await _shot("32_sr_latch_running")
	await _wait_finished(mp)
	print("CHECK SR latch solves: ", mp._state == "won")
	mp = await _open_solved(m0 + 7) # counter
	mp._on_run()
	await _wait(4.6)
	await _shot("33_counter_running")
	await _wait_finished(mp)
	print("CHECK counter solves: ", mp._state == "won")
	# a NOT feeding its own input never settles
	var op = await _open_solved(m0)
	var og := CircuitGraph.from_dict({"blocks": [
		{"id": "n1", "type": "not", "param": "", "x": -60, "y": 180}],
		"wires": [["n1", 0, "n1", 0], ["n1", 0, "goal", 0]]})
	og.set_io(Game.level(m0))
	op.graph = og
	op.stage.setup(Game.level(m0), og)
	await _wait(0.3)
	op._on_run()
	await _wait(1.0)
	await _shot("34_unstable_loop")
	await _wait_finished(op)
	print("CHECK unstable loop explained: ", op._failure_reason().contains("never settles"))
	# a wrong memory answer names the sockets and the tick
	var wp = await _open_solved(m0 + 1) # Off Switch
	var wg: CircuitGraph = wp.level.new_graph()
	wg.connect_ports("src", 0, "goal", 0)
	wp.graph = wg
	wp.stage.setup(wp.level, wg)
	wp._on_run()
	await _wait_finished(wp)
	print("FEEDBACK memory: ", wp._failure_reason())
	print("CHECK memory failure names the tick and sockets: ", wp._failure_reason().contains("tick") and wp._failure_reason().contains("Q should be"))
	var was := Sfx.enabled
	wp._btn_sound.pressed.emit()
	print("CHECK sound toggle: ", Sfx.enabled != was)
	wp._btn_sound.pressed.emit()
	await _input_check()
	get_tree().quit()


## Simulated pointer input on a fresh board: wire, place, cycle, move, delete.
func _input_check() -> void:
	main.show_puzzle(2)
	await _wait(0.9)
	var p = main.current
	p._close_dialog()
	var st: Stage = p.stage
	st.clear_all()
	await _wait(0.4)
	st._press(st.src_port() + Vector2(4, 3))
	st._motion(st.goal_port() + Vector2(0, -40))
	st._release(st.goal_port() + Vector2(6, -5))
	print("CHECK wire src->goal: ", st.graph.wires.size() == 1)
	st.add_block_auto("if")
	await _wait(0.5)
	var id: String = st.graph.user_blocks()[0]
	var n: BlockNode = st.nodes[id]
	var before: String = st.graph.blocks[id]["param"]
	var chip := n.position + n.chip_rect().get_center()
	st._press(chip)
	st._release(chip)
	print("CHECK chip cycles param: ", st.graph.blocks[id]["param"] != before)
	st._press(st.src_port())
	st._release(st.port_pos(id, true, 0))
	print("CHECK rewire src->if replaces old wire: ", st.graph.wires.size() == 1 and st.graph.wires[0]["to"] == id)
	var c := n.position + Vector2(30, 30)
	st._press(c)
	st._motion(c + Vector2(80, 60))
	st._release(c + Vector2(80, 60))
	await _wait(0.3)
	print("CHECK block moved: ", st.graph.blocks[id]["pos"] != Vector2.ZERO)
	st._press(n.position + Vector2(30, 30))
	await _wait(0.8)
	print("CHECK long-press no longer deletes: ", not st.graph.user_blocks().is_empty())
	st._release(n.position + Vector2(30, 30))
	st.delete_held()
	await _wait(0.3)
	print("CHECK toolbar drop deletes: ", st.graph.user_blocks().is_empty() and st.graph.wires.is_empty())
	print("CHECK tool count restored: ", p._tools[0].remaining == 1)


func _find_text(n: Node, t: String) -> Node:
	if n == null:
		return null
	if n is PillButton and (n as PillButton).text == t:
		return n
	for c in n.get_children():
		var f := _find_text(c, t)
		if f != null:
			return f
	return null


func _find(n: Node, acc: String) -> Node:
	if n is Control and (n as Control).accessibility_name == acc:
		return n
	for c in n.get_children():
		var f := _find(c, acc)
		if f != null:
			return f
	return null


func _open_solved(i: int):
	main.show_puzzle(i)
	await _wait(0.9)
	var p = main.current
	p._close_dialog()
	var g := CircuitGraph.from_dict(Game.level(i).solution)
	g.set_io(Game.level(i))
	p.graph = g
	p.stage.setup(Game.level(i), g)
	p._refresh_tools()
	await _wait(0.5)
	return p


func _wait_finished(p) -> void:
	var guard := 0
	while p._state == "running" and guard < 600:
		await get_tree().process_frame
		guard += 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("saved ", name)
