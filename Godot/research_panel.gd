extends "res://view.gd"

const Lab := preload("res://research.gd")
const ENTRY := Rect2(1138,47,116,46)
const Cases := preload("res://solbit_cases.gd")
const Solbit := preload("res://solbit_progress.gd")
const CLOSE := Rect2(1375,37,171,50)
const HELP := Rect2(1306,38,48,48)
const ACTION := Rect2(1064,720,480,64)
const DEMO := Rect2(1064,560,480,58)
const LILAC := Color("c2b2ff")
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
const EFFECT := {
	"floor":"문의가 들어오면 책이 있는 층을 표시합니다.",
	"facets":"자료실 안에서 서가별로 책을 나누어 봅니다.",
	"topic":"책의 주제와 관련된 분류를 후보로 표시합니다.",
	"match_title":"현재 자료실에서 제목의 일부로 책을 찾습니다.",
	"expand":"연관된 표현까지 포함해 대목을 검색합니다.",
	"nli":"원문과 답변 초안을 나란히 놓고 근거를 대조합니다.",
	"verify":"발송 전에 사실과 다른 내용이나 빠진 조건을 알려 줍니다.",
	"rag":"원문에서 찾은 근거를 바탕으로 답변 후보를 보완합니다.",
	"decode":"포함할 낱말을 골라 답변 후보를 다시 만듭니다.",
	"sql":"사서 의뢰에 첨부된 장부를 SQL로 조회합니다.",
	"sort":"조건으로 기록을 추리고 필요한 순서로 정렬합니다.",
	"complete":"조회문을 작성할 때 명령어와 열 이름을 추천합니다.",
	"join":"여러 장부에서 서로 일치하는 기록을 연결합니다.",
	"group":"항목별로 수량이나 합계를 계산합니다.",
	"complex":"하위 질의와 임시 결과를 이용해 여러 조건을 검토합니다.",
	"auto_lookup":"서가 위치와 대출 상태를 확인해 이용자에게 답합니다.",
	"auto_reading":"원문에 근거해 제목 찾기와 요약, 추천을 처리합니다.",
	"auto_staff":"장부를 대조해 사서에게 보고하고 예외는 검토함에 보냅니다."
}
var state: Solbit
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
	state=game.jobs.solbit
	add_child(preview)
	preview.start(controller)
	preview.closed.connect(back)

# Branches appear with the first corresponding task. The final rectangle is
# a research node and shares its position with pointing and keyboard focus.
func _layout(detail: bool) -> void:
	centers.clear()
	branches.clear()
	branch_button=Rect2()
	sql_detail=detail and has_detail
	if sql_detail:
		centers["sql"]=Vector2(512,212)
		var children := ["sort","join","group","complete"].filter(func(k): return k in options)
		for i in children.size():
			centers[children[i]]=Vector2(512+(i-(children.size()-1)*.5)*218,398)
		if "complex" in options:
			centers["complex"]=Vector2((centers.join.x+centers.group.x)*.5,573)
		centers["auto_staff"]=Vector2(512,750)
		return
	for group in [["도서 조회","floor","facets"],["도서 열람","nli","rag","expand"],["사서 전산","sql"]]:
		var roots: Array=group.slice(1).filter(func(k): return k in options)
		if not roots.is_empty(): branches[group[0]]=roots
	var spread := branches.size()==3
	var xs := [512] if branches.size()==1 else [265,750] if branches.size()==2 else [183,535,875]
	var footer := 647 if "top" in options else 738
	var row := 138 if "top" in options else 176
	for i in branches.size():
		var x: int=xs[i]
		match branches.keys()[i]:
			"도서 조회":
				var offset := 72 if spread else 102 if _compact() else 148
				centers["floor"]=Vector2(x-offset,237)
				centers["facets"]=Vector2(x+offset,237)
				centers["topic"]=Vector2(x-offset,237+row)
				centers["match_title"]=Vector2(x+offset,237+row)
				centers["index"]=Vector2(x,237+row*2)
				centers["auto_lookup"]=Vector2(x,footer)
			"도서 열람":
				for j in 3:
					var key: String=["nli","rag","expand"][j]
					if key not in options: continue
					var col := x+(j-1)*(137 if spread else 157)
					centers[key]=Vector2(col,237)
					for child in ["verify","decode"]:
						if child in options and Lab.PARENT[child]==key: centers[child]=Vector2(col,237+row*1.5)
				centers["auto_reading"]=Vector2(x,footer)
			"사서 전산":
				centers["sql"]=Vector2(x,237)
				if has_detail: branch_button=Rect2(x-100,237+row-6,200,73)
				centers["auto_staff"]=Vector2(x,footer)
	if "top" in options:
		centers["top"]=Vector2(393,758)
		centers["beam"]=Vector2(700,758)

