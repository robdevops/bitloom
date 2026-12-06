extends Node
## Procedural sound effects: every clip is synthesised at startup into an
## AudioStreamWAV, so the game ships without audio assets or licences.
## To use recorded sounds instead, put an AudioStream into _streams[name].

const RATE := 22050
## Clicks are a few milliseconds of sharp noise, so they need the full range
## of highs: they are built at twice the rate of the tones.
const CLICK_RATE := 44100
## Mechanical sounds get a little random pitch and volume on every play, so
## a run of clicks doesn't sound machine-identical.
## Clicks are very short, so they can peak higher than the tones and still
## sound no louder; this keeps them well clear of clipping.
const CLICK_GAIN := 0.5
const VARIED := ["click", "tap", "detent", "clunk", "relay", "tick", "tock", "wire_off"]
## A dial spinning back: clicks this far apart, and the longest run built.
const RUN_GAP := 0.05
const RUN_MAX := 12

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
	if name in VARIED:
		pitch *= randf_range(0.97, 1.03)
		volume_db += randf_range(-1.2, 0.0)
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = volume_db
	p.play()


func _build() -> void:
	# The click family: a dial dropping into its ratchet stops (see _detent).
	_add("detent", _detent(DETENT), CLICK_RATE)
	_add("clunk", _detent(DETENT_END), CLICK_RATE)
	_add("wire_off", _detent(WIRE_OFF), CLICK_RATE)
	# Runs of dial clicks are built whole, so their spacing is exact to the
	# sample whatever the frame rate, and a run uses one player, not one a click.
	var one := _detent(DETENT)
	for n in range(2, RUN_MAX + 1):
		var run := PackedFloat32Array()
		for k in n:
			var c := one.duplicate()
			var g := 1.0 - 0.12 * float((k * 5 + n) % 3) # tiny loudness changes: not a machine gun
			for i in c.size():
				c[i] *= g
			run = _mix(run, c, k * RUN_GAP * CLICK_RATE / RATE)
		_add("dial_run_%d" % n, run, CLICK_RATE)
	_add("click", _detent(CLICK), CLICK_RATE)
	_add("tap", _detent(TAP), CLICK_RATE)
	_add("relay", _detent(RELAY), CLICK_RATE)
	_add("tick", _detent(TICK), CLICK_RATE)
	_add("tock", _detent(TOCK), CLICK_RATE)
	_add("glow", _mix(_tone(420, 980, 0.07, "sine", 0.40), _tone(2200, 1800, 0.025, "tri", 0.18), 0.05))
	_add("delete", _tone(650, 140, 0.2, "square", 0.16, 0.3))
	_add("step", _mix(_tone(1046, 1046, 0.16, "sine", 0.35), _tone(2093, 2093, 0.08, "sine", 0.12), 0.0))
	_add("land", _mix(_tone(784, 784, 0.22, "sine", 0.38), _tone(1568, 1568, 0.12, "tri", 0.12), 0.0))
	# a quick "womp-womp": two sagging notes, the second lower and longer
	_add("wrong", _mix(_womp(233.0, 196.0, 0.15), _womp(185.0, 131.0, 0.26), 0.17))
	_add("spill", _tone(900, 180, 0.4, "tri", 0.30, 0.75))
	_add("bin", _tone(320, 110, 0.16, "tri", 0.40, 0.35))
	_add("spawn", _tone(700, 1400, 0.08, "sine", 0.30))
	_add("whoosh", _tone(180, 720, 0.32, "sine", 0.22, 0.85, 0.12))
	_add("error", _mix(_tone(220, 200, 0.08, "square", 0.18), _tone(180, 165, 0.1, "square", 0.18), 0.1))
	# the stars: a three-note marimba jingle, do mi so, one note per star
	for k in STAR_NOTES.size():
		_add("star_%d" % (k + 1), _marimba(STAR_NOTES[k], 0.42))
	var win := PackedFloat32Array()
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for k in notes.size():
		var n: float = notes[k]
		win = _mix(win, _mix(_tone(n, n, 0.42, "tri", 0.30), _tone(n * 2.0, n * 2.0, 0.25, "sine", 0.10), 0.0), k * 0.09)
	_add("win", win)
	# the badly played recorder, three notes in a row, for the "It works,
	# but..." card: right output, wrong idea
	var almost := PackedFloat32Array()
	for k in 3:
		almost = _mix(almost, _flute(k), k * 0.35)
	_add("almost", almost)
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


