class_name Puzzle
extends Control
## One puzzle screen: top bar, toolbar of blocks, the Stage, and dialogs.

const TOP := 54.0
const TOOL_W_MIN := 90.0
const Logic := preload("res://scripts/ui/PuzzleLogic.gd")

var main # Main
var index := 0
var level: LevelData
var graph: CircuitGraph
var stage: Stage

var _tools: Array[ToolButton] = []
var tool_w := TOOL_W_MIN ## toolbar width: grows to two columns when there are many blocks
var _btn_back: PillButton
var _btn_run: PillButton
var _btn_sound: PillButton
var _btn_next: PillButton ## always shown; greyed out until this puzzle is solved
var _btn_clear: PillButton
var _btn_hint: PillButton
var _btn_info: PillButton
var _state := "idle" # idle | running | done (failed) | won
var _win_banner: Control = null
var _toast: PanelContainer
var _toast_label: RichTextLabel
var _toast_tween: Tween
const HINT_SECS := 10.0 ## how long the hint stays up by itself
var _dialog_quiet := false ## the open card closes silently
var _hint_open := false ## the toast on screen is the hint
var _hint_closed_by_press := false ## the press on Hint just hid it: don't reopen
var _dialog: Control = null
var _result: Dictionary = {}
var _info_new := false # rings the ? button until the ? card opens; only seen in the first-run tutorial, through its cut-out over the button
var _info_t0 := 0 # when the highlight started: it pulses once, then holds
var _tutorial: Tutorial = null


func setup(m, i: int) -> void:
	main = m
	index = i
	level = Game.level(i)
	graph = level.new_graph() # every puzzle opens on an empty board
	Game.current_pack = level.pack
	Chips.terminals = level.is_power()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stage = Stage.new()
	add_child(stage)
	stage.setup(level, graph)
	stage.edited.connect(_on_edited)
	stage.message.connect(func(t): toast(t))
	stage.run_reset.connect(func(): _set_state("idle"))
	stage.edit_requested.connect(_edit_block)

	for t in level.tool_types():
		var tb := ToolButton.new()
		tb.setup(t, stage)
		tb.empty_tapped.connect(_on_tool_empty)
		add_child(tb)
		_tools.append(tb)

	_btn_back = PillButton.make("", "back", Vector2(44, 40))
	_btn_back.pressed.connect(_go_back)
	_btn_info = PillButton.make("", "info", Vector2(44, 40))
	_btn_info.sound = "" # the card makes the sound as it opens
	_btn_info.pressed.connect(func(): _show_brief())
	_btn_sound = PillButton.make_sound_toggle(Vector2(44, 40))
	add_child(_btn_sound)
	_btn_hint = PillButton.make("Hint", "hint", Vector2(84, 40))
	_btn_hint.sound = "" # a tip, not a card: no sound
	_btn_hint.pressed.connect(_on_hint)
	_btn_clear = PillButton.make("Clear", "clear", Vector2(88, 40))
	_btn_clear.sound = "" # the "are you sure" card makes the sound
	_btn_clear.pressed.connect(_on_clear)
	_btn_run = PillButton.make("Run", "play", Vector2(104, 40), Art.ACCENT)
	_btn_run.text_color = Art.INK
	_btn_run.font_size = 17
	_btn_run.sound = ""
	_btn_run.pressed.connect(_on_run)
	var last := Game.is_pack_end(index)
	_btn_next = PillButton.make("Levels" if last else "Next", "levels" if last else "next", Vector2(96, 40), Art.ACCENT)
	_btn_next.text_color = Art.INK
	_btn_next.font_size = 15
	_btn_next.pressed.connect(_on_next)
	add_child(_btn_next)
	_update_next()
	for b in [_btn_back, _btn_info, _btn_hint, _btn_clear, _btn_run]:
		if b != _btn_run:
			b.font_size = 15
		add_child(b)
	_update_hint()

	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", _pad(Art.stylebox(Color("232d42"), 16, Art.ACCENT, 2, 10), 22, 14))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.offset_transform_enabled = true
	_toast.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_toast.accessibility_live = AccessibilityServer.LIVE_POLITE # screen readers announce hints and feedback
	_toast_label = Chips.rich("", 20, Art.TEXT, 560, true)
	_toast.add_child(_toast_label)
	_toast.modulate.a = 0.0
	add_child(_toast)

	resized.connect(_layout)
	_layout()
	_refresh_tools()
	_info_new = not level.new_blocks.is_empty() and not Game.brief_seen(index)
	_info_t0 = Time.get_ticks_msec()
	var subj := LevelData.subject_starting_at(index)
	if not subj.is_empty() and not Game.intro_seen(subj["id"]):
		show_intro.call_deferred(subj)
	elif not Game.tutorial_done:
		show_tutorial.call_deferred()
	elif _wants_brief():
		_show_brief.call_deferred()
	else:
		_maybe_peek_tip.call_deferred()


## A puzzle opens its ? card on every visit until it has been solved.
func _wants_brief() -> bool:
	return not Game.brief_seen(index) or Game.get_stars(index) == 0


func _pad(sb: StyleBoxFlat, h: float, v: float) -> StyleBoxFlat:
	sb.content_margin_left = h
	sb.content_margin_right = h
	sb.content_margin_top = v
	sb.content_margin_bottom = v
	return sb


func _layout() -> void:
	var w := size.x
	var h := size.y
	_layout_tools(h)
	stage.position = Vector2(tool_w, TOP)
	stage.size = Vector2(w - tool_w, h - TOP)
	stage.set_meta("base_x", tool_w)
	_btn_back.position = Vector2(10, 7)
	var x := w - 10.0
	for b in [_btn_next, _btn_run, _btn_clear, _btn_hint, _btn_info, _btn_sound]:
		if not b.visible:
			continue
		x -= b.size.x
		b.position = Vector2(x, 7)
		x -= 8.0
	_toast.position = Vector2(tool_w + (w - tool_w) * 0.5 - _toast.size.x * 0.5, TOP + stage.strip_h + 10)


## Fits the toolbar: one column of big tiles when it can, otherwise smaller
## tiles in two columns, keeping room at the bottom for the delete zone.
func _layout_tools(h: float) -> void:
	var n := _tools.size()
	var avail := h - TOP - 10.0 - 72.0
	var side := 70.0
	var cols := 1
	for c in [[70.0, 1], [60.0, 1], [64.0, 2], [56.0, 2], [48.0, 2], [44.0, 3]]:
		side = c[0]
		cols = c[1]
		var gap := 9.0 if cols == 1 else 6.0
		if ceili(n / float(cols)) * (side + gap) <= avail:
			break
	var gap := 9.0 if cols == 1 else 6.0
	tool_w = maxf(TOOL_W_MIN, cols * side + (cols - 1) * gap + 22.0)
	var x0 := (tool_w - (cols * side + (cols - 1) * gap)) * 0.5
	for k in n:
		var tb := _tools[k]
		tb.set_side(side)
		tb.position = Vector2(x0 + (k % cols) * (side + gap), TOP + 10.0 + (k / cols) * (side + gap))


func _process(delta: float) -> void:
	if _state == "running" and stage.runner != null and stage.runner.finished:
		_on_finished()
	queue_redraw()


