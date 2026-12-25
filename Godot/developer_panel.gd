extends "res://view.gd"

const Answer := preload("res://developer_answer.gd")
const SKY := Color("a7c8e4")
const EDGE := Color("315370")
const GOLD := Color("ffcf8a")
const INK := Color("072236")
const WIDTH := 848
const ROW := 48
const ADJUST := ["−10초","+10초","30초","5초","초기화"]
var expanded := false
var answer: Answer
var hot := ""
var dragging := false
var last_second := -1
var box: Rect2
var targets := {}

func refresh(open := true) -> void:
	expanded=open and game.active_turn()
	dragging=false
	hot=""
	hover(false)
	answer=null
	targets.clear()
	queue_redraw()
	if not game.active_turn(): return
	# The free part of each header stays clear of the research tools.
	targets.badge=Rect2(556 if game.room=="staff" else 420,22,144,42)
	if not expanded: return
	answer=Answer.new(game.jobs)
	var h := 288+ROW*answer.rows.size()
	var x := 90 if game.room=="library" else 376
	var y := 450-h/2 if game.room=="library" else 227
	box=Rect2(x,y,WIDTH,h)
	targets.fold=Rect2(x+692,y+21,126,40)
	var top := box.end.y-186
	for i in ADJUST.size(): targets[str(i)]=Rect2(x+364+i*92,top,86,41)
	targets.track=Rect2(x+30,top+50,788,34)
	targets.expire=Rect2(x+30,top+103,212,54)
	if not answer.draft.is_empty(): targets.review=Rect2(x+544,top+103,274,54)

func _process(_delta: float) -> void:
	if not game.active_turn(): return
	var second := ceili(game.jobs.note().remaining_ms/1000.0)
	if second!=last_second:
		last_second=second
		queue_redraw()

func _seek(x: float) -> void:
	var bar: Rect2=targets.track
	var ratio := clampf((x-bar.position.x)/bar.size.x,0,1)
	var seconds := roundi(game.jobs.note().budget_ms*ratio/1000.0)
	game.set_test_time(maxi(1,seconds)*1000)
	queue_redraw()

func _activate(key: String) -> void:
	match key:
		"badge","fold": refresh(not expanded)
		"review":
			var draft := answer.draft
			refresh(false)
			game.review_test_answer(draft)
		"expire": game.set_test_time(0)
		_:
			if not key.is_valid_int(): return
			var d: Dictionary=game.jobs.note()
			var times := [maxi(1000,d.remaining_ms-10000),d.remaining_ms+10000,30000,5000,d.budget_ms]
			game.set_test_time(times[int(key)])
			queue_redraw()

# Main routes input before a LineEdit/TextEdit or the underlying mission.
func consume(e: InputEvent) -> bool:
	if not game.active_turn(): return false
	if e is InputEventKey:
		if e.keycode==KEY_F9 or (expanded and e.keycode==KEY_ESCAPE):
			if e.pressed and not e.echo: refresh(not expanded)
			return true
		if expanded and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_KP_ENTER] and not e.ctrl_pressed and "review" in targets:
			_activate("review")
			return true
		return expanded
	if not e is InputEventMouse: return false
	if dragging:
		if e is InputEventMouseMotion: _seek(e.position.x)
		elif e is InputEventMouseButton and not e.pressed: dragging=false
		return true
	var hit := ""
	for key in targets:
		if targets[key].has_point(e.position):
			hit=key
			break
	if hot!=hit:
		hot=hit
		hover(hot!="")
		queue_redraw()
	if not expanded and hit=="": return false
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if hit=="track":
			dragging=true
			_seek(e.position.x)
		elif hit!="": _activate(hit)
		elif not box.has_point(e.position): refresh(false)
	return true

func _clock(ms: int) -> String:
	var seconds := ceili(ms/1000.0)
	return "%02d:%02d" % [seconds/60,seconds%60]

func _button(key: String, text: String, tint := WHITE, primary := false) -> void:
	var r: Rect2=targets[key]
	var base := Color("173653") if tint!=CORAL else Color("392431")
	var fill := WHITE if primary and hot==key else tint if primary else base.lightened(.1) if hot==key else base
	strip(r,fill,9,tint if hot==key or tint==CORAL else EDGE)
	label(text,r.position.x,r.get_center().y,17 if r.size.y>45 else 15,INK if primary else tint,bold,HORIZONTAL_ALIGNMENT_CENTER,r.size.x)

