class_name Puzzle
extends Control
## One puzzle screen: top bar, toolbar of blocks, the Stage, and dialogs.

const TOP := 54.0
const TOOL_W_MIN := 90.0

var main # Main
var index := 0
var level: LevelData
var graph: CircuitGraph
var stage: Stage

var _tools: Array[ToolButton] = []
var tool_w := TOOL_W_MIN ## toolbar width: grows to two columns when there are many blocks
var _btn_back: PillButton
var _btn_run: PillButton
var _btn_clear: PillButton
var _btn_hint: PillButton
var _btn_info: PillButton
var _state := "idle" # idle | running | done
var _clear_armed := 0.0
var _toast: PanelContainer
var _toast_label: RichTextLabel
var _toast_tween: Tween
var _dialog: Control = null
var _result: Dictionary = {}
var _info_new := false # the ? button glows until a level's new blocks have been read about
var _tutorial: Tutorial = null


func setup(m, i: int) -> void:
	main = m
	index = i
	level = Game.level(i)
	graph = Game.load_board(i)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stage = Stage.new()
	add_child(stage)
	stage.setup(level, graph)
	stage.edited.connect(_on_edited)
	stage.message.connect(func(t): toast(t))
	stage.run_reset.connect(func(): _set_state("idle"))
	stage.edit_requested.connect(_edit_discard)

	for t in level.tool_types():
		var tb := ToolButton.new()
		tb.setup(t, stage)
		tb.empty_tapped.connect(_on_tool_empty)
		add_child(tb)
		_tools.append(tb)

	_btn_back = PillButton.make("", "back", Vector2(44, 40))
	_btn_back.pressed.connect(_go_back)
	_btn_info = PillButton.make("", "info", Vector2(44, 40))
	_btn_info.pressed.connect(func(): _show_brief())
	_btn_hint = PillButton.make("Hint", "hint", Vector2(84, 40))
	_btn_hint.pressed.connect(_on_hint)
	_btn_clear = PillButton.make("Clear", "clear", Vector2(88, 40))
	_btn_clear.pressed.connect(_on_clear)
	_btn_run = PillButton.make("Run", "play", Vector2(104, 40), Art.ACCENT)
	_btn_run.text_color = Art.INK
	_btn_run.font_size = 17
	_btn_run.pressed.connect(_on_run)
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
	if not Game.tutorial_done:
		show_tutorial.call_deferred()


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
	for b in [_btn_run, _btn_clear, _btn_hint, _btn_info]:
		x -= b.size.x
		b.position = Vector2(x, 7)
		x -= 8.0
	_toast.position = Vector2(tool_w + (w - tool_w) * 0.5 - _toast.size.x * 0.5, TOP + Stage.STRIP_H + 10)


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
	if _clear_armed > 0.0:
		_clear_armed -= delta
		if _clear_armed <= 0.0:
			_btn_clear.set_label("Clear")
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
	var used := graph.user_blocks().size()
	var right := _btn_info.position.x - 16.0
	var stars := level.star_rating(used) if level.stars[0] < 99 else 3
	var info := "Blocks: %d" % used
	Art.text(self, Vector2(right, 18), info, 13, Art.MUTED, 1, Art.bold())
	for k in 3:
		Art.draw_star(self, Vector2(right - 46 + k * 17, 38), 7, k < stars)
	if _info_new:
		var k := fmod(Time.get_ticks_msec() / 1000.0, 1.4) / 1.4
		var ir := Rect2(_btn_info.position, _btn_info.size)
		Art.panel(self, ir.grow(2 + 7 * k), Color(0, 0, 0, 0), 14 + 7 * k, Color(Art.ACCENT, 1.0 - k), 3)
	# toolbar
	var tr := Rect2(7, TOP + 3, tool_w - 14, size.y - TOP - 10)
	Art.panel(self, tr, Color(Art.BAD, 0.25) if stage.trash_hover else Art.PANEL, 14, Art.BAD if stage.trash_hover else Art.PANEL_LINE, 2)
	if _tools.is_empty():
		Art.text(self, Vector2(tool_w * 0.5, TOP + 40), "no blocks", 11, Art.MUTED)
		Art.text(self, Vector2(tool_w * 0.5, TOP + 55), "needed!", 11, Art.MUTED)
	var trash_c := Vector2(tool_w * 0.5, size.y - 40)
	Art.draw_icon(self, "bin", trash_c, 20, Art.BAD if stage.trash_hover else Art.PANEL_LINE, 3.0)
	Art.text(self, trash_c + Vector2(0, 21), "drop to delete", 9, Art.BAD if stage.trash_hover else Art.MUTED)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if _tutorial != null:
			_tutorial.close()
		elif _dialog != null:
			_close_dialog()
		else:
			_go_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


# ---------------------------------------------------------------- actions

func _on_edited() -> void:
	_refresh_tools()
	Game.save_board(index, graph)


