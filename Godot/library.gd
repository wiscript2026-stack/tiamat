extends "res://book_view.gd"

const Plan := preload("res://floor_plan.gd")
const Reply := preload("res://reply.gd")
const HOME := Rect2(1372,23,168,48)
const UP := Rect2(184,753,50,50)
const DOWN := Rect2(184,815,50,50)
const BACK := Rect2(1056,260,64,48)
const PLACE := Rect2(1056,465,484,104)
const LOAN := Rect2(1056,584,484,104)
const REVIEW := Rect2(1376,774,164,70)
const SEARCH := Rect2(809,23,182,48)
const ACTIONS := {"search":SEARCH,"home":HOME,"up":UP,"down":DOWN,"back":BACK,"place":PLACE,"loan":LOAN,"review":REVIEW}

var tools := preload("res://workbench.gd").new()
var stacks := preload("res://stacks.gd").new()
var plan := Plan.new()
var reply := Reply.new()
var data: Dictionary
var task: Dictionary
var hot := ""
var pointed := Vector2i(-1,-1)
var keyboard := false

func start(controller) -> void:
	super.start(controller)
	task = game.jobs.current()
	data = game.jobs.note()
	add_child(plan)
	plan.start(controller)
	add_child(tools)
	tools.start(controller)
	add_child(reply)
	reply.start(controller)
	add_child(stacks)
	stacks.start(controller)
	stacks.selected.connect(_inspect)
	stacks.dismissed.connect(_refresh)
	if data.shelf!="": game.jobs.lab.visit(data,data.shelf)
	_refresh()
	if data.get("browse",{}).get("open",false): stacks.open(data.browse)

func _browse(index: int) -> void:
	if index<0 and not _enabled("search"): return
	var code: String = _area().shelves[index] if index>=0 else ""
	data.browse={"floor":data.floor,"area":data.area if index>=0 else -1,"stack":code}
	stacks.open(data.browse)

func _inspect(id: String) -> void:
	game.jobs.lab.visit(data,id)
	for f in Catalog.FLOORS.size():
		var rooms: Array=Catalog.FLOORS[f].rooms
		for j in rooms.size():
			if Catalog.stack(id) in rooms[j].shelves:
				data.floor=f
				data.area=j
				data.shelf=id
				if data.has("browse") and stacks.state==data.browse and id in stacks.results: data.browse.selected=id
				_refresh()
				game.audio.play("receive")
				game.save()
				return

func _area() -> Dictionary:
	if data.area<0: return {}
	return Catalog.FLOORS[data.floor].rooms[data.area]

func _rows() -> int:
	if data.area<0: return 4
	if data.shelf!="": return 0
	return _area().shelves.size()

func _row_box(i: int) -> Rect2:
	if data.area<0: return Rect2(1056,320+95*i,484,82)
	return Rect2(1056,320+126*i,484,114)

func _enabled(key: String) -> bool:
	if key=="search": return "index" in data.skills
	if task.has("kind"):
		match key:
			"place": return not Texts.pages_for(task,data.shelf).is_empty()
			"loan": return task.kind==4 and _enabled("place")
			"review": return true
	match key:
		"home": return true
		"up": return data.floor<Catalog.FLOORS.size()-1
		"down": return data.floor>0
		"back": return data.area>=0
		"place","loan": return data.shelf!=""
		"review": return data.place!="" or data.loan!=""
	return false

func _hovered(point: Vector2) -> String:
	if not game.PRACTICE and SEARCH.has_point(point) and not _enabled("search"): return "interest"
	if "slots" in data.skills and not task.has("kind"):
		if Rect2(1048,787,308,36).has_point(point): return "locate"
		if Rect2(1048,824,308,36).has_point(point): return "status"
	pointed = plan.hit(point)
	if pointed.x>=0: return "map"
	if Plan.LIFT_UP.has_point(point-Plan.ORIGIN) and _enabled("up"): return "up"
	if Plan.LIFT_DOWN.has_point(point-Plan.ORIGIN) and _enabled("down"): return "down"
	for key in ACTIONS:
		if _enabled(key) and ACTIONS[key].has_point(point): return key
	for i in _rows():
		if _row_box(i).has_point(point): return str(i)
	return ""

func _highlight() -> void:
	var area := -1
	var code := ""
	if hot=="map":
		area = pointed.x
		if pointed.y>=0: code = Catalog.FLOORS[data.floor].rooms[area].shelves[pointed.y]
	elif hot.is_valid_int():
		area = int(hot) if data.area<0 else data.area
		if data.area>=0: code = _area().shelves[int(hot)]
	plan.lift_hot = hot
	plan.display(data,area,code)
	hover(not keyboard and hot!="")
	queue_redraw()

