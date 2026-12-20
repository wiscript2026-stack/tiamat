extends Node

# Recorded key press and release pairs. RATE applies only to the music and UI.
const KEYSTROKE := preload("res://audio/keystroke.wav")
const WIDE_KEY := preload("res://audio/enter.wav")
const RATE := 24000
var pool: Array[AudioStreamPlayer] = []
var sounds := {}
var next := 0
var keys := 0
var enters := 0
var pad: AudioStreamPlayer
var volume := 0.52
var current_space := "title"
var muted := false
var music := .24
var silent_test := false

func setup(testing: bool) -> void:
	silent_test = testing
	for i in 10:
		var player := AudioStreamPlayer.new()
		add_child(player)
		pool.append(player)
	sounds.key = KEYSTROKE
	sounds.space = WIDE_KEY
	sounds.enter = WIDE_KEY
	sounds.move = _bell(640,0.075)
	sounds.send = _bell(720,.24)
	sounds.receive = _bell(480,.28)
	sounds.open = _bell(330,.75)
	sounds.warning = _bell(880,.32)
	sounds.timeout = _bell(220,.68)
	pad = AudioStreamPlayer.new()
	add_child(pad)
	pad.stream = _chord()
	pad.volume_db = -60
	if not testing: pad.play()

func update(settings: Dictionary, room: String) -> void:
	volume = settings.effects/100.0
	music = settings.music/100.0
	muted = settings.muted
	current_space = room
	if muted:
		for player in pool: player.stop()

func _process(delta: float) -> void:
	var target := music * (0.0 if muted or current_space == "boot" else 0.46 if current_space in ["talk","event"] else 1.0)
	pad.volume_linear = lerpf(pad.volume_linear,target,1.0-exp(-delta*5.0))

func play(kind: String) -> void:
	if kind in ["key","space"]: keys += 1
	elif kind == "enter": enters += 1
	if muted or volume == 0 or silent_test: return
	var p := pool[next]
	next = (next+1)%pool.size()
	p.stream = sounds[kind]
	var strength := 1.0
	p.pitch_scale = 1.0
	match kind:
		"key":
			p.pitch_scale = randf_range(.966,1.034)
			strength = randf_range(.68,.96)
		"space":
			p.pitch_scale = .94
			strength = .77
		"enter":
			p.pitch_scale = randf_range(.98,1.01)
			strength = 1.12
	p.volume_linear = volume*strength
	p.play()

func _wave(data: PackedByteArray, repeat := false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if repeat:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = data.size() >> 1
	return wav

func _bell(hz: float, duration: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var samples := int(RATE*duration)
	data.resize(2*samples)
	for i in samples:
		var t := float(i)/RATE
		var a := TAU*hz*t
		var v := (sin(a)+.32*sin(1.5*a))*exp(-7*t/duration)*minf(1,t*200)*(.18 if duration<.1 else .26)
		data.encode_s16(2*i,int(32767*v))
	return _wave(data)

func _chord() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(2*RATE*8)
	for i in RATE*8:
		var a := TAU*float(i)/RATE
		var v := .085*sin(a*110)+.062*sin(a*164.875)+.04*sin(a*220.125)
		v += (.032*sin(a*329.625)+.023*sin(a*493.875))*(.55+.44*sin(a*.125))
		data.encode_s16(i*2,int(32767*v))
	return _wave(data,true)
