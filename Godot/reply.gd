extends "res://view.gd"

const SHEET := Rect2(486,184,628,532)
const CANCEL := Rect2(524,622,220,58)
const SEND := Rect2(762,622,314,58)
const FINISH := Rect2(524,622,552,58)
const GOLD := Color("ffce8f")
const RULE := Color("78b0d54f")
const SKY := Color("a3c8e4")
const INK := Color("082237")
var result: Dictionary = {}
var lines := PackedStringArray()
var primary := true

func start(controller) -> void:
	super.start(controller)
	hide()

func open() -> void:
	result = {}
	lines = game.jobs.draft()
	primary = true
	show()
	game.audio.play("receive")
	queue_redraw()
	if game.settings.motion and not game.testing:
		modulate.a = 0
		create_tween().tween_property(self,"modulate:a",1.0,.15)

func _send() -> void:
	result = game.send_reply()
	if not result.ended:
		var note: Dictionary = game.jobs.note()
		if not result.place: note.place = ""
		if not result.loan: note.loan = ""
	game.save()
	primary = true
	game.audio.play("open" if result.score==100 else "receive")
	queue_redraw()

func back() -> void:
	if result.get("ended",false):
		game.go("core")
		game.page.missions.show_queue()
		return
	hide()
	get_parent().resume_inspection()
	game.audio.play("move")

func handle(event: InputEvent) -> void:
	var checking := result.is_empty()
	if event is InputEventMouseMotion:
		var area := SEND if checking else FINISH
		primary = not checking or not CANCEL.has_point(event.position)
		hover(area.has_point(event.position) or (checking and not primary))
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if not checking:
			if FINISH.has_point(event.position): back()
		elif CANCEL.has_point(event.position) or not SHEET.has_point(event.position): back()
		elif SEND.has_point(event.position): _send()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT,KEY_RIGHT,KEY_TAB:
				if checking:
					primary = not primary if event.keycode==KEY_TAB else event.keycode==KEY_RIGHT
					queue_redraw()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if primary and checking: _send()
				else: back()

func _draw() -> void:
	draw_rect(FRAME,Color("010917cb"))
	strip(SHEET.grow(7),Color("0f254c50"),25)
	strip(SHEET,Color("0a1e39"),18,Color("5988ae"))
	var checking := result.is_empty()
	var task: Dictionary = game.jobs.current()
	label(task.id,970,233,18,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,106)
	label("답변 검토" if checking else "이용자 반응",524,233,23,WHITE,bold)
	draw_line(Vector2(524,270),Vector2(1076,270),RULE)
	if checking:
		label(PATRON_LABEL,524,299,BODY,SKY,bold)
		var question: PackedStringArray = task.question.split("\n")
		for i in question.size(): label(question[i],524,333+28*i,17,WHITE)
	else:
		reply_heading(result,524,304,552)
		_result_line("서가 위치",result.place,524)
		_result_line("대출 현황",result.loan,805)
	strip(Rect2(524,392,552,156),Color("113452"),12,RULE)
	label("TM-0000" if checking else PATRON_LABEL,548,422,BODY,MINT,bold)
	var message: PackedStringArray = lines if checking else result.reply.split("\n")
	for j in message.size(): label(message[j],548,457+29*j,17,WHITE)
	if checking:
		var note: Dictionary = game.jobs.note()
		if note.place=="" or note.loan=="":
			label("서가 위치를 아직 채택하지 않았습니다." if note.place=="" else "대출 현황을 아직 채택하지 않았습니다.",524,583,BODY,GOLD)
		elif note.place!=note.loan:
			label("서로 다른 책에서 위치와 대출 정보를 가져왔습니다.",524,583,BODY,GOLD)
		else:
			label("위치와 대출 안내가 모두 맞는지 확인하세요.",524,583,BODY,SKY)
		strip(CANCEL,Color("1c405d"),10,RULE if primary else MINT)
		label("수정하기",524,651,17,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,220)
		strip(SEND,MINT if primary else Color("275673"),10)
		label("답변 보내기",762,651,17,INK if primary else WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,314)
	else:
		var caption := "다시 조사하기"
		if result.ended:
			caption = "메인 콘솔로 돌아가기"
			budget_receipt(Rect2(524,561,552,48))
		elif result.score==50:
			label("정확한 정보는 남겨 두었습니다.",524,583,BODY,SKY)
		else:
			label("도서 제목과 서가 번호를 다시 확인해 보세요.",524,583,BODY,SKY)
		strip(FINISH,MINT,10)
		label(caption,524,651,17,INK,bold,HORIZONTAL_ALIGNMENT_CENTER,552)

func _result_line(title_text: String, correct: bool, x: int) -> void:
	var c := MINT if correct else GOLD
	draw_circle(Vector2(x+6,351),4,c,true,-1,true)
	label(title_text,x+20,351,BODY,SKY)
	label("일치" if correct else "미해결" if result.departed else "재확인",x+109,351,BODY,c,bold)
