extends "res://view.gd"

signal dismissed

const Catalog := preload("res://catalog.gd")
const Plan := preload("res://floor_plan.gd")
const SCENE := preload("res://art/branch_night.svg")
const BOX := Rect2(190,94,1220,712)
const CLOSE := Rect2(1340,110,44,44)
const OVERVIEW := Rect2(644,110,156,44)
const MAP := Rect2(800,110,156,44)
const ACTION := Rect2(1172,738,204,48)
const DIRECTORY := Rect2(1100,270,140,40)
const RULE := Color("7ebcfa40")
const BLUE := Color("a6c9e7")
const MAP_SCALE := .90
const MAP_ORIGIN := Vector2(243,214)

# This copy of the mission map reads the catalog, never the player's notes.
var stacks := preload("res://stacks.gd").new()
var plan := Plan.new()
var maps := false
var level := 0
var area := -1
var shelf := ""
var hot := ""
var over := Vector2i(-1,-1)
var fade: Tween

func start(controller) -> void:
	super.start(controller)
	add_child(plan)
	plan.start(controller)
	add_child(stacks)
	stacks.start(controller)
	stacks.dismissed.connect(_refresh)
	plan.scale = Vector2.ONE * MAP_SCALE
	plan.position = MAP_ORIGIN - Plan.ORIGIN * MAP_SCALE
	hide()

func open() -> void:
	maps = false
	level = 0
	area = -1
	shelf = ""
	_clear_hover()
	_refresh()
	show()
	if fade: fade.kill()
	modulate.a = 1.0
	if game.settings.motion and not game.testing:
		modulate.a = 0.0
		fade = create_tween()
		fade.tween_property(self,"modulate:a",1.0,.18)

func _floor_button(i: int) -> Rect2:
	return Rect2(1100+95*i,203,86,48)

func _room_button(i: int) -> Rect2:
	return Rect2(1100,333+91*i,276,82)

func _shelf_button(i: int) -> Rect2:
	return Rect2(1100,381+103*i,276,92)

func _code(at: Vector2i) -> String:
	if at.y < 0 or (game.jobs.rotating() and not stacks.has_facets(true)): return ""
	return Catalog.FLOORS[level].rooms[at.x].shelves[at.y]

func _refresh() -> void:
	plan.visible = maps
	if maps:
		plan.lift_hot = hot
		plan.display({"floor":level,"area":area,"shelf":shelf},over.x,_code(over))
	queue_redraw()

func _clear_hover() -> void:
	hot = ""
	over = Vector2i(-1,-1)
	hover(false)

func _target(p: Vector2) -> String:
	if not BOX.has_point(p): return "outside"
	if CLOSE.has_point(p): return "close"
	if OVERVIEW.has_point(p): return "overview"
	if MAP.has_point(p): return "map"
	if ACTION.has_point(p): return "action"
	if not maps: return ""
	for i in Catalog.FLOORS.size():
		if _floor_button(i).has_point(p): return str(i)
	var q := (p-plan.position)/plan.scale
	if level < Catalog.FLOORS.size()-1 and Plan.LIFT_UP.has_point(q-Plan.ORIGIN): return "up"
	if level > 0 and Plan.LIFT_DOWN.has_point(q-Plan.ORIGIN): return "down"
	over = plan.hit(q)
	if area < 0:
		for i in Catalog.FLOORS[level].rooms.size():
			if _room_button(i).has_point(p): over = Vector2i(i,-1)
	else:
		if DIRECTORY.has_point(p): return "back"
		for j in Catalog.FLOORS[level].rooms[area].shelves.size():
			if _shelf_button(j).has_point(p): over = Vector2i(area,j)
	return "room" if over.x >= 0 else ""

func _point(p: Vector2) -> void:
	var prev := hot
	var prev_room := over
	over = Vector2i(-1,-1)
	hot = _target(p)
	hover(hot != "" and BOX.has_point(p))
	if hot != prev or over != prev_room: _refresh()

func _floor(index: int) -> void:
	level = clampi(index,0,Catalog.FLOORS.size()-1)
	maps = true
	area = -1
	shelf = ""

func _activate(target: String) -> void:
	match target:
		"close", "outside":
			dismissed.emit()
			return
		"overview": maps = false
		"map": maps = true
		"action":
			if maps:
				dismissed.emit()
				return
			maps = true
		"up","down":
			var next := level + (1 if target=="up" else -1)
			if next < 0 or next >= Catalog.FLOORS.size(): return
			_floor(next)
		"back": _floor(level)
		"room":
			area = over.x
			shelf = _code(over)
			if game.jobs.rotating() and not Catalog.FLOORS[level].rooms[area].shelves.is_empty():
				stacks.open({"floor":level,"area":area,"stack":shelf},true)
				if not stacks.has_facets(true): area=-1
		_:
			if not target.is_valid_int(): return
			_floor(target.to_int())
	_clear_hover()
	game.audio.play("move")
	_refresh()

