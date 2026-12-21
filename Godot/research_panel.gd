extends "res://view.gd"

const Lab := preload("res://research.gd")
const ENTRY := Rect2(1138,47,116,46)
const BOX := Rect2(138,64,1324,772)
const CLOSE := Rect2(1374,92,48,48)
const BOOKMARK := Rect2(1362,177,46,44)
const HELP := Rect2(1310,92,48,48)
const GUIDE := Rect2(884,150,498,310)
const ACTION := Rect2(968,663,440,58)
const DEMO := Rect2(968,558,440,56)
const PROMPT := Rect2(525,290,550,320)
const CANCEL := Rect2(563,516,178,54)
const APPROVE := Rect2(757,516,280,54)
const SKY := Color("a6c9e8")
const GOLD := Color("ffd395")
const LINE := Color("345779")
const INK := Color("062639")
const KEYS := Lab.TREE + Lab.PROFILE
const BRANCH := Rect2(575,92,325,48)
const SQL_CENTERS := [Vector2(283,450),Vector2(283,263),Vector2(283,642),
	Vector2(550,330),Vector2(550,570),Vector2(798,450)]
const CENTERS := [Vector2(403,287),Vector2(608,287),Vector2(403,462),Vector2(608,462),
	Vector2(403,637),Vector2(608,637),Vector2(818,324),Vector2(818,589)]
const DATA := {
	"sql":["Structured Query Language","직접 조회"],
	"sort":["Filtering & Sorting","조건 · 정렬"],
	"complete":["Code Completion","입력 보조"],
	"join":["Schema Linking","장부 연결"],
	"group":["Aggregation","그룹별 계산"],
	"complex":["Common Table Expressions","결과 재사용"],
	"index":["Inverted Index","전관 검색"],
	"expand":["Query Expansion","대목 검색"],
	"nli":["Natural Language Inference","원문 대조"],
	"verify":["Fact Verification","검토 알림"],
	"rag":["Retrieval-Augmented Generation","후보 보완"],
	"decode":["Lexically Constrained Decoding","다시 쓰기"],
	"top":["Top-k Retrieval","관련 자료"],
	"beam":["Beam Search","후보 보완"]
}
var lab: Lab
var opened := false
var selected := "index"
var hot := ""
var confirm := false
var help_open := false
var preview := preload("res://research_preview.gd").new()
var feedback := ""
var seen := []

func start(controller) -> void:
	super.start(controller)
	lab=game.jobs.lab
	add_child(preview)
	preview.start(controller)
	preview.closed.connect(back)

func _select(key: String) -> void:
	selected=key
	for id in lab.newly_open:
		if (id in Lab.SQL)==(key in Lab.SQL) and id not in seen: seen.append(id)
	preview.prepare(key)
	feedback=""

func back() -> bool:
	if not opened: return false
	if preview.active: preview.prepare(selected)
	elif confirm: confirm=false
	elif help_open: help_open=false
	else:
		opened=false
		preview.clear()
		if not seen.is_empty():
			for id in seen: lab.newly_open.erase(id)
			seen.clear()
			game.save()
		game.page.daily.queue_redraw()
	preview.visible=opened
	hot=""
	hover(false)
	game.audio.play("move")
	queue_redraw()
	return true

func _active(key: String) -> bool:
	return key in lab.owned or lab.profile==key

func _locked(key: String) -> bool:
	if lab.gate(key)!="": return true
	if key in Lab.PROFILE:
		return not lab.offered or (lab.profile!="" and lab.profile!=key) or lab.plan.any(func(k): return k in Lab.PROFILE and k!=key)
	return not lab.missing(key,lab.plan).is_empty()

func _can_buy() -> bool:
	return game.jobs.exhausted() and (selected in lab.plan or lab.available(selected,game.jobs.available_tenths(),lab.plan))

