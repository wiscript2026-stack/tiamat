extends "res://solbit_screen.gd"

# Research and payment belong to the tree. This screen only verifies cases.
var group: String
var kind: String
var feedback := {}

func start(controller) -> void:
	super.start(controller)
	group=state.tab
	kind=state.focus if state.focus in Cases.GROUPS[group] else Cases.GROUPS[group].front()

func back() -> bool:
	if not super.back(): game.open_research(group)
	return true

func act(key: String) -> void:
	if key=="back_tree":
		game.open_research(group)
		return
	if key in Cases.GROUPS[group]:
		kind=key
		state.focus=kind
	elif key.begins_with("pick/") or key.begins_with("act/"):
		var parts:=key.split("/")
		var i:=int(parts[1])
		var choice:=int(parts[2])
		var item: Dictionary=state.pair(kind)[i]
		if state.passed(item) or group not in state.paid_auto: return
		feedback.erase(item.key)
		if parts[0]=="pick": state.selection[item.key]=choice
		else:
			var proof: int=state.selection.get(item.key,-1)
			if not state.verify(jobs,kind,i,proof,choice):
				feedback[item.key]="근거를 먼저 고정하세요." if proof<0 else ("다른 기록을 확인하세요." if proof!=item.proof else "처리 방식을 다시 선택하세요.")
			elif state.phase=="invoice_pending":
				game.go("core")
				return
			else: game.audio.play("receive")
	else: return
	game.save()

func _draw() -> void:
	var live: Array=state.deployed(jobs)
	var types: Array=Cases.GROUPS[group]
	head(Cases.LABELS[group]+" 자동화 검증","야간 연구    /    사례 검증",
		"분야 배포  %d/%d종      ·      전체 배포  %d/10종      ·      임무마다 두 사례를 모두 통과하면 자동으로 배포됩니다." % [state.count_group(group,live),types.size(),live.size()])
	button("back_tree","←   연구 트리",Rect2(1320,140,208,54))
	label("검증할 임무",76,268,18,SKY,bold)
	for i in types.size():
		var k: String=types[i]
		var status: String="배포 완료" if k in live else "%d/2 통과" % state.verified_count(k)
		button(k,"%s     ·     %s" % [Cases.NAMES[k],status],Rect2(72,306+i*69,332,57),false,k==kind)
	line(Cases.NAMES[kind],440,268,500,24,WHITE,true)
	label("사례 검증은 무료입니다.",1110,268,17,MINT,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,415)
	var pair: Array=state.pair(kind)
	for i in 2: _case(pair[i],i)
	var memo: String=state.Period.Field.previous(state,kind)
	foot(memo if memo!="" else "Esc   연구 트리로 복귀       ·       각 사례에서 근거 한 줄과 처리 방식을 선택하세요.")

func _case(item: Dictionary, i: int) -> void:
	var y:=317+i*238
	var done: bool=state.passed(item)
	box(Rect2(438,y,1090,224),MINT if done else EDGE)
	line("%02d    %s" % [i+1,item.prompt],462,y+35,1012,19,WHITE,true)
	if done:
		label("✓   검증 완료     ·     "+("사서 확인" if item.decision else "처리 승인"),464,y+93,19,MINT,bold)
		line(item.reason,464,y+154,990,18,PALE)
		return
	var pin: int=state.selection.get(item.key,-1)
	for j in 2:
		button("pick/%d/%d"%[i,j],item.rows[j],Rect2(462,y+69+j*52,652,45),false,pin==j)
		button("act/%d/%d"%[i,j],"사서 확인" if j else "보고서 제출" if group=="auto_staff" else "답변 발송",Rect2(1134,y+69+j*52,365,45),false,false,pin>=0)
	line(feedback.get(item.key,"근거를 고정하고 처리 방식을 고르세요.")+("  "+item.reason if item.key in feedback else ""),462,y+192,1036,16,GOLD if item.key in feedback else SKY)
