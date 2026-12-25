extends "res://view.gd"

const Lab := preload("res://research.gd")
const ENTRY := Rect2(1138,47,116,46)
const BOX := Rect2(138,64,1324,772)
const CLOSE := Rect2(1374,92,48,48)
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
var options := []
var centers := {}
var branches := {}
var sql_detail := false
var has_detail := false
var branch_button := Rect2()
var reveal := 0.0
var fresh_nodes := []
var initial_badge := ""
const DATA := {
	"sql":["Structured Query Language","직접 조회"],
	"sort":["Filtering & Sorting","조건 · 정렬"],
	"complete":["Code Completion","입력 보조"],
	"join":["Schema Linking","장부 연결"],
	"group":["Aggregation","그룹별 계산"],
	"complex":["Common Table Expressions","결과 재사용"],
	"floor":["Multiclass Classification","층 단서"],
	"facets":["Faceted Navigation","분류 탭"],
	"topic":["Topic Classification","분류 후보"],
	"match_title":["String Matching","자료실 검색"],
	"index":["Inverted Index","전관 검색"],
	"expand":["Query Expansion","확장 검색"],
	"nli":["Natural Language Inference","원문 대조"],
	"verify":["Fact Verification","검토 알림"],
	"rag":["Retrieval-Augmented Generation","후보 보완"],
	"decode":["Lexically Constrained Decoding","다시 쓰기"],
	"top":["Top-k Retrieval","관련 자료"],
	"beam":["Beam Search","후보 보완"]
}
var lab: Lab
var opened := false
var selected := "floor"
var hot := ""
var confirm := false
var help_open := false
var preview := preload("res://research_preview.gd").new()
var feedback := ""
var lock_hint := 0.0
var review_changed := false

func start(controller) -> void:
	super.start(controller)
	lab=game.jobs.lab
	add_child(preview)
	preview.start(controller)
	preview.closed.connect(back)

# These positions are shared by drawing, hit testing and keyboard focus.
# There are no cells, input targets or reserved lanes for future requests.
func _layout(detail: bool) -> void:
	centers.clear()
	branches.clear()
	branch_button=Rect2()
	sql_detail=detail and has_detail
	if sql_detail:
		branch_button=Rect2(590,92,290,48)
		centers["sql"]=Vector2(550,237)
		var children := ["sort","join","group","complete"].filter(func(k): return k in options)
		for i in children.size():
			centers[children[i]]=Vector2(550+(i-(children.size()-1)*.5)*178,444)
		if "complex" in options:
			centers["complex"]=Vector2((centers.join.x+centers.group.x)*.5,646)
		return
	for group in [["도서 조회","floor","facets"],["도서 열람","nli","rag","expand"],["사서 전산","sql"]]:
		var roots: Array=group.slice(1).filter(func(k): return k in options)
		if not roots.is_empty(): branches[group[0]]=roots
	var compact := _compact()
	var span := (240 if "floor" in options else 0)+(366 if "nli" in options else 0)+(144 if "sql" in options else 0)
	var left := 550.0-span*.5
	if "floor" in options:
		var x := left+120
		var offset := 61 if compact else 112
		centers["floor"]=Vector2(x-offset,315 if compact else 333)
		centers["facets"]=Vector2(x+offset,315 if compact else 333)
		centers["topic"]=Vector2(x-offset,441 if compact else 493)
		centers["match_title"]=Vector2(x+offset,441 if compact else 493)
		centers["index"]=Vector2(x,567 if compact else 653)
		left+=240
	if "nli" in options:
		for i in 3:
			var key: String=["nli","rag","expand"][i]
			var x := left+61+i*122
			centers[key]=Vector2(x,345)
			for child in ["verify","decode"]:
				if child in options and Lab.PARENT[child]==key: centers[child]=Vector2(x,520)
		left+=366
	if "sql" in options:
		var x := left+72
		centers["sql"]=Vector2(x,345)
		if has_detail: branch_button=Rect2(x-73,445,146,44)
	if "top" in options:
		centers["top"]=Vector2(461,689)
		centers["beam"]=Vector2(711,689)

func _compact() -> bool:
	return not sql_detail and (branches.size()>1 or "nli" in options)

func _present(detail: bool) -> void:
	_layout(detail)
	fresh_nodes=centers.keys().filter(func(k): return k not in lab.presented)
	if not fresh_nodes.is_empty():
		lab.presented.append_array(fresh_nodes)
		review_changed=true
	reveal=.65 if game.settings.motion and not fresh_nodes.is_empty() else 0.0

