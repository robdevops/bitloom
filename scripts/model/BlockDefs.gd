class_name BlockDefs
extends RefCounted
## The registry of logic blocks: ports, category, teaching text and the
## meaning of their parameters. The stream semantics live in CircuitGraph.

const DEFS := {
	"source": {"name": "INPUT", "inputs": [], "outputs": ["out"], "cat": "io", "sub": "", "desc": ""},
	"goal": {"name": "GOAL", "inputs": ["in"], "outputs": [], "cat": "io", "sub": "", "desc": ""},
	"if": {
		"name": "If", "inputs": ["in"], "outputs": ["yes", "no"], "cat": "flow", "sub": "",
		"desc": "Asks a question about each bead. Beads that match go out YES, the rest go out NO. Tap its label to change the question.",
	},
	"counter": {
		"name": "Count If", "inputs": ["in"], "outputs": ["yes", "no"], "cat": "flow", "sub": "",
		"desc": "Counts beads as they arrive. The first N go out YES, every bead after that goes out NO. Tap its label to change N.",
	},
	"join": {
		"name": "Join", "inputs": ["A", "B"], "outputs": ["out"], "cat": "combine", "sub": "all A, then B",
		"desc": "Sends out every bead from A, then every bead from B.",
	},
	"zip": {
		"name": "Zip", "inputs": ["A", "B"], "outputs": ["out"], "cat": "combine", "sub": "A, B, A, B...",
		"desc": "Takes turns: one bead from A, one from B, one from A... Leftovers follow at the end.",
	},
	"split": {
		"name": "Split", "inputs": ["in"], "outputs": ["A", "B"], "cat": "combine", "sub": "deal A, B, A...",
		"desc": "Deals beads like cards: the first to A, the next to B, and so on.",
	},
	"reverse": {
		"name": "Reverse", "inputs": ["in"], "outputs": ["out"], "cat": "transform", "sub": "last in, first out",
		"desc": "A stack. It collects every bead, then sends them back out newest first.",
	},
	"repeat": {
		"name": "For x N", "inputs": ["in"], "outputs": ["out"], "cat": "transform", "sub": "",
		"desc": "A loop. For each bead that comes in, it sends out N copies. Tap its label to change N.",
	},
	"sort": {
		"name": "Sort", "inputs": ["in"], "outputs": ["out"], "cat": "transform", "sub": "",
		"desc": "Collects every bead, then sends them out smallest first. Tap its label to choose what to sort by.",
	},
	"measure": {
		"name": "Measure", "inputs": ["in"], "outputs": ["out"], "cat": "list", "sub": "",
		"desc": "Turns a whole list into one bead. len() counts the beads, sum() adds up their numbers, max() and min() pick out the biggest and smallest. Tap it to choose which.",
	},
	"slice": {
		"name": "Slice", "inputs": ["in"], "outputs": ["out"], "cat": "list", "sub": "",
		"desc": "Keeps only some positions, like beads[1:4] in Python. Positions count from 0, and the position after the colon is not included. Tap it to set where it starts and stops.",
	},
	"enumerate": {
		"name": "Enumerate", "inputs": ["in"], "outputs": ["out"], "cat": "list", "sub": "(index, bead)",
		"desc": "Pairs every bead with its position, counting from 0, like Python's enumerate(). Each bead comes out as a tuple: (position, bead).",
	},
	"unique": {
		"name": "Unique", "inputs": ["in"], "outputs": ["out"], "cat": "list", "sub": "set()",
		"desc": "Lets each kind of bead through once and drops the repeats, like Python's set(). This one keeps the beads in the order they first appeared.",
	},
	"map": {
		"name": "Map", "inputs": ["in"], "outputs": ["out"], "cat": "transform", "sub": "",
		"desc": "Changes every bead in the same way, like map() or [x + 1 for x in beads] in Python. Tap it to choose the change.",
	},
	"lookup": {
		"name": "Lookup", "inputs": ["in"], "outputs": ["out"], "cat": "dict", "sub": "",
		"desc": "A dictionary maps keys to values. Each bead's colour is a key, and the bead comes out carrying its value, like prices[colour] in Python.",
	},
	"make": {
		"name": "Make", "inputs": ["A", "B"], "outputs": ["out"], "cat": "class", "sub": "",
		"desc": "A class is a template for building objects. This one takes a bead from A and a bead from B and builds one object with two fields, like Fruit(fruit, price) in Python.",
	},
	"get": {
		"name": "Get", "inputs": ["in"], "outputs": ["out"], "cat": "class", "sub": "",
		"desc": "Reads one field from each object, like fruit.price in Python. Tap it to choose the field.",
	},
	"discard": {
		"name": "Discard", "inputs": ["in"], "outputs": ["out"], "cat": "sink", "sub": "",
		"desc": "Throws away the letters you pick and lets the rest through. Switch on NOT to flip it: then you pick the letters to keep, and everything else is thrown away. In Python: [c for c in text if c not in picked].",
	},

	# ------------------------------------------------ Gate House (bits)
	"not": {
		"name": "NOT", "inputs": ["in"], "outputs": ["out"], "cat": "gate", "sub": "flips 0 \u2194 1",
		"desc": "Flips a bit: 0 comes out as 1, and 1 comes out as 0.",
	},
	"and": {
		"name": "AND", "inputs": ["A", "B"], "outputs": ["out"], "cat": "gate", "sub": "1 if both are 1",
		"desc": "Gives 1 only when A and B are both 1. It takes the next bit from each input together.",
	},
	"or": {
		"name": "OR", "inputs": ["A", "B"], "outputs": ["out"], "cat": "gate", "sub": "1 if either is 1",
		"desc": "Gives 1 when A is 1, or B is 1, or both. It gives 0 only when both are 0.",
	},
	"xor": {
		"name": "XOR", "inputs": ["A", "B"], "outputs": ["out"], "cat": "gate", "sub": "1 if they differ",
		"desc": "Exclusive OR: gives 1 when exactly one of A and B is 1, and 0 when they are the same.",
	},
	"nand": {
		"name": "NAND", "inputs": ["A", "B"], "outputs": ["out"], "cat": "gate", "sub": "NOT AND",
		"desc": "An AND with its answer flipped: it gives 0 only when both are 1. Every other gate can be built out of NANDs alone.",
	},
	"nor": {
		"name": "NOR", "inputs": ["A", "B"], "outputs": ["out"], "cat": "gate", "sub": "NOT OR",
		"desc": "An OR with its answer flipped: it gives 1 only when both are 0.",
	},
	"branch": {
		"name": "Branch", "inputs": ["in"], "outputs": ["1", "2"], "cat": "wiring", "sub": "copy to both",
		"desc": "Copies a signal so it can go to two places. In a real chip this is just a wire that splits.",
	},

	# ------------------------------------------------ Memory (feedback and ticks)
	"dff": {
		"name": "Flip-Flop", "inputs": ["D"], "outputs": ["Q"], "cat": "memory", "sub": "remembers 1 bit",
		"desc": "A one-bit memory cell. All through a tick, Q shows the bit it stored at the end of the tick before. When the tick ends it stores whatever is on D. It starts at 0.",
	},

	# ------------------------------------------------ Chips (a solved puzzle as one block)
	"ha": {
		"name": "HA", "inputs": ["A", "B"], "outputs": ["C", "S"], "cat": "chip", "sub": "half adder",
		"desc": "A chip: the Half Adder you built, packed into a single component. It adds two bits. S is the sum bit and C is the carry.",
	},
	"add": {
		"name": "ADD", "inputs": ["A", "B", "Ci"], "outputs": ["Co", "S"], "cat": "chip", "sub": "full adder",
		"desc": "A chip: the Full Adder you built, packed into a single component. It adds three bits: A, B and a carry in (Ci). S is the sum bit and Co is the carry out, which goes to the next column's Ci.",
	},
	"add4": {
		"name": "ADD4", "inputs": ["A", "B"], "outputs": ["Co", "S"], "cat": "chip", "sub": "4-bit adder",
		"in_w": [4, 4], "out_w": [0, 4],
		"desc": "A chip: the Ripple Carry circuit you built, packed into a single component. A and B are 4-bit words, each on one thick wire. S is the 4-bit sum, and Co is the carry out of the last column: one bit, worth 16.",
	},

	# ------------------------------------------------ Power Plant (electronics)
	"bulb": {
		"name": "Bulb", "inputs": ["in"], "outputs": ["out"], "cat": "light", "sub": "",
		"desc": "Lights up when current flows through it. More current makes it brighter. Its resistance is 6 ohms. Tap it to choose which bulb it is.",
	},
	"resistor": {
		"name": "Resistor", "inputs": ["in"], "outputs": ["out"], "cat": "resist", "sub": "",
		"desc": "Resists the current, so less flows: that dims a bulb in the same loop. Ohms measure how hard it resists. Tap it to change its ohms.",
	},
	"switch": {
		"name": "Switch", "inputs": ["in"], "outputs": ["out"], "cat": "control", "sub": "",
		"desc": "Closed, it lets current through. Open, it breaks the loop and nothing flows. The SWITCH SEQUENCE strip shows when each switch is closed. Tap it to choose which switch it is.",
	},
	"relay": {
		"name": "Relay", "inputs": ["coil", "switch"], "outputs": ["coil", "switch"], "cat": "control", "sub": "",
		"desc": "Two separate circuits in one box. Current through the coil (left sockets) makes a magnet, and the magnet moves the switch (right sockets), which sits in a loop of its own. 'Normally' means with no power on the coil. A normally open (NO) relay is open until the coil is powered, then it closes. A normally closed (NC) relay is closed until the coil is powered, then it opens. Tap it to choose. Relays were the first computer logic.",
	},
	"diode": {
		"name": "Diode", "inputs": ["in"], "outputs": ["out"], "cat": "control", "sub": "one way only",
		"desc": "A one-way street for current. It lets current through from its top socket to its bottom socket, and blocks anything trying to come back the other way.",
	},
	"led": {
		"name": "LED", "inputs": ["in"], "outputs": ["out"], "cat": "light", "sub": "",
		"desc": "A light-emitting diode: a lamp that is also a diode. It lights when current flows through it from top to bottom, and blocks current the other way. Tap it to choose which lamp it is.",
	},
	"transistor": {
		"name": "Transistor", "inputs": ["gate", "in"], "outputs": ["out"], "cat": "control", "sub": "",
		"desc": "A switch with no moving parts. While the voltage on its gate (left socket) is high, current can flow from 'in' to 'out'. The gate is insulated and takes no current: it only senses the voltage. A relay does the same job with a magnet, but a transistor is tiny and fast. A computer chip holds billions of them.",
	},
}