func _compact() -> bool:
	return not sql_detail and (branches.size()>1 or "top" in options)

func _present(detail: bool) -> void:
	_layout(detail)
	fresh_nodes=centers.keys().filter(func(k): return k not in Cases.GROUPS and k not in lab.presented)
	if not fresh_nodes.is_empty():
		lab.presented.append_array(fresh_nodes)
		review_changed=true
	reveal=.65 if game.settings.motion and not fresh_nodes.is_empty() else 0.0

func _first() -> String:
	var balance: int=game.jobs.balance_hundredths()
	var first_time := options.filter(func(k): return k not in lab.presented)
	for group in [first_time,options.filter(lab.is_new)]:
		if group.is_empty(): continue
		for key in group:
			if lab.available(key,balance): return key
		return group.front()
	for group in Cases.GROUPS:
		if state.can_buy(game.jobs,group): return group
	for key in options:
		if lab.available(key,balance): return key
	return options.front()

func open_tree(focus := "") -> void:
	if not state.night(game.jobs):
		lock_hint=2.0
		queue_redraw()
		return
	options=lab.visible_keys()
	if options.is_empty(): return
	opened=true
	has_detail=options.any(func(k): return k in Lab.SQL and k!="sql")
	var first := focus if focus!="" else _first()
	# R always opens the overview. D or an explicit prerequisite can drill down.
	if focus=="" and first in Lab.SQL: first="sql"
	_present(first in Lab.SQL and first!="sql")
	if first not in centers: first=centers.keys().front()
	var new_focus := first not in Cases.GROUPS and lab.is_new(first)
	_select(first)
	if new_focus: initial_badge=first
	hot=""
	game.audio.play("move")
	queue_redraw()

func _select(key: String) -> void:
	if key not in centers: return
	initial_badge=""
	selected=key
	if key in Cases.GROUPS:
		preview.clear()
	else:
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
		_select("auto_staff" if selected=="auto_staff" else "sql")
	else:
		opened=false
		preview.clear()
		if review_changed:
			review_changed=false
			game.save()
		game.page.daily.queue_redraw()
	preview.visible=opened and selected not in Cases.GROUPS
	hot=""
	hover(false)
	game.audio.play("move")
	queue_redraw()
	return true

func _active(key: String) -> bool:
	if key in Cases.GROUPS: return key in state.paid_auto
	return key in lab.owned or lab.profile==key

func _locked(key: String) -> bool:
	if key in Cases.GROUPS: return not state.ready(game.jobs,key)
	if lab.gate(key)!="": return true
	if key in Lab.PROFILE:
		return not lab.profile_approved() or (lab.profile!="" and lab.profile!=key)
	return not lab.missing(key).is_empty()

func _can_buy() -> bool:
	if not opened or selected not in centers or not state.night(game.jobs): return false
	if selected in Cases.GROUPS: return state.can_buy(game.jobs,selected)
	return lab.available(selected,game.jobs.balance_hundredths())

func _target_skill() -> String:
	if selected in Cases.GROUPS:
		for key in state.missing(lab,selected):
			if key in options: return key
	return ""

func _primary() -> String:
	if _can_buy(): return "buy"
	if selected in Cases.GROUPS:
		if _active(selected): return "verify_cases"
		if _target_skill()!="": return "prerequisite"
	return ""

func _auto_box(key: String) -> Rect2:
	var width := 258 if branches.size()==3 else 310
	return Rect2(centers[key]-Vector2(width*.5,39),Vector2(width,78))

