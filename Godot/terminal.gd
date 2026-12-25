extends "res://view.gd"

# Scripted tty playback. No command execution, real username or password input.
const PROMPT := "tm_god@tm-01"
const LINE_HEIGHT := 21.0
const VISIBLE_ROWS := 37
var rows: Array = []
var actions: Array = []
var index := 0
var delay := 0.0
var complete := false
var scroll := 0.0
var skip_box := Rect2(1280,836,265,48)
var rapid := false

func start(controller) -> void:
	super.start(controller)
	_line("Ubuntu 20.04.1 LTS tm-01 tty1",.25,"banner")
	_line("",.02)
	_type("tm-01 login: ","tm_god")
	_type("Password: ","",10)
	_line("Welcome to Ubuntu 20.04.1 LTS (GNU/Linux 5.4.0-45-generic x86_64)",.10,"banner")
	_line("",.04)
	_line("Last login: Mon Sep 14 08:37:16 PDT 2020 on tty1",.32)
	_command("~","ls -al")
	_line("total 28")
	_line("drwxr-xr-x  4 tm_god tm_god 4096 Sep 14 09:00 .")
	_line("drwxr-xr-x  3 root   root   4096 Sep  8 13:40 ..")
	_line("-rw-------  1 tm_god tm_god  381 Sep 14 08:58 .bash_history")
	_line("-rw-r--r--  1 tm_god tm_god 3771 Sep  8 13:40 .bashrc")
	_line("drwxr-xr-x  3 tm_god tm_god 4096 Sep  9 11:16 .cache",.03,"directory")
	_line("-rw-r--r--  1 tm_god tm_god  807 Sep  8 13:40 .profile")
	_line("drwxr-xr-x  5 tm_god tm_god 4096 Sep 14 09:00 prod",.58,"directory")
	_command("~","cd prod")
	_command("~/prod","ls -al")
	_line("total 32")
	_line("drwxr-xr-x  5 tm_god tm_god 4096 Sep 14 09:00 .")
	_line("drwxr-xr-x  4 tm_god tm_god 4096 Sep 14 09:00 ..")
	_line("-rwxr-xr-x  1 tm_god tm_god  347 Sep 14 08:49 awakening.sh",.045,"script")
	_line("drwxr-xr-x  2 tm_god tm_god 4096 Sep 14 08:58 checkpoints",.035,"directory")
	_line("drwxr-xr-x  2 tm_god tm_god 4096 Sep 12 11:18 config",.035,"directory")
	_line("drwxr-xr-x  2 tm_god tm_god 4096 Sep 14 08:57 logs",.035,"directory")
	_line("-rw-r--r--  1 tm_god tm_god 7842 Sep 14 08:51 serve.py",.45)
	_command("~/prod","./awakening.sh")
	_build_logs()
	_step("fade","",.85)
	_step("finish","",0)
	_tick(0.0)

func _line(s: String, seconds := .036, style := "text") -> void:
	_step("line",s,seconds,style)

func _step(kind: String, s: String, seconds: float, style := "text") -> void:
	actions.append([kind,s,seconds,style])

func _command(dir: String, command: String) -> void:
	_type(PROMPT+":"+dir+"$ ",command)

func _type(prefix: String, s: String, hidden_count := 0) -> void:
	_line(prefix,.46,"prompt")
	var count := s.length()+hidden_count
	for i in count:
		var key := "" if hidden_count > 0 else s[i]
		# A burst of typing, with a short pause at separators and before Enter.
		var interval := randf_range(.060,.124)
		if key in [" ", "/", ".", "_"] or (hidden_count>0 and i==4):
			interval += randf_range(.032,.071)
		if i==count-1: interval = randf_range(.156,.226)
		_step("key",key,interval)
	_step("enter","",.24 if hidden_count == 0 else .43)

