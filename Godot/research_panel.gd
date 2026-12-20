extends "res://view.gd"

const Lab := preload("res://research.gd")
const ENTRY := Rect2(1138,47,116,46)
const BOX := Rect2(138,64,1324,772)
const CLOSE := Rect2(1374,92,48,48)
const HELP := Rect2(1310,92,48,48)
const GUIDE := Rect2(884,150,498,310)
const ACTION := Rect2(968,663,440,58)
const DEMO := Rect2(968,568,440,46)
const PROMPT := Rect2(525,290,550,320)
const CANCEL := Rect2(563,516,178,54)
const APPROVE := Rect2(757,516,280,54)
const SKY := Color("a6c9e8")
const GOLD := Color("ffd395")
const LINE := Color("345779")
const INK := Color("062639")
const KEYS := Lab.TREE + Lab.PROFILE
const CENTERS := [Vector2(403,287),Vector2(608,287),Vector2(403,462),Vector2(608,462),
	Vector2(403,637),Vector2(608,637),Vector2(818,324),Vector2(818,589)]
const DATA := {
	"index":["Inverted Index","제목으로 도서관 전체 검색","제목, 저자, 분류, 서가 번호를 입력해\n원하는 도서를 찾고 해당 서가로 이동합니다.","평면도에서 자료실과 서가를 찾아 목록을 넘깁니다.","‘수평선’ 검색  →  『수평선의 색』의 서가로 이동"],
	"expand":["Query Expansion","관련 표현으로 검색 범위 확장","비슷한 표현을 전관 검색에 포함합니다.\n도서 열람에서도 단서로 대목을 찾을 수 있어요.","‘영화표’가 적힌 자료만 찾습니다.","영화표  →  입장권, 극장, 상영도 함께 검색"],
	"nli":["Natural Language Inference","문장과 출처 비교","초안의 표현과 원문을 대조합니다.\n소장 조회에서는 위치와 대출 기록의 출처를 비교합니다.","원문은 ‘은서가 준에게’  /  초안은 ‘준이 은서에게’","근거 불일치  ·  원문과 초안을 나란히 비교"],
	"verify":["Fact Verification","발송 전 요청 조건 점검","결말 노출, 빠진 대목, 대출 조건 등\n답변 전체에서 놓치기 쉬운 부분을 알려 줍니다.","오늘 빌릴 책으로 관내 열람 자료를 추천했습니다.","검토 알림  ·  관내 열람 전용입니다."],
	"rag":["Retrieval-Augmented Generation","원문을 바탕으로 후보 보완","누락된 칸에 원문과 맞는 후보를 넣을 확률이\n30%가 됩니다. 연구 후 첫 열람 1건은 보장합니다.","원문은 ‘조개껍데기’  /  후보에는 ‘유리구슬’만 있습니다.","보완 예시  ·  ‘조개껍데기를 보냈어요’가 후보에 등장"],
	"decode":["Lexically Constrained Decoding","지정한 낱말로 다시 작성","일반 보완 확률이 60%가 됩니다. 열람 문의당\n한 번, 원문의 단어를 지정해 한 칸을 다시 씁니다.","어떤 물건을 보냈는지 다시 써야 합니다.","‘조개껍데기’ 지정  →  그 말을 넣은 세 문장 생성"],
	"top":["Top-k Retrieval","관련 자료를 최대 세 건까지 참조","직접 열어 본 대목과 도서 기록을 질문과 비교해\n관련도가 높은 자료로 바로 돌아갑니다.","현재 자료만 보면서 앞서 읽은 책을 다시 찾습니다.","k = 3  ·  관련 자료에서 앞서 읽은 대목으로 이동"],
	"beam":["Beam Search","응답 후보 탐색 폭 확대","탐색 폭을 1에서 4로 늘립니다. 누락된 칸의\n보완 확률이 15%p 오릅니다. 첫 후보는 세 개입니다.","생성 연구에 따라 보완 확률은 0%, 30%, 60%입니다.","적용 후 각각 15%, 45%, 75%로 증가합니다."]
}
var lab: Lab
var opened := false
var selected := "index"
var hot := ""
var confirm := false
var help_open := false
var sample := false
var feedback := ""

