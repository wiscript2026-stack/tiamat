extends "res://view.gd"

const SKY := Color("a8cbe9")
const GOLD := Color("ffcf8b")
const LINE := Color("335979")
const INK := Color("072838")
const PANEL := Color("0b1e38")
const LIBRARY := preload("res://art/library.svg")
const RESEARCH := Rect2(1060,643,207,56)
const ADVANCE := Rect2(1280,643,207,56)
const GAIN := Rect2(1340,438,140,38)
const FREE := Rect2(1340,490,140,38)
const VIEW := Rect2(1030,745,238,50)
const FOLLOW := Rect2(74,745,407,50)
const LENGTH := Rect2(1280,745,238,50)
var hot := ""

func _can_plan() -> bool:
	var s=game.jobs.solbit
	return s.closed_days(game.jobs)>=10 and s.period.is_empty() and (not s.campaign or s.day(game.jobs)>=17 or game.jobs.days.day_number()>10)

func _target(p: Vector2) -> String:
	if FOLLOW.has_point(p) and game.jobs.solbit.followup()!="": return "follow"
	if RESEARCH.has_point(p): return "research"
	if _can_plan():
		if VIEW.has_point(p): return "view"
		if LENGTH.has_point(p): return "length"
	if ADVANCE.has_point(p): return "open"
	return ""

func handle(e: InputEvent) -> void:
	if not game.jobs.exhausted(): return
	var action := ""
	if e is InputEventMouse:
		hot=_target(e.position)
		hover(hot!="")
		queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			action=hot
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_N:
		action="open"
	if action=="follow":
		var s=game.jobs.solbit
		s.Story.begin(game.jobs,s.followup(),true)
		game.go("core")
	elif action=="research":
		game.page.research._act("open")
	elif action=="open": game.advance_shift()
	elif action in ["view","length"]:
		var s=game.jobs.solbit
		if action=="view": s.toggle(game.jobs)
		elif s.Period.weekly(s.deployed(game.jobs)): s.length=7 if s.length==5 else 5
		game.save()
		queue_redraw()

func _badge() -> void:
	var jobs=game.jobs
	var night: bool=jobs.exhausted()
	var tint := Color("c1b2ff") if night else GOLD
	var p := Vector2(608,70)
	strip(Rect2(579,45,442,50),PANEL,25,Color(tint,.34))
	draw_circle(p,10 if night else 6,tint,true,-1,true)
	if night:
		draw_circle(p+Vector2(4,-4),8,PANEL,true,-1,true)
		draw_circle(p+Vector2(7,-7),1.7,tint,true,-1,true)
	else:
		for i in 8:
			var ray := Vector2.UP.rotated(i*TAU/8)
			draw_line(p+ray*9,p+ray*13,tint,1.6,true)
	label("야간 연구" if night else "주간 운영",633,70,16,tint,bold)
	draw_line(Vector2(714,59),Vector2(714,81),LINE)
	label("%s (%s)" % [jobs.days.shift(jobs.days.FIRST,jobs.solbit.day(jobs)-1).replace("-","."),jobs.days.WEEK[jobs.solbit.day(jobs)%7]],732,70,15,PALE)
	label(jobs.clock(),862,70,18,WHITE,mono)
	label("%d일차" % jobs.solbit.day(jobs),919,70,15,SKY,bold,HORIZONTAL_ALIGNMENT_RIGHT,78)

func _button(box: Rect2, text: String, key: String, primary := false) -> void:
	var tint := WHITE if hot==key else MINT
	strip(box,tint if primary else Color("123a50"),11,tint if primary or hot==key else LINE)
	label(text,box.position.x,box.get_center().y,17,INK if primary else tint,bold,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)

func _draw() -> void:
	_badge()
	var jobs=game.jobs
	if not jobs.exhausted(): return
	var card := Rect2(1030,283,488,447)
	strip(card.grow(6),Color("132d5244"),22)
	strip(card,PANEL,18,Color("46769c"))
	draw_texture_rect(LIBRARY,Rect2(1348,317,142,76),false)
	label("솔빛 공공도서관  ·  폐관",1063,331,17,SKY,bold)
	label("야간 연구",1063,375,28,WHITE,bold)
	draw_line(Vector2(1062,414),Vector2(1486,414),LINE)
	label("오늘 획득한 예산",1064,457,17,PALE)
	label("+%.2f P" % (jobs.solbit.gain(jobs)/100.0),GAIN.position.x,457,20,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,GAIN.size.x)
	label("사용 가능 예산",1064,509,17,PALE)
	label("%.2f P" % (jobs.balance_hundredths()/100.0),FREE.position.x,509,20,WHITE,mono,HORIZONTAL_ALIGNMENT_RIGHT,FREE.size.x)
	draw_line(Vector2(1062,544),Vector2(1486,544),LINE)
	label("연구를 확정하면 즉시 모델에 적용됩니다.",1064,576,16,PALE)
	label("남은 예산은 다음 날로 이월됩니다.",1064,605,16,SKY)
	_button(RESEARCH,"연구 트리 열기    R","research",true)
	_button(ADVANCE,"다음 날 시작    N","open")
	var s=jobs.solbit
	if s.followup()!="":
		_button(FOLLOW,"솔빛 후속 의뢰    /    "+s.Story.TITLES[s.followup()],"follow")
	if _can_plan():
		_button(VIEW,"하루씩 보기" if s.daily_view else "묶음 검토","view")
		_button(LENGTH,"%d일  ·  기간 변경"%s.length if s.Period.weekly(s.deployed(jobs)) else "5일  ·  두 분야 완료 시 7일","length")
	keycap("Esc","타이틀",72,834,Color("82a6cb"))
