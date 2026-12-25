extends "res://book_view.gd"

const PAPER := Color("f8f5e9")
const LETTER := Color("163347")
const INK_LIGHT := Color("526e78")
const TEAL := Color("0b7165")
const BORDER := Color("b5c8bd")
const HOME := Rect2(1380,20,172,46)
const MAP := Rect2(601,12,134,68)
const SHELF := Rect2(832,242,126,44)
const TOOLS := Rect2(48,627,287,48)
const REVIEW := Rect2(1332,758,220,64)
const POPUP := Rect2(406,132,788,636)
const EDIT := Rect2(446,674,157,56)
const CHECK := Rect2(615,674,275,56)
const SEND := Rect2(902,674,252,56)
const NEXT := Rect2(446,674,708,56)

var tools := preload("res://workbench.gd").new()
var task: Dictionary
var data: Dictionary
var pages: Array[String] = []
var book_rows: Array[String] = []
var pool: Array[int] = []
var hot := ""
var mode := "read"
var result := {}
var targets := {}

func start(controller) -> void:
	super.start(controller)
	task=game.jobs.current()
	data=game.jobs.note()
	add_child(tools)
	tools.start(controller)
	var previous := ""
	for page in task.pages:
		var book := Texts.shelf(page)
		if task.kind==3 or book!=previous: book_rows.append(page)
		previous=book
	_refresh()

func _book() -> String:
	return Texts.shelf(data.page)

func _hidden_ending() -> bool:
	return Texts.ending(data.page) and not data.unfolded

func _book_box(i: int) -> Rect2:
	return Rect2(48,269+i*87,287,79)

func _source_box(i: int) -> Rect2:
	return Rect2(380,334+i*132,590,126 if pages.size()>1 else 251)

func _option_box(i: int) -> Rect2:
	return Rect2(1034,316+i*(90 if pool.size()==4 else 111),494,81 if pool.size()==4 else 100)

func _draft_box(i: int) -> Rect2:
	return Rect2(48+615*i,739,598,118)

func _remove_box(i: int) -> Rect2:
	return Rect2(594+615*i,744,44,40)

func _refresh(focus := "") -> void:
	hot=focus
	tools.visible=mode=="read"
	if mode=="read" and not _hidden_ending(): game.jobs.lab.visit(data,data.page)
	hover(false)
	targets.clear()
	pages=Texts.pages_for(task,_book())
	if task.kind==3: pages.assign([data.page])
	pool=Rules.choices(data,data.page,data.slot)
	if mode=="read":
		for i in book_rows.size(): targets["book"+str(i)]=_book_box(i)
		for i in pages.size(): targets["page"+str(i)]=_source_box(i)
		if _hidden_ending():
			targets["unfold"]=TOOLS
		else:
			for i in pool.size(): targets["pick"+str(i)]=_option_box(i)
		for i in 2:
			if data.picks[i]>=0: targets["clear"+str(i)]=_remove_box(i)
			targets["slot"+str(i)]=_draft_box(i)
		if (task.kind==2 and not data.questioned) or (task.kind==4 and _book() not in data.checked):
			targets["tool"]=TOOLS
		if Rules.count(data)>0: targets["review"]=REVIEW
		targets["shelf"]=SHELF
		targets["map"]=MAP
		targets["home"]=HOME
	elif mode=="review":
		targets["edit"]=EDIT
		if game.jobs.lab.can_extract(data) and Rules.count(data)==2: targets["check"]=CHECK
		targets["send"]=SEND
	else:
		targets["next"]=NEXT
	queue_redraw()

func back() -> void:
	if tools.close(): return
	if mode=="read" or result.get("ended",false):
		game.return_to_queue()
		return
	mode="read"
	result={}
	game.audio.play("move")
	_refresh()

func _map() -> void:
	for f in Catalog.FLOORS.size():
		var rooms: Array = Catalog.FLOORS[f].rooms
		for j in rooms.size():
			if Catalog.stack(_book()) in rooms[j].shelves:
				data.floor=f
				data.area=j
				data.shelf=_book()
				game.go("library")
				return

func _open_slot(i: int) -> void:
	data.slot=i
	if data.picks[i]>=0: data.page=data.sources[i]