## The block families. A level only ever uses blocks from its own pack.
const CODING_TOOLS: Array[String] = [
	"if", "counter", "join", "zip", "split", "reverse", "repeat", "sort",
	"measure", "slice", "enumerate", "unique", "map", "lookup", "make", "get", "discard",
]
const GATE_TOOLS: Array[String] = ["not", "and", "or", "xor", "nand", "nor"]
const POWER_TOOLS: Array[String] = ["bulb", "led", "resistor", "switch", "relay", "diode", "transistor"]
## Parts that give light and are named after a GOAL-strip lamp (L1, L2, Q).
const LAMPS: Array[String] = ["bulb", "led"]
const MEMORY_TOOLS: Array[String] = ["not", "and", "or", "xor", "nand", "nor", "dff"]
const MILL_TOOLS: Array[String] = ["not", "and", "or", "xor", "nand", "nor", "ha", "add", "add4"]
## Chips: a block that behaves like the answer to the puzzle it came from.
## It is unlocked by solving that puzzle, and its ports are that puzzle's
## INPUT and GOAL sockets, in order. A word chip (WORD_CHIPS) is the same
## circuit with its bit sockets gathered into words: ADD4 takes A3..A0 as one
## word A, B3..B0 as one word B, and gives S3..S0 as one word S beside S4.
const CHIPS := {
	"ha": "res://levels/gates/09_half_adder.json",
	"add": "res://levels/gates/10_full_adder.json",
	"add4": "res://levels/mill/03_ripple_carry.json",
}
const WORD_CHIPS: Array[String] = ["add4"]
## True on phones and in small windows, where long labels are shortened
## (a relay shows NO or NC). Set by the board whenever its size changes.
static var compact := false
## Phones, and windows under this many real pixels wide, count as compact.
const COMPACT_BELOW := 1000
static var _chip_rows := {} # chip type -> {"010": [0, 1]}