func _first() -> String:
	var balance: int=game.jobs.balance_hundredths()
	var first_time := options.filter(func(k): return k not in lab.presented)
	for group in [first_time,options.filter(lab.is_new),options]:
		if group.is_empty(): continue
		for key in group:
			if lab.available(key,balance): return key
		return group.front()
	return options.front()

func _select(key: String) -> void:
	if key not in centers: return
	initial_badge=""
	selected=key
	if lab.is_new(key):
		lab.reviewed.append(key)
		review_changed=true
	preview.prepare(key)
	feedback=""

func back() -> bool:
	if not opened: return false
	if preview.active: preview.prepare(selected)
	elif confirm: confirm=false
	elif help_open: help_open=false
	elif sql_detail:
		_present(false)
		_select("sql")
	else:
		opened=false
		preview.clear()
		if review_changed:
			review_changed=false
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
		return not lab.profile_approved() or (lab.profile!="" and lab.profile!=key)
	return not lab.missing(key).is_empty()

func _can_buy() -> bool:
	return selected in centers and game.jobs.exhausted() and lab.available(selected,game.jobs.balance_hundredths())

func _hit(p: Vector2) -> String:
	if not opened:
		if ENTRY.has_point(p) or game.page.BUDGET_BOX.has_point(p): return "open"
		return ""
	if confirm:
		if CANCEL.has_point(p): return "cancel"
		if not PROMPT.has_point(p): return "close"
		if APPROVE.has_point(p): return "approve"
		return ""
	if help_open: return "close" if not _guide_box().has_point(p) else ""
	if CLOSE.has_point(p) or not BOX.has_point(p): return "close"
	if HELP.has_point(p): return "help"
	if branch_button.has_point(p): return "branch"
	for key in centers:
		var d: Vector2=p-centers[key]
		if key in Lab.PROFILE:
			if Rect2(-43,-46,191,92).has_point(d): return key
		elif _compact():
			if Rect2(-40,-38,80,78).has_point(d) or Rect2(-59,40,118,20).has_point(d): return key
		elif absf(d.x)<=49 and absf(d.y)<=49 or absf(d.x)<=83 and d.y>49 and d.y<=80: return key
	if DEMO.has_point(p) or preview.THUMB.has_point(p): return "demo"
	if _can_buy() and ACTION.has_point(p): return "buy"
	return ""

func _process(delta: float) -> void:
	if opened and reveal>0:
		reveal=maxf(0.0,reveal-delta)
		queue_redraw()
	if lock_hint>0:
		lock_hint=maxf(0.0,lock_hint-delta)
		if lock_hint==0: queue_redraw()

func _act(key: String, double := false) -> void:
	match key:
		"open":
			if not game.jobs.exhausted():
				lock_hint=2.0
				queue_redraw()
				return
			options=lab.visible_keys()
			if options.is_empty(): return
			opened=true
			has_detail=options.any(func(k): return k in Lab.SQL and k!="sql")
			var first := _first()
			_present(first in Lab.SQL and first!="sql")
			var new_focus := lab.is_new(first)
			_select(first)
			if new_focus: initial_badge=first
		"branch":
			if not has_detail: return
			_present(not sql_detail)
			_select("sql")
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
			if game.jobs.train(selected):
				initial_badge=""
				game.save()
				game.page.daily.queue_redraw()
				feedback="설정을 적용했습니다." if selected in Lab.PROFILE else "연구 완료  ·  내일부터 사용할 수 있어요."
				if game.save_error: feedback="저장하지 못했습니다. 저장 경로를 확인하세요."
				game.audio.play("receive")
				hot=""
				queue_redraw()
				return
		_:
			if key not in centers: return
			_select(key)
			if double and _can_buy(): confirm=true
	preview.visible=opened and not confirm and not help_open
	hot=""
	game.audio.play("move")
	queue_redraw()

