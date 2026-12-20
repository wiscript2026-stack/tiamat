extends "res://book_view.gd"

# Per-inquiry tools. Opening a tool is not a room change or timer pause.
const LABELS := {"slots":"질문 분석","top":"관련 자료","expand":"대목 검색","decode":"다시 쓰기"}
const NAMES := {"slots":"슬롯 채우기","top":"Top-k 검색","expand":"질의 확장","decode":"어휘 제약 디코딩"}
const CLOSE := Rect2(1136,32,56,44)
const SEARCH := Rect2(412,240,776,46)
var task: Dictionary
var data: Dictionary
var reader := false
var actions := []
var mode := ""
var entry := SearchEntry.new()
var rows := []
var hint := ""
var hot := ""

func start(controller) -> void:
	super.start(controller)
	task=game.jobs.current()
	data=game.jobs.note()
	reader=game.room=="reading"
	for key in LABELS:
		if key in data.skills and (reader or key in ["slots","top"]): actions.append(key)
	setup_search(entry,SEARCH)
	entry.hide()
	entry.placeholder_text="현재 문의의 후보 도서와 공개된 본문에서 찾기"
	entry.query_changed.connect(_search)

func _button(i: int) -> Rect2:
	return Rect2((1360 if reader else 790)-109*(actions.size()-i),20 if reader else 24,100,45)

func _box() -> Rect2:
	var height := 258+maxi(1,rows.size())*(50 if mode=="expand" else 66)
	return Rect2(370,137 if mode=="expand" else (900-height)*.5,860,height)

func _row(i: int) -> Rect2:
	var stride := 50 if mode=="expand" else 66
	return Rect2(412,_box().position.y+205+i*stride,776,stride-7)

func close() -> bool:
	if mode=="": return false
	entry.release_focus()
	entry.hide()
	mode=""
	hot=""
	hover(false)
	queue_redraw()
	return true

func _open(key: String, initial := false) -> void:
	if key not in actions: return
	mode=key
	hot=""
	rows.clear()
	entry.visible=mode=="expand"
	match mode:
		"slots":
			if task.has("kind"):
				hint=task.goal+"    /    항목을 누르면 해당 답변 칸으로 이동합니다."
				for i in 2:
					var src: String=data.sources[i]
					var line := "근거 미선택"
					if src!="":
						var code := Texts.shelf(src)
						line="%s  ·  %d쪽" % [collection.book(code).title,Texts.PAGES[src][1]]
						if task.kind==4: line+="    /    "+(collection.status(code) if code in data.checked else "대출 미확인")
					var title: String=task.slots[i]
					if task.kind==2: title=task.question.split("\n")[i]
					elif task.kind==3 and not task.has("answer"): title=["배에 탄 이유","겪은 문제"][i]
					rows.append([i,title,line])
			else:
				hint="『"+collection.book(task.target).title+"』   /   위치와 대출 정보를 각각 확인하세요."
				for field in ["place","loan"]:
					var code: String=data[field]
					var line := "미확인  ·  자료 선택하기"
					if code!="":
						line=collection.book(code).title+"  /  "+(Catalog.location(code) if field=="place" else collection.circulation(code))
					rows.append([field,"서가 위치" if field=="place" else "대출 상태",line])
				if "언제" in task.question or "반납" in task.question:
					var due := "대출 중이면 확인 필요"
					if data.loan!="": due=collection.book(data.loan).due if collection.status(data.loan)=="대출 중" else "해당 없음"
					rows.append(["loan","반납 예정일",due])
		"top":
			hint="이 문의에서 열어 본 자료 중 질문과 가까운 순서로 최대 세 건을 표시합니다."
			_rank()
		"expand":
			entry.clear()
			_search("")
			if not initial: entry.grab_focus()
		"decode":
			hint="한 단어를 골라 이 칸의 세 후보를 다시 씁니다. 현재 초안은 그대로 남습니다."
			if not data.rewrite.is_empty(): hint="이번 문의에서는 이미 ‘"+data.rewrite.word+"’로 다시 썼습니다."
			elif data.revised: hint="이미 원문 재분석으로 네 후보가 열렸습니다."
			elif Texts.ending(data.page) and not data.unfolded: hint="결말을 먼저 펼쳐야 합니다."
			else:
				for word in Rules.WORDS[data.page]:
					rows.append([word,word,"%s  ·  %d쪽    /    %s" % [collection.book(Texts.shelf(data.page)).title,Texts.PAGES[data.page][1],task.slots[data.slot]]])
	if not initial: game.audio.play("receive")
	queue_redraw()