func _refresh() -> void:
	hot = ""
	if keyboard:
		hot = "0" if _rows()>0 else "place" if data.shelf!="" else "back"
	_highlight()

func resume_inspection() -> void:
	_refresh()

func back() -> void:
	if tools.close(): return
	if stacks.visible:
		stacks.close()
		return
	if reply.visible:
		reply.back()
		return
	if data.shelf!="":
		var id: String=data.shelf
		data.shelf=""
		if data.get("browse",{}).get("selected","")==id:
			stacks.open(data.browse)
			return
	elif data.area>=0: data.area = -1
	elif task.has("kind"):
		game.go("reading")
		return
	else:
		game.return_to_queue()
		return
	_refresh()
	game.audio.play("move")
	game.save()

func _select(area: int, index: int) -> void:
	data.area = area
	data.shelf = ""
	if index>=0 and game.jobs.rotating():
		_refresh()
		_browse(index)
		return
	if index>=0:
		data.shelf=_area().shelves[index]
		game.jobs.lab.visit(data,data.shelf)
	_refresh()
	game.audio.play("receive" if index>=0 else "move")
	game.save()

func _change_floor(step: int) -> void:
	var level := clampi(data.floor+step,0,Catalog.FLOORS.size()-1)
	if level==data.floor: return
	data.floor = level
	data.area = -1
	data.shelf = ""
	_refresh()
	game.audio.play("move")
	game.save()
	if game.settings.motion and not game.testing:
		plan.modulate.a = .39
		plan.create_tween().tween_property(plan,"modulate:a",1.0,.19)

func _activate(key: String) -> void:
	if key=="interest" or key=="search" and not _enabled("search"):
		if not game.PRACTICE: game.show_interests("index")
	elif key=="map":
		_select(pointed.x,pointed.y)
	elif key in ["locate","status"]:
		tools.jump_lookup("place" if key=="locate" else "loan")
	elif key.is_valid_int() and int(key)<_rows():
		if data.area<0: _select(int(key),-1)
		else: _select(data.area,int(key))
	elif _enabled(key):
		if task.has("kind"):
			match key:
				"place":
					if Texts.shelf(data.page)!=data.shelf: data.page=Texts.pages_for(task,data.shelf)[0]
					game.go("reading")
					return
				"loan":
					if data.shelf not in data.checked: data.checked.append(data.shelf)
					game.audio.play("send")
					game.save()
					queue_redraw()
					return
				"review":
					game.go("reading")
					return
		match key:
			"search": _browse(-1)
			"home": game.return_to_queue()
			"back": back()
			"up","down": _change_floor(1 if key=="up" else -1)
			"place","loan":
				data[key] = "" if data[key]==data.shelf else data.shelf
				game.save()
				game.audio.play("send")
				if keyboard:
					if data.place=="": hot = "place"
					elif data.loan=="": hot = "loan"
					else: hot = "review"
				_highlight()
			"review":
				hot = ""
				_highlight()
				reply.open()

func _tab(step: int) -> void:
	var options: Array[String] = []
	for i in _rows(): options.append(str(i))
	for key in ["place","loan","review","back","up","down","search","home"]:
		if _enabled(key): options.append(key)
	var index := options.find(hot)
	hot = options[posmod(index+step,options.size())] if index>=0 else options[0]
	_highlight()

func handle(event: InputEvent) -> void:
	if stacks.visible:
		stacks.handle(event)
		return
	if reply.visible:
		reply.handle(event)
		return
	if tools.input_event(event): return
	if event is InputEventMouseMotion:
		keyboard = false
		var last := pointed
		var target := _hovered(event.position)
		if hot!=target or pointed!=last:
			hot = target
			_highlight()
	elif event is InputEventMouseButton and event.pressed:
		keyboard = false
		if event.button_index==MOUSE_BUTTON_LEFT:
			hot = _hovered(event.position)
			_activate(hot)
		elif event.button_index==MOUSE_BUTTON_RIGHT: back()
	elif event is InputEventKey and event.pressed:
		keyboard = true
		match event.keycode:
			KEY_UP,KEY_PAGEUP: _change_floor(1)
			KEY_DOWN,KEY_PAGEDOWN: _change_floor(-1)
			KEY_LEFT,KEY_BACKSPACE: back()
			KEY_TAB,KEY_RIGHT: _tab(-1 if event.shift_pressed else 1)
			KEY_1,KEY_2,KEY_3,KEY_4:
				var slot: int = event.keycode-KEY_1
				if data.shelf!="" and slot<2: _activate("place" if slot==0 else "loan")
				elif slot<_rows(): _activate(str(slot))
			KEY_R: _activate("review")
			KEY_SLASH: _activate("search")
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if hot=="": _tab(1)
				else: _activate(hot)

