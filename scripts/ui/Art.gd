class_name Art
extends RefCounted
## Palette and vector drawing helpers. Everything in the game is drawn with
## these, so the look stays crisp at any resolution and is easy to restyle.

const GAME_TITLE := "Bitloom"

const BG := Color("0d1119")
const BOARD := Color("131926")
const DOT := Color("243049")
const DOT_HI := Color("33415f")
const PANEL := Color("1c2433")
const PANEL_HI := Color("29344a")
const PANEL_LINE := Color("34415c")
const TEXT := Color("eef2f8")
const MUTED := Color("8d99b3")
const ACCENT := Color("4fe0c6")
const GOOD := Color("3ddc84")
const BAD := Color("ff5d6c")
const GOLD := Color("ffc83d")
const WIRE := Color("53648a")
const WIRE_YES := Color("3f9d78")
const WIRE_NO := Color("b0566a")
const WIRE_HOT := Color("8af5e2")
const INK := Color("111725")

const BEADS := {
	"red": Color("ff5470"), "orange": Color("ff9a3c"), "yellow": Color("ffd23f"),
	"green": Color("37d67a"), "cyan": Color("2ed3e6"), "blue": Color("4f8dff"),
	"purple": Color("a970ff"), "grey": Color("7d879b"), "white": Color("e9edf5"),
	"off": Color("3a4562"), "on": Color("ffcf4a"),
	"word": Color("8fd3ff"), # a whole word on a thick wire, shown as its number
	"lit": Color("fff3b0"), "dim": Color("c08a2c"), "unlit": Color("2c3346"),
}
const CATS := {
	"flow": Color("8b6cff"), "combine": Color("22b5d8"), "transform": Color("ff8a3d"),
	"sink": Color("ef476f"), "io": Color("3a455c"),
	"list": Color("c99a1e"), "dict": Color("2fae6a"), "class": Color("c654a8"),
	"gate": Color("5c7cfa"), "wiring": Color("5f7391"),
	"light": Color("d9a21b"), "resist": Color("d2693c"), "control": Color("2fae8a"),
	"memory": Color("9b5de5"), "chip": Color("1f9e8f"),
}

static var _bold: FontVariation = null
static var _sb := {}


static func font() -> Font:
	return ThemeDB.fallback_font


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.75
	return _bold


static func text_width(t: String, size: int, f: Font = null) -> float:
	if f == null:
		f = font()
	return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Draws text whose vertical centre is pos.y. align: -1 left, 0 centre, 1 right.
static func text(ci: CanvasItem, pos: Vector2, t: String, size: int, color: Color, align := 0, f: Font = null) -> void:
	if f == null:
		f = font()
	var w := text_width(t, size, f)
	var x := pos.x
	if align == 0:
		x -= w * 0.5
	elif align == 1:
		x -= w
	var base := pos.y + (f.get_ascent(size) - f.get_descent(size)) * 0.5
	ci.draw_string(f, Vector2(x, base), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Rounded rectangle with optional border and soft drop shadow.
static func panel(ci: CanvasItem, rect: Rect2, color: Color, radius := 14.0, border := Color(0, 0, 0, 0), border_w := 0, shadow := 0) -> void:
	var key := "%s|%d|%s|%d|%d" % [color.to_html(), int(radius), border.to_html(), border_w, shadow]
	var sb: StyleBoxFlat = _sb.get(key)
	if sb == null:
		if _sb.size() > 600:
			_sb.clear()
		sb = StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(int(radius))
		sb.anti_aliasing = true
		sb.corner_detail = 10
		if border_w > 0:
			sb.border_color = border
			sb.set_border_width_all(border_w)
		if shadow > 0:
			sb.shadow_color = Color(0, 0, 0, 0.38)
			sb.shadow_size = shadow
			sb.shadow_offset = Vector2(0, shadow * 0.45)
		_sb[key] = sb
	sb.draw(ci.get_canvas_item(), rect)


static func stylebox(color: Color, radius := 18, border := Color(0, 0, 0, 0), border_w := 0, shadow := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.4)
	return sb


# ------------------------------------------------------------------ beads

static func bead_color(n: String) -> Color:
	return BEADS.get(n, BEADS["grey"])


static func ink_for(c: Color) -> Color:
	return INK if c.get_luminance() > 0.55 else Color.WHITE


static func row_size(n: int, r: float) -> Vector2:
	var cell := r * 1.3
	return Vector2(n * cell + (n - 1) * 4.0 + 12.0, cell + 12.0)


## Centre of cell k of a row bead drawn at c.
static func row_cell_pos(c: Vector2, n: int, r: float, k: int) -> Vector2:
	var sz := row_size(n, r)
	var cell := r * 1.3
	return Vector2(c.x - sz.x * 0.5 + 6 + k * (cell + 4) + cell * 0.5, c.y)


static func bead_extent(b: Bead, r: float) -> Vector2:
	return row_size(b.cells.size(), r) if b.is_row() else Vector2(r * 2.0, r * 2.0)


static func draw_bead(ci: CanvasItem, c: Vector2, b: Bead, r: float, alpha := 1.0) -> void:
	if b.is_letter():
		# a letter tile
		var rect := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
		panel(ci, Rect2(rect.position + Vector2(0, r * 0.16), rect.size), Color(0, 0, 0, 0.3 * alpha), r * 0.35)
		panel(ci, rect, Color(Color("e9e2cf"), alpha), r * 0.35, Color(Color("b9ae92"), alpha), 2)
		if b.letter == " ":
			var y := c.y + r * 0.35
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.5, r * 0.1), Vector2(c.x - r * 0.5, y), Vector2(c.x + r * 0.5, y), c + Vector2(r * 0.5, r * 0.1)]), Color(INK, alpha), maxf(1.5, r * 0.12), true)
		else:
			text(ci, c + Vector2(0, -r * 0.04), b.letter, int(r * 1.25), Color(INK, alpha), 0, bold())
		return
	if b.is_row():
		_draw_row(ci, c, b, r, alpha)
		return
	var col := bead_color(b.color)
	if b.is_word():
		# a word: a square tile showing the number its bits spell
		var wr := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
		panel(ci, Rect2(wr.position + Vector2(0, r * 0.16), wr.size), Color(0, 0, 0, 0.3 * alpha), r * 0.4)
		panel(ci, wr, Color(col, alpha), r * 0.4, Color(col.darkened(0.35), alpha), 2)
		text(ci, c + Vector2(0, -r * 0.04), str(b.value), int(r * 1.05), Color(INK, alpha), 0, bold())
		return
	ci.draw_circle(c + Vector2(0, r * 0.16), r, Color(0, 0, 0, 0.3 * alpha), true, -1.0, true)
	ci.draw_circle(c, r, Color(col.darkened(0.3), alpha), true, -1.0, true)
	ci.draw_circle(c - Vector2(0, r * 0.07), r * 0.86, Color(col, alpha), true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.32, -r * 0.38), r * 0.24, Color(1, 1, 1, 0.5 * alpha), true, -1.0, true)
	if b.value >= 0:
		text(ci, c + Vector2(0, -r * 0.05), str(b.value), int(r * 1.0), Color(ink_for(col), alpha), 0, bold())
	if b.color == "lit" or b.color == "dim" or b.color == "unlit":
		_draw_bulb_glyph(ci, c, r, b.color, alpha)