## Ohms of the parts that don't have a setting.
const BULB_OHMS := 6.0
const COIL_OHMS := 6.0
const LED_OHMS := 6.0

## Toolbar order.
const TOOL_ORDER: Array[String] = [
	"if", "counter", "join", "zip", "split", "reverse", "repeat", "sort",
	"measure", "slice", "enumerate", "unique", "map", "lookup", "make", "get", "discard",
	"not", "and", "or", "xor", "nand", "nor", "branch", "dff", "ha", "add", "add4",
	"bulb", "led", "resistor", "switch", "relay", "diode", "transistor",
]
## Blocks set up with an editor dialog instead of tapping through options.
const EDITED: Array[String] = ["discard", "slice"]
## Blocks whose output beads are new data, built inside the block.
const BUILDERS: Array[String] = ["measure", "enumerate", "map", "lookup", "make", "get"]


## The blocks a pack's puzzles draw from.
static func tools_for(pack: String) -> Array[String]:
	match pack:
		"gates":
			return GATE_TOOLS
		"memory":
			return MEMORY_TOOLS
		"mill":
			return MILL_TOOLS
		"power", "relay":
			return POWER_TOOLS
	return CODING_TOOLS


static func get_def(t: String) -> Dictionary:
	return DEFS.get(t, {})