func _navigate(code: Key) -> void:
	if code==KEY_D and has_detail:
		_act("branch")
		return
	var keys := centers.keys()
	if code==KEY_TAB:
		_act(keys[(keys.find(selected)+1)%keys.size()])
		return
	if code not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: return
	if code==KEY_DOWN and selected=="sql" and not sql_detail and has_detail:
		_act("branch")
		return
	var origin: Vector2=centers[selected]
	var best := ""
	var score := INF
	for target in keys:
		var delta: Vector2=centers[target]-origin
		var distance: float
		if code in [KEY_LEFT,KEY_RIGHT]:
			if delta.x*(-1 if code==KEY_LEFT else 1)<=0 or absf(delta.y)>200: continue
			distance=absf(delta.x)+absf(delta.y)*2
		else:
			if delta.y*(-1 if code==KEY_UP else 1)<=0: continue
			var linked: bool=target in Lab.prerequisites(selected) or selected in Lab.prerequisites(target)
			if not linked and target not in Lab.PROFILE and selected not in Lab.PROFILE: continue
			distance=absf(delta.x)+absf(delta.y)+(0 if linked else 900)
		if distance<score:
			score=distance
			best=target
	if best!="": _act(best)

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
				KEY_ENTER,KEY_KP_ENTER: _act("buy")
				_: _navigate(e.keycode)
	return opened

func _caption() -> String:
	if _active(selected): return "적용 완료"
	if lab.gate(selected)!="": return lab.gate(selected)
	if selected in Lab.PROFILE:
		if lab.profile!="": return "‘%s’ 선택 완료" % Lab.NAMES[lab.profile]
		return "설정 적용  ·  예산 차감 없음" if lab.profile_approved() else "TIAMAT 승인 대기 중"
	if _locked(selected): return " · ".join(lab.missing(selected).map(func(k): return Lab.NAMES[k]))+" 연구 필요"
	var cost: int=Lab.COST[selected]
	var left: int=game.jobs.balance_hundredths()-cost
	if left<0: return "예산이 %.2f P 부족합니다" % (-left/100.0)
	return "연구 진행    ·    %d P" % (cost/100)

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
		if hot=="open" or lock_hint>0:
			strip(Rect2(1100,104,225,41),Color("102b49"),9,LINE)
			label("폐관 후 연구할 수 있습니다.",1100,124,15,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,225)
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
	if sql_detail: label("사서 전산",382,116,16,SKY,bold)
	budget_icon(Vector2(1043,116),MINT)
	label("사용 가능 예산",1068,115,BODY,SKY)
	label("%.2f P" % (game.jobs.balance_hundredths()/100.0),1173,115,20,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,105)
	var help_color := MINT if hot=="help" or help_open else SKY
	draw_circle(HELP.get_center(),14,help_color,false,1.7,true)
	label("?",HELP.position.x,115,18,help_color,bold,HORIZONTAL_ALIGNMENT_CENTER,48)
	for v in [Vector2(7,7),Vector2(7,-7)]: draw_line(CLOSE.get_center()-v,CLOSE.get_center()+v,WHITE if hot=="close" else SKY,2,true)
	for y in [164,754]: draw_line(Vector2(187,y),Vector2(1411,y),Color(LINE,.7))
	_tree()
	_detail()
	keycap("Esc","전체" if sql_detail else "닫기",189,793,SKY)
	keycap("← ↑ ↓ →","이동",304,793,SKY)
	keycap("Enter","연구 확인",449,793,SKY)
	label("아이콘을 더블클릭하면 확인창이 열립니다.",618,793,SMALL,SKY)
	keycap("Space","미리보기",985,793,SKY)
	label("다음 날부터 사용",1200,793,SMALL,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,208)
	if help_open: _guide()
	if confirm: _prompt()

func _tree() -> void:
	draw_line(Vector2(930,188),Vector2(930,729),LINE)
	if sql_detail:
		_sql_tree()
	else:
		_overview()
	if has_detail:
		var color := WHITE if hot=="branch" else MINT
		strip(branch_button,Color("103249"),10,color if hot=="branch" else LINE)
		var p := branch_button.position
		label("‹   전체 연구로 돌아가기" if sql_detail else "세부 연구  ›",p.x+15,branch_button.get_center().y,16,color,bold)
		keycap("D","",branch_button.end.x-54,branch_button.get_center().y,SKY)
		if not sql_detail and options.any(func(k): return k in Lab.SQL and k!="sql" and lab.is_new(k)):
			draw_circle(branch_button.end-Vector2(4,branch_button.size.y-4),5,GOLD,true,-1,true)
	for key in centers: _tile(key,centers[key])

