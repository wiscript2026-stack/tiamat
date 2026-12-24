extends "res://view.gd"

# The main console owns this overlay. Reading the brief or the queue is
# independent of completing a request.
enum Stage { CLOSED, BAR, INTRO, QUEUE }
const NONE := -1
const START := 4
const PREV := 5
const NEXT := 6
const ACCEPT := 7
const LIBRARY := preload("res://art/library.svg")
const FLAG := Vector2(1476,787)
const RADIUS := 34.3
const BAR := Rect2(1064,753,446,68)
const QUEUE_BUTTON := Rect2(1072,761,192,52)
const INTRO_BUTTON := Rect2(1278,761,152,52)
const CARD := Rect2(1034,323,476,408)
const CLOSE := Rect2(1458,336,40,40)
const START_BUTTON := Rect2(1404,632,82,88)
const PREV_BUTTON := Rect2(1322,336,40,40)
const NEXT_BUTTON := Rect2(1399,336,40,40)
const ACCEPT_BUTTON := Rect2(1172,618,200,50)
const ICE := Color("b8ebff")
const HINT := Color("99bbda")
const RULE := Color("76c6fe45")
const GOLD := Color("ffd395")
var pending: Array[Dictionary] = []
var task_index := 0

var panel := Stage.CLOSED
var hot := NONE
var choice := Stage.INTRO
var keyboard := false
var reveal := 0.0
var lift := 0.0
var briefing := preload("res://briefing.gd").new()

func start(controller) -> void:
	super.start(controller)
	refresh_queue()
	add_child(briefing)
	briefing.start(controller)
	briefing.dismissed.connect(back)

func refresh_queue() -> void:
	pending=game.jobs.pending()
	task_index=maxi(0,pending.find(game.jobs.current()))
	hot=NONE
	queue_redraw()

func show_queue() -> void:
	_set_panel(Stage.QUEUE)

func _turn(step: int) -> void:
	task_index = posmod(task_index+step,pending.size())
	game.audio.play("move")
	queue_redraw()

func _start_task() -> void:
	if pending.is_empty():
		if game.jobs.can_accept():
			game.jobs.accept()
			pending = game.jobs.pending()
			task_index = 0
			game.save()
			game.audio.play("receive")
			queue_redraw()
		return
	game.jobs.begin(pending[task_index])
	game.go("staff" if game.jobs.is_staff() else "reading" if game.jobs.is_reading() else "library")

func _set_panel(next: Stage) -> void:
	if panel == next: return
	panel = next
	if panel == Stage.INTRO:
		briefing.open()
	else:
		briefing.hide()
	if panel == Stage.CLOSED: choice = Stage.INTRO
	elif panel != Stage.BAR: choice = panel
	if not game.settings.motion:
		reveal = 0.0 if panel == Stage.CLOSED else 1.0
	lift = 0.0 if game.settings.motion else 1.0
	game.audio.play("send" if panel > Stage.BAR else "move")
	queue_redraw()

func back() -> bool:
	if panel==Stage.INTRO and briefing.stacks.visible:
		briefing.stacks.close()
		return true
	if panel == Stage.CLOSED: return false
	_set_panel(Stage.BAR if panel > Stage.BAR else Stage.CLOSED)
	hot = NONE
	hover(false)
	return true

func _target(p: Vector2) -> int:
	if p.distance_to(FLAG) <= RADIUS: return Stage.BAR
	if panel != Stage.CLOSED:
		if INTRO_BUTTON.has_point(p): return Stage.INTRO
		if QUEUE_BUTTON.has_point(p): return Stage.QUEUE
		if panel == Stage.QUEUE:
			if CLOSE.has_point(p): return Stage.CLOSED
			if not pending.is_empty() and START_BUTTON.has_point(p): return START
			if pending.size()>1:
				if PREV_BUTTON.has_point(p): return PREV
				if NEXT_BUTTON.has_point(p): return NEXT
			if game.jobs.can_accept() and ACCEPT_BUTTON.has_point(p): return ACCEPT
	return NONE