func _draw() -> void:
	var w := size.x
	draw_rect(Rect2(0, 0, w, TOP), Art.BG)
	draw_rect(Rect2(0, TOP, tool_w, size.y - TOP), Art.BG)
	# title
	Art.text(self, Vector2(66, 19), "%d  %s" % [level.id, level.title], 18, Art.TEXT, -1, Art.bold())
	Art.text(self, Vector2(66, 39), level.concept, 12, Art.ACCENT, -1)
	# block count and star target, placed left of the buttons
	var used := graph.scored_blocks().size()
	var loose := graph.user_blocks().size() - used
	var right := _btn_sound.position.x - 16.0
	var stars := level.star_rating(used, _state == "done" and _result.has("shortcut")) if level.stars[0] < 99 else 3
	var info := "%s: %d" % [level.part_word().capitalize(), used]
	if loose > 0:
		info += "  (+%d not wired in)" % loose
	Art.text(self, Vector2(right, 18), info, 13, Art.MUTED, 1, Art.bold())
	for k in 3:
		Art.draw_star(self, Vector2(right - 46 + k * 17, 38), 7, k < stars)
	if _info_new:
		var ir := Rect2(_btn_info.position, _btn_info.size)
		# one pulse outwards, then a steady ring. The ? card opens by itself on a
		# first visit and clears this, so it only shows behind the tutorial.
		var k := (Time.get_ticks_msec() - _info_t0) / 1000.0 / 1.4
		if k < 1.0:
			Art.panel(self, ir.grow(2 + 7 * k), Color(0, 0, 0, 0), 14 + 7 * k, Color(Art.ACCENT, 1.0 - k), 3)
		Art.panel(self, ir.grow(2), Color(0, 0, 0, 0), 14, Color(Art.ACCENT, minf(1.0, k * 2.0) * 0.9), 3)
	# toolbar
	var tr := Rect2(7, TOP + 3, tool_w - 14, size.y - TOP - 10)
	Art.panel(self, tr, Color(Art.BAD, 0.25) if stage.trash_hover else Art.PANEL, 14, Art.BAD if stage.trash_hover else Art.PANEL_LINE, 2)
	if _tools.is_empty():
		Art.text(self, Vector2(tool_w * 0.5, TOP + 40), "no " + level.part_word(), 11, Art.MUTED)
		Art.text(self, Vector2(tool_w * 0.5, TOP + 55), "needed!", 11, Art.MUTED)
	var trash_c := Vector2(tool_w * 0.5, size.y - 40)
	Art.draw_icon(self, "bin", trash_c, 20, Art.BAD if stage.trash_hover else Art.PANEL_LINE, 3.0)
	Art.text(self, trash_c + Vector2(0, 21), "drop on the", 9, Art.BAD if stage.trash_hover else Art.MUTED)
	Art.text(self, trash_c + Vector2(0, 32), "toolbar to delete", 9, Art.BAD if stage.trash_hover else Art.MUTED)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Android's Back button does what Esc does (quit_on_go_back is off)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and main != null and main.current == self:
		_cancel()


## Esc and Back: close whatever is open on top, or else leave the puzzle.
func _cancel() -> void:
	if _tutorial != null:
		_tutorial.close()
	elif _dialog != null:
		_close_dialog()
	elif _intro != null:
		_intro.close()
	else:
		_go_back()


# ---------------------------------------------------------------- actions

func _on_edited() -> void:
	_refresh_tools()


func _refresh_tools() -> void:
	for tb in _tools:
		tb.remaining = int(level.tools.get(tb.type, 0)) - graph.count_type(tb.type)
		if _chip_locked(tb.type):
			tb.remaining = 0


## A chip stays out of reach until the puzzle it was built in is solved.
func _chip_locked(t: String) -> bool:
	return BlockDefs.is_chip(t) and not Game.chip_unlocked(t)


func _on_tool_empty(t: String) -> void:
	if stage.is_busy():
		toast("Stop the run before adding %s." % level.part_word())
	elif _chip_locked(t):
		toast("The {%s} chip is locked. You build it yourself in %s: solve that puzzle and it becomes a chip you can use here." % [t, Game.chip_origin(t)], 7.0)
	else:
		toast("That's every {%s} this level allows. Delete one to move it." % t)


func _on_run() -> void:
	match _state:
		"running":
			stage.stop_run()
			_set_state("idle")
		_:
			if _state == "done" or _state == "won":
				stage.stop_run()
			var res := stage.start_run(1.0)
			if res.has("error"):
				Sfx.play("error")
				toast("This circuit has a loop in it. Wires must flow from INPUT towards GOAL.")
				return
			_result = res
			_set_state("running")


func _on_next() -> void:
	if _btn_next.locked:
		Sfx.play("error", 1.2, -6.0)
		toast("Solve this puzzle first." if Game.is_pack_end(index) else "Solve this puzzle to unlock Next.")
		return
	_go_next()


func _go_next() -> void:
	if not Game.is_pack_end(index):
		main.show_puzzle(index + 1)
	else:
		# the end of a subject: the list opens on the next one up
		var k := LevelData.PACKS.find(level.pack)
		if k >= 0 and k + 1 < LevelData.PACKS.size():
			Game.current_pack = LevelData.PACKS[k + 1]
		_go_back()


## Next is always on show, greyed out until the puzzle has been solved.
func _update_next() -> void:
	_btn_next.locked = Game.get_stars(index) == 0
	if is_inside_tree() and _toast != null:
		_layout()


func _dismiss_win_banner() -> void:
	if _win_banner != null:
		var b := _win_banner
		_win_banner = null
		create_tween().tween_property(b, "modulate:a", 0.0, 0.2).finished.connect(b.queue_free)


func _set_state(s: String) -> void:
	_state = s
	_update_next()
	if s != "won":
		_dismiss_win_banner()
	match s:
		"won":
			_btn_run.set_label("Run", "play")
			_btn_run.color = Art.ACCENT
			_btn_next.bump(1.12)
		"idle":
			_btn_run.set_label("Run", "play")
			_btn_run.color = Art.ACCENT
		"running":
			_btn_run.set_label("Stop", "stop")
			_btn_run.color = Art.GOLD
		"done":
			# the results stay on the board; Run runs again from the start
			_btn_run.set_label("Run", "play")
			_btn_run.color = Art.ACCENT
	_btn_run.text_color = Art.INK


func _on_finished() -> void:
	_set_state("done")
	if _result["success"] and _result.has("shortcut"):
		# the output matches, but not by the general solution: not a pass and
		# not a failure. A card says why; the hint opens; the player builds on.
		Game.unlock_hint(index)
		_update_hint()
		Sfx.play("almost")
		_show_win_banner(0, graph.scored_blocks().size())
		queue_redraw()
	elif _result["success"]:
		var n := graph.scored_blocks().size()
		var stars := level.star_rating(n)
		Game.set_stars(index, stars)
		# no fanfare here: the stars ring out on the card
		stage.confetti()
		_set_state("won")
		_show_win_banner(stars, n)
	else:
		var was_locked := not Game.hint_unlocked(index)
		Game.add_fail(index)
		_update_hint()
		if was_locked and Game.hint_unlocked(index):
			toast(_failure_reason() + " The hint is now unlocked.", 0.0)
			_flag_board()
			_btn_hint.bump()
		else:
			toast(_failure_reason(), 0.0)
			_flag_board()


