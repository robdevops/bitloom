extends SceneTree
## Brute-force: is there a passing circuit with fewer parts than the reference?
##   godot --headless --path . --script res://tools/smaller_search.gd -- res://levels/gates/07_build_xor.json ...
## Environment: ATREF=1 also searches at the reference size (a control: it
## must find the reference); ONLYK=n searches one size; PART=i/n takes every
## n-th set of parts, to split a long search over several processes.
## Combinational levels: every wiring is worked out with bit masks (checked
## against BlockDefs.gate / chip_out first), and each candidate whose signals
## include every GOAL column is then run through LevelData.run (the real thing).
## Memory levels: every wiring is run through LevelData.run directly.

var lv: LevelData
var full := 0
var goal_masks: Array = []
var tried := 0
var cands := 0
var hits: Array = []
var real_runs := 0


func _init() -> void:
	_selfcheck()
	for a in OS.get_cmdline_user_args():
		lv = LevelData.load_file(a)
		var ref: int = CircuitGraph.from_dict(lv.solution).user_blocks().size()
		var pool: Array = []
		for t in lv.tools:
			for k in int(lv.tools[t]):
				pool.append(t)
		var top := ref - 1 + (1 if OS.get_environment("ATREF") == "1" else 0)
		for k in range(0, top + 1):
			tried = 0
			cands = 0
			real_runs = 0
			hits = []
			var only := OS.get_environment("ONLYK")
			if only != "" and int(only) != k:
				continue
			var part := OS.get_environment("PART")
			var msn := -1
			for ms in _multisets(pool, k):
				msn += 1
				if part != "" and msn % int(part.get_slice("/", 1)) != int(part.get_slice("/", 0)):
					continue
				if lv.is_memory():
					_mem(ms)
				else:
					for order in _perms(ms):
						_comb(order)
			print("%s  parts=%d (reference %d): wirings %d, candidates %d, real runs %d, PASSING %d" % [a.get_file(), k, ref, tried, cands, real_runs, hits.size()])
			for h in hits.slice(0, 3):
				print("   HIT ", h)
		# the reference itself goes through the same path, as a control
		var rg := CircuitGraph.from_dict(lv.solution)
		print("   control: reference solved=", LevelData.solved(lv.run(rg)), " stars=", lv.star_rating(rg.scored_blocks().size()))
	quit(0)


func _selfcheck() -> void:
	for t in ["and", "or", "xor", "nand", "nor"]:
		for a in 2:
			for b in 2:
				assert(_op(t, [a, b], 1)[0] == BlockDefs.gate(t, a, b))
	for a in 2:
		assert(_op("not", [a], 1)[0] == BlockDefs.gate("not", a, 0))
		for b in 2:
			assert(_op("ha", [a, b], 1) == BlockDefs.chip_out("ha", [a, b]))
			for c in 2:
				assert(_op("add", [a, b, c], 1) == BlockDefs.chip_out("add", [a, b, c]))
	print("mask ops agree with BlockDefs.gate and chip_out")


func _op(t: String, v: Array, f: int) -> Array:
	match t:
		"not": return [~v[0] & f]
		"and": return [v[0] & v[1]]
		"or": return [v[0] | v[1]]
		"xor": return [v[0] ^ v[1]]
		"nand": return [~(v[0] & v[1]) & f]
		"nor": return [~(v[0] | v[1]) & f]
		"ha": return [v[0] & v[1], v[0] ^ v[1]]
		"add": return [(v[0] & v[1]) | (v[2] & (v[0] ^ v[1])), v[0] ^ v[1] ^ v[2]]
	assert(false)
	return []


func _multisets(pool: Array, k: int) -> Array:
	var seen := {}
	var out: Array = []
	_ms(pool, 0, k, [], seen, out)
	return out


func _ms(pool: Array, i: int, k: int, cur: Array, seen: Dictionary, out: Array) -> void:
	if cur.size() == k:
		var key := ",".join(PackedStringArray(cur))
		if not seen.has(key):
			seen[key] = true
			out.append(cur.duplicate())
		return
	if i >= pool.size():
		return
	cur.append(pool[i])
	_ms(pool, i + 1, k, cur, seen, out)
	cur.pop_back()
	_ms(pool, i + 1, k, cur, seen, out)


func _perms(ms: Array) -> Array:
	if ms.size() <= 1:
		return [ms]
	var out: Array = []
	var used := {}
	for i in ms.size():
		if used.has(ms[i]):
			continue
		used[ms[i]] = true
		var rest := ms.duplicate()
		rest.remove_at(i)
		for p in _perms(rest):
			out.append([ms[i]] + p)
	return out


# ------------------------------------------------------------ combinational