func _refresh_tools() -> void:
	for tb in _tools:
		tb.remaining = int(level.tools.get(tb.type, 0)) - graph.count_type(tb.type)


func _on_tool_empty(t: String) -> void:
	if stage.is_busy():
		toast("Stop the run before adding blocks.")
	else:
		toast("That's every {%s} this level allows. Delete one to move it." % t)


func _on_run() -> void:
	match _state:
		"running", "done":
			stage.stop_run()
			Sfx.play("unplug")
			_set_state("idle")
		_:
			var res := stage.start_run(Game.speed)
			if res.has("error"):
				Sfx.play("error")
				toast("This circuit has a loop in it. Wires must flow from IN towards GOAL.")
				return
			_result = res
			_set_state("running")


func _set_state(s: String) -> void:
	_state = s
	match s:
		"idle":
			_btn_run.set_label("Run", "play")
			_btn_run.color = Art.ACCENT
		"running":
			_btn_run.set_label("Stop", "stop")
			_btn_run.color = Art.GOLD
		"done":
			_btn_run.set_label("Reset", "reset")
			_btn_run.color = Art.PANEL_LINE.lightened(0.2)
	_btn_run.text_color = Art.INK if s != "done" else Art.TEXT


func _on_finished() -> void:
	_set_state("done")
	if _result["success"]:
		var n := graph.user_blocks().size()
		var stars := level.star_rating(n)
		Game.set_stars(index, stars)
		Sfx.play("win")
		stage.confetti()
		get_tree().create_timer(0.7).timeout.connect(func(): _show_complete(stars, n))
	else:
		var was_locked := not Game.hint_unlocked(index)
		Game.add_fail(index)
		_update_hint()
		if was_locked and Game.hint_unlocked(index):
			toast(_failure_reason() + " The hint is now unlocked.", 7.0)
			_btn_hint.bump()
		else:
			toast(_failure_reason(), 6.0)


func _failure_reason() -> String:
	var out: Array = _result["output"]
	var goal := level.goal
	if out.is_empty():
		return "No beads reached the GOAL. Is something wired into its socket?"
	for k in mini(out.size(), goal.size()):
		if (out[k] as Bead).key() != (goal[k] as Bead).key():
			return "So close! Slot %d got %s but the goal wants %s." % [k + 1, (out[k] as Bead).describe(), (goal[k] as Bead).describe()]
	if out.size() < goal.size():
		return "Only %d of %d goal slots were filled." % [out.size(), goal.size()]
	return "%d extra bead%s reached the goal." % [out.size() - goal.size(), "" if out.size() - goal.size() == 1 else "s"]


func _on_hint() -> void:
	if Game.hint_unlocked(index):
		toast(level.hint, 7.0)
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
	if _clear_armed > 0.0:
		_clear_armed = 0.0
		_btn_clear.set_label("Clear")
		stage.stop_run()
		_set_state("idle")
		stage.clear_all()
	else:
		_clear_armed = 2.5
		_btn_clear.set_label("Sure?")


func _go_back() -> void:
	Game.save_board(index, graph)
	main.show_levels()


func toast(t: String, secs := 4.0) -> void:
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
	_toast_tween.chain().tween_interval(secs)
	_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.4)


# ---------------------------------------------------------------- discard editor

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
	done.pressed.connect(_close_dialog)
	hb.add_child(done)
	vb.add_child(hb)
	refresh.call()


# ---------------------------------------------------------------- tutorial

## Dims the screen and points at the main controls. Shown once, on the first
## puzzle opened, and again from the help card's "Show tips".
func show_tutorial() -> void:
	if _tutorial != null:
		return
	_layout()
	var w := size.x
	var h := size.y
	var cx := tool_w + (w - tool_w) * 0.5
	var src := stage.position + stage.src_port()
	var goal := stage.position + stage.goal_port()
	var goal_strip := Rect2(stage.position + Vector2(10, stage.size.y - Stage.STRIP_H), Vector2(stage.size.x - 20, Stage.STRIP_H - 6))
	var tool_r := Rect2(7, TOP + 3, tool_w - 14, minf(h - TOP - 10, 300))
	var run_r := Rect2(_btn_run.position, _btn_run.size)
	var info_r := Rect2(_btn_info.position, _btn_info.size)
	var mid_y := TOP + (h - TOP) * 0.5
	var tips := [
		{"holes": [[tool_r, 20]], "text": "Drag blocks from here onto the board",
			"box": Vector2(tool_w + 180, TOP + 150), "to": [Vector2(tool_r.end.x + 4, TOP + 80)]},
		{"holes": [[Rect2(src - Vector2(18, 18), Vector2(36, 36)), 18], [Rect2(goal - Vector2(18, 18), Vector2(36, 36)), 18]],
			"text": "Drag from one connector circle to another to lay a wire", "rings": [src, goal],
			"box": Vector2(cx + 200, mid_y + 40), "to": [src + Vector2(14, 14), goal + Vector2(14, -14)]},
		{"holes": [[goal_strip, 14]], "text": "Make the beads arrive in this order",
			"box": Vector2(cx - 300, goal_strip.position.y - 70), "to": [Vector2(cx - 300, goal_strip.position.y - 4)]},
		{"holes": [[run_r, 18]], "text": "Run to start the beads",
			"box": Vector2(run_r.get_center().x - 40, TOP + 110), "to": [Vector2(run_r.get_center().x, run_r.end.y + 4)]},
		{"holes": [[info_r, 18]], "text": "? for instructions",
			"box": Vector2(info_r.get_center().x - 60, TOP + 110), "to": [Vector2(info_r.get_center().x, info_r.end.y + 4)]},
	]
	_tutorial = Tutorial.new()
	add_child(_tutorial)
	_tutorial.size = size
	_tutorial.show_tips(tips, Vector2(cx - 260, mid_y + 40))
	_tutorial.closed.connect(func(): _tutorial = null; Game.finish_tutorial())


