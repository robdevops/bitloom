class_name LevelData
extends RefCounted
## A puzzle loaded from levels/<pack>/NN_name.json.

const LOGIC_PACK := [
	"res://levels/logic/01_hello_wire.json",
	"res://levels/logic/02_secret_message.json",
	"res://levels/logic/03_only_red.json",
	"res://levels/logic/04_reds_first.json",
	"res://levels/logic/05_traffic_light.json",
	"res://levels/logic/06_backwards.json",
	"res://levels/logic/07_echo.json",
	"res://levels/logic/08_checkerboard.json",
	"res://levels/logic/09_rotate.json",
	"res://levels/logic/10_countdown.json",
	"res://levels/logic/11_spreadsheet.json",
	"res://levels/data/12_how_many.json",
	"res://levels/data/13_high_score.json",
	"res://levels/data/14_add_it_up.json",
	"res://levels/data/15_slice.json",
	"res://levels/data/16_where.json",
	"res://levels/data/17_no_repeats.json",
	"res://levels/data/18_level_up.json",
	"res://levels/data/19_comprehension.json",
	"res://levels/data/20_price_list.json",
	"res://levels/data/21_class_act.json",
]
const GATE_PACK := [
	"res://levels/gates/01_flip_it.json",
	"res://levels/gates/02_both_keys.json",
	"res://levels/gates/03_either_way.json",
	"res://levels/gates/04_three_keys.json",
	"res://levels/gates/05_not_both.json",
	"res://levels/gates/06_odd_one_out.json",
	"res://levels/gates/07_build_xor.json",
	"res://levels/gates/08_nand_magic.json",
	"res://levels/gates/09_half_adder.json",
	"res://levels/gates/10_full_adder.json",
]
const POWER_PACK := [
	"res://levels/power/01_first_light.json",
	"res://levels/power/02_switch_on.json",
	"res://levels/power/03_dimmer.json",
	"res://levels/power/04_in_a_row.json",
	"res://levels/power/05_side_by_side.json",
	"res://levels/power/06_shortcut.json",
	"res://levels/power/07_both_switches.json",
	"res://levels/power/08_either_switch.json",
	"res://levels/power/09_one_way.json",
	"res://levels/power/10_either_lamp.json",
	"res://levels/power/11_inverter.json",
	"res://levels/power/12_changeover.json",
	"res://levels/power/13_no_moving_parts.json",
	"res://levels/power/14_two_transistors.json",
]
const RELAY_PACK := [
	"res://levels/relay/01_relay_not.json",
	"res://levels/relay/02_relay_and.json",
	"res://levels/relay/03_relay_or.json",
	"res://levels/relay/04_relay_nand.json",
	"res://levels/relay/05_relay_nor.json",
	"res://levels/relay/06_pull_up.json",
	"res://levels/relay/07_transistor_nand.json",
	"res://levels/relay/08_relay_xor.json",
]
const MILL_PACK := [
	"res://levels/mill/00_double_it.json",
	"res://levels/mill/01_place_value.json",
	"res://levels/mill/02_two_columns.json",
	"res://levels/mill/03_ripple_carry.json",
	"res://levels/mill/04_add_one.json",
	"res://levels/mill/05_below_zero.json",
	"res://levels/mill/06_take_away.json",
	"res://levels/mill/07_same_number.json",
	"res://levels/mill/08_add_or_subtract.json",
	"res://levels/mill/09_word_wires.json",
]
const MEMORY_PACK := [
	"res://levels/memory/01_stay_on.json",
	"res://levels/memory/02_off_switch.json",
	"res://levels/memory/03_sr_latch.json",
	"res://levels/memory/04_gated_latch.json",
	"res://levels/memory/05_one_tick_late.json",
	"res://levels/memory/06_two_ticks_late.json",
	"res://levels/memory/07_toggle.json",
	"res://levels/memory/08_counter.json",
	"res://levels/memory/09_load_and_hold.json",
	"res://levels/memory/10_spot_the_rise.json",
]
## The puzzle order of save version 4, when saves stored positions in this
## list. Frozen: it is only used to bring old saves up to date, so it is
## written out in full and must never follow changes to the pack lists above.
const V4_ORDER := [
	"res://levels/logic/01_hello_wire.json",
	"res://levels/logic/02_secret_message.json",
	"res://levels/logic/03_only_red.json",
	"res://levels/logic/04_reds_first.json",
	"res://levels/logic/05_traffic_light.json",
	"res://levels/logic/06_backwards.json",
	"res://levels/logic/07_echo.json",
	"res://levels/logic/08_checkerboard.json",
	"res://levels/logic/09_rotate.json",
	"res://levels/logic/10_countdown.json",
	"res://levels/logic/11_spreadsheet.json",
	"res://levels/data/12_how_many.json",
	"res://levels/data/13_high_score.json",
	"res://levels/data/14_add_it_up.json",
	"res://levels/data/15_slice.json",
	"res://levels/data/16_where.json",
	"res://levels/data/17_no_repeats.json",
	"res://levels/data/18_level_up.json",
	"res://levels/data/19_comprehension.json",
	"res://levels/data/20_price_list.json",
	"res://levels/data/21_class_act.json",
	"res://levels/gates/01_flip_it.json",
	"res://levels/gates/02_both_keys.json",
	"res://levels/gates/03_either_way.json",
	"res://levels/gates/04_three_keys.json",
	"res://levels/gates/05_not_both.json",
	"res://levels/gates/06_odd_one_out.json",
	"res://levels/gates/07_build_xor.json",
	"res://levels/gates/08_nand_magic.json",
	"res://levels/gates/09_half_adder.json",
	"res://levels/gates/10_full_adder.json",
	"res://levels/power/01_first_light.json",
	"res://levels/power/02_switch_on.json",
	"res://levels/power/03_dimmer.json",
	"res://levels/power/04_in_a_row.json",
	"res://levels/power/05_side_by_side.json",
	"res://levels/power/06_shortcut.json",
	"res://levels/power/07_both_switches.json",
	"res://levels/power/08_either_switch.json",
	"res://levels/power/09_inverter.json",
	"res://levels/power/10_changeover.json",
	"res://levels/memory/01_stay_on.json",
	"res://levels/memory/02_off_switch.json",
	"res://levels/memory/03_sr_latch.json",
	"res://levels/memory/04_gated_latch.json",
	"res://levels/memory/05_one_tick_late.json",
	"res://levels/memory/06_two_ticks_late.json",
	"res://levels/memory/07_toggle.json",
	"res://levels/memory/08_counter.json",
	"res://levels/memory/09_load_and_hold.json",
	"res://levels/memory/10_spot_the_rise.json",
]
## Every puzzle; a pack's puzzles sit together, in play order. Saves name
## puzzles by file, so this order can change freely.
const ALL := LOGIC_PACK + GATE_PACK + POWER_PACK + MEMORY_PACK + RELAY_PACK + MILL_PACK
## Tab order, bottom layer first: each subject builds on the one before.
## Electricity makes switches, switches make gates, gates make arithmetic and
## memory, and code runs on all of it.
const PACKS := ["power", "relay", "gates", "mill", "memory", "logic"]
const PACK_NAMES := {"logic": "Coding", "gates": "Logic Gates", "memory": "Memory", "power": "Electronics", "relay": "Relay Room", "mill": "Arithmetic"}

