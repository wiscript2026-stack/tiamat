extends "res://solbit_screen.gd"

const Story := preload("res://solbit_story.gd")
var a: Dictionary
var id: String
var incident:=false

func start(controller) -> void:
	super.start(controller)
	a=state.story.active
	id=a.id
	incident=id in Story.PAY

func act(key: String) -> void:
	var reviewing: bool=a.get("reviewing",false)
	if key=="recheck" and a.has("score") and a.score<150:
		a.reviewing=true
	elif key.begins_with("pin/"):
		var parts:=key.split("/")
		if not a.has("score") or reviewing: a.answers[int(parts[1])]=int(parts[2])
	elif key in ["confirm","delegate"]:
		if reviewing:
			if key=="delegate": a.answers=a.submitted.duplicate()
			elif Story.grade(id,a.answers)<150:
				message="사서의 설명과 다른 판단이 남아 있습니다. 원래 기록으로 돌아가 다시 확인할 수 있습니다."
				return
			a.reviewing=false
		elif not Story.settle(jobs,key=="delegate"): return
		game.audio.play("receive")
	elif key=="next" or key.begins_with("choice"):
		if reviewing: return
		if id=="contract" and a.step==0:
			a.step=1
		else:
			if not Story.finish(jobs,int(key.right(1)) if key!="next" else -1): return
			if id in ["reply_a","reply_c"]:
				if a.replay:
					if state.followup()!="": Story.begin(jobs,state.followup(),true)
				else: state.advance(jobs)
			game.go("core")
			return
	else: return
	game.save()

func _draw() -> void:
	var tag:="당직 기록"
	if id in ["reply_a","reply_c","duty"]: tag="당직 회신    %d / 3"%(Story.RETURN.find(id)-2)
	head(Story.TITLES[id],"Chapter 1     /     솔빛 공공도서관",("솔빛 후속 의뢰     /     " if a.replay else "")+tag+"     ·     "+("현장 기록과 장부를 대조하세요." if incident else "솔빛 공공도서관에서 보낸 처리 결과입니다."))
	if incident: _incident()
	else: _scene()
	foot("후속 의뢰는 기록을 보완하며 근무일과 예산을 바꾸지 않습니다." if a.replay else "검토 시간에는 응답 시계가 멈춥니다. 처리한 의뢰는 E 키로 다시 볼 수 있습니다.")

func _scene() -> void:
	box(Rect2(73,249,1453,414))
	label("솔빛 공공도서관    /    당직 기록",112,300,18,MINT,bold)
	draw_line(Vector2(110,331),Vector2(1489,331),EDGE)
	for i in a.lines.size():
		line(a.lines[i].replace("\n"," "),113,379+i*56,1350,22,WHITE if i==0 else PALE,i==0)
	button("next","다음 회신   →" if id in ["reply_a","reply_c"] else "확인   →",Rect2(1125,704,401,68),true)

func _incident() -> void:
	var reviewing: bool=a.get("reviewing",false)
	var settled:=a.has("score") and not reviewing
	if settled and a.score<150 and a.step==0 and Story.grade(id,a.answers)<150:
		button("recheck","근거 다시 대조",Rect2(1260,138,267,54))
	if reviewing: label("재검토 중    /    확정한 보상 유지",1210,163,18,GOLD)
	for i in a.lines.size(): line(a.lines[i],80,257+i*36,1430,19,MINT if i==0 else PALE,i==0)
	for i in 3:
		var y:=366+i*100
		var row: Array=Story.EVIDENCE[id][i]
		box(Rect2(74,y,1452,87))
		line(row[0],102,y+43,580,19,WHITE,true)
		if not settled:
			for k in 2: button("pin/%d/%d"%[i,k],row[k+1],Rect2(700+k*400,y+15,385,57),false,a.answers[i]==k)
		else:
			var correct: bool=a.submitted[i]==row[3]
			var author: String=("직접 확인     +0.50 P" if not a.replay else "직접 확인") if correct else "사서 재확인"
			if not correct and a.answers[i]==row[3]: author+=" · 수정"
			line(author,710,y+43,243,18,MINT if correct else GOLD)
			line(row[row[3]+1],972,y+43,512,20,PALE,true)
	if not settled:
		if id=="copy_48" and a.answers[0]==0: line("07번의 B는 기한이 26일입니다. 정상 사본까지 정정할까요?",78,729,738,18,GOLD)
		if id=="return_claim" and a.answers[2]==1: line("사서   이 한 권을 넣은 시각은 어디에 적혀 있죠?",78,729,737,18,GOLD)
		button("delegate","원래 기록으로" if reviewing else "나머지는 사서에게 인계",Rect2(851,701,310,62))
		button("confirm","수정 기록 남기기" if reviewing else "세 가지 판단 확정",Rect2(1177,701,350,62),true,false,-1 not in a.answers)
	elif id=="return_claim":
		for i in 2: button("choice"+str(i),Story.PRIORITIES[i],Rect2(74+i*735,704,717,62))
	else:
		var reply: String="사서   정확한 투입 시각은 몰라도 기한 내 반납은 확인됩니다. 제가 정정할게요." if id=="sealed_bin" else "사서   A와 B는 따로 살피고, C는 승인 기록으로 정정하겠습니다."
		if id=="contract": reply="당직 인계 절차를 포함한 계약 보고를 완료했습니다." if a.step else "재확인 시간은 측정 기록이 없어 보고서에서 제외했습니다."
		line(reply,81,736,1022,19,MINT)
		button("next","계약서 전달   →" if id=="contract" and not a.step else "확인   →",Rect2(1157,701,370,62),true)