# ---------------------------------------------------------------- dialogs

func _open_dialog(width: float) -> VBoxContainer:
	_close_dialog()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	Sfx.play("whoosh", 1.4, -8.0)
	return vb


func _close_dialog() -> void:
	if _dialog != null:
		var d := _dialog
		_dialog = null
		var tw := create_tween()
		tw.tween_property(d, "modulate:a", 0.0, 0.15)
		tw.tween_callback(d.queue_free)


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
	if _info_new:
		_info_new = false
		Game.mark_brief_seen(index)
	var vb := _open_dialog(720)
	vb.add_child(_label("PUZZLE %d  /  %s" % [level.id, level.concept.to_upper()], 16, Art.ACCENT, true))
	vb.add_child(_label(level.title, 38, Art.TEXT, true))
	vb.add_child(Chips.rich(level.brief, 21, Color("c9d2e3"), 648))
	for t in level.new_blocks:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var icon := _IconTile.new()
		icon.type = t
		row.add_child(icon)
		var col := VBoxContainer.new()
		var head := Chips.rich("NEW BLOCK  {%s}" % t, 18, Art.CATS[BlockDefs.get_def(t)["cat"]].lightened(0.25), 560)
		head.add_theme_font_override("normal_font", Art.bold())
		col.add_child(head)
		col.add_child(Chips.rich(BlockDefs.get_def(t)["desc"], 17, Art.MUTED, 560))
		row.add_child(col)
		vb.add_child(row)
	var go := PillButton.make("Let's build", "next", Vector2(240, 68), Art.ACCENT)
	go.text_color = Art.INK
	go.pressed.connect(_close_dialog)
	var tips := PillButton.make("Show tips", "info", Vector2(200, 68))
	tips.pressed.connect(func(): _close_dialog(); show_tutorial())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 14)
	hb.add_child(tips)
	hb.add_child(go)
	vb.add_child(hb)


func _show_complete(stars: int, used: int) -> void:
	var vb := _open_dialog(620)
	var title := _label("Circuit complete!", 40, Art.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var sr := _StarRow.new()
	sr.count = stars
	vb.add_child(sr)
	var msg := "You used %d block%s." % [used, "" if used == 1 else "s"]
	if stars < 3:
		msg += " Can you do it with %d or fewer for three stars?" % level.stars[0]
	else:
		msg += " Perfectly efficient!"
	var ml := _label(msg, 20, Art.MUTED, false, 548)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ml)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	var lv := PillButton.make("Levels", "levels", Vector2(150, 68))
	lv.pressed.connect(_go_back)
	var again := PillButton.make("Tweak", "reset", Vector2(150, 68))
	again.pressed.connect(func(): _close_dialog(); stage.stop_run(); _set_state("idle"))
	hb.add_child(lv)
	hb.add_child(again)
	if index + 1 < Game.levels.size():
		var nx := PillButton.make("Next", "next", Vector2(170, 68), Art.ACCENT)
		nx.text_color = Art.INK
		nx.pressed.connect(func(): main.show_puzzle(index + 1))
		hb.add_child(nx)
	else:
		var fin := _label("That's the whole logic pack! Gates and Electronics are coming next.", 18, Art.GOLD, true, 548)
		fin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(fin)
	vb.add_child(hb)


class _IconTile extends Control:
	var type := ""

	func _init() -> void:
		custom_minimum_size = Vector2(64, 64)

	func _draw() -> void:
		var cat: Color = Art.CATS[BlockDefs.get_def(type)["cat"]]
		Art.panel(self, Rect2(Vector2.ZERO, size), cat, 16)
		Art.draw_icon(self, type, size * 0.5, 36, Color.WHITE)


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
			Sfx.play("star", 1.0 + 0.12 * _played)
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
