extends RefCounted
## Random circuits for the sandbox stress tests (tests/fuzz.gd, tools/ui_fuzz.gd):
## any block, any setting a player can pick plus odd ones, wired at random.

const ODD_PARAMS := ["", "0:0", "5:2", "9:", ":", "keep:", "drop:", "drop:xyz", "keep: ",
	"first=0", "n=0", "cell7=red", "cell0", "color=purple", "dict:prices:", "class:Thing:",
	"field:5:nope", "paint=green", "x0", "-99", "len", "sum", "max", "min"]


static func make(level: LevelData, max_blocks := 6) -> CircuitGraph:
	var g := CircuitGraph.new()
	var ids: Array = [CircuitGraph.SRC]
	for k in randi_range(1, max_blocks):
		var t: String = BlockDefs.TOOL_ORDER.pick_random()
		var opts: Array = level.param_options(t) + BlockDefs.param_options(t, level.source_preview()) + ODD_PARAMS
		ids.append(g.add_block(t, str(opts.pick_random()), Vector2(randi_range(-300, 300), randi_range(0, 400))))
	ids.append(CircuitGraph.GOAL)
	for k in randi_range(0, 12):
		var a: String = ids.pick_random()
		var b: String = ids.pick_random()
		var n_out := BlockDefs.n_out(g.blocks[a]["type"])
		var n_in := BlockDefs.n_in(g.blocks[b]["type"])
		if n_out == 0 or n_in == 0:
			continue
		var fp := randi_range(0, n_out - 1)
		var tp := randi_range(0, n_in - 1)
		if g.can_connect(a, fp, b, tp) == "":
			g.connect_ports(a, fp, b, tp)
	return g
