extends Node
## Block-name chips for player text. A token such as {if} or {join} in a
## brief, hint or message is shown as a small tile that looks like that
## block: its category colour, its icon and its name. Each chip is drawn
## once at startup into an off-screen viewport and kept as a texture.

const SCALE := 2.0 ## chips are rendered at 2x so they stay crisp on phones
const H := 26.0 ## chip height in logical pixels at the reference font size
const REF_FONT := 20
const TOKEN := "\\{(\\w+)\\}"

var _tex := {}
var _re := RegEx.create_from_string(TOKEN)


func _ready() -> void:
	_render.call_deferred()


func texture(type: String) -> Texture2D:
	return _tex.get(type)


## Logical size of a chip for the given font size.
static func chip_size(type: String, font_size: int) -> Vector2:
	var k := font_size / float(REF_FONT)
	return Vector2(Art.chip_width(type, H), H) * k


func _render() -> void:
	var types: Array = BlockDefs.TOOL_ORDER
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var widths := []
	var total := 0.0
	for t in types:
		var w := ceilf(Art.chip_width(t, H) * SCALE) + 4.0
		widths.append(w)
		total += w
	vp.size = Vector2i(int(total), int(ceilf(H * SCALE)) + 4)
	var painter := _Painter.new()
	painter.types = types
	painter.widths = widths
	painter.size = Vector2(vp.size)
	vp.add_child(painter)
	add_child(vp)
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var x := 0
	for i in types.size():
		var w := int(widths[i])
		var part := img.get_region(Rect2i(x, 0, w - 4, int(ceilf(H * SCALE))))
		part.generate_mipmaps()
		_tex[types[i]] = ImageTexture.create_from_image(part)
		x += w
	vp.queue_free()


## Fills a RichTextLabel with text, turning {type} tokens into chips.
func fill(rtl: RichTextLabel, text: String, font_size: int, center := false) -> void:
	rtl.clear()
	if center:
		rtl.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	var at := 0
	for m in _re.search_all(text):
		rtl.add_text(text.substr(at, m.get_start() - at))
		var t := m.get_string(1)
		var tex := texture(t)
		if tex != null:
			var s := chip_size(t, font_size)
			rtl.add_image(tex, int(s.x), int(s.y), Color.WHITE, INLINE_ALIGNMENT_CENTER)
		else:
			rtl.add_text(BlockDefs.get_def(t).get("name", t))
		at = m.get_end()
	rtl.add_text(text.substr(at))
	if center:
		rtl.pop()


## A label-like RichTextLabel that shows chips for {type} tokens.
func rich(text: String, font_size: int, color: Color, width: float, center := false) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = false
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.custom_minimum_size = Vector2(width, 0)
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_color_override("default_color", color)
	rtl.add_theme_constant_override("line_separation", int(font_size * 0.25))
	fill(rtl, text, font_size, center)
	return rtl


## Plain text with tokens replaced by block names (for logs and tests).
func plain(text: String) -> String:
	var out := text
	for m in _re.search_all(text):
		out = out.replace(m.get_string(0), BlockDefs.get_def(m.get_string(1)).get("name", m.get_string(1)))
	return out


class _Painter extends Control:
	var types: Array = []
	var widths: Array = []

	func _draw() -> void:
		draw_set_transform(Vector2(1, 1), 0.0, Vector2(Chips.SCALE, Chips.SCALE))
		var x := 0.0
		for i in types.size():
			var w: float = widths[i] / Chips.SCALE
			Art.draw_chip(self, Rect2(x, 0, w - 4.0 / Chips.SCALE, Chips.H), types[i])
			x += w