func _hit(p: Vector2) -> String:
	if not opened:
		if ENTRY.has_point(p) or game.page.BUDGET_BOX.has_point(p): return "open"
		return ""
	if confirm:
		if CANCEL.has_point(p): return "cancel"
		if not PROMPT.has_point(p): return "close"
		if APPROVE.has_point(p): return "approve"
		return ""
	if help_open: return "close" if not GUIDE.has_point(p) else ""
	if CLOSE.has_point(p) or not BOX.has_point(p): return "close"
	if HELP.has_point(p): return "help"
	if lab.bookmarkable(selected) and BOOKMARK.has_point(p): return "bookmark"
	if BRANCH.has_point(p):
		if lab.sql_visible(): return "branch"
		if "sql" in lab.interests: return "pending_sql"
	var keys := Lab.SQL if selected in Lab.SQL else KEYS
	var centers := SQL_CENTERS if selected in Lab.SQL else CENTERS
	for i in keys.size():
		var d: Vector2=p-centers[i]
		if absf(d.x)<=54 and absf(d.y)<=54 or absf(d.x)<=78 and d.y>54 and d.y<=86: return keys[i]
	if DEMO.has_point(p) or preview.THUMB.has_point(p): return "demo"
	if _can_buy() and ACTION.has_point(p): return "buy"
	return ""

func _act(key: String, double := false) -> void:
	match key:
		"open":
			if not game.jobs.exhausted():
				game.show_interests()
				return
			opened=true
			var options := KEYS+Lab.SQL if lab.sql_visible() else KEYS
			var first := "index"
			for candidate in options:
				if lab.available(candidate,game.jobs.available_tenths(),lab.plan):
					first=candidate
					break
			for candidate in lab.interests:
				if candidate in options and candidate not in lab.plan:
					first=candidate
					break
			_select(first)
		"bookmark":
			if not lab.bookmarkable(selected): return
			lab.bookmark(selected)
			if selected=="index": preview.prepare(selected)
			game.save()
			feedback="관심 연구에 등록했습니다." if selected in lab.interests else "관심 등록을 해제했습니다."
		"pending_sql": game.show_interests("sql")
		"branch":
			if lab.sql_visible(): _select("index" if selected in Lab.SQL else "sql")
		"close","cancel":
			back()
			return
		"help": help_open=true
		"demo": preview.expand()
		"buy":
			if not _can_buy(): return
			confirm=true
		"approve":
			if not confirm: return
			confirm=false
			preview.show()
			var removing := selected in lab.plan
			if removing: lab.cancel(selected)
			if removing or game.jobs.train(selected):
				game.save()
				feedback="저장하지 못했습니다. 저장 경로를 확인하세요." if game.save_error else "예약을 취소했습니다." if removing else "예약했습니다. 내일 개관할 때 적용됩니다."
				game.audio.play("receive")
				hot=""
				queue_redraw()
				return
		_:
			if key not in KEYS and not (lab.sql_visible() and key in Lab.SQL): return
			_select(key)
			if double and _can_buy(): confirm=true
	preview.visible=opened and not confirm and not help_open
	hot=""
	game.audio.play("move")
	queue_redraw()

func _navigate(code: Key) -> void:
	if code==KEY_D and lab.sql_visible():
		_act("branch")
		return
	if selected in Lab.SQL:
		var n := Lab.SQL.find(selected)
		var moves := [[1,2,0,3],[1,0,1,3],[0,2,2,4],[3,4,0,5],[3,4,0,5],[3,4,3,5]]
		var direction := [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT].find(code)
		if direction>=0: _act(Lab.SQL[moves[n][direction]])
		elif code==KEY_TAB: _act(Lab.SQL[(n+1)%Lab.SQL.size()])
		return
	var i := KEYS.find(selected)
	var next := i
	match code:
		KEY_TAB: next=(i+1)%KEYS.size()
		KEY_UP,KEY_DOWN:
			var step := -2 if code==KEY_UP else 2
			next=posmod(i+step,6) if i<6 else 13-i
		KEY_LEFT:
			if i>=6: next=1 if i==6 else 5
			elif i%2==1: next=i-1
		KEY_RIGHT:
			if i<6: next=i+1 if i%2==0 else 6 if i<4 else 7
	if next!=i: _act(KEYS[next])

func input_event(e: InputEvent) -> bool:
	if preview.active:
		preview.handle(e)
		return true
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		hot=_hit(e.position)
		if opened and preview.hot!=hot:
			preview.hot=hot
			preview.queue_redraw()
		if opened or hot!="": hover(hot!="")
		queue_redraw()
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_RIGHT and opened: return back()
			if e.button_index==MOUSE_BUTTON_LEFT and hot!="":
				_act(hot,e.double_click)
				return true
		return opened or hot!=""
	if e is InputEventKey and e.pressed:
		if not opened and e.keycode==KEY_R:
			_act("open")
			return true
		if not opened: return false
		if help_open:
			if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_F1,KEY_SPACE]: back()
		elif confirm:
			if e.keycode in [KEY_ENTER,KEY_KP_ENTER]: _act("approve")
		else:
			match e.keycode:
				KEY_F1: _act("help")
				KEY_SPACE: _act("demo")
				KEY_B: _act("bookmark")
				KEY_ENTER,KEY_KP_ENTER: _act("buy")
				_: _navigate(e.keycode)
	return opened

