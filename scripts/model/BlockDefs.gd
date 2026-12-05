class_name BlockDefs
extends RefCounted
## The registry of logic blocks: ports, category, teaching text and the
## meaning of their parameters. The stream semantics live in CircuitGraph.

const DEFS := {
	"source": {"name": "IN", "inputs": [], "outputs": ["out"], "cat": "io", "sub": "", "desc": ""},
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
	"bin": {
		"name": "Bin", "inputs": ["in"], "outputs": [], "cat": "sink", "sub": "discard",
		"desc": "Throws beads away on purpose. A bead with no wire to follow spills, and spills fail the level!",
	},
}

## Toolbar order.
const TOOL_ORDER := ["if", "counter", "join", "zip", "split", "reverse", "repeat", "sort", "bin"]


static func get_def(t: String) -> Dictionary:
	return DEFS.get(t, {})


static func n_in(t: String) -> int:
	return (DEFS[t]["inputs"] as Array).size() if DEFS.has(t) else 0


static func n_out(t: String) -> int:
	return (DEFS[t]["outputs"] as Array).size() if DEFS.has(t) else 0


static func port_name(t: String, is_input: bool, idx: int) -> String:
	var arr: Array = DEFS[t]["inputs"] if is_input else DEFS[t]["outputs"]
	return arr[idx] if idx < arr.size() else ""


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
	return t in ["if", "counter", "repeat", "sort"]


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
		var k := int(param.substr(4))
		if k < b.cells.size():
			var cell: Dictionary = b.cells[k]
			return float(cell["v"]) if cell["v"] >= 0 else 1000.0 + Bead.ORDER.find(cell["c"])
	return 0.0


## Returns [text, swatch colour name or ""] for a block's parameter chip.
static func param_label(param: String) -> Array:
	if param.begins_with("color="):
		return [param.substr(6) + "?", param.substr(6)]
	if param == "even" or param == "odd":
		return [param + "?", ""]
	if param.begins_with("cell") and param.contains("="):
		var k := int(param.substr(4, 1))
		var c := param.substr(6)
		return ["col %d %s?" % [k + 1, c], c]
	if param.begins_with("first="):
		return ["first %d" % param_int(param), ""]
	if param.begins_with("n="):
		return ["x %d" % param_int(param), ""]
	if param == "value":
		return ["by number", ""]
	if param.begins_with("cell"):
		return ["by col %d" % (int(param.substr(4)) + 1), ""]
	return [param, ""]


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