static func n_in(t: String) -> int:
	return (DEFS[t]["inputs"] as Array).size() if DEFS.has(t) else 0


static func n_out(t: String) -> int:
	return (DEFS[t]["outputs"] as Array).size() if DEFS.has(t) else 0


static func port_name(t: String, is_input: bool, idx: int) -> String:
	var arr: Array = DEFS[t]["inputs"] if is_input else DEFS[t]["outputs"]
	return arr[idx] if idx < arr.size() else ""


## How many bits wide a socket is: 0 for an ordinary one-bit socket, 4 for a
## socket that takes a thick wire carrying a 4-bit word.
static func port_width(t: String, is_input: bool, idx: int) -> int:
	var arr: Array = DEFS.get(t, {}).get("in_w" if is_input else "out_w", [])
	return int(arr[idx]) if idx >= 0 and idx < arr.size() else 0


## The parameter values a block can cycle through, derived from the beads
## present in a level so only meaningful questions are offered.
static func param_options(t: String, source: Array) -> Array:
	match t:
		"if":
			var opts: Array = []
			for c in _colors(source):
				opts.append("color=" + c)
			if _has_values(source):
				opts.append("even")
				opts.append("odd")
			if _has_rows(source):
				var n: int = (source[0] as Bead).cells.size()
				for k in n:
					for c in _cell_colors(source, k):
						opts.append("cell%d=%s" % [k, c])
			return opts if not opts.is_empty() else ["even"]
		"counter":
			return ["first=1", "first=2", "first=3", "first=4", "first=5"]
		"repeat":
			return ["n=2", "n=3"]
		"measure":
			return ["len", "sum", "max", "min"]
		"discard":
			return ["drop:"]
		"slice":
			return ["0:3"]
		"bulb", "led":
			return ["L1"]
		"resistor":
			return ["r=6", "r=12", "r=3"]
		"switch":
			return ["sw=A"]
		"relay":
			return ["relay=NO", "relay=NC"]
		"map":
			return ["+1", "x2", "-1", "x10"]
		"sort":
			var opts: Array = []
			if _has_values(source):
				opts.append("value")
			if _has_rows(source):
				for k in (source[0] as Bead).cells.size():
					opts.append("cell%d" % k)
			return opts if not opts.is_empty() else ["value"]
	return [""]


static func has_params(t: String) -> bool:
	return t in ["if", "counter", "repeat", "sort", "measure", "slice", "map", "lookup", "make", "get", "discard",
		"bulb", "led", "resistor", "switch", "relay"]


## What a player calls this kind of thing: a gate, a chip, an electronic
## component, or (in Coding) a block.
static func kind(t: String) -> String:
	if t in CODING_TOOLS:
		return "block"
	if is_chip(t):
		return "chip"
	if DEFS.has(t) and DEFS[t]["cat"] == "gate":
		return "gate"
	return "component"


static func is_chip(t: String) -> bool:
	return CHIPS.has(t)