func _caption() -> String:
	if _active(selected): return "적용 완료"
	if selected in lab.plan: return "예약 취소"
	if lab.gate(selected)!="": return lab.gate(selected)
	if selected in Lab.PROFILE:
		if lab.profile!="": return "‘%s’ 선택 완료" % Lab.NAMES[lab.profile]
		if lab.offered and _locked(selected): return "다른 설정 예약 중"
		return "설정 예약  ·  예산 차감 없음" if lab.offered else "TIAMAT 승인 대기 중"
	if _locked(selected): return " · ".join(lab.missing(selected,lab.plan).map(func(k): return Lab.NAMES[k]))+" 연구 필요"
	var cost: int=Lab.COST[selected]
	var left: int=game.jobs.available_tenths()-cost
	if left<0: return "예산이 %.1f P 부족합니다" % (-left/10.0)
	return "연구 예약    ·    %d P" % (cost/10)

func _draw() -> void:
	var c := WHITE if hot=="open" else MINT
	strip(ENTRY,Color("113751") if hot=="open" else Color("092441e8"),12,Color(c,.64))
	var p := Vector2(1168,70)
	if game.jobs.exhausted():
		for i in 3:
			var v := p+Vector2.UP.rotated(i*TAU/3)*10
			draw_line(p,v,c,1.6,true)
			draw_circle(v,3,c,true,-1,true)
		draw_circle(p,3,c)
	else:
		padlock(p,SKY,.85)
		if hot=="open":
			strip(Rect2(1100,104,225,41),Color("102b49"),9,LINE)
			label("폐관 후 연구 가능  ·  관심 등록",1100,124,15,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,225)
	label("연구",1190,70,17,c,bold)
	label("R",1231,69,14,SKY,mono)
	if not opened: return
	if preview.active:
		draw_rect(FRAME,Color("041225"))
		return
	draw_rect(FRAME,Color("010817cb"))
	strip(BOX.grow(6),Color("24426b40"),24)
	strip(BOX,Color("081a32"),19,Color("4078a1"))
	mark(Vector2(203,116),.79,MINT)
	label("모델 연구",239,115,25,WHITE,bold)
	label("TM-0000",376,116,17,SKY,mono)
	if lab.sql_visible():
		strip(BRANCH,Color("13435a") if hot=="branch" else Color("0c3046"),10,MINT if hot=="branch" else LINE)
		label("‹  기본 연구로 돌아가기" if selected in Lab.SQL else "데이터베이스 질의  ›",594,116,17,MINT,bold)
		keycap("D","",849,116,SKY)
		if lab.interests.any(func(k): return (k in Lab.SQL)!=(selected in Lab.SQL)):
			bookmark_icon(Vector2(900,94),GOLD,true)
	elif "sql" in lab.interests:
		strip(BRANCH,Color("132d48"),10,GOLD if hot=="pending_sql" else LINE)
		bookmark_icon(Vector2(601,116),GOLD,true)
		label("기초 SQL   ·   사서 의뢰 2건 필요",623,115,16,SKY,bold)
		padlock(Vector2(873,116),SKY,.8)
	budget_icon(Vector2(1043,116),MINT)
	label("사용 가능 예산",1068,115,BODY,SKY)
	label("%.1f P" % (game.jobs.available_tenths()/10.0),1173,115,20,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,105)
	var help_color := MINT if hot=="help" or help_open else SKY
	draw_circle(HELP.get_center(),14,help_color,false,1.7,true)
	label("?",HELP.position.x,115,18,help_color,bold,HORIZONTAL_ALIGNMENT_CENTER,48)
	for v in [Vector2(7,7),Vector2(7,-7)]: draw_line(CLOSE.get_center()-v,CLOSE.get_center()+v,WHITE if hot=="close" else SKY,2,true)
	for y in [164,754]: draw_line(Vector2(187,y),Vector2(1411,y),Color(LINE,.7))
	_tree()
	_detail()
	keycap("Esc","닫기",189,793,SKY)
	keycap("← ↑ ↓ →","이동",304,793,SKY)
	keycap("Enter","연구 확인",449,793,SKY)
	label("아이콘을 더블클릭하면 확인창이 열립니다.",618,793,SMALL,SKY)
	keycap("B","관심 등록 / 해제",979,793,SKY)
	label("내일 개관 시 적용",1200,793,SMALL,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,208)
	if help_open: _guide()
	if confirm: _prompt()