## From this puzzle on, every block type is in the toolbox, with no limit.
const OPEN_TOOLBOX_FROM := 12
const UNLIMITED := 99

var id := 0
var pack := "logic"
var title := ""
var concept := ""
var brief := ""
## Optional truth table for the ? card: {"heads": [...], "rows": [[...], ...]}.
var table: Dictionary = {}
## A worked-sums paragraph shown under the truth table on the puzzle's card.
var sums: String = ""
var hint := ""
var source_specs: Array = []
var goal_specs: Array = []
var goal: Array = [] # Array[Bead]
var tools: Dictionary[String, int] = {} # block type -> how many may be placed
var stars: Array = [99, 99] # max blocks for 3 stars, for 2 stars
var new_blocks: Array = []
var options: Dictionary = {} # optional per-type override of param options
## Parts a solution must use, {type: how many}: the puzzle is about that part,
## even where a simpler circuit would light the same lamps.
var require: Dictionary = {}
## Extra lists a coding circuit must also get right: [{"source": [...],
## "goal": [...]}]. They are not shown. A circuit that matches the shown
## beads but fails one of these only fits this one list: a shortcut.
var checks: Array = []
## Tailored words for this puzzle's shortcut card: why the known way round
## the lesson is not a general solution. Replaces the stock explanation.
var shortcut_note: String = ""
## What each row means as ordinary numbers, written by the level generator:
## {"in": ["2 + 3", ...], "out": ["5", ...]}, one entry per INPUT row and per
## GOAL row. Shown under the rows on the strips. Empty on most packs.
var labels: Dictionary = {}
## How many bits wide each INPUT and GOAL socket is, {"in": [4, 4], "out":
## [0, 4]}: 0 is an ordinary one-bit socket, 4 takes a thick wire carrying a
## 4-bit word. Empty on every puzzle but the one about word wires.
var widths: Dictionary = {}
## Gate House and Power Plant: names of the INPUT sockets (bits, or switches)
## and of the GOAL sockets (bits, or bulbs). One unnamed socket each otherwise.
var inputs: Array = []
var outputs: Array = []
var battery := 6.0 ## Power Plant: volts
## The chip (a BlockDefs.CHIPS type) that solving this puzzle unlocks, or "".
var chip := ""
var solution: Dictionary = {}
var path := ""