func _failure_reason() -> String:
	var out: Array = _result["output"]
	var goal := level.goal
	# marks from an earlier run must not come back on the board
	_bad_bulbs.clear()
	_relay_mark.clear()
	if level.is_power():
		return _power_reason()
	if level.is_bits():
		# a gate or chip waits for every input, so one empty socket stops it
		var loose := Logic.unwired_reason(graph)
		if loose != "":
			return loose
	if level.is_memory() and _result.get("unstable", false):
		for k in (_result["moments"] as Array).size():
			if _result["moments"][k]["unstable"]:
				return "In tick %d the circuit never settles: a loop keeps flipping itself, like a {not} feeding its own input. That's an oscillator, the heartbeat of a clock, but memory needs a loop that holds still." % (k + 1)
	if (level.is_bits() or level.is_memory()) and out.size() == goal.size():
		var why := _bits_reason(out, goal)
		if why != "":
			return why
	if out.is_empty():
		var why := _mismatched_if()
		if why != "":
			return why
		return "No beads reached the GOAL. Is something wired into its socket?"
	var right := _count_right(out, goal)
	for k in mini(out.size(), goal.size()):
		if (out[k] as Bead).key() != (goal[k] as Bead).key():
			var what := "%s got %s, but the goal wants %s" % ["slot %d" % (k + 1), (out[k] as Bead).describe(), (goal[k] as Bead).describe()]
			if _is_close(out, goal, right):
				return "So close! Only " + what.replace(" got ", " is off: it got ") + "."
			return "%s (%d of %d slots right)." % [what[0].to_upper() + what.substr(1), right, goal.size()]
	if out.size() < goal.size():
		return "Only %d of %d goal slots were filled." % [out.size(), goal.size()]
	return "%d extra bead%s reached the goal." % [out.size() - goal.size(), "" if out.size() - goal.size() == 1 else "s"]


func _power_reason() -> String:
	var moments: Array = _result["moments"]
	for k in moments.size():
		if moments[k]["short"]:
			return "Short circuit! In step %d current ran from + to \u2212 without going through a bulb or resistor. Real batteries and circuits get dangerously hot like that: make sure every path passes through something." % (k + 1)
	var buzz := Logic.unstable_step(moments)
	if buzz >= 0:
		return "In step %d the circuit keeps switching itself on and off, so the lamps never settle. A relay or transistor is cutting its own power, like a buzzer. Power its coil or gate from a loop that it does not switch itself." % (buzz + 1)
	var relay := _relay_problem()
	if relay.is_empty():
		relay = _transistor_problem()
	if not relay.is_empty():
		_relay_mark[relay["id"]] = relay["label"]
		var right := _count_right(_result["output"], level.goal)
		var tally := " %d of %d steps right." % [right, level.goal.size()] if level.goal.size() > 1 else ""
		return relay["text"] + tally
	var out: Array = _result["output"]
	var lit := false
	for b in out:
		var key := (b as Bead).key().replace("unlit", "")
		lit = lit or key.contains("lit") or key.contains("dim")
	if not lit:
		return "No bulb lit up. Current needs a complete loop: from +, through the bulb, and back to \u2212."
	var right := _count_right(out, level.goal)
	for k in mini(out.size(), level.goal.size()):
		if (out[k] as Bead).key() != (level.goal[k] as Bead).key():
			var when := "" if level.inputs.is_empty() else " in step %d (%s)" % [k + 1, _switches(k)]
			var why := _bulb_problem(level.goal[k], out[k], when)
			var tally := ""
			if level.goal.size() > 1:
				tally = " %d of %d steps right." % [right, level.goal.size()]
				if _is_close(out, level.goal, right):
					tally = " So close: every other step is right!"
			return why + tally
	return "Not quite. Compare the BULBS strip with what lit up."


## What's wrong with the bulbs in one step, bulb by bulb, with the likely
## cause of the first problem, e.g. "L2 is too dim: it should be fully lit.
## It's sharing the 6 V with another part in its line..."
var _bad_bulbs := {} # bulb name -> short problem, for the marks on the board


func _bulb_problem(want: Bead, got: Bead, when := "") -> String:
	_bad_bulbs.clear()
	var ws := _bulb_states(want)
	var gs := _bulb_states(got)
	var issues := PackedStringArray()
	var cause := ""
	for j in mini(ws.size(), gs.size()):
		var w: String = ws[j]
		var g: String = gs[j]
		if w == g:
			continue
		var name: String = level.outputs[j] if j < level.outputs.size() else "The bulb"
		var issue := ""
		var c := ""
		if w == "lit" and g == "dim":
			issue = "%s is too dim: it should be fully lit" % name
			_bad_bulbs[name] = "too dim"
			c = "It's sharing the %s V with another part in the same line. Give it its own path from + to \u2212." % _volts()
		elif w == "dim" and g == "lit":
			issue = "%s is too bright: it should be dim" % name
			_bad_bulbs[name] = "too bright"
			c = "It's getting the whole %s V. Put something in its line to share the voltage." % _volts()
		elif g == "unlit":
			issue = "%s stays off: it should be %s" % [name, "fully lit" if w == "lit" else "dim"]
			_bad_bulbs[name] = "off"
			c = "There's no complete loop through it from + to \u2212."
		else:
			issue = "%s is %s: it should be off" % [name, "lit" if g == "lit" else "dim"]
			_bad_bulbs[name] = "should be off"
			c = "Something still closes a loop through it."
		issues.append(issue)
		if cause == "":
			cause = c
	if issues.is_empty():
		return "The bulbs should be %s, but they were %s." % [_bulbs(want), _bulbs(got)]
	return "; ".join(issues) + when + ". " + cause


## Marks what went wrong on the board until the run is cleared: a half-wired
## relay, or else the bulbs that came out wrong.
func _flag_board() -> void:
	if not level.is_power():
		return
	var marks := _relay_mark.duplicate()
	if marks.is_empty():
		for id in graph.user_blocks():
			var b: Dictionary = graph.blocks[id]
			if b["type"] in BlockDefs.LAMPS and _bad_bulbs.has(b["param"]):
				marks[id] = "%s %s" % [b["param"], _bad_bulbs[b["param"]]]
	stage.flag_blocks(marks)


var _relay_mark := {} # relay id -> label, when a relay is missing one of its circuits