func _draw() -> void:
	if not game.active_turn():
		if game.room in ["library","reading","staff"]:
			var x := 556 if game.room=="staff" else 420
			strip(Rect2(x,22,144,42),Color("2b2730"),9,Color(GOLD,.55))
			label("DEV  ·  F8 저장",x,43,15,GOLD,bold,HORIZONTAL_ALIGNMENT_CENTER,144)
			return
		strip(Rect2(25,6,327,32),Color("2b2730"),8,Color(GOLD,.55))
		label("DEV    F8로 일반 모드 전환 및 저장",25,22,15,GOLD,bold,HORIZONTAL_ALIGNMENT_CENTER,327)
		return
	var d: Dictionary=game.jobs.note()
	var tint := CORAL if d.remaining_ms<=game.jobs.WARNING_MS else MINT
	if expanded: draw_rect(FRAME.grow(-6),Color("01091866"))
	var r: Rect2=targets.badge
	var c := r.get_center()
	strip(r,Color("253f51") if hot=="badge" else Color("0b1729"),9,tint if hot=="badge" else Color(GOLD,.65))
	label("DEV",c.x-59,c.y,15,GOLD,mono)
	label(_clock(d.remaining_ms),c.x-18,c.y,18,tint,mono)
	var v := -3 if expanded else 3
	stroke([c+Vector2(46,-v),c+Vector2(52,v),c+Vector2(58,-v)],GOLD,1.7)
	if not expanded: return
	var x := box.position.x
	var y := box.position.y
	strip(box.grow(7),Color("0613279c"),24)
	strip(box,Color("0a1e35"),18,Color("4c7797"))
	strip(Rect2(x+30,y+24,56,32),Color("383133"),7,Color(GOLD,.4))
	label("DEV",x+30,y+40,17,GOLD,mono,HORIZONTAL_ALIGNMENT_CENTER,56)
	label("임무 정답지",x+102,y+40,23,WHITE,bold)
	label(game.jobs.current().id,x+237,y+40,17,SKY,mono)
	label("일반 모드로 전환하면 현재 진행이 저장됩니다",x+320,y+40,BODY,GOLD,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,350)
	_button("fold","접기    F9",SKY)
	var sheet := Rect2(x+30,y+80,788,ROW*answer.rows.size())
	strip(sheet,Color("102d49"),10,EDGE)
	for i in answer.rows.size():
		var row: Array=answer.rows[i]
		var mid := sheet.position.y+ROW*(i+.5)
		if i: draw_line(Vector2(x+50,mid-ROW*.5),Vector2(x+798,mid-ROW*.5),EDGE)
		_fit(row[0],x+50,mid,159,16,SKY,bold)
		_fit(row[1],x+222,mid,576,17,WHITE,ui_font)
	var top := box.end.y-186
	label("TIMEOUT",x+30,top+20,17,SKY,mono)
	label(_clock(d.remaining_ms),x+121,top+20,27,tint,mono)
	label("/  "+_clock(d.budget_ms),x+215,top+20,17,SKY,mono)
	for i in ADJUST.size(): _button(str(i),ADJUST[i])
	var bar: Rect2=targets.track
	var p := Vector2(bar.position.x,bar.get_center().y)
	var extent: float=bar.size.x*d.remaining_ms/d.budget_ms
	strip(Rect2(p.x,p.y-3,bar.size.x,6),EDGE,3)
	strip(Rect2(p.x,p.y-3,extent,6),tint,3)
	draw_circle(p+Vector2(extent,0),10 if hot=="track" or dragging else 8,tint,true,-1,true)
	draw_circle(p+Vector2(extent,0),3,INK,true,-1,true)
	_button("expire","즉시 TIMEOUT",CORAL)
	keycap("F8","저장 후 일반 모드로",x+312,top+130,SKY)
	if "review" in targets: _button("review","정답 채우고 검토    Enter",MINT,true)

func _fit(text: String,x: float,y: float,width: int,px: int,color: Color,font: Font) -> void:
	while px>12 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px-=1
	label(text,x,y,px,color,font)
