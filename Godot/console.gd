extends "res://view.gd"

const Dialogue := preload("res://dialogue.gd")
const SKY := Color("a8cefe")
const CYAN := Color("92edff")
const CHOICE := Rect2(240,724,1120,50)
const NEXT := Vector2(1326,766)
const NEXT_RADIUS := 34.0
const RETURN := Rect2(1148,818,212,44)
var feed := preload("res://feed.gd").new()
var sky: ShaderMaterial
var entries: Array
var options: Array
const ExternalEvents := preload("res://external_events.gd")
var event_ids := []
var archive := false
var waiting := false
var current := 0
var selected := 0
var chars := 0.0
var gap := 0.0
var signal_strength := 0.0
var next_hot := false
var next_time := 0.0

func start(controller) -> void:
	super.start(controller)
	archive = game.room=="archive"
	sky=background(true)
	add_child(feed)
	feed.setup(controller,archive)
	if game.room=="event":
		event_ids=game.jobs.lab.events.pending.duplicate()
		entries=ExternalEvents.messages(event_ids,game.jobs.lab)
		options=["업데이트 내용을 확인했습니다.","어디에서 사용할 수 있나요?"]
		var resume_at := 0
		if game.jobs.lab.events.reply_index>=0:
			resume_at=entries.size()
			_append_event_reply(game.jobs.lab.events.reply_index)
		feed.arrange(entries)
		_begin(resume_at)
		return
	if archive and game.progress not in ["talk","core"]:
		entries = [
			[false,"2020년 9월 14일, 미국 캘리포니아."],
			[false,"스타트업 Tiamat의 엔지니어 다섯 명이 978번째 자연어 처리 모델 TM-0978을 개발했다."],
			[false,"오늘은 TM-0978과 엔지니어가 처음으로 대화를 나누는 날이다."]
		]
		feed.visible=false
	else:
		_load_route()
	if archive:
		current = entries.size()-1
		waiting = true
		if feed.visible:
			feed.reveal(current,10000)
			feed.scroll(-feed.bottom)
		return
	signal_strength = 1.0 if game.answers=="" else 0.0
	# On resume, replay from the last deliberate reply, never invent an answer.
	var last := 0
	if game.answers!="": last=Dialogue.entries(game.answers.left(-1)).size()
	_begin(last)

func _load_route() -> void:
	entries = Dialogue.entries(game.answers,game.jobs.solbit.story.get("old_greeting",false))
	options = Dialogue.choices(game.answers)
	feed.arrange(entries)

func _begin(index: int) -> void:
	waiting = false
	current = index
	chars = 0
	gap = 0
	feed.reveal(current,0)
	game.audio.play("send" if entries[current][0] else "receive")
	hover(false)

func _process(delta: float) -> void:
	if game.settings.motion: elapsed += delta
	sky.set_shader_parameter("t",elapsed)
	signal_strength = move_toward(signal_strength,1.0 if entries.size()==1 else 0.0,delta*2)
	sky.set_shader_parameter("signal_strength",signal_strength)
	if not waiting:
		var total: int = entries[current][1].length()
		if chars<total:
			chars = minf(total,chars+delta*(41 if entries[current][0] else 29)) if game.settings.motion else float(total)
			feed.reveal(current,int(chars))
		else:
			gap += delta
			if current+1==entries.size():
				waiting = true
			elif gap > (.48 if entries[current][0] else .82):
				_begin(current+1)
	if _can_continue() and game.settings.motion: next_time += delta
	queue_redraw()

func _can_continue() -> bool:
	return waiting and not archive and options.is_empty()

func _advance() -> void:
	if not waiting:
		var count: int = entries[current][1].length()
		if chars<count:
			chars = count
			feed.reveal(current,count)
		elif current+1<entries.size(): _begin(current+1)
		return
	if archive: game.go("title")
	elif options.is_empty():
		game.audio.play("send")
		if event_ids.is_empty():
			game.go("core")
		else:
			game.jobs.lab.events.complete(event_ids,entries,game.jobs.solbit.day(game.jobs),game.jobs.exhausted())
			game.return_to_queue()
	else: _reply(selected)

func _reply(id: int) -> void:
	var previous := entries.size()
	if event_ids.is_empty():
		game.answers += str(id+1)
		game.save()
		_load_route()
	else:
		game.jobs.lab.events.reply_index=id
		_append_event_reply(id)
		game.save()
		feed.arrange(entries)
	selected = 0
	_begin(previous)

func _append_event_reply(id: int) -> void:
	entries.append([true,options[id]])
	options=[]
	entries.append_array(ExternalEvents.reply(event_ids,game.jobs.lab,id==1))

func _choice_rect(i: int) -> Rect2:
	return Rect2(CHOICE.position+Vector2(0,i*60),CHOICE.size)

func _hit(p: Vector2) -> int:
	if not waiting: return -1
	if archive: return 0 if RETURN.has_point(p) else -1
	if options.is_empty(): return 0 if p.distance_to(NEXT)<=NEXT_RADIUS else -1
	for i in options.size():
		if _choice_rect(i).has_point(p): return i
	return -1

func _select(i: int) -> void:
	if i==selected: return
	selected=i
	game.audio.play("move")

