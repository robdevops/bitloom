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
## From this puzzle on, every block type is in the toolbox, with no limit.
const OPEN_TOOLBOX_FROM := 12
const UNLIMITED := 99

var id := 0
var pack := "logic"
var title := ""
var concept := ""
var brief := ""
var hint := ""
var source_specs: Array = []
var goal_specs: Array = []
var goal: Array = [] # Array[Bead]
var tools: Dictionary[String, int] = {} # block type -> how many may be placed
var stars: Array = [99, 99] # max blocks for 3 stars, for 2 stars
var new_blocks: Array = []
var options: Dictionary = {} # optional per-type override of param options
var solution: Dictionary = {}
var path := ""

var _source_sample: Array = []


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
	l.hint = d.get("hint", "")
	l.source_specs = d.get("source", [])
	l.goal_specs = d.get("goal", [])
	var raw: Dictionary = d.get("tools", {})
	for t in raw:
		l.tools[str(t)] = int(raw[t])
	if l.id >= OPEN_TOOLBOX_FROM:
		for t in BlockDefs.TOOL_ORDER:
			if not l.tools.has(t):
				l.tools[t] = UNLIMITED
	var s: Array = d.get("stars", [99, 99])
	l.stars = [int(s[0]), int(s[1])]
	l.new_blocks = d.get("new_blocks", [])
	l.options = d.get("options", {})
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


func source_preview() -> Array:
	return _source_sample


func param_options(t: String) -> Array:
	if options.has(t):
		return options[t]
	return BlockDefs.param_options(t, _source_sample)


func star_rating(block_count: int) -> int:
	if block_count <= stars[0]:
		return 3
	if block_count <= stars[1]:
		return 2
	return 1


func tool_types() -> Array:
	var out: Array = []
	for t in BlockDefs.TOOL_ORDER:
		if tools.has(t) and tools[t] > 0:
			out.append(t)
	return out
