class_name PillButton
extends Control
## A large, touch-friendly rounded button drawn in vector, with a squash
## animation on press and a click sound.

signal pressed

var text := ""
var icon := ""
var color := Art.PANEL_HI
var text_color := Art.TEXT
var font_size := 22

## Looks greyed out but still takes taps (to explain why it's locked).
var locked := false:
	set(v):
		locked = v
		queue_redraw()
## Small progress dots along the bottom edge: x filled out of y. Hidden when y is 0.
var pips := Vector2i.ZERO:
	set(v):
		pips = v
		queue_redraw()

## The sound of a press: "" for none. Buttons that turn something on or open
## it use "tick"; ones that turn off, clear or close use "tock".
var sound := "click"

var _down := false
var _hover := false
var _tween: Tween


static func make(t: String, ic: String, min_size: Vector2, col := Art.PANEL_HI) -> PillButton:
	var b := PillButton.new()
	b.text = t
	b.icon = ic
	b.color = col
	b.custom_minimum_size = min_size
	b.size = min_size
	return b


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	# Godot 4.7 offset transform: the press squash is drawn around the centre
	# and never disturbs the container the button sits in.
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	if accessibility_name == "":
		accessibility_name = text if text != "" else icon.capitalize()
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func set_label(t: String, ic := "") -> void:
	text = t
	accessibility_name = t
	if ic != "":
		icon = ic
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_squash(0.93)
			accept_event()
		elif _down:
			_down = false
			_squash(1.0)
			accept_event()
			if Rect2(Vector2.ZERO, size).has_point(e.position):
				if sound != "":
					Sfx.play(sound)
				pressed.emit()


## A speaker button that turns sound on and off, remembered between visits.
static func make_sound_toggle(sz: Vector2) -> PillButton:
	var b := make("", "sound" if Sfx.enabled else "mute", sz)
	b.accessibility_name = "Sound"
	b.accessibility_description = "Turns the game's sound on or off"
	b.sound = ""
	b.pressed.connect(func():
		if Sfx.enabled:
			Sfx.play("tock") # heard before the sound goes off
		Sfx.enabled = not Sfx.enabled
		b.set_label("", "sound" if Sfx.enabled else "mute")
		b.accessibility_name = "Sound " + ("on" if Sfx.enabled else "off")
		Game.save_settings()
		if Sfx.enabled:
			Sfx.play("tick"))
	return b


## A quick springy pop to draw the eye (for example when the hint unlocks).
func bump(amount := 1.15) -> void:
	if _tween:
		_tween.kill()
	offset_transform_scale = Vector2(amount, amount)
	_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.6)


func _squash(target: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_scale", Vector2(target, target), 0.12 if target < 1.0 else 0.22)
	queue_redraw()


func _draw() -> void:
	var col := color
	if locked:
		col = Color(col, 0.45)
	elif _down:
		col = col.darkened(0.12)
	elif _hover:
		col = col.lightened(0.08)
	var r := Rect2(Vector2.ZERO, size)
	Art.panel(self, r, col, minf(18.0, size.y * 0.5), Color(1, 1, 1, 0.07), 1, 6)
	var tc := Color(text_color, 0.45 if locked else 1.0)
	var isz := minf(size.y * 0.42, 30.0)
	var tw := Art.text_width(text, font_size, Art.bold()) if text != "" else 0.0
	var gap := 10.0 if (text != "" and icon != "") else 0.0
	var total := (isz if icon != "" else 0.0) + gap + tw
	var x := size.x * 0.5 - total * 0.5
	if icon != "":
		Art.draw_ui_icon(self, icon, Vector2(x + isz * 0.5, size.y * 0.5), isz, tc)
		x += isz + gap
	if text != "":
		Art.text(self, Vector2(x, size.y * 0.5), text, font_size, tc, -1, Art.bold())
	if pips.y > 0:
		var step := 9.0
		var x0 := size.x * 0.5 - (pips.y - 1) * step * 0.5
		for k in pips.y:
			var c := Vector2(x0 + k * step, size.y - 5)
			if k < pips.x:
				draw_circle(c, 2.5, Art.GOLD, true, -1.0, true)
			else:
				draw_arc(c, 2.5, 0, TAU, 16, Color(Art.TEXT, 0.4), 1.5, true)