static func _draw_row(ci: CanvasItem, c: Vector2, b: Bead, r: float, alpha: float) -> void:
	var n := b.cells.size()
	var sz := row_size(n, r)
	var rect := Rect2(c - sz * 0.5, sz)
	panel(ci, rect, Color(Color("2b3549"), alpha), 10, Color(Color("46567a"), alpha), 2, 4 if alpha > 0.9 else 0)
	var cell := r * 1.3
	for k in n:
		var cc: Dictionary = b.cells[k]
		var col := bead_color(cc["c"])
		var cr := Rect2(rect.position + Vector2(6 + k * (cell + 4), 6), Vector2(cell, cell))
		panel(ci, cr, Color(col, alpha), 7)
		ci.draw_rect(Rect2(cr.position + Vector2(5, 4), Vector2(cell * 0.35, 3)), Color(1, 1, 1, 0.45 * alpha))
		if cc["v"] >= 0:
			text(ci, cr.get_center(), str(cc["v"]), int(cell * 0.62), Color(ink_for(col), alpha), 0, bold())
		if cc["c"] == "lit" or cc["c"] == "dim" or cc["c"] == "unlit":
			_draw_bulb_glyph(ci, cr.get_center(), cell * 0.5, cc["c"], alpha)


## A SWITCH SEQUENCE step: each cell shows its switch closed (1) or open (0).
static func draw_switch_row(ci: CanvasItem, c: Vector2, b: Bead, r: float, alpha := 1.0) -> void:
	var n := b.cells.size()
	var sz := row_size(n, r)
	var rect := Rect2(c - sz * 0.5, sz)
	panel(ci, rect, Color(Color("2b3549"), alpha), 10, Color(Color("46567a"), alpha), 2, 4 if alpha > 0.9 else 0)
	var cell := r * 1.3
	for k in n:
		var on: bool = int(b.cells[k]["v"]) == 1
		var cr := Rect2(rect.position + Vector2(6 + k * (cell + 4), 6), Vector2(cell, cell))
		panel(ci, cr, Color(Color("172033") if not on else Color(BEADS["on"]).darkened(0.55), alpha), 7,
			Color(BEADS["on"] if on else Color("46567a"), alpha), 2)
		_switch_symbol(ci, cr.get_center(), cell * 0.4, Color(BEADS["on"] if on else MUTED, alpha), maxf(1.6, cell * 0.075), on, 0.7)


## A one-switch step: a round tile with the switch closed (1) or open (0).
static func draw_switch_bead(ci: CanvasItem, c: Vector2, b: Bead, r: float, alpha := 1.0) -> void:
	var on := b.bit_value() == 1
	ci.draw_circle(c + Vector2(0, r * 0.16), r, Color(0, 0, 0, 0.3 * alpha), true, -1.0, true)
	ci.draw_circle(c, r, Color(Color(BEADS["on"]).darkened(0.55) if on else Color("172033"), alpha), true, -1.0, true)
	ci.draw_arc(c, r - 1, 0, TAU, 40, Color(BEADS["on"] if on else Color("46567a"), alpha), 2.0, true)
	_switch_symbol(ci, c, r * 0.5, Color(BEADS["on"] if on else MUTED, alpha), maxf(1.6, r * 0.1), on, 0.7)


