extends Node
## Plays random circuits through the real game screens: run, watch the beads,
## fail (unlocking the hint), stop mid-run, open the block editors and the
## help, tap around. Any "SCRIPT ERROR" in the output is a failure.
##   xvfb-run godot --path . res://tools/UiFuzz.tscn -- rounds=4

const RandomBoard := preload("res://tools/random_board.gd")

var main
var rounds := 4


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("rounds="):
			rounds = int(a.substr(7))
	seed(777)
	# a save file of its own: the player's real progress is never touched
	Game.use_save_file("user://progress_fuzz.cfg")
	Game.reset_progress()
	Game.tutorial_done = true
	Game.tips_seen["peek"] = true
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _wait(1.0)
	var played := 0
	for i in Game.levels.size():
		main.show_puzzle(i)
		await _wait(0.5)
		var p = main.current
		p._close_dialog()
		for r in rounds:
			var g: CircuitGraph = RandomBoard.make(Game.level(i))
			p.graph = g
			p.stage.setup(Game.level(i), g)
			p._refresh_tools()
			await _wait(0.05)
			p._on_run()
			if r == 1:
				await _wait(0.3)
				p._on_run() # stop mid-run
			else:
				var guard := 0
				while p._state == "running" and guard < 900:
					p.stage.runner.speed = 6.0 if p.stage.runner != null else 1.0
					await get_tree().process_frame
					guard += 1
			for id in g.user_blocks():
				if g.blocks[id]["type"] in BlockDefs.EDITED:
					p._edit_block(id)
					await _wait(0.05)
					p._close_dialog()
			p._on_hint()
			p._show_brief()
			await _wait(0.05)
			p._close_dialog()
			if p._state == "won":
				p._on_run() # Next
				await _wait(0.4)
				p = main.current
				p._close_dialog()
			p._on_clear()
			played += 1
	main.show_levels()
	await _wait(0.3)
	print("UIFUZZ played %d random boards" % played)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