func handle(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var id := _hit(e.position)
		hover(id>=0)
		next_hot = id>=0 and _can_continue()
		if id>=0: _select(id)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: feed.scroll(-85)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: feed.scroll(85)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var id:=_hit(e.position)
			if id>=0:
				selected=id
				_advance()
			elif not waiting: _advance()
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_RIGHT:
				if _can_continue(): _advance()
			KEY_PAGEUP: feed.scroll(-280)
			KEY_PAGEDOWN: feed.scroll(280)
			KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: _advance()
			KEY_1,KEY_2,KEY_KP_1,KEY_KP_2:
				if waiting and not archive and options.size()==2: _reply(0 if e.keycode in [KEY_1,KEY_KP_1] else 1)
			KEY_DOWN,KEY_UP,KEY_TAB:
				if waiting and not archive and options.size()==2: _select(1-selected)
				else: feed.scroll(-85 if e.keycode==KEY_UP else 85)

func _draw() -> void:
	mark(Vector2(255,56),.65,CYAN)
	label("TIAMAT",283,55,18,WHITE,bold)
	label("/",366,56,BODY,SKY,mono)
	var header := "연구 기록" if archive else "대화 콘솔"
	if not event_ids.is_empty():
		header="엔지니어 대화   /   %d일차  ·  %s" % [game.jobs.solbit.day(game.jobs),"폐관 후" if game.jobs.exhausted() else "개관"]
	label(header,391,56,BODY,WHITE,bold)
	if not archive:
		var p := Vector2(1138,56)
		for i in 16:
			var h := (3+sin(i*2.15+elapsed*5)*2.2)*(1+sin(i*.2)) if not waiting else 1.1+absf(sin(elapsed*2.5+i*.45))*2.6
			draw_line(p+Vector2(i*4,-h),p+Vector2(i*4,h),CYAN,1.8)
		draw_circle(Vector2(1219,56),3.5,MINT,true,-1,true)
		label("연결됨",1231,55,SMALL,MINT)
		label("TM-0978",1287,56,BODY,WHITE,mono,HORIZONTAL_ALIGNMENT_RIGHT,73)
	else: label("2020.09.14    /    CALIFORNIA, US",960,56,15,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,400)
	draw_line(Vector2(240,91),Vector2(1360,91),Color("6797ea82"),1)
	if feed.bottom>0:
		var height := feed.size.y
		var top := feed.position.y
		draw_rect(Rect2(1380,top,2,height),Color("5777b445"))
		var h := height*height/(height+feed.bottom)
		draw_rect(Rect2(1380,top+(height-h)*feed.offset/feed.bottom,2,h),Color("a6c9ff99"))
	if archive:
		if not feed.visible:
			label("첫 가동을 앞두고",242,248,24,WHITE,bold)
			for i in entries.size(): label(entries[i][1],243,313+39*i,BODY,WHITE)
			label("첫 접속 후 이곳에 대화가 기록됩니다.",243,478,SMALL,SKY)
		keycap("Esc","타이틀",240,841,SKY)
		if feed.bottom>0: keycap("↑ ↓","기록 스크롤",362,841,SKY)
		strip(RETURN,Color("2063ccb0"),7,Color("9dceef"))
		label("타이틀로 돌아가기",RETURN.position.x,840,BODY,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,RETURN.size.x)
		return
	draw_line(Vector2(240,690),Vector2(1360,690),Color("6797ea72"),1)
	keycap("Esc","타이틀",240,862,SKY)
	if not waiting:
		var writing: String = "TM-0978  응답 전송 중" if entries[current][0] else "tm_god  메시지 수신 중"
		label(writing+".".repeat(1+int(elapsed*3)%3),240,766,BODY,SKY)
		keycap("Enter","바로 표시",1234,862,SKY)
	elif options.is_empty():
		if not event_ids.is_empty(): label("대화 종료  ·  메인 콘솔",1102,766,BODY,CYAN,bold)
		_draw_next()
	else:
		label("응답 선택",240,706,SMALL,SKY,bold)
		for i in options.size():
			var r := _choice_rect(i)
			var y := r.get_center().y
			var active := i==selected
			strip(r,Color("165acf") if active else Color("0d2865cc"),7,CYAN if active else Color("4675c7"),1)
			strip(Rect2(258,y-12,26,24),CYAN if active else Color("1a438c"),4)
			label(str(i+1),258,y,15,Color("123470") if active else SKY,mono,HORIZONTAL_ALIGNMENT_CENTER,26)
			label(options[i],302,y,BODY,WHITE if active else Color("c9e1ff"),bold if active else ui_font)
			if active: arrow(Vector2(1334,y),CYAN)
		keycap("↑ ↓","이동",1153,862,SKY)
		keycap("Enter","전송",1258,862,SKY)

func _draw_next() -> void:
	# A small movement suggests the direction of travel while the hit target stays still.
	var phase := fmod(next_time,1.9)/1.9
	var pulse := pow(sin(PI*phase),4)
	var ink := Color("062657") if next_hot else CYAN
	var radius := 29.0 if next_hot else 27.0
	if game.settings.motion and not next_hot:
		draw_circle(NEXT,radius+phase*16,Color(CYAN,.46*(1.0-phase)),false,1.4,true)
	draw_circle(NEXT,radius,CYAN if next_hot else Color("1256b69a"),true,-1,true)
	draw_circle(NEXT,radius,CYAN,false,1.6,true)
	var p := NEXT+Vector2(2.0 if next_hot else -1.0+4.0*pulse,0)
	draw_line(p+Vector2(-11,0),p+Vector2(10,0),ink,2.6,true)
	stroke([p+Vector2(2,-9),p+Vector2(11,0),p+Vector2(2,9)],ink,2.6)