## The name of the sound for a dial passing `positions` stops in one go.
static func dial_run_name(positions: int) -> String:
	return "detent" if positions <= 1 else "dial_run_%d" % mini(positions, RUN_MAX)


func play_dial_run(positions: int) -> void:
	play(dial_run_name(positions))


## The settings of each click. See _detent for what the numbers mean.
const DETENT := {"tick": 0.55, "tick_ms": 1.1, "f1": 1250.0, "f2": 2930.0, "body": 0.42, "body_ms": 5.5, "lead": 0.28, "lead_ms": 13.0}
## A heavy stop: lower, with a longer knock. A component dropped back on
## the toolbar lands with this.
const DETENT_END := {"tick": 0.5, "tick_ms": 1.4, "f1": 620.0, "f2": 1510.0, "body": 0.6, "body_ms": 11.0, "lead": 0.3, "lead_ms": 16.0}
## A button: one light stop, no ratchet lead-in.
const CLICK := {"tick": 0.45, "tick_ms": 0.9, "f1": 1500.0, "f2": 3400.0, "body": 0.3, "body_ms": 4.0, "lead": 0.0, "lead_ms": 0.0}
const TAP := {"tick": 0.3, "tick_ms": 0.9, "f1": 1100.0, "f2": 2500.0, "body": 0.3, "body_ms": 5.0, "lead": 0.0, "lead_ms": 0.0}
## Tick and tock: the rule across the game is that turning something on or
## opening it is the higher "tick", and turning it off or closing it is the
## lower "tock". Same shape, the tock about a fifth lower and a little fuller.
const TICK := {"tick": 0.5, "tick_ms": 0.9, "f1": 1750.0, "f2": 3900.0, "body": 0.34, "body_ms": 4.0, "lead": 0.0, "lead_ms": 0.0}
const TOCK := {"tick": 0.42, "tick_ms": 1.2, "f1": 980.0, "f2": 2250.0, "body": 0.46, "body_ms": 6.0, "lead": 0.0, "lead_ms": 0.0}
## A wire coming out of its socket: low and solid.
const WIRE_OFF := {"tick": 0.5, "tick_ms": 1.5, "f1": 820.0, "f2": 1990.0, "body": 0.55, "body_ms": 8.0, "lead": 0.32, "lead_ms": 15.0}
## A relay: the armature lands, then the contact, both dull.
const RELAY := {"tick": 0.35, "tick_ms": 1.6, "f1": 430.0, "f2": 1180.0, "body": 0.55, "body_ms": 9.0, "lead": 0.55, "lead_ms": 9.0}


## One stop of a ratcheting dial, in three layers:
##  - lead: a quiet tick `lead_ms` early, the pawl riding up the tooth;
##  - tick: a burst of bright noise dying in about `tick_ms`, the pawl
##    hitting the next tooth;
##  - body: two damped sines at unrelated pitches (f1, f2) dying in about
##    `body_ms`, the knock of the knob itself. This is what makes it solid.
## tick, body and lead are volumes (lead is a share of the tick's).
func _detent(p: Dictionary) -> PackedFloat32Array:
	var lead_n := int(float(p["lead_ms"]) * 0.001 * CLICK_RATE) if float(p["lead"]) > 0.0 else 0
	var tick_tau: float = float(p["tick_ms"]) * 0.001
	var body_tau: float = float(p["body_ms"]) * 0.001
	var n := lead_n + int(maxf(tick_tau, body_tau) * 6.0 * CLICK_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(p["f1"]) * 7.0 + float(p["f2"]))
	# bright noise: each sample minus most of the one before (a high-pass)
	var noise := PackedFloat32Array()
	noise.resize(n)
	var prev := 0.0
	for i in n:
		var x := rng.randf() * 2.0 - 1.0
		noise[i] = x - 0.85 * prev
		prev = x
	for i in n:
		var s := 0.0
		if lead_n > 0:
			var tl := float(i) / CLICK_RATE
			s += noise[i] * float(p["tick"]) * float(p["lead"]) * exp(-tl / (tick_tau * 0.7))
		if i >= lead_n:
			var t := float(i - lead_n) / CLICK_RATE
			s += noise[i] * float(p["tick"]) * exp(-t / tick_tau)
			var knock := sin(TAU * float(p["f1"]) * t) + 0.6 * sin(TAU * float(p["f2"]) * t)
			s += knock * float(p["body"]) * exp(-t / body_tau)
		buf[i] = s * CLICK_GAIN
	return buf