## A relay is two separate circuits: a power loop through its coil (left
## sockets) that makes the magnet, and a switched loop through its switch side
## (right sockets). If a relay is missing either, say so before anything else.
func _relay_problem() -> Dictionary:
	var via := Logic.via_switch(level.inputs)
	var path := "+ \u2192 coil \u2192 \u2212"
	if level.inputs.size() == 1:
		path = "+ \u2192 switch %s \u2192 coil \u2192 \u2212" % level.inputs[0]
	elif level.inputs.size() > 1:
		path = "+ \u2192 a switch \u2192 coil \u2192 \u2212"
	for id in graph.user_blocks():
		if graph.blocks[id]["type"] != "relay":
			continue
		if graph.wire_to(id, 0) < 0 or graph.wire_from(id, 0) < 0:
			return {"id": id, "label": "coil not in a loop",
				"text": "The relay's coil isn't in a loop. A relay is two separate circuits. The coil (left sockets) needs a power loop of its own: %s. That makes the magnet. The switch side (right sockets) goes in a second loop with the bulb, and the magnet opens or closes it." % path}
		var powered := false
		for m in _result["moments"]:
			powered = powered or absf(float((m["coil"] as Dictionary).get(id, 0.0))) > 0.05
		if not powered:
			return {"id": id, "label": "coil never powered",
				"text": "The relay's coil never gets any current, so its magnet never moves the switch. Its left sockets need a complete loop from + to \u2212%s." % via}
		if graph.wire_to(id, 1) < 0 or graph.wire_from(id, 1) < 0:
			return {"id": id, "label": "switch side not in a loop",
				"text": "The relay's switch side isn't in a loop. The coil only works the switch; it doesn't power the bulb. The bulb needs its own loop through the right sockets: + \u2192 relay switch \u2192 bulb \u2192 \u2212."}
	return {}


## A transistor is a switch worked by the voltage on its gate. If its gate is
## left unwired or never gets a voltage, or its switched side isn't in a loop,
## say so before anything else.
func _transistor_problem() -> Dictionary:
	var via := Logic.via_switch(level.inputs)
	for id in graph.user_blocks():
		if graph.blocks[id]["type"] != "transistor":
			continue
		if graph.wire_to(id, 0) < 0:
			return {"id": id, "label": "gate not wired",
				"text": "The transistor's gate isn't wired. A transistor is a switch worked by voltage: while the voltage on its gate (left socket) is high, current can flow from 'in' to 'out'. Wire the gate to +%s." % via}
		if graph.wire_to(id, 1) < 0 or graph.wire_from(id, 0) < 0:
			return {"id": id, "label": "in and out not in a loop",
				"text": "The transistor's 'in' and 'out' aren't in a loop. The gate only works the switch; the lamp's current runs from + into 'in', out of 'out', and on to \u2212."}
		var on := false
		for m in _result["moments"]:
			on = on or bool((m["closed"] as Dictionary).get(id, false))
		if not on:
			return {"id": id, "label": "gate never on",
				"text": "The transistor never switches on: its gate never gets more than half the battery's voltage. Join the gate to +%s." % via}
	return {}


static func _bulb_states(b: Bead) -> Array:
	var out: Array = []
	if b.is_row():
		for c in b.cells:
			out.append(str(c["c"]))
	else:
		out.append(b.color)
	return out


func _volts() -> String:
	return Stage._num(level.battery)


## The switches in step k, e.g. "A on, B off".
func _switches(k: int) -> String:
	var src := level.source_preview()
	if k >= src.size():
		return ""
	var b: Bead = src[k]
	var parts := PackedStringArray()
	for j in level.inputs.size():
		var v := 0
		if b.is_row() and j < b.cells.size():
			v = int(b.cells[j]["v"])
		elif not b.is_row():
			v = b.value
		parts.append("%s %s" % [level.inputs[j], "on" if v == 1 else "off"])
	return ", ".join(parts)


## "L1 off, L2 lit" rather than "row [off, lit]".
func _bulbs(b: Bead) -> String:
	if not b.is_row() or b.cells.size() != level.outputs.size():
		return b.describe()
	var parts := PackedStringArray()
	for j in b.cells.size():
		var c: Dictionary = b.cells[j]
		parts.append("%s %s" % [level.outputs[j], Bead.BULB_WORDS.get(c["c"], str(c["c"]))])
	return ", ".join(parts)


## Gate House and Memory: names the sockets instead of describing rows, e.g.
## "In step 7 (A=1, B=1, Ci=0), Co should be 1 but got 0."
func _bits_reason(out: Array, goal: Array) -> String:
	var right := _count_right(out, goal)
	var step := "tick" if level.is_memory() else "step"
	for k in goal.size():
		var got := _bits(out[k])
		var want := _bits(goal[k])
		if got == want:
			continue
		var ins: Array = []
		var src := _bits(Bead.parse(level.source_specs[k])) if k < level.source_specs.size() else []
		for j in mini(src.size(), level.inputs.size()):
			ins.append("%s=%d" % [level.inputs[j], src[j]])
		var wrong: Array = []
		for j in want.size():
			var name: String = level.outputs[j] if j < level.outputs.size() else "the GOAL"
			if j >= got.size() or got[j] != want[j]:
				wrong.append("%s should be %d but got %s" % [name, want[j], str(got[j]) if j < got.size() and got[j] >= 0 else "nothing"])
		var when := "%s %d" % [step, k + 1]
		if not ins.is_empty():
			when += " (%s)" % ", ".join(ins)
		var what := " and ".join(wrong)
		if _is_close(out, goal, right):
			return "So close! Only %s is off: %s." % [when, what]
		return "In %s, %s (%d of %d %ss right)." % [when, what, right, goal.size(), step]
	return ""


## The bits in a bead: [1] for a single bit, [0, 1] for a row.
static func _bits(b: Bead) -> Array:
	var out: Array = []
	if b.is_row():
		for c in b.cells:
			out.append(int(c["v"]))
	else:
		out.append(b.value)
	return out


func _count_right(out: Array, goal: Array) -> int:
	var n := 0
	for k in mini(out.size(), goal.size()):
		if (out[k] as Bead).key() == (goal[k] as Bead).key():
			n += 1
	return n


## "So close!" is kept for answers that really are close: the right number of
## results, at least three of them, and only one wrong.
func _is_close(out: Array, goal: Array, right: int) -> bool:
	return out.size() == goal.size() and goal.size() >= 3 and right == goal.size() - 1


## Explains an If that sent everything to NO because it asked the wrong kind
## of question: a tuple test ("(_, blue)?") on plain beads that were never
## made into tuples, or a plain colour test on tuples. "" if neither.
func _mismatched_if() -> String:
	var plain_source := level.source_preview().is_empty() or not (level.source_preview()[0] as Bead).is_row()
	for id in graph.user_blocks():
		var blk: Dictionary = graph.blocks[id]
		if blk["type"] != "if":
			continue
		var param := str(blk["param"])
		var tupled := not plain_source or _upstream_has(id, ["enumerate", "make", "zip"])
		var label: String = BlockDefs.param_label(param)[0]
		if param.begins_with("cell") and not tupled:
			return "Every bead went to NO: {if} set to %s expects a tuple, but these are single beads. {enumerate} turns them into tuples, so the If needs to come after it." % label
		if param.begins_with("color=") and tupled and plain_source:
			return "Every bead went to NO: {if} asks %s, but it is getting tuples like (1, blue), not single beads. Tap it to ask about a tuple instead, like (_, blue)?" % label
	return ""


func _upstream_has(id: String, types: Array) -> bool:
	var seen := {}
	var todo: Array = [id]
	while not todo.is_empty():
		var cur: String = todo.pop_back()
		for w in graph.wires:
			if w["to"] == cur and not seen.has(w["from"]):
				seen[w["from"]] = true
				todo.append(w["from"])
				if graph.blocks.has(w["from"]) and graph.blocks[w["from"]]["type"] in types:
					return true
	return false