func _draw() -> void:
	draw_rect(FRAME,Color("07172b"))
	for x in range(0,1042,32): draw_line(Vector2(x,92),Vector2(x,723),Color("386a8f28"))
	for y in range(90,724,32): draw_line(Vector2(0,y),Vector2(1042,y),Color("386a8f28"))
	for x in range(32,1030,128):
		for y in range(122,720,128): draw_circle(Vector2(x,y),1.6,Color("46789980"))
	draw_rect(Rect2(1026,92,574,631),Color("081b32"))
	draw_line(Vector2(1026,92),Vector2(1026,723),RULE)
	_header()
	_inspector()
	_controls()

func _header() -> void:
	draw_rect(Rect2(0,0,1600,92),Color("08192e"))
	draw_line(Vector2(0,91),Vector2(1600,91),RULE)
	mark(Vector2(78,47),.82,MINT)
	label("공간 정보",115,46,23,WHITE,bold)
	draw_line(Vector2(245,33),Vector2(245,61),RULE)
	label(Catalog.BRANCH,275,46,19,SKY,bold)
	if _enabled("search"):
		strip(SEARCH,Color("17445a") if hot=="search" else CARD,10,MINT if hot=="search" else RULE)
		draw_circle(Vector2(834,44),7,MINT,false,2,true)
		draw_line(Vector2(839,49),Vector2(845,55),MINT,2,true)
		label("전관 검색",862,46,BODY,MINT,bold)
		label("/",961,46,BODY,SKY,mono)
	else:
		strip(SEARCH,Color("0b1b2e"),10,MINT if hot=="interest" else RULE)
		padlock(SEARCH.get_center(),SKY)
		label("전관 검색",821,46,14,SKY,bold)
		label("다음 문의" if "index" in game.jobs.lab.owned else "관심 해제" if hot=="interest" and "index" in game.jobs.lab.interests else "관심 등록" if hot=="interest" else "관심 연구" if "index" in game.jobs.lab.interests else "연구 필요",923,46,14,MINT if hot=="interest" else SKY,bold)
	draw_circle(Vector2(1196,47),4,MINT,true,-1,true)
	label("TM-0000",1214,46,17,SKY,mono)
	strip(HOME,Color("193b55") if hot=="home" else Color("0c2139"),10,MINT if hot=="home" else RULE)
	arrow(Vector2(1400,47),MINT,false)
	label("연구 트리" if game.PRACTICE else "메인 콘솔",1434,46,BODY,WHITE,bold)

func _inspector() -> void:
	strip(Rect2(1056,114,484,132),Color("102c4c"),13,Color("335d80"))
	strip(Rect2(1080,136,21,15),Color.TRANSPARENT,4,MINT,2)
	stroke([Vector2(1085,151),Vector2(1085,156),Vector2(1091,151)],MINT,1.6)
	label(PATRON_LABEL,1114,145,BODY,MINT,bold)
	if not task.has("kind"):
		label("분류  ·  "+collection.book(task.target).topic,1246,145,SMALL,GOLD,bold)
	label(task.id,1432,144,16,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,84)
	var lines: PackedStringArray = task.question.split("\n")
	for i in lines.size():
		label(lines[i],1081,175+i*24 if lines.size()==3 else 184+i*28,16 if lines.size()==3 else 17,WHITE)
	if data.area<0:
		label("소장 목록",1058,283,20,WHITE,bold)
		label("평면도에서 자료실을 선택하세요.",1190,284,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,346)
		for i in 4: _room_row(i)
	else:
		strip(BACK,Color("143a52") if hot=="back" else Color("0b2137"),9,MINT if hot=="back" else RULE)
		arrow(BACK.get_center(),MINT,false)
		label(_area().title,1136,283,20,WHITE,bold)
		var kind := "도서 정보" if data.shelf!="" else "소장 목록" if _rows()>0 else "시설 정보"
		label(kind,1390,284,BODY,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,146)
		if data.shelf!="": _detail()
		elif _rows()==0: _facility()
		else:
			for i in _rows(): _book_row(i)