func _case_rect(index: int) -> Rect2:
	return Rect2(1064,327+index*55,480,47)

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
	if CLOSE.has_point(p): return "close"
	if HELP.has_point(p): return "help"
	if branch_button.has_point(p): return "branch"
	for key in centers:
		var d: Vector2=p-centers[key]
		if key in Cases.GROUPS:
			if _auto_box(key).has_point(p): return key
		elif key in Lab.PROFILE:
			if Rect2(-43,-46,191,92).has_point(d): return key
		elif _compact():
			if Rect2(-40,-38,80,78).has_point(d) or Rect2(-66,40,132,22).has_point(d): return key
		elif absf(d.x)<=49 and absf(d.y)<=49 or absf(d.x)<=83 and d.y>49 and d.y<=80: return key
	if selected in Cases.GROUPS:
		if _active(selected):
			for i in Cases.GROUPS[selected].size():
				if _case_rect(i).has_point(p): return "case/"+Cases.GROUPS[selected][i]
	elif DEMO.has_point(p) or preview.THUMB.has_point(p): return "demo"
	if ACTION.has_point(p): return _primary()
	return ""

func _process(delta: float) -> void:
	if opened and reveal>0:
		reveal=maxf(0.0,reveal-delta)
		queue_redraw()
	if lock_hint>0:
		lock_hint=maxf(0.0,lock_hint-delta)
		if lock_hint==0: queue_redraw()

func _verify_cases(kind := "") -> void:
	if selected not in state.paid_auto or not state.night(game.jobs): return
	var types: Array=Cases.GROUPS[selected]
	if kind not in types:
		kind=state.focus if state.focus in types and state.verified_count(state.focus)<2 else ""
		if kind=="":
			var todo:=types.filter(func(k): return state.verified_count(k)<2)
			kind=types.front() if todo.is_empty() else todo.front()
	state.tab=selected
	state.focus=kind
	game.go("automation")

func _act(key: String, double := false) -> void:
	match key:
		"open":
			open_tree()
			return
		"branch":
			if not has_detail: return
			_present(not sql_detail)
			_select("auto_staff" if selected=="auto_staff" else "sql")
		"close","cancel":
			back()
			return
		"help": help_open=true
		"demo":
			if selected in Cases.GROUPS: return
			preview.expand()
		"prerequisite":
			var target:=_target_skill()
			if target=="": return
			if target not in centers: _present(target in Lab.SQL)
			_select(target)
		"verify_cases":
			_verify_cases()
			return
		"buy":
			if not _can_buy(): return
			confirm=true
		"approve":
			if not confirm: return
			confirm=false
			if selected in Cases.GROUPS:
				if state.buy(game.jobs,selected):
					game.audio.play("receive")
					_verify_cases()
					return
			elif game.jobs.train(selected):
				initial_badge=""
				game.save()
				game.page.daily.queue_redraw()
				feedback="설정을 적용했습니다." if selected in Lab.PROFILE else "연구 완료  ·  다음 임무부터 사용할 수 있어요."
				if game.save_error: feedback="저장하지 못했습니다. 저장 경로를 확인하세요."
				game.audio.play("receive")
				preview.show()
				hot=""
				queue_redraw()
				return
		_:
			if key.begins_with("case/"):
				_verify_cases(key.get_slice("/",1))
				return
			if key not in centers: return
			_select(key)
			if double and _can_buy(): confirm=true
			elif double and key in Cases.GROUPS and _active(key):
				_verify_cases()
				return
	preview.visible=opened and selected not in Cases.GROUPS and not confirm and not help_open
	hot=""
	game.audio.play("move")
	queue_redraw()

func _parents(key: String) -> Array:
	if key not in Cases.GROUPS: return Lab.prerequisites(key)
	if key=="auto_lookup": return ["index"]
	if key=="auto_reading":
		return ["verify" if "verify" in centers else "nli","decode" if "decode" in centers else "rag","expand"]
	if not sql_detail: return ["sql"]
	if "complex" in centers: return ["sort","complete","complex"]
	return ["sort","complete","join","group"]

