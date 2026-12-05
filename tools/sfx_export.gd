extends SceneTree
## Writes every synthesised sound to a WAV file, to listen to or measure.
##   godot --headless --path . --script res://tools/sfx_export.gd -- out=/some/dir
## Also writes a few alternate dial clicks (alt_*.wav) for comparing by ear.

const ALTS := {
	"alt_detent_bright": {"tick": 0.6, "tick_ms": 0.8, "f1": 1900.0, "f2": 4300.0, "body": 0.34, "body_ms": 3.5, "lead": 0.3, "lead_ms": 11.0},
	"alt_detent_heavy": {"tick": 0.5, "tick_ms": 1.5, "f1": 820.0, "f2": 1990.0, "body": 0.55, "body_ms": 8.0, "lead": 0.32, "lead_ms": 15.0},
	"alt_detent_soft": {"tick": 0.3, "tick_ms": 1.0, "f1": 1250.0, "f2": 2930.0, "body": 0.45, "body_ms": 6.5, "lead": 0.2, "lead_ms": 13.0},
}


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
	print("wrote %d sounds to %s" % [sfx._streams.size(), out])
	sfx.free()
	quit()
