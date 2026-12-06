class_name Bead
extends RefCounted
## One piece of data travelling through a circuit.
##
## A bead is either a plain bead (a colour, optionally with a number) or a
## "row" bead: a small table row made of several cells, each with its own
## colour and optional number.

const CODES := {
	"r": "red", "o": "orange", "y": "yellow", "g": "green", "c": "cyan",
	"b": "blue", "p": "purple", "k": "grey", "w": "white",
	# Gate House bits, and Power Plant bulb states
	"0": "off", "1": "on", "L": "lit", "D": "dim", "X": "unlit",
	# Arithmetic: a whole word on one thick wire, "W9" is a word holding 9
	"W": "word",
}
const BULB_WORDS := {"lit": "lit", "dim": "dim", "unlit": "off"}
## Canonical colour order, used for option lists and for sorting by colour.
const ORDER := ["red", "orange", "yellow", "green", "cyan", "blue", "purple", "grey", "white"]

static var _uid := 0

var uid: int
var color: String = "grey"
var value: int = -1
var cells: Array = [] # Array of {"c": String, "v": int}
var letter := "" ## a text bead: one character (may be a space)


func _init() -> void:
	_uid += 1
	uid = _uid


## Parses a bead from level data.
## "r" is a red bead, "b7" is a blue bead showing 7,
## ["g", "b5", "y"] is a row bead with three cells.
static func parse(spec) -> Bead:
	var b := Bead.new()
	if spec is String and spec.begins_with("'") and spec.length() == 2:
		b.color = "white"
		b.letter = spec.substr(1)
		return b
	if spec is Array:
		b.color = "white"
		for s in spec:
			b.cells.append(parse_cell(str(s)))
	else:
		var cell := parse_cell(str(spec))
		b.color = cell["c"]
		b.value = cell["v"]
	return b


static func parse_cell(s: String) -> Dictionary:
	var col: String = CODES.get(s.substr(0, 1), "grey")
	var v := -1
	if s == "0" or s == "1":
		v = int(s) # a bit shows its value
	elif s.length() > 1:
		v = int(s.substr(1))
	return {"c": col, "v": v}


## A bit: 0 (off) or 1 (on).
static func bit(v: int) -> Bead:
	var b := Bead.new()
	b.color = "on" if v == 1 else "off"
	b.value = 1 if v == 1 else 0
	return b


## A word: several bits carried side by side on one thick wire, held as the
## number they spell. How many bits wide it is belongs to the socket it is on.
static func word(v: int) -> Bead:
	var b := Bead.new()
	b.color = "word"
	b.value = maxi(v, 0)
	return b


func is_word() -> bool:
	return not is_row() and color == "word"


## A bulb's state: "lit", "dim" or "unlit".
static func bulb(state: String) -> Bead:
	var b := Bead.new()
	b.color = state
	return b


func is_bit() -> bool:
	return not is_row() and (color == "on" or color == "off")


## The bit a bead carries (anything that isn't a 1 counts as 0).
func bit_value() -> int:
	return 1 if color == "on" or value == 1 else 0


## A plain grey bead showing a number (what len() and sum() give back).
static func number(v: int) -> Bead:
	var b := Bead.new()
	b.color = "grey"
	b.value = v
	return b


static func from_cell(cell: Dictionary) -> Bead:
	var b := Bead.new()
	b.color = cell["c"]
	b.value = cell["v"]
	return b


static func row(cells_in: Array) -> Bead:
	var b := Bead.new()
	b.color = "white"
	b.cells = cells_in.duplicate(true)
	return b


## The bead as table cells: one cell for a plain bead, its cells for a row.
func as_cells() -> Array:
	return cells.duplicate(true) if is_row() else [{"c": color, "v": value}]


func is_row() -> bool:
	return not cells.is_empty()


func clone() -> Bead:
	var b := Bead.new()
	b.color = color
	b.value = value
	b.cells = cells.duplicate(true)
	b.letter = letter
	return b


## Level data for a text: "hi!" -> ["'h", "'i", "'!"]
static func letters(text: String) -> Array:
	var out: Array = []
	for ch in text:
		out.append("'" + ch)
	return out


func is_letter() -> bool:
	return letter != ""


## Identity used to compare a result against the goal.
func key() -> String:
	if is_letter():
		return "chr:" + letter
	if is_row():
		var parts := PackedStringArray()
		for c in cells:
			parts.append("%s%d" % [c["c"], c["v"]])
		return "row:" + ",".join(parts)
	return "%s%d" % [color, value]


## Human readable description for feedback messages.
func describe() -> String:
	if is_letter():
		return "a space" if letter == " " else "'%s'" % letter
	if is_row():
		var parts := PackedStringArray()
		for c in cells:
			parts.append(str(c["v"]) if c["v"] >= 0 else BULB_WORDS.get(c["c"], str(c["c"])))
		return "row [" + ", ".join(parts) + "]"
	if is_bit() or is_word():
		return str(value)
	if BULB_WORDS.has(color):
		return BULB_WORDS[color]
	if value >= 0:
		return "%s %d" % [color, value]
	return color
