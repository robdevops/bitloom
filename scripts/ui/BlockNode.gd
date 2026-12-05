class_name BlockNode
extends Control
## The visual for one placed block. Input is handled centrally by Stage;
## this node only draws itself and animates.

const W := 232.0
const H := 108.0

var id := ""
var type := ""
var param := ""
var flash := 0.0
var lifted := false
var doomed := false # being dragged over the toolbar to delete
var _tween: Tween


static func size_for(t: String) -> Vector2:
	return Vector2(170, H) if t == "bin" else Vector2(W, H)


func setup(_id: String, _type: String, _param: String) -> void:
	id = _id
	type = _type
	param = _param
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = size_for(type)
	pivot_offset = size * 0.5


func port_local(is_input: bool, idx: int) -> Vector2:
	var n := BlockDefs.n_in(type) if is_input else BlockDefs.n_out(type)
	return Vector2(size.x * (idx + 1) / float(n + 1), 0.0 if is_input else size.y)


func chip_rect() -> Rect2:
	if not BlockDefs.has_params(type):
		return Rect2()
	return Rect2(78, 52, size.x - 90, 36)


func set_param(p: String) -> void:
	param = p
	bump(1.08)
	queue_redraw()


func pulse() -> void:
	flash = 1.0
	bump(1.06)


func bump(amount := 1.1) -> void:
	if _tween:
		_tween.kill()
	scale = Vector2(amount, amount)
	_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.45)


func land() -> void:
	if _tween:
		_tween.kill()
	scale = Vector2(1.08, 0.9)
	_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.5)


func pop_in() -> void:
	scale = Vector2(0.3, 0.3)
	modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.35)
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)


func vanish() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "scale", Vector2(0.2, 0.2), 0.22)
	_tween.tween_property(self, "modulate:a", 0.0, 0.22)
	_tween.chain().tween_callback(queue_free)


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 2.5)
		queue_redraw()


func _draw() -> void:
	var def := BlockDefs.get_def(type)
	var cat: Color = Art.CATS[def["cat"]]
	var r := Rect2(Vector2.ZERO, size)
	var body := Art.PANEL.lerp(Art.BAD.darkened(0.4), 0.6) if doomed else Art.PANEL
	if lifted:
		body = body.lightened(0.05)
	Art.panel(self, r, body, 18, cat.darkened(0.15).lerp(Color.WHITE, flash * 0.6), 2 + int(flash * 2.0), 16 if lifted else 8)
	# icon tile
	var tile := Rect2(12, 24, 56, 60)
	Art.panel(self, tile, cat, 14)
	Art.draw_icon(self, type, tile.get_center(), 34, Color.WHITE)
	# name
	var has_chip := BlockDefs.has_params(type)
	var name_y := 34.0 if has_chip else 44.0
	Art.text(self, Vector2(80, name_y), def["name"], 22, Art.TEXT, -1, Art.bold())
	if has_chip:
		var cr := chip_rect()
		Art.panel(self, cr, Art.PANEL_HI, 10, Art.PANEL_LINE, 1)
		var lab := BlockDefs.param_label(param)
		var tx := cr.position.x + 10
		if lab[1] != "":
			draw_circle(Vector2(tx + 8, cr.get_center().y), 8, Art.bead_color(lab[1]), true, -1.0, true)
			tx += 22
		Art.text(self, Vector2(tx, cr.get_center().y), lab[0], 16, Art.TEXT, -1)
		# little "tap to change" arrows
		var ax := cr.end.x - 14
		var ay := cr.get_center().y
		draw_colored_polygon(PackedVector2Array([Vector2(ax - 5, ay - 2), Vector2(ax + 5, ay - 2), Vector2(ax, ay - 8)]), Art.MUTED)
		draw_colored_polygon(PackedVector2Array([Vector2(ax - 5, ay + 2), Vector2(ax + 5, ay + 2), Vector2(ax, ay + 8)]), Art.MUTED)
	elif def["sub"] != "":
		Art.text(self, Vector2(80, 70), def["sub"], 15, Art.MUTED, -1)
	# port labels
	for k in BlockDefs.n_in(type):
		var n := BlockDefs.port_name(type, true, k)
		if BlockDefs.n_in(type) > 1:
			Art.text(self, port_local(true, k) + Vector2(17, 11), n, 13, Art.MUTED, -1, Art.bold())
	for k in BlockDefs.n_out(type):
		var n := BlockDefs.port_name(type, false, k)
		if BlockDefs.n_out(type) > 1:
			var col := Art.MUTED
			if n == "yes":
				col = Art.GOOD
			elif n == "no":
				col = Art.BAD
			Art.text(self, port_local(false, k) + Vector2(17, -10), n.to_upper(), 12, col, -1, Art.bold())