## A chip's output bits for these input bits: the row of its puzzle's truth
## table (INPUT strip against GOAL strip) that matches. A word chip takes and
## gives whole words as numbers; the tests check it against its puzzle's
## reference circuit for every pair of words.
static func chip_out(t: String, ins: Array) -> Array:
	if t == "add4":
		# two 4-bit words in; the 4-bit sum and the carry out of the last column
		var total := (int(ins[0]) & 15) + (int(ins[1]) & 15) if ins.size() >= 2 else 0
		return [(total >> 4) & 1, total & 15]
	if not _chip_rows.has(t):
		var rows := {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(CHIPS[t]))
		if d is Dictionary:
			var src: Array = d.get("source", [])
			var goal: Array = d.get("goal", [])
			for k in mini(src.size(), goal.size()):
				var outs: Array = []
				for c in (goal[k] if goal[k] is Array else [goal[k]]):
					outs.append(1 if str(c) == "1" else 0)
				rows["".join(PackedStringArray(src[k] if src[k] is Array else [src[k]]))] = outs
		_chip_rows[t] = rows
	var key := ""
	for v in ins:
		key += "1" if int(v) == 1 else "0"
	var out: Array = _chip_rows[t].get(key, [])
	if out.is_empty():
		for k in n_out(t):
			out.append(0)
	return out


## Gate logic on two bits.
static func gate(t: String, a: int, b: int) -> int:
	match t:
		"not":
			return 1 - a
		"and":
			return a & b
		"or":
			return a | b
		"xor":
			return a ^ b
		"nand":
			return 1 - (a & b)
		"nor":
			return 1 - (a | b)
	return 0


## The ohms a part adds between its terminals (resistor, bulb, relay coil).
static func ohms(t: String, param: String) -> float:
	match t:
		"bulb":
			return BULB_OHMS
		"resistor":
			return maxf(0.5, float(param.substr(2))) if param.begins_with("r=") else 6.0
		"relay":
			return COIL_OHMS
		"led":
			return LED_OHMS
	return 0.0


## Does a bead pass an If question?
static func test(param: String, b: Bead) -> bool:
	if param.begins_with("color="):
		return not b.is_row() and b.color == param.substr(6)
	if param == "even":
		return b.value >= 0 and b.value % 2 == 0
	if param == "odd":
		return b.value >= 0 and b.value % 2 == 1
	if param.begins_with("cell"):
		var k := int(param.substr(4, 1))
		var c := param.substr(6)
		return b.is_row() and k < b.cells.size() and b.cells[k]["c"] == c
	return false


static func param_int(param: String) -> int:
	return int(param.get_slice("=", 1))


static func sort_key(param: String, b: Bead) -> float:
	if param == "value":
		return float(b.value) if b.value >= 0 else 1000.0 + Bead.ORDER.find(b.color)
	if param.begins_with("cell") and b.is_row():
		var k := field_index(param.substr(4))
		if k < b.cells.size():
			var cell: Dictionary = b.cells[k]
			return float(cell["v"]) if cell["v"] >= 0 else 1000.0 + Bead.ORDER.find(cell["c"])
	return 0.0


## Returns [text, swatch colour name or ""] for a block's parameter chip.
static func is_compact(window_width: int) -> bool:
	return window_width < COMPACT_BELOW or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


static func param_label(param: String) -> Array:
	if param.begins_with("color="):
		return [param.substr(6) + "?", param.substr(6)]
	if param == "even" or param == "odd":
		return [param + "?", ""]
	if param.begins_with("cell") and param.contains("="):
		var k := int(param.substr(4, 1))
		var c := param.substr(6)
		# shaped like the tuple it expects: (_, blue)? asks about the second item
		if k == 0:
			return ["(%s, \u2026)?" % c, c]
		return ["(" + "_, ".repeat(k) + c + ")?", c]
	if param.begins_with("first="):
		return ["first %d" % param_int(param), ""]
	if param.begins_with("n="):
		return ["x %d" % param_int(param), ""]
	if param == "value":
		return ["by number", ""]
	if param.begins_with("cell"):
		var f := param.substr(4)
		return ["by ." + f.get_slice(":", 1) if ":" in f else "by col %d" % (int(f) + 1), ""]
	if param.begins_with("drop:") or param.begins_with("keep:"):
		var picked := spaced(param.substr(5))
		if param.begins_with("keep:"):
			return ["NOT " + picked, ""]
		return ["drop " + picked if picked != "" else "pick letters", ""]
	if param in ["len", "sum", "max", "min"]:
		return [param + "()", ""]
	if is_slice(param):
		return ["[%s]" % param, ""]
	if param.begins_with("+") or param.begins_with("-"):
		return ["x %s %s" % [param.substr(0, 1), param.substr(1)], ""]
	if param.begins_with("x") and param.substr(1).is_valid_int():
		return ["x * " + param.substr(1), ""]
	if param.begins_with("paint="):
		return ["paint " + param.substr(6), param.substr(6)]
	if param.begins_with("dict:"):
		return [param.get_slice(":", 1) + "[x]", ""]
	if param.begins_with("class:"):
		return [param.get_slice(":", 1) + "()", ""]
	if param.begins_with("field:"):
		return ["." + param.get_slice(":", 2), ""]
	if param.begins_with("r="):
		return [param.substr(2) + " \u03a9", ""]
	if param.begins_with("sw="):
		return ["switch " + param.substr(3), ""]
	if param == "relay=NO":
		return ["NO" if compact else "normally open", ""]
	if param == "relay=NC":
		return ["NC" if compact else "normally closed", ""]
	return [param, ""]