func handle(e: InputEvent) -> void:
	if stacks.visible:
		stacks.handle(e)
		return
	if e is InputEventMouseMotion:
		_point(e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_point(e.position)
		_activate(hot)
		if visible: _point(e.position)
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_LEFT: _activate("overview")
			KEY_RIGHT: _activate("map")
			KEY_TAB: _activate("overview" if maps else "map")
			KEY_1, KEY_2, KEY_3, KEY_4:
				if not maps: return
				var slot: int = e.keycode - KEY_1
				var rooms: Array = Catalog.FLOORS[level].rooms
				if area < 0 and slot < rooms.size():
					over = Vector2i(slot,-1)
				elif area >= 0 and slot < rooms[area].shelves.size():
					over = Vector2i(area,slot)
				else: return
				_activate("room")
			KEY_UP, KEY_PAGEUP:
				if maps: _activate("up")
			KEY_DOWN, KEY_PAGEDOWN:
				if maps: _activate("down")
			KEY_BACKSPACE:
				if maps: _activate("back" if area >= 0 else "overview")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _activate("action")

func _draw() -> void:
	draw_rect(FRAME,Color("01091b99"))
	strip(BOX.grow(8),Color("04102a80"),26)
	strip(BOX,Color("0a1b36"),20,Color("427399"))
	mark(Vector2(241,132),.66,MINT)
	label("임무 소개",270,132,20,WHITE,bold)
	draw_line(Vector2(191,170),Vector2(1409,170),RULE)
	draw_line(Vector2(191,718),Vector2(1409,718),RULE)
	for i in 2:
		var box := OVERVIEW if i == 0 else MAP
		var active := maps == (i == 1)
		var focused := hot == ("overview" if i == 0 else "map")
		if focused: strip(box,Color(MINT,.08),9)
		if active: strip(Rect2(box.position.x+18,167,120,3),MINT,1)
		label("도서관 소개" if i == 0 else "층별 구조도",box.position.x,132,18,
			MINT if active else WHITE if focused else BLUE,bold,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)
	var cross := CLOSE.get_center()
	if hot == "close": draw_circle(cross,18,Color(BLUE,.14),true,-1,true)
	for v in [Vector2(7,7),Vector2(7,-7)]:
		draw_line(cross-v,cross+v,WHITE if hot=="close" else BLUE,2,true)
	if maps: _directory()
	else: _introduction()
	keycap("Esc","닫기",225,762,BLUE)
	draw_line(Vector2(328,751),Vector2(328,773),RULE)
	if maps:
		keycap("↑ ↓","층 이동",352,762,BLUE)
		if area == -1:
			keycap("1~4","공간 선택",477,762,BLUE)
		else:
			keycap("Backspace","전체 보기",477,762,BLUE)
			if not Catalog.FLOORS[level].rooms[area].shelves.is_empty():
				keycap("1~3","서가 선택",667,762,BLUE)
		label("미리 보기 중에는 조사 기록이 바뀌지 않습니다.",825,762,SMALL,BLUE)
	else:
		label("메인 콘솔에서 Q를 누르면 답변을 기다리는 문의를 볼 수 있습니다.",352,762,BODY,BLUE)
	var ink := Color("09273c")
	strip(ACTION,WHITE if hot=="action" else MINT,10)
	if maps:
		label("미리 보기 닫기",ACTION.position.x,762,BODY,ink,bold,HORIZONTAL_ALIGNMENT_CENTER,ACTION.size.x)
	else:
		label("층별 구조도 보기",1201,762,BODY,ink,bold)
		arrow(Vector2(1346,762),ink)

func _introduction() -> void:
	var banner := Rect2(224,193,1152,222)
	draw_texture_rect(SCENE,banner,false)
	strip(banner,Color.TRANSPARENT,12,RULE)
	label("미국 캘리포니아   ·   "+game.jobs.days.today.left(4)+"년 "+game.jobs.days.short_date(game.jobs.days.today),257,225,SMALL,MINT,bold)
	label(Catalog.BRANCH,255,266,32,WHITE,bold)
	label("옛 항구의 지도부터 오늘 들어온 새 책까지, 주민들이 찾는 자료를 모아 둔 곳입니다.",257,313,BODY)
	label("1층에는 지역 기록과 신착 도서가, 2층에는 어린이·청소년 도서와 문학 작품이 있습니다.",257,342,BODY)
	label("3층에는 과학·인문·예술 자료실과 조용한 열람실이 있습니다.",257,371,BODY)
	label("TM-0000이 맡은 일",236,459,21,WHITE,bold)
	label("처음 공개된 당신은 이 도서관에서만 시범 운영 중인 AI입니다.",236,496,BODY,BLUE)
	var steps := [
		["이용자 질의","서가와 대출 기록을 살피거나 책을 읽고 찾기·요약·추천을 도와주세요."],
		["사서 의뢰","전산 정보에서 장부를 대조하고 보고서에 근거와 판단을 담으세요."],
		["답변 보내기","내용을 검토하고 전송하세요. 추가 요청을 받으면 근거를 다시 살펴보세요."]
	]
	if game.jobs.days.guided and not game.jobs.lab.authorized:
		if game.jobs.days.stage()<=2:
			steps[0]=["도서 찾기","질문과 층별 안내를 보고 자료실을 찾아 소장 목록을 열어 보세요."]
			steps[1]=["기록 확인","같은 책의 서가 위치와 대출 기록을 각각 채택하세요."]
		else:
			steps[1]=["도서 열람","후보 도서에서 근거가 되는 대목을 찾아 응답을 고르세요."]
	for i in steps.size():
		var y := 547+i*55
		if i < 2: draw_line(Vector2(253,y+16),Vector2(253,y+39),RULE)
		draw_circle(Vector2(253,y),16,Color("163d52"),true,-1,true)
		draw_circle(Vector2(253,y),16,Color(MINT,.38),false,1,true)
		label(str(i+1),237,y-1,BODY,MINT,mono,HORIZONTAL_ALIGNMENT_CENTER,32)
		label(steps[i][0],285,y,BODY,MINT,bold)
		label(steps[i][1],388,y,BODY)
	var example := "A-11"
	var book := Catalog.book(example)
	strip(Rect2(925,443,451,244),Color("112b4b"),14,RULE)
	label("응답 예시",951,472,BODY,WHITE,bold)
	draw_line(Vector2(951,495),Vector2(1350,495),RULE)
	label("이용자",951,521,SMALL,Color("ffd395"),bold)
	label("『%s』을 지금 빌릴 수 있나요?" % book.title,943,549,BODY)
	label("어느 서가로 가면 될까요?",951,574,BODY)
	label("TM-0000",951,615,SMALL,MINT,mono)
	label("지금 %d권을 빌릴 수 있어요." % book.stock,951,641,BODY)
	label("%s에서 찾으실 수 있습니다." % Catalog.location(example),951,665,BODY)

func _directory() -> void:
	var floor_data: Dictionary = Catalog.FLOORS[level]
	for i in Catalog.FLOORS.size():
		var box := _floor_button(i)
		var focused := hot == str(i)
		var active := i == level
		strip(box,Color("184958") if active else Color("112b48"),9,MINT if active or focused else RULE)
		label("%dF" % (i+1),box.position.x,226,21,MINT if active else WHITE if focused else BLUE,mono,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)
	if area == -1:
		label(floor_data.title,1100,292,20,WHITE,bold)
		for i in floor_data.rooms.size():
			var room: Dictionary = floor_data.rooms[i]
			var box := _room_button(i)
			var c: Color = Plan.PALETTE[level][i]
			var focused: bool = over.x == i
			var y := box.position.y
			strip(box,Color(c,.135 if focused else .055),10,c if focused else Color(c,.24))
			draw_circle(Vector2(1120,y+27),4,c,true,-1,true)
			label(room.title,1135,y+27,17,c,bold)
			label(Catalog.topics(room),1117,y+55,SMALL,WHITE)
			arrow(Vector2(1354,y+28),c if focused else BLUE)
	else:
		_room_details(floor_data.rooms[area],Plan.PALETTE[level][area])

func _room_details(room: Dictionary,c: Color) -> void:
	var tint := MINT if hot == "back" else BLUE
	arrow(Vector2(1111,290),tint,false)
	label("%d층 전체 보기" % (level+1),1128,290,BODY,tint)
	label(room.title,1100,343,21,c,bold)
	if room.shelves.is_empty():
		strip(Rect2(1100,381,276,298),Color(c,.055),10,Color(c,.24))
		draw_texture_rect(preload("res://art/library.svg"),Rect2(1168,400,140,75),false)
		label(room.hint,1100,506,BODY,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,276)
		var y := 547
		for sentence in room.lines:
			var line := ""
			for word in sentence.split(" "):
				var next_line: String = line + " " + word if line else str(word)
				if ui_font.get_string_size(next_line,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x > 240:
					label(line,1118,y,BODY,BLUE)
					y += 26
					line = word
				else: line = next_line
			label(line,1118,y,BODY,BLUE)
			y += 36
		return
	for j in room.shelves.size():
		var code: String = room.shelves[j]
		var book := Catalog.book(code)
		var box := _shelf_button(j)
		var y := box.position.y
		var selected := shelf == code
		var focused := _code(over) == code
		var accent := Color("ffdb8f") if selected else c
		strip(box,Color(accent,.14 if selected or focused else .055),10,accent if selected or focused else Color(c,.24))
		label(code,1119,y+28,17,accent,mono)
		label(book.topic,1184,y+28,SMALL,accent,bold)
		label("소장 도서 12종   ·   목록 보기" if game.jobs.rotating() else book.title,1119,y+61,BODY,WHITE,bold)
