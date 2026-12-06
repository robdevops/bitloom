class_name Tutorial
extends Control
## A one-screen guided tour: dims the puzzle, cuts bright holes around the
## things that matter, and points at each with a short note.
## Tips are {"holes": [[Rect2, radius]], "text": String, "box": Vector2 (centre),
## "to": [Vector2] (arrow targets), "rings": [Vector2] (pulsing circles)}.

signal closed

const SHADER := """
shader_type canvas_item;
uniform vec2 size;
uniform int count;
uniform vec4 rects[8];
uniform float radii[8];
uniform vec4 dim : source_color;
float box(vec2 p, vec4 r, float rad) {
	vec2 c = r.xy + r.zw * 0.5;
	vec2 q = abs(p - c) - r.zw * 0.5 + rad;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rad;
}
void fragment() {
	vec2 p = UV * size;
	float d = 1e5;
	for (int i = 0; i < count; i++) {
		d = min(d, box(p, rects[i], radii[i]));
	}
	COLOR = vec4(dim.rgb, dim.a * smoothstep(-1.0, 1.5, d));
}
"""

var tips: Array = []
var _t := 0.0
var _shade: ColorRect
var _boxes: Array = [] # [Rect2, text]
var _ok: PillButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	_shade.material = mat
	_shade.show_behind_parent = true # the notes and arrows draw on top of the dimming
	add_child(_shade)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	Sfx.play("tick")


## Call after adding to the tree, with tips in this control's coordinates.
func show_tips(t: Array, ok_pos: Vector2) -> void:
	tips = t
	var rects := []
	var radii := []
	for tip in tips:
		for h in tip.get("holes", []):
			var r: Rect2 = h[0]
			rects.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
			radii.append(float(h[1]))
	while rects.size() < 8:
		rects.append(Vector4(-10, -10, 0, 0))
		radii.append(0.0)
	var mat: ShaderMaterial = _shade.material
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("count", _hole_count())
	mat.set_shader_parameter("rects", rects.slice(0, 8))
	mat.set_shader_parameter("radii", PackedFloat32Array(radii.slice(0, 8)))
	mat.set_shader_parameter("dim", Color(0.02, 0.03, 0.06, 0.8))
	_boxes.clear()
	for tip in tips:
		var lines := _wrap(tip["text"], 19, float(tip.get("wrap", 250.0)))
		var w := 0.0
		for l in lines:
			w = maxf(w, Art.text_width(l, 19, Art.bold()))
		var sz := Vector2(w + 36, lines.size() * 26 + 24)
		var pos: Vector2 = tip["box"] - sz * 0.5
		pos = pos.clamp(Vector2(10, 10), size - sz - Vector2(10, 10))
		_boxes.append([Rect2(pos, sz), lines])
	_ok = PillButton.make("Got it", "next", Vector2(200, 64), Art.ACCENT)
	_ok.text_color = Art.INK
	_ok.position = ok_pos - _ok.size * 0.5
	_ok.sound = "tock"
	_ok.pressed.connect(close)
	add_child(_ok)
	queue_redraw()


func _hole_count() -> int:
	var n := 0
	for tip in tips:
		n += (tip.get("holes", []) as Array).size()
	return mini(n, 8)


var _closing := false


func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func(): closed.emit(); queue_free())


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		accept_event()
		# tap anywhere to dismiss (not the tap that opened it)
		if _t > 0.3 and modulate.a > 0.5:
			close()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	for i in tips.size():
		var tip: Dictionary = tips[i]
		for h in tip.get("holes", []):
			var r: Rect2 = h[0]
			Art.panel(self, r.grow(3 + pulse * 2), Color(0, 0, 0, 0), h[1] + 3, Color(Art.ACCENT, 0.5 + 0.4 * pulse), 2)
		for c in tip.get("rings", []):
			draw_arc(c, 16 + 10 * fmod(_t, 1.2) / 1.2, 0, TAU, 40, Color(Art.ACCENT, 1.0 - fmod(_t, 1.2) / 1.2), 3.0, true)
		var box: Rect2 = _boxes[i][0]
		for to in tip.get("to", []):
			_arrow(box, to)
		Art.panel(self, box, Art.PANEL_HI, 14, Art.ACCENT, 2, 10)
		var y := box.position.y + 12 + 13
		for l in _boxes[i][1]:
			Art.text(self, Vector2(box.get_center().x, y), l, 19, Art.TEXT, 0, Art.bold())
			y += 26


func _arrow(box: Rect2, to: Vector2) -> void:
	var c := box.get_center()
	var d := (to - c)
	# leave the box from the side facing the target
	var from: Vector2
	if absf(d.x) * box.size.y > absf(d.y) * box.size.x:
		from = Vector2(box.end.x if d.x > 0 else box.position.x, c.y)
	else:
		from = Vector2(c.x, box.end.y if d.y > 0 else box.position.y)
	var dir := (to - from).normalized()
	var tip := to - dir * 10.0
	var mid := (from + tip) * 0.5 + Vector2(-dir.y, dir.x) * minf(40.0, from.distance_to(tip) * 0.15)
	var pts := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		pts.append(from.lerp(mid, t).lerp(mid.lerp(tip, t), t))
	draw_polyline(pts, Art.ACCENT, 3.0, true)
	Art.arrow_head(self, tip + (tip - pts[23]).normalized() * 4.0, tip - pts[23], 14, Art.ACCENT)


static func _wrap(t: String, fs: int, w: float) -> Array:
	var lines := []
	var cur := ""
	for word in t.split(" "):
		var nxt := word if cur == "" else cur + " " + word
		if cur != "" and Art.text_width(nxt, fs, Art.bold()) > w:
			lines.append(cur)
			cur = word
		else:
			cur = nxt
	if cur != "":
		lines.append(cur)
	return lines
