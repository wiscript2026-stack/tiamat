extends "res://view.gd"

const Staff := preload("res://staff_cases.gd")
const Reports := Staff.Reports
const SQL := preload("res://staff_sql.gd")
const Editor := preload("res://staff_editor.gd")
const PANEL := Color("0e2540")
const EDGE := Color("2c4c69")
const SKY := Color("a5c7e1")
const GOLD := Color("ffd295")
const INK := Color("062535")
const TEAL := Color("113e4a")
var task: Dictionary
var d: Dictionary
var editor: Editor
var targets := {}
var hot := ""
var mode := ""
var feedback := ""
var results := {}
var reply := {}
var sources := []
var query_used := ""
var page := 0
var ledger_page := 0
var col_page := 0
var source_page := 0
var inserts := {}

func start(controller) -> void:
	super.start(controller)
	task=game.jobs.current()
	d=game.jobs.note()
	if "sql" in d.skills:
		editor=Editor.new()
		add_child(editor)
		editor.setup(task,d,mono)
		editor.changed.connect(_edited)
		editor.suggestion_changed.connect(queue_redraw)
		editor.execute.connect(execute)
		editor.visible=d.sql_mode
		if d.sql_mode and d.query!="": execute()

func _edited() -> void:
	results={}
	page=0
	col_page=0
	feedback=""
	queue_redraw()

func execute() -> void:
	if not editor or not d.sql_mode or mode!="": return
	d.query=editor.text.left(Staff.MAX_QUERY)
	results=SQL.run(editor.text,task.ledgers,d.skills,game.jobs.lab.visible_keys())
	feedback=results.get("error","")
	page=0
	col_page=0
	if feedback=="":
		query_used=editor.text
		if "complete" in d.skills: game.jobs.lab.recent_query=query_used
		game.audio.play("move")
	else: results={}
	game.save()
	queue_redraw()

func _dialog(next: String) -> void:
	mode=next
	targets.clear()
	if editor: editor.visible=d.sql_mode and mode==""
	hot=""
	queue_redraw()

func review_draft() -> void:
	feedback=""
	_dialog("review")

func back() -> void:
	if mode=="reply" and reply.ended: game.return_to_queue()
	elif mode!="": _dialog("")
	elif editor and editor.has_focus(): editor.release_focus()
	else: game.return_to_queue()

func _hit(p: Vector2) -> String:
	var hit := ""
	for id in targets:
		if targets[id].has_point(p): hit=id
	return hit

func handle(e: InputEvent) -> void:
	if e is InputEventMouse:
		var aim := _hit(e.position)
		if aim!=hot:
			hot=aim
			hover(hot!="")
			queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			if aim!="": _act(aim)
	elif e is InputEventKey and e.pressed and not e.echo:
		if editor and editor.has_focus(): return
		if mode!="":
			if mode=="reply" and e.keycode==KEY_ENTER: back()
			elif mode=="review" and not game.PRACTICE and game.developer and e.keycode in [KEY_ENTER,KEY_KP_ENTER]: _act("send")
			return
		if e.keycode==KEY_R: _act("review")
		if e.keycode in [KEY_LEFT,KEY_RIGHT]:
			_act("table/"+str(posmod(d.ledger+(-1 if e.keycode==KEY_LEFT else 1),task.list.size())))
		if not d.sql_mode:
			var index: int=ledger_page*6+e.keycode-KEY_1
			if e.keycode>=KEY_1 and e.keycode<=KEY_6 and index<task.ledgers[d.table].rows.size():
				_act("pin/"+Staff.ref(d.table,index))
			if e.keycode==KEY_PAGEUP and ledger_page>0: _act("ledgerpage/"+str(ledger_page-1))
			if e.keycode==KEY_PAGEDOWN and (ledger_page+1)*6<task.ledgers[d.table].rows.size(): _act("ledgerpage/"+str(ledger_page+1))