## A tiny filament on a bulb-state bead, with rays when it is fully lit.
static func _draw_bulb_glyph(ci: CanvasItem, c: Vector2, r: float, state: String, alpha: float) -> void:
	var ink := Color(INK, 0.55 * alpha) if state != "unlit" else Color(MUTED, 0.6 * alpha)
	ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.35, r * 0.25), c + Vector2(-r * 0.15, -r * 0.2),
		c + Vector2(0, r * 0.1), c + Vector2(r * 0.15, -r * 0.2), c + Vector2(r * 0.35, r * 0.25)]), ink, maxf(1.2, r * 0.12), true)
	if state == "lit":
		for k in 8:
			var d := Vector2.from_angle(k * TAU / 8.0)
			ci.draw_line(c + d * r * 1.12, c + d * r * 1.38, Color(BEADS["on"], 0.8 * alpha), maxf(1.2, r * 0.1), true)


# ------------------------------------------------------------------ wires

## swing: let a wire that turns back up bow out to one side (the packs where
## an output fans out and wires may loop back; the others keep their shape).
static func wire_points(a: Vector2, b: Vector2, n := 36, swing_out := false) -> PackedVector2Array:
	var dy := b.y - a.y
	var k := clampf(absf(dy) * 0.5, 30.0, 200.0)
	if dy < 30.0:
		k = 60.0 + absf(b.x - a.x) * 0.1 + maxf(0.0, -dy) * 0.25
	var c1 := a + Vector2(0, k)
	var c2 := b - Vector2(0, k)
	if swing_out and dy < 30.0:
		# A wire that turns back up to a socket almost straight above (a loop
		# back into the same gate, say) would fold flat and hide behind the
		# part. Swing it out to one side so the loop can be seen and tapped.
		var swing := 150.0 * clampf(1.0 - absf(b.x - a.x) / 200.0, 0.0, 1.0)
		var side := 1.0 if b.x >= a.x else -1.0
		c1.x += side * swing
		c2.x += side * swing
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.bezier_interpolate(c1, c2, b, t))
	return pts


# ------------------------------------------------------------------ icons

static func arrow_head(ci: CanvasItem, tip: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var d := dir.normalized()
	var p := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([tip, tip - d * s + p * s * 0.62, tip - d * s - p * s * 0.62]), col)


static func diamond(c: Vector2, h: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0), c + Vector2(0, -h)])


## Logic gate symbols, pointing down (signals flow from top to bottom).
static func _gate_icon(ci: CanvasItem, kind: String, c: Vector2, h: float, col: Color, w: float) -> void:
	var bubble := kind in ["not", "nand", "nor"]
	var base := kind.trim_prefix("n") if kind in ["nand", "nor"] else kind
	var top := c.y - h * 0.85
	var x0 := c.x - h * 0.62
	var x1 := c.x + h * 0.62
	var tip := c.y + h * (0.45 if bubble else 0.8)
	var pts := PackedVector2Array()
	match base:
		"not":
			pts = PackedVector2Array([Vector2(x0, top), Vector2(x1, top), Vector2(c.x, tip), Vector2(x0, top)])
		"and":
			var mid := top + h * 0.6
			pts.append(Vector2(x0, mid))
			pts.append(Vector2(x0, top))
			pts.append(Vector2(x1, top))
			pts.append(Vector2(x1, mid))
			for i in range(1, 13):
				var a := PI * i / 12.0
				pts.append(Vector2(c.x + cos(a) * h * 0.62, mid + sin(a) * (tip - mid)))
		"or", "xor":
			for i in 13:
				var k := i / 12.0
				pts.append(Vector2(lerpf(x0, x1, k), top + sin(k * PI) * h * 0.28))
			for i in range(1, 11):
				var k := i / 10.0
				pts.append(Vector2(lerpf(x1, c.x, k), lerpf(top, tip, pow(k, 0.8))))
			for i in range(1, 11):
				var k := i / 10.0
				pts.append(Vector2(lerpf(c.x, x0, k), lerpf(tip, top, 1.0 - pow(1.0 - k, 1.25))))
			if base == "xor":
				var arc := PackedVector2Array()
				for i in 13:
					var k := i / 12.0
					arc.append(Vector2(lerpf(x0, x1, k), top - h * 0.22 + sin(k * PI) * h * 0.28))
				ci.draw_polyline(arc, col, w * 0.8, true)
	ci.draw_polyline(pts, col, w, true)
	if bubble:
		ci.draw_arc(Vector2(c.x, tip + h * 0.2), h * 0.18, 0, TAU, 14, col, w * 0.8, true)


