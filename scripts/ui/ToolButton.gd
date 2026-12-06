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
	set_side(70.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = Chips.plain(BlockDefs.get_def(t)["desc"])
	accessibility_name = BlockDefs.get_def(t)["name"] + " " + BlockDefs.kind(t)
	accessibility_description = tooltip_text
	# Godot 4.7 offset transform: squash the tile without moving its layout box.
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)


func set_side(s: float) -> void:
	custom_minimum_size = Vector2(s, s)
	size = custom_minimum_size
	queue_redraw()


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
	_tween.tween_property(self, "offset_transform_scale", Vector2(target, target), 0.15)


func _draw() -> void:
	var def := BlockDefs.get_def(type)
	var cat: Color = Art.CATS[def["cat"]]
	var alpha := 1.0 if remaining > 0 else 0.4
	var k := size.x / 70.0
	var r := Rect2(Vector2.ZERO, size)
	Art.panel(self, r, Color(Art.PANEL_HI, alpha), 12 * k, Color(cat, 0.5 * alpha), 2, 4)
	var tile := Rect2(size.x * 0.5 - 19 * k, 8 * k, 38 * k, 35 * k)
	Art.panel(self, tile, Color(cat, alpha), 9 * k)
	Art.draw_icon(self, type, tile.get_center(), 20 * k * Art.icon_scale(type), Color(1, 1, 1, alpha), 2.6 * k)
	var name: String = def["name"]
	Art.text(self, Vector2(size.x * 0.5, 56 * k), name, BlockNode._fit(name, int(12 * k), size.x - 6), Color(Art.TEXT, alpha), 0, Art.bold())
	# remaining badge (hidden when the level allows any number)
	if remaining >= LevelData.UNLIMITED - 50:
		return
	var bc := Vector2(size.x - 9, 9)
	draw_circle(bc, 9.5, Art.ACCENT if remaining > 0 else Art.PANEL_LINE, true, -1.0, true)
	Art.text(self, bc, str(remaining), 11, Art.INK if remaining > 0 else Art.MUTED, 0, Art.bold())
