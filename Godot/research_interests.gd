extends "res://view.gd"

# Bookmarks are independent of reservations and never spend the daily budget.
const Lab := preload("res://research.gd")
const GOLD := Color("ffcf8b")
const SKY := Color("abcded")
const LINE := Color("325875")
var box := Rect2()
var dismiss := Rect2()
var items := []
var selected := 0
var hot := -1

func start(controller) -> void:
	super.start(controller)
	hide()

func open(key := "") -> void:
	var lab=game.jobs.lab
	items=Lab.TREE.duplicate()
	if lab.sql_visible(): items.append_array(Lab.SQL)
	elif lab.day==0 and (lab.authorized or key=="sql" or "sql" in lab.interests): items.append("sql")
	if lab.offered or lab.day>0: items.append_array(Lab.PROFILE)
	var height := 231+53*((items.size()+1)/2)
	box=Rect2(404,(900-height)/2,792,height)
	dismiss=Rect2(1116,box.position.y+26,48,48)
	if key=="" and not lab.interests.is_empty(): key=lab.interests.front()
	selected=maxi(0,items.find(key))
	hot=-1
	show()
	game.audio.play("open")
	queue_redraw()

func close() -> void:
	hide()
	hover(false)
	game.page.queue_redraw()
	if game.room=="core":
		game.page.daily.queue_redraw()
		game.page.research.queue_redraw()
	if game.room=="library": game.page.stacks.queue_redraw()
	game.audio.play("move")

func _row(i: int) -> Rect2:
	return Rect2(443+i%2*364,box.position.y+137+i/2*53,350,45)

func _hit(p: Vector2) -> int:
	if dismiss.has_point(p) or not box.has_point(p): return -2
	for i in items.size():
		if _row(i).has_point(p): return i
	return -1

func _toggle() -> void:
	var lab=game.jobs.lab
	if not lab.bookmarkable(items[selected]): return
	var book := ""
	if game.room=="library" and not game.jobs.is_reading(): book=game.jobs.current().target
	lab.bookmark(items[selected],book)
	game.save()
	game.audio.play("receive")

func handle(e: InputEvent) -> void:
	if e is InputEventMouse:
		hot=_hit(e.position)
		hover(hot==-2 or (hot>=0 and game.jobs.lab.bookmarkable(items[hot])))
		if hot>=0: selected=hot
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_RIGHT or hot==-2: close()
			elif e.button_index==MOUSE_BUTTON_LEFT and hot>=0 and not e.double_click: _toggle()
	elif e is InputEventKey and e.pressed:
		hot=-1
		match e.keycode:
			KEY_ESCAPE,KEY_R: close()
			KEY_LEFT: selected=posmod(selected-1,items.size())
			KEY_RIGHT,KEY_TAB: selected=posmod(selected+1,items.size())
			KEY_UP: selected=posmod(selected-2,items.size())
			KEY_DOWN: selected=posmod(selected+2,items.size())
			KEY_B,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _toggle()
	queue_redraw()

func _draw() -> void:
	var lab=game.jobs.lab
	draw_rect(FRAME,Color("020716c9"))
	var y := box.position.y
	strip(box,Color("0a1d36"),18,Color("46769c"))
	bookmark_icon(Vector2(457,y+55),GOLD,true)
	label("관심 연구",482,y+54,25,WHITE,bold)
	label("야간 연구" if game.jobs.exhausted() else "폐관 후 연구 가능",637,y+55,16,GOLD,bold)
	label("항목을 누르면 책갈피를 등록하거나 해제합니다. 예산과 연구 예약은 그대로 유지됩니다.",444,y+100,16,SKY)
	for v in [Vector2(7,7),Vector2(7,-7)]:
		draw_line(dismiss.get_center()-v,dismiss.get_center()+v,WHITE if hot==-2 else SKY,2,true)
	for i in items.size():
		var key: String=items[i]
		var row := _row(i)
		var p := row.position+Vector2(24,22)
		var marked: bool=key in lab.interests
		var active: bool=key in lab.owned or key==lab.profile
		var tint := GOLD if marked else MINT if active else SKY
		strip(row,Color("163550") if i==selected else Color("0f2943"),8,tint if i==selected else LINE)
		if active: stroke([p+Vector2(-6,0),p+Vector2(-1,5),p+Vector2(7,-5)],MINT)
		elif lab.bookmarkable(key): bookmark_icon(p,tint,marked)
		label(Lab.NAMES[key],p.x+23,p.y,16,WHITE,bold)
		var hint := "적용 중" if active else "예약 중" if key in lab.plan else "선택 종료" if not lab.bookmarkable(key) else "TIAMAT" if key in Lab.PROFILE else "%d P" % (Lab.COST[key]/10)
		label(hint,p.x+211,p.y,15,tint,bold,HORIZONTAL_ALIGNMENT_RIGHT,95)
	var key: String=items[selected]
	var tip := "관심 해제" if key in lab.interests else "관심 등록"
	if not lab.bookmarkable(key): tip="이미 선택한 연구입니다."
	elif lab.gate(key)!="": tip+="  ·  "+lab.gate(key)
	elif key=="sql" and not lab.sql_open(): tip+="  ·  사서 의뢰 두 건에 근거를 제출하면 연구가 열립니다."
	elif not lab.missing(key,lab.plan).is_empty(): tip+="  ·  선행 연구   "+", ".join(lab.missing(key,lab.plan).map(func(k): return Lab.NAMES[k]))
	keycap("Enter",tip,444,box.end.y-60,SKY)
	keycap("Esc","닫기",1062,box.end.y-60,SKY)
	if game.room!="core": label("임무 응답 시간은 계속 흐릅니다.",445,box.end.y-27,14,GOLD)
	else: label("다음 날 개관할 때 예약한 연구가 적용됩니다.",445,box.end.y-27,14,SKY)