func _navigate(code: Key, reverse := false) -> void:
	if code==KEY_D and has_detail:
		_act("branch")
		return
	var keys := centers.keys()
	if code==KEY_TAB:
		_act(keys[posmod(keys.find(selected)+(-1 if reverse else 1),keys.size())])
		return
	if code not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: return
	var origin: Vector2=centers[selected]
	var best := ""
	var score := INF
	for target in keys:
		var delta: Vector2=centers[target]-origin
		var distance: float
		if code in [KEY_LEFT,KEY_RIGHT]:
			if delta.x*(-1 if code==KEY_LEFT else 1)<=0 or absf(delta.y)>200: continue
			distance=absf(delta.x)+absf(delta.y)*2
			if (target in Cases.GROUPS)!=(selected in Cases.GROUPS): distance+=900
		else:
			if delta.y*(-1 if code==KEY_UP else 1)<=0: continue
			var linked: bool=target in _parents(selected) or selected in _parents(target)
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
			if not e.echo and e.keycode in [KEY_ENTER,KEY_KP_ENTER]: _act("approve")
		else:
			match e.keycode:
				KEY_F1: _act("help")
				KEY_SPACE: _act("demo")
				KEY_ENTER,KEY_KP_ENTER:
					if not e.echo: _act(_primary())
				_: _navigate(e.keycode,e.shift_pressed)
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

func _entry() -> void:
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

func _draw() -> void:
	if not opened:
		_entry()
		return
	# An opaque page replaces the console, including its top bar and footer.
	draw_rect(FRAME,Color("061528"))
	if preview.active: return
	draw_rect(Rect2(0,108,1024,718),Color("071a30"))
	for x in range(24,1024,32):
		for y in range(126,815,32):
			draw_circle(Vector2(x,y),1,Color("38648645"))
	draw_rect(Rect2(1024,108,576,718),Color("0a1e36"))
	draw_line(Vector2(1024,108),Vector2(1024,826),LINE)
	mark(Vector2(77,62),.83,MINT)
	label("연구 트리",117,62,28,WHITE,bold)
	draw_line(Vector2(251,48),Vector2(251,76),LINE)
	label("TM-0978",273,62,18,SKY,mono)
	if sql_detail: label("/     사서 전산 세부 연구",376,62,18,PALE,bold)
	budget_icon(Vector2(1022,62),MINT)
	label("사용 가능 예산",1049,62,17,PALE)
	label("%.2f P" % (game.jobs.balance_hundredths()/100.0),1164,62,23,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,109)
	var help_color := MINT if hot=="help" or help_open else SKY
	draw_circle(HELP.get_center(),16,help_color,false,1.7,true)
	label("?",HELP.position.x,62,19,help_color,bold,HORIZONTAL_ALIGNMENT_CENTER,48)
	strip(CLOSE,Color("133659") if hot=="close" else Color("0c243e"),9,MINT if hot=="close" else LINE)
	arrow(Vector2(1401,62),MINT,false)
	label("전체 트리" if sql_detail else "콘솔로",1418,62,16,WHITE,bold)
	keycap("Esc","",1496,62,SKY)
	for y in [108,826]: draw_line(Vector2(0,y),Vector2(1600,y),Color(LINE,.8))
	_tree()
	if selected in Cases.GROUPS: _auto_detail()
	else: _detail()
	keycap("← ↑ ↓ →","이동",54,863,SKY)
	keycap("Tab","다음 항목",190,863,SKY)
	keycap("Enter","선택",342,863,SKY)
	if selected not in Cases.GROUPS: keycap("Space","미리보기",467,863,SKY)
	if has_detail: keycap("D","전체 트리" if sql_detail else "전산 세부 연구",650,863,SKY)
	keycap("F1","도움말",872,863,SKY)
	label("솔빛 공공도서관    /    야간 연구",1064,863,16,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,480)
	if help_open: _guide()
	if confirm: _prompt()

func _tree() -> void:
	if sql_detail:
		_sql_tree()
	else:
		_overview()
	for key in centers:
		if key in Cases.GROUPS: _auto_tile(key)
		else: _tile(key,centers[key])
	if not sql_detail and has_detail:
		var color := WHITE if hot=="branch" else MINT
		strip(branch_button,Color("103249"),10,color if hot=="branch" else LINE)
		var p := branch_button.position
		label("전산 세부 연구   ›",p.x+18,p.y+23,17,color,bold)
		keycap("D","",p.x+154,p.y+23,SKY)
		var n: int=Lab.SQL.filter(func(k): return k!="sql" and k in lab.owned).size()
		label("%d / %d 완료" % [n,Lab.SQL.size()-1],p.x,p.y+50,15,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,branch_button.size.x)
		if options.any(func(k): return k in Lab.SQL and k!="sql" and lab.is_new(k)):
			draw_circle(branch_button.end-Vector2(4,branch_button.size.y-4),5,GOLD,true,-1,true)