func review_draft(focus := "send") -> void:
	tools.close()
	result={}
	mode="review"
	game.save()
	game.audio.play("receive")
	_refresh(focus)

func _act(key: String) -> void:
	if not targets.has(key): return
	var sound := "move"
	var focus := ""
	match key:
		"home":
			game.return_to_queue()
			return
		"map","shelf":
			_map()
			return
		"review":
			review_draft("edit")
			return
		"send":
			if game.PRACTICE:
				game.return_to_queue()
				return
			result=game.send_reply()
			mode="result"
			focus="next"
			sound="open" if result.score==100 else "receive"
		"check":
			if not game.jobs.reanalyze(): return
			mode="consult"
			focus="next"
			sound="receive"
		"edit","next":
			back()
			return
		"unfold": data.unfolded=true
		"tool":
			if task.kind==2: data.questioned=true
			elif task.kind==4:
				data.checked.append(_book())
				game.jobs.lab.visit(data,_book())
			sound="receive"
		_:
			var i := key.right(1).to_int()
			if key.begins_with("book"):
				data.page=book_rows[i]
			elif key.begins_with("page"):
				data.page=pages[i]
			elif key.begins_with("slot"):
				_open_slot(i)
			elif key.begins_with("clear"):
				data.sources[i]=""
				data.picks[i]=-1
				data.slot=i
			elif key.begins_with("pick"):
				Rules.pick(data,pool[i])
				sound="send"
	game.save()
	game.audio.play(sound)
	_refresh(focus)

func _point(p: Vector2) -> void:
	var next := ""
	for k in targets:
		if targets[k].has_point(p):
			next=k
			break
	if hot!=next:
		hot=next
		queue_redraw()
	hover(hot!="")

func _step(step: int) -> void:
	var keys := targets.keys()
	var index := keys.find(hot)
	hot=keys[posmod(index+step,keys.size())] if index>=0 else keys[0]
	hover(false)
	queue_redraw()

