extends SceneTree
## Writes every synthesised sound to a WAV file, to listen to or measure.
##   godot --headless --path . --script res://tools/sfx_export.gd -- out=/some/dir

const ALTS := {}


func _init() -> void:
	var out := "user://sfx"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	var sfx = load("res://scripts/autoload/Sfx.gd").new()
	sfx._build()
	for nm in ALTS:
		sfx._add(nm, sfx._detent(ALTS[nm]), sfx.CLICK_RATE)
	for nm in sfx._streams:
		(sfx._streams[nm] as AudioStreamWAV).save_to_wav(out.path_join(nm + ".wav"))
	# a dial turned through five stops and back round to its end stop
	var turn := PackedFloat32Array()
	for k in 5:
		turn = sfx._mix(turn, sfx._detent(sfx.DETENT), k * 0.16 * sfx.CLICK_RATE / sfx.RATE)
	turn = sfx._mix(turn, sfx._detent(sfx.DETENT_END), 5 * 0.16 * sfx.CLICK_RATE / sfx.RATE)
	sfx._add("demo_dial_turn", turn, sfx.CLICK_RATE)
	(sfx._streams["demo_dial_turn"] as AudioStreamWAV).save_to_wav(out.path_join("demo_dial_turn.wav"))
	# the three star notes as the card plays them, 0.35 s apart
	var jingle := PackedFloat32Array()
	for k in 3:
		jingle = sfx._mix(jingle, sfx._marimba(sfx.STAR_NOTES[k], 0.42), k * 0.35)
	sfx._add("demo_star_jingle", jingle)
	(sfx._streams["demo_star_jingle"] as AudioStreamWAV).save_to_wav(out.path_join("demo_star_jingle.wav"))
	print("wrote %d sounds to %s" % [sfx._streams.size(), out])
	sfx.free()
	quit()