func _glow(key: String, base: Color) -> Color:
	if reveal<=0 or key not in fresh_nodes: return base
	return base.lerp(WHITE,.75*sin(PI*reveal/.65))

func _down(p: Vector2, color: Color) -> void:
	stroke([p+Vector2(-5,-5),p,p+Vector2(5,-5)],color,2)

func _overview() -> void:
	var hyper := "top" in centers
	var compact := _compact()
	var title_y := 245 if compact else 252
	var root := Vector2(550,198)
	var half := 34 if compact else 45
	for title in branches:
		var roots: Array=branches[title]
		var x: float=(centers[roots.front()].x+centers[roots.back()].x)*.5
		var tint := _glow(roots.front(),Color("4788aa"))
		stroke([root,Vector2(550,223),Vector2(x,223),Vector2(x,title_y)],tint,1.7)
		for key in roots:
			var point: Vector2=centers[key]-Vector2(0,half+1)
			var y := title_y+25
			stroke([Vector2(x,title_y),Vector2(x,y),Vector2(point.x,y),point],tint,1.7)
		strip(Rect2(x-70,title_y-17,140,34),Color("103452"),16,tint)
		label(title,x-70,title_y,16,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,140)
	strip(Rect2(463,181,174,40),Color("0a263d"),12,Color("428b94"))
	mark(Vector2(493,201),.46,MINT)
	label("TM-0000",518,201,18,MINT,mono)
	if "floor" in centers:
		var finish: Vector2=centers.index-Vector2(0,half+8)
		var join_y := finish.y-12
		for key in Lab.prerequisites("index"):
			var end: Vector2=centers[key]-Vector2(0,half+8)
			for parent in Lab.prerequisites(key):
				var start: Vector2=centers[parent]+Vector2(0,61 if compact else 81)
				var line := _glow(key,MINT if _active(parent) else LINE)
				if start.x==end.x:
					draw_line(start,end,line,2,true)
					_down(end,line)
				else:
					# The title matcher needs both the floor and the room filters.
					var bend := start.y+10
					var side: Vector2=centers[key]-Vector2(half+8,0)
					var x := side.x-18
					stroke([start,Vector2(start.x,bend),Vector2(x,bend),Vector2(x,side.y),side],line)
					stroke([side+Vector2(-5,-5),side,side+Vector2(-5,5)],line)
			var bottom: Vector2=centers[key]+Vector2(0,61 if compact else 81)
			stroke([bottom,Vector2(bottom.x,join_y),Vector2(finish.x,join_y)],MINT if _active(key) else LINE)
		var merged := _glow("index",SKY if _locked("index") else MINT)
		draw_circle(Vector2(finish.x,join_y),3.5,merged,true,-1,true)
		draw_line(Vector2(finish.x,join_y),finish,merged,2,true)
		_down(finish,merged)
	for key in ["verify","decode"]:
		if key not in centers: continue
		var parent: String=Lab.PARENT[key]
		var color := _glow(key,MINT if _active(parent) else Color("4a7594"))
		var end: Vector2=centers[key]-Vector2(0,42)
		draw_line(centers[parent]+Vector2(0,61),end,color,2,true)
		_down(end,color)
	if hyper:
		draw_line(Vector2(190,633),Vector2(897,633),LINE)
		label("하이퍼파라미터",193,674,17,GOLD,bold)
		label("하나 선택" if lab.profile=="" else "선택 완료",193,703,15,SKY)

func _sql_tree() -> void:
	var root: Vector2=centers.sql
	var color := MINT if "sql" in lab.owned else SKY
	for key in centers:
		if key in ["sql","complex"]: continue
		var end: Vector2=centers[key]-Vector2(0,54)
		var line := _glow(key,color)
		stroke([root+Vector2(0,83),Vector2(root.x,352),Vector2(end.x,352),end],line)
		_down(end,line)
	if "complex" in centers:
		var end: Vector2=centers.complex-Vector2(0,54)
		for key in ["join","group"]:
			var point: Vector2=centers[key]+Vector2(0,83)
			stroke([point,Vector2(point.x,557),Vector2(end.x,557)],MINT if _active(key) else LINE)
		var link := _glow("complex",SKY if _locked("complex") else MINT)
		draw_circle(Vector2(end.x,557),4,link,true,-1,true)
		draw_line(Vector2(end.x,557),end,link,2,true)
		_down(end,link)