## "lo w" -> "l o _ w" for a block label (a space shows as _).
static func spaced(letters: String) -> String:
	var parts := PackedStringArray()
	for ch in letters:
		parts.append("_" if ch == " " else ch)
	return " ".join(parts)


## Does Discard throw this bead away?
static func discards(param: String, b: Bead) -> bool:
	var picked := b.is_letter() and param.substr(5).contains(b.letter)
	return not picked if param.begins_with("keep:") else picked


## The different letters in a list of beads, in alphabetical order (space first).
static func letters_in(beads: Array) -> Array[String]:
	var seen := {}
	for b in beads:
		if (b as Bead).is_letter():
			seen[b.letter] = true
	var out: Array[String] = []
	out.assign(seen.keys())
	out.sort()
	return out


static func is_slice(param: String) -> bool:
	var digits := param.replace(":", "")
	return param.contains(":") and (digits == "" or digits.is_valid_int())


## "1" or "1:price" -> 1
static func field_index(f: String) -> int:
	return int(f.get_slice(":", 0))


## "dict:prices:r3,y1,g2" -> {"red": 3, "yellow": 1, "green": 2}
static func dict_of(param: String) -> Dictionary[String, int]:
	var d: Dictionary[String, int] = {}
	for pair in param.get_slice(":", 2).split(",", false):
		var cell := Bead.parse_cell(pair)
		d[cell["c"]] = cell["v"]
	return d


## Python-style slice "a:b:c" (any part may be empty) applied to n items.
static func slice_indices(param: String, n: int) -> Array[int]:
	var parts := param.split(":")
	var start := int(parts[0]) if parts.size() > 0 and parts[0] != "" else 0
	var stop := int(parts[1]) if parts.size() > 1 and parts[1] != "" else n
	var step := int(parts[2]) if parts.size() > 2 and parts[2] != "" else 1
	var out: Array[int] = []
	var k := start
	while k < mini(stop, n) and step > 0:
		out.append(k)
		k += step
	return out


## Applies a Map change to one bead, returning a new bead.
static func mapped(param: String, b: Bead) -> Bead:
	var out := b.clone()
	var v := maxi(b.value, 0)
	if param.begins_with("paint="):
		out.color = param.substr(6)
	elif param.begins_with("+"):
		out.value = v + int(param.substr(1))
	elif param.begins_with("-"):
		out.value = maxi(0, v - int(param.substr(1)))
	elif param.begins_with("x"):
		out.value = v * int(param.substr(1))
	return out


static func _colors(source: Array) -> Array:
	var seen := {}
	for b in source:
		if not (b as Bead).is_row():
			seen[b.color] = true
	var out: Array = []
	for c in Bead.ORDER:
		if seen.has(c):
			out.append(c)
	return out


static func _cell_colors(source: Array, k: int) -> Array:
	var seen := {}
	for b in source:
		if (b as Bead).is_row() and k < b.cells.size():
			seen[b.cells[k]["c"]] = true
	var out: Array = []
	for c in Bead.ORDER:
		if seen.has(c):
			out.append(c)
	return out


static func _has_values(source: Array) -> bool:
	for b in source:
		if (b as Bead).value >= 0:
			return true
	return false


static func _has_rows(source: Array) -> bool:
	return not source.is_empty() and (source[0] as Bead).is_row()
