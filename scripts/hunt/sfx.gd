extends Node
## Sound of the hunt (web: the tiny WebAudio synth). Every effect is one oscillator with an exponential pitch and volume
## ramp, rendered once into an AudioStreamWAV. Each stage's music loop is a WAV file rendered ahead of time by tools/render_music.gd (rendering it on a worker thread at run time crashed on phones).

const RATE := 22050
const GAIN := 3.0                      ## the web master level is very low; lift it a little
## type, f0, f1, seconds, volume
const SFX := {
	"shoot": ["square", 720, 160, .07, .05], "hit": ["triangle", 220, 70, .07, .12], "crit": ["square", 1100, 380, .1, .07],
	"kill": ["square", 320, 60, .14, .07], "hurt": ["sawtooth", 180, 40, .28, .14], "roll": ["sine", 220, 620, .16, .1],
	"hop": ["sine", 300, 460, .05, .04], "draw": ["triangle", 180, 330, .09, .035], "wave": ["sawtooth", 160, 880, .4, .09],
	"horn": ["square", 196, 294, .7, .09], "fire": ["sawtooth", 90, 300, .45, .08], "warn": ["square", 880, 880, .08, .04],
	"dash": ["sawtooth", 500, 90, .2, .07], "gem": ["sine", 900, 1300, .05, .04], "lvl": ["square", 520, 1040, .3, .07],
	"boss": ["sawtooth", 90, 50, .6, .14],
}
const SONGS := [
	{ "bpm": 104, "lead": [72, 0, 76, 79, 81, 0, 79, 76, 74, 0, 76, 72, 69, 0, 72, 0, 72, 0, 76, 79, 84, 0, 81, 79, 76, 0, 74, 76, 72, 0, 0, 0],
		"bass": [48, 0, 55, 0, 45, 0, 52, 0, 41, 0, 48, 0, 43, 0, 50, 0] },
	{ "bpm": 96, "lead": [62, 0, 63, 66, 67, 0, 66, 63, 62, 0, 60, 62, 63, 0, 62, 0, 69, 0, 67, 66, 67, 0, 63, 62, 60, 0, 62, 63, 62, 0, 0, 0],
		"bass": [38, 0, 38, 45, 38, 0, 38, 45, 39, 0, 39, 46, 38, 0, 38, 45] },
	{ "bpm": 84, "lead": [69, 0, 0, 72, 0, 0, 71, 0, 69, 0, 0, 64, 0, 0, 0, 0, 65, 0, 0, 69, 0, 0, 67, 0, 64, 0, 0, 62, 0, 0, 64, 0],
		"bass": [33, 0, 0, 0, 33, 0, 40, 0, 29, 0, 0, 0, 31, 0, 38, 0] },
	{ "bpm": 120, "lead": [67, 71, 74, 0, 79, 0, 78, 74, 76, 0, 72, 76, 74, 0, 0, 0, 67, 71, 74, 0, 79, 0, 83, 81, 79, 0, 78, 76, 79, 0, 0, 0],
		"bass": [43, 0, 50, 0, 40, 0, 47, 0, 36, 0, 43, 0, 38, 0, 45, 0] },
]

var g
var muted := false
var _streams := {}
var _last := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _songs := {}
var _song_task := {}
var _cur_song := -1
var _mx := Mutex.new()

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)

static func _osc(type: String, p: float) -> float:
	match type:
		"square": return 1.0 if p < .5 else -1.0
		"sawtooth": return 2.0 * p - 1.0
		"triangle": return 4.0 * p - 1.0 if p < .5 else 3.0 - 4.0 * p
	return sin(p * TAU)

static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

static func make(type: String, f0: float, f1: float, d: float, v: float) -> AudioStreamWAV:
	var n := int(d * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var fr: float = f1 / f0
	var gr: float = .0001 / v
	for i in n:
		var k: float = float(i) / n
		phase += f0 * pow(fr, k) / RATE
		phase -= floorf(phase)
		var s: float = _osc(type, phase) * v * pow(gr, k) * GAIN
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767))
	return _wav(data)

func play(k: String) -> void:
	if muted or g.test_steps > 1: return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(k, -1000)) < 40: return
	_last[k] = now
	if not _streams.has(k):
		Trail.mark("소리 만들기 " + k)
		var s: Array = SFX[k]
		_streams[k] = make(s[0], s[1], s[2], s[3], s[4])
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	Trail.mark("소리 재생 " + k)
	p.stream = _streams[k]
	p.play()

# ---- music: one small loop per stage ----
func _render_song(i: int) -> void:
	var song: Dictionary = SONGS[i]
	var sp: float = 60.0 / float(song.bpm) / 2.0
	var lead: Array = song.lead
	var bass: Array = song.bass
	var total := int(lead.size() * sp * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	for st in lead.size():
		var at := int(st * sp * RATE)
		_tone(buf, int(lead[st]), "square", at, sp * 1.6, .018)
		_tone(buf, int(bass[st % bass.size()]), "triangle", at, sp * 1.8, .05)
	var data := PackedByteArray()
	data.resize(total * 2)
	for k in total:
		data.encode_s16(k * 2, int(clampf(buf[k] * GAIN, -1.0, 1.0) * 32767))
	var w := _wav(data)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total
	_mx.lock()
	_songs[i] = w
	_mx.unlock()

static func _tone(buf: PackedFloat32Array, note: int, type: String, at: int, dur: float, vol: float) -> void:
	if note == 0: return
	var f: float = 440.0 * pow(2.0, (note - 69) / 12.0)
	var n := int(dur * RATE)
	var total := buf.size()
	var gr: float = .0001 / vol
	var step: float = f / RATE
	var phase := 0.0
	for i in n:
		phase += step
		phase -= floorf(phase)
		var idx := (at + i) % total
		buf[idx] += _osc(type, phase) * vol * pow(gr, float(i) / n)

func music_update() -> void:
	if g.test_steps > 1: return
	var on: bool = not muted and (g.state == "play" or g.state == "levelup")
	var want: int = g.stage % 4
	if not on:
		if _music.playing: _music.stream_paused = true
		return
	if not _songs.has(want):                                         # the loops are files made ahead of time (tools/render_music.gd)
		Trail.mark("음악 불러오기 %d" % want)
		var w: AudioStreamWAV = load("res://assets/music/song%d.wav" % want)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(round(w.get_length() * w.mix_rate))
		_songs[want] = w
	if _cur_song != want or not _music.playing:
		_cur_song = want
		Trail.mark("음악 재생 %d" % want)
		_music.stream = _songs[want]
		_music.play()
	_music.stream_paused = false

func music_stop() -> void:
	_music.stop()
	_cur_song = -1
