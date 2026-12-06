class_name TitleScreen
extends Control
## Title screen with a looping circuit of beads behind the logo.

var main
var _t := 0.0
var _play: PillButton
var _sound: PillButton
var _beads: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_play = PillButton.make("Play", "play", Vector2(280, 84), Art.ACCENT)
	_play.text_color = Art.INK
	_play.font_size = 30
	_play.pressed.connect(func(): main.show_levels())
	add_child(_play)
	_sound = PillButton.make_sound_toggle(Vector2(72, 64))
	add_child(_sound)
	for c in ["r", "o", "y", "g", "c", "b", "p", "r", "y", "b", "g", "p"]:
		_beads.append(Bead.parse(c))
	resized.connect(_layout)
	_layout()


func _notification(what: int) -> void:
	# Android's Back button leaves the game from here (quit_on_go_back is off,
	# so the other screens can use Back to go back)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and main != null and main.current == self:
		get_tree().quit()


func _layout() -> void:
	_play.position = Vector2(size.x * 0.5 - _play.size.x * 0.5, size.y * 0.66)
	_sound.position = Vector2(size.x - _sound.size.x - 20, size.y - _sound.size.y - 20)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _path_point(k: float) -> Vector2:
	# a long figure-of-eight circuit across the screen
	var a := k * TAU
	return Vector2(size.x * 0.5 + cos(a) * size.x * 0.4, size.y * 0.42 + sin(a * 2.0) * size.y * 0.22)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.BG)
	var g := 32.0
	var y := g
	while y < size.y:
		var x := g
		while x < size.x:
			draw_rect(Rect2(x - 1.5, y - 1.5, 3, 3), Art.DOT)
			x += g
		y += g
	# circuit
	var pts := PackedVector2Array()
	for i in 161:
		pts.append(_path_point(i / 160.0))
	draw_polyline(pts, Color(0, 0, 0, 0.5), 14.0, true)
	draw_polyline(pts, Art.WIRE, 8.0, true)
	draw_polyline(pts, Color(Art.WIRE_HOT, 0.15), 18.0, true)
	for k in _beads.size():
		var p := _path_point(fmod(_t * 0.05 + k / float(_beads.size()), 1.0))
		Art.draw_bead(self, p, _beads[k], 20)
	# logo
	var c := Vector2(size.x * 0.5, size.y * 0.4)
	Art.panel(self, Rect2(c - Vector2(380, 92), Vector2(760, 184)), Color(Art.PANEL, 0.92), 32, Art.PANEL_LINE, 2, 22)
	Art.text(self, c + Vector2(0, -16), Art.GAME_TITLE, 84, Art.TEXT, 0, Art.bold())
	Art.text(self, c + Vector2(0, 52), "Wire circuits.  Build gates.  Sort the beads.", 24, Art.ACCENT)
	Art.text(self, Vector2(size.x * 0.5, size.y - 36), "Building blocks for the digital age: coding, logic gates and electronics.", 17, Art.MUTED)