func _act(id: String) -> void:
	if id.begins_with("remove/"): id=id.replace("remove/","pin/")
	if id.begins_with("goto/"):
		d.sql_mode=false
		if editor: editor.hide()
		id=id.replace("goto/","table/")
	var arg := id.substr(id.find("/")+1)
	if id.get_slice("/",0) in ["route","priority","empty","activity","cause","choice"]: feedback=""
	match id.get_slice("/",0):
		"home": game.return_to_queue(); return
		"back": back(); return
		"table":
			ledger_page=0
			d.ledger=int(arg)
			d.table=task.list[d.ledger]
			if editor:
				editor.placeholder_text="SELECT * FROM "+d.table
				editor._suggest()
			feedback=""
		"pin":
			Staff.pin(task,d,arg,query_used if mode=="sources" else "")
			feedback=""
		"ledgerpage": ledger_page=int(arg)
		"subtotal":
			sources=Staff.selected(d,"counts").filter(func(src): return Staff.row(task,src)[2]==arg)
			if sources.is_empty(): return
			source_page=0
			_dialog("subtotal")
		"register": _dialog("register")
		"attach":
			Reports.attach_register(task,d)
			_dialog("")
			feedback="확인한 장부를 보고서에 첨부했습니다."
		"bundle":
			for src in sources:
				if src not in d.pins: Staff.pin(task,d,src,query_used)
			_dialog("")
			feedback="원본 %d건을 고정했습니다. 같은 원본은 한 번만 셉니다." % sources.size()
		"route":
			var src := arg.substr(2)
			if src in d.pins: d.routes[src]=int(arg.left(1))
		"priority":
			if arg in d.pins: d.priority=arg
		"empty":
			if Staff.selected(d,task.staff).is_empty(): d.action=int(arg)
		"activity":
			var group: Array=d[arg.get_slice("/",0)]
			var activity := arg.get_slice("/",1)
			if activity in group: group.erase(activity)
			else: group.append(activity)
		"cause": d.cause=int(arg)
		"choice": d.action=int(arg)
		"more","less": d.action=clampi(maxi(0,d.action)+(1 if id=="more" else -1),0,9)
		"review":
			if Staff.ready(task,d): review_draft()
			elif task.staff in Reports.KINDS: feedback=Reports.pending_step(task,d)
			else: feedback="각 장부에서 근거를 고정하고 판단을 선택하세요."
		"send":
			if mode!="review" or not Staff.ready(task,d): return
			if game.PRACTICE: game.return_to_queue(); return
			reply=game.send_reply()
			_dialog("reply")
		"switch":
			if not editor: return
			d.sql_mode=not d.sql_mode
			editor.visible=d.sql_mode
			feedback=""
			if d.sql_mode and editor.text.is_empty():
				editor.replace_query("SELECT * FROM "+d.table)
		"execute": execute(); return
		"reset_query": editor.replace_query("SELECT * FROM "+d.table)
		"values":
			sources=[]
			for i in task.ledgers[d.table].rows.size(): sources.append(Staff.ref(d.table,i))
			source_page=0
			_dialog("values")
		"put":
			if not editor: return
			var value: String=inserts[id]
			_dialog("")
			editor.put(value)
			return
		"auto": editor.complete()
		"recent": editor.replace_query(game.jobs.lab.recent_query)
		"template":
			_dialog("")
			if editor.text.length()>Staff.MAX_QUERY: feedback="조회문을 줄여 주세요."
			else:
				game.jobs.lab.template=editor.text
				feedback="현재 조회문을 저장했습니다."
		"reuse": _dialog(""); editor.replace_query(game.jobs.lab.template)
		"page": page=int(arg)
		"columns": col_page=int(arg)
		"inspect":
			if results.is_empty() or int(arg)>=results.refs.size(): return
			sources=results.refs[int(arg)]
			source_page=0
			_dialog("sources")
		"sourcepage": source_page=int(arg)
		"tools": _dialog("tools")
		_: return
	game.audio.play("move")
	game.save()
	hot=""
	queue_redraw()

func _button(id: String, box: Rect2, text: String, strong := false, enabled := true, px := 15) -> void:
	if enabled: targets[id]=box
	var over := hot==id and enabled
	var bg := (WHITE if over else MINT) if strong else Color("184357") if over else Color("102d49")
	strip(box,bg if enabled else Color("162f48"),8,MINT if over else EDGE if not strong else Color.TRANSPARENT)
	var ink := (INK if strong else MINT if over else WHITE) if enabled else Color("7e9db6")
	label(text,box.position.x,box.get_center().y,px,ink,bold,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)

func _fit(text: String,x: int,y: int,width: int,px: int,tint: Color,font: Font=null) -> void:
	var face := font if font else ui_font
	while px>12 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px-=1
	if face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		while text.length()>0 and face.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: text=text.left(-1)
		text+="…"
	label(text,x,y,px,tint,face)