func _room_row(i: int) -> void:
	var box := _row_box(i)
	var area: Dictionary = Catalog.FLOORS[data.floor].rooms[i]
	var c: Color = Plan.PALETTE[data.floor][i]
	var focused := hot==str(i) or (hot=="map" and pointed.x==i)
	strip(box,Color(c,.14) if focused else CARD,11,c if focused else RULE)
	var y := box.get_center().y
	strip(Rect2(1074,y-21,44,42),Color(c,.11),9)
	label("0%d" % (i+1),1074,y,18,c,mono,HORIZONTAL_ALIGNMENT_CENTER,44)
	label(area.title,1136,y-12,17,WHITE,bold)
	label(Catalog.topics(area),1136,y+13,SMALL,SKY)
	var count: String = "%d종" % (area.shelves.size()*(12 if game.jobs.rotating() else 1)) if not area.shelves.is_empty() else "시설"
	label(count,1435,y,SMALL,c,bold,HORIZONTAL_ALIGNMENT_CENTER,45)
	arrow(Vector2(1510,y),c)

func _facility() -> void:
	var area := _area()
	var c: Color = Plan.PALETTE[data.floor][data.area]
	strip(Rect2(1056,323,484,365),CARD,13,RULE)
	draw_texture_rect(preload("res://art/library.svg"),Rect2(1222,365,152,82),false)
	label(area.hint,1056,490,19,c,bold,HORIZONTAL_ALIGNMENT_CENTER,484)
	for i in 2: label(area.lines[i],1056,541+i*30,BODY,WHITE,ui_font,HORIZONTAL_ALIGNMENT_CENTER,484)
	label("이곳에는 도서 서가가 없습니다.",1056,638,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,484)

func _status_color(code: String) -> Color:
	match collection.status(code):
		"대출 중": return GOLD
		"관내 열람": return Color("bfb2ff")
	return MINT

func _book_row(i: int) -> void:
	var box := _row_box(i)
	var code: String = _area().shelves[i]
	var book := collection.book(code)
	var focused := hot==str(i) or (hot=="map" and pointed==Vector2i(data.area,i))
	strip(box,Color("164160") if focused else CARD,11,MINT if focused else RULE)
	var y := box.get_center().y
	_cover(Vector2(1077,y-37),code,1.0)
	if game.jobs.rotating():
		label(book.topic,1157,y-19,18,WHITE,bold)
		label("소장 도서  %d종" % collection.shelves[code].size(),1157,y+18,SMALL,SKY)
		label(code,1390,y-19,16,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,94)
		label("목록 보기",1390,y+18,15,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,94)
		arrow(Vector2(1510,y),MINT if focused else SKY)
		return
	label(book.title,1157,y-21,18,WHITE,bold)
	label("%s  ·  %s" % [book.topic,book.author],1157,y+17,SMALL,SKY)
	label(code,1390,y-20,16,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,94)
	var c := _status_color(code)
	label(collection.status(code),1390,y+17,15,c,bold,HORIZONTAL_ALIGNMENT_RIGHT,94)
	arrow(Vector2(1510,y),MINT if focused else SKY)

func _detail() -> void:
	var b := collection.book(data.shelf)
	_cover(Vector2(1063,331),data.shelf,1.4)
	label(b.title,1166,347,22,WHITE,bold)
	label("%s  ·  %d년" % [b.author,b.year],1166,385,BODY,SKY)
	label("%s   /   %s" % [b.topic,Catalog.stack(data.shelf)],1166,418,BODY,MINT)
	if game.jobs.rotating(): label(b.intro,1166,445,SMALL,SKY)
	if task.has("kind"):
		for key in ["place","loan"]:
			var box: Rect2 = ACTIONS[key]
			var c := MINT if _enabled(key) else SKY
			strip(box,Color("143c4a") if hot==key else CARD,11,c if hot==key else RULE)
			var y := box.get_center().y
			if key=="place":
				label(Catalog.location(data.shelf),1081,y-19,BODY,WHITE,bold)
				label("본문 열기" if _enabled(key) else "이 문의에 제공된 발췌본이 없습니다.",1081,y+19,BODY,c)
				if _enabled(key): arrow(Vector2(1507,y),c)
			else:
				label(collection.circulation(data.shelf),1081,y-19,BODY,WHITE,bold)
				if _enabled(key): label("대출 기록 확인됨" if data.shelf in data.checked else "대출 기록 확인",1081,y+19,BODY,c)
				else: label("총 %d권" % b.total,1081,y+19,BODY,c)
		return
	_evidence("place","서가 위치",Catalog.location(data.shelf),WHITE)
	var stock := "%s   ·   총 %d권" % [collection.circulation(data.shelf),b.total]
	_evidence("loan","대출 현황",stock,_status_color(data.shelf))

