class_name LevelSelect
extends Control
## Grid of puzzle cards for the chosen pack, with a row of tabs to switch pack.

var main
var _cards: Array = []
var _back: PillButton
var _x0 := 0.0
var _reset: PillButton
var _sound: PillButton
var _reset_armed := 0.0
var _intro: IntroCard = null ## the subject card, while one is open

const SECTION_Y := 128.0
const COLS := 6
const SECTIONS := {
	"logic": ["BASICS: DECISIONS, LOOPS AND ORDER", "DATA: LISTS, DICTIONARIES AND CLASSES"],
	"gates": ["GATES: NOT, AND, OR, AND ADDING IN BINARY"],
	"memory": ["MEMORY: LATCHES, FLIP-FLOPS AND COUNTERS"],
	"power": ["CIRCUITS: BULBS, SWITCHES, OHMS, RELAYS AND TRANSISTORS"],
	"mill": ["ARITHMETIC: BINARY NUMBERS, ADDING AND SUBTRACTING WITH CHIPS"],
	"relay": ["SWITCHING: GATES BUILT FROM RELAYS AND TRANSISTORS"],
}
var _tab_rects := {} # pack -> Rect2
var _section_rects := {} # section index -> Rect2 (tap to reopen its intro card)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_back = PillButton.make("", "back", Vector2(64, 60))
	_back.pressed.connect(func(): main.show_title())
	add_child(_back)
	_reset = PillButton.make("Reset", "reset", Vector2(120, 44))
	_reset.font_size = 16
	_reset.accessibility_name = "Reset progress"
	_reset.accessibility_description = "Clears every star so all puzzles start locked again"
	_reset.pressed.connect(_on_reset)
	add_child(_reset)
	_sound = PillButton.make_sound_toggle(Vector2(52, 44))
	add_child(_sound)
	for i in Game.levels.size():
		var c := LevelCard.new()
		c.index = i
		c.pressed.connect(_on_card)
		add_child(c)
		_cards.append(c)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_back.position = Vector2(20, 14)
	_reset.position = Vector2(size.x - 40 - _reset.size.x, 70)
	_sound.position = Vector2(_reset.position.x - 10 - _sound.size.x, 70)
	var gap := 12.0
	var cw := minf(204.0, (size.x - 60.0 - (COLS - 1) * gap) / COLS)
	var ch := 112.0
	var total_w := COLS * cw + (COLS - 1) * gap
	var x0 := (size.x - total_w) * 0.5
	_x0 = x0
	var pack := Game.current_pack
	for i in _cards.size():
		var c: LevelCard = _cards[i]
		c.size = Vector2(cw, ch)
		var lvl: LevelData = Game.level(i)
		c.visible = lvl.pack == pack
		if not c.visible:
			continue
		# each section starts on a new row, under its header
		var sec := 0
		var local := lvl.id - 1
		if pack == "logic" and lvl.id >= LevelData.OPEN_TOOLBOX_FROM:
			sec = 1
			local = lvl.id - LevelData.OPEN_TOOLBOX_FROM
		var y := _section_y(sec) + 26.0 + (local / COLS) * (ch + gap)
		c.position = Vector2(x0 + (local % COLS) * (cw + gap), y)


## Rows of cards in the first section decide where the second one starts.
func _section_y(sec: int) -> float:
	if sec == 0:
		return SECTION_Y
	var rows := ceili((LevelData.OPEN_TOOLBOX_FROM - 1) / float(COLS))
	return SECTION_Y + 26.0 + rows * (112.0 + 12.0) + 10.0


func _on_card(i: int) -> void:
	if Game.is_unlocked(i):
		main.show_puzzle(i)
	else:
		Sfx.play("error")


## Wipes stars across every puzzle, so it asks once more before acting.
func _on_reset() -> void:
	if _reset_armed > 0.0:
		_reset_armed = 0.0
		_reset.set_label("Reset", "reset")
		Game.reset_progress()
		Sfx.play("delete")
		for c in _cards:
			c.queue_redraw()
		queue_redraw()
	else:
		_reset_armed = 2.5
		_reset.set_label("Sure?", "reset")
		Sfx.play("tap")


func _process(delta: float) -> void:
	if _reset_armed > 0.0:
		_reset_armed -= delta
		if _reset_armed <= 0.0:
			_reset.set_label("Reset", "reset")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		for pack in _tab_rects:
			if (_tab_rects[pack] as Rect2).has_point(e.position) and pack != Game.current_pack:
				show_pack(pack)
				accept_event()
				return
		for k in _section_rects:
			if (_section_rects[k] as Rect2).has_point(e.position):
				show_intro(k)
				accept_event()
				return


