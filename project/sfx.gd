extends Node
## All sounds are made in code, so there are no audio files.

const HZ := 22050
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}


func _ready() -> void:
	# name: seconds, start pitch, end pitch, noise amount, volume
	_make("click", 0.05, 600, 500, 0.0, 0.25)
	_make("shot", 0.10, 420, 120, 0.75, 0.40)
	_make("heavy", 0.22, 200, 50, 0.85, 0.60)
	_make("laser", 0.14, 1500, 300, 0.0, 0.25)
	_make("flame", 0.12, 120, 80, 0.95, 0.18)
	_make("boom", 0.55, 110, 30, 0.90, 0.80)
	_make("hit", 0.05, 260, 160, 0.60, 0.22)
	_make("die", 0.18, 240, 60, 0.50, 0.32)
	_make("hurt", 0.22, 180, 90, 0.25, 0.60)
	_make("reload", 0.07, 700, 900, 0.30, 0.22)
	_make("pick", 0.22, 500, 1100, 0.0, 0.32)
	_make("coin", 0.09, 1100, 1700, 0.0, 0.20)
	_make("win", 0.50, 380, 1140, 0.0, 0.34)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func _make(id: String, secs: float, f0: float, f1: float, noise: float, vol: float) -> void:
	var count := int(secs * HZ)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var smooth := 0.0
	for i in count:
		var t := float(i) / count
		phase += lerpf(f0, f1, t) / HZ
		smooth = lerpf(smooth, randf_range(-1.0, 1.0), 0.45)
		var tone := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var v := lerpf(tone * 0.6, smooth * 1.6, noise) * pow(1.0 - t, 2.0) * vol
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = HZ
	s.data = data
	_streams[id] = s


func play(id: String) -> void:
	var now := Time.get_ticks_msec()
	var s: SaveData = get_parent().save
	if s.muted or s.volume == 0 or now - int(_last.get(id, -1000)) < 45:
		return
	_last[id] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.pitch_scale = randf_range(0.93, 1.07)
	p.volume_db = linear_to_db(s.volume / 10.0)
	p.play()
