extends SceneTree
## Sandbox stress test: builds thousands of random circuits on every level,
## with every block type and odd settings, and evaluates them. The game is a
## place to experiment, so nothing a player can build may crash it.
##   godot --headless --path . --script res://tests/fuzz.gd
## Any "SCRIPT ERROR" in the output is a failure (GDScript errors don't throw).

const ROUNDS := 400

const RandomBoard := preload("res://tools/random_board.gd")


func _init() -> void:
	seed(12345)
	var runs := 0
	for p in LevelData.ALL:
		var level := LevelData.load_file(p)
		if level == null:
			continue
		for r in ROUNDS:
			var g := RandomBoard.make(level)
			var res := level.run(g)
			if not res.has("error"):
				# what the player would see afterwards must work too
				for b in res.get("output", []):
					(b as Bead).describe()
					(b as Bead).key()
			# round-trip through the saved form
			CircuitGraph.from_dict(g.to_dict())
			if level.is_power():
				for spec in level.source_specs:
					PowerSolver.solve(g, level, PowerSolver.switches_of(level, Bead.parse(spec)))
			runs += 1
	print("\nfuzz: %d random circuits evaluated" % runs)
	quit(0)