## Block icons, drawn into a square of side s centred on c.
## Electronics symbols are drawn a size up: their detail is the lesson.
static func icon_scale(type: String) -> float:
	return 1.45 if type in ["bulb", "led", "resistor", "switch", "relay", "diode", "transistor"] else 1.0


## An on/off switch, as in school circuit diagrams: two contacts drawn as
## small open circles, and a lever hinged on the lower one. Open, the lever
## stands off at an angle; closed, it reaches the top contact. k narrows it
## (and a negative k swings the lever the other way).
static func _switch_symbol(ci: CanvasItem, c: Vector2, h: float, col: Color, w: float, closed: bool, k := 1.0) -> void:
	var rc := h * 0.17
	var t := c + Vector2(0, -h * 0.4)
	var b := c + Vector2(0, h * 0.4)
	ci.draw_line(c + Vector2(0, -h * 0.98), t - Vector2(0, rc), col, w, true)
	ci.draw_line(b + Vector2(0, rc), c + Vector2(0, h * 0.98), col, w, true)
	var tip := t + Vector2(0, rc) if closed else c + Vector2(-h * 0.66 * k, -h * 0.3)
	var dir := (tip - b).normalized()
	ci.draw_line(b + dir * rc, tip, col, w, true)
	ci.draw_arc(t, rc, 0, TAU, 20, col, w * 0.85, true)
	ci.draw_arc(b, rc, 0, TAU, 20, col, w * 0.85, true)