func _tree() -> void:
	var sql := selected in Lab.SQL
	var count := lab.owned.filter(func(k): return (k in Lab.SQL)==sql).size()
	label("사서 업무" if sql else "파라미터",189,199,16,MINT,bold)
	for i in 6:
		strip(Rect2(283+i*18,196,14,6),MINT if i<count else LINE,3)
	label("%d / 6" % count,405,199,15,SKY,mono)
	if sql:
		_sql_tree()
		return
	label("하이퍼파라미터",714,199,16,GOLD,bold,HORIZONTAL_ALIGNMENT_CENTER,208)
	draw_line(Vector2(930,196),Vector2(930,719),LINE)
	var root := Vector2(227,462)
	draw_line(root,root+Vector2(76,0),MINT,2,true)
	draw_circle(root,38,Color("102f47"),true,-1,true)
	draw_circle(root,38,Color("4382a1"),false,1.5,true)
	draw_circle(root,31,Color("23546a"),false,1.0,true)
	mark(root,.86,MINT)
	label("TM-0000",174,523,16,SKY,mono,HORIZONTAL_ALIGNMENT_CENTER,106)
	for row in 3:
		var p: Vector2=CENTERS[2*row]
		var active: bool=Lab.TREE[2*row] in lab.owned+lab.plan
		var line := MINT if active else Color("497da0")
		stroke([Vector2(303,462),Vector2(303,p.y),p-Vector2(50,0)],Color("5b9eb4"),2)
		draw_circle(Vector2(303,p.y),4,MINT if active else SKY,true,-1,true)
		draw_line(p+Vector2(49,0),p+Vector2(155,0),line,2,true)
		arrow(p+Vector2(134,0),line)
		label(["자료 검색","근거 검증","응답 생성"][row],p.x+51,p.y-19,14,SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,103)
	# The company grants one independent choice, never a prerequisite for a paid path.
	draw_dashed_line(Vector2(818,416),Vector2(818,530),Color(GOLD,.6),1.5,5)
	strip(Rect2(759,449,118,34),Color("302d37"),17,Color(GOLD,.56))
	label("선택 완료" if lab.profile!="" else "예약 완료" if lab.plan.any(func(k): return k in Lab.PROFILE) else "하나 선택" if lab.offered else "승인 대기",759,465,14,GOLD,bold,HORIZONTAL_ALIGNMENT_CENTER,118)
	for i in KEYS.size(): _tile(KEYS[i],CENTERS[i])

func _sql_tree() -> void:
	draw_line(Vector2(930,196),Vector2(930,719),LINE)
	label("데이터베이스 질의",693,199,17,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,205)
	var ink := MINT if "sql" in lab.owned+lab.plan else LINE
	for i in [1,2]:
		var node: Vector2=SQL_CENTERS[i]
		stroke([Vector2(233,450),Vector2(193,450),Vector2(193,node.y),node-Vector2(50,0)],ink)
		arrow(node-Vector2(69,0),ink)
	for i in [3,4]:
		var node: Vector2=SQL_CENTERS[i]
		stroke([Vector2(333,450),Vector2(414,450),Vector2(414,node.y),node-Vector2(50,0)],ink)
		arrow(node-Vector2(75,0),ink)
		var joined := MINT if Lab.SQL[i] in lab.owned+lab.plan else LINE
		stroke([node+Vector2(50,0),Vector2(670,node.y),Vector2(670,450)],joined)
	draw_line(Vector2(670,450),Vector2(748,450),MINT if not _locked("complex") else LINE,2)
	draw_circle(Vector2(670,450),5,MINT if not _locked("complex") else SKY)
	label("두 연구 필요" if _locked("complex") else "연결 완료",622,424,14,SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,100)
	for i in Lab.SQL.size(): _tile(Lab.SQL[i],SQL_CENTERS[i])