func start(controller) -> void:
	super.start(controller)
	lab=game.jobs.lab

func _select(key: String) -> void:
	selected=key
	sample=false
	feedback=""

func back() -> bool:
	if not opened: return false
	if confirm: confirm=false
	elif help_open: help_open=false
	else: opened=false
	hot=""
	hover(false)
	game.audio.play("move")
	queue_redraw()
	return true

func _active(key: String) -> bool:
	return key in lab.owned or lab.profile==key

func _locked(key: String) -> bool:
	if key in Lab.PROFILE: return not lab.offered or (lab.profile!="" and lab.profile!=key)
	return key in Lab.PARENT and Lab.PARENT[key] not in lab.owned

func _can_buy() -> bool:
	return lab.available(selected,game.jobs.balance_tenths())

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
	for i in KEYS.size():
		var d: Vector2=p-CENTERS[i]
		if absf(d.x)<=54 and absf(d.y)<=54 or absf(d.x)<=78 and d.y>54 and d.y<=86: return KEYS[i]
	if DEMO.has_point(p): return "demo"
	if _can_buy() and ACTION.has_point(p): return "buy"
	return ""

func _act(key: String, double := false) -> void:
	match key:
		"open":
			opened=true
			_select("index")
			for candidate in KEYS:
				if lab.available(candidate,game.jobs.balance_tenths()):
					_select(candidate)
					break
		"close","cancel":
			back()
			return
		"help": help_open=true
		"demo": sample=not sample
		"buy":
			if not _can_buy(): return
			confirm=true
		"approve":
			if not confirm: return
			confirm=false
			if game.jobs.train(selected):
				sample=true
				game.save()
				feedback="저장하지 못했습니다. 저장 경로를 확인하세요." if game.save_error else "새로 시작하는 문의부터 적용됩니다."
				game.audio.play("receive")
				hot=""
				queue_redraw()
				return
		_:
			if key not in KEYS: return
			_select(key)
			if double and _can_buy(): confirm=true
	hot=""
	game.audio.play("move")
	queue_redraw()

func _navigate(code: Key) -> void:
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
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		hot=_hit(e.position)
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
	if selected in Lab.PROFILE:
		if lab.profile!="": return "‘%s’ 선택 완료" % Lab.NAMES[lab.profile]
		return "설정 선택  ·  예산 차감 없음" if lab.offered else "TIAMAT 승인 대기 중"
	if _locked(selected): return "‘%s’ 연구 필요" % Lab.NAMES[Lab.PARENT[selected]]
	var cost: int=Lab.COST[selected]
	var left: int=game.jobs.balance_tenths()-cost
	if left<0: return "예산이 %.1f P 부족합니다" % (-left/10.0)
	return "연구 진행    ·    %d P" % (cost/10)

func _draw() -> void:
	var c := WHITE if hot=="open" else MINT
	strip(ENTRY,Color("113751") if hot=="open" else Color("092441e8"),12,Color(c,.64))
	var p := Vector2(1168,70)
	for i in 3:
		var v := p+Vector2.UP.rotated(i*TAU/3)*10
		draw_line(p,v,c,1.6,true)
		draw_circle(v,3,c,true,-1,true)
	draw_circle(p,3,c)
	label("연구",1190,70,17,c,bold)
	label("R",1231,69,14,SKY,mono)
	if not opened: return
	draw_rect(FRAME,Color("010817cb"))
	strip(BOX.grow(6),Color("24426b40"),24)
	strip(BOX,Color("081a32"),19,Color("4078a1"))
	mark(Vector2(203,116),.79,MINT)
	label("모델 연구",239,115,25,WHITE,bold)
	label("TM-0000",376,116,17,SKY,mono)
	budget_icon(Vector2(1043,116),MINT)
	label("파라미터 예산",1068,115,BODY,SKY)
	label("%.1f P" % (game.jobs.balance_tenths()/10.0),1173,115,20,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,105)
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
	label("진행 중인 문의는 시작 당시의 모델을 사용합니다.",964,793,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,444)
	if help_open: _guide()
	if confirm: _prompt()