func _on_hint() -> void:
	if _hint_closed_by_press:
		# Hint works as a toggle: the press already put the hint away
		_hint_closed_by_press = false
		return
	if Game.hint_unlocked(index):
		toast(level.hint, HINT_SECS) # closes itself, or sooner on a tap
		_hint_open = true
	else:
		var left := Game.HINT_AFTER - Game.fails(index)
		Sfx.play("error", 1.2, -6.0)
		toast("The hint unlocks after %d runs that don't solve the puzzle. %d to go!" % [Game.HINT_AFTER, left])


func _update_hint() -> void:
	var open := Game.hint_unlocked(index)
	_btn_hint.locked = not open
	_btn_hint.pips = Vector2i.ZERO if open else Vector2i(Game.fails(index), Game.HINT_AFTER)


func _on_clear() -> void:
	if graph.user_blocks().is_empty() and graph.wires.is_empty():
		return
	# clearing can't be undone, so ask first
	var vb := _open_dialog(520)
	vb.add_child(_label("Clear the board?", 30, Art.TEXT, true))
	vb.add_child(_label("This removes every %s and wire." % level.part_word(1), 20, Color("c9d2e3"), false, 440))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	var keep := PillButton.make("Keep", "", Vector2(140, 56))
	keep.sound = "" # closing the card makes the sound
	keep.pressed.connect(_close_dialog)
	var yes := PillButton.make("Clear", "clear", Vector2(160, 56), Art.BAD)
	yes.sound = ""
	yes.pressed.connect(func():
		_close_dialog()
		_clear_board())
	row.add_child(keep)
	row.add_child(yes)
	vb.add_child(row)


func _clear_board() -> void:
	stage.stop_run()
	_set_state("idle")
	stage.clear_all()


func _go_back() -> void:
	main.show_levels()


func toast(t: String, secs := 4.0) -> void:
	_hint_open = false
	Chips.fill(_toast_label, t, 20, true)
	_toast.reset_size()
	_layout()
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 0.0
	_toast.offset_transform_scale = Vector2(0.96, 0.96)
	_toast_tween = create_tween()
	_toast_tween.set_parallel()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_property(_toast, "offset_transform_scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if secs > 0.0: # 0: stays until the player taps
		_toast_tween.chain().tween_interval(secs)
		_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.4)
		_toast_tween.chain().tween_callback(func(): _hint_open = false)


## Any tap dismisses a showing tip or error; the tap still goes on to do its job.
func _input(ev: InputEvent) -> void:
	# a block picked up with a tap follows the pointer over the toolbar too,
	# and a tap on the toolbar deletes it
	if stage.is_holding_block():
		if ev is InputEventMouseMotion:
			stage.move_held(ev.position - stage.global_position)
		elif ev is InputEventMouseButton and ev.pressed and Logic.in_toolbar(ev.position, tool_w, TOP):
			stage.delete_held()
			get_viewport().set_input_as_handled()
			return
	# mouse presses only: every touch also arrives as an emulated mouse press,
	# and handling both would run this twice per tap
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	_hint_closed_by_press = false
	if _toast.modulate.a > 0.05:
		_hint_closed_by_press = _hint_open and _btn_hint.get_global_rect().has_point(ev.position)
		_hint_open = false
		dismiss_toast()
	# after a failed run the explanation stays up until a tap, which also puts
	# the results away so the GOAL strip reads clearly again
	if _state == "done" and _result.has("success") and not _result["success"]:
		stage._clear_result()
	# a tap outside the score card puts it away; Next stays in the top bar
	if _win_banner != null and not _win_banner.get_global_rect().has_point(ev.position):
		_dismiss_win_banner()


func dismiss_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.15)


# ---------------------------------------------------------------- block editors

func _edit_block(id: String) -> void:
	match graph.blocks[id]["type"]:
		"slice":
			_edit_slice(id)
		_:
			_edit_discard(id)


