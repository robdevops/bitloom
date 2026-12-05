class_name LevelSelect
extends Control
## Grid of puzzle cards for the logic pack, plus the (locked) other layers.

var main
var _cards: Array = []
var _back: PillButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_back = PillButton.make("", "back", Vector2(64, 60))
	_back.pressed.connect(func(): main.show_title())
	add_child(_back)
	for i in Game.levels.size():
		var c := LevelCard.new()
		c.index = i
		c.pressed.connect(_on_card)
		add_child(c)
		_cards.append(c)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_back.position = Vector2(20, 18)
	var cw := 196.0
	var ch := 176.0
	var gap := 22.0
	var cols := 5
	var total_w := cols * cw + (cols - 1) * gap
	var x0 := (size.x - total_w) * 0.5
	var y0 := 196.0
	for i in _cards.size():
		var c: LevelCard = _cards[i]
		c.size = Vector2(cw, ch)
		c.pivot_offset = c.size * 0.5
		c.position = Vector2(x0 + (i % cols) * (cw + gap), y0 + (i / cols) * (ch + gap))


func _on_card(i: int) -> void:
	if Game.is_unlocked(i):
		main.show_puzzle(i)
	else:
		Sfx.play("error")


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		main.show_title()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.BG)
	Art.text(self, Vector2(104, 48), "Choose a puzzle", 34, Art.TEXT, -1, Art.bold())
	Art.text(self, Vector2(size.x - 40, 48), "%d / %d" % [Game.total_stars(), Game.levels.size() * 3], 24, Art.GOLD, 1, Art.bold())
	Art.draw_star(self, Vector2(size.x - 40 - Art.text_width("%d / %d" % [Game.total_stars(), Game.levels.size() * 3], 24, Art.bold()) - 24, 48), 14, true)
	# the three layers: one pack per layer, never mixed in one puzzle
	var tabs := [["Coding", true], ["Logic Gates", false], ["Electronics", false]]
	var x := 104.0
	for tab in tabs:
		var label: String = tab[0]
		var tw := Art.text_width(label, 20, Art.bold()) + (44.0 if tab[1] else 110.0)
		var r := Rect2(x, 100, tw, 52)
		if tab[1]:
			Art.panel(self, r, Art.ACCENT, 26)
			Art.text(self, r.get_center(), label, 20, Art.INK, 0, Art.bold())
		else:
			Art.panel(self, r, Art.PANEL, 26, Art.PANEL_LINE, 2)
			Art.text(self, Vector2(r.position.x + 22, r.get_center().y), label, 20, Art.MUTED, -1, Art.bold())
			Art.panel(self, Rect2(r.end.x - 72, r.position.y + 13, 58, 26), Art.PANEL_HI, 13)
			Art.text(self, Vector2(r.end.x - 43, r.get_center().y), "SOON", 13, Art.MUTED, 0, Art.bold())
		x += tw + 14.0


class LevelCard extends Control:
	signal pressed(i: int)
	var index := 0
	var _down := false
	var _hover := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				create_tween().tween_property(self, "scale", Vector2(0.95, 0.95), 0.1)
			elif _down:
				_down = false
				create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector2.ONE, 0.25)
				if Rect2(Vector2.ZERO, size).has_point(e.position):
					if Game.is_unlocked(index):
						Sfx.play("click")
					pressed.emit(index)
			accept_event()

	func _draw() -> void:
		var lvl: LevelData = Game.level(index)
		var open := Game.is_unlocked(index)
		var stars := Game.get_stars(index)
		var r := Rect2(Vector2.ZERO, size)
		var col := Art.PANEL if open else Color("161c28")
		if _hover and open:
			col = col.lightened(0.06)
		var border := Art.GOLD if stars == 3 else (Art.ACCENT if open and stars == 0 else Art.PANEL_LINE)
		Art.panel(self, r, col, 22, Color(border, 0.8 if open else 0.3), 2, 8 if open else 0)
		if not open:
			Art.draw_ui_icon(self, "lock", size * 0.5 - Vector2(0, 12), 44, Art.PANEL_LINE)
			Art.text(self, Vector2(size.x * 0.5, size.y - 36), "Puzzle %d" % (index + 1), 16, Art.PANEL_LINE.lightened(0.15), 0, Art.bold())
			return
		Art.text(self, Vector2(22, 40), str(index + 1), 40, Art.TEXT, -1, Art.bold())
		# a few beads from the puzzle as a preview
		var src := lvl.source_preview()
		for k in mini(src.size(), 5):
			var b: Bead = src[k]
			if b.is_row():
				Art.draw_bead(self, Vector2(size.x - 44, 32 + k * 4), b, 9)
				break
			Art.draw_bead(self, Vector2(size.x - 26 - k * 17, 34), b, 8)
		Art.text(self, Vector2(22, 92), lvl.title, 19, Art.TEXT, -1, Art.bold())
		Art.text(self, Vector2(22, 118), lvl.concept, 13, Art.MUTED, -1)
		for k in 3:
			Art.draw_star(self, Vector2(32 + k * 30, size.y - 26), 12, k < stars)