func _page_row(id: String) -> Array:
	var page: Array=Texts.PAGES[id]
	var line := "%d쪽   /   %s" % [page[1],page[2]]
	if page[0] in data.checked: line+="    ·    "+collection.status(page[0])
	return [id,collection.book(page[0]).title,line]

func _search(value: String) -> void:
	rows.clear()
	var term := value.strip_edges().replace(" ","").to_lower()
	var related := Collection.related(term) if term!="" else []
	var extra := []
	for id in task.pages:
		if Texts.ending(id) and not data.unfolded: continue
		var page: Array=Texts.PAGES[id]
		var b := collection.book(page[0])
		var text := ("%s|%s|%s|%s" % [b.title,b.topic,page[2],page[3]]).replace(" ","").to_lower()
		if text.contains(term): rows.append(_page_row(id))
		elif related.any(func(word): return text.contains(word)): extra.append(_page_row(id))
	rows.append_array(extra)
	hint="관련 표현   /   "+" · ".join(related.slice(0,7)) if not related.is_empty() else "검색 범위   /   후보 도서의 제목, 분류, 장 제목과 펼친 본문"
	queue_redraw()

func _rank() -> void:
	var ranked := []
	var q: String=task.question.replace("\n"," ")
	for index in data.visited.size():
		var id: String=data.visited[index]
		var page: bool=id in task.get("pages",[])
		if page and Texts.ending(id) and not data.unfolded: continue
		var code := Texts.shelf(id) if page else str(id)
		var b := collection.book(code)
		var hay: String=b.title+" "+b.topic+" "+(Texts.PAGES[id][3] if page else str(b.intro))
		var weight := 10 if q.contains(b.title) else 0
		for token in q.split(" ",false):
			if token.length()>=2 and hay.contains(token.left(2)): weight+=1
		var row := _page_row(id) if page else [id,b.title,Catalog.location(id)+"   ·   "+collection.circulation(id)]
		ranked.append([weight,index,row])
	ranked.sort_custom(func(a,b): return a[0]>b[0] if a[0]!=b[0] else a[1]<b[1])
	for item in ranked.slice(0,3): rows.append(item[2])

func jump_lookup(field: String) -> void:
	if "slots" not in actions or task.has("kind"): return
	var code: String=data[field] if data[field]!="" else data.shelf
	if code=="": code=data.loan if field=="place" else data.place
	if code!="":
		get_parent()._inspect(code)
		get_parent().hot=field
		get_parent()._highlight()
	else:
		_open("slots")
		hint="분류 단서  ·  "+collection.book(task.target).topic+"    /    평면도에서 자료실을 먼저 선택하세요."

func _choose(i: int) -> void:
	if i<0 or i>=rows.size(): return
	var key = rows[i][0]
	var action := mode
	close()
	if action=="decode":
		if not Rules.rewrite(data,key): return
	elif action=="slots":
		if task.has("kind"):
			data.slot=key
			if data.sources[key]!="": data.page=data.sources[key]
			if not reader:
				game.go("reading")
				return
		else:
			jump_lookup(key)
			return
	elif key in task.get("pages",[]):
		data.page=key
		if not reader:
			game.go("reading")
			return
	else:
		if reader: game.go("library")
		game.page._inspect(key)
		return
	get_parent()._refresh()
	game.save()
	game.audio.play("move")

