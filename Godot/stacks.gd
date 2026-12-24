extends "res://book_view.gd"

# Shared by the untimed building preview and the player's investigation.
signal selected(id: String)
signal dismissed
const BOX := Rect2(214,82,1172,736)
const CLOSE := Rect2(1316,101,46,46)
const SEARCH := Rect2(860,107,428,46)
const SHUFFLE := Rect2(1124,184,220,42)
const PREV := Rect2(688,748,46,42)
const NEXT := Rect2(866,748,46,42)
const PER_PAGE := 6
var entry := SearchEntry.new()
var state: Dictionary
var room: Dictionary
var results := []
var chips := []
var preview := false
var searchable := false
var local_only := false
var expanded := false
var hot := ""
var inspected := ""

func start(controller) -> void:
	super.start(controller)
	hide()
	setup_search(entry,SEARCH)
	entry.query_changed.connect(_searched)

# Called by both floor plans. Mission access always uses the frozen draft.
func has_facets(in_preview := false) -> bool:
	var skills: Array=game.jobs.lab.owned if in_preview else game.jobs.note().skills
	return "facets" in skills or "legacy" in skills

func open(snapshot: Dictionary, in_preview := false) -> void:
	state=snapshot
	preview=in_preview
	var skills: Array=game.jobs.lab.owned if preview else game.jobs.note().skills
	hot=""
	inspected=""
	var level := clampi(int(state.get("floor",0)),0,2)
	var area := clampi(int(state.get("area",-1)),-1,3)
	room=Catalog.FLOORS[level].rooms[area] if area>=0 else {}
	if room.get("shelves",[]).is_empty(): room={}
	local_only=not room.is_empty() and "match_title" in skills
	searchable=local_only or "index" in skills
	expanded=searchable and not local_only and "expand" in skills
	entry.visible=searchable
	entry.editable=searchable
	entry.placeholder_text="자료실 검색    제목으로 찾기" if local_only else "확장 검색    제목 · 저자 · 관련 표현" if expanded else "전관 검색    제목 · 저자 · 분류 · 서가"
	if room.is_empty() and not searchable:
		state.open=false
		return
	chips=[""]
	if not room.is_empty() and has_facets(preview): chips.append_array(room.shelves)
	state.floor=level
	state.area=area
	if state.get("stack","") not in chips:
		# A saved filter can outlive access to the filter bar.
		state.page=0
		state.erase("order")
		state.stack=""
	state.stack=state.get("stack","")
	state.page=maxi(0,int(state.get("page",0)))
	state.query=str(state.get("query","")) if searchable else ""
	state.open=true
	entry.text=state.query
	_load_results(state.query)
	show()
	if searchable and state.stack=="" and entry.text=="" and not preview: entry.grab_focus()
	if not preview: game.save()

func _load_results(query: String) -> void:
	if local_only and query.strip_edges()!="": results=collection.search_titles(room,query)
	elif searchable and not local_only and (query.strip_edges()!="" or room.is_empty()): results=collection.search(query,expanded)
	elif state.stack!="": results=collection.shelves[state.stack].duplicate()
	else: results=collection.room_books(room)
	var order = state.get("order")
	if order is Array and order.size()==results.size() and order.all(func(id): return id in results):
		results=order.duplicate()
	state.page=mini(state.page,_last())
	queue_redraw()

func _searched(query: String) -> void:
	if not searchable and query!="": return
	state.query=entry.text
	state.page=0
	state.erase("order")
	inspected=""
	_load_results(query)
	# Typing is checkpointed by the active turn. Avoid a file write per IME edit.

func _last() -> int:
	return maxi(0,ceili(results.size()/float(PER_PAGE))-1)

func _visible_ids() -> Array:
	return results.slice(state.page*PER_PAGE,(state.page+1)*PER_PAGE)

func _card(i: int) -> Rect2:
	return Rect2(256+554*(i%2),253+136*(i/2),534,121)

func _chip(i: int) -> Rect2:
	return Rect2(256+192*i,184,178,42)

func close() -> void:
	entry.release_focus()
	state.open=false
	hover(false)
	hide()
	if not preview: game.save()
	dismissed.emit()

func _target(p: Vector2) -> String:
	if not BOX.has_point(p) or CLOSE.has_point(p): return "close"
	if PREV.has_point(p) and state.page>0: return "prev"
	if NEXT.has_point(p) and state.page<_last(): return "next"
	if SHUFFLE.has_point(p) and results.size()>PER_PAGE: return "more"
	for i in chips.size():
		if _chip(i).has_point(p): return "filter"+str(i)
	for i in _visible_ids().size():
		if _card(i).has_point(p): return str(i)
	return ""

func _act(key: String) -> void:
	if key=="": return
	if key.begins_with("filter") and int(key.right(1))>=chips.size(): return
	entry.release_focus()
	inspected=""
	match key:
		"close":
			close()
			return
		"prev","next":
			state.page=clampi(state.page+(-1 if key=="prev" else 1),0,_last())
		"more":
			if state.page<_last(): state.page+=1
			elif _last()>0:
				var old := _visible_ids()
				var next := results.slice(0,state.page*PER_PAGE)
				next.shuffle()
				results=next+old
				state.order=results.duplicate()
				state.page=0
		_:
			if key.begins_with("filter"):
				state.stack=chips[int(key.right(1))]
				entry.text=""
				_searched("")
			elif key.is_valid_int() and int(key)<_visible_ids().size():
				var id: String=_visible_ids()[int(key)]
				if not preview:
					state.open=false
					hide()
					hover(false)
					selected.emit(id)
					return
				inspected=id
	hot=""
	game.audio.play("move")
	if not preview: game.save()
	queue_redraw()