static func draw_icon(ci: CanvasItem, type: String, c: Vector2, s: float, col: Color, w := 3.5) -> void:
	var h := s * 0.5
	match type:
		"not", "and", "or", "xor", "nand", "nor":
			_gate_icon(ci, type, c, h, col, w)
		"ha", "add", "add4":
			# a chip: a black-box package with legs top and bottom
			# (a leg that takes a whole word is drawn thick, like its wire)
			var body := Rect2(c - Vector2(h * 0.78, h * 0.5), Vector2(h * 1.56, h * 1.0))
			ci.draw_rect(body, col, false, w, true)
			var legs_in := 3 if type == "add" else 2
			for k in legs_in:
				var x := body.position.x + body.size.x * (k + 1) / float(legs_in + 1)
				ci.draw_line(Vector2(x, body.position.y), Vector2(x, c.y - h * 0.95), col, w * (1.7 if BlockDefs.port_width(type, true, k) > 0 else 0.8), true)
			for k in 2:
				var x := body.position.x + body.size.x * (k + 1) / 3.0
				ci.draw_line(Vector2(x, body.end.y), Vector2(x, c.y + h * 0.95), col, w * (1.7 if BlockDefs.port_width(type, false, k) > 0 else 0.8), true)
			ci.draw_line(c + Vector2(-h * 0.3, 0), c + Vector2(h * 0.3, 0), col, w * 0.9, true)
			ci.draw_line(c + Vector2(0, -h * 0.28), c + Vector2(0, h * 0.28), col, w * 0.9, true)
		"branch":
			ci.draw_line(c + Vector2(0, -h * 0.85), c + Vector2(0, -h * 0.05), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.6, h * 0.8), c + Vector2(-h * 0.6, h * 0.35), c + Vector2(h * 0.6, h * 0.35), c + Vector2(h * 0.6, h * 0.8)]), col, w, true)
			ci.draw_line(c + Vector2(0, -h * 0.05), c + Vector2(0, h * 0.35), col, w, true)
			ci.draw_circle(c + Vector2(0, h * 0.35), w * 1.1, col, true, -1.0, true)
		"dff":
			# the textbook flip-flop: a box with the clock's notch on its side,
			# and a stored bit inside
			var r := Rect2(c - Vector2(h * 0.6, h * 0.8), Vector2(h * 1.2, h * 1.6))
			ci.draw_rect(r, col, false, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.6, h * 0.2), c + Vector2(-h * 0.25, h * 0.45), c + Vector2(-h * 0.6, h * 0.7)]), col, w * 0.8, true)
			ci.draw_circle(c + Vector2(h * 0.1, -h * 0.25), h * 0.22, col, true, -1.0, true)
		# Electronics: standard (IEC) schematic symbols, drawn upright so the
		# leads line up with the sockets: current comes in at the top and
		# leaves at the bottom.
		"bulb":
			# a light globe: glass, filament and screw base
			ci.draw_arc(c + Vector2(0, -h * 0.2), h * 0.55, PI * 0.72, PI * 2.28, 32, col, w, true)
			ci.draw_line(c + Vector2(-h * 0.3, h * 0.28), c + Vector2(-h * 0.3, h * 0.6), col, w, true)
			ci.draw_line(c + Vector2(h * 0.3, h * 0.28), c + Vector2(h * 0.3, h * 0.6), col, w, true)
			ci.draw_line(c + Vector2(-h * 0.3, h * 0.6), c + Vector2(h * 0.3, h * 0.6), col, w, true)
			ci.draw_line(c + Vector2(-h * 0.2, h * 0.85), c + Vector2(h * 0.2, h * 0.85), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.22, h * 0.25), c + Vector2(-h * 0.1, -h * 0.25), c + Vector2(0, h * 0.05), c + Vector2(h * 0.1, -h * 0.25), c + Vector2(h * 0.22, h * 0.25)]), col, w * 0.6, true)
		"resistor":
			# a resistor: the zigzag
			var zz := PackedVector2Array([c + Vector2(0, -h * 0.98), c + Vector2(0, -h * 0.6)])
			for i in 6:
				zz.append(c + Vector2(h * 0.4 * (1 if i % 2 == 0 else -1), -h * 0.6 + (i + 0.5) * h * 0.2))
			zz.append(c + Vector2(0, h * 0.6))
			zz.append(c + Vector2(0, h * 0.98))
			ci.draw_polyline(zz, col, w, true)
		"switch", "switch_closed":
			_switch_symbol(ci, c, h, col, w, type == "switch_closed")
		"diode", "led":
			# the diode symbol: an arrowhead pointing the way current may go,
			# stopped by a bar. An LED adds two little rays of light.
			var dx := -h * 0.18 if type == "led" else 0.0
			var top := c + Vector2(dx, -h * 0.42)
			var tipy := c.y + h * 0.36
			ci.draw_line(c + Vector2(dx, -h * 0.98), top, col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-h * 0.5, 0), top + Vector2(h * 0.5, 0), Vector2(c.x + dx, tipy)]), col)
			ci.draw_line(Vector2(c.x + dx - h * 0.5, tipy), Vector2(c.x + dx + h * 0.5, tipy), col, w, true)
			ci.draw_line(Vector2(c.x + dx, tipy), c + Vector2(dx, h * 0.98), col, w, true)
			if type == "led":
				for k in 2:
					var a := c + Vector2(h * 0.42, -h * 0.2 + k * h * 0.42)
					var b := a + Vector2(h * 0.42, -h * 0.34)
					ci.draw_line(a, b, col, w * 0.7, true)
					ci.draw_colored_polygon(PackedVector2Array([b + Vector2(h * 0.06, -h * 0.06), b + Vector2(-h * 0.22, -h * 0.02), b + Vector2(-h * 0.02, h * 0.2)]), col)
		"transistor", "transistor_closed":
			# the textbook transistor: a circle, the gate's lead coming in from the
			# left to a bar,
			# and two slanted legs from the bar to 'in' (top) and 'out' (bottom),
			# with an arrowhead on the bottom leg showing which way current goes
			var on := type == "transistor_closed"
			var lw := w * (1.25 if on else 1.0)
			var bx := c.x - h * 0.3
			var lead := c.x + h * 0.42
			ci.draw_arc(c, h * 0.74, 0, TAU, 48, col, w * 0.75, true)
			ci.draw_line(Vector2(c.x - h * 1.02, c.y), Vector2(bx, c.y), col, w, true)
			ci.draw_line(Vector2(bx, c.y - h * 0.4), Vector2(bx, c.y + h * 0.4), col, lw * 1.1, true)
			var top := Vector2(lead, c.y - h * 0.6)
			var bot := Vector2(lead, c.y + h * 0.6)
			ci.draw_polyline(PackedVector2Array([Vector2(bx, c.y - h * 0.14), top, Vector2(lead, c.y - h * 1.02)]), col, lw, true)
			ci.draw_polyline(PackedVector2Array([Vector2(bx, c.y + h * 0.14), bot, Vector2(lead, c.y + h * 1.02)]), col, lw, true)
			var from := Vector2(bx, c.y + h * 0.14)
			arrow_head(ci, from.lerp(bot, 0.88), (bot - from).normalized(), h * 0.36, col)
		"relay", "relay_closed":
			# a relay, as drawn in textbooks: a coil, a bar, and the switch the
			# coil's magnet works. The bar keeps the two circuits apart.
			# the coil: a wire wound in overlapping loops
			var cx := c.x - h * 0.78
			var ya := c.y - h * 0.62
			var yb := c.y + h * 0.62
			var turns := 4
			var pitch := (yb - ya) / turns
			var lr := pitch * 0.36 # loop height: bigger than the pitch / 2pi, so it loops
			var cw := h * 0.3 # loop width
			var coil := PackedVector2Array([Vector2(cx, c.y - h * 0.98)])
			var steps := turns * 16
			for i in steps + 1:
				var t := TAU * turns * i / float(steps)
				coil.append(Vector2(cx - cw * sin(t), ya + pitch * t / TAU + lr * (1.0 - cos(t))))
			coil.append(Vector2(cx, c.y + h * 0.98))
			ci.draw_polyline(coil, col, w * 0.7, true)
			ci.draw_line(c + Vector2(-h * 0.22, -h * 0.75), c + Vector2(-h * 0.22, h * 0.75), col, w * 1.1, true)
			_switch_symbol(ci, c + Vector2(h * 0.42, 0), h, col, w, type == "relay_closed", -0.85)
		"if":
			ci.draw_polyline(diamond(c, h * 0.9), col, w, true)
			text(ci, c, "?", int(s * 0.46), col, 0, bold())
		"counter":
			ci.draw_polyline(diamond(c, h * 0.9), col, w, true)
			text(ci, c, "#", int(s * 0.42), col, 0, bold())
		"join":
			var l := PackedVector2Array()
			var r := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				l.append(Vector2(-h * 0.6, -h * 0.8).bezier_interpolate(Vector2(-h * 0.6, 0), Vector2(0, -h * 0.1), Vector2(0, h * 0.2), t) + c)
				r.append(Vector2(h * 0.6, -h * 0.8).bezier_interpolate(Vector2(h * 0.6, 0), Vector2(0, -h * 0.1), Vector2(0, h * 0.2), t) + c)
			ci.draw_polyline(l, col, w, true)
			ci.draw_polyline(r, col, w, true)
			ci.draw_line(c + Vector2(0, h * 0.2), c + Vector2(0, h * 0.55), col, w, true)
			arrow_head(ci, c + Vector2(0, h * 0.9), Vector2.DOWN, h * 0.4, col)
		"split":
			ci.draw_line(c + Vector2(0, -h * 0.85), c + Vector2(0, -h * 0.2), col, w, true)
			var l := PackedVector2Array()
			var r := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				l.append(Vector2(0, -h * 0.2).bezier_interpolate(Vector2(0, h * 0.1), Vector2(-h * 0.6, 0), Vector2(-h * 0.6, h * 0.45), t) + c)
				r.append(Vector2(0, -h * 0.2).bezier_interpolate(Vector2(0, h * 0.1), Vector2(h * 0.6, 0), Vector2(h * 0.6, h * 0.45), t) + c)
			ci.draw_polyline(l, col, w, true)
			ci.draw_polyline(r, col, w, true)
			arrow_head(ci, c + Vector2(-h * 0.6, h * 0.85), Vector2.DOWN, h * 0.38, col)
			arrow_head(ci, c + Vector2(h * 0.6, h * 0.85), Vector2.DOWN, h * 0.38, col)
		"zip":
			var pts := PackedVector2Array()
			for i in 5:
				pts.append(c + Vector2((-1 if i % 2 == 0 else 1) * h * 0.5, -h * 0.85 + i * h * 0.33))
			ci.draw_polyline(pts, col, w, true)
			ci.draw_line(pts[4], c + Vector2(-h * 0.5, h * 0.5), col, w, true)
			arrow_head(ci, c + Vector2(-h * 0.5, h * 0.9), Vector2.DOWN, h * 0.38, col)
		"reverse":
			ci.draw_line(c + Vector2(-h * 0.35, h * 0.7), c + Vector2(-h * 0.35, -h * 0.4), col, w, true)
			arrow_head(ci, c + Vector2(-h * 0.35, -h * 0.85), Vector2.UP, h * 0.42, col)
			ci.draw_line(c + Vector2(h * 0.35, -h * 0.7), c + Vector2(h * 0.35, h * 0.4), col, w, true)
			arrow_head(ci, c + Vector2(h * 0.35, h * 0.85), Vector2.DOWN, h * 0.42, col)
		"repeat":
			ci.draw_arc(c, h * 0.62, deg_to_rad(-50), deg_to_rad(235), 28, col, w, true)
			var end := c + Vector2.from_angle(deg_to_rad(-50)) * h * 0.62
			arrow_head(ci, end + Vector2(h * 0.05, h * 0.32), Vector2(0.25, 1), h * 0.42, col)
			text(ci, c + Vector2(0, h * 0.02), "N", int(s * 0.32), col, 0, bold())
		"sort":
			for i in 4:
				var bh := h * (0.45 + i * 0.38)
				var x := c.x - h * 0.75 + i * h * 0.5
				ci.draw_rect(Rect2(x, c.y + h * 0.8 - bh, h * 0.32, bh), col)
		"bin":
			var body := PackedVector2Array([
				c + Vector2(-h * 0.55, -h * 0.4), c + Vector2(h * 0.55, -h * 0.4),
				c + Vector2(h * 0.42, h * 0.85), c + Vector2(-h * 0.42, h * 0.85), c + Vector2(-h * 0.55, -h * 0.4)])
			ci.draw_polyline(body, col, w, true)
			ci.draw_line(c + Vector2(-h * 0.75, -h * 0.6), c + Vector2(h * 0.75, -h * 0.6), col, w, true)
			ci.draw_line(c + Vector2(-h * 0.2, -h * 0.78), c + Vector2(h * 0.2, -h * 0.78), col, w, true)
			ci.draw_line(c + Vector2(-h * 0.15, -h * 0.15), c + Vector2(-h * 0.12, h * 0.6), col, w * 0.7, true)
			ci.draw_line(c + Vector2(h * 0.15, -h * 0.15), c + Vector2(h * 0.12, h * 0.6), col, w * 0.7, true)
		"measure":
			# a ruler
			var r := Rect2(c.x - h * 0.9, c.y - h * 0.32, h * 1.8, h * 0.64)
			ci.draw_rect(r, col, false, w * 0.8)
			for i in 5:
				var x := r.position.x + h * 0.3 + i * h * 0.3
				ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + (h * 0.32 if i % 2 == 0 else h * 0.2)), col, w * 0.6, true)
		"slice":
			text(ci, c, "[:]", int(s * 0.62), col, 0, bold())
		"enumerate":
			text(ci, c + Vector2(0, -h * 0.32), "0 1 2", int(s * 0.34), col, 0, bold())
			for i in 3:
				ci.draw_circle(c + Vector2((i - 1) * h * 0.52, h * 0.38), h * 0.2, col, true, -1.0, true)
		"unique":
			text(ci, c, "{ }", int(s * 0.62), col, 0, bold())
			ci.draw_circle(c, h * 0.13, col, true, -1.0, true)
		"map":
			text(ci, c, "f(x)", int(s * 0.46), col, 0, bold())
		"lookup":
			# a key
			ci.draw_arc(c + Vector2(-h * 0.42, 0), h * 0.32, 0, TAU, 20, col, w * 0.8, true)
			ci.draw_line(c + Vector2(-h * 0.1, 0), c + Vector2(h * 0.85, 0), col, w * 0.8, true)
			ci.draw_line(c + Vector2(h * 0.5, 0), c + Vector2(h * 0.5, h * 0.32), col, w * 0.8, true)
			ci.draw_line(c + Vector2(h * 0.78, 0), c + Vector2(h * 0.78, h * 0.26), col, w * 0.8, true)
		"make":
			# a template: dashed outline stamping a solid object
			var o := Rect2(c - Vector2(h * 0.8, h * 0.7), Vector2(h * 1.2, h * 1.0))
			for i in 8:
				var a := o.position + Vector2(o.size.x * i / 8.0, 0)
				ci.draw_line(a, a + Vector2(o.size.x / 16.0, 0), col, w * 0.6)
				ci.draw_line(a + Vector2(0, o.size.y), a + Vector2(o.size.x / 16.0, o.size.y), col, w * 0.6)
			ci.draw_line(o.position, o.position + Vector2(0, o.size.y), col, w * 0.6)
			ci.draw_line(o.end - Vector2(0, o.size.y), o.end, col, w * 0.6)
			ci.draw_rect(Rect2(c - Vector2(h * 0.2, h * 0.1), Vector2(h * 1.0, h * 0.8)), col)
		"discard":
			text(ci, c + Vector2(-h * 0.25, -h * 0.05), "a", int(s * 0.56), col, 0, bold())
			ci.draw_line(c + Vector2(-h * 0.75, h * 0.45), c + Vector2(h * 0.2, -h * 0.55), col, w, true)
			ci.draw_line(c + Vector2(h * 0.35, -h * 0.1), c + Vector2(h * 0.85, -h * 0.1), col, w * 0.8, true)
			arrow_head(ci, c + Vector2(h * 0.95, -h * 0.1), Vector2.RIGHT, h * 0.3, col)
		"get":
			text(ci, c + Vector2(0, -h * 0.1), ".x", int(s * 0.66), col, 0, bold())
		_:
			ci.draw_line(c + Vector2(0, -h * 0.8), c + Vector2(0, h * 0.4), col, w, true)
			arrow_head(ci, c + Vector2(0, h * 0.85), Vector2.DOWN, h * 0.45, col)


