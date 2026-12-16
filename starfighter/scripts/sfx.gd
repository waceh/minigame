extends Node
# 절차적 효과음·음악 (외부 파일 없음)

const RATE = 22050
var players: Array = []
var music_player: AudioStreamPlayer
var sounds := {}
var tracks := {}
var next_player := 0
var muted := false
var music_on := true
var current_track := ""

func _ready():
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -14
	add_child(music_player)
	sounds["shot"] = make([[880, 0.05, "sq", 0.18, -400]])
	sounds["laser"] = make([[1400, 0.06, "saw", 0.12, -800]])
	sounds["hit"] = make_noise(0.05, 0.25, 0.6)
	sounds["boom"] = make_noise(0.35, 0.55, 0.15, [[90, 0.3, "sin", 0.4, -50]])
	sounds["bigboom"] = make_noise(0.9, 0.7, 0.08, [[60, 0.8, "sin", 0.5, -30]])
	sounds["power"] = make([[523, 0.08, "tri", 0.3, 0], [659, 0.08, "tri", 0.3, 0, 0.07], [784, 0.08, "tri", 0.3, 0, 0.14], [1046, 0.15, "tri", 0.3, 0, 0.21]])
	sounds["coin"] = make([[1320, 0.05, "sq", 0.12, 0], [1760, 0.08, "sq", 0.12, 0, 0.04]])
	sounds["hurt"] = make_noise(0.5, 0.5, 0.2, [[300, 0.5, "saw", 0.35, -250]])
	sounds["bomb"] = make_noise(1.2, 0.6, 0.05, [[120, 1.0, "saw", 0.3, -90]])
	sounds["alarm"] = make([[440, 0.25, "sq", 0.2, 0], [330, 0.25, "sq", 0.2, 0, 0.3], [440, 0.25, "sq", 0.2, 0, 0.6], [330, 0.25, "sq", 0.2, 0, 0.9]])
	sounds["select"] = make([[990, 0.05, "sq", 0.15, 0]])
	sounds["eshot"] = make([[500, 0.07, "sq", 0.08, -250]])
	sounds["clear"] = make([[523, 0.15, "tri", 0.3, 0], [659, 0.15, "tri", 0.3, 0, 0.12], [784, 0.15, "tri", 0.3, 0, 0.24], [1046, 0.4, "tri", 0.3, 0, 0.36]])
	sounds["shield"] = make([[660, 0.2, "sin", 0.3, 400]])

func osc(kind: String, phase: float) -> float:
	match kind:
		"sq": return 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		"saw": return fmod(phase, 1.0) * 2.0 - 1.0
		"tri": return 1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)
		_: return sin(phase * TAU)

# notes: [freq, dur, wave, vol, slide, delay]
func make(notes: Array, noise_part: Array = []) -> AudioStreamWAV:
	var total := 0.0
	for n in notes: total = maxf(total, n[1] + (n[5] if n.size() > 5 else 0.0))
	for n in noise_part: total = maxf(total, n[0])
	var count := int(total * RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(count)
	for n in notes:
		var start := int((n[5] if n.size() > 5 else 0.0) * RATE)
		var length := int(n[1] * RATE)
		var phase := 0.0
		for i in range(length):
			var k := float(i) / length
			var f: float = n[0] + n[4] * k
			phase += f / RATE
			var env := (1.0 - k) * minf(1.0, i / 80.0)
			buf[start + i] += osc(n[2], phase) * n[3] * env
	for nz in noise_part:
		var length := int(nz[0] * RATE)
		var last := 0.0
		for i in range(length):
			var k := float(i) / length
			last = lerpf(last, randf() * 2.0 - 1.0, nz[2])
			buf[i] += last * nz[1] * pow(1.0 - k, 2.0)
	return to_wav(buf, RATE)

func make_noise(dur: float, vol: float, smooth: float, tone_notes: Array = []) -> AudioStreamWAV:
	return make(tone_notes, [[dur, vol, smooth]])

func to_wav(buf: PackedFloat32Array, rate: int, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in range(buf.size()):
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = buf.size()
	return wav

func play(name: String, pitch: float = 1.0):
	if muted or not sounds.has(name): return
	var p: AudioStreamPlayer = players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sounds[name]
	p.pitch_scale = pitch
	p.play()

# 짧은 반복 음악을 만든다: 베이스 + 아르페지오 + 킥
func build_track(name: String) -> AudioStreamWAV:
	if tracks.has(name): return tracks[name]
	var rate := 11025
	var specs := {
		"title": {"bpm": 92, "root": 57, "prog": [0, 5, 3, 7], "scale": [0, 4, 7, 11, 14], "drums": false},
		"stage": {"bpm": 138, "root": 52, "prog": [0, 0, 8, 10], "scale": [0, 3, 7, 10, 12], "drums": true},
		"boss": {"bpm": 156, "root": 50, "prog": [0, 1, 0, 6], "scale": [0, 1, 5, 7, 8], "drums": true},
		"ending": {"bpm": 80, "root": 60, "prog": [0, 5, 9, 7], "scale": [0, 4, 7, 12, 16], "drums": false},
	}
	var sp: Dictionary = specs[name]
	var step: float = 60.0 / sp.bpm / 2.0
	var steps := 32
	var count := int(step * steps * rate)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for s in range(steps):
		var bar := int(s / 8) % 4
		var root: int = sp.root + sp.prog[bar]
		var start := int(s * step * rate)
		var length := int(step * rate)
		var deg: int = sp.scale[(s * 2 + bar) % sp.scale.size()]
		var f_lead := 440.0 * pow(2.0, (root + deg + (12 if s % 4 == 3 else 0) - 57) / 12.0)
		var f_bass := 440.0 * pow(2.0, (root - 24 - 57 + 12) / 12.0)
		var ph1 := 0.0
		var ph2 := 0.0
		for i in range(length):
			if start + i >= count: break
			var k := float(i) / length
			ph1 += f_lead / rate
			ph2 += f_bass / rate
			var v := osc("sq" if sp.drums else "tri", ph1) * 0.16 * (1.0 - k * 0.8)
			if s % 2 == 0: v += osc("tri", ph2) * 0.32 * (1.0 - k * 0.3)
			if sp.drums and s % 4 == 0 and i < rate * 0.12:
				var kk := float(i) / (rate * 0.12)
				v += sin(TAU * (120.0 - 80.0 * kk) * i / rate) * 0.5 * (1.0 - kk)
			if sp.drums and s % 4 == 2 and i < rate * 0.03:
				v += (randf() * 2.0 - 1.0) * 0.15
			buf[start + i] += v
	var wav := to_wav(buf, rate, true)
	tracks[name] = wav
	return wav

func music(name: String):
	if current_track == name and music_player.playing: return
	current_track = name
	if not music_on or name == "":
		music_player.stop()
		return
	music_player.stream = build_track(name)
	music_player.play()

func set_music_enabled(on: bool):
	music_on = on
	if not on: music_player.stop()
	else:
		var t := current_track
		current_track = ""
		music(t)

# 웹 페이지의 공용 '소리 끄기' 버튼(js/common/mute.js)과 연동: 같은 출처 localStorage를 읽어 마스터 버스를 끈다
var _page_mute_timer := 0.0
func _process(delta: float) -> void:
	if not OS.has_feature("web"):
		return
	_page_mute_timer -= delta
	if _page_mute_timer > 0.0:
		return
	_page_mute_timer = 0.4
	var stored = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('minigame.muted')==='1'}catch(e){return false}})()", true)
	var on := bool(stored)
	if AudioServer.is_bus_mute(0) != on:
		AudioServer.set_bus_mute(0, on)
