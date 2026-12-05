class_name Puzzle
extends Control
## One puzzle screen: top bar, toolbar of blocks, the Stage, and dialogs.

const TOP := 80.0
const TOOL_W := 132.0

var main # Main
var index := 0
var level: LevelData
var graph: CircuitGraph
var stage: Stage

var _tools: Array = [] # ToolButton
var _btn_back: PillButton
var _btn_run: PillButton
var _btn_speed: PillButton
var _btn_clear: PillButton
var _btn_hint: PillButton
var _btn_info: PillButton
var _state := "idle" # idle | running | done
var _clear_armed := 0.0
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _dialog: Control = null
var _result: Dictionary = {}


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

	for t in level.tool_types():
		var tb := ToolButton.new()
		tb.setup(t, stage)
		tb.empty_tapped.connect(_on_tool_empty)
		add_child(tb)
		_tools.append(tb)

	_btn_back = PillButton.make("", "back", Vector2(64, 60))
	_btn_back.pressed.connect(_go_back)
	_btn_info = PillButton.make("", "info", Vector2(64, 60))
	_btn_info.pressed.connect(func(): _show_brief())
	_btn_hint = PillButton.make("Hint", "hint", Vector2(120, 60))
	_btn_hint.pressed.connect(func(): toast(level.hint, 7.0))
	_btn_clear = PillButton.make("Clear", "clear", Vector2(124, 60))
	_btn_clear.pressed.connect(_on_clear)
	_btn_speed = PillButton.make("1x", "speed", Vector2(100, 60))
	_btn_speed.pressed.connect(_on_speed)
	_btn_run = PillButton.make("Run", "play", Vector2(150, 60), Art.ACCENT)
	_btn_run.text_color = Art.INK
	_btn_run.font_size = 24
	_btn_run.pressed.connect(_on_run)
	for b in [_btn_back, _btn_info, _btn_hint, _btn_clear, _btn_speed, _btn_run]:
		add_child(b)
	_update_speed_label()

	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", _pad(Art.stylebox(Color("232d42"), 16, Art.ACCENT, 2, 10), 22, 14))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = Label.new()
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.custom_minimum_size = Vector2(560, 0)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 20)
	_toast.add_child(_toast_label)
	_toast.modulate.a = 0.0
	add_child(_toast)

	resized.connect(_layout)
	_layout()
	_refresh_tools()
	_show_brief()


func _pad(sb: StyleBoxFlat, h: float, v: float) -> StyleBoxFlat:
	sb.content_margin_left = h
	sb.content_margin_right = h
	sb.content_margin_top = v
	sb.content_margin_bottom = v
	return sb


func _layout() -> void:
	var w := size.x
	var h := size.y
	stage.position = Vector2(TOOL_W, TOP)
	stage.size = Vector2(w - TOOL_W, h - TOP)
	stage.set_meta("base_x", TOOL_W)
	var y := TOP + 16.0
	for tb in _tools:
		tb.position = Vector2((TOOL_W - tb.size.x) * 0.5, y)
		y += tb.size.y + 14.0
	_btn_back.position = Vector2(14, 10)
	var x := w - 14.0
	for b in [_btn_run, _btn_speed, _btn_clear, _btn_hint, _btn_info]:
		x -= b.size.x
		b.position = Vector2(x, 10)
		x -= 10.0
	_toast.position = Vector2(TOOL_W + (w - TOOL_W) * 0.5 - _toast.size.x * 0.5, TOP + Stage.STRIP_H + 14)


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
	draw_rect(Rect2(0, TOP, TOOL_W, size.y - TOP), Art.BG)
	# title
	Art.text(self, Vector2(96, 30), "%d  %s" % [level.id, level.title], 26, Art.TEXT, -1, Art.bold())
	Art.text(self, Vector2(96, 58), level.concept, 16, Art.ACCENT, -1)
	# block count and star target, placed left of the buttons
	var used := graph.user_blocks().size()
	var right := _btn_info.position.x - 24.0
	var stars := level.star_rating(used) if level.stars[0] < 99 else 3
	var info := "Blocks: %d" % used
	Art.text(self, Vector2(right, 28), info, 18, Art.MUTED, 1, Art.bold())
	for k in 3:
		Art.draw_star(self, Vector2(right - 72 + k * 26, 56), 10, k < stars)
	# toolbar
	var tr := Rect2(10, TOP + 4, TOOL_W - 20, size.y - TOP - 14)
	Art.panel(self, tr, Color(Art.BAD, 0.25) if stage.trash_hover else Art.PANEL, 20, Art.BAD if stage.trash_hover else Art.PANEL_LINE, 2)
	if _tools.is_empty():
		Art.text(self, Vector2(TOOL_W * 0.5, TOP + 60), "no blocks", 15, Art.MUTED)
		Art.text(self, Vector2(TOOL_W * 0.5, TOP + 82), "needed!", 15, Art.MUTED)
	var trash_c := Vector2(TOOL_W * 0.5, size.y - 60)
	Art.draw_icon(self, "bin", trash_c, 30, Art.BAD if stage.trash_hover else Art.PANEL_LINE, 3.0)
	Art.text(self, trash_c + Vector2(0, 32), "drop to delete", 12, Art.BAD if stage.trash_hover else Art.MUTED)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if _dialog != null:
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
		toast("That's every %s this level allows. Delete one to move it." % BlockDefs.get_def(t)["name"])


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
		toast(_failure_reason(), 6.0)


