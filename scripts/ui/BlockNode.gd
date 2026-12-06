class_name BlockNode
extends Control
## The visual for one placed block. Input is handled centrally by Stage;
## this node only draws itself and animates.

const W := 116.0
const H := 54.0
const TX := 42.0 ## where the name and setting start, right of the icon tile

var id := ""
var type := ""
var param := ""
var flash := 0.0
var lifted := false
var doomed := false # being dragged over the toolbar to delete
## Power Plant state, set by the Stage from the live solution.
var glow := "": ## a bulb: "lit", "dim", "unlit" or ""
	set(v):
		if v != glow:
			glow = v
			_update_light()
			queue_redraw()
var _light: PointLight2D = null
var closed := false: ## a switch or relay contact
	set(v):
		if v != closed:
			closed = v
			queue_redraw()
var bit := -1: ## a flip-flop: the bit it holds (-1: not shown)
	set(v):
		if v != bit:
			bit = v
			queue_redraw()
var _tween: Tween


static func size_for(t: String) -> Vector2:
	if t == "relay" or t == "add" or t == "add4":
		return Vector2(W + 34.0, H)
	return Vector2(W, H)


func setup(_id: String, _type: String, _param: String) -> void:
	id = _id
	type = _type
	param = _param
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = size_for(type)
	offset_transform_enabled = true # Godot 4.7: bounce without touching layout or hit boxes
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	accessibility_name = BlockDefs.get_def(type)["name"] + " " + BlockDefs.kind(type)


func port_local(is_input: bool, idx: int) -> Vector2:
	var n := BlockDefs.n_in(type) if is_input else BlockDefs.n_out(type)
	if type == "transistor" and not is_input:
		return Vector2(size.x * 2.0 / 3.0, size.y) # 'out' sits straight below 'in'
	return Vector2(size.x * (idx + 1) / float(n + 1), 0.0 if is_input else size.y)


## The relay's symbol is two parts side by side, so its tile is wider.
func tx() -> float:
	return TX + 16.0 if type == "relay" else TX


func chip_rect() -> Rect2:
	if not BlockDefs.has_params(type):
		return Rect2()
	return Rect2(tx(), 27, size.x - tx() - 5, 21)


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
	offset_transform_scale = Vector2(amount, amount)
	_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.45)


func land() -> void:
	if _tween:
		_tween.kill()
	offset_transform_scale = Vector2(1.08, 0.9)
	_tween = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.5)


func pop_in() -> void:
	offset_transform_scale = Vector2(0.3, 0.3)
	modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_scale", Vector2.ONE, 0.35)
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)


func vanish() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "offset_transform_scale", Vector2(0.2, 0.2), 0.22)
	_tween.tween_property(self, "modulate:a", 0.0, 0.22)
	_tween.chain().tween_callback(queue_free)


## A glowing bulb really lights the parts around it: Godot's built-in 2D
## light adds a warm wash to every block and wire within reach. A dim bulb
## gives the same light at half the brightness.
const LIGHT_ENERGY := 0.55


func _update_light() -> void:
	if glow != "lit" and glow != "dim":
		if _light != null:
			_light.enabled = false
		return
	if _light == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 256
		tex.height = 256
		_light = PointLight2D.new()
		_light.texture = tex
		_light.texture_scale = 2.4
		_light.color = Color(Art.BEADS["on"]).lerp(Color.WHITE, 0.35)
		_light.position = Vector2(22.0, size.y * 0.5)
		add_child(_light)
	_light.energy = LIGHT_ENERGY * (1.0 if glow == "lit" else 0.5)
	_light.enabled = true


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 2.5)
		queue_redraw()