func handle(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var key := _target(e.position)
		if hot!=key:
			hot=key
			hover(hot!="")
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT: _act(_target(e.position))
		elif e.button_index==MOUSE_BUTTON_RIGHT: close()
		elif e.button_index==MOUSE_BUTTON_WHEEL_UP: _act("prev")
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN: _act("next")
	elif e is InputEventKey and e.pressed and not entry.has_focus():
		match e.keycode:
			KEY_LEFT, KEY_PAGEUP: _act("prev")
			KEY_RIGHT, KEY_PAGEDOWN: _act("next")
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _act(str(e.keycode-KEY_1))
			KEY_SLASH:
				if searchable: entry.grab_focus()
			KEY_TAB:
				if chips.size()>1: _act("filter"+str(posmod(chips.find(state.stack)+1,chips.size())))
			KEY_BACKSPACE: close()

func _button(box: Rect2, text: String, key: String, on := false, enabled := true) -> void:
	var color := MINT if enabled and (on or hot==key) else SKY if enabled else Color("57718a")
	strip(box,Color("13424b") if on else Color("163451") if hot==key else CARD,9,color if enabled and (on or hot==key) else RULE)
	if key in ["prev","next"]: arrow(box.get_center(),color,key=="next")
	else: label(text,box.position.x,box.get_center().y,15,color,bold,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)

func _draw() -> void:
	draw_rect(FRAME,Color("010815cf"))
	strip(BOX.grow(7),Color("264d773a"),23)
	strip(BOX,Color("091d36"),18,Color("41749a"))
	mark(Vector2(274,131),.76,MINT)
	var caption := "전관 소장 목록" if room.is_empty() else "%d층  %s" % [state.floor+1,room.title]
	label(caption,313,130,22,WHITE,bold)
	label("%d종" % results.size(),600,131,BODY,MINT,bold)
	var pos := CLOSE.get_center()
	for v in [Vector2(7,7),Vector2(7,-7)]: draw_line(pos-v,pos+v,WHITE if hot=="close" else SKY,2,true)
	var filtering: bool=state.query!="" or entry.composing
	for i in chips.size():
		var code: String=chips[i]
		var name_text := "전체 도서" if room.is_empty() else "자료실 전체"
		if i>0: name_text=code+"   "+Catalog.book(code).topic
		_button(_chip(i),name_text,"filter"+str(i),not filtering and state.stack==code)
	if filtering: label("자료실 검색" if local_only else "관련 표현 포함" if expanded else "전관 검색",1010,205,14,MINT,ui_font,HORIZONTAL_ALIGNMENT_CENTER,114)
	_button(SHUFFLE,"다른 책 보기","more",false,results.size()>PER_PAGE)
	var visible_ids := _visible_ids()
	if visible_ids.is_empty():
		label("이 자료실에 일치하는 책이 없습니다." if local_only else "일치하는 책이 없습니다.",256,413,21,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,1088)
		label("제목을 확인하거나 다른 자료실을 살펴보세요." if local_only else "제목의 일부나 저자 이름, 서가 번호로 다시 검색해 보세요.",256,464,BODY,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,1088)
	for i in visible_ids.size():
		var id: String=visible_ids[i]
		var b := collection.book(id)
		var box := _card(i)
		var x := box.position.x
		var y := box.position.y
		var on := hot==str(i) or inspected==id
		strip(box,Color("10354b") if on else CARD,11,MINT if on else RULE)
		_cover(Vector2(x+18,y+18),id,1.12)
		label(b.title,x+100,y+29,18,WHITE,bold)
		var ink := MINT if b.stock>0 and b.due!="관내" else GOLD if b.stock==0 else Color("cebaff")
		label(collection.status(id),x+400,y+29,14,ink,bold,HORIZONTAL_ALIGNMENT_RIGHT,108)
		label("%s    ·    %d년    /    %s" % [b.author,b.year,Catalog.location(id)],x+100,y+60,SMALL,SKY)
		label(b.intro,x+100,y+91,15,PALE)
		label(str(i+1),x+475,y+91,SMALL,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,32)
	draw_line(Vector2(256,670),Vector2(1344,670),RULE)
	var hint := "도서를 선택해 소장 위치와 대출 현황을 확인하세요."
	if inspected!="":
		hint="『%s』     %s    ·    %s" % [collection.book(inspected).title,Catalog.location(inspected),collection.circulation(inspected)]
	elif not preview: hint=game.jobs.current().question.replace("\n"," ")
	label(hint,256,706,BODY,PALE,ui_font,HORIZONTAL_ALIGNMENT_CENTER,1088)
	keycap("Esc","연구 트리" if game.PRACTICE else "돌아가기",256,769,SKY)
	keycap("1–6","도서 선택",390,769,SKY)
	_button(PREV,"","prev",false,state.page>0)
	_button(NEXT,"","next",false,state.page<_last())
	label("%d / %d" % [state.page+1,_last()+1],740,770,BODY,WHITE,mono,HORIZONTAL_ALIGNMENT_CENTER,120)
	var help := "좌우 화살표로 목록을 넘겨 보세요"
	if preview: help="미리 보기"
	elif local_only: help="현재 자료실의 제목만 검색합니다"
	elif searchable: help="제목·저자·분류 통합 검색"
	elif chips.size()>1: help="Tab으로 분류를 바꿀 수 있어요"
	label(help,1010,769,SMALL,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,334)