func _database(p: Vector2, tint: Color) -> void:
	draw_set_transform(p,0,Vector2(1,.42))
	for i in 3:
		var pos := Vector2(0,23-i*23)
		draw_circle(pos,16,Color("113d50"),true,-1,true)
		draw_arc(pos,16,0,TAU,44,tint,2.6,true)
		if i<2:
			for x in [-16,16]: draw_line(pos+Vector2(x,0),pos+Vector2(x,-23),tint,2,true)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	targets.clear()
	inserts.clear()
	draw_rect(FRAME,Color("06182a"))
	draw_rect(Rect2(0,0,1600,88),Color("0b2239"))
	draw_line(Vector2(0,88),Vector2(1600,88),EDGE)
	_database(Vector2(67,44),MINT)
	label("전산 정보",102,43,24,WHITE,bold)
	draw_line(Vector2(230,26),Vector2(230,62),EDGE)
	label("솔빛 공공도서관",258,44,18,SKY,bold)
	label("TM-0000",418,44,16,SKY,mono)
	draw_circle(Vector2(1212,44),4,MINT)
	label("관내 서버  ·  읽기 전용",1226,44,15,MINT,bold)
	_button("home",Rect2(1392,21,160,46),"연구 트리" if game.PRACTICE else "‹   메인 콘솔")
	strip(Rect2(48,108,1504,100),PANEL,13,EDGE)
	strip(Rect2(48,130,4,56),MINT,2)
	label(task.role,72,140,17,MINT,bold)
	label(task.id,72,174,16,SKY,mono)
	draw_line(Vector2(250,127),Vector2(250,189),EDGE)
	_fit(task.question.replace("\n"," "),276,139,1243,19,WHITE,bold)
	label("업무 기준",276,177,15,GOLD,bold)
	_fit(task.rule,365,177,1150,16,PALE)
	for box in [Rect2(48,230,224,585),Rect2(292,230,809,585),Rect2(1121,230,431,585)]:
		strip(box,PANEL,12,EDGE)
	_sidebar()
	if d.sql_mode: _sql()
	else: _manual()
	_report()
	keycap("Esc","돌아가기",49,855,SKY)
	if d.sql_mode:
		keycap("Ctrl+Enter","조회 실행",188,855,SKY)
		if "complete" in d.skills: keycap("Tab","자동 완성",400,855,SKY)
	else:
		keycap("← →","장부 이동",188,855,SKY)
		keycap("1–6","기록 고정",334,855,SKY)
	keycap("R","보고서 검토",544,855,SKY)
	if feedback!="": _fit(feedback,720,855,830,16,GOLD)
	else: label("연습용 자료" if game.PRACTICE else "일반 모드 전환 시 저장" if game.developer else "조사 내용 자동 저장",1230,855,15,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,320)
	if mode!="":
		targets.clear()
		inserts.clear()
		draw_rect(FRAME,Color("010916ce"))
		if mode=="tools": _tools()
		elif mode=="register": _register()
		elif mode in ["sources","values","subtotal"]: _sources()
		else: _review()

func _sidebar() -> void:
	label("첨부 장부",68,263,18,WHITE,bold)
	label("%02d" % task.list.size(),211,263,16,SKY,mono)
	for i in task.list.size():
		var key: String=task.list[i]
		var tab: Dictionary=task.ledgers[key]
		var box := Rect2(60,294+i*71,200,62)
		var y := box.get_center().y
		var id := "table/"+str(i)
		targets[id]=box
		var picked: bool=d.table==key
		var tint := MINT if picked or id==hot else SKY
		strip(box,TEAL if picked else Color("102e4b"),8,tint if picked or id==hot else EDGE)
		strip(Rect2(75,y-9,20,18),Color.TRANSPARENT,3,tint,2)
		for by in [-3,3]: draw_line(Vector2(76,y+by),Vector2(94,y+by),tint)
		draw_line(Vector2(82,y-8),Vector2(82,y+9),tint)
		label(tab.title,107,y-9 if d.sql_mode else y,16,tint if picked else WHITE,bold)
		if d.sql_mode:
			label(key,107,y+12,14,SKY,mono)
			_insert(Rect2(217,y-15,32,30),"+",key)
		else:
			var count := Staff.selected(d,key).size()
			if task.staff in Reports.KINDS:
				label("%d건" % count,214,y,14,MINT if count else SKY,bold)
			else: label("%d/%d" % [count,tab.need],201,y,15,MINT if count==tab.need else SKY,mono)
	if not d.sql_mode:
		draw_line(Vector2(68,579),Vector2(252,579),EDGE)
		label("조사 순서",68,615,16,MINT,bold)
		var steps := ["장부에서 행 고정","다른 장부와 대조","판단 후 보고서 검토"]
		match task.staff:
			"pickup": steps=["연장 기록 확인","회수할 책 고정","행선지와 순서 지정"]
			"issues": steps=["단독 발행·기한 확인","입고 이력 대조","재배송할 호만 고정"]
			"monthly": steps=["보고 기준 고정","대상 활동의 건수 고정","보고서별 활동 선택"]
		for i in 3:
			label("0"+str(i+1),68,655+i*40,14,SKY,mono)
			label(steps[i],100,655+i*40,15,PALE)
		return
	var tab: Dictionary=task.ledgers[d.table]
	label("열 이름 넣기",68,517,15,SKY,bold)
	for i in tab.cols.size():
		var id := "put/"+str(inserts.size())
		var y: int = 555+i*43
		targets[id]=Rect2(62,y-19,196,38)
		inserts[id]=tab.cols[i]
		if hot==id: strip(targets[id],TEAL,6)
		label(tab.labels[i],68,y,14,WHITE)
		_fit(tab.cols[i],151,y,105,14,MINT,mono)
	_button("values",Rect2(62,757,196,42),"장부에서 값 넣기  ›")

