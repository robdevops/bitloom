class_name IntroCard
extends Control
## The card that opens a new subject (Coding, Data, Logic Gates, Electronics).
## Context comes first: what the player is really doing and what it's used
## for in the real world. Only then a line on how the puzzles work.
## Tap outside the card, or press Let's go, to close it.

signal closed

var subject: Dictionary
var _card: PanelContainer
var _closing := false


static func make(subj: Dictionary) -> IntroCard:
	var c := IntroCard.new()
	c.subject = subj
	return c


func _ready() -> void:
	Chips.terminals = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if get_parent() is Control:
		size = (get_parent() as Control).size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var sb := Art.stylebox(Art.PANEL, 26, Art.ACCENT, 2, 24)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	_card.add_theme_stylebox_override("panel", sb)
	_card.custom_minimum_size = Vector2(780, 0)
	center.add_child(_card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_card.add_child(vb)

	vb.add_child(_label("NEW SUBJECT", 14, Art.ACCENT, true))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(_label(str(subject.get("title", "")), 38, Art.TEXT, true))
	var tag := _label(str(subject.get("tagline", "")), 22, Art.MUTED)
	tag.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(tag)
	vb.add_child(head)
	_part(vb, "WHAT YOU'RE DOING", str(subject.get("doing", "")))
	_part(vb, "WHAT IT'S USED FOR", str(subject.get("used_for", "")))
	_part(vb, "HOW IT WORKS", str(subject.get("how", "")))
	var table: Dictionary = subject.get("table", {})
	if not table.is_empty():
		var tt := Puzzle._TruthTable.new()
		tt.heads = table.get("heads", [])
		tt.rows = table.get("rows", [])
		for o in table.get("outs", []):
			tt.outs.append(int(o))
		vb.add_child(tt)
	var learn: Array = subject.get("learn", [])
	if not learn.is_empty():
		var chips := ""
		for t in learn:
			chips += "{%s}  " % t
		vb.add_child(Chips.rich(chips.strip_edges(), 18, Art.TEXT, 708))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	var layer := _label(str(subject.get("layer", "")), 16, Art.MUTED, false, 440)
	layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(layer)
	var go := PillButton.make("Let's go", "next", Vector2(220, 64), Art.ACCENT)
	go.text_color = Art.INK
	go.sound = "" # close() makes the sound
	go.pressed.connect(close)
	foot.add_child(go)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	vb.add_child(gap)
	vb.add_child(foot)

	modulate.a = 0.0
	_card.offset_transform_enabled = true
	_card.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	# a long card is scaled down to fit the screen, never cut off
	var need := _card.get_combined_minimum_size()
	var fit := minf(1.0, minf((size.y - 24.0) / maxf(need.y, 1.0), (size.x - 24.0) / maxf(need.x, 1.0)))
	if fit < 1.0:
		# an over-tall card sits with its top at the screen's top edge: scale it
		# about a point that leaves an even margin above and below
		_card.offset_transform_pivot_ratio = Vector2(0.5, clampf(12.0 / maxf((1.0 - fit) * need.y, 1.0), 0.0, 0.5))
	_card.offset_transform_scale = Vector2(0.9, 0.9) * fit
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "offset_transform_scale", Vector2.ONE * fit, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("tick")


func _part(vb: VBoxContainer, heading: String, text: String) -> void:
	if text == "":
		return
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	vb.add_child(gap)
	vb.add_child(_label(heading, 13, Art.ACCENT, true))
	vb.add_child(Chips.rich(text, 19, Color("c9d2e3"), 708))


## A tap anywhere outside the card closes it.
func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
		accept_event()
		if not _card.get_global_rect().has_point(get_global_transform() * e.position):
			close()


func close() -> void:
	if _closing:
		return
	_closing = true
	Sfx.play("tock")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func(): closed.emit(); queue_free())


func _label(t: String, sz: int, col: Color, bold := false, wrap := 0.0) -> Label:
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
