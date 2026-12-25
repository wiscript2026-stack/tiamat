extends "res://view.gd"

const SHEET := Rect2(486,184,628,532)
const QUESTION_STEP := 28
const MESSAGE_BOX := Rect2(524,392,552,156)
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
var question := PackedStringArray()
var sheet := SHEET

func start(controller) -> void:
	super.start(controller)
	hide()

func open() -> void:
	result = {}
	lines = game.jobs.draft()
	# Reserve a full line above the answer for each additional question row.
	# The answer, source references and action buttons keep their positions.
	question = game.jobs.current().question.split("\n")
	sheet = SHEET.grow_side(SIDE_TOP, maxi(0,question.size()-2)*QUESTION_STEP)
	primary = true
	show()
	game.audio.play("receive")
	queue_redraw()
	if game.settings.motion and not game.testing:
		modulate.a = 0
		create_tween().tween_property(self,"modulate:a",1.0,.15)

func _send() -> void:
	if game.PRACTICE:
		game.return_to_queue()
		return
	result = game.send_reply()
	sheet = SHEET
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
		game.return_to_queue()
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
		elif CANCEL.has_point(event.position) or not sheet.has_point(event.position): back()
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
	strip(sheet.grow(7),Color("0f254c50"),25)
	strip(sheet,Color("0a1e39"),18,Color("5988ae"))
	var checking := result.is_empty()
	var task: Dictionary = game.jobs.receipt.task if result.get("ended",false) else game.jobs.current()
	var top := sheet.position.y
	label(task.id,970,top+49,18,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,106)
	label("답변 검토" if checking else "이용자 반응",524,top+49,23,WHITE,bold)
	draw_line(Vector2(524,top+86),Vector2(1076,top+86),RULE)
	if checking:
		label(PATRON_LABEL,524,top+115,BODY,SKY,bold)
		for i in question.size(): label(question[i],524,top+149+QUESTION_STEP*i,17,WHITE)
	else:
		reply_heading(result,524,304,552)
		_result_line("서가 위치",result.place,524)
		_result_line("대출 현황",result.loan,805)
	strip(MESSAGE_BOX,Color("113452"),12,RULE)
	label("TM-0978" if checking else PATRON_LABEL,548,422,BODY,MINT,bold)
	var message: PackedStringArray = lines if checking else result.reply.split("\n")
	for j in message.size(): label(message[j],548,457+29*j,17,WHITE)
	if checking:
		var note: Dictionary = game.jobs.note()
		if "nli" in note.skills:
			strip(Rect2(486,729,628,105),Color("0d263f"),13,RULE)
			label("자연어 추론   /   채택한 출처",514,753,15,MINT,bold)
			for field in ["place","loan"]:
				var code: String=note[field]
				var line := "미확인"
				if code!="":
					var source: String=game.jobs.collection.book(code).title
					var detail: String=game.jobs.Catalog.location(code) if field=="place" else game.jobs.collection.circulation(code)
					line=source+"    /    "+detail
				var y := 779 if field=="place" else 806
				label("소장 목록" if field=="place" else "대출 기록",514,y,15,SKY,bold)
				label(line,609,y,15,WHITE)
		if "verify" in note.skills and ((note.place!="" and note.place!=task.target) or (note.loan!="" and note.loan!=task.target)):
			var origin := "소장 목록" if note.place!="" and note.place!=task.target else "대출 기록"
			label("사실 검증    "+origin+"의 도서가 요청받은 책과 다릅니다.",524,583,BODY,GOLD)
		elif note.place=="" or note.loan=="":
			label("서가 위치를 아직 채택하지 않았습니다." if note.place=="" else "대출 현황을 아직 채택하지 않았습니다.",524,583,BODY,GOLD)
		elif note.place!=note.loan:
			label("서로 다른 책에서 위치와 대출 정보를 가져왔습니다.",524,583,BODY,GOLD)
		else:
			label("위치와 대출 안내가 모두 맞는지 확인하세요.",524,583,BODY,SKY)
		strip(CANCEL,Color("1c405d"),10,RULE if primary else MINT)
		label("수정하기",524,651,17,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,220)
		strip(SEND,MINT if primary else Color("275673"),10)
		label("미리보기 종료" if game.PRACTICE else "답변 보내기",762,651,17,INK if primary else WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,314)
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
