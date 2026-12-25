extends "res://solbit_screen.gd"

const Period := preload("res://solbit_period.gd")
const Field := preload("res://solbit_field.gd")
var p: Dictionary

func start(controller) -> void:
	super.start(controller)
	p=state.period
	_select()

func _select() -> void:
	var i:=Period.pending(p)
	if i>=0: p.selected=i

func act(key: String) -> void:
	if key=="view":
		state.toggle(jobs)
		_select()
	elif key=="next":
		if Period.finish(jobs): game.go("core")
		return
	elif key.begins_with("card"):
		p.selected=int(key.right(1))
	elif key.begins_with("pin"):
		if Period.pending(p)==p.selected: p.cards[p.selected].pin=int(key.right(1))
	elif key.begins_with("send"):
		if not Period.submit(jobs,p.selected,int(key.right(1))): return
		var c: Dictionary=p.cards[p.selected]
		message="+%.2f P     %s" % [c.score/100.0,c.item.reason]
		game.audio.play("receive")
		_select()
	game.save()

func _draw() -> void:
	var due:=Period.pending(p)
	var dates: String=Days.shift(Days.FIRST,p.start-1).right(5)+"  —  "+Days.shift(Days.FIRST,p.start+p.length-2).right(5)
	var reviews: int=p.cards.filter(func(c): return c.get("route")=="review" and Period.available(p,c)).size()
	var logs: Array=p.auto.filter(func(r): return r.day<=state.day(jobs))
	head("솔빛 검토함     "+dates,"솔빛 공공도서관    /    "+("하루씩" if p.daily else "묶음 검토"),"직접 검토  %d/3     ·     자동 처리  %d/%d건     ·     예외  %d건     ·     미배포  %d종" % [p.cards.filter(func(c): return c.score>=0).size(),logs.size(),p.auto.size() if not p.daily else logs.size(),reviews,10-state.deployed(jobs).size()])
	button("view","묶음으로 보기" if p.daily else "하루씩 보기",Rect2(1270,140,258,54))
	for i in 3:
		var c: Dictionary=p.cards[i]
		var show_card:=Period.available(p,c)
		var tag: String="미공개" if not show_card else "확인 완료" if c.score>=0 else "예외" if c.route=="review" else "직접 검토"
		var x:=72+i*490
		button("card"+str(i),"%d일차     %s    ·    %s" % [c.day,Cases.NAMES[c.kind] if show_card else "접수 예정",tag],Rect2(x,242,474,76),false,p.selected==i,show_card)
	box(Rect2(72,343,1454,371))
	var selected: Dictionary=p.cards[p.selected]
	if Period.available(p,selected) and (not p.daily or selected.day==state.day(jobs) or due>=0): _card(selected,due)
	else:
		label("당직 회신",112,402,24,WHITE,bold)
		label("오늘은 새 검토 요청이 없습니다. 이전 처리 이력은 그대로 유지됩니다.",112,462,20,SKY)
		if logs: line(logs.back().evidence+"  ·  "+logs.back().reason,112,548,1280)
	if due<0: button("next","폐관하고 연구하기   →",Rect2(1162,735,364,55),true)
	else: label("날짜 순서로 검토하세요.  근거 0.50 P  ·  처리 0.50 P",76,761,17,SKY)
	foot("승인은 제안만 전달합니다. 정정과 구매는 당직 사서가 맡습니다.")

func _card(c: Dictionary, due: int) -> void:
	var item: Dictionary=c.item
	var info: String=Cases.NAMES[c.kind]
	if c.route=="review":
		if c.id==p.priority:
			info="현장 결과 불일치 · 다시 열린 문의" if c.reopened else "발송 보류 · 근거 첨부"
			info+="    /    우선 확인"
		else: info+="    /    일반 검토함"
	if c.field!="": info+="    /    "+Field.NAMES[c.field]
	line(c.id+"     "+info,107,383,1340,18,GOLD if c.route=="review" else MINT,true)
	line(item.prompt,107,437,1330,22,WHITE,true)
	if c.score>=0:
		line("처리 확정    +%.2f P     ·     "%(c.score/100.0)+item.reason,107,515,1330,20,MINT)
		line(item.rows[item.proof],107,575,1330,19,PALE)
		label("사서 인계" if c.action==2 or c.score!=100 else "검토 요청" if c.action else "승인 완료",107,656,18,SKY)
		return
	var enabled: bool=p.selected==due
	for i in 2:
		button("pin"+str(i),item.rows[i],Rect2(107,484+73*i,930,61),false,c.pin==i,enabled)
		button("send"+str(i),item.actions[i] if c.field!="" else ("사서 확인" if i else "보고서 제출" if c.kind in Period.STAFF else "답변 발송"),Rect2(1060,484+i*73,426,61),i==0,false,enabled and c.pin>=0)
	button("send2","판단 없이 인계   ·   0 P",Rect2(1060,641,426,48),false,false,enabled)
	line(c.get("referral","근거 한 줄을 고정하세요.") if enabled else "앞선 날짜의 검토부터 마쳐 주세요.",107,665,912,17,SKY)