func _manual() -> void:
	var tab: Dictionary=task.ledgers[d.table]
	label(tab.title,316,265,22,WHITE,bold)
	label("%d건" % tab.rows.size(),448,265,16,SKY)
	if editor: _button("switch",Rect2(937,245,141,41),"SQL 조회  ›",true)
	var hint := "행을 눌러 근거를 고정하세요. 다시 누르면 해제됩니다."
	match d.table:
		"pickup": hint="회수할 책을 고정하세요. 대기가 있으면 다음 예약자에게, 없으면 일반 서가로 보냅니다."
		"extensions": hint="신청 중인 연장은 효력이 없습니다. 연장 기록을 고정한 뒤 예약 서가와 비교하세요."
		"issues": hint="재배송을 요청할 호만 고정하세요. 합본과 휴간은 별도 발행되지 않습니다."
		"receipts": hint="보존용 납품 기록  ·  %s까지 수록   /   ‘입고 이력 대조’에서 확인 범위를 첨부하세요." % task.covered_until
		"counts": hint="두 보고서에 쓸 행을 고정하세요. 오른쪽 합계를 누르면 해당 활동의 원본을 볼 수 있습니다."
		"report_rules": hint="보고 기준은 달마다 달라집니다. 해당 월을 고정하세요."
	_fit(hint,316,309,762,15,SKY)
	var widths := []
	match d.table:
		"copies": widths=[120,107,210,145,110]
		"scans": widths=[188,283,220]
		"records": widths=[145,239,139,172]
		"editions": widths=[127,103,166,170,122]
		"pickup": widths=[136,145,148,150,124]
		"extensions","receipts": widths=[190,259,242]
		"issues": widths=[114,184,96,127,180]
		"counts": widths=[163,143,135,140,120]
		"report_rules": widths=[165,157,216,160]
		_: widths=[152,248,147,140]
	strip(Rect2(313,338,766,44),Color("173753"),6)
	var x := 365
	for j in widths.size():
		label(tab.labels[j],x,360,15,SKY,bold)
		x+=widths[j]
	for i in range(ledger_page*6,mini(tab.rows.size(),ledger_page*6+6)):
		var a: Array=tab.rows[i]
		var y: int = 416+60*(i%6)
		var src := Staff.ref(d.table,i)
		var id := "pin/"+src
		var chosen: bool=src in d.pins
		var box := Rect2(313,y-27,766,54)
		targets[id]=box
		strip(box,TEAL if chosen else Color("15364f") if hot==id else Color("0a2036"),7,MINT if chosen else EDGE if hot==id else Color.TRANSPARENT)
		strip(Rect2(328,y-10,20,20),MINT if chosen else Color.TRANSPARENT,5,MINT if chosen else EDGE)
		if chosen: stroke([Vector2(332,y),Vector2(337,y+5),Vector2(344,y-5)],INK)
		else: label(str(i%6+1),328,y,13,SKY,mono,HORIZONTAL_ALIGNMENT_CENTER,20)
		x=365
		for j in widths.size():
			var tint := MINT if chosen else SKY if j==0 else WHITE
			_fit(str(a[j]) if a[j]!=null else "기록 없음",x,y,widths[j]-10,17,tint,mono if j==0 else ui_font)
			x+=widths[j]
	draw_line(Vector2(316,757),Vector2(1077,757),EDGE)
	label("기준 시각    %s   09:30" % Reports.as_of(task).replace("-","."),316,785,14,SKY)
	if tab.rows.size()>6:
		_button("ledgerpage/"+str(ledger_page-1),Rect2(835,765,71,36),"‹ 이전",false,ledger_page>0)
		label("%d / %d" % [ledger_page+1,ceili(tab.rows.size()/6.0)],906,783,14,SKY,mono,HORIZONTAL_ALIGNMENT_CENTER,100)
		_button("ledgerpage/"+str(ledger_page+1),Rect2(1006,765,71,36),"다음 ›",false,(ledger_page+1)*6<tab.rows.size())
	elif task.staff in Reports.KINDS:
		label("고정한 기록  %d건" % Staff.selected(d,d.table).size(),777,785,15,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,297)
	else: label("이 장부에서 %d건 선택" % tab.need,777,785,15,GOLD,bold,HORIZONTAL_ALIGNMENT_RIGHT,297)

func _insert(box: Rect2, caption: String, value: String) -> void:
	var id := "put/"+str(inserts.size())
	inserts[id]=value
	_button(id,box,caption,false,true,14)