func _failure_reason() -> String:
	var out: Array = _result["output"]
	var goal := level.goal
	if _result["dropped"] > 0:
		return "%d bead%s spilled out of an empty socket! Every bead needs a wire to follow. Use a Bin to throw beads away on purpose." % [_result["dropped"], "" if _result["dropped"] == 1 else "s"]
	if out.is_empty():
		return "No beads reached the GOAL. Is something wired into its socket?"
	for k in mini(out.size(), goal.size()):
		if (out[k] as Bead).key() != (goal[k] as Bead).key():
			return "So close! Slot %d got %s but the goal wants %s." % [k + 1, (out[k] as Bead).describe(), (goal[k] as Bead).describe()]
	if out.size() < goal.size():
		return "Only %d of %d goal slots were filled." % [out.size(), goal.size()]
	return "%d extra bead%s reached the goal." % [out.size() - goal.size(), "" if out.size() - goal.size() == 1 else "s"]


func _on_speed() -> void:
	Game.speed = {1.0: 2.0, 2.0: 4.0}.get(Game.speed, 1.0)
	if stage.runner != null:
		stage.runner.speed = Game.speed
	_update_speed_label()
	Game.save_settings()


func _update_speed_label() -> void:
	_btn_speed.set_label("%dx" % int(Game.speed))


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
	_toast_label.text = t
	_toast.reset_size()
	_layout()
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 0.0
	_toast.scale = Vector2(0.96, 0.96)
	_toast.pivot_offset = _toast.size * 0.5
	_toast_tween = create_tween()
	_toast_tween.set_parallel()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(secs)
	_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.4)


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
	card.pivot_offset = Vector2(width * 0.5, 200)
	card.scale = Vector2(0.9, 0.9)
	var tw := create_tween().set_parallel()
	tw.tween_property(dim, "modulate:a", 1.0, 0.18)
	tw.tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	var vb := _open_dialog(720)
	vb.add_child(_label("PUZZLE %d  /  %s" % [level.id, level.concept.to_upper()], 16, Art.ACCENT, true))
	vb.add_child(_label(level.title, 38, Art.TEXT, true))
	vb.add_child(_label(level.brief, 21, Color("c9d2e3"), false, 648))
	for t in level.new_blocks:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var icon := _IconTile.new()
		icon.type = t
		row.add_child(icon)
		var col := VBoxContainer.new()
		col.add_child(_label("NEW BLOCK: " + BlockDefs.get_def(t)["name"], 18, Art.CATS[BlockDefs.get_def(t)["cat"]].lightened(0.25), true))
		col.add_child(_label(BlockDefs.get_def(t)["desc"], 17, Art.MUTED, false, 560))
		row.add_child(col)
		vb.add_child(row)
	var go := PillButton.make("Let's build", "next", Vector2(240, 68), Art.ACCENT)
	go.text_color = Art.INK
	go.pressed.connect(_close_dialog)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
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
		var fin := _label("That's the whole logic pack! Gates and Electrics are coming next.", 18, Art.GOLD, true, 548)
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