func _tile(key: String, p: Vector2) -> void:
	var hyper := key in Lab.PROFILE
	var compact := _compact() and not hyper
	var active := _active(key)
	var locked := _locked(key)
	var focus := selected==key
	var tint := GOLD if hyper else MINT
	var ink := SKY if locked else tint
	var edge := _glow(key,WHITE if hot==key else tint if focus or active else Color(tint,.65) if not locked or hyper else Color("40617e"))
	var bg := Color("0b203a").lerp(tint,.22 if active else .14 if focus or hot==key else .06 if not locked else .01)
	var text_color := tint if focus or active else SKY if locked else WHITE
	if hyper:
		var vertices := PackedVector2Array()
		for i in 6: vertices.append(p+Vector2.UP.rotated(TAU*i/6)*43)
		if focus: draw_circle(p,48,Color(GOLD,.09),true,-1,true)
		draw_colored_polygon(vertices,bg)
		vertices.append(vertices[0])
		draw_polyline(vertices,edge,3 if focus else 1.7,true)
		label(Lab.NAMES[key],p.x+53,p.y,16,text_color,bold)
	else:
		var half := 34 if compact else 45
		var box := Rect2(p-Vector2.ONE*half,Vector2.ONE*half*2)
		if focus: strip(box.grow(5),Color(tint,.1),17,Color(tint,.36))
		strip(box,bg,13,edge,3 if focus else 1)
		if not active:
			label("%d P" % (Lab.COST[key]/100),p.x+half-43,p.y+half-13,14 if compact else 15,ink,mono,HORIZONTAL_ALIGNMENT_RIGHT,35)
		label(Lab.NAMES[key],p.x-82,p.y+half+(14 if compact else 19),15 if compact else 16,text_color,bold,HORIZONTAL_ALIGNMENT_CENTER,164)
	_symbol(key,p if hyper or active else p-Vector2(0,8),ink,.78 if hyper else .64 if compact else .84)
	if lab.is_new(key) or initial_badge==key:
		var badge := p+(Vector2(-40,-40) if compact else Vector2(-49,-51))
		strip(Rect2(badge,Vector2(39,21)),GOLD,6)
		label("신규",badge.x,badge.y+10,13,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,39)
	if active or locked:
		var check := p+(Vector2(31,-25) if hyper else Vector2(31,-29) if compact else Vector2(40,-38))
		draw_circle(check,12,tint if active else Color("294764"),true,-1,true)
		if active: stroke([check+Vector2(-5,0),check+Vector2(-1,4),check+Vector2(6,-4)],INK,2.5)
		else: padlock(check,SKY,.60)