func _pointer(p: Vector2) -> void:
	keyboard = false
	hot = _target(p)
	hover(hot != NONE)
	queue_redraw()

func handle(e: InputEvent) -> void:
	if panel == Stage.INTRO:
		briefing.handle(e)
		return
	if e is InputEventMouseMotion:
		_pointer(e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_pointer(e.position)
		match hot:
			START, ACCEPT:
				_start_task()
				return
			PREV: _turn(-1)
			NEXT: _turn(1)
			Stage.BAR: _set_panel(Stage.BAR if panel == Stage.CLOSED else Stage.CLOSED)
			Stage.INTRO:
				hot = NONE
				_set_panel(Stage.INTRO)
				return
			Stage.QUEUE: _set_panel(Stage.BAR if panel == Stage.QUEUE else Stage.QUEUE)
			Stage.CLOSED: back()
			NONE:
				if not BAR.has_point(e.position) and not (panel > Stage.BAR and CARD.has_point(e.position)):
					_set_panel(Stage.CLOSED)
		_pointer(e.position)
	elif e is InputEventKey and e.pressed:
		hot = NONE
		keyboard = true
		hover(false)
		match e.keycode:
			KEY_Q: _set_panel(Stage.BAR if panel == Stage.QUEUE else Stage.QUEUE)
			KEY_UP, KEY_DOWN:
				if panel == Stage.QUEUE and pending.size()>1: _turn(1 if e.keycode==KEY_DOWN else -1)
			KEY_LEFT, KEY_RIGHT, KEY_TAB:
				if panel == Stage.CLOSED: _set_panel(Stage.BAR)
				if e.keycode == KEY_TAB:
					choice = Stage.QUEUE if choice == Stage.INTRO else Stage.INTRO
				else:
					choice = Stage.QUEUE if e.keycode == KEY_LEFT else Stage.INTRO
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if panel == Stage.QUEUE and choice == Stage.QUEUE and (not pending.is_empty() or game.jobs.can_accept()):
					_start_task()
					return
				if panel == Stage.CLOSED or panel == choice: _set_panel(Stage.BAR)
				else: _set_panel(choice)
		queue_redraw()

func _process(delta: float) -> void:
	if not game.settings.motion: return
	if panel not in [Stage.CLOSED,Stage.QUEUE] and reveal == 1.0 and lift == 1.0: return
	elapsed += delta
	reveal = move_toward(reveal,0.0 if panel == Stage.CLOSED else 1.0,delta*4.8)
	lift = move_toward(lift,1.0,delta*6.5)
	queue_redraw()

func _draw() -> void:
	if panel == Stage.INTRO: return
	var caption := "타이틀"
	if panel == Stage.BAR: caption = "임무 패널 닫기"
	elif panel > Stage.BAR: caption = "뒤로"
	keycap("Esc",caption,72,834,Color("82a6cb"))
	if reveal > 0: _bar()
	if panel == Stage.QUEUE: _card()
	_flag()

func _flag() -> void:
	var active := panel != Stage.CLOSED
	var c := MINT if hot == Stage.BAR or active else ICE
	draw_circle(FLAG,RADIUS+5,Color(c,.08 if hot == Stage.BAR else .035),true,-1,true)
	draw_circle(FLAG,RADIUS,Color("164361") if active else Color("153e73cb"),true,-1,true)
	draw_circle(FLAG,RADIUS,Color(c,.95 if active or hot == Stage.BAR else .68),false,1.5,true)
	var pole := FLAG+Vector2(-9,-12)
	var fabric := [pole+Vector2(0,1),pole+Vector2(9,-1),pole+Vector2(20,2),pole+Vector2(20,15),pole+Vector2(9,12),pole+Vector2(0,14)]
	draw_colored_polygon(PackedVector2Array(fabric),Color(c,.15))
	stroke(fabric,c,2.1)
	draw_line(pole-Vector2(0,1),pole+Vector2(0,26),c,2.3,true)
	if not active and (not pending.is_empty() or game.jobs.can_accept()):
		var dot := FLAG+Vector2(24,-24)
		draw_circle(dot,8+sin(elapsed*3)*1.5,Color(GOLD,.15),true,-1,true)
		draw_circle(dot,5.7,Color("102449"),true,-1,true)
		draw_circle(dot,4.1,GOLD,true,-1,true)
	if not active and hot == Stage.BAR and reveal == 0:
		strip(Rect2(1367,770,61,34),Color("0a2146de"),8,RULE)
		label("임무",1367,787,BODY,ICE,bold,HORIZONTAL_ALIGNMENT_CENTER,61)

func _paper(p: Vector2, c: Color) -> void:
	stroke([p+Vector2(8,-4),p+Vector2(8,10),p+Vector2(-8,10),p+Vector2(-8,-10),p+Vector2(2,-10),p+Vector2(8,-4),p+Vector2(2,-4),p+Vector2(2,-10)],c,1.6)
	for y in [0,4]:
		draw_line(p+Vector2(-4,y),p+Vector2(4,y),c,1.5,true)

func _bar() -> void:
	# Reveal the rail from its fixed right edge without distorting the icons.
	var t := 1.0-pow(1.0-reveal,3)
	var rail := BAR
	rail.position.x = lerpf(FLAG.x-RADIUS,BAR.position.x,t)
	rail.size.x = BAR.end.x-rail.position.x
	strip(rail,Color("102c56bc"),34,Color("72cfff80"))
	if t < .89: return
	var a := smoothstep(.89,1.0,t)
	draw_line(Vector2(1271,772),Vector2(1271,802),Color(ICE,.26*a),1,true)
	for item in [Stage.QUEUE, Stage.INTRO]:
		var box := QUEUE_BUTTON if item == Stage.QUEUE else INTRO_BUTTON
		var focused: bool = hot == item or (keyboard and choice == item)
		var chosen: bool = panel == item
		if chosen or focused:
			strip(box,Color(MINT,(.16 if chosen else .08)*a),26,Color(MINT,(.78 if focused else .34)*a))
		var c := Color(MINT if focused or chosen else ICE,a)
		var center := box.position+Vector2(30,26)
		draw_circle(center,19,Color(c,.07*a),true,-1,true)
		draw_circle(center,19,Color(c,.51*a),false,1.1,true)
		if item == Stage.QUEUE:
			label("Q",center.x-18,center.y-1,21,c,mono,HORIZONTAL_ALIGNMENT_CENTER,36)
			label("대기 임무",1132,787,BODY,Color(WHITE,a))
			label("%d건" % pending.size(),1209,787,BODY,Color(GOLD,a),bold)
		else:
			_paper(center,c)
			label("임무 소개",1338,787,BODY,Color(WHITE,a))

func _card() -> void:
	draw_set_transform(CARD.position+Vector2(0,10*(1.0-lift)*(1.0-lift)))
	var rect := Rect2(Vector2.ZERO,CARD.size)
	strip(rect.grow(5),Color("03102652"),23)
	strip(rect,Color("0a1a39f2"),18,Color("75c5fb87"))
	var cross := CLOSE.get_center()-CARD.position
	if hot == Stage.CLOSED: draw_circle(cross,16,Color(ICE,.13),true,-1,true)
	for v in [Vector2(6,6),Vector2(6,-6)]:
		draw_line(cross-v,cross+v,WHITE if hot == Stage.CLOSED else HINT,1.8,true)
	_queue()
	draw_set_transform(Vector2.ZERO)

func _queue() -> void:
	label("Q",28,33,21,MINT,mono)
	label("대기 임무  %d건" % pending.size(),54,34,BODY,MINT,bold)
	if pending.is_empty():
		var available: bool = game.jobs.can_accept()
		var next_set: bool = game.jobs.more
		var message := "다음 이용자의 문의를 기다리고 있습니다."
		if available:
			message = "책 내용을 묻는 새 문의가 도착했습니다." if next_set else "새로운 문의가 도착했습니다."
		draw_texture_rect(LIBRARY,Rect2(156,109 if available else 143,164,88),false)
		label(message,0,241 if available else 275,BODY,HINT,ui_font,HORIZONTAL_ALIGNMENT_CENTER,CARD.size.x)
		if available:
			strip(Rect2(138,295,200,50),WHITE if hot==ACCEPT else MINT,10)
			label("열람 문의 3건 받기" if next_set else "다음 문의 2건 받기",138,320,BODY,Color("08243c"),bold,HORIZONTAL_ALIGNMENT_CENTER,200)
		return
	if pending.size()>1:
		for id in [PREV,NEXT]:
			var center := (PREV_BUTTON if id==PREV else NEXT_BUTTON).get_center()-CARD.position
			draw_circle(center,16,Color(ICE,.17 if hot==id else .07),true,-1,true)
			arrow(center,MINT if hot==id else ICE,id==NEXT)
		label("%d/%d" % [task_index+1,pending.size()],324,33,SMALL,ICE,mono,HORIZONTAL_ALIGNMENT_CENTER,46)
	var task := pending[task_index]
	var started: bool = game.jobs.notes.has(task.id)
	label(task.id,28,83,BODY,ICE,mono)
	draw_circle(Vector2(105,83),3.5,GOLD,true,-1,true)
	label("조사 중" if started else "답변 대기",117,83,SMALL,GOLD,bold)
	label(task.subject,28,121,22,WHITE,bold)
	strip(Rect2(26,155,424,129),Color("173358af"),11,RULE)
	label(task.get("role",PATRON_LABEL),46,181,SMALL,MINT if task.has("staff") else ICE,bold)
	var lines: PackedStringArray = task.question.split("\n")
	for i in lines.size():
		var px := 16 if lines.size()==3 else 17
		while px>12 and ui_font.get_string_size(lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>390: px-=1
		label(lines[i],46,206+25*i if lines.size()==3 else 218+28*i,px,WHITE)
	label("전산 정보  ·  사서 의뢰" if task.has("staff") else "도서 열람  ·  시범 운영" if task.has("kind") else "확인할 자료",28,321,SMALL,MINT,bold)
	var hints: PackedStringArray = task.get("hint","층별 소장 목록에서 책의 위치와\n대출 현황을 확인하세요.").split("\n")
	if not task.has("kind") and not task.has("staff"):
		var clue: String=game.jobs.lookup_clue(task)
		hints=PackedStringArray([clue if clue!="" else "질문을 읽고 자료실을 찾으세요.","서가 위치와 대출 기록을 확인하세요."])
	elif task.has("kind") and task.has("signature"):
		hints=PackedStringArray(["두 권의 용도와 대출 기록을 확인하세요." if task.kind==4 else "질문에 나온 두 대목을 확인하세요.","확인한 내용만 먼저 보낼 수 있어요."])
	if not started:
		var day: int=game.jobs.days.stage()
		if day==3 and task.get("kind")==2:
			hints=PackedStringArray(["후보 도서에서 두 장면을 찾아보세요.","대목마다 응답 후보를 하나씩 고르세요."])
		elif day==3 and task.get("kind")==3:
			hints=PackedStringArray(["목적과 어려움을 한 문장씩 고르세요.","결말이 담긴 대목은 빼 주세요."])
		elif day==4 and task.get("kind")==4:
			hints=PackedStringArray(["용도별로 다른 책을 한 권씩 고르세요.","각 책 아래에서 대출 기록을 확인하세요."])
		elif day==5 and task.has("staff"):
			hints=PackedStringArray(["대출 가능한 사본을 고정하세요.","같은 바코드의 마지막 스캔을 찾으세요."])
	for j in hints.size(): label(hints[j],28,350+26*j,BODY)
	var p := Vector2(411,340)
	var focused := hot==START or (keyboard and choice==Stage.QUEUE)
	var accent := WHITE if focused else MINT
	draw_circle(p,33+sin(elapsed*3)*2,Color(accent,.14 if focused else .07),true,-1,true)
	draw_circle(p,26,accent,true,-1,true)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-6,-10),p+Vector2(11,0),p+Vector2(-6,10)]),Color("08243c"))
	label("이어하기" if started else "임무 시작",368,384,SMALL,accent,bold,HORIZONTAL_ALIGNMENT_CENTER,86)
