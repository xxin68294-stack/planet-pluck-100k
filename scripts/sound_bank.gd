class_name SoundBank
extends Node

const MIX_RATE: int = 44100
const BGM_MIX_RATE: int = 22050

# Pleasant C-major pentatonic pitch ratios for combo plucking confirmation climb
const COMBO_PITCHES: Array[float] = [1.00, 1.06, 1.122, 1.189, 1.26, 1.335, 1.414, 1.498]

var muted: bool = false

var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _streams: Dictionary = {}
var _last_play_ms: Dictionary = {}
var _bgm_player: AudioStreamPlayer
var _bgm_stream: AudioStreamWAV
var _combo_step: int = 0
var _last_pop_ms: int = 0

func _ready() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, 0.0)

	for _i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_build_sounds()
	_build_and_start_bgm()

func set_muted(value: bool) -> void:
	muted = value
	if _bgm_player:
		_bgm_player.volume_db = -80.0 if muted else -20.5

func next_combo_pitch() -> float:
	var now := Time.get_ticks_msec()
	if now - _last_pop_ms > 950:
		_combo_step = 0
	else:
		_combo_step = mini(COMBO_PITCHES.size() - 1, _combo_step + 1)
	_last_pop_ms = now
	return COMBO_PITCHES[_combo_step] * randf_range(0.985, 1.015)

func _build_sounds() -> void:
	# Crisp ASMR silky hair-brushing "shasha" (沙沙) rustle while loosening a hair
	_streams["tug"] = _synth_shasha_tug(0.095)
	# Unmistakable satisfying confirmation: crisp bubble-wrap/cork "BOP!" + warm marimba ting!
	_streams["pop"] = _synth_cork_marimba_pop(0.145)
	# Wide clamp: crisp double bubble-wrap "BOP-BOP!" + woody resonance
	_streams["clamp"] = _synth_double_pop(0.175)
	# Super tape: snappy paper-peel + cascading triple bubble-pop confirmation
	_streams["tape"] = _synth_tape_pop_burst(0.225)
	# Electric clipper: gentle velvety purr + crisp tactile scissor-click pop
	_streams["clipper"] = _synth_clipper_snip_pop(0.13)
	# Industrial vacuum: airy soft swoosh + bubbly suction bloop-pop confirmation
	_streams["vacuum"] = _synth_vacuum_bloop_pop(0.15)
	# Black-hole laser: crisp crystalline chime-pop confirmation
	_streams["laser"] = _synth_laser_crystal_pop(0.16)
	# Soft hair-forest footsteps rustle
	_streams["rustle"] = _synth_hair_rustle(0.115)
	# Soft muted low wood-bonk when blocked in Overview
	_streams["denied"] = _synth_denied(0.10)
	# Sparkling chimes for golden hair, upgrades, shop, crits, reroll
	_streams["golden"] = _synth_chime([659.25, 880.0, 1174.66, 1567.98], 0.38, 0.84)
	_streams["hex"] = _synth_chime([523.25, 659.25, 783.99, 1046.5], 0.44, 0.85)
	_streams["buy"] = _synth_chime([587.33, 880.0], 0.21, 0.78)
	_streams["flea"] = _synth_mini_bubble_pop(0.085)
	_streams["drone"] = _synth_drone_blip_pop(0.105)
	_streams["jump"] = _synth_jump_hop(0.115)
	_streams["crit"] = _synth_chime([880.0, 1318.5], 0.18, 0.88)
	_streams["reroll"] = _synth_chime([493.88, 659.25, 783.99], 0.19, 0.78)
	# Crisp bubbly magnetic pickup, joyful coin-cascade cash-in & exciting treasure-chest jackpot fanfare!
	_streams["pickup"] = _synth_pickup_bloop(0.095)
	_streams["cashin"] = _synth_chime([587.33, 783.99, 1046.5, 1318.5], 0.34, 0.94)
	_streams["chest_jackpot"] = _synth_chest_jackpot(1.08)
	_streams["jetpack"] = _synth_jetpack_whoosh(0.18)

func _build_and_start_bgm() -> void:
	_bgm_stream = _synth_cozy_daytime_bgm(10.0)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "AmbientBGMPlayer"
	_bgm_player.bus = "Master"
	_bgm_player.stream = _bgm_stream
	_bgm_player.volume_db = -80.0 if muted else -20.5
	add_child(_bgm_player)
	_bgm_player.play()

