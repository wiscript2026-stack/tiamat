extends "res://solbit_screen.gd"

const LIBRARY := preload("res://art/library.svg")
const NIGHT := preload("res://art/branch_night.svg")
var details:=false
var offset:=0

func act(key: String) -> void:
	match key:
		"next":
			if state.advance_invoice(): game.save()
		"open": game.advance_shift()
		"details": details=not details
		"previous": offset=maxi(0,offset-5)
		"more": offset+=5

func back() -> bool:
	if super.back(): return true
	if not details: return false
	details=false
	queue_redraw()
	return true

func _draw() -> void:
	var connected: bool=state.phase=="connected"
	var seen: bool=state.phase=="next_open"
	head("Chapter 2 · 새 도서관 연결" if connected else "두 번째 송장","TIAMAT    /    기관 연결", "두 번째 공공도서관     /     연결됨" if connected else "Chapter 1   ·   솔빛 공공도서관     ·     자동화 10/10")
	box(Rect2(72,249,686,520))
	box(Rect2(782,249,746,520))
	if connected: _branch()
	else: _parcel()
	if details: _followups()
	elif connected:
		label("현지 대출 규정 · 확인 필요",828,312,27,GOLD,bold)
		line("이 도서관에서는 아직 자동 발송할 수 없습니다.",830,373,624,20,PALE)
		label("현지 배포    0종",830,434,20,SKY)
		label("보유 기술    %d개     /     "%jobs.lab.owned.size()+Lab.NAMES.get(jobs.lab.profile,"실험 설정 미선택"),830,486,20,WHITE)
		label("재확인       "+("이용자 재개" if state.review_owner=="patron" else "발송 전 확인"),830,535,20,WHITE)
		button("details","솔빛 후속 의뢰    %d건   →"%state.handover.size(),Rect2(831,648,647,64))
	else:
		label("솔빛 · 운영 중",829,306,22,MINT,bold)
		label("두 번째 공공도서관",829,378,27,WHITE,bold)
		line("솔빛의 자동화 10종은 계속 운영됩니다.",830,445,646,20,PALE)
		line("새 도서관에서도 연구한 기술과 남은 예산을 사용할 수 있습니다.",830,495,646,20,PALE)
		line("다음 개관 때 연결됩니다." if seen else "새 도서관에서 연결을 요청했습니다.",830,583,646,19,GOLD)
		button("open" if seen else "next","다음 개관    N" if seen else "연결 요청 확인",Rect2(831,653,647,62),true)
	foot("E   솔빛 기록     ·     Esc   타이틀로 돌아가기     ·     이 화면에서 이어할 수 있습니다." if connected else "한 번 배포한 솔빛 기능은 그대로 운영됩니다. 현장 회신은 후속 의뢰로 이어집니다.")

func _parcel() -> void:
	label("TIAMAT     /     DISPATCH     02",120,307,19,SKY,mono)
	draw_colored_polygon(PackedVector2Array([Vector2(193,409),Vector2(226,366),Vector2(605,366),Vector2(638,409)]),Color("daaa77"))
	strip(Rect2(193,409,445,270),Color("b78359"),3,Color("f4bf89"))
	draw_rect(Rect2(372,409,70,270),Color("dbac74"))
	draw_line(Vector2(407,367),Vector2(407,409),Color("996e4a"),3)
	strip(Rect2(264,468,302,151),Color("effff9"),4)
	label("PUBLIC LIBRARY   /   02",286,501,18,INK,mono)
	label("두 번째 공공도서관",286,547,23,INK,bold)
	for i in 54: draw_rect(Rect2(287+4.7*i,577,1+i%3,22),INK)
	label("두 번째 공공도서관으로 보낼 송장입니다.",122,725,17,PALE)

func _branch() -> void:
	draw_texture_rect_region(NIGHT,Rect2(112,301,602,266),Rect2(1300,0,1004,444))
	draw_texture_rect(LIBRARY,Rect2(117,620,139,76),false)
	label("솔빛 · 운영 중",292,638,25,MINT,bold)
	label("배포 10/10   ·   사서 검토 절차 유지",292,682,18,SKY)

func _followups() -> void:
	label("솔빛 후속 의뢰",828,312,26,WHITE,bold)
	if state.handover.is_empty(): label("미확인 현장 회신이 없습니다.",828,404,19,SKY)
	for i in range(offset,mini(state.handover.size(),offset+5)):
		var id: String=state.handover[i]
		var title: String=state.Story.TITLES.get(id,state.Period.Field.NAMES.get(id,id))
		line("확인 대기     /     "+title,830,385+48*(i-offset),620,19,PALE)
	button("previous","이전",Rect2(830,650,162,58),false,false,offset>0)
	button("more","다음",Rect2(1003,650,162,58),false,false,offset+5<state.handover.size())
	button("details","연결 화면",Rect2(1179,650,293,58),true)