func _glow(key: String, base: Color) -> Color:
	if reveal<=0 or key not in fresh_nodes: return base
	return base.lerp(WHITE,.75*sin(PI*reveal/.65))

func _down(p: Vector2, color: Color) -> void:
	stroke([p+Vector2(-5,-5),p,p+Vector2(5,-5)],color,2)

func _overview() -> void:
	var compact := _compact()
	var half := 34 if compact else 45
	for title in branches:
		var roots: Array=branches[title]
		var x: float=(centers[roots.front()].x+centers[roots.back()].x)*.5
		var group: String=Cases.LABELS.find_key(title)
		var count: int=state.REQUIRED[group].size()-state.missing(lab,group).size()
		var tint := _glow(roots.front(),MINT if count==state.REQUIRED[group].size() else Color("5296b8"))
		for key in roots:
			var point: Vector2=centers[key]-Vector2(0,half+1)
			stroke([Vector2(x,168),Vector2(x,181),Vector2(point.x,181),point],tint,1.7)
		strip(Rect2(x-90,129,180,40),Color("103452"),20,tint)
		label(title,x-65,149,18,WHITE,bold)
		label("%d/%d" % [count,state.REQUIRED[group].size()],x+23,149,17,MINT if count else SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,41)
	if "floor" in centers:
		var finish: Vector2=centers.index-Vector2(0,half+8)
		var join_y := finish.y-15
		for key in Lab.prerequisites("index"):
			var end: Vector2=centers[key]-Vector2(0,half+8)
			for parent in Lab.prerequisites(key):
				var start: Vector2=centers[parent]+Vector2(0,64 if compact else 81)
				var line := _glow(key,MINT if _active(parent) else LINE)
				if start.x==end.x:
					draw_line(start,end,line,2,true)
					_down(end,line)
				else:
					var bend := start.y+10
					var side: Vector2=centers[key]-Vector2(half+8,0)
					var x := side.x-20
					stroke([start,Vector2(start.x,bend),Vector2(x,bend),Vector2(x,side.y),side],line)
					stroke([side+Vector2(-5,-5),side,side+Vector2(-5,5)],line)
			var bottom: Vector2=centers[key]+Vector2(0,64 if compact else 81)
			stroke([bottom,Vector2(bottom.x,join_y),Vector2(finish.x,join_y)],MINT if _active(key) else LINE)
		var merged := _glow("index",SKY if _locked("index") else MINT)
		draw_circle(Vector2(finish.x,join_y),3.5,merged,true,-1,true)
		draw_line(Vector2(finish.x,join_y),finish,merged,2,true)
		_down(finish,merged)
	for key in ["verify","decode"]:
		if key not in centers: continue
		var parent: String=Lab.PARENT[key]
		var color := _glow(key,MINT if _active(parent) else LINE)
		var end: Vector2=centers[key]-Vector2(0,half+8)
		draw_line(centers[parent]+Vector2(0,64 if compact else 81),end,color,2,true)
		_down(end,color)
	if "top" in centers:
		draw_line(Vector2(54,709),Vector2(972,709),LINE)
		label("하이퍼파라미터",70,743,19,GOLD,bold)
		label("하나 선택" if lab.profile=="" else "선택 완료",70,774,16,SKY)

func _sql_tree() -> void:
	var root: Vector2=centers.sql
	var color := MINT if "sql" in lab.owned else SKY
	for key in centers:
		if key in ["sql","complex","auto_staff"]: continue
		var end: Vector2=centers[key]-Vector2(0,54)
		var line := _glow(key,color)
		stroke([root+Vector2(0,83),Vector2(root.x,316),Vector2(end.x,316),end],line)
		_down(end,line)
	if "complex" in centers:
		var end: Vector2=centers.complex-Vector2(0,54)
		for key in ["join","group"]:
			var point: Vector2=centers[key]+Vector2(0,83)
			stroke([point,Vector2(point.x,500),Vector2(end.x,500)],MINT if _active(key) else LINE)
		var link := _glow("complex",SKY if _locked("complex") else MINT)
		draw_circle(Vector2(end.x,500),4,link,true,-1,true)
		draw_line(Vector2(end.x,500),end,link,2,true)
		_down(end,link)