func _tree() -> void:
	label("파라미터",189,199,16,MINT,bold)
	for i in 6:
		strip(Rect2(283+i*18,196,14,6),MINT if i<lab.owned.size() else LINE,3)
	label("%d / 6" % lab.owned.size(),405,199,15,SKY,mono)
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
		var active: bool=Lab.TREE[2*row] in lab.owned
		var line := MINT if active else Color("497da0")
		stroke([Vector2(303,462),Vector2(303,p.y),p-Vector2(50,0)],Color("5b9eb4"),2)
		draw_circle(Vector2(303,p.y),4,MINT if active else SKY,true,-1,true)
		draw_line(p+Vector2(49,0),p+Vector2(155,0),line,2,true)
		arrow(p+Vector2(134,0),line)
		label(["자료 검색","근거 검증","응답 생성"][row],p.x+51,p.y-19,14,SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,103)
	# The company grants one independent choice, never a prerequisite for a paid path.
	draw_dashed_line(Vector2(818,416),Vector2(818,530),Color(GOLD,.6),1.5,5)
	strip(Rect2(759,449,118,34),Color("302d37"),17,Color(GOLD,.56))
	label("선택 완료" if lab.profile!="" else "하나 선택" if lab.offered else "승인 대기",759,465,14,GOLD,bold,HORIZONTAL_ALIGNMENT_CENTER,118)
	for i in KEYS.size(): _tile(KEYS[i],CENTERS[i])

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
	if active:
		var check := p+Vector2(40,-37)
		draw_circle(check,12,tint,true,-1,true)
		stroke([check+Vector2(-5,0),check+Vector2(-1,4),check+Vector2(6,-4)],INK,2.5)
	label(Lab.NAMES[key],p.x-96,p.y+71,16,tint if focus or active else SKY if locked else WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,192)

func _symbol(key: String, p: Vector2, tint: Color) -> void:
	draw_set_transform(p)
	var fill := Color(tint,.20)
	match key:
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
	label(item[1],968,305,18,WHITE,bold)
	var lines: PackedStringArray=item[2].split("\n")
	for i in lines.size(): label(lines[i],968,346+28*i,BODY,SKY)
	strip(Rect2(968,401,440,154),Color("102d49"),12,LINE)
	label("연습  /  적용 후" if sample else "연습  /  적용 전",990,429,15,MINT if sample else GOLD,bold)
	var body: String=item[4 if sample else 3]
	if ui_font.get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>396:
		var cut := body.rfind(" ",body.length()/2+3)
		label(body.left(cut),990,464,16,WHITE)
		label(body.substr(cut+1),990,491,16,WHITE)
	else: label(body,990,477,16,WHITE)
	label("연습은 예산이나 실제 후보를 바꾸지 않습니다.",990,530,14,SKY)
	strip(DEMO,Color("153958") if hot=="demo" else Color("0e2641"),9,tint if hot=="demo" else LINE)
	label("적용 전 보기    Space" if sample else "적용 후 보기    Space",968,590,15,SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,440)
	var info := feedback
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
	label("임무에서 얻은 예산으로 사각형 연구를 진행하세요.",912,253,16,WHITE)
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
	label("연구를 진행하시겠습니까?",563,339,24,WHITE,bold)
	_symbol(selected,Vector2(596,416),tint)
	label(Lab.NAMES[selected],646,399,20,tint,bold)
	var tip := "예산 차감 없음  ·  선택 후에는 변경할 수 없습니다."
	if not hyper:
		var balance: int=game.jobs.balance_tenths()
		var cost: int=Lab.COST[selected]
		tip="%d P 차감    ·    %.1f P  →  %.1f P" % [cost/10,balance/10.0,(balance-cost)/10.0]
	label(tip,646,435,16,WHITE)
	label("확인하면 새로 시작하는 문의부터 적용됩니다.",563,479,15,SKY)
	strip(CANCEL,Color("183858"),10,WHITE if hot=="cancel" else LINE)
	label("취소",563,542,17,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,178)
	strip(APPROVE,WHITE if hot=="approve" else tint,10)
	label("확인",757,542,17,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,280)