func _sql() -> void:
	label("SQL 조회",314,254,18,MINT,bold)
	if "complete" in d.skills:
		if editor.suggestion!="":
			_button("auto",Rect2(446,238,228,32),editor.suggestion+"   ·   Tab",false,true,14)
		else: _button("recent",Rect2(446,238,126,32),"최근 조회문",false,game.jobs.lab.recent_query!="",14)
	_button("switch",Rect2(930,238,149,32),"장부로 돌아가기",false,true,14)
	_button("reset_query",Rect2(314,398,117,37),"새 조회문",false,true,14)
	_insert(Rect2(441,398,96,37),"조건 추가"," WHERE ")
	_button("tools",Rect2(547,398,110,37),"작성 도구",false,true,14)
	_button("execute",Rect2(864,398,215,37),"조회 실행   Ctrl+Enter",true)
	if results.is_empty():
		_database(Vector2(697,564),MINT if feedback=="" else GOLD)
		label("조회 결과" if feedback=="" else "조회문을 확인하세요",314,615,19,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,765)
		if feedback!="": _fit(feedback,344,659,700,16,GOLD)
		else:
			label("왼쪽에서 장부와 열을 선택하거나 직접 질의문을 입력하세요.",314,659,16,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,765)
			label("조회 실행은 보고서를 전송하지 않습니다.",314,694,15,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,765)
		return
	var count: int=results.rows.size()
	label("조회 결과   %d건" % count,315,465,16,WHITE,bold)
	label("행을 눌러 원본 기록 보기",493,465,14,SKY)
	var ncols: int=results.cols.size()
	if ncols>5:
		_button("columns/"+str(col_page-1),Rect2(915,449,76,32),"‹ 이전 열",false,col_page>0,14)
		_button("columns/"+str(col_page+1),Rect2(1000,449,78,32),"다음 열 ›",false,(col_page+1)*5<ncols,14)
	var w := 764/mini(ncols-col_page*5,5)
	strip(Rect2(314,488,764,38),Color("183953"),5)
	for j in range(5*col_page,mini(ncols,5*col_page+5)):
		_fit(results.cols[j],324+(j%5)*w,507,w-14,15,SKY,mono)
	for i in range(page*5,mini(count,page*5+5)):
		var y := 550+44*(i%5)
		var id := "inspect/"+str(i)
		var box := Rect2(314,y-20,764,40)
		if not results.refs[i].is_empty(): targets[id]=box
		strip(box,TEAL if hot==id else Color("0a2036"),5,MINT if hot==id else Color.TRANSPARENT)
		for j in range(5*col_page,mini(ncols,5*col_page+5)):
			var value = results.rows[i][j]
			_fit(str(value) if value!=null else "NULL",324+(j%5)*w,y,w-14,16,WHITE)
	if count==0: label("이 조건에 맞는 기록이 없습니다.",314,626,17,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,764)
	label("기준 시각    %s   09:30" % Reports.as_of(task).replace("-","."),316,782,14,SKY)
	if count>5:
		_button("page/"+str(page-1),Rect2(886,765,55,36),"‹",false,page>0)
		label("%d / %d" % [page+1,ceili(count/5.0)],941,783,14,SKY,mono,HORIZONTAL_ALIGNMENT_CENTER,82)
		_button("page/"+str(page+1),Rect2(1023,765,55,36),"›",false,(page+1)*5<count)

func _list_report() -> void:
	var pickup: bool=task.staff=="pickup"
	var entries := Staff.selected(d,task.staff)
	var other: String=task.list[1]
	var linked := Staff.selected(d,other).size()
	label("회수 대상과 행선지" if pickup else "재배송 요청",1146,320,16,WHITE,bold)
	label("%d건" % entries.size(),1427,320,15,MINT,bold,HORIZONTAL_ALIGNMENT_RIGHT,100)
	if entries.is_empty():
		strip(Rect2(1145,352,382,204),Color("0a2036"),10,EDGE)
		_database(Vector2(1336,408),SKY)
		var prompt := "예약 서가에서 회수할 책을 고르세요." if pickup else "발행 예정표에서 요청할 호를 고르세요."
		if d.action>0: prompt=Staff.recommendation(task,d)
		label(prompt,1145,473,16,MINT if d.action>0 else WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,382)
		label("행을 고정하면 이곳에 표시됩니다.",1145,509,14,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,382)
	for i in entries.size():
		var src: String=entries[i]
		var a := Staff.row(task,src)
		var y := 342+i*42
		strip(Rect2(1145,y,382,38),Color("0a2036"),7)
		if pickup:
			label(a[1],1153,y+19,15,WHITE,mono)
			for j in 2:
				_button("route/"+str(j)+"/"+src,Rect2(1215+86*j,y+2,81,34),Reports.ROUTES[j],d.routes.get(src)==j,true,14)
			_button("priority/"+src,Rect2(1390,y+2,83,34),"우선 처리" if d.priority==src else "우선",d.priority==src,true,14)
		else:
			label(a[0],1157,y+19,16,MINT,mono)
			label("%s  ·  %s" % [a[1],a[2]],1223,y+19,16,WHITE,bold)
		_button("remove/"+src,Rect2(1484,y+2,40,34),"×",false,true,18)
	if pickup:
		_button("empty/1",Rect2(1145,603,382,38),"오늘 회수 없음",d.action==1,entries.is_empty())
	else:
		_button("empty/1",Rect2(1145,603,186,38),"문의할 호 없음",d.action==1,entries.is_empty())
		_button("empty/2",Rect2(1341,603,186,38),"동기화 후 확인",d.action==2,entries.is_empty())
	var attached: bool=linked==task.ledgers[other].rows.size() if pickup else d.scope
	var info := "연장 기록  %d건 고정" % linked if pickup else "보존용 입고 장부  ·  %s까지" % task.covered_until
	label(info,1146,665,15,MINT if attached else SKY,bold)
	var title := "연장 기록" if pickup else "입고 이력"
	_button("register",Rect2(1145,686,382,43),title+("   ·   첨부 완료   ›" if attached else " 대조   ›"),not attached and entries.size()>0)