func _auto_tile(key: String) -> void:
	var rect:=_auto_box(key)
	var center:=rect.get_center()
	var locked:=_locked(key)
	var paid:=_active(key)
	var selected_now:=selected==key
	var enabled: bool=state.can_buy(game.jobs,key)
	var ink:=MINT if paid else SKY if locked else LILAC
	var border:=WHITE if hot==key else ink if selected_now or enabled or paid else LINE
	var end:=Vector2(center.x,rect.position.y-6)
	var join_y:=end.y-15
	for parent in _parents(key):
		if parent not in centers: continue
		var start: Vector2=centers[parent]+Vector2(0,64 if _compact() else 81)
		var path_color:=MINT if _active(parent) else LINE
		if parent=="sql" and has_detail:
			draw_line(start,Vector2(start.x,branch_button.position.y),path_color,2,true)
			start.y=branch_button.end.y
			if not state.missing(lab,key).is_empty(): path_color=LINE
		stroke([start,Vector2(start.x,join_y),Vector2(end.x,join_y)],path_color)
	draw_line(Vector2(end.x,join_y),end,LINE if locked else ink,2,true)
	_down(end,LINE if locked else ink)
	if selected_now: strip(rect.grow(5),Color(ink,.08),17,Color(ink,.32))
	strip(rect,Color("0b203a").lerp(ink,.13 if selected_now or hot==key else .07 if paid or enabled else .02),12,border,3 if selected_now else 1)
	var x:=rect.position.x
	_symbol(key,Vector2(x+35,center.y),ink,.72)
	label(Cases.LABELS[key]+" 자동화",x+66,center.y-13,18,WHITE if not selected_now else ink,bold)
	var status := "잠김" if locked else "연구 가능" if enabled else "예산 부족"
	var summary := "%d P   ·   %s" % [Cases.COST[key]/100,status]
	if paid:
		var count: int=state.count_group(key,state.deployed(game.jobs))
		summary="%d/%d종 배포 완료" % [count,Cases.GROUPS[key].size()] if count==Cases.GROUPS[key].size() else "검증 중   ·   %d/%d종 배포" % [count,Cases.GROUPS[key].size()]
	label(summary,x+66,center.y+14,15,ink)
	if locked: padlock(Vector2(rect.end.x-25,center.y),SKY,.72)
	else: arrow(Vector2(rect.end.x-22,center.y),ink)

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
		var badge := p+(Vector2(-55,-36) if hyper else Vector2(-40,-40) if compact else Vector2(-49,-51))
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
		"auto_lookup","auto_reading","auto_staff":
			for i in 2:
				var angle:=PI*i
				draw_arc(Vector2.ZERO,21,angle-.38,angle+2.35,30,tint,3.2,true)
				var tip:=Vector2.RIGHT.rotated(angle+2.35)*21
				stroke([tip+Vector2(0,10).rotated(angle),tip,tip+Vector2(10,0).rotated(angle)],tint,3)
			stroke([Vector2(-9,0),Vector2(-2,7),Vector2(10,-7)],tint,3.6)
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
	label(item[0],1064,153,17,tint,mono)
	label(Lab.NAMES[selected],1064,208,31,WHITE,bold)
	strip(Rect2(1422,188,122,40),Color(tint,.08),8,Color(tint,.28))
	label(item[1],1422,208,16,tint,bold,HORIZONTAL_ALIGNMENT_CENTER,122)
	strip(preview.THUMB.grow(4),Color("0a2039"),6,Color(tint,.35))
	if confirm or help_open: _symbol(selected,preview.THUMB.get_center(),tint)
	strip(DEMO,Color(tint,.19 if hot=="demo" else .08),10,tint if hot=="demo" else Color(tint,.65))
	draw_colored_polygon(PackedVector2Array([Vector2(1092,581),Vector2(1092,597),Vector2(1105,589)]),tint)
	label("연구 후 미리보기",1121,589,18,tint,bold)
	keycap("Space","",1457,589,tint)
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
	if info=="": info=EFFECT[selected]
	label(info,1064,667,16,PALE,ui_font,HORIZONTAL_ALIGNMENT_LEFT,480)
	_action_button(_caption(),tint)