func _tile(key: String, p: Vector2) -> void:
	var hyper := key in Lab.PROFILE
	var active := _active(key)
	var locked := _locked(key)
	var focus := selected==key
	var tint := GOLD if hyper else MINT
	var ink := SKY if locked else tint
	var edge := WHITE if hot==key else tint if focus or active else Color(tint,.5) if not locked or hyper else LINE
	var bg := Color("0b203a").lerp(tint,.22 if active else .14 if focus or hot==key else .06 if not locked else .01)
	var box := Rect2(p-Vector2(50,50),Vector2(100,100))
	if hyper:
		var vertices := PackedVector2Array()
		for i in 6: vertices.append(Vector2.UP.rotated(TAU*i/6)*57)
		if focus: draw_circle(p,63,Color(GOLD,.08),true,-1,true)
		draw_set_transform(p)
		draw_colored_polygon(vertices,bg)
		vertices.append(vertices[0])
		draw_polyline(vertices,edge,3 if focus else 1.7,true)
		draw_set_transform(Vector2.ZERO)
	else:
		if focus: strip(box.grow(6),Color(tint,.1),18,Color(tint,.36))
		strip(box,bg,13,edge,3 if focus else 1)
		if not active:
			label("%d P" % (Lab.COST[key]/10),p.x+3,p.y+33,15,ink,mono,HORIZONTAL_ALIGNMENT_RIGHT,36)
	var center := p if hyper or active else p-Vector2(0,6)
	if locked: padlock(center,ink,1.56)
	else: _symbol(key,center,ink)
	if key in lab.interests: bookmark_icon(p+Vector2(-38,-37),GOLD,true)
	if key in lab.plan:
		strip(Rect2(p.x+8,p.y-54,46,24),Color("acd5ff"),8)
		label("예약",p.x+8,p.y-43,14,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,46)
	elif key in lab.newly_open and not locked:
		draw_circle(p+Vector2(39,-38),5,GOLD,true,-1,true)
	if active:
		var check := p+Vector2(40,-37)
		draw_circle(check,12,tint,true,-1,true)
		stroke([check+Vector2(-5,0),check+Vector2(-1,4),check+Vector2(6,-4)],INK,2.5)
	label(Lab.NAMES[key],p.x-96,p.y+71,16,tint if focus or active else SKY if locked else WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,192)

