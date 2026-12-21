extends "res://view.gd"

const Lab := preload("res://research.gd")
const SKY := Color("a8cbe9")
const GOLD := Color("ffcf8b")
const LINE := Color("335979")
const INK := Color("072838")
const PANEL := Color("0b1e38")
const LIBRARY := preload("res://art/library.svg")
const BOOKMARKS := Rect2(1272,540,213,41)
const RESEARCH := Rect2(1060,643,207,56)
const ADVANCE := Rect2(1280,643,207,56)
const REVIEW := Rect2(426,155,748,590)
const REVISE := Rect2(467,650,258,55)
const CONFIRM := Rect2(738,650,394,55)
const GAIN := Rect2(1340,438,140,38)
const FREE := Rect2(1340,490,140,38)
var reviewing := false
var hot := ""
var notice := ""
var notice_left := 0.0

func back() -> bool:
	if not reviewing: return false
	reviewing=false
	hot=""
	game.audio.play("move")
	queue_redraw()
	return true

func _review_gap() -> int:
	return (7-(game.jobs.lab.plan.size()+1)/2)*20

func _target(p: Vector2) -> String:
	if reviewing:
		p.y+=_review_gap()
		if REVISE.has_point(p): return "revise"
		if CONFIRM.has_point(p): return "confirm"
		return ""
	if BOOKMARKS.has_point(p): return "bookmarks"
	if RESEARCH.has_point(p): return "research"
	if ADVANCE.has_point(p): return "open"
	return ""

func _open() -> void:
	var jobs = game.jobs
	var count: int=jobs.lab.plan.size()
	if not jobs.next_day(): return
	game.go("core")
	game.page.missions.show_queue()
	if count>0:
		game.page.daily.notice="야간 연구 %d건 적용 완료" % count
		game.page.daily.notice_left=4.0
	game.audio.play("receive")

func handle(e: InputEvent) -> void:
	if not game.jobs.exhausted(): return
	var action := ""
	if e is InputEventMouse:
		hot=_target(e.position)
		hover(hot!="")
		queue_redraw()
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_LEFT: action=hot
			elif e.button_index==MOUSE_BUTTON_RIGHT: back()
	elif e is InputEventKey and e.pressed and not e.echo:
		if reviewing:
			if e.keycode in [KEY_ENTER,KEY_KP_ENTER]: action="confirm"
		elif e.keycode==KEY_N: action="open"
		elif e.keycode==KEY_B: action="bookmarks"
	match action:
		"research": game.page.research._act("open")
		"bookmarks": game.show_interests()
		"revise": back()
		"confirm": _open()
		"open":
			if game.jobs.lab.plan.is_empty():
				_open()
				return
			hot=""
			reviewing=true
			game.audio.play("send")
			queue_redraw()

func _process(delta: float) -> void:
	if notice_left>0:
		notice_left=maxf(0,notice_left-delta)
		if notice_left==0: queue_redraw()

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
	label("%s (%s)" % [jobs.days.today.replace("-","."),jobs.days.weekday()],732,70,15,PALE)
	label(jobs.clock(),862,70,18,WHITE,mono)
	label("%d일차" % jobs.days.day_number(),919,70,15,SKY,bold,HORIZONTAL_ALIGNMENT_RIGHT,78)
	if notice_left>0:
		strip(Rect2(661,111,278,42),PANEL,14,Color(MINT,.55))
		label(notice,661,132,16,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,278)

func _button(box: Rect2, text: String, key: String, primary := false) -> void:
	var tint := WHITE if hot==key else MINT
	strip(box,tint if primary else Color("123a50"),11,tint if primary or hot==key else LINE)
	label(text,box.position.x,box.get_center().y,17,INK if primary else tint,bold,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)

func _draw() -> void:
	_badge()
	var jobs=game.jobs
	if not jobs.exhausted(): return
	var lab=jobs.lab
	var card := Rect2(1030,283,488,447)
	strip(card.grow(6),Color("132d5244"),22)
	strip(card,PANEL,18,Color("46769c"))
	draw_texture_rect(LIBRARY,Rect2(1348,317,142,76),false)
	label("솔빛 공공도서관",1063,331,17,SKY,bold)
	label("오늘 운영 종료",1063,375,28,WHITE,bold)
	draw_line(Vector2(1062,414),Vector2(1486,414),LINE)
	label("오늘 획득",1064,457,17,PALE)
	label("+%.1f P" % ((jobs.earned_tenths()-jobs.carried_tenths)/10.0),GAIN.position.x,457,20,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,GAIN.size.x)
	label("사용 가능 예산",1064,509,17,PALE)
	label("%.1f P" % (jobs.available_tenths()/10.0),FREE.position.x,509,20,WHITE,mono,HORIZONTAL_ALIGNMENT_RIGHT,FREE.size.x)
	var count: int=lab.plan.size()
	label("연구 예약  %d건" % count,1064,561,17,PALE)
	var tint := WHITE if hot=="bookmarks" else GOLD
	strip(BOOKMARKS,Color(tint,.08),10,tint if hot=="bookmarks" else Color(tint,.38))
	bookmark_icon(Vector2(1298,561),tint,not lab.interests.is_empty())
	label("관심 연구  %d건" % lab.interests.size(),1323,560,16,tint,bold)
	label("B",1457,561,15,tint,mono)
	label("예약한 연구는 내일 개관할 때 적용됩니다." if count else "연구를 쉬어도 남은 예산은 이월됩니다.",1064,600,16,SKY)
	_button(RESEARCH,"연구 트리 열기    R","research")
	_button(ADVANCE,"다음 날 시작    N","open",true)
	keycap("Esc","타이틀",72,834,Color("82a6cb"))
	if reviewing: _review()

func _review() -> void:
	var jobs=game.jobs
	draw_rect(FRAME,Color("01091bdd"))
	var gap := _review_gap()
	strip(REVIEW.grow_individual(0,-gap,0,-gap),PANEL,20,Color("5086ad"))
	label("내일 적용할 연구",467,207+gap,25,WHITE,bold)
	label("%d건" % jobs.lab.plan.size(),1000,207+gap,18,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,132)
	draw_line(Vector2(467,245+gap),Vector2(1132,245+gap),LINE)
	for i in jobs.lab.plan.size():
		var key: String=jobs.lab.plan[i]
		var x: int=467+i%2*343
		var y: int=278+gap+i/2*40
		var free := key in Lab.PROFILE
		label(Lab.NAMES[key],x,y,16,GOLD if free else WHITE,bold)
		label("TIAMAT 승인" if free else "%d P" % (Lab.COST[key]/10),x+195,y,15,GOLD if free else SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,115)
	draw_line(Vector2(467,546-gap),Vector2(1132,546-gap),LINE)
	label("연구 비용  %.1f P" % (jobs.lab.reserved_cost()/10.0),467,578-gap,18,WHITE,bold)
	label("남는 예산  %.1f P" % (jobs.available_tenths()/10.0),850,578-gap,18,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,282)
	label("개관하면 확정한 연구와 하이퍼파라미터를 취소할 수 없습니다.",467,615-gap,15,SKY)
	var revise := REVISE
	var approve := CONFIRM
	revise.position.y-=gap
	approve.position.y-=gap
	_button(revise,"돌아가기    Esc","revise")
	_button(approve,"연구 적용 후 개관    Enter","confirm",true)