func _action_button(caption: String, tint: Color) -> void:
	var action:=_primary()
	var enabled:=action!=""
	strip(ACTION,(WHITE if hot==action else tint) if enabled else Color("17334c"),10)
	label(caption,ACTION.position.x,ACTION.get_center().y,19,INK if enabled else SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,ACTION.size.x)

func _requirement(y: int, title: String, amount: String, met: bool) -> void:
	var color := MINT if met else SKY
	var p := Vector2(1080,y)
	draw_circle(p,10,color,met,-1 if met else 1.5,true)
	if met: stroke([p+Vector2(-5,0),p+Vector2(-1,4),p+Vector2(5,-4)],INK,2.2)
	label(title,1107,y,18,WHITE if met else PALE)
	label(amount,1300,y,18,color,bold,HORIZONTAL_ALIGNMENT_RIGHT,239)

func _auto_detail() -> void:
	var name: String=Cases.LABELS[selected]
	var types: Array=Cases.GROUPS[selected]
	var live: Array=state.deployed(game.jobs)
	var paid:=_active(selected)
	var cost: int=Cases.COST[selected]
	var cents: int=game.jobs.balance_hundredths()
	var tint:=MINT if paid else LILAC
	label("최종 연구     /     "+name,1064,153,17,tint,bold)
	label(name+" 자동화",1064,208,30,WHITE,bold)
	_symbol(selected,Vector2(1506,192),tint,1.16)
	label(EFFECT[selected],1064,264,17,PALE)
	var action: String
	if paid:
		var count: int=state.count_group(selected,live)
		label("임무별 검증",1064,302,17,MINT,bold)
		label("%d/%d종 배포" % [count,types.size()],1364,302,17,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,180)
		for i in types.size():
			var rect:=_case_rect(i)
			var kind: String=types[i]
			var done: int=state.verified_count(kind)
			var over:=hot=="case/"+kind
			strip(rect,Color("153b51") if over else Color("102b45"),8,MINT if over else LINE)
			label(Cases.NAMES[kind],1082,rect.get_center().y,17,WHITE,bold)
			label("배포 완료" if kind in live else "%d/2 통과" % done,1300,rect.get_center().y,16,MINT if done==2 else SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,195)
			arrow(Vector2(1520,rect.get_center().y),MINT)
		if types.size()<4:
			var y:=int(_case_rect(types.size()).position.y)+30
			draw_line(Vector2(1064,y),Vector2(1544,y),LINE)
			label("자동 처리",1064,y+38,17,MINT,bold)
			label("판본과 대출 상태가 모두 일치할 때 안내합니다." if selected=="auto_lookup" else "답변의 근거를 원문에서 확인한 경우에만 보냅니다.",1064,y+70,16,PALE)
			label("직접 검토",1064,y+116,17,GOLD,bold)
			label("근거가 부족하거나 기록이 다르면 검토함에 보냅니다.",1064,y+148,16,PALE)
		label("임무를 선택하면 통과한 사례를 다시 볼 수 있습니다." if count==types.size() else "임무마다 두 사례를 통과하면 자동으로 배포됩니다.",1064,693,16,PALE)
		action="검증 결과 보기" if count==types.size() else "사례 검증 계속하기" if types.any(func(k): return state.verified_count(k)>0) else "사례 검증 시작"
	else:
		var missing: Array=state.missing(lab,selected)
		var needed: int=state.REQUIRED[selected].size()
		var shifts: int=mini(state.MIN_SHIFTS,state.closed_days(game.jobs))
		label("연구 조건",1064,338,18,tint,bold)
		draw_line(Vector2(1064,369),Vector2(1544,369),LINE)
		_requirement(404,"근무 완료","%d / %d일" % [shifts,state.MIN_SHIFTS],shifts>=state.MIN_SHIFTS)
		_requirement(468,name+" 연구","%d / %d개" % [needed-missing.size(),needed],missing.is_empty())
		_requirement(532,"연구비","%d P" % (cost/100),cents>=cost)
		draw_line(Vector2(1064,567),Vector2(1544,567),LINE)
		var hint: String="연구를 마치면 임무 %d종의 사례 검증이 열립니다." % types.size()
		var next:=_target_skill()
		if not missing.is_empty():
			var known:=missing.filter(func(k): return k in options)
			var names: Array=known.slice(0,3).map(func(k): return Lab.NAMES[k])
			hint="관련 임무를 접수하면 다음 연구가 열립니다."
			if names:
				hint="남은 연구   ·   "+" / ".join(names)
				if missing.size()>names.size(): hint+=" 외 %d개" % (missing.size()-names.size())
		label(hint,1064,611,16,WHITE,ui_font,HORIZONTAL_ALIGNMENT_LEFT,480)
		label("근거가 불분명한 임무는 직접 검토합니다.",1064,660,16,PALE)
		if next!="": action=Lab.NAMES[next]+" 연구로 이동   →"
		elif not missing.is_empty(): action="관련 임무 접수 후 연구 가능"
		elif shifts<state.MIN_SHIFTS: action="%d일차 폐관 후 연구 가능" % state.MIN_SHIFTS
		elif cents<cost: action="예산이 %.2f P 부족합니다" % ((cost-cents)/100.0)
		else: action="자동화 연구 진행    ·    %d P" % (cost/100)
	_action_button(action,tint)