func play(sound_name: String, pitch_scale: float = 1.0, volume_db: float = 0.0, min_gap_ms: int = 24) -> void:
	if muted or not _streams.has(sound_name):
		return
	var now := Time.get_ticks_msec()
	if _last_play_ms.has(sound_name) and now - int(_last_play_ms[sound_name]) < min_gap_ms:
		return
	_last_play_ms[sound_name] = now

	var p := _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	p.stream = _streams[sound_name]
	p.pitch_scale = clampf(pitch_scale, 0.68, 1.90)
	p.volume_db = volume_db
	p.play()

func _make_wav(samples: PackedFloat32Array, rate: int = MIX_RATE, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -0.98, 0.98) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

# -------------------------------------------------------------------------
# Satisfying ASMR "Shasha" (沙沙) Hair-Brushing Tug + Cork/Bubble-Wrap POP Suite
# Clear contrast: crisp silky "sha-sh" rustle while tugging -> juicy "BOP-DING!" on pluck-out!
# -------------------------------------------------------------------------
func _synth_shasha_tug(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1109
	var lp1 := 0.0
	var bp1 := 0.0
	var lp2 := 0.0
	var bp2 := 0.0
	for i in count:
		var t := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		# Warm silky mid-high brush band sweeping upward (1550Hz -> 3050Hz)
		var fc1 := lerpf(1550.0, 3050.0, pow(t, 0.75))
		var f1 := clampf(2.0 * sin(PI * fc1 / float(MIX_RATE)), 0.05, 0.85)
		var hp1 := white - lp1 - 0.62 * bp1
		bp1 += f1 * hp1
		lp1 += f1 * bp1
		# Fine crisp strand-sparkle band (~4300Hz) for unmistakable ASMR "sha-sha" texture
		var f2 := clampf(2.0 * sin(PI * 4300.0 / float(MIX_RATE)), 0.05, 0.88)
		var hp2 := white - lp2 - 0.70 * bp2
		bp2 += f2 * hp2
		lp2 += f2 * bp2
		# Natural dual-syllable hair-rustle swell envelope (smooth attack, airy tail)
		var env := sin(PI * t) * (0.76 + 0.24 * sin(t * TAU * 1.85))
		var sig := (bp1 * 1.18 + bp2 * 0.56) * env
		buf[i] = tanh(sig * 1.55) * 0.96
	return _make_wav(buf)

func _synth_cork_marimba_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2202
	var pop_ph := 0.0
	var mar_ph := 0.0
	var lp := 0.0
	var bp := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var t := float(i) / float(count)
		# 1) Fat, punchy 22ms acoustic bubble-wrap / cork release POP (200Hz -> 720Hz!)
		var pt := clampf(s / 0.023, 0.0, 1.0)
		var pop_f := lerpf(200.0, 720.0, pow(pt, 0.52))
		pop_ph += TAU * pop_f / float(MIX_RATE)
		var pop_env := smoothstep(0.0, 0.0022, s) * exp(-s * 46.0)
		var cork_pop := sin(pop_ph) * pop_env * 1.48

		# 2) Warm hollow marimba / woodblock confirmation note (587.33Hz D5 + crisp wood overtone)
		var mt := maxf(0.0, s - 0.009)
		mar_ph += TAU * 587.33 / float(MIX_RATE)
		var mar_env := smoothstep(0.007, 0.014, s) * exp(-mt * 19.0)
		var marimba := (sin(mar_ph) * 0.78 + sin(mar_ph * 2.0) * 0.22 + sin(mar_ph * 2.756) * 0.14 * exp(-mt * 44.0)) * mar_env * 0.98

		# 3) Crisp air-release snap right at pop crest (6ms)
		var white := rng.randf_range(-1.0, 1.0)
		var hp := white - lp - 0.50 * bp
		bp += 0.42 * hp
		lp += 0.42 * bp
		var air_snap := bp * exp(-s * 135.0) * 0.72

		buf[i] = tanh((cork_pop + marimba + air_snap) * (1.0 - smoothstep(0.88, 1.0, t)) * 1.28) * 0.98
	return _make_wav(buf)

func _synth_double_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var pt1 := clampf(s / 0.020, 0.0, 1.0)
		p1 += TAU * lerpf(210.0, 680.0, pow(pt1, 0.55)) / float(MIX_RATE)
		var b1 := sin(p1) * smoothstep(0.0, 0.002, s) * exp(-s * 46.0) * 1.28

		var s2 := maxf(0.0, s - 0.036)
		var pt2 := clampf(s2 / 0.020, 0.0, 1.0)
		p2 += TAU * lerpf(260.0, 840.0, pow(pt2, 0.55)) / float(MIX_RATE)
		var b2 := sin(p2) * smoothstep(0.034, 0.038, s) * exp(-s2 * 44.0) * 1.28

		var mar := (sin(TAU * 587.33 * s) * 0.48 + sin(TAU * 783.99 * s2) * 0.48 * smoothstep(0.034, 0.042, s)) * exp(-s * 15.0) * 0.85
		buf[i] = tanh((b1 + b2 + mar) * 1.24) * 0.98
	return _make_wav(buf)

func _synth_tape_pop_burst(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4404
	var lp := 0.0
	var bp := 0.0
	var pops := [0.025, 0.068, 0.115]
	var pop_base := [523.25, 659.25, 783.99]
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var t := float(i) / float(count)
		# Short crisp paper-peel onset
		var white := rng.randf_range(-1.0, 1.0)
		var fc := lerpf(2000.0, 3800.0, t)
		var f := clampf(2.0 * sin(PI * fc / float(MIX_RATE)), 0.05, 0.85)
		var hp := white - lp - 0.55 * bp
		bp += f * hp
		lp += f * bp
		var rip := bp * smoothstep(0.0, 0.015, s) * exp(-s * 15.0) * 0.68

		# Cascading triple bubble-wrap confirmation pops!
		var burst := 0.0
		for k in 3:
			var st: float = pops[k]
			if s >= st:
				var dt := s - st
				var pf: float = pop_base[k]
				var env := smoothstep(0.0, 0.0025, dt) * exp(-dt * 32.0)
				burst += (sin(TAU * lerpf(pf * 0.45, pf, minf(1.0, dt / 0.016)) * dt) * 0.68 + sin(TAU * pf * dt) * 0.36) * env * 0.84
		buf[i] = tanh((rip + burst) * 1.26) * 0.98
	return _make_wav(buf)

func _synth_clipper_snip_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var t := float(i) / float(count)
		var pt := clampf(s / 0.018, 0.0, 1.0)
		p += TAU * lerpf(280.0, 760.0, pt) / float(MIX_RATE)
		var snip_pop := sin(p) * smoothstep(0.0, 0.002, s) * exp(-s * 45.0) * 1.15
		var wood := sin(TAU * 659.25 * s) * exp(-s * 24.0) * 0.58
		var purr := sin(TAU * 138.0 * s) * smoothstep(0.0, 0.015, s) * (1.0 - smoothstep(0.75, 1.0, t)) * 0.30
		buf[i] = tanh((snip_pop + wood + purr) * 1.22) * 0.98
	return _make_wav(buf)

func _synth_vacuum_bloop_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6606
	var air := 0.0
	var p := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var t := float(i) / float(count)
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.14)
		var pt := clampf(s / 0.028, 0.0, 1.0)
		p += TAU * lerpf(260.0, 900.0, pow(pt, 0.6)) / float(MIX_RATE)
		var bloop := sin(p) * smoothstep(0.0, 0.003, s) * exp(-s * 28.0) * 1.15
		var whoosh := air * smoothstep(0.0, 0.015, s) * (1.0 - smoothstep(0.70, 1.0, t)) * 0.45
		buf[i] = tanh((bloop + whoosh) * 1.22) * 0.98
	return _make_wav(buf)

func _synth_laser_crystal_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var pt := clampf(s / 0.020, 0.0, 1.0)
		p += TAU * lerpf(360.0, 980.0, pt) / float(MIX_RATE)
		var pop := sin(p) * smoothstep(0.0, 0.002, s) * exp(-s * 38.0) * 1.02
		var chime := (sin(TAU * 783.99 * s) * 0.62 + sin(TAU * 1174.66 * s) * 0.40) * exp(-s * 17.0) * 0.72
		buf[i] = tanh((pop + chime) * 1.22) * 0.98
	return _make_wav(buf)

func _synth_pickup_bloop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var t := float(i) / float(count)
		var freq := lerpf(460.0, 1080.0, pow(t, 0.55))
		p += TAU * freq / float(MIX_RATE)
		var env := smoothstep(0.0, 0.004, s) * exp(-s * 26.0)
		buf[i] = clampf((sin(p) * 0.78 + sin(p * 2.0) * 0.16) * env * 0.92, -0.96, 0.96)
	return _make_wav(buf)

func _synth_hair_rustle(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var lp := 0.0
	var bp := 0.0
	for i in count:
		var t := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		var f := clampf(2.0 * sin(PI * 2100.0 / float(MIX_RATE)), 0.05, 0.80)
		var hp := white - lp - 0.65 * bp
		bp += f * hp
		lp += f * bp
		var env := sin(PI * t) * (0.70 + 0.30 * sin(t * 34.0))
		buf[i] = clampf(bp * env * 0.62, -0.96, 0.96)
	return _make_wav(buf)

func _synth_mini_bubble_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var pt := clampf(s / 0.018, 0.0, 1.0)
		p += TAU * lerpf(320.0, 860.0, pow(pt, 0.55)) / float(MIX_RATE)
		var env := smoothstep(0.0, 0.002, s) * exp(-s * 48.0)
		buf[i] = clampf(sin(p) * env * 0.78, -0.96, 0.96)
	return _make_wav(buf)

func _synth_drone_blip_pop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var p := 0.0
	for i in count:
		var s := float(i) / float(MIX_RATE)
		var pt := clampf(s / 0.020, 0.0, 1.0)
		p += TAU * lerpf(420.0, 980.0, pt) / float(MIX_RATE)
		var env := smoothstep(0.0, 0.0025, s) * exp(-s * 38.0)
		buf[i] = clampf((sin(p) * 0.72 + sin(p * 1.5) * 0.22) * env * 0.70, -0.96, 0.96)
	return _make_wav(buf)

func _synth_denied(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(300.0, 200.0, t)
		phase += TAU * freq / float(MIX_RATE)
		var env := smoothstep(0.0, 0.08, t) * pow(1.0 - t, 1.5)
		buf[i] = clampf(sin(phase) * env * 0.58, -0.96, 0.96)
	return _make_wav(buf)

func _synth_jump_hop(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(250.0, 560.0, pow(t, 0.68))
		phase += TAU * freq / float(MIX_RATE)
		var env := smoothstep(0.0, 0.08, t) * pow(1.0 - t, 1.55)
		buf[i] = clampf((sin(phase) * 0.72 + sin(phase * 2.0) * 0.14) * env * 0.62, -0.96, 0.96)
	return _make_wav(buf)

func _synth_chime(notes: Array, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for n_idx in notes.size():
		var freq := float(notes[n_idx])
		var start_i := int((float(n_idx) / float(notes.size())) * float(count) * 0.52)
		for i in range(start_i, count):
			var local_t := float(i - start_i) / float(maxi(1, count - start_i))
			var s := float(i - start_i) / float(MIX_RATE)
			var env := exp(-local_t * 4.2) * smoothstep(0.0, 0.025, local_t)
			buf[i] += (sin(TAU * freq * s) + 0.28 * sin(TAU * freq * 2.0 * s)) * env * (amp / float(notes.size()) * 1.8)
	return _make_wav(buf)

# Classic Exciting Treasure Chest Jackpot Fanfare (rising glockenspiel -> major brass/bell chord -> coin shower!)
func _synth_chest_jackpot(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)

	# 1) Crisp upward treasure-latch pop (0.00 - 0.05s)
	var pop_p := 0.0
	for i in mini(count, int(0.06 * MIX_RATE)):
		var s := float(i) / float(MIX_RATE)
		pop_p += TAU * lerpf(280.0, 860.0, clampf(s / 0.024, 0.0, 1.0)) / float(MIX_RATE)
		buf[i] += sin(pop_p) * smoothstep(0.0, 0.002, s) * exp(-s * 48.0) * 0.75

	# 2) Rapid sparkling rising arpeggio: C5 -> E5 -> G5 -> B5 -> C6
	var arp := [
		[0.035, 523.25],
		[0.100, 659.25],
		[0.165, 783.99],
		[0.230, 987.77],
		[0.295, 1046.50]
	]
	for item in arp:
		var st: float = float(item[0])
		var freq: float = float(item[1])
		var si := int(st * MIX_RATE)
		var nlen := mini(count - si, int(0.32 * MIX_RATE))
		for j in nlen:
			var lt := float(j) / float(MIX_RATE)
			var env := smoothstep(0.0, 0.004, lt) * exp(-lt * 8.5)
			var bell := (sin(TAU * freq * lt) * 0.65 + sin(TAU * freq * 2.0 * lt) * 0.28 + sin(TAU * freq * 3.0 * lt) * 0.14) * env * 0.52
			buf[si + j] += bell

	# 3) Triumphant celebratory jackpot chord (C5 + E5 + G5 + C6 + E6) with warm shimmer!
	var chord_start := int(0.32 * MIX_RATE)
	var chord_freqs := [523.25, 659.25, 783.99, 1046.50, 1318.51]
	for i in range(chord_start, count):
		var lt := float(i - chord_start) / float(MIX_RATE)
		var env := smoothstep(0.0, 0.015, lt) * exp(-lt * 2.45) * (1.0 - smoothstep(0.68, 0.76, lt))
		var shimmer := 1.0 + 0.10 * sin(TAU * 7.2 * lt)
		var acc := 0.0
		for k in chord_freqs.size():
			var f: float = chord_freqs[k]
			var w := 0.25 if k < 3 else 0.19
			acc += (sin(TAU * f * lt) * 0.72 + sin(TAU * f * 2.0 * lt) * 0.22 + sin(TAU * f * 3.0 * lt) * 0.06) * w
		buf[i] += acc * env * shimmer * 1.15

	# 4) Sparkling coin-shower chimes cascading across the jackpot tail
	var coins_t := [0.42, 0.49, 0.56, 0.64, 0.72, 0.81]
	var coins_f := [2093.0, 2637.0, 2349.3, 3136.0, 2637.0, 3520.0]
	for k in coins_t.size():
		var si := int(float(coins_t[k]) * MIX_RATE)
		var cf: float = float(coins_f[k])
		var clen := mini(count - si, int(0.22 * MIX_RATE))
		for j in clen:
			var lt := float(j) / float(MIX_RATE)
			var env := smoothstep(0.0, 0.002, lt) * exp(-lt * 19.0)
			buf[si + j] += (sin(TAU * cf * lt) * 0.70 + sin(TAU * cf * 1.5 * lt) * 0.30) * env * 0.24

	for i in count:
		buf[i] = tanh(buf[i] * 1.25) * 0.97
	return _make_wav(buf)

func _synth_jetpack_whoosh(dur: float) -> AudioStreamWAV:
	var count := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8808
	var lp := 0.0
	var bp := 0.0
	var p := 0.0
	for i in count:
		var t := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		var fc := lerpf(420.0, 960.0, sin(PI * t))
		var f := clampf(2.0 * sin(PI * fc / float(MIX_RATE)), 0.04, 0.65)
		var hp := white - lp - 0.58 * bp
		bp += f * hp
		lp += f * bp
		p += TAU * lerpf(165.0, 240.0, t) / float(MIX_RATE)
		var env := sin(PI * t)
		buf[i] = tanh((bp * 0.85 + sin(p) * 0.24) * env * 1.15) * 0.84
	return _make_wav(buf)

# -------------------------------------------------------------------------
# Whisper-Soft Looping Daytime Breeze + Cozy Felt-Kalimba Ambient BGM
# -------------------------------------------------------------------------
func _synth_cozy_daytime_bgm(dur: float) -> AudioStreamWAV:
	var count := int(dur * BGM_MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202606

	var b1 := 0.0
	var b2 := 0.0
	for i in count:
		var s := float(i) / float(BGM_MIX_RATE)
		var t_loop := float(i) / float(count)
		var swell := 0.55 + 0.45 * sin(TAU * t_loop)
		var white := rng.randf_range(-1.0, 1.0)
		b1 = lerpf(b1, white, 0.035)
		b2 = lerpf(b2, b1, 0.045)
		var breeze := b2 * 0.55 * swell
		var pad := (sin(TAU * 130.81 * s) * 0.34 + sin(TAU * 196.00 * s) * 0.26 + sin(TAU * 293.66 * s) * 0.16 + sin(TAU * 329.63 * s) * 0.14) * (0.24 + 0.08 * sin(TAU * t_loop))
		buf[i] = breeze + pad

	var melody := [
		[0.40, 523.25],
		[1.65, 659.25],
		[2.90, 587.33],
		[4.15, 783.99],
		[5.40, 659.25],
		[6.65, 440.00],
		[7.90, 587.33],
		[9.00, 392.00]
	]
	for item in melody:
		var start_s: float = float(item[0])
		var freq: float = float(item[1])
		var start_i := int(start_s * float(BGM_MIX_RATE))
		var note_len := int(1.65 * float(BGM_MIX_RATE))
		for j in note_len:
			var idx := (start_i + j) % count
			var lt := float(j) / float(BGM_MIX_RATE)
			var env := smoothstep(0.0, 0.018, lt) * exp(-lt * 2.55)
			var tone := (sin(TAU * freq * lt) * 0.78 + sin(TAU * freq * 2.0 * lt) * 0.14) * env * 0.34
			buf[idx] = clampf(buf[idx] + tone, -0.94, 0.94)

	var fade_n := int(0.15 * float(BGM_MIX_RATE))
	for k in fade_n:
		var a := float(k) / float(fade_n)
		buf[k] = lerpf(buf[count - fade_n + k], buf[k], a)

	return _make_wav(buf, BGM_MIX_RATE, true)