func _evidence(key: String, title_text: String, value: String, tint: Color) -> void:
	var box: Rect2 = ACTIONS[key]
	var taken: bool = data[key]==data.shelf
	var accent := MINT if taken or hot==key else SKY
	strip(box,Color("143c4a") if taken else CARD,11,accent if hot==key or taken else RULE)
	label(title_text,1079,box.position.y+32,SMALL,SKY,bold)
	label(value,1079,box.position.y+69,BODY,tint,bold)
	var action := "채택 취소" if taken else "교체" if data[key]!="" else "채택"
	var y := box.get_center().y
	strip(Rect2(1423,y-22,97,44),Color(accent,.1) if taken else WHITE if hot==key else MINT,9,accent if taken else Color.TRANSPARENT)
	label(action,1423,y,15,MINT if taken else INK,bold,HORIZONTAL_ALIGNMENT_CENTER,97)

func _controls() -> void:
	draw_rect(Rect2(0,723,1600,177),Color("0a2038"))
	draw_line(Vector2(0,723),Vector2(1600,723),Color("396285"),1.4)
	for i in 3:
		var p := Vector2(78,793+17*i)
		var surface := PackedVector2Array([p-Vector2(24,0),p-Vector2(0,12),p+Vector2(24,0),p+Vector2(0,12)])
		draw_colored_polygon(surface,MINT if 2-i==data.floor else Color("214464"))
		surface.append(surface[0])
		draw_polyline(surface,MINT if 2-i==data.floor else Color("7194b3"),1.3,true)
	label("%dF" % (data.floor+1),116,811,35,WHITE,mono)
	for key in ["up","down"]:
		var box: Rect2 = ACTIONS[key]
		var c := MINT if _enabled(key) else Color("486781")
		strip(box,Color("15516a") if hot==key else CARD,10,c if hot==key else RULE)
		var delta := -4 if key=="up" else 4
		var p := box.get_center()
		stroke([p+Vector2(-8,-delta),p+Vector2(0,delta),p+Vector2(8,-delta)],c,2.1)
	var level: Dictionary = Catalog.FLOORS[data.floor]
	label(level.title,270,773,21,WHITE,bold)
	label(level.info,270,812,BODY,SKY)
	keycap("Esc","연구 트리" if game.PRACTICE else "이전",270,854,SKY)
	keycap("1-4","항목 선택",390,854,SKY)
	keycap("R","도서 열람" if task.has("kind") else "답변 검토",569,854,SKY)
	draw_line(Vector2(1026,754),Vector2(1026,870),RULE)
	if task.has("kind"):
		label("답변 초안  %d / 2" % Rules.count(data),1058,783,BODY,MINT,bold)
		label("도서 열람에서 이어서 작성하세요.",1058,829,BODY,SKY)
		strip(REVIEW,WHITE if hot=="review" else MINT,12)
		label("도서 열람",1401,809,17,INK,bold)
		arrow(Vector2(1512,809),INK)
		return
	var count := int(data.place!="")+int(data.loan!="")
	label("채택한 정보",1058,764,BODY,WHITE,bold)
	label("%d / 2" % count,1160,764,15,MINT,mono)
	for key in ["place","loan"]:
		var y := 805 if key=="place" else 842
		if "slots" in data.skills:
			var on := hot==("locate" if key=="place" else "status")
			strip(Rect2(1048,y-16,308,32),Color("153751") if on else CARD,6,MINT if on else RULE)
			arrow(Vector2(1338,y),MINT,false)
		var text := "미채택"
		if key=="loan" and "slots" in data.skills and "언제" in task.question: text="반납 예정일 확인 필요"
		if data[key]!="":
			text = Catalog.location(data[key]) if key=="place" else collection.circulation(data[key])
		label("위치" if key=="place" else "대출",1058,y,SMALL,SKY,bold)
		label(text,1112,y,15,WHITE if data[key]!="" else Color("92a8bc"))
	var ready_to_send := _enabled("review")
	strip(REVIEW,WHITE if hot=="review" else MINT if ready_to_send else Color("193650"),12)
	var text_color := INK if ready_to_send else Color("89a4bc")
	label("답변 검토",1401,809,17,text_color,bold)
	arrow(Vector2(1512,809),text_color)