func _monthly_report() -> void:
	var rules := Staff.selected(d,"report_rules")
	var sums := Reports.totals(task,d)
	label("보고 기준",1146,321,15,WHITE,bold)
	if rules.is_empty():
		_button("goto/1",Rect2(1248,305,279,33),"＋  기준표에서 월 선택",false,true,14)
	else:
		var a := Staff.row(task,rules.front())
		_button("remove/"+rules.front(),Rect2(1232,304,295,34),"%s   ·   월보 %s      ×" % [a[0],a[2]],false,true,14)
	label("고정한 활동별 합계",1146,368,14,SKY,bold)
	label("대출대",1323,368,14,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,96)
	label("월보",1428,368,14,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,96)
	for i in 3:
		var activity: String=Reports.ACTIVITIES[i]
		var y := 389+i*41
		var id := "subtotal/"+activity
		if sums[activity]>0:
			targets[id]=Rect2(1145,y,165,35)
			strip(targets[id],TEAL if hot==id else Color("0a2036"),7, MINT if hot==id else EDGE)
			arrow(Vector2(1295,y+17),SKY,true)
		label(activity,1154,y+17,15,WHITE,bold)
		label("%d건" % sums[activity],1200,y+17,16,MINT if sums[activity] else SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,75)
		for j in 2:
			var key: String=["desk","month"][j]
			var picked: bool=activity in d[key]
			_button("activity/"+key+"/"+activity,Rect2(1323+j*105,y,96,35),"포함" if picked else "제외",picked,true,14)
	strip(Rect2(1145,518,382,43),TEAL,7)
	label("보고 수치",1157,539,15,WHITE,bold)
	for j in 2:
		label("%d건" % sums[["desk","month"][j]],1323+j*105,539,17,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,96)
	label("마감표와 초안 비교",1146,584,15,WHITE,bold)
	for i in 4:
		_button("cause/"+str(i),Rect2(1145+(i%2)*196,604+(i/2)*38,186,33),Reports.CAUSES[i],d.cause==i,true,14)
	for i in 2:
		_button("choice/"+str(i),Rect2(1145+i*196,694,186,38),Reports.SEND[i],d.action==i)

func _register() -> void:
	var pickup: bool=task.staff=="pickup"
	var key: String=task.list[1]
	var tab: Dictionary=task.ledgers[key]
	var sub := "09:30 기준 전체 연장 기록입니다. 승인된 경우에만 원래 만료 시각 대신 연장 기한을 적용하세요."
	if not pickup: sub="보존용 납품 전체 이력  ·  %s까지 수록   /   오늘  %s" % [task.covered_until,Reports.as_of(task)]
	_sheet(tab.title+" 대조",sub)
	label("예약 서가 번호" if pickup else "구독 발행번호",402,290,15,SKY,bold)
	var ids := []
	for a in task.ledgers[task.list[0]].rows: ids.append(a[0])
	ids.sort()
	label("    ".join(ids),560,290,17,WHITE,mono)
	for i in tab.rows.size():
		var y: int=329+i*56
		var src := Staff.ref(key,i)
		strip(Rect2(400,y,796,48),Color("102f4c"),8)
		label(Staff.describe(task,src),420,y+24,17,WHITE)
		if src in d.pins: label("고정됨",1100,y+24,15,MINT,bold)
	label("전체 기록을 첨부합니다. 회수할 책은 예약 서가에서 고르세요." if pickup else "위 발행번호와 수록 기한을 함께 기록합니다. 반송 후 입고된 호도 확인하세요.",401,648,16,SKY)
	_button("attach",Rect2(401,691,796,49),"연장 기록 모두 첨부" if pickup else "입고 이력과 확인 범위 첨부",true,true,17)

func _report_summary() -> void:
	var lines := []
	if task.staff=="monthly":
		var rule := Staff.row(task,Staff.selected(d,"report_rules")[0])
		lines.append(["근거",rule[0]+" 기준표   ·   창구 기록 %d건" % Staff.selected(d,"counts").size()])
		lines.append(["대출대"," + ".join(d.desk)])
		lines.append(["월보"," + ".join(d.month)])
		lines.append(["초안 비교",Reports.CAUSES[d.cause]])
	elif task.staff=="pickup":
		for route in 2:
			var ids := []
			for src in d.routes:
				if d.routes[src]==route: ids.append(Staff.row(task,src)[1])
			lines.append([Reports.ROUTES[route],",  ".join(ids) if ids else "없음"])
		lines.append(["연장 기록","%d건 첨부" % Staff.selected(d,"extensions").size()])
	else:
		var ids := []
		for src in Staff.selected(d,"issues"): ids.append(Staff.row(task,src)[0])
		lines.append(["요청할 호",",  ".join(ids) if ids else "없음"])
		lines.append(["확인 범위","보존용 구독 전체  ·  %s까지" % task.covered_until])
		lines.append(["입고 이력","%d건 첨부" % Staff.selected(d,"receipts").size()])
	for i in lines.size():
		label(lines[i][0],462,304+i*40,15,SKY,bold)
		_fit(lines[i][1],603,304+i*40,530,17,WHITE)