func show_intro(section: int) -> void:
	var subj := LevelData.subject_for(Game.current_pack, section)
	if subj.is_empty():
		return
	if _intro != null:
		return
	Sfx.play("tap")
	_intro = IntroCard.make(subj)
	add_child(_intro)
	_intro.closed.connect(func(): _intro = null)


func show_pack(pack: String) -> void:
	Game.current_pack = pack
	Sfx.play("tap")
	_layout()
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Android's Back button does what Esc does (quit_on_go_back is off)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and main != null and main.current == self:
		_cancel()


## Esc and Back: close an open intro card, or else go to the title screen.
func _cancel() -> void:
	if _intro != null:
		_intro.close()
	else:
		main.show_title()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.BG)
	Art.text(self, Vector2(100, 44), "Choose a puzzle", 30, Art.TEXT, -1, Art.bold())
	var pack := Game.current_pack
	var total := "%d / %d" % [Game.pack_stars(pack), Game.pack_indexes(pack).size() * 3]
	Art.text(self, Vector2(size.x - 40, 44), total, 22, Art.GOLD, 1, Art.bold())
	Art.draw_star(self, Vector2(size.x - 40 - Art.text_width(total, 22, Art.bold()) - 22, 44), 13, true)
	var secs: Array = SECTIONS[pack]
	_section_rects.clear()
	for k in secs.size():
		var y := _section_y(k)
		Art.text(self, Vector2(_x0 + 4, y + 10), secs[k], 13, Art.ACCENT, -1, Art.bold())
		# a little (i): tap the heading to read the subject's intro card again
		var tw := Art.text_width(secs[k], 13, Art.bold())
		var ic := Vector2(_x0 + 4 + tw + 16, y + 10)
		draw_circle(ic, 9, Art.ACCENT, false, 2.0, true)
		Art.text(self, ic + Vector2(0, 1), "i", 13, Art.ACCENT, 0, Art.bold())
		_section_rects[k] = Rect2(_x0, y - 6, tw + 34, 32)
	# one tab per pack: packs are never mixed in one puzzle
	var x := 104.0
	_tab_rects.clear()
	for p in LevelData.PACKS:
		var label: String = LevelData.PACK_NAMES[p]
		var tw := Art.text_width(label, 18, Art.bold()) + 44.0
		var r := Rect2(x, 70, tw, 44)
		_tab_rects[p] = r
		if p == pack:
			Art.panel(self, r, Art.ACCENT, 22)
			Art.text(self, r.get_center(), label, 18, Art.INK, 0, Art.bold())
		else:
			Art.panel(self, r, Art.PANEL, 22, Art.PANEL_LINE, 2)
			Art.text(self, r.get_center(), label, 18, Art.MUTED, 0, Art.bold())
		x += tw + 14.0


class LevelCard extends Control:
	signal pressed(i: int)
	var index := 0
	var _down := false
	var _hover := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		offset_transform_enabled = true
		offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		accessibility_name = "Puzzle %d: %s" % [Game.level(index).id, Game.level(index).title]
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				create_tween().tween_property(self, "offset_transform_scale", Vector2(0.95, 0.95), 0.1)
			elif _down:
				_down = false
				create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "offset_transform_scale", Vector2.ONE, 0.25)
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
		Art.panel(self, r, col, 16, Color(border, 0.8 if open else 0.3), 2, 6 if open else 0)
		if not open:
			Art.draw_ui_icon(self, "lock", size * 0.5 - Vector2(0, 10), 30, Art.PANEL_LINE)
			Art.text(self, Vector2(size.x * 0.5, size.y - 22), "Puzzle %d" % lvl.id, 14, Art.PANEL_LINE.lightened(0.15), 0, Art.bold())
			return
		Art.text(self, Vector2(16, 26), str(lvl.id), 26, Art.TEXT, -1, Art.bold())
		# a few beads from the puzzle as a preview
		var src := lvl.source_preview()
		for k in mini(src.size(), 5):
			var b: Bead = src[k]
			if b.is_row():
				# a wide row shrinks to stay inside the card's top-right corner
				var br := minf(8.0, 8.0 * (size.x - 70.0) / maxf(1.0, Art.row_size(b.cells.size(), 8.0).x))
				Art.draw_bead(self, Vector2(size.x - 14 - Art.row_size(b.cells.size(), br).x * 0.5, 24), b, br)
				break
			Art.draw_bead(self, Vector2(size.x - 22 - k * 15, 24), b, 7)
		Art.text(self, Vector2(16, 56), lvl.title, 17, Art.TEXT, -1, Art.bold())
		Art.text(self, Vector2(16, 76), lvl.concept, BlockNode._fit(lvl.concept, 12, size.x - 24), Art.MUTED, -1)
		for k in 3:
			Art.draw_star(self, Vector2(24 + k * 22, size.y - 16), 8, k < stars)
