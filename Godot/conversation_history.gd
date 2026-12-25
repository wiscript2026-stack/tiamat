extends "res://view.gd"

# Only completed conversations belong here. This view never posts events,
# changes the selected reply or alters the mission queue underneath it.
const Dialogue := preload("res://dialogue.gd")
const Events := preload("res://external_events.gd")
const Days := preload("res://operating_days.gd")
const BOX := Rect2(118,72,1364,756)
const CLOSE := Rect2(1398,100,48,48)
const LIST := Rect2(162,228,342,516)
const MESSAGES := Rect2(560,228,878,516)
const SKY := Color("a4c5e6")
const LINE := Color("2c4e70")
var feed := preload("res://feed.gd").new()
var records := []
var selected := 0
var hot := -1

func start(controller) -> void:
	super.start(controller)
	hide()
	add_child(feed)
	feed.setup(controller,true)
	feed.position=MESSAGES.position+Vector2(13,16)
	feed.size=MESSAGES.size-Vector2(36,32)

func open() -> void:
	records=game.jobs.lab.events.history.duplicate()
	records.reverse()
	var previous: Array=game.jobs.lab.events.previous
	if not previous.is_empty():
		records.append({"ids":previous,"lines":[]})
	if Dialogue.complete(game.answers):
		records.append({"ids":[],"day":1,"night":false,"lines":Dialogue.entries(game.answers)})
	hot=-1
	hover(false)
	show()
	_select(0)
	game.audio.play("open")

func close() -> void:
	hover(false)
	hide()
	game.audio.play("move")

func _select(index: int) -> void:
	if not records.is_empty():
		selected=clampi(index,0,records.size()-1)
		feed.visible=not records[selected].lines.is_empty()
		if feed.visible: feed.show_transcript(records[selected].lines)
	else: feed.hide()
	queue_redraw()

func _row(index: int) -> Rect2:
	return Rect2(LIST.position+Vector2(0,index*87),Vector2(LIST.size.x,76))

func _hit(p: Vector2) -> int:
	if CLOSE.has_point(p): return -2
	for i in records.size():
		if _row(i).has_point(p): return i
	return -1

func handle(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_E: close()
			KEY_UP,KEY_DOWN: _select(selected+(-1 if e.keycode==KEY_UP else 1))
			KEY_PAGEUP,KEY_PAGEDOWN: feed.scroll(-280 if e.keycode==KEY_PAGEUP else 280)
			KEY_HOME: feed.scroll(-feed.bottom)
			KEY_END: feed.scroll(feed.bottom)
	elif e is InputEventMouse:
		hot=_hit(e.position)
		hover(hot!=-1)
		if e is InputEventMouseButton and e.pressed:
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					if hot==-2 or not BOX.has_point(e.position): close()
					elif hot>=0: _select(hot)
				MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
					var step := -1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1
					if LIST.has_point(e.position): _select(selected+step)
					else: feed.scroll(85*step)
	queue_redraw()

func _topic(record: Dictionary) -> String:
	if record.lines.is_empty(): return "이전 업데이트 요약"
	if record.ids.is_empty(): return "TM-0000 첫 가동"
	var title: String=Events.TITLES[record.ids[0]]
	if record.ids.size()>1: title+=" 외 %d건" % (record.ids.size()-1)
	return title

func _draw() -> void:
	draw_rect(FRAME,Color("010818ce"))
	strip(BOX.grow(6),Color("11294d80"),24)
	strip(BOX,Color("091c34"),18,Color("46769c"))
	mark(Vector2(181,125),.82,MINT)
	label("엔지니어 대화 내역",217,124,25,WHITE,bold)
	label("TIAMAT   /   tm_god",1120,124,17,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,250)
	var ink := MINT if hot==-2 else WHITE
	var c := CLOSE.get_center()
	for v in [Vector2(9,9),Vector2(9,-9)]: draw_line(c-v,c+v,ink,2,true)
	for y in [166,762]: draw_line(Vector2(162,y),Vector2(1438,y),LINE)
	if records.is_empty():
		label("아직 완료한 대화가 없습니다.",118,449,20,SKY,ui_font,HORIZONTAL_ALIGNMENT_CENTER,1364)
	else:
		label("대화 목록   %d" % records.size(),162,198,16,SKY,bold)
		for i in records.size():
			var r := _row(i)
			var record: Dictionary=records[i]
			var when := "이전 버전"
			if record.has("day"):
				var phase := "첫 접속" if record.ids.is_empty() else "폐관 후" if record.night else "개관"
				when="%d일차  ·  %s" % [record.day,phase]
			strip(r,Color("103b48") if selected==i else Color("132f4b") if hot==i else Color("0d253e"),10,MINT if selected==i else SKY if hot==i else LINE)
			label(when,182,r.position.y+22,14,MINT if selected==i else SKY)
			label(_topic(record),182,r.position.y+50,18,WHITE,bold)
			if selected==i: arrow(Vector2(478,r.get_center().y),MINT)
		var current: Dictionary=records[selected]
		label(_topic(current),560,197,19,WHITE,bold)
		strip(MESSAGES,Color("06142b"),12,LINE)
		if current.has("day"):
			label(Days.shift(Days.FIRST,current.day-1).replace("-","."),1220,197,16,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,218)
		else:
			label("이전 버전에서 확인한 소식입니다. 당시 대화 원문과 답변은 저장되지 않았습니다.",590,270,16,SKY)
			for i in current.ids.size():
				var y: int=335+i*64
				draw_line(Vector2(590,y-32),Vector2(1408,y-32),LINE)
				label("%02d" % (i+1),590,y,16,MINT,mono)
				label(Events.TITLES[current.ids[i]],640,y,18,WHITE,bold)
		if feed.visible and feed.bottom>0:
			var h := feed.size.y*feed.size.y/(feed.size.y+feed.bottom)
			draw_rect(Rect2(1425,feed.position.y,3,feed.size.y),LINE)
			draw_rect(Rect2(1425,feed.position.y+(feed.size.y-h)*feed.offset/feed.bottom,3,h),SKY)
		keycap("↑ ↓","대화 선택",162,794,SKY)
		if feed.visible and feed.bottom>0: keycap("PgUp  PgDn","메시지 스크롤",560,794,SKY)
	keycap("Esc","닫기",1355,794,SKY)
