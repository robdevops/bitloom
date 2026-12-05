class_name ToolButton
extends Control
## A toolbar entry. Tap to drop the block onto the board; or drag it to
## the exact spot. Shows how many of this block are left.

signal empty_tapped(type: String)

var type := ""
var remaining := 0:
	set(v):
		remaining = v
		queue_redraw()
var stage # Stage

var _down := false
var _dragging := false
var _start := Vector2.ZERO
var _tween: Tween


func setup(t: String, s) -> void:
	type = t
	stage = s
	custom_minimum_size = Vector2(70, 70)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = BlockDefs.get_def(t)["desc"]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			if remaining <= 0 or stage.is_busy():
				Sfx.play("error")
				empty_tapped.emit(type)
				return
			_down = true
			_dragging = false
			_start = e.global_position
			_squash(0.9)
		elif _down:
			_down = false
			_squash(1.0)
			if _dragging:
				stage.end_new_drag(e.global_position)
			else:
				stage.add_block_auto(type)
	elif e is InputEventMouseMotion and _down:
		if not _dragging and e.global_position.distance_to(_start) > 12:
			_dragging = true
			Sfx.play("pickup")
			stage.begin_new_drag(type, e.global_position)
		if _dragging:
			stage.update_new_drag(e.global_position)


func _squash(target: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2(target, target), 0.15)


func _draw() -> void:
	var def := BlockDefs.get_def(type)
	var cat: Color = Art.CATS[def["cat"]]
	var alpha := 1.0 if remaining > 0 else 0.4
	var r := Rect2(Vector2.ZERO, size)
	Art.panel(self, r, Color(Art.PANEL_HI, alpha), 12, Color(cat, 0.5 * alpha), 2, 4)
	var tile := Rect2(size.x * 0.5 - 19, 8, 38, 35)
	Art.panel(self, tile, Color(cat, alpha), 9)
	Art.draw_icon(self, type, tile.get_center(), 20, Color(1, 1, 1, alpha), 2.4)
	Art.text(self, Vector2(size.x * 0.5, 56), def["name"], 12, Color(Art.TEXT, alpha), 0, Art.bold())
	# remaining badge
	var bc := Vector2(size.x - 9, 9)
	draw_circle(bc, 9.5, Art.ACCENT if remaining > 0 else Art.PANEL_LINE, true, -1.0, true)
	Art.text(self, bc, str(remaining), 11, Art.INK if remaining > 0 else Art.MUTED, 0, Art.bold())
