extends "res://view.gd"

const Catalog := preload("res://catalog.gd")
const SHEET := Rect2(426,146,748,608)
const RETURN := Rect2(466,660,668,56)
const RULE := Color("294861")
const SKY := Color("a3c8e4")
var hot := false

func start(controller) -> void:
	super.start(controller)
	background(false)
	game.audio.play("timeout")

func back() -> void:
	game.return_to_queue()

func handle(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hot=RETURN.has_point(event.position)
		hover(hot)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and RETURN.has_point(event.position): back()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		back()

func _draw() -> void:
	var task: Dictionary = game.jobs.receipt.task
	draw_rect(FRAME,Color("0108168c"))
	strip(SHEET.grow(8),Color("1229495c"),26)
	strip(SHEET,Color("0a1e39"),18,Color("436685"))
	mark(Vector2(482,192),.68,MINT)
	label(Catalog.BRANCH+("  ·  전산 정보" if task.has("staff") else "  ·  공용 PC"),516,192,19,WHITE,bold)
	draw_circle(Vector2(1046,192),4,CORAL,true,-1,true)
	label("연결 종료",1062,192,BODY,CORAL,bold)
	strip(Rect2(466,236,668,275),Color("05111f"),11,RULE)
	label("TM-0000",492,267,17,MINT,mono)
	label(task.id,1006,267,BODY,SKY,mono,HORIZONTAL_ALIGNMENT_RIGHT,102)
	draw_line(Vector2(492,294),Vector2(1108,294),RULE)
	label(">",492,324,18,SKY,mono)
	var lines: PackedStringArray = task.question.split("\n")
	for i in lines.size(): label(lines[i],517,324+26*i,17,WHITE)
	strip(Rect2(490,408,4,75),CORAL,2)
	label("[ERROR] REQUEST_TIMEOUT",512,426,20,CORAL,mono)
	label("제한 시간 안에 답변을 받지 못했습니다.",512,463,BODY,PALE)
	label(task.get("role",PATRON_LABEL),467,540,BODY,MINT,bold)
	label(task.timeout_reply,467,574,18,WHITE)
	budget_receipt(Rect2(466,602,668,44))
	strip(RETURN,WHITE if hot else MINT,10)
	arrow(Vector2(694,688),Color("08243c"),false)
	label("메인 콘솔로 돌아가기",RETURN.position.x+12,688,17,Color("08243c"),bold,HORIZONTAL_ALIGNMENT_CENTER,RETURN.size.x)