## Two plain number steppers for a Slice: where it starts and where it stops.
func _edit_slice(id: String) -> void:
	var n := level.source_preview().size()
	var vb := _open_dialog(560)
	vb.add_child(_label("SLICE", 16, Art.CATS["list"].lightened(0.25), true))
	vb.add_child(_label("Keep the beads from Start up to, but not including, Stop. Positions count from 0.", 19, Art.TEXT, false, 500))
	var parts: PackedStringArray = str(graph.blocks[id]["param"]).split(":")
	var st := {
		"start": clampi(int(parts[0]) if parts.size() > 0 and parts[0] != "" else 0, 0, n),
		"stop": clampi(int(parts[1]) if parts.size() > 1 and parts[1] != "" else n, 0, n),
	}
	var shown := {}
	var code := _label("", 20, Art.TEXT, true)
	var keeps := _label("", 17, Art.MUTED, false, 500)
	var refresh := func():
		shown["start"].text = str(st["start"])
		shown["stop"].text = str(st["stop"])
		code.text = "beads[%d:%d]" % [st["start"], st["stop"]]
		var kept := BlockDefs.slice_indices("%d:%d" % [st["start"], st["stop"]], n)
		if kept.is_empty():
			keeps.text = "Keeps nothing."
		else:
			keeps.text = "Keeps position%s %s." % ["" if kept.size() == 1 else "s", ", ".join(kept.map(func(k): return str(k)))]
	for which in ["start", "stop"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var name_l := _label(which.capitalize(), 22, Art.TEXT, true)
		name_l.custom_minimum_size.x = 110
		row.add_child(name_l)
		var minus := PillButton.make("\u2212", "", Vector2(64, 56))
		minus.font_size = 28
		minus.accessibility_name = "%s down" % which
		var val := _label("", 30, Art.TEXT, true)
		val.custom_minimum_size.x = 64
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var plus := PillButton.make("+", "", Vector2(64, 56))
		plus.font_size = 28
		plus.accessibility_name = "%s up" % which
		shown[which] = val
		var step := func(d: int):
			if which == "start":
				st["start"] = clampi(st["start"] + d, 0, n)
				st["stop"] = maxi(st["stop"], st["start"])
			else:
				st["stop"] = clampi(st["stop"] + d, 0, n)
				st["start"] = mini(st["start"], st["stop"])
			Sfx.play("detent", 1.0 + 0.04 * st[which])
			stage.set_block_param(id, "%d:%d" % [st["start"], st["stop"]])
			refresh.call()
		minus.pressed.connect(func(): step.call(-1))
		plus.pressed.connect(func(): step.call(1))
		row.add_child(minus)
		row.add_child(val)
		row.add_child(plus)
		vb.add_child(row)
	vb.add_child(code)
	vb.add_child(keeps)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	var done := PillButton.make("Done", "next", Vector2(180, 60), Art.ACCENT)
	done.text_color = Art.INK
	done.sound = "" # closing the card makes the sound
	done.pressed.connect(_close_dialog)
	hb.add_child(done)
	vb.add_child(hb)
	refresh.call()


## Pick letters for a Discard block. NOT flips it from "throw these away"
## to "keep only these".
func _edit_discard(id: String) -> void:
	var vb := _open_dialog(700)
	vb.add_child(_label("DISCARD", 16, Art.CATS["sink"].lightened(0.25), true))
	vb.add_child(_label("Tap letters to pick them.", 20, Art.TEXT, false, 620))
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	var b_drop := PillButton.make("Throw these away", "", Vector2(250, 52))
	var b_keep := PillButton.make("NOT: keep only these", "", Vector2(270, 52))
	b_drop.font_size = 17
	b_keep.font_size = 17
	mode_row.add_child(b_drop)
	mode_row.add_child(b_keep)
	vb.add_child(mode_row)
	var grid := HFlowContainer.new() # wraps like a keyboard; the wide space key doesn't stretch a column
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var code := _label("", 17, Art.MUTED, false, 620)
	vb.add_child(code)
	var tiles := {}
	var refresh := func():
		var p: String = graph.blocks[id]["param"]
		var keep := p.begins_with("keep:")
		b_drop.color = Art.CATS["sink"] if not keep else Art.PANEL_HI
		b_keep.color = Art.ACCENT if keep else Art.PANEL_HI
		b_keep.text_color = Art.INK if keep else Art.TEXT
		for ch in tiles:
			var on := p.substr(5).contains(ch)
			var t: PillButton = tiles[ch]
			t.color = (Art.ACCENT if keep else Art.CATS["sink"]) if on else Art.PANEL_HI
			t.text_color = Art.INK if on and keep else Art.TEXT
			t.queue_redraw()
		b_drop.queue_redraw()
		b_keep.queue_redraw()
		var shown := '"%s"' % p.substr(5)
		code.text = ("text = [c for c in text if c in %s]" if keep else "text = [c for c in text if c not in %s]") % shown
	var set_param := func(keep: bool, letters: String):
		stage.set_block_param(id, ("keep:" if keep else "drop:") + letters)
		refresh.call()
	b_drop.pressed.connect(func(): set_param.call(false, graph.blocks[id]["param"].substr(5)))
	b_keep.pressed.connect(func(): set_param.call(true, graph.blocks[id]["param"].substr(5)))
	for ch in BlockDefs.letters_in(level.source_preview()):
		var t := PillButton.make("space" if ch == " " else ch, "", Vector2(116 if ch == " " else 56, 56))
		t.font_size = 24 if ch != " " else 17
		t.accessibility_name = "space" if ch == " " else ch
		t.pressed.connect(func():
			var p: String = graph.blocks[id]["param"]
			var letters := p.substr(5)
			letters = letters.replace(ch, "") if letters.contains(ch) else letters + ch
			var sorted_letters: Array[String] = []
			for c in letters:
				sorted_letters.append(c)
			sorted_letters.sort()
			set_param.call(p.begins_with("keep:"), "".join(sorted_letters)))
		grid.add_child(t)
		tiles[ch] = t
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	var done := PillButton.make("Done", "next", Vector2(180, 60), Art.ACCENT)
	done.text_color = Art.INK
	done.sound = "" # closing the card makes the sound
	done.pressed.connect(_close_dialog)
	hb.add_child(done)
	vb.add_child(hb)
	refresh.call()


# ---------------------------------------------------------------- tutorial

## Dims the screen and points at the main controls. Shown once, on the first
## puzzle opened.
func show_tutorial() -> void:
	if _tutorial != null:
		return
	_layout()
	var w := size.x
	var h := size.y
	var cx := tool_w + (w - tool_w) * 0.5
	var src := stage.position + stage.src_port()
	var goal := stage.position + stage.goal_port()
	var goal_strip := Rect2(stage.position + Vector2(10, stage.size.y - stage.strip_h), Vector2(stage.size.x - 20, stage.strip_h - 6))
	var tool_r := Rect2(7, TOP + 3, tool_w - 14, minf(h - TOP - 10, 300))
	var run_r := Rect2(_btn_run.position, _btn_run.size)
	var info_r := Rect2(_btn_info.position, _btn_info.size)
	var mid_y := TOP + (h - TOP) * 0.5
	var tips := [
		{"holes": [[tool_r, 20]], "text": "Drag %s from here onto the board" % level.part_word(),
			"box": Vector2(tool_w + 180, TOP + 150), "to": [Vector2(tool_r.end.x + 4, TOP + 80)]},
		{"holes": [[Rect2(src - Vector2(18, 18), Vector2(36, 36)), 18], [Rect2(goal - Vector2(18, 18), Vector2(36, 36)), 18]],
			"text": "Tap one connector circle, then another, to lay a wire (or drag between them)", "rings": [src, goal],
			"box": Vector2(cx + 200, mid_y + 40), "to": [src + Vector2(14, 14), goal + Vector2(14, -14)]},
		{"holes": [[goal_strip, 14]], "text": "Make the bulbs light up like this" if level.is_power() else "Make the beads arrive in this order",
			"box": Vector2(cx - 300, goal_strip.position.y - 70), "to": [Vector2(cx - 300, goal_strip.position.y - 4)]},
		{"holes": [[run_r, 18]], "text": "Run to switch it on" if level.is_power() else "Run to start the beads",
			"box": Vector2(run_r.get_center().x - 40, TOP + 110), "to": [Vector2(run_r.get_center().x, run_r.end.y + 4)]},
		{"holes": [[info_r, 18]], "text": "? for instructions",
			"box": Vector2(info_r.get_center().x - 60, TOP + 110), "to": [Vector2(info_r.get_center().x, info_r.end.y + 4)]},
	]
	if level.can_peek():
		Game.first_time("peek") # it's in here, so no separate peek tip later
		tips.insert(3, _peek_tip())
	# a puzzle with nothing on its toolbar (wires only) has nothing to drag
	if level.tools.is_empty():
		tips.remove_at(0)
	# a plain note above the Got it button: nothing here is timed or costs stars
	tips.append({"text": "Knowledge is power. We recommend not just satisfying the win conditions, but taking your time to understand the concepts. There is no clock, and hints cost nothing", "wrap": minf(520.0, size.x - 80.0), "box": Vector2(cx - 260, mid_y - 70)})
	_tutorial = Tutorial.new()
	add_child(_tutorial)
	_tutorial.size = size
	_tutorial.show_tips(tips, Vector2(cx - 260, mid_y + 40))
	_tutorial.closed.connect(func():
		_tutorial = null
		Game.finish_tutorial()
		if _wants_brief():
			_show_brief())


## Tutorial tip: point at (or hold) a bead to peek at every wire for that step.
func _peek_tip() -> Dictionary:
	var top := Rect2(stage.position + Vector2(10, 4), Vector2(stage.size.x - 20, stage.strip_h - 8))
	var cx := top.get_center().x
	var t := "Point at a step (or hold it) to see the meter readings for it" if level.is_power() \
		else ("Point at a bead (or hold it) to see the number on every wire for that step" if not level.widths.is_empty() \
		else "Point at a bead (or hold it) to see the 1 or 0 on every wire for that step")
	return {"holes": [[top, 14]], "text": t,
		"box": Vector2(cx + 140, top.end.y + 130), "to": [Vector2(cx + 60, top.end.y + 4)]}


## Players who finished the tutorial before peeking existed get its tip once.
func _maybe_peek_tip() -> void:
	if not level.can_peek() or not Game.tutorial_done or _tutorial != null or _dialog != null or _intro != null:
		return
	if not Game.first_time("peek"):
		return
	_layout()
	_tutorial = Tutorial.new()
	add_child(_tutorial)
	_tutorial.size = size
	_tutorial.show_tips([_peek_tip()], Vector2(size.x * 0.5, size.y * 0.5))
	_tutorial.closed.connect(func(): _tutorial = null)


# ---------------------------------------------------------------- intro card

var _intro: IntroCard = null


## The card that opens a new subject. On the very first puzzle the tips
## tutorial follows once it closes.
func show_intro(subj: Dictionary) -> void:
	Game.mark_intro_seen(subj["id"])
	_intro = IntroCard.make(subj)
	add_child(_intro)
	_intro.closed.connect(func():
		_intro = null
		if not Game.tutorial_done:
			show_tutorial()
		elif _wants_brief():
			_show_brief())


# ---------------------------------------------------------------- dialogs

func _open_dialog(width: float) -> VBoxContainer:
	_close_dialog()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	# a tap anywhere outside the card closes the dialog
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_close_dialog())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _pad(Art.stylebox(Art.PANEL, 26, Art.PANEL_LINE, 2, 24), 36, 30))
	card.custom_minimum_size = Vector2(width, 0)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)
	add_child(dim)
	_dialog = dim
	dim.modulate.a = 0.0
	card.offset_transform_enabled = true # Godot 4.7: pop in without fighting the CenterContainer
	card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	card.offset_transform_scale = Vector2(0.9, 0.9)
	var tw := create_tween().set_parallel()
	tw.tween_property(dim, "modulate:a", 1.0, 0.18)
	tw.tween_property(card, "offset_transform_scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("tick")
	return vb


func _close_dialog() -> void:
	if _dialog != null:
		var d := _dialog
		_dialog = null
		if not _dialog_quiet:
			Sfx.play("tock")
		_dialog_quiet = false
		var tw := create_tween()
		tw.tween_property(d, "modulate:a", 0.0, 0.15)
		tw.tween_callback(d.queue_free)
		if _state != "won":
			_maybe_peek_tip.call_deferred()


func _label(t: String, sz: int, col := Art.TEXT, bold := false, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", Art.bold())
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap, 0)
	return l


func _show_brief() -> void:
	_info_new = false
	if not Game.brief_seen(index):
		Game.mark_brief_seen(index)
	# The text scrolls when the card would be taller than the screen; the
	# button sits below the scrolling part so it can always be reached.
	var outer := _open_dialog(720)
	_dialog_quiet = true # the ? card closes without a sound
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	# not set to expand: the text keeps one width whether or not the scroll bar
	# shows, so its height cannot flip-flop with the bar
	scroll.add_child(vb)
	vb.add_child(_label("PUZZLE %d  /  %s" % [level.id, level.concept.to_upper()], 16, Art.ACCENT, true))
	vb.add_child(_label(level.title, 38, Art.TEXT, true))
	vb.add_child(Chips.rich(level.brief, 21, Color("c9d2e3"), 648))
	if not level.table.is_empty():
		# what the letters do, as a truth table (same look as the gates' tables)
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 16)
		var tt := _TruthTable.new()
		tt.heads = level.table.get("heads", [])
		tt.rows = level.table.get("rows", [])
		tt.cat_name = "memory" if level.is_memory() else "gate"
		for o in level.table.get("outs", []):
			tt.outs.append(int(o))
		trow.add_child(tt)
		if level.table.has("caption"):
			trow.add_child(Chips.rich(level.table["caption"], 17, Art.MUTED, 360))
		vb.add_child(trow)
	if level.sums != "":
		vb.add_child(Chips.rich(level.sums, 18, Art.MUTED, 648))
	for t in level.new_blocks:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var icon := _IconTile.new()
		icon.type = t
		row.add_child(icon)
		var gate: bool = t in _TruthTable.GATES
		var text_w := 420.0 if gate else 560.0
		var col := VBoxContainer.new()
		var head := Chips.rich("NEW %s  {%s}" % [BlockDefs.kind(t).to_upper(), t], 18, Art.CATS[BlockDefs.get_def(t)["cat"]].lightened(0.25), text_w)
		head.add_theme_font_override("normal_font", Art.bold())
		col.add_child(head)
		col.add_child(Chips.rich(BlockDefs.get_def(t)["desc"], 17, Art.MUTED, text_w))
		row.add_child(col)
		if gate:
			# a logic gate's whole behaviour fits in a little truth table
			var tt := _TruthTable.new()
			tt.type = t
			row.add_child(tt)
		vb.add_child(row)
	var go := PillButton.make("Let's build", "next", Vector2(240, 68), Art.ACCENT)
	go.text_color = Art.INK
	go.sound = "" # closing the card makes the sound
	go.pressed.connect(_close_dialog)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 14)
	hb.add_child(go)
	outer.add_child(hb)
	# a ScrollContainer has no height of its own: give it the text's height,
	# up to what the screen has room for. The text can grow once it is laid out.
	var fit := func():
		scroll.custom_minimum_size.y = Logic.brief_scroll_height(vb.get_combined_minimum_size().y, size.y)
	vb.minimum_size_changed.connect(fit)
	fit.call()