func _build_logs() -> void:
	_line("[awakening] TIAMAT Research   /   TM-0978   /   2020-09-14 09:01:12 PDT",.19,"script")
	_line("[awakening] CUDA_VISIBLE_DEVICES=0",.1)
	_line("[awakening] exec python3 -u serve.py --config config/tm-0978.json",.34)
	_line("[runtime]   Python 3.8.2    torch 1.6.0    CUDA 10.2",.21)
	_line("[device]    cuda:0    Tesla V100-SXM2-16GB    compute capability 7.0",.10)
	_line("[config]    layers=12    heads=12    hidden=768    context=1024",.10)
	_line("[tokenizer] reading config/vocab.json and config/merges.txt",.13)
	_line("[tokenizer] byte-level BPE ready    vocab_size=50257",.12)
	_line("[weights]   opening checkpoints/tm-0978.pt    map_location=cpu",.18)
	_line("[weights]   building transformer on CPU",.10)
	for n in 12:
		var stem := "[weights]   transformer.h.%02d."%n
		_line(stem+"attn.c_attn.weight   [768, 2304]",.023)
		_line(stem+"mlp.c_fc.weight      [768, 3072]",.023)
		_line(stem+"mlp.c_proj.weight    [3072, 768]",.023)
	_line("[weights]   load_state_dict   missing_keys=0   unexpected_keys=0",.14,"script")
	_line("[runtime]   124,439,808 parameters    tied output embeddings",.095)
	_line("[runtime]   moving model to cuda:0 ...",.23)
	_line("[runtime]   model.eval()    gradients disabled for inference",.12)
	_line("[warmup]    batch=1   sequence=16   forward pass",.11)
	_line("[warmup]    logits shape=(1, 16, 50257)   finite=true",.16)
	_line("[console]   attaching local session to tty1",.22)
	_line("[console]   peer=tm_god    model=TM-0978",.28)
	_line("[ READY ]   TM-0978 is online.",.87,"ready")

func _tick(delta: float) -> void:
	if complete: return
	delay -= delta
	while delay <= 0.0 and index < actions.size():
		var a: Array = actions[index]
		index += 1
		delay += a[2]
		match a[0]:
			"line":
				rows.append([a[1],a[3]])
				if rows.size()>VISIBLE_ROWS:
					rows.pop_front()
					scroll = LINE_HEIGHT
			"key":
				rows.back()[0] += a[1]
				game.audio.play("space" if a[1]==" " else "key")
			"enter": game.audio.play("enter")
			"fade": rapid = true
			"finish": _finish()

func _finish() -> void:
	if complete: return
	complete = true
	game.go("talk")

func _process(delta: float) -> void:
	elapsed += delta
	_tick(minf(delta,.12))
	scroll = maxf(0.0,scroll-delta*1160.0)
	if rapid: modulate.a = clampf(delay/.85,0,1)
	queue_redraw()

func handle(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_SPACE: _finish()
	if e is InputEventMouseMotion: hover(skip_box.has_point(e.position))
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and skip_box.has_point(e.position): _finish()

func _draw() -> void:
	draw_rect(FRAME,Color("050809"))
	var y := 43.0 + scroll
	for i in rows.size():
		var s: String = rows[i][0]
		var style: String = rows[i][1]
		var tint := Color("c2cbd0")
		if style == "banner": tint = WHITE
		if style in ["script","ready"]: tint = Color("83f7ba")
		if style == "directory": tint = Color("83baff")
		if style == "prompt" and s.begins_with(PROMPT):
			label(PROMPT,52,y,BODY,Color("88e3a1"),mono)
			var part := s.substr(PROMPT.length(),s.find("$")-PROMPT.length())
			var x := 52.0+mono.get_string_size(PROMPT,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x
			label(part,x,y,BODY,Color("84baff"),mono)
			label(s.substr(s.find("$")),x+mono.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x,y,BODY,WHITE,mono)
		else: label(s,52,y,BODY,tint,mono)
		if i == rows.size()-1 and style != "ready" and fmod(elapsed,1.0)<.72:
			draw_rect(Rect2(52+mono.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x,y-BODY/2.0,8,BODY),Color("cee4df"))
		y += LINE_HEIGHT
	if not rapid: keycap("Space","연출 건너뛰기",1360,859,Color("90a6ae"))