func _draw() -> void:
	var def := BlockDefs.get_def(type)
	var cat: Color = Art.CATS[def["cat"]]
	var r := Rect2(Vector2.ZERO, size)
	if type in BlockDefs.LAMPS and (glow == "lit" or glow == "dim"):
		# light spilling out around a glowing bulb
		# the same halo for a dim bulb, half as bright
		var strength := 1.0 if glow == "lit" else 0.5
		var c := Vector2(22.0, size.y * 0.5)
		for k in 5:
			draw_circle(c, 18.0 + k * 9.0 + 6.0, Color(Art.BEADS["on"], 0.09 * strength), true, -1.0, true)
	var body := Art.PANEL.lerp(Art.BAD.darkened(0.4), 0.6) if doomed else Art.PANEL
	if lifted:
		body = body.lightened(0.05)
	Art.panel(self, r, body, 10, cat.darkened(0.15).lerp(Color.WHITE, flash * 0.6), 2 + int(flash * 2.0), 10 if lifted else 5)
	# icon tile
	var tile := Rect2(6, 6, tx() - 10, 42)
	var tile_col := cat
	if type in BlockDefs.LAMPS and glow != "":
		tile_col = {"lit": Art.BEADS["lit"], "dim": Art.BEADS["dim"], "unlit": cat.darkened(0.35)}.get(glow, cat)
	Art.panel(self, tile, tile_col, 8)
	var icon_kind := type
	if type in ["switch", "relay", "transistor"] and closed:
		icon_kind = type + "_closed"
	Art.draw_icon(self, icon_kind, tile.get_center(), 20 * Art.icon_scale(type), Art.INK if tile_col.get_luminance() > 0.6 else Color.WHITE, 2.6)
	# name
	var has_chip := BlockDefs.has_params(type)
	var avail := size.x - tx() - 4.0
	if type == "dff" and bit >= 0:
		# the bit it's holding, as a bead at its right-hand end
		Art.draw_bead(self, Vector2(size.x - 17, size.y * 0.5), Bead.bit(bit), 10)
		avail -= 26.0
	var name_y := 16.0 if has_chip else 20.0
	Art.text(self, Vector2(tx(), name_y), def["name"], _fit(def["name"], 14, avail, Art.bold()), Art.TEXT, -1, Art.bold())
	if has_chip:
		var cr := chip_rect()
		Art.panel(self, cr, Art.PANEL_HI, 6, Art.PANEL_LINE, 1)
		var lab := BlockDefs.param_label(param)
		var tx := cr.position.x + 5
		var room := cr.size.x - 18
		if lab[1] != "":
			draw_circle(Vector2(tx + 5, cr.get_center().y), 5, Art.bead_color(lab[1]), true, -1.0, true)
			tx += 13
			room -= 13
		Art.text(self, Vector2(tx, cr.get_center().y), lab[0], _fit(lab[0], 12, room), Art.TEXT, -1)
		# little "tap to change" arrows
		var ax := cr.end.x - 8
		var ay := cr.get_center().y
		draw_colored_polygon(PackedVector2Array([Vector2(ax - 3, ay - 1.5), Vector2(ax + 3, ay - 1.5), Vector2(ax, ay - 6)]), Art.MUTED)
		draw_colored_polygon(PackedVector2Array([Vector2(ax - 3, ay + 1.5), Vector2(ax + 3, ay + 1.5), Vector2(ax, ay + 6)]), Art.MUTED)
	elif def["sub"] != "":
		var fs := _fit(def["sub"], 11, avail)
		if Art.text_width(def["sub"], fs) <= avail:
			Art.text(self, Vector2(tx(), 37), def["sub"], fs, Art.MUTED, -1)
	if type == "relay":
		# two circuits in one box: a dashed divider between the coil's sockets
		# and the switch's, top and bottom
		var mx := size.x * 0.5
		for y in [[2.0, 9.0], [size.y - 9.0, size.y - 2.0]]:
			draw_line(Vector2(mx, y[0]), Vector2(mx, y[1]), Color(Art.MUTED, 0.8), 2.0, true)
	# port labels
	for k in BlockDefs.n_in(type):
		var n := BlockDefs.port_name(type, true, k)
		if BlockDefs.n_in(type) > 1:
			# (a word socket is drawn bigger: its name stands clear of it)
			Art.text(self, port_local(true, k) + Vector2(16 if BlockDefs.port_width(type, true, k) > 0 else 11, -9), n, 11, Art.MUTED, -1, Art.bold())
	for k in BlockDefs.n_out(type):
		var n := BlockDefs.port_name(type, false, k)
		if BlockDefs.n_out(type) > 1:
			var col := Art.MUTED
			if n == "yes":
				col = Art.GOOD
			elif n == "no":
				col = Art.BAD
			Art.text(self, port_local(false, k) + Vector2(16 if BlockDefs.port_width(type, false, k) > 0 else 11, 9), n if BlockDefs.is_chip(type) else n.to_upper(), 11, col, -1, Art.bold())


## Largest font size, down to 9, at which t fits in w.
static func _fit(t: String, size: int, w: float, f: Font = null) -> int:
	while size > 9 and Art.text_width(t, size, f) > w:
		size -= 1
	return size
