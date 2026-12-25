extends "res://view.gd"

const Cases := preload("res://solbit_cases.gd")
const Days := preload("res://operating_days.gd")
const Lab := preload("res://research.gd")
const SKY := Color("a7c8e7")
const GOLD := Color("ffcf88")
const EDGE := Color("31577b")
const PANEL := Color("0b203a")
const INK := Color("052739")
const LILAC := Color("c0b1ff")
var jobs
var state
var targets := {}
var hot := ""
var message := ""
var keyboard := false
var conversations := preload("res://conversation_history.gd").new()

func start(controller) -> void:
	super.start(controller)
	jobs=game.jobs
	state=jobs.solbit
	background(false)
	add_child(conversations)
	conversations.start(controller)

func head(title: String, section: String, detail: String) -> void:
	targets.clear()
	draw_rect(FRAME,Color("030e20be"))
	mark(Vector2(87,62),.72,MINT)
	label("TM-0978",120,62,22,WHITE,mono)
	label(section,270,62,19,SKY,bold)
	var day: int=state.day(jobs)
	label("%s    /    %d일차" % [Days.shift(Days.FIRST,day-1).replace("-","."),day],805,62,18,PALE,mono)
	budget_icon(Vector2(1135,62),MINT)
	label("%.2f P" % (jobs.balance_hundredths()/100.0),1158,62,21,MINT,mono)
	button("history","E   기록",Rect2(1300,37,110,50))
	button("back","Esc",Rect2(1422,37,106,50))
	draw_line(Vector2(72,109),Vector2(1528,109),EDGE)
	label(title,76,157,32,WHITE,bold)
	line(detail,77,202,1400,18,SKY)

func line(value: String, x: float, y: float, width: float, px:=19, tint:=WHITE, heavy:=false) -> void:
	var face: Font=bold if heavy else ui_font
	while px>14 and face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px-=1
	label(value,x,y,px,tint,face,HORIZONTAL_ALIGNMENT_LEFT,width)

func box(rect: Rect2, tint:=EDGE) -> void:
	strip(rect,PANEL,16,tint)

func button(id: String, value: String, rect: Rect2, primary:=false, chosen:=false, enabled:=true) -> void:
	if enabled: targets[id]=rect
	var over:=hot==id and enabled
	var accent:=MINT if enabled else DIM
	var bright:=primary and enabled
	strip(rect,(WHITE if over else MINT) if bright else Color("123f4b") if chosen else Color("193c59") if over else Color("0e2944") if enabled else Color("0a1b31"),10,WHITE if over else accent if chosen else EDGE,2 if over or chosen else 1)
	var px:=18
	while px>13 and bold.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>rect.size.x-20: px-=1
	label(value,rect.position.x,rect.get_center().y,px,INK if bright else MINT if chosen else WHITE if enabled else DIM,bold,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x)

func foot(note: String) -> void:
	draw_line(Vector2(72,811),Vector2(1528,811),EDGE)
	line(message if message!="" else note,77,853,1055,17,GOLD if message!="" else SKY)
	label("Tab  이동     Enter  선택",1130,853,16,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,392)

func back() -> bool:
	if conversations.visible:
		conversations.close()
		return true
	return false

func act(_key: String) -> void:
	pass

func dispatch(key: String) -> void:
	if key=="" or not is_inside_tree(): return
	message=""
	match key:
		"history": conversations.open()
		"back":
			if not back(): game.go("title")
		_: act(key)
	if is_inside_tree():
		if not keyboard: hot=""
		queue_redraw()

func handle(e: InputEvent) -> void:
	if conversations.visible:
		conversations.handle(e)
		return
	if e is InputEventMouse:
		keyboard=false
		hot=""
		for key in targets:
			if targets[key].has_point(e.position):
				hot=key
				break
		hover(hot!="")
		queue_redraw()
		if e is InputEventMouseButton and e.pressed and not e.double_click and e.button_index==MOUSE_BUTTON_LEFT: dispatch(hot)
	elif e is InputEventKey and e.pressed and not e.echo:
		var keys:=targets.keys()
		keyboard=true
		match e.keycode:
			KEY_E: dispatch("history")
			KEY_TAB,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
				if keys.is_empty(): return
				var step: int=-1 if e.shift_pressed or e.keycode in [KEY_UP,KEY_LEFT] else 1
				hot=keys[posmod(keys.find(hot)+step,keys.size())]
				queue_redraw()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if hot in targets: dispatch(hot)
				elif "next" in targets: dispatch("next")
			KEY_N:
				if state.phase=="next_open": dispatch("open")
			KEY_R:
				if "research" in targets: dispatch("research")