func _report() -> void:
	label("보고서",1146,264,21,WHITE,bold)
	_fit(task.title if task.staff in Reports.KINDS else "『"+task.title+"』",1250,264,275,17,SKY,bold)
	draw_line(Vector2(1145,296),Vector2(1527,296),EDGE)
	if task.staff=="monthly": _monthly_report()
	elif task.staff in ["pickup","issues"]: _list_report()
	else: _book_report()
	_button("review",Rect2(1145,749,382,47),"보고서 검토",Staff.ready(task,d),true,17)

func _book_report() -> void:
	var y := 319
	for key in task.list:
		var tab: Dictionary=task.ledgers[key]
		var selected := Staff.selected(d,key)
		label(tab.title,1147,y,15,MINT if selected.size()==tab.need else SKY,bold)
		label("%d / %d" % [selected.size(),tab.need],1430,y,14,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,96)
		for i in tab.need:
			var box := Rect2(1145,y+17,382,38)
			if selected.size()>i:
				var src: String=selected[i]
				targets["remove/"+src]=box
				strip(box,TEAL,7,MINT if hot=="remove/"+src else Color("24616b"))
				_fit(Staff.describe(task,src),1157,y+36,334,15,WHITE)
				label("×",1498,y+36,20,MINT,bold)
			else:
				var id := "goto/"+str(task.list.find(key))
				targets[id]=box
				strip(box,Color("0a2036"),7,EDGE)
				label("＋   기록 선택",1158,y+36,14,SKY if hot!=id else MINT)
			y+=42
		y+=38
	label("추가 구입 수량" if task.staff=="buy" else "조치 제안",1146,582,16,WHITE,bold)
	if task.staff=="buy":
		_button("less",Rect2(1145,611,68,54),"−",false,d.action!=0,21)
		_button("more",Rect2(1459,611,68,54),"+",false,d.action<9,21)
		label("선택 대기" if d.action<0 else "%d 권" % d.action,1215,638,22,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,241)
		_button("choice/0",Rect2(1145,677,382,39),"추가 구입 없음   ·   0권")
	else:
		for i in task.choices.size():
			var id := "choice/"+str(i)
			var box := Rect2(1145,604+43*i,382,37)
			targets[id]=box
			var chosen: bool=d.action==i
			strip(box,TEAL if chosen else Color("0a2036"),7,MINT if chosen or hot==id else EDGE)
			draw_circle(box.position+Vector2(20,18),6,MINT if chosen else SKY,chosen,-1 if chosen else 1.3,true)
			label(task.choices[i],1185,box.get_center().y,15,MINT if chosen else WHITE)

func _review() -> void:
	strip(Rect2(423,155,754,590),PANEL,19,EDGE)
	if mode=="reply":
		reply_heading(reply,462,206,676)
	else: label("보고서 검토",462,206,24,WHITE,bold)
	label(task.role+"     /     "+task.id,462,255,16,MINT,bold)
	label(task.title if task.staff in Reports.KINDS else "『"+task.title+"』",710,255,18,WHITE,bold)
	var y := 304
	if task.staff in Reports.KINDS: _report_summary()
	else:
		for key in task.list:
			for src in Staff.selected(d,key):
				label(task.ledgers[key].title,462,y,15,SKY,bold)
				label(Staff.describe(task,src),603,y,16,WHITE)
				if d.pins[src]!="": label("SQL",1080,y,14,MINT,mono)
				y+=40
	draw_line(Vector2(462,459),Vector2(1138,459),EDGE)
	label("판단",462,498,16,SKY,bold)
	label(Staff.recommendation(task,d),603,498,18,GOLD,bold)
	if mode=="reply":
		_fit(reply.reply,462,555,676,17,WHITE)
		if reply.ended: budget_receipt(Rect2(462,589,676,44))
		_button("back",Rect2(462,654,676,53),"메인 콘솔로 돌아가기" if reply.ended else "장부 다시 확인",true)
	else:
		label("검토 의견만 전송합니다. 원본 장부와 소장 상태는 바뀌지 않습니다.",462,574,16,SKY)
		_button("back",Rect2(462,649,224,53),"돌아가기")
		_button("send",Rect2(700,649,438,53),"미리보기 종료" if game.PRACTICE else "사서에게 전송    Enter" if game.developer else "사서에게 전송",true)