func _symbol(key: String, p: Vector2, tint: Color, size_factor := 1.0) -> void:
	draw_set_transform(p,0,Vector2.ONE*size_factor)
	var fill := Color(tint,.20)
	match key:
		"sql","sort","complete","join","group","complex":
			strip(Rect2(-29,-22,58,45),fill,6,tint,2)
			draw_line(Vector2(-28,-11),Vector2(28,-11),tint,1)
			for i in 3: draw_circle(Vector2(-21+i*6,-16),1.5,tint)
			var glyph: String=["SQL","> <","Tab","JOIN","SUM","WITH"][Lab.SQL.find(key)]
			label(glyph,-28,5,18,tint,mono,HORIZONTAL_ALIGNMENT_CENTER,56)
		"floor":
			for y in [11,0,-11]:
				var shape := PackedVector2Array([Vector2(0,y-12),Vector2(24,y),Vector2(0,y+12),Vector2(-24,y),Vector2(0,y-12)])
				draw_colored_polygon(shape,Color("102940"))
				if y==0: draw_colored_polygon(shape,tint)
				draw_polyline(shape,tint,2,true)
		"facets":
			for i in 3:
				var x := -25+i*18
				strip(Rect2(x,-22,14,10),tint if i==1 else fill,2,tint,2)
			strip(Rect2(-25,-7,50,30),fill,4,tint,2)
			for y in [2,13]:
				draw_circle(Vector2(-16,y),2.5,tint)
				draw_line(Vector2(-9,y),Vector2(15,y),tint,2)
		"topic":
			for offset in [Vector2(6,-6),Vector2(-6,6)]:
				var shape := PackedVector2Array([Vector2(-19,-13),Vector2(7,-13),Vector2(20,0),Vector2(7,13),Vector2(-19,13),Vector2(-19,-13)])
				for j in shape.size(): shape[j]+=offset
				draw_colored_polygon(shape,Color("123248"))
				draw_polyline(shape,tint,2.5,true)
				draw_circle(offset+Vector2(6,0),3,tint)
				draw_line(offset+Vector2(-12,0),offset+Vector2(-3,0),tint,2)
		"match_title":
			for i in 3:
				strip(Rect2(-25+i*14,-20,10,39),fill,2,tint,2)
			draw_circle(Vector2(12,2),13,INK,true,-1,true)
			draw_circle(Vector2(12,2),13,tint,false,3,true)
			draw_line(Vector2(21,11),Vector2(30,20),tint,4,true)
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
	if info=="" and lab.gate(selected)!="":
		if selected=="sql": info="서로 다른 사서 의뢰 두 건에서 근거를 제출하세요."
		elif selected in Lab.PROFILE: info="도서 열람을 처음 마치면 TIAMAT이 설정을 승인합니다."
		elif selected in ["verify","decode"]: info="두 권 추천을 마치면 열려요. 선행 연구도 필요합니다."
		elif selected in ["nli","rag","expand"]: info="도서 열람을 처음 마치면 연구할 수 있습니다."
		elif selected in Lab.SQL: info="기초 SQL 적용 후에는 수기로 의뢰를 마쳐도 됩니다."
	if info=="" and selected=="index":
		info="주제 분류와 문자열 매칭을 모두 마치면 전관 검색이 열려요." if _locked(selected) else "어느 층에서든 전체 장서를 검색할 수 있습니다."
	if info=="" and hyper: info="시범 운영 기간에는 한 가지 설정만 선택할 수 있습니다."
	if info=="" and not hyper and not lab.missing(selected).is_empty(): info="먼저 연구할 항목  ·  "+" / ".join(lab.missing(selected).map(func(k): return Lab.NAMES[k]))
	if info!="": label(info,968,638,14,tint)
	var active := _can_buy()
	strip(ACTION,(WHITE if hot=="buy" else tint) if active else Color("17334c"),10)
	label(_caption(),968,691,17,INK if active else SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,440)

func _guide_box() -> Rect2:
	return GUIDE if "top" in options else Rect2(GUIDE.position,Vector2(GUIDE.size.x,159))

func _guide() -> void:
	var bounds := _guide_box()
	draw_rect(FRAME,Color("0209198a"))
	strip(bounds.grow(5),Color("01091780"),16)
	strip(bounds,Color("102b49"),12,Color("5794b8"))
	draw_colored_polygon(PackedVector2Array([Vector2(1322,151),Vector2(1334,140),Vector2(1346,151)]),Color("5794b8"))
	budget_icon(Vector2(922,189),MINT)
	label("파라미터 예산  ·  P",949,189,18,MINT,bold)
	label("파라미터는 모델이 학습하며 조정하는 값입니다.",912,226,16,WHITE)
	label("확정하면 예산이 차감되고 다음 날부터 사용할 수 있어요.",912,253,16,WHITE)
	if "top" not in options:
		label("바깥쪽 클릭 또는 Esc로 닫기",912,288,14,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,439)
		return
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
	label("설정을 적용하시겠습니까?" if hyper else "연구를 진행하시겠습니까?",563,339,24,WHITE,bold)
	_symbol(selected,Vector2(596,416),tint)
	label(Lab.NAMES[selected],646,399,20,tint,bold)
	var tip := "TIAMAT 승인  ·  예산 차감 없음"
	var detail := "이번 회차에서 한 번만 선택할 수 있으며 변경할 수 없습니다."
	if not hyper:
		var balance: int=game.jobs.balance_hundredths()
		var cost: int=Lab.COST[selected]
		tip="%d P 사용    ·    %.2f P  →  %.2f P" % [cost/100,balance/100.0,(balance-cost)/100.0]
		detail="확인하면 즉시 예산이 차감되고 연구를 취소할 수 없습니다."
	label(tip,646,435,16,WHITE)
	label(detail,563,479,13 if detail.length()>36 else 15,SKY)
	strip(CANCEL,Color("183858"),10,WHITE if hot=="cancel" else LINE)
	label("돌아가기",563,542,17,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,178)
	strip(APPROVE,WHITE if hot=="approve" else tint,10)
	label("설정 확정" if hyper else "연구 확정",757,542,17,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,280)