func _symbol(key: String, p: Vector2, tint: Color) -> void:
	draw_set_transform(p)
	var fill := Color(tint,.20)
	match key:
		"sql","sort","complete","join","group","complex":
			strip(Rect2(-29,-22,58,45),fill,6,tint,2)
			draw_line(Vector2(-28,-11),Vector2(28,-11),tint,1)
			for i in 3: draw_circle(Vector2(-21+i*6,-16),1.5,tint)
			var glyph: String=["SQL","> <","Tab","JOIN","SUM","WITH"][Lab.SQL.find(key)]
			label(glyph,-28,5,18,tint,mono,HORIZONTAL_ALIGNMENT_CENTER,56)
		"index":
			for i in 3:
				var y := -22+i*13
				strip(Rect2(-23,y,40 if i==0 else 19,9),fill,2,tint)
				draw_circle(Vector2(-18,y+4.5),1.6,tint,true,-1,true)
			draw_circle(Vector2(10,4),12,fill,true,-1,true)
			draw_circle(Vector2(10,4),12,tint,false,3,true)
			draw_line(Vector2(19,13),Vector2(28,22),tint,4,true)
		"expand":
			for pos in [Vector2(19,-18),Vector2(19,0),Vector2(19,18)]:
				draw_line(Vector2(-12,0),pos,tint,1.7,true)
				draw_circle(pos,5,tint,true,-1,true)
			draw_circle(Vector2(-12,0),12,INK,true,-1,true)
			draw_circle(Vector2(-12,0),12,tint,false,2,true)
			draw_line(Vector2(-18,0),Vector2(-6,0),tint,2,true)
			draw_line(Vector2(-12,-6),Vector2(-12,6),tint,2,true)
		"nli":
			strip(Rect2(-25,-22,30,29),fill,6,tint,2)
			label("A",-25,-9,19,tint,bold,HORIZONTAL_ALIGNMENT_CENTER,30)
			strip(Rect2(-4,-5,30,29),Color("113a4a"),6,tint,2)
			label("B",-4,9,19,tint,bold,HORIZONTAL_ALIGNMENT_CENTER,30)
			stroke([Vector2(10,-18),Vector2(20,-18),Vector2(20,-10)],tint)
			stroke([Vector2(-19,12),Vector2(-19,19),Vector2(-10,19)],tint)
		"verify":
			var shield := [Vector2(0,-25),Vector2(21,-17),Vector2(18,6),Vector2(12,15),Vector2(0,23),Vector2(-12,15),Vector2(-18,6),Vector2(-21,-17),Vector2(0,-25)]
			draw_colored_polygon(PackedVector2Array(shield.slice(0,8)),fill)
			stroke(shield,tint,2.5)
			stroke([Vector2(-10,-1),Vector2(-3,6),Vector2(11,-9)],tint,3)
		"rag":
			for side in [-1,1]:
				var leaf := [Vector2(0,-8),Vector2(side*12,-13),Vector2(side*24,-13),Vector2(side*24,15),Vector2(side*11,15),Vector2(0,20),Vector2(0,-8)]
				draw_colored_polygon(PackedVector2Array(leaf.slice(0,6)),fill)
				stroke(leaf,tint,2.2)
				for y in [-3,4]: draw_line(Vector2(side*6,y+2),Vector2(side*18,y),tint,1.7,true)
			for i in 4:
				var ray := Vector2.UP.rotated(PI*.5*i)
				draw_line(Vector2(4,-20)+ray*2,Vector2(4,-20)+ray*8,tint,2,true)
		"decode":
			for side in [-1,1]:
				stroke([Vector2(side*13,-19),Vector2(side*22,-19),Vector2(side*22,19),Vector2(side*13,19)],tint,2.6)
			label("A",-15,-3,24,tint,bold,HORIZONTAL_ALIGNMENT_CENTER,30)
			draw_line(Vector2(-10,13),Vector2(10,13),tint,2.3,true)
		"top":
			for i in 3:
				var y := i*16-20
				strip(Rect2(-22,y,45-i*9,10),tint if i==0 else fill,3,tint,1)
				draw_circle(Vector2(-16,y+5),2.2,INK if i==0 else tint,true,-1,true)
		"beam":
			for sign_y in [-1,1]:
				var fork := Vector2(0,sign_y*12)
				draw_line(Vector2(-23,0),fork,tint,2,true)
				for y in [6,22]:
					var end := Vector2(21,y*sign_y)
					draw_line(fork,end,tint if y==6 else Color(tint,.55),2,true)
					draw_circle(end,4,tint if y==6 else Color(tint,.55),true,-1,true)
				draw_circle(fork,4,tint,true,-1,true)
			draw_circle(Vector2(-23,0),5,tint,true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _detail() -> void:
	var item: Array=DATA[selected]
	var hyper := selected in Lab.PROFILE
	var tint := GOLD if hyper else MINT
	label(item[0],968,204,16,tint,mono)
	if lab.bookmarkable(selected):
		var marked := selected in lab.interests
		strip(BOOKMARK,Color("1a3750"),10,GOLD if marked or hot=="bookmark" else LINE)
		bookmark_icon(BOOKMARK.get_center(),GOLD if marked or hot=="bookmark" else SKY,marked)
	label(Lab.NAMES[selected],968,247,27,WHITE,bold)
	strip(Rect2(1296,230,112,35),Color(tint,.08),8,Color(tint,.28))
	label(item[1],1296,247,15,tint,bold,HORIZONTAL_ALIGNMENT_CENTER,112)
	strip(preview.THUMB.grow(4),Color("0a2039"),6,Color(tint,.35))
	if confirm or help_open: _symbol(selected,preview.THUMB.get_center(),tint)
	strip(DEMO,Color(tint,.19 if hot=="demo" else .08),10,tint if hot=="demo" else Color(tint,.65))
	draw_colored_polygon(PackedVector2Array([Vector2(997,578),Vector2(997,594),Vector2(1010,586)]),tint)
	label("연구 후 미리보기",1028,585,18,tint,bold)
	keycap("Space","",1321,586,tint)
	var info := feedback
	if hot=="bookmark": info="관심 해제" if selected in lab.interests else "관심 연구로 등록"
	if info=="" and selected in lab.plan: info="내일 개관할 때 적용됩니다."
	if info=="" and lab.gate(selected)!="":
		if selected=="sql": info="유효한 근거를 제출한 의뢰  %d / 2" % lab.verified_reports.size()
		elif selected in Lab.PROFILE: info="도서 열람을 처음 마치면 TIAMAT이 설정을 승인합니다."
		elif selected in ["verify","decode"]: info="두 권 추천을 마치면 열려요. 선행 연구도 필요합니다."
		elif selected in ["nli","rag"]: info="도서 열람을 처음 마치면 연구할 수 있습니다."
		elif selected in Lab.SQL: info="기초 SQL 적용 후에는 수기로 의뢰를 마쳐도 됩니다."
	if info=="" and hyper: info="시범 운영 기간에는 한 가지 설정만 선택할 수 있습니다."
	if info=="" and _locked(selected): info="선행 연구를 마치면 %d P로 연구할 수 있습니다." % (Lab.COST[selected]/10)
	if info!="": label(info,968,638,14,tint)
	var active := _can_buy()
	strip(ACTION,(WHITE if hot=="buy" else tint) if active else Color("17334c"),10)
	label(_caption(),968,691,17,INK if active else SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,440)

func _guide() -> void:
	draw_rect(FRAME,Color("0209198a"))
	strip(GUIDE.grow(5),Color("01091780"),16)
	strip(GUIDE,Color("102b49"),12,Color("5794b8"))
	draw_colored_polygon(PackedVector2Array([Vector2(1322,151),Vector2(1334,140),Vector2(1346,151)]),Color("5794b8"))
	budget_icon(Vector2(922,189),MINT)
	label("파라미터 예산  ·  P",949,189,18,MINT,bold)
	label("파라미터는 모델이 학습하며 조정하는 값입니다.",912,226,16,WHITE)
	label("사각형을 예약하면 다음 날 개관할 때 예산을 씁니다.",912,253,16,WHITE)
	draw_line(Vector2(912,281),Vector2(1354,281),LINE)
	var hex := PackedVector2Array()
	for i in 7: hex.append(Vector2(922,316)+Vector2.UP.rotated(TAU*i/6)*12)
	draw_polyline(hex,GOLD,1.8,true)
	for i in 3: draw_line(Vector2(917,312+i*4),Vector2(927-i*2,312+i*4),GOLD,1.6,true)
	label("하이퍼파라미터  ·  TIAMAT 승인",949,316,18,GOLD,bold)
	label("자료를 몇 건 참조할지, 후보를 얼마나 넓게 탐색할지",912,355,16,WHITE)
	label("미리 정하는 설정입니다. 승인 후 금색 육각형 두 개 중",912,382,16,WHITE)
	label("하나를 예산 차감 없이 선택할 수 있습니다.",912,409,16,WHITE)
	label("바깥쪽 클릭 또는 Esc로 닫기",912,440,14,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,439)

func _prompt() -> void:
	draw_rect(FRAME,Color("010817cc"))
	strip(PROMPT.grow(6),Color("24426b40"),23)
	strip(PROMPT,Color("0c223e"),18,Color("5594b8"))
	var hyper := selected in Lab.PROFILE
	var tint := GOLD if hyper else MINT
	var removing := selected in lab.plan
	label("예약을 취소하시겠습니까?" if removing else "연구를 예약하시겠습니까?",563,339,24,WHITE,bold)
	_symbol(selected,Vector2(596,416),tint)
	label(Lab.NAMES[selected],646,399,20,tint,bold)
	var tip := "예산 차감 없음  ·  내일 개관 전까지 변경 가능"
	var detail := "예약한 연구는 내일 개관할 때 적용됩니다."
	if not hyper:
		var balance: int=game.jobs.available_tenths()
		var cost: int=Lab.COST[selected]
		tip="%d P 예약    ·    %.1f P  →  %.1f P" % [cost/10,balance/10.0,(balance-cost)/10.0]
	if removing:
		var removed := lab.cancellation(selected)
		var refund := 0
		for key in removed: refund+=Lab.COST.get(key,0)
		tip="다른 설정을 선택할 수 있습니다." if hyper else "사용 가능 예산이 %d P 늘어납니다." % (refund/10)
		detail="오늘 밤 다시 예약할 수 있습니다."
		if removed.size()>1:
			detail="함께 취소  ·  "+", ".join(removed.slice(1).map(func(k): return Lab.NAMES[k]))
	label(tip,646,435,16,WHITE)
	label(detail,563,479,13 if detail.length()>36 else 15,SKY)
	strip(CANCEL,Color("183858"),10,WHITE if hot=="cancel" else LINE)
	label("돌아가기",563,542,17,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,178)
	strip(APPROVE,WHITE if hot=="approve" else tint,10)
	label("확인",757,542,17,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,280)