static func star_points(c: Vector2, ro: float, ri: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2.from_angle(a) * (ro if i % 2 == 0 else ri))
	return pts


static func draw_star(ci: CanvasItem, c: Vector2, r: float, filled: bool, alpha := 1.0) -> void:
	var pts := star_points(c, r, r * 0.48)
	if filled:
		ci.draw_colored_polygon(pts, Color(GOLD, alpha))
		ci.draw_colored_polygon(star_points(c + Vector2(-r * 0.12, -r * 0.12), r * 0.42, r * 0.2), Color(1, 1, 1, 0.35 * alpha))
	else:
		ci.draw_colored_polygon(pts, Color(PANEL_HI, alpha))
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, Color(GOLD.darkened(0.35) if filled else PANEL_LINE, alpha), 2.0, true)


## Interface glyphs for buttons.
static func draw_ui_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	var h := s * 0.5
	var w := maxf(2.5, s * 0.11)
	match kind:
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.55, -h * 0.75), c + Vector2(h * 0.8, 0), c + Vector2(-h * 0.55, h * 0.75)]), col)
		"stop":
			panel(ci, Rect2(c - Vector2(h, h) * 0.62, Vector2(h, h) * 1.24), col, 4)
		"reset":
			ci.draw_arc(c, h * 0.68, deg_to_rad(-20), deg_to_rad(270), 26, col, w, true)
			arrow_head(ci, c + Vector2.from_angle(deg_to_rad(-20)) * h * 0.68 + Vector2(-h * 0.05, h * 0.3), Vector2(0.2, 1), h * 0.5, col)
		"back":
			ci.draw_polyline(PackedVector2Array([c + Vector2(h * 0.3, -h * 0.7), c + Vector2(-h * 0.4, 0), c + Vector2(h * 0.3, h * 0.7)]), col, w * 1.2, true)
		"next":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.3, -h * 0.7), c + Vector2(h * 0.4, 0), c + Vector2(-h * 0.3, h * 0.7)]), col, w * 1.2, true)
		"hint":
			ci.draw_arc(c + Vector2(0, -h * 0.2), h * 0.55, PI * 0.8, PI * 2.2, 22, col, w, true)
			ci.draw_line(c + Vector2(-h * 0.28, h * 0.45), c + Vector2(h * 0.28, h * 0.45), col, w, true)
			ci.draw_line(c + Vector2(-h * 0.2, h * 0.75), c + Vector2(h * 0.2, h * 0.75), col, w, true)
			ci.draw_line(c + Vector2(-h * 0.3, h * 0.15), c + Vector2(-h * 0.28, h * 0.45), col, w, true)
			ci.draw_line(c + Vector2(h * 0.3, h * 0.15), c + Vector2(h * 0.28, h * 0.45), col, w, true)
		"clear":
			ci.draw_line(c + Vector2(-h, -h) * 0.6, c + Vector2(h, h) * 0.6, col, w * 1.1, true)
			ci.draw_line(c + Vector2(h, -h) * 0.6, c + Vector2(-h, h) * 0.6, col, w * 1.1, true)
		"speed":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.85, -h * 0.6), c + Vector2(-h * 0.05, 0), c + Vector2(-h * 0.85, h * 0.6)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.05, -h * 0.6), c + Vector2(h * 0.75, 0), c + Vector2(-h * 0.05, h * 0.6)]), col)
		"levels":
			for i in 4:
				var o := Vector2((i % 2) * 2 - 1, (i / 2) * 2 - 1) * h * 0.38
				panel(ci, Rect2(c + o - Vector2(h, h) * 0.28, Vector2(h, h) * 0.56), col, 3)
		"sound", "mute":
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-h * 0.8, -h * 0.28), c + Vector2(-h * 0.4, -h * 0.28), c + Vector2(0, -h * 0.7),
				c + Vector2(0, h * 0.7), c + Vector2(-h * 0.4, h * 0.28), c + Vector2(-h * 0.8, h * 0.28)]), col)
			if kind == "sound":
				ci.draw_arc(c + Vector2(h * 0.05, 0), h * 0.4, -0.9, 0.9, 10, col, w * 0.8, true)
				ci.draw_arc(c + Vector2(h * 0.05, 0), h * 0.75, -0.9, 0.9, 14, col, w * 0.8, true)
			else:
				ci.draw_line(c + Vector2(h * 0.25, -h * 0.35), c + Vector2(h * 0.85, h * 0.35), col, w * 0.8, true)
				ci.draw_line(c + Vector2(h * 0.85, -h * 0.35), c + Vector2(h * 0.25, h * 0.35), col, w * 0.8, true)
		"lock":
			ci.draw_arc(c + Vector2(0, -h * 0.2), h * 0.38, PI, TAU, 14, col, w, true)
			ci.draw_line(c + Vector2(-h * 0.38, -h * 0.2), c + Vector2(-h * 0.38, h * 0.05), col, w, true)
			ci.draw_line(c + Vector2(h * 0.38, -h * 0.2), c + Vector2(h * 0.38, h * 0.05), col, w, true)
			panel(ci, Rect2(c + Vector2(-h * 0.62, 0), Vector2(h * 1.24, h * 0.85)), col, 4)
		"info":
			text(ci, c, "?", int(s * 0.7), col, 0, bold())