var _source_sample: Array = []


const SUBJECTS_FILE := "res://levels/subjects.json"
static var _subjects: Array = []


## The subjects (sections of the level list), each with its intro card text.
static func subjects() -> Array:
	if _subjects.is_empty():
		var f := FileAccess.open(SUBJECTS_FILE, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			if data is Array:
				_subjects = data
	return _subjects


## The subject whose first puzzle is global index i, or {}.
static func subject_starting_at(i: int) -> Dictionary:
	for s in subjects():
		if ALL.find(s.get("first", "")) == i:
			return s
	return {}


## The subject for a section of the level list, or {}.
static func subject_for(pack: String, section: int) -> Dictionary:
	for s in subjects():
		if s.get("pack", "") == pack and int(s.get("section", 0)) == section:
			return s
	return {}


static func load_file(p: String) -> LevelData:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("Cannot open level " + p)
		return null
	var d = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		push_error("Bad level JSON " + p)
		return null
	var l := LevelData.new()
	l.path = p
	l.id = int(d.get("id", 0))
	l.pack = d.get("pack", "logic")
	l.title = d.get("title", "")
	l.concept = d.get("concept", "")
	l.brief = d.get("brief", "")
	l.table = d.get("table", {})
	l.sums = d.get("sums", "")
	l.hint = d.get("hint", "")
	l.source_specs = d.get("source", [])
	l.goal_specs = d.get("goal", [])
	var raw: Dictionary = d.get("tools", {})
	for t in raw:
		l.tools[str(t)] = int(raw[t])
	l.inputs = d.get("inputs", [])
	l.outputs = d.get("outputs", [])
	l.battery = float(d.get("battery", 6.0))
	if l.pack == "logic" and l.id >= OPEN_TOOLBOX_FROM:
		for t in BlockDefs.CODING_TOOLS:
			if not l.tools.has(t):
				l.tools[t] = UNLIMITED
	var s: Array = d.get("stars", [99, 99])
	l.stars = [int(s[0]), int(s[1])]
	l.new_blocks = d.get("new_blocks", [])
	l.options = d.get("options", {})
	l.require = d.get("require", {})
	l.checks = d.get("checks", [])
	l.shortcut_note = d.get("shortcut_note", "")
	l.labels = d.get("labels", {})
	l.widths = d.get("widths", {})
	l.chip = d.get("chip", "")
	l.solution = d.get("solution", {})
	l.goal = []
	for spec in l.goal_specs:
		l.goal.append(Bead.parse(spec))
	l._source_sample = l.fresh_source()
	return l


## New bead instances for one run.
func fresh_source() -> Array:
	var out: Array = []
	for spec in source_specs:
		out.append(Bead.parse(spec))
	return out


## Sockets on the INPUT strip and on the GOAL strip.
func n_in_ports() -> int:
	return 1 if is_power() or inputs.size() <= 1 else inputs.size()


func n_out_ports() -> int:
	return 1 if is_power() or outputs.size() <= 1 else outputs.size()


## True for every pack that runs on the circuit solver: Electronics, and the
## Relay Room, where gates are built from relays and transistors.
func is_power() -> bool:
	return pack == "power" or pack == "relay"


## What the things on the board are called in this pack: blocks of code in
## Coding, components everywhere else (gates, chips, bulbs, relays...).
func part_word(count := 2) -> String:
	var w := "block" if pack == "logic" else "component"
	return w if count == 1 else w + "s"


## Bits and power can be peeked at (every wire's value for one step); the
## coloured beads of Coding can't.
func can_peek() -> bool:
	return pack != "logic"


## Puzzles whose beads are bits worked on by gates, with a truth table on the
## strips: Logic Gates and Arithmetic.
func is_bits() -> bool:
	return pack == "gates" or pack == "mill"


## True when the rows on the strips carry plain-number labels.
func has_labels() -> bool:
	return not (labels.get("in", []) as Array).is_empty() or not (labels.get("out", []) as Array).is_empty()


## The plain-number label of INPUT row i (top) or GOAL row i, or "".
func row_label(top: bool, i: int) -> String:
	var list: Array = labels.get("in" if top else "out", [])
	return str(list[i]) if i >= 0 and i < list.size() else ""


## Step i as one line, "2 + 3 → 5": what goes in and what should come out.
func row_sum(i: int) -> String:
	var a := row_label(true, i)
	var b := row_label(false, i)
	if a == "" or b == "":
		return a + b
	return a + "  →  " + b


## Packs where an output socket can feed several wires, each carrying the
## same bit, as a real wire junction does: Logic Gates, Arithmetic and
## Memory. (Electronics and the Relay Room join wires at any socket; Coding
## keeps one wire per socket.)
func has_fanout() -> bool:
	return is_bits() or is_memory()


## Memory: gates with feedback, run one tick per INPUT row.
func is_memory() -> bool:
	return pack == "memory"


## A fresh empty circuit with the right sockets for this puzzle.
func new_graph() -> CircuitGraph:
	var g := CircuitGraph.new()
	g.set_io(self)
	return g


## Runs a circuit on this puzzle (any pack). Same result shape everywhere.
func run(g: CircuitGraph, travel: Dictionary = {}) -> Dictionary:
	g.set_io(self)
	var res: Dictionary
	if is_power():
		res = PowerSolver.evaluate(g, self)
	elif is_memory():
		res = SeqSolver.evaluate(g, self)
	else:
		res = g.evaluate(fresh_source(), goal, travel)
	if not res.get("success", false):
		return res
	# Right output, but is it the general solution? A shortcut is not a pass:
	# the card says why and the player keeps building (see solved()).
	var lack := shortcut_part(g)
	if lack != "":
		res["shortcut"] = lack
	elif not (is_power() or is_memory()):
		for c in checks:
			var src: Array = []
			for spec in c["source"]:
				src.append(Bead.parse(spec))
			var want: Array = []
			for spec in c["goal"]:
				want.append(Bead.parse(spec))
			var cr: Dictionary = g.evaluate(src, want)
			if not cr.get("success", false):
				res["shortcut"] = "check"
				res["check"] = {"source": src, "goal": want, "output": cr.get("output", [])}
				break
	return res


## True when a run's result is a real pass: the right output, the general way.
static func solved(res: Dictionary) -> bool:
	return res.get("success", false) and not res.has("shortcut")


## The first required part the circuit doesn't use enough of, else "".
## Only wired-in parts count: a loose one on the board is not used.
func missing_part(g: CircuitGraph) -> String:
	for t in require:
		var n := 0
		for id in g.scored_blocks():
			if g.blocks[id]["type"] == t:
				n += 1
		if n < int(require[t]):
			return t
	return ""


## The part a passing circuit takes a shortcut round, else "". It is a
## shortcut when a required part is missing, or, on a puzzle about relays or
## transistors, when a switch does more than signal. In the general solution
## each switch only works a coil or gate of its own: it stands for a voltage
## arriving from another gate. A switch in the lamp's own loop, two switches
## on one coil, or one switch feeding another all fail that.
func shortcut_part(g: CircuitGraph) -> String:
	var lack := missing_part(g)
	if lack != "":
		return lack
	var part := "relay" if require.has("relay") else ("transistor" if require.has("transistor") else "")
	if part == "":
		return ""
	var worked := {} # coil or gate -> the switch that works it
	for id in g.scored_blocks():
		if g.blocks[id]["type"] != "switch":
			continue
		var high := true # the switch sits between + and the coils or gates it works
		var low := true # or between a coil and -
		var targets: Array = []
		for w in g.wires:
			if w["from"] == id:
				var to_type: String = g.blocks[w["to"]]["type"] if g.blocks.has(w["to"]) else ""
				if to_type in ["relay", "transistor"] and int(w["tp"]) == 0:
					targets.append(w["to"])
				else:
					high = false
				if w["to"] != CircuitGraph.GOAL:
					low = false
			elif w["to"] == id:
				var from_type: String = g.blocks[w["from"]]["type"] if g.blocks.has(w["from"]) else ""
				if from_type == "relay" and int(w["fp"]) == 0:
					targets.append(w["from"])
				else:
					low = false
				if w["from"] != CircuitGraph.SRC:
					high = false
		if not (high or low):
			return part
		for t in targets:
			if worked.get(t, id) != id:
				return part
			worked[t] = id
	return ""


func source_preview() -> Array:
	return _source_sample


func param_options(t: String) -> Array:
	if options.has(t):
		return options[t]
	return BlockDefs.param_options(t, _source_sample)


## What the stars mean. A shortcut is not a pass, so it earns none.
##  3: the general solution with nothing wasted (the target count or fewer);
##  2: the general solution with a few to spare;
##  1: the general solution, well over the target.
func star_rating(block_count: int, shortcut := false) -> int:
	if shortcut:
		return 0
	if block_count <= stars[0]:
		return 3
	return 2 if block_count <= stars[1] else 1


## Why a shortcut round this part is not a general solution, for the card.
const SHORTCUT_WHY := {
	"relay": "It works here because a switch can be wired in anywhere. Inside a computer a gate's inputs are voltages arriving from other gates, and a voltage can only work a relay's coil. Rebuild it so each switch only works the coil of its own relay.",
	"transistor": "It works here because a switch can be wired in anywhere. Inside a computer a gate's inputs are voltages arriving from other gates, and a voltage can only work a transistor's gate. Rebuild it so each switch only works the gate of its own transistor.",
	"check": "It fits this one list, not lists in general.",
}


## The puzzle's own tailored note if it has one, else the stock reason.
func shortcut_why(part: String) -> String:
	if shortcut_note != "":
		return shortcut_note
	if SHORTCUT_WHY.has(part):
		return SHORTCUT_WHY[part]
	return "It gets there without the %s, which is what this puzzle is about." % BlockDefs.get_def(part).get("name", part)


func tool_types() -> Array:
	var out: Array = []
	for t in BlockDefs.TOOL_ORDER:
		if tools.has(t) and tools[t] > 0:
			out.append(t)
	return out