## Non-blocking result card over the board, with its own Next button (the
## Next in the top bar is unlocked too). A tap outside the card, or a new
## run, puts it away.
## A short list of beads in words, for the shortcut card.
func _beads_text(beads: Array) -> String:
	if beads.is_empty():
		return "nothing"
	if level.is_bits():
		# a row of bits reads as the bits themselves: 1001 0111
		var rows := PackedStringArray()
		for b in beads:
			var bead := b as Bead
			if not bead.is_row():
				rows.append(bead.describe())
				continue
			var word := ""
			for c in bead.cells:
				word += str(c["v"])
			rows.append(word)
		return ", ".join(rows)
	var parts := PackedStringArray()
	for b in beads:
		parts.append((b as Bead).describe())
	return "[" + ", ".join(parts) + "]"


func _show_win_banner(stars: int, used: int) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _pad(Art.stylebox(Art.PANEL, 22, Art.GOLD, 2, 18), 30, 18))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.offset_transform_enabled = true
	card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	card.accessibility_live = AccessibilityServer.LIVE_POLITE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	var shortcut: String = _result.get("shortcut", "")
	var title := _label("It works, but\u2026" if shortcut != "" else "Circuit complete!", 30, Art.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	if shortcut == "":
		var sr := _StarRow.new()
		sr.count = stars
		sr.custom_minimum_size = Vector2(0, 80)
		sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sr)
	var msg := "You used %d %s." % [used, level.part_word(used)]
	if shortcut != "":
		msg = "The %s match the goal, but this solution will not work in every circumstance. " % ("lamps" if level.is_power() else "beads")
		if _result.has("check"):
			var c: Dictionary = _result["check"]
			msg += "Given %s, it makes %s, where the goal would be %s. " % [_beads_text(c["source"]), _beads_text(c["output"]), _beads_text(c["goal"])]
		msg += level.shortcut_why(shortcut)
	elif stars < 3:
		msg += " Can you do it with %d or fewer for three stars?" % level.stars[0]
	else:
		msg += " Perfectly efficient!"
	if shortcut != "":
		pass
	elif level.chip != "":
		msg += " Your circuit is now a chip: a single %s chip that does all of this. %s" % [BlockDefs.get_def(level.chip)["name"], "You'll use it in Arithmetic." if level.pack == "gates" else "You'll use it in the last puzzle of this section."]
	if shortcut == "" and Game.is_pack_end(index):
		msg += " That's every puzzle in %s! Try another pack from the puzzle list." % LevelData.PACK_NAMES[level.pack]
	var ml := Chips.rich(msg, 17, Art.MUTED, 460, true)
	vb.add_child(ml)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var last := Game.is_pack_end(index)
	var tweak := PillButton.make("Keep building" if shortcut != "" else "Keep tweaking", "", Vector2(170, 52), Art.ACCENT if shortcut != "" else Art.PANEL_HI)
	if shortcut != "":
		tweak.text_color = Art.INK
	tweak.font_size = 17
	tweak.pressed.connect(_dismiss_win_banner)
	var nxt := PillButton.make("Levels" if last else "Next", "levels" if last else "next", Vector2(150, 52), Art.ACCENT)
	nxt.text_color = Art.INK
	nxt.font_size = 18
	nxt.pressed.connect(_go_next)
	row.add_child(tweak)
	if shortcut == "":
		row.add_child(nxt)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(gap)
	vb.add_child(row)
	add_child(card)
	card.reset_size()
	card.position = Vector2(tool_w + (size.x - tool_w) * 0.5 - card.size.x * 0.5, TOP + stage.strip_h + 30)
	card.modulate.a = 0.0
	card.offset_transform_scale = Vector2(0.85, 0.85)
	var tw := create_tween().set_parallel()
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_property(card, "offset_transform_scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_win_banner = card


class _IconTile extends Control:
	var type := ""

	func _init() -> void:
		custom_minimum_size = Vector2(64, 64)
		mouse_filter = Control.MOUSE_FILTER_PASS # lets a drag over it scroll the card

	func _draw() -> void:
		var cat: Color = Art.CATS[BlockDefs.get_def(type)["cat"]]
		Art.panel(self, Rect2(Vector2.ZERO, size), cat, 16)
		Art.draw_icon(self, type, size * 0.5, 36, Color.WHITE)


## Every input combination of a gate and what comes out, like the tables in
## textbooks: inputs on the left, the gate's output (highlighted) on the right.
class _TruthTable extends Control:
	const GATES := ["not", "and", "or", "xor", "nand", "nor"]
	const CW := 46.0
	const RH := 27.0
	var type := "" ## a gate type, or "" with heads and rows given directly
	var heads: Array = []
	var rows: Array = []
	var outs: Array = [] ## highlighted (output) columns; default: the last one
	var cat_name := "gate" ## colour for a table that isn't a gate's
	var _cw: Array = []

	func _ready() -> void:
		if type != "":
			var one_in := type == "not"
			heads = ["A", "OUT"] if one_in else ["A", "B", "OUT"]
			if one_in:
				for a in 2:
					rows.append([a, BlockDefs.gate(type, a, 0)])
			else:
				for a in 2:
					for b in 2:
						rows.append([a, b, BlockDefs.gate(type, a, b)])
		if outs.is_empty():
			outs = [heads.size() - 1]
		# columns are CW wide, wider for words like "keeps"
		for c in heads.size():
			var w := CW
			for r in rows:
				w = maxf(w, Art.text_width(_cell(r[c]), 16, Art.bold()) + 22.0)
			_cw.append(w)
		custom_minimum_size = Vector2(_x(heads.size()) + 4, RH * (rows.size() + 1) + 4)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_PASS # lets a drag over it scroll the card

	func _x(c: int) -> float:
		var x := 2.0
		for k in c:
			x += _cw[k]
		return x

	## The word a column belongs to: "A" for A1, "" for a head with no number.
	static func _word(head: String) -> String:
		var i := head.length()
		while i > 0 and head[i - 1] >= "0" and head[i - 1] <= "9":
			i -= 1
		return head.substr(0, i) if i > 0 and i < head.length() else ""

	## True when column c sits in a word of two or more columns.
	func _word_run(c: int) -> bool:
		var g := _word(str(heads[c]))
		if g == "":
			return false
		return (c > 0 and _word(str(heads[c - 1])) == g) or (c + 1 < heads.size() and _word(str(heads[c + 1])) == g)

	static func _cell(v) -> String:
		return str(v) if typeof(v) == TYPE_STRING else str(int(v))

	func _draw() -> void:
		var cat: Color = Art.CATS[BlockDefs.get_def(type)["cat"] if type != "" else cat_name]
		var w: float = _x(heads.size()) - 2.0
		var h := RH * (rows.size() + 1)
		Art.panel(self, Rect2(2, 2, w, h), Art.BG, 8, Art.PANEL_LINE, 1)
		var o0: int = outs.min()
		var o1: int = outs.max()
		Art.panel(self, Rect2(_x(o0), 2, _x(o1 + 1) - _x(o0), h), Color(cat, 0.22), 8)
		for c in heads.size():
			var x: float = _x(c) + _cw[c] * 0.5
			Art.text(self, Vector2(x, 2 + RH * 0.5), str(heads[c]), 13, cat.lightened(0.3) if c in outs else Art.MUTED, 0, Art.bold())
		draw_line(Vector2(2, 2 + RH), Vector2(2 + w, 2 + RH), Art.PANEL_LINE, 1.0)
		# a faint rule between words: A1 A0 | B1 B0 | S2 S1 S0
		for c in range(1, heads.size()):
			var g0 := _word(str(heads[c - 1]))
			var g1 := _word(str(heads[c]))
			if g0 != g1 and (g0 != "" or g1 != "") and (g0 != "" and g1 != "" or _word_run(c - 1) or _word_run(c)):
				draw_line(Vector2(_x(c), 6), Vector2(_x(c), h - 2), Color(Art.MUTED, 0.45), 1.0)
		for r in rows.size():
			var y := 2 + RH * (r + 1.5)
			for c in heads.size():
				var v = rows[r][c]
				var word := typeof(v) == TYPE_STRING
				# "on" and "off" are coloured like 1 and 0
				var one: bool = (not word and int(v) == 1) or (word and str(v) == "on")
				var plain: bool = word and str(v) != "off"
				Art.text(self, Vector2(_x(c) + _cw[c] * 0.5, y), _cell(v), 16, Art.GOLD if one else (Art.TEXT if plain else Art.MUTED), 0, Art.bold())


class _StarRow extends Control:
	var count := 0
	var t := 0.0
	var _played := 0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 110)

	func _process(delta: float) -> void:
		t += delta
		var shown := int(t / 0.35)
		if shown > _played and _played < count:
			_played += 1
			# every pass rings its stars on the marimba: C, then E, then G
			Sfx.play("star_%d" % _played)
		queue_redraw()

	func _draw() -> void:
		for k in 3:
			var c := Vector2(size.x * 0.5 + (k - 1) * 96, 56 - (14 if k == 1 else 0))
			var appear := clampf((t - k * 0.35) / 0.3, 0.0, 1.0)
			var on := k < count and appear > 0.0
			var sc := 1.0
			if on:
				sc = 1.0 + 0.4 * sin(appear * PI) * (1.0 - appear * 0.5)
			Art.draw_star(self, c, 38 * sc if on else 38, on)