func handle(e: InputEvent) -> void:
	if mode=="read" and tools.input_event(e): return
	if e is InputEventMouseMotion:
		_point(e.position)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_RIGHT:
			back()
		elif e.button_index==MOUSE_BUTTON_LEFT:
			_point(e.position)
			if mode=="review" and not _popup().has_point(e.position): back()
			else: _act(hot)
		elif mode=="read" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_next_page(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif e is InputEventKey and e.pressed:
		if e.keycode==KEY_TAB:
			_step(-1 if e.shift_pressed else 1)
		elif e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			if hot=="": _step(1)
			else: _act(hot)
		elif mode=="read":
			match e.keycode:
				KEY_1,KEY_2,KEY_3,KEY_4: _act("pick"+str(e.keycode-KEY_1))
				KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN: _next_page(-1 if e.keycode in [KEY_UP,KEY_PAGEUP] else 1)
				KEY_LEFT,KEY_RIGHT: _act("slot"+str(0 if e.keycode==KEY_LEFT else 1))
				KEY_R: _act("review")
				KEY_D: _act("unfold" if _hidden_ending() else "tool")
				KEY_DELETE,KEY_BACKSPACE: _act("clear"+str(data.slot))
		elif e.keycode in [KEY_LEFT,KEY_RIGHT]: _step(-1 if e.keycode==KEY_LEFT else 1)

func _next_page(step: int) -> void:
	var i: int=posmod(task.pages.find(data.page)+step,task.pages.size())
	data.page=task.pages[i]
	game.audio.play("move")
	game.save()
	_refresh()

# Wrap Korean on spaces, keeping Korean punctuation with its word.
func wrap_lines(s: String, width: float, px: int, face: Font) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in s.split("\n"):
		var line := ""
		for word in paragraph.split(" ",false):
			var candidate := word if line=="" else line+" "+word
			if line!="" and face.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
				lines.append(line)
				line=word
			else: line=candidate
		lines.append(line)
	return lines

func _text(s: String, x: int, y: int, width: int, size: int, color: Color, spacing: int, center := false, face: Font = null) -> void:
	if not face: face=ui_font
	var lines := wrap_lines(s,width,size,face)
	var top := y-spacing*(lines.size()-1)*.5 if center else float(y)
	for i in lines.size(): label(lines[i],x,top+spacing*i,size,color,face)

func _button(key: String, box: Rect2, caption: String, bright := false) -> void:
	var on := targets.has(key)
	var active := hot==key and on
	var c := MINT if on else Color("83a0b8")
	strip(box,(WHITE if active else MINT) if bright and on else (Color("164356") if active else CARD),10,c if active else RULE)
	label(caption,box.position.x,box.get_center().y,BODY,INK if bright and on else c,bold,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)

func _draw() -> void:
	draw_rect(FRAME,Color("07182a"))
	_header()
	_directory()
	_excerpt()
	_suggestions()
	_footer()
	if mode!="read": _dialog()

func _header() -> void:
	draw_rect(Rect2(0,0,1600,82),Color("0a2037"))
	draw_line(Vector2(0,82),Vector2(1600,82),RULE)
	mark(Vector2(67,41),.82,MINT)
	label(Catalog.BRANCH,104,41,21,WHITE,bold)
	label("TM-0978",300,41,BODY,SKY,mono)
	label("공간 정보",601,41,18,WHITE if hot=="map" else SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,134)
	label("도서 열람",765,41,18,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,134)
	strip(Rect2(774,79,116,4),MINT,2)
	if tools.actions.is_empty():
		draw_circle(Vector2(1228,42),4,GOLD)
		label("시범 운영",1243,41,BODY,GOLD,bold)
	_button("home",HOME,"연구 트리" if game.PRACTICE else "메인 콘솔")
	arrow(Vector2(1404,43),MINT,false)
	strip(Rect2(48,104,1504,95),CARD,13,RULE)
	strip(Rect2(73,131,22,16),Color.TRANSPARENT,4,MINT,2)
	stroke([Vector2(78,147),Vector2(78,152),Vector2(84,147)],MINT)
	label(PATRON_LABEL,107,137,BODY,MINT,bold)
	label(task.id,108,168,15,SKY,mono)
	draw_line(Vector2(243,123),Vector2(243,180),RULE)
	var q: String = task.question.replace("\n"," ")
	if task.kind==2 and data.questioned:
		label(q,268,135,17,WHITE,bold)
		label("“"+task.get("clue","봉투를 흔드니까 달그락 소리가 났어요.")+"”",268,169,BODY,GOLD)
	else: _text(q,268,151,1025,17,WHITE,28,true,bold)
	var analysis: bool="slots" in data.skills
	strip(Rect2(1316,116,211,70) if analysis else Rect2(1316,131,211,40),Color("243b4b"),7)
	label(task.goal,1316,137 if analysis else 151,15,GOLD,bold,HORIZONTAL_ALIGNMENT_CENTER,211)
	if analysis:
		var status := "근거 선택  %d / 2" % Rules.count(data)
		if task.kind==3 and data.sources.any(Texts.ending): status="결말 인용됨"
		if task.kind==4:
			var checked := {}
			for src in data.sources:
				if Texts.shelf(src) in data.checked: checked[Texts.shelf(src)]=true
			status="대출 확인  %d / 2" % checked.size()
		label(status,1316,166,14,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,211)

func _directory() -> void:
	var chapters: bool = task.kind==3
	label("목차" if chapters else "후보 도서",48,238,20,WHITE,bold)
	label(("발췌 %d곳" if chapters else "관련 도서 %d권") % book_rows.size(),189,238,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,146)
	for i in book_rows.size():
		var page := book_rows[i]
		var code := Texts.shelf(page)
		var active: bool = data.page==page if chapters else _book()==code
		var box := _book_box(i)
		var y := box.get_center().y
		var focused := hot=="book"+str(i)
		var color := MINT if active else SKY
		strip(box,Color("113c47") if active else Color("143351") if focused else Color("0b2036"),10,color if focused or active else RULE)
		if chapters:
			label("%02d" % Texts.PAGES[page][1],66,y,20,color,mono)
			label(Texts.PAGES[page][2],113,y,17,WHITE,bold)
			if Texts.ending(page): label("결말",280,y,SMALL,GOLD)
		else:
			_cover(Vector2(62,y-29),code,.75)
			var book := collection.book(code)
			label(book.title,124,y-13,17,WHITE,bold)
			var info: String = book.topic+"  ·  "+book.author
			if task.kind==4 and code in data.checked: info=book.topic+"  ·  "+collection.status(code)
			label(info,124,y+15,SMALL,color)
		if active: strip(Rect2(48,y-17,3,34),MINT,1)
	if task.kind==2:
		_button("tool",TOOLS,"단서 확인됨" if data.questioned else "단서 더 물어보기" if task.has("clue") else "보낸 물건 물어보기")
	elif task.kind==4:
		_button("tool",TOOLS,"대출 기록 확인됨" if _book() in data.checked else "이 책의 대출 기록 확인")
	elif _hidden_ending(): _button("unfold",TOOLS,"결말 펼치기")
	else: label("결말은 읽어도 감점되지 않습니다.",50,650,SMALL,SKY)

func _excerpt() -> void:
	strip(Rect2(359,219,632,468),PAPER,15)
	var book := collection.book(_book())
	label(book.title,389,257,23,LETTER,bold)
	label("%s  ·  %d년    /    %s" % [book.author,book.year,Catalog.location(_book())],389,293,SMALL,INK_LIGHT)
	strip(SHELF,Color("cbe9de") if hot in ["shelf","map"] else Color("e2ede5"),8,TEAL if hot=="shelf" else BORDER)
	label("서가 보기",832,264,15,TEAL,bold,HORIZONTAL_ALIGNMENT_CENTER,126)
	draw_line(Vector2(389,318),Vector2(961,318),BORDER)
	for i in pages.size():
		var key := pages[i]
		var p: Array = Texts.PAGES[key]
		var box := _source_box(i)
		var active: bool = key==data.page
		if active or hot=="page"+str(i):
			strip(box,Color("f7eac4") if active else Color("ebeddf"),8)
		var y := box.position.y
		if active: strip(Rect2(380,y+11,3,box.size.y-22),Color("bc8131"),2)
		label("%d쪽    /    %s" % [p[1],p[2]],400,y+23,BODY,TEAL,bold)
		var note := ""
		for j in 2:
			if data.sources[j]==key: note+="  근거 %d" % (j+1)
		if note!="": label(note,776,y+23,SMALL,TEAL,bold,HORIZONTAL_ALIGNMENT_RIGHT,170)
		if _hidden_ending():
			label("결말이 담긴 대목입니다.",400,y+87,19,LETTER,bold)
			label("목차 아래에서 결말을 펼쳐 읽을 수 있습니다.",400,y+126,BODY,INK_LIGHT)
		else:
			_text(p[3],400,y+53 if pages.size()>1 else y+74,549,18,LETTER,27 if pages.size()>1 else 34)
	draw_line(Vector2(389,609),Vector2(961,609),BORDER)
	label("발췌 본문",389,646,SMALL,TEAL,bold)
	var hint := "노란색 대목을 바탕으로 후보를 만듭니다."
	if _hidden_ending(): hint="이용자는 결말을 원하지 않습니다."
	elif task.kind==4: hint=collection.circulation(_book()) if _book() in data.checked else "대출 기록을 확인하면 초안에 자동 반영됩니다."
	elif pages.size()>1: hint="읽을 대목을 누르면 오른쪽 후보가 바뀝니다."
	label(hint,487,646,SMALL,INK_LIGHT,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,472)

func _suggestions() -> void:
	strip(Rect2(1015,219,537,468),Color("0e2741"),14,RULE)
	label("응답 후보",1040,252,20,WHITE,bold)
	label("TM-0978  ·  후보 보완" if data.revised else "TM-0978  ·  초안",1320,252,15,MINT if data.revised else GOLD,bold,HORIZONTAL_ALIGNMENT_RIGHT,207)
	var title_text := "%02d   %s" % [data.slot+1,task.slots[data.slot]]
	label(title_text,1041,291,BODY,SKY,bold)
	label("%d쪽" % Texts.PAGES[data.page][1],1397,291,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,130)
	if _hidden_ending():
		label("접힌 본문은 후보를 만들지 않습니다.",1015,482,BODY,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,537)
		return
	for i in pool.size():
		var box := _option_box(i)
		var y := box.get_center().y
		var selected: bool = data.sources[data.slot]==data.page and data.picks[data.slot]==pool[i]
		var focused := hot=="pick"+str(i)
		var c := MINT if selected or focused else SKY
		strip(box,Color("11424a") if selected else Color("18415d") if focused else Color("091e34"),10,c if selected or focused else RULE)
		draw_circle(Vector2(1062,y),14,c if selected else Color("1c3850"))
		label(str(i+1),1048,y,15,INK if selected else c,mono,HORIZONTAL_ALIGNMENT_CENTER,28)
		_text(Rules.option_text(task,data,data.page,pool[i]),1091,y,416,BODY,WHITE,25,true)

func _footer() -> void:
	draw_rect(Rect2(0,706,1600,194),Color("0a2038"))
	draw_line(Vector2(0,706),Vector2(1600,706),RULE)
	for i in 2:
		var box := _draft_box(i)
		var x := box.position.x
		var focus: bool = data.slot==i or hot=="slot"+str(i)
		var src: String = data.sources[i]
		strip(box,Color("12344b") if data.slot==i else Color("0b1c31"),11,MINT if focus else RULE)
		label("%02d   %s" % [i+1,task.slots[i]],x+20,766,BODY,MINT if focus else SKY,bold)
		if src=="":
			label("이 칸에 담을 응답 후보를 고르세요." if focus else "아직 고른 문장이 없습니다.",x+20,812,BODY,SKY)
		else:
			var book := collection.book(Texts.shelf(src))
			var source := "%s  ·  %d쪽" % [book.title,Texts.PAGES[src][1]]
			if task.kind==4: source+="  ·  "+(collection.status(Texts.shelf(src)) if Texts.shelf(src) in data.checked else "대출 미확인")
			label(source,x+191,766,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,346)
			var p := _remove_box(i).get_center()
			for v in [Vector2(6,6),Vector2(6,-6)]: draw_line(p-v,p+v,WHITE if hot=="clear"+str(i) else SKY,1.8,true)
			_text(Rules.sentence(task,data,i),x+20,811,555,BODY,WHITE,24,true)
	_button("review",REVIEW,"답변 검토",true)
	if not game.PRACTICE:
		label("일반 모드 전환 시 저장" if game.developer else "자동 저장됨" if not game.save_error else "저장 실패",1332,843,SMALL,SKY if not game.save_error else GOLD,ui_font,HORIZONTAL_ALIGNMENT_CENTER,220)
	keycap("Esc","연구 트리" if game.PRACTICE else "메인 콘솔",49,879,SKY)
	keycap("↑ ↓","대목",206,879,SKY)
	keycap("← →","답변 칸",344,879,SKY)
	keycap("1–4","후보 선택",497,879,SKY)
	keycap("R","검토",657,879,SKY)
	if game.PRACTICE:
		label("강조 테두리는 미리보기에서만 표시됩니다. 초안은 저장하거나 보내지 않습니다.",784,879,SMALL,SKY)
		return
	var tip := "확인한 내용만 먼저 보낼 수 있어요. 재질문을 받으면 원문을 다시 분석합니다."
	if game.jobs.lab.can_extract(data): tip="두 문장을 고른 뒤 답변 검토에서 원문을 다시 분석할 수 있어요."
	if data.revised: tip="후보가 추가됐습니다. 원문과 맞는 문장을 직접 골라 주세요."
	label(tip,784,879,SMALL,MINT if data.revised else GOLD)

func _popup() -> Rect2:
	return Rect2(171,132,1258,636) if mode=="review" and "nli" in data.skills else POPUP

func _dialog() -> void:
	draw_rect(FRAME,Color("010916d1"))
	var rect := _popup()
	var compare := rect!=POPUP
	strip(rect.grow(7),Color("17365b63"),25)
	strip(rect,Color("0a1e39"),18,Color("5883a6"))
	var title_text := "답변 검토" if mode=="review" else "원문 재분석" if mode=="consult" else "이용자 반응"
	label(title_text,446,182,23,WHITE,bold)
	label(task.id,1034,182,18,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,120)
	draw_line(Vector2(446,219),Vector2(1154,219),RULE)
	if mode=="result":
		_feedback()
		return
	if mode=="consult":
		label("TM-0978   /   근거 문장 추출 완료",446,258,BODY,MINT,bold)
		_text("선택한 대목에서 응답 후보를 추가했습니다. 초안은 그대로입니다.\n아래 원문을 읽고 보낼 문장을 직접 골라 주세요.",446,300,700,18,WHITE,30)
	else:
		label(PATRON_LABEL,213 if compare else 446,251 if compare else 258,BODY,MINT,bold)
		_text(task.question.replace("\n"," "),213 if compare else 446,284 if compare else 300,1160 if compare else 698,17,WHITE,25)
	if compare:
		label("선택한 원문",213,342,BODY,SKY,bold)
		label("답변 초안",812,342,BODY,SKY,bold)
	for i in 2:
		var y := 367+123*i
		var src: String=data.sources[i]
		if not compare: strip(Rect2(446,y,708,113),Color("11304c"),10,RULE)
		var header := "%02d    %s" % [i+1,task.slots[i]]
		var msg := "작성한 문장이 없습니다."
		if src!="":
			header+="     /     %s   %d쪽" % [collection.book(Texts.shelf(src)).title,Texts.PAGES[src][1]]
			msg=Texts.PAGES[src][3] if mode=="consult" else Rules.draft(task,data,i)
		if compare:
			strip(Rect2(210,y,576,113),Color("103849"),10,RULE)
			strip(Rect2(810,y,580,113),Color("11304c"),10,RULE)
			label(header,229,y+21,SMALL,MINT,bold)
			_text(Texts.PAGES[src][3] if src!="" else "출처를 선택하세요.",229,y+68,534,15,WHITE,21,true)
			label("자연어 추론   /   "+Rules.support(data.picks[i]),829,y+21,SMALL,SKY if src=="" else MINT if data.picks[i]%4==0 else GOLD,bold)
			_text(msg,829,y+68,540,15,WHITE,21,true)
		else:
			label(header,467,y+23,SMALL,MINT,bold)
			_text(msg,467,y+69,664,BODY,WHITE if src!="" else SKY,23,true)
	if mode=="review":
		label(Rules.issue(task,data),446,637,BODY,GOLD)
		_button("edit",EDIT,"수정하기")
		if game.jobs.lab.can_extract(data):
			_button("check",CHECK,"원문 재분석" if Rules.count(data)==2 else "두 문장 선택 후 재분석")
		else:
			var caption := "원문 재분석 완료" if data.revised else "일부만 답변해도 됩니다."
			label("예시 답변" if game.PRACTICE else caption,615,702,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,275)
		_button("send",SEND,"미리보기 종료" if game.PRACTICE else "답변 보내기",true)
	else:
		label("아직 이용자에게 보내지 않았습니다.",446,637,BODY,SKY)
		_button("next",NEXT,"후보 다시 살펴보기",true)

func _feedback() -> void:
	reply_heading(result,446,261,708)
	strip(Rect2(446,297,708,128),Color("11304c"),11,RULE)
	label(PATRON_LABEL,471,322,BODY,MINT,bold)
	_text(result.reply,471,379,653,17,WHITE,25,true)
	for i in 2:
		var x := 446+i*362
		var c := MINT if result.points[i]==result.maximum else GOLD
		strip(Rect2(x,449,346,58),CARD,9,RULE)
		label(task.slots[i],x+17,478,BODY,WHITE)
		label("%d / %d점" % [result.points[i],result.maximum],x+191,478,BODY,c,bold,HORIZONTAL_ALIGNMENT_RIGHT,136)
	label(result.detail,447,539,BODY,SKY)
	if not result.hallucinations.is_empty():
		label("환각 감지   ·   원문과 다른 부분은 ‘"+"’, ‘".join(result.hallucinations)+"’입니다.",447,581,BODY,GOLD,bold)
	elif data.spoiled:
		label("이전에 보낸 답변에서 결말을 공개했습니다.",447,581,BODY,GOLD)
	if result.ended:
		budget_receipt(Rect2(446,607,708,50))
	else:
		var status := "질문을 반영해 원문을 다시 분석했습니다. 후보를 다시 확인하세요."
		label(status,447,632,BODY,SKY)
	_button("next",NEXT,"메인 콘솔로 돌아가기" if result.ended else "다시 열람하기",true)