# ------------------------------------------------------------------ chips

## Width of an inline block chip of height h: icon, then the bold name.
static func chip_width(type: String, h: float) -> float:
	var fs := int(h * 0.62)
	return h * 0.36 + h * 0.8 + h * 0.2 + text_width(BlockDefs.get_def(type)["name"], fs, bold()) + h * 0.42


## The battery's terminals as round badges: + white on red, − white on black.
## Used on the board's sockets and inside card text, so the minus can't be
## read as a hyphen.
static func draw_terminal(ci: CanvasItem, c: Vector2, r: float, plus: bool) -> void:
	ci.draw_circle(c, r, BAD.darkened(0.15) if plus else Color("06080d"), true, -1.0, true)
	ci.draw_arc(c, r, 0.0, TAU, 32, BAD.lightened(0.35) if plus else Color("aab4c8"), maxf(1.2, r * 0.14), true)
	var a := r * 0.5
	var w := maxf(1.6, r * 0.26)
	ci.draw_line(c - Vector2(a, 0), c + Vector2(a, 0), Color.WHITE, w, true)
	if plus:
		ci.draw_line(c - Vector2(0, a), c + Vector2(0, a), Color.WHITE, w, true)


## A small tile that looks like the block: category colour, white icon, white name.
static func draw_chip(ci: CanvasItem, rect: Rect2, type: String) -> void:
	var def := BlockDefs.get_def(type)
	var h := rect.size.y
	panel(ci, rect, CATS[def["cat"]], h * 0.3)
	var ic := Vector2(rect.position.x + h * 0.36 + h * 0.4, rect.get_center().y)
	draw_icon(ci, type, ic, h * 0.68, Color.WHITE, maxf(1.6, h * 0.09))
	text(ci, Vector2(ic.x + h * 0.4 + h * 0.2, rect.get_center().y), def["name"], int(h * 0.62), Color.WHITE, -1, bold())
