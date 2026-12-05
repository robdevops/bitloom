extends Control
## Root: owns the current screen and fades between them.

var current: Control = null
var _fader: ColorRect


func _ready() -> void:
	var th := Theme.new()
	th.default_font = Art.font()
	th.default_font_size = 22
	th.set_color("font_color", "Label", Art.TEXT)
	get_window().theme = th
	get_window().min_size = Vector2i(960, 540)
	_fader = ColorRect.new()
	_fader.color = Art.BG
	_fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fader)
	show_title()


func show_title() -> void:
	var s := TitleScreen.new()
	s.main = self
	_swap(s)


func show_levels() -> void:
	var s := LevelSelect.new()
	s.main = self
	_swap(s)


func show_puzzle(i: int) -> void:
	var s := Puzzle.new()
	s.setup(self, i)
	_swap(s)


func _swap(screen: Control) -> void:
	var old := current
	current = screen
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fader.modulate.a = 1.0 if old == null else _fader.modulate.a
	var tw := create_tween()
	if old != null:
		_fader.mouse_filter = Control.MOUSE_FILTER_STOP
		tw.tween_property(_fader, "modulate:a", 1.0, 0.14)
		tw.tween_callback(old.queue_free)
	tw.tween_callback(func():
		add_child(screen)
		move_child(_fader, -1))
	tw.tween_property(_fader, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func(): _fader.mouse_filter = Control.MOUSE_FILTER_IGNORE)
