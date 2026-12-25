extends RefCounted

# Build a separate answer key. Inspecting it must not edit the player's
# evidence, grant a research skill or change the live candidate pool.
const Jobs := preload("res://assignments.gd")
const Reading := Jobs.Reading
const Staff := Jobs.Staff
const Reports := Staff.Reports
var rows := []
var draft := {}

func _init(jobs: Jobs) -> void:
	var t := jobs.current()
	if jobs.is_staff():
		_report(t)
	elif jobs.is_reading():
		_reading(t,jobs.note(),jobs.collection)
	else:
		rows=[
			["도서명",jobs.collection.book(t.target).title],
			["서가 위치",Jobs.Catalog.location(t.target)],
			["대출 상태",jobs.collection.circulation(t.target)]
		]
		draft={"place":t.target,"loan":t.target}

func _reading(t: Dictionary,d: Dictionary,books: Jobs.Collection) -> void:
	var pages := Reading.solution(t)
	if pages.size()!=2 or not pages.all(func(p): return p in t.pages):
		rows.append(["확인 필요","조건을 충족하는 두 대목을 찾을 수 없습니다."])
		return
	draft={"sources":pages.duplicate(),"picks":[],"checked":d.checked.duplicate(),"page":pages[0],"slot":0}
	for i in 2:
		var p: String=pages[i]
		var code := Jobs.Texts.shelf(p)
		var pool := Reading.choices(d,p,i)
		var pick := 4 if 4 in pool else 0
		var index := pool.find(pick)
		# Only filling a missing answer expands the pool, just like a revision.
		# Keep any lexical rewrite and use its own supported option ID.
		if index<0: draft.revised=true
		draft.picks.append(pick)
		var source := "『%s』  ·  %d쪽  ·  " % [books.book(code).title,Jobs.Texts.PAGES[p][1]]
		source+="후보 %d번" % (index+1) if index>=0 else "현재 후보에 없음"
		if t.kind==4:
			if code not in draft.checked: draft.checked.append(code)
			source+="  ·  대출 가능"
		rows.append(["%02d   %s" % [i+1,t.slots[i]],source])
		rows.append(["근거 문장",Reading.option_text(t,d,p,pick)])

func _report(t: Dictionary) -> void:
	var answer := Staff.solution(t)
	draft={"pins":{},"action":answer.action}
	for src in answer.pins: draft.pins[src]=""
	match t.staff:
		"pickup","issues":
			var pickup: bool=t.staff=="pickup"
			if pickup:
				draft.routes=answer.routes
				draft.priority=answer.priorities.front() if answer.priorities else ""
			else: draft.scope=true
			for src in Staff.selected(draft,t.staff):
				var record := Staff.row(t,src)
				var value := Staff.describe(t,src)
				if pickup: value="%s  ·  %s   →   %s" % [record[0],record[1],Reports.ROUTES[draft.routes[src]]]
				rows.append([_row_label(t,src),value])
			rows.append([t.ledgers[t.list[1]].title,"전체 %d건 첨부" % t.ledgers[t.list[1]].rows.size()])
		"monthly":
			for key in ["desk","month","cause"]: draft[key]=answer[key]
			var rule: String=Staff.selected(draft,"report_rules").front()
			rows.append([_row_label(t,rule),Staff.describe(t,rule)])
			var positions := PackedStringArray()
			for src in Staff.selected(draft,"counts"):
				var i := int(src.get_slice("/",1))
				positions.append("%d쪽 %d번" % [1+i/6,1+i%6])
			rows.append(["창구별 집계","  ·  ".join(positions)])
			rows.append(["포함 활동","대출대   %s      /      월보   %s" % [" + ".join(draft.desk)," + ".join(draft.month)]])
			rows.append(["차이 원인",Reports.CAUSES[draft.cause]])
		_:
			for src in answer.pins: rows.append([_row_label(t,src),Staff.describe(t,src)])
	rows.append(["최종 판단",Staff.recommendation(t,draft)])

func _row_label(t: Dictionary,src: String) -> String:
	return "%s  %d번" % [t.ledgers[src.get_slice("/",0)].title,1+int(src.get_slice("/",1))]