func _hit(p: Vector2) -> String:
	if mode=="":
		for i in actions.size():
			if _button(i).has_point(p): return actions[i]
	elif CLOSE.has_point(p-Vector2(0,_box().position.y)) or not _box().has_point(p): return "close"
	else:
		for i in rows.size():
			if _row(i).has_point(p): return str(i)
	return ""

func input_event(e: InputEvent) -> bool:
	if actions.is_empty(): return false
	if e is InputEventKey and e.pressed:
		if mode=="":
			var index: int=e.keycode-KEY_F1
			if index<0 or index>=actions.size(): return false
			_open(actions[index])
		elif rows.size()>0:
			if e.keycode in [KEY_UP,KEY_DOWN,KEY_TAB]:
				var step := -1 if e.keycode==KEY_UP or e.shift_pressed else 1
				hot=str(posmod(int(hot)+step,rows.size()) if hot.is_valid_int() else 0)
				queue_redraw()
			elif e.keycode in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER] and hot.is_valid_int(): _choose(int(hot))
			elif e.keycode>=KEY_1 and e.keycode<=KEY_8: _choose(e.keycode-KEY_1)
		return true
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var key := _hit(e.position)
		if hot!=key:
			hot=key
			queue_redraw()
		if mode=="" and key=="": return false
		hover(key!="")
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_RIGHT or key=="close": close()
			elif e.button_index==MOUSE_BUTTON_LEFT:
				if mode=="": _open(key)
				elif key.is_valid_int(): _choose(int(key))
		return true
	return mode!=""

func _draw() -> void:
	for i in actions.size():
		var button := _button(i)
		var on: bool=hot==actions[i]
		strip(button,Color("19465a") if on else CARD,9,MINT if on else RULE)
		label(LABELS[actions[i]],button.position.x,button.get_center().y,15,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,button.size.x)
	if mode=="": return
	draw_rect(FRAME,Color("010917cc"))
	var rect := _box()
	var top := rect.position.y
	strip(rect,Color("0a1e39"),18,Color("5681a7"))
	label(LABELS[mode],412,top+53,23,WHITE,bold)
	label(NAMES[mode],558,top+54,BODY,MINT,bold)
	label("닫기",1136,top+54,BODY,MINT if hot=="close" else SKY,bold,HORIZONTAL_ALIGNMENT_CENTER,56)
	draw_line(Vector2(412,top+82),Vector2(1188,top+82),RULE)
	if mode!="expand":
		var q: String=task.question.replace("\n"," ")
		if ui_font.get_string_size(q,HORIZONTAL_ALIGNMENT_LEFT,-1,BODY).x>776:
			var cut := q.rfind(" ",q.length()/2+4)
			label(q.left(cut),412,top+112,BODY,WHITE)
			label(q.substr(cut+1),412,top+137,BODY,WHITE)
		else: label(q,412,top+126,BODY,WHITE)
	label(hint,412,top+176,BODY,GOLD)
	for i in rows.size():
		var box := _row(i)
		var y := box.get_center().y
		var on := hot==str(i)
		strip(box,Color("164254") if on else CARD,9,MINT if on else RULE)
		label("%02d" % (i+1),432,y,15,SKY,mono)
		label(rows[i][1],477,y,BODY,WHITE,bold)
		label(rows[i][2],662,y,15,MINT,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,469)
		arrow(Vector2(1155,y),MINT if on else SKY)
	if mode=="decode" and rows.is_empty():
		label("원문과 후보를 비교하고 직접 문장을 선택하세요.",412,top+234,16,SKY)
	if rows.is_empty() and mode!="decode":
		label("조건에 맞는 대목이 없습니다." if mode=="expand" else "먼저 자료를 열어 보세요.",412,top+234,17,SKY)