func _comb(order: Array) -> void:
	var rows: Array = lv.source_specs
	full = (1 << rows.size()) - 1
	var sigs: Array = []
	var prov: Array = []
	for j in lv.n_in_ports():
		var m := 0
		for r in rows.size():
			var cell = rows[r][j] if rows[r] is Array else rows[r]
			if str(cell) == "1":
				m |= 1 << r
		sigs.append(m)
		prov.append(["src", j])
	goal_masks = []
	for j in lv.n_out_ports():
		var m := 0
		for r in lv.goal_specs.size():
			var cell = lv.goal_specs[r][j] if lv.goal_specs[r] is Array else lv.goal_specs[r]
			if str(cell) == "1":
				m |= 1 << r
		goal_masks.append(m)
	_place(order, 0, sigs, prov, [])


func _place(order: Array, i: int, sigs: Array, prov: Array, wires: Array) -> void:
	if i == order.size():
		tried += 1
		var picks: Array = []
		for gm in goal_masks:
			var m: Array = []
			for s in sigs.size():
				if sigs[s] == gm:
					m.append(s)
			if m.is_empty():
				return
			picks.append(m)
		cands += 1
		_confirm(order, prov, wires, picks, 0, [])
		return
	var t: String = order[i]
	var n := BlockDefs.n_in(t)
	var idx: Array = []
	for k in n:
		idx.append(0)
	while true:
		var v: Array = []
		var w := wires.duplicate()
		for k in n:
			v.append(sigs[idx[k]])
			w.append([prov[idx[k]][0], prov[idx[k]][1], "c%d" % i, k])
		var outs := _op(t, v, full)
		var s2 := sigs.duplicate()
		var p2 := prov.duplicate()
		for p in outs.size():
			s2.append(outs[p])
			p2.append(["c%d" % i, p])
		_place(order, i + 1, s2, p2, w)
		# next non-decreasing tuple (every part here is symmetric in its inputs)
		var k := n - 1
		while k >= 0 and idx[k] == sigs.size() - 1:
			k -= 1
		if k < 0:
			break
		idx[k] += 1
		for q in range(k + 1, n):
			idx[q] = idx[k]


func _confirm(order: Array, prov: Array, wires: Array, picks: Array, j: int, chosen: Array) -> void:
	if j == picks.size():
		var g := lv.new_graph()
		for i in order.size():
			g.add_block(order[i], "", Vector2.ZERO, "c%d" % i)
		for w in wires:
			g.connect_ports(w[0], w[1], w[2], w[3])
		for q in chosen.size():
			g.connect_ports(prov[chosen[q]][0], prov[chosen[q]][1], "goal", q)
		real_runs += 1
		var res := lv.run(g)
		if LevelData.solved(res):
			hits.append({"parts": order, "counted": g.scored_blocks().size(), "wires": g.to_dict()["wires"]})
		elif not res.get("success", false):
			print("   !! the masks said yes and the evaluator said no: ", g.to_dict())
		return
	for s in picks[j]:
		_confirm(order, prov, wires, picks, j + 1, chosen + [s])


# ------------------------------------------------------------------- memory

func _mem(ms: Array) -> void:
	var srcs: Array = []
	for j in lv.n_in_ports():
		srcs.append(["src", j])
	for i in ms.size():
		srcs.append(["c%d" % i, 0])
	var slots: Array = [] # [comp, port]
	for i in ms.size():
		for k in BlockDefs.n_in(ms[i]):
			slots.append([i, k])
	_mem_fill(ms, srcs, slots, 0, [])


func _mem_fill(ms: Array, srcs: Array, slots: Array, s: int, pick: Array) -> void:
	if s == slots.size():
		_mem_goals(ms, srcs, slots, pick, 0, [])
		return
	var lo := -1 # -1 is unwired (reads 0)
	if slots[s][1] > 0:
		lo = pick[s - 1] # a gate's two inputs are symmetric
	for c in range(lo, srcs.size()):
		_mem_fill(ms, srcs, slots, s + 1, pick + [c])


func _mem_goals(ms: Array, srcs: Array, slots: Array, pick: Array, j: int, gp: Array) -> void:
	if j == lv.n_out_ports():
		tried += 1
		real_runs += 1
		var g := lv.new_graph()
		for i in ms.size():
			g.add_block(ms[i], "", Vector2.ZERO, "c%d" % i)
		for s in slots.size():
			if pick[s] >= 0:
				g.wires.append({"from": srcs[pick[s]][0], "fp": srcs[pick[s]][1], "to": "c%d" % slots[s][0], "tp": slots[s][1]})
		for q in gp.size():
			g.wires.append({"from": srcs[gp[q]][0], "fp": srcs[gp[q]][1], "to": "goal", "tp": q})
		# a part that cannot reach the GOAL changes nothing: that circuit was
		# already tried with fewer parts
		if g.scored_blocks().size() < ms.size():
			real_runs -= 1
			return
		if LevelData.solved(lv.run(g)):
			hits.append({"parts": ms, "counted": g.scored_blocks().size(), "wires": g.to_dict()["wires"]})
		return
	for c in srcs.size():
		_mem_goals(ms, srcs, slots, pick, j + 1, gp + [c])