func _guide_box() -> Rect2:
	return Rect2(940,97,566,373 if "top" in options else 259)

func _guide() -> void:
	var bounds := _guide_box()
	draw_rect(FRAME,Color("0209198a"))
	strip(bounds.grow(5),Color("01091780"),16)
	strip(bounds,Color("102b49"),12,Color("5794b8"))
	budget_icon(Vector2(978,139),MINT)
	label("파라미터 예산  ·  P",1006,139,19,MINT,bold)
	label("연구비는 확정 즉시 차감되며 새 임무부터 기능을 쓸 수 있습니다.",970,176,16,WHITE)
	label("분야별 자동화",970,227,19,LILAC,bold)
	label("10일 근무와 해당 분야 연구를 마치면 자동화를 연구할 수 있어요.",970,263,16,WHITE)
	label("임무별로 두 사례를 통과하면 배포됩니다. 검증은 무료입니다.",970,291,16,WHITE)
	if "top" in options:
		label("하이퍼파라미터   ·   TIAMAT 승인",970,341,19,GOLD,bold)
		label("금색 육각형 중 하나를 예산 차감 없이 선택할 수 있습니다.",970,378,16,WHITE)
		label("이 설정은 자동화 연구에 필요하지 않습니다.",970,406,16,WHITE)
	label("바깥쪽 클릭 또는 Esc로 닫기",970,bounds.end.y-28,14,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,505)

func _prompt() -> void:
	draw_rect(FRAME,Color("010817cc"))
	strip(PROMPT.grow(6),Color("24426b40"),23)
	strip(PROMPT,Color("0c223e"),18,Color("5594b8"))
	var hyper := selected in Lab.PROFILE
	var auto_research := selected in Cases.GROUPS
	var tint := LILAC if auto_research else GOLD if hyper else MINT
	label("설정을 적용하시겠습니까?" if hyper else "연구를 진행하시겠습니까?",563,339,24,WHITE,bold)
	_symbol(selected,Vector2(596,416),tint)
	label(Cases.LABELS[selected]+" 자동화" if auto_research else Lab.NAMES[selected],646,399,20,tint,bold)
	var tip := "TIAMAT 승인  ·  예산 차감 없음"
	var detail := "이번 회차에서 한 번만 선택할 수 있으며 변경할 수 없습니다."
	if not hyper:
		var balance: int=game.jobs.balance_hundredths()
		var cost: int=Cases.COST[selected] if auto_research else Lab.COST[selected]
		tip="%d P 사용    ·    %.2f P  →  %.2f P" % [cost/100,balance/100.0,(balance-cost)/100.0]
		detail="확정 후 임무별로 두 사례를 검증하면 배포됩니다." if auto_research else "확인하면 즉시 예산이 차감되고 연구를 취소할 수 없습니다."
	label(tip,646,435,16,WHITE)
	label(detail,563,479,13 if detail.length()>36 else 15,SKY)
	strip(CANCEL,Color("183858"),10,WHITE if hot=="cancel" else LINE)
	label("돌아가기",563,542,17,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,178)
	strip(APPROVE,WHITE if hot=="approve" else tint,10)
	label("설정 확정" if hyper else "연구 확정",757,542,17,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,280)