func _add(name: String, buf: PackedFloat32Array, rate := RATE) -> void:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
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


## One note per star on the score card: C4, E4, G4.
const STAR_NOTES := [261.63, 329.63, 392.0]


## A marimba bar struck with a soft mallet. `wood` (0 to 1) makes it drier:
## the note dies sooner and more of the sound is the mallet's knock on the
## bar. A marimba bar's bright overtone is tuned two octaves up (4x).
func _marimba(f: float, vol: float, wood := 0.7, bright := 4.0) -> PackedFloat32Array:
	var dur := 0.6
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var body := sin(TAU * f * t) * exp(-t * lerpf(6.0, 13.0, wood))
		var over := sin(TAU * f * bright * t) * exp(-t * lerpf(24.0, 45.0, wood)) * 0.3
		var third := sin(TAU * f * 9.2 * t) * exp(-t * 90.0) * 0.1
		# the knock: low-passed noise, the dull thud of wood
		lp = lerpf(lp, rng.randf() * 2.0 - 1.0, 0.25)
		var knock := lp * exp(-t * 160.0) * lerpf(0.3, 1.1, wood)
		var fade := minf(1.0, (dur - t) / 0.03)
		buf[i] = (body + over + third + knock) * minf(1.0, t / 0.0015) * fade * vol
	return buf


## A school recorder played badly, for a result that is nearly there:
## breathy, each note starting flat and landing off pitch, an unsteady
## wobble, and the last note overblown so it squeaks up an octave for a
## moment before sagging flat.
func _flute(k: int) -> PackedFloat32Array:
	var f: float = [523.25, 659.25, 783.99][k] * [1.03, 0.965, 1.045][k]
	var dur: float = [0.33, 0.33, 0.9][k]
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + k
	var ph := 0.0
	var lp := 0.0
	var drift := 0.0
	for i in n:
		var t := float(i) / RATE
		drift = lerpf(drift, rng.randf() * 2.0 - 1.0, 0.0006)
		var bend := -0.06 * exp(-t * 14.0) + 0.02 * sin(TAU * 5.3 * t) * minf(1.0, t / 0.15) + drift * 0.25
		var squeak := 1.0 if k == 2 and t > 0.3 and t < 0.42 else 0.0
		if k == 2 and t >= 0.42:
			bend -= 0.05 * (t - 0.42) / 0.48
		ph += f * pow(2.0, bend + squeak) / RATE
		var tone := sin(TAU * ph) + 0.22 * sin(TAU * ph * 2.0) + 0.1 * sin(TAU * ph * 3.0)
		lp = lerpf(lp, rng.randf() * 2.0 - 1.0, 0.35)
		var breath := lp * (0.16 + 0.5 * exp(-t * 40.0))
		var env := minf(1.0, t / 0.035) * minf(1.0, (dur - t) / 0.06)
		buf[i] = (tone * 0.7 + breath) * env * (0.5 if squeak == 0.0 else 0.36)
	return buf


## One "womp" of the fail sound: a soft brassy note that sags in pitch.
func _womp(f0: float, f1: float, dur: float) -> PackedFloat32Array:
	return _mix(_tone(f0, f1, dur, "tri", 0.34, 0.0, 0.012), _tone(f0 * 2.0, f1 * 2.0, dur, "square", 0.07, 0.0, 0.012), 0.0)


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset_sec: float) -> PackedFloat32Array:
	var off := int(offset_sec * RATE)
	var out := a.duplicate()
	if out.size() < off + b.size():
		out.resize(off + b.size())
	for i in b.size():
		out[off + i] += b[i]
	return out
