extends SceneTree
## Makes the game's music from numbers, so nobody else's music is in the game.
## godot --headless --path project --script <this file> -- <project/art/music.wav>

const HZ := 22050
const BPM := 126.0
const BARS := 8
const ROOTS := [45, 41, 48, 43, 45, 41, 50, 52]  # One bass note for each bar
const MINOR := [true, false, false, false, true, false, true, true]
const LEAD := [0, -1, 7, -1, 12, -1, 10, 7, -1, 5, -1, 7, -1, 3, -1, -1]


func hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


func _init() -> void:
	seed(7)
	var step := 60.0 / BPM / 4.0  # A sixteenth
	var n := int(step * 16 * BARS * HZ)
	var data := PackedByteArray()
	data.resize(n * 2)
	var bass := 0.0
	var arp := 0.0
	var lead := 0.0
	var low := 0.0
	var soft := 0.0
	for i in n:
		var t := float(i) / HZ
		var k := int(t / step)
		var into := t - k * step
		var bar := (k / 16) % BARS
		var at := k % 16
		var root: int = ROOTS[bar]
		var out := 0.0
		# Kick on every beat: a tone that falls fast
		var beat := fmod(t, step * 4.0)
		out += sin(TAU * (48.0 * beat + 9.0 * (1.0 - exp(-beat * 32.0)))) * exp(-beat * 9.0) * 0.55
		# Snare on beats 2 and 4, a small hat in between
		var noise := randf_range(-1.0, 1.0)
		var snare := fmod(t + step * 4.0, step * 8.0)
		out += noise * exp(-snare * 20.0) * 0.20
		if at % 2 == 0: out += noise * exp(-into * 90.0) * 0.07
		# Bass on every eighth
		bass += hz(root - 12 + (12 if at in [6, 14] else 0)) / HZ
		var b := t - (k / 2) * 2 * step
		low = lerpf(low, fmod(bass, 1.0) * 2.0 - 1.0, 0.10)
		out += low * exp(-b * 5.0) * 0.50
		# Quick broken chord
		var chord := [0, 3 if MINOR[bar] else 4, 7, 12]
		arp += hz(root + 12 + chord[at % 4]) / HZ
		out += (0.5 if fmod(arp, 1.0) < 0.3 else -0.5) * exp(-into * 16.0) * 0.11
		# A tune in the second half
		if bar >= 4 and LEAD[at] >= 0:
			lead += hz(57 + LEAD[at] + (5 if bar == 6 else 0)) / HZ
			soft = lerpf(soft, absf(fmod(lead, 1.0) * 4.0 - 2.0) - 1.0, 0.5)
			out += soft * exp(-into * 7.0) * 0.22
		var edge := minf(1.0, minf(i, n - i) / 60.0)
		data.encode_s16(i * 2, int(tanh(out * 1.2) * 0.8 * edge * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = HZ
	s.data = data
	s.save_to_wav(OS.get_cmdline_user_args()[0])
	quit()
