extends Node
## Procedural sound effects: every clip is synthesised at startup into an
## AudioStreamWAV, so the game ships without audio assets or licences.
## To use recorded sounds instead, put an AudioStream into _streams[name].

const RATE := 22050

var enabled := true
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_build()


func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not enabled or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = volume_db
	p.play()


func _build() -> void:
	_add("click", _tone(1900, 1300, 0.035, "tri", 0.30))
	_add("tap", _mix(_tone(880, 1180, 0.06, "sine", 0.35), _tone(1760, 2360, 0.04, "sine", 0.10), 0.0))
	_add("pickup", _tone(520, 860, 0.07, "sine", 0.35))
	_add("snap", _mix(_tone(240, 150, 0.08, "tri", 0.45, 0.18), _tone(1500, 1100, 0.03, "square", 0.10), 0.0))
	_add("plug", _mix(_tone(420, 980, 0.07, "sine", 0.40), _tone(2200, 1800, 0.025, "tri", 0.18), 0.05))
	_add("unplug", _tone(820, 330, 0.08, "sine", 0.30))
	_add("delete", _tone(650, 140, 0.2, "square", 0.16, 0.3))
	_add("tick", _mix(_tone(1046, 1046, 0.16, "sine", 0.35), _tone(2093, 2093, 0.08, "sine", 0.12), 0.0))
	_add("land", _mix(_tone(784, 784, 0.22, "sine", 0.38), _tone(1568, 1568, 0.12, "tri", 0.12), 0.0))
	_add("wrong", _mix(_tone(160, 110, 0.3, "square", 0.22), _tone(167, 115, 0.3, "square", 0.18), 0.0))
	_add("spill", _tone(900, 180, 0.4, "tri", 0.30, 0.75))
	_add("bin", _tone(320, 110, 0.16, "tri", 0.40, 0.35))
	_add("spawn", _tone(700, 1400, 0.08, "sine", 0.30))
	_add("whoosh", _tone(180, 720, 0.32, "sine", 0.22, 0.85, 0.12))
	_add("error", _mix(_tone(220, 200, 0.08, "square", 0.18), _tone(180, 165, 0.1, "square", 0.18), 0.1))
	_add("star", _mix(_tone(1318, 1568, 0.22, "sine", 0.35), _tone(2637, 3136, 0.15, "sine", 0.10), 0.0))
	var win := PackedFloat32Array()
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for k in notes.size():
		var n: float = notes[k]
		win = _mix(win, _mix(_tone(n, n, 0.42, "tri", 0.30), _tone(n * 2.0, n * 2.0, 0.25, "sine", 0.10), 0.0), k * 0.09)
	_add("win", win)
	_build_scale()


## do re mi fa so la ti do: one bell note per correct bead, so a full
## answer plays up the C-major scale. Past eight beads the scale repeats and
## a soft chord (I V I IV I IV V I) backs each note.
const SCALE := [523.25, 587.33, 659.25, 698.46, 783.99, 880.0, 987.77, 1046.5]
const CHORDS := [
	[130.81, 164.81, 196.0], [98.0, 123.47, 146.83], [130.81, 164.81, 196.0], [174.61, 220.0, 261.63],
	[130.81, 164.81, 196.0], [174.61, 220.0, 261.63], [98.0, 123.47, 146.83], [130.81, 164.81, 196.0],
]


func _build_scale() -> void:
	for k in SCALE.size():
		var f: float = SCALE[k]
		var bell := _mix(_tone(f, f, 0.5, "sine", 0.34), _tone(f * 2.0, f * 2.0, 0.22, "sine", 0.10), 0.0)
		bell = _mix(bell, _tone(f * 3.0, f * 3.0, 0.08, "tri", 0.04), 0.0)
		_add("note_%d" % k, bell)
		var chord := PackedFloat32Array()
		for cf in CHORDS[k]:
			chord = _mix(chord, _tone(cf * 2.0, cf * 2.0, 0.75, "tri", 0.10, 0.0, 0.03), 0.0)
		_add("chord_%d" % k, chord)


## The landing sound for the k-th correct bead (k counts from 0).
func play_landing(k: int) -> void:
	play("note_%d" % (k % SCALE.size()))
	if k >= SCALE.size():
		play("chord_%d" % (k % SCALE.size()), 1.0, -4.0)


func _add(name: String, buf: PackedFloat32Array) -> void:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	_streams[name] = w


## One synthesised voice: frequency glides exponentially from f0 to f1,
## with a fast attack and a curved decay. `noise` blends in white noise.
func _tone(f0: float, f1: float, dur: float, wave: String, vol: float, noise := 0.0, attack := 0.004) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 31 + f1)
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var f := f0 * pow(f1 / f0, k)
		ph += f / RATE
		var x := fmod(ph, 1.0)
		var s := 0.0
		match wave:
			"sine":
				s = sin(TAU * ph)
			"square":
				s = 0.6 if x < 0.5 else -0.6
			"tri":
				s = 1.0 - 4.0 * absf(x - 0.5)
		if noise > 0.0:
			s = lerpf(s, rng.randf() * 2.0 - 1.0, noise)
		var env := minf(1.0, t / attack) * pow(1.0 - k, 2.2)
		buf[i] = s * env * vol
	return buf


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset_sec: float) -> PackedFloat32Array:
	var off := int(offset_sec * RATE)
	var out := a.duplicate()
	if out.size() < off + b.size():
		out.resize(off + b.size())
	for i in b.size():
		out[off + i] += b[i]
	return out