func _sheet(title: String,sub: String) -> void:
	strip(Rect2(364,121,872,658),PANEL,18,EDGE)
	label(title,401,170,24,WHITE,bold)
	_button("back",Rect2(1083,149,114,43),"돌아가기")
	_fit(sub.replace("\n"," "),401,222,796,16,SKY)
	draw_line(Vector2(401,257),Vector2(1197,257),EDGE)

func _sources() -> void:
	if mode=="sources": _sheet("원본 기록   ·   %d건" % sources.size(),query_used)
	elif mode=="subtotal":
		var activity: String=Staff.row(task,sources[0])[2]
		_sheet("창구별 집계   ·   "+activity,"현재 합계   %d건     /     기준월, 활동, 처리 상태와 수량을 확인하세요." % Reports.totals(task,d)[activity])
	else: _sheet("장부에서 값 넣기   ·   "+task.ledgers[d.table].title,"    /    ".join(task.ledgers[d.table].labels))
	label("행을 눌러 합계에서 빼거나 다시 포함하세요." if mode=="subtotal" else "행을 눌러 보고서에 고정하거나, 값을 눌러 조회문에 넣으세요.",401,290,15,GOLD)
	if mode=="sources" and task.staff in Reports.KINDS and sources.size()>1 and sources.all(func(src): return src.begins_with("counts/") or task.staff!="monthly"):
		_button("bundle",Rect2(979,269,217,41),"원본 %d건 모두 고정" % sources.size(),true)
	for i in range(source_page*4,mini(sources.size(),source_page*4+4)):
		var src: String=sources[i]
		var key := src.get_slice("/",0)
		var y := 323+i%4*(64 if mode=="subtotal" else 92)
		var id := "pin/"+src
		targets[id]=Rect2(400,y,796,40)
		strip(targets[id],TEAL if d.pins.has(src) else Color("102f4c"),7,MINT if d.pins.has(src) or id==hot else EDGE)
		label(task.ledgers[key].title,417,y+20,15,SKY,bold)
		label(Staff.describe(task,src),562,y+20,16,WHITE)
		label("고정 해제" if src in d.pins else "＋  고정",1094,y+20,15,MINT,bold)
		if mode=="subtotal": continue
		var x := 401
		for value in Staff.row(task,src):
			var sql_value := "NULL" if value==null else str(value) if value is int else "'"+str(value).replace("'","''")+"'"
			var caption := str(value) if value!=null else "NULL"
			var width := mini(220,ceili(ui_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+29)
			_insert(Rect2(x,y+44,width,32),caption,sql_value)
			x+=width+8
	if sources.size()>4:
		_button("sourcepage/"+str(source_page-1),Rect2(695,708,90,40),"‹ 이전",false,source_page>0)
		_button("sourcepage/"+str(source_page+1),Rect2(799,708,90,40),"다음 ›",false,(source_page+1)*4<sources.size())

func _tools() -> void:
	_sheet("조회 도구   ·   "+d.table,"왼쪽 장부의 열 이름과 아래 구문을 눌러 커서 위치에 넣으세요.   /   문자열은 작은따옴표로 감쌉니다.")
	var y := 287
	var lines := [["기본",["SELECT "," FROM "," WHERE "," = "," AND "," IS NULL"," AS "]]]
	if "sort" in d.skills: lines.append(["조건·정렬",[" OR "," IN ("," LIKE "," BETWEEN "," ORDER BY "," DESC "," LIMIT 1"]])
	if "sort" in d.skills and d.table=="scans": lines.append(["최신 1건",[" ORDER BY scanned_at DESC LIMIT 1"]])
	if "join" in d.skills:
		for other in task.list:
			if d.table==other: continue
			var field: String=task.ledgers[d.table].cols[0]
			if field not in task.ledgers[other].cols: continue
			var clause: String=" JOIN "+other+" ON "+d.table+"."+field+" = "+other+"."+field
			lines.append(["연결 · "+field,[clause]])
			if task.staff in ["pickup","issues"]:
				lines.append(["왼쪽 기준",[" LEFT"+clause]])
	if "group" in d.skills:
		lines.append(["집계",["COUNT(*)","SUM(","MAX(","MIN(","DISTINCT "," GROUP BY "," HAVING "]])
	if "complex" in d.skills:
		lines.append(["복합",["WITH "," EXISTS ("," NOT EXISTS (","CASE WHEN "," THEN "," ELSE "," END"]])
	for line in lines:
		_fit(line[0],400,y+19,131,15,MINT,bold)
		var x := 536
		for value in line[1]:
			var width := ceili(bold.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+18
			_insert(Rect2(x,y,width,38),value,value)
			x+=width+6
		y+=55
	if "complex" in d.skills:
		_button("template",Rect2(400,693,241,46),"현재 조회문 저장",false,editor.text!="")
		_button("reuse",Rect2(654,693,241,46),"저장한 조회문 열기",false,game.jobs.lab.template!="")
