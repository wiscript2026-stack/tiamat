extends RefCounted

const Story := preload("res://solbit_story.gd")
const NAMES := {"edition":"한 단어의 차이","access":"책은 3층에 있습니다","club":"여섯 명의 독서회",
	"alley":"사라진 골목","paper":"전산이 멈춘 40분","zero":"문의 0건"}
const KINDS := {"edition":"lookup","access":"lookup","club":"recommend","alley":"lookup","paper":"pickup","zero":"monthly"}
const DATA := {
	"edition":["『바다』 큰글자판을 찾습니다. 일반판 재고만 남았습니다. 제목에서 지킬 낱말은?",
		"큰글자판   /   일반판 A 1권 · 큰글자판 B 0권","바다   /   같은 제목의 책은 판본을 합산",
		"일반판으로 대체","판본을 나누어 확인","다음 초안부터 일반판과 큰글자판의 재고를 나란히 표시합니다."],
	"access":["3층 서가가 맞았지만 이용자는 돌아왔습니다. 이동에 쓸 수 있는 시간은 15분입니다.",
		"승강기 고장  /  계단 왕복 12분  /  열람 가능 3분","3층 서가 번호  /  승강기 정상 운행 시 2분",
		"1층 전달 요청","동의 후 재방문","카렌   직원이 1층에서 책을 건넸고 이용자가 읽었어요.","카렌   시간을 정해 다시 오셨어요. 이번에는 열람을 마쳤어요."],
	"club":["기존 예약을 지켜야 합니다. 회차별 여유는 일반 2·큰글자 1, 일반 1·큰글자 1·오디오 1입니다.",
		"1차 일반 2 · 큰글자 1     /     2차 일반 1 · 큰글자 1 · 오디오 1","1차 일반 3     /     2차 큰글자 2 · 오디오 1",
		"두 회차로 배치 요청","기존 예약 취소 요청","독서회   여섯 명 모두 참여했어요. 다른 분들의 예약도 그대로입니다."],
	"alley":["지도 ① 옛 샘골  ·  ② 철길 이설 전  ·  ③ 지금의 물빛길. 공통 지형을 찾아 주세요.",
		"①②③  /  급수탑 서쪽, 옛 철길 남쪽의 꺾인 길","②③  /  이설한 철길만 대조",
		"지명 연결 요청","확인 전까지 병기","사서   다음 검색에서 ‘샘골’을 물빛길로 연결해요.","사서   다음 목록의 지명은 ‘샘골 · 물빛길’입니다."],
	"paper":["정전 40분. 전산 예약 R-19와 수기 접수 R-24가 같은 사본을 가리킵니다.",
		"B-17  /  R-19 14:03 전산 · R-24 14:22 수기","B-71  /  R-22 14:06 수기 한 건",
		"전체 대조 요청","해당 사본만 보류","사서   전체 대조 후 대기 8명 중 6명에게 연락했습니다. 남은 대기 2명.","사서   B-17만 보류했습니다. 대기 8명 중 해당 사본 2명이 확인을 기다려요."],
	"zero":["어린이실 통계에 재문의가 없습니다. 창구에서는 여섯 장의 쪽지를 보냈습니다.",
		"재문의 0건   /   현장 쪽지 6건  ·  신고 경로 점검 필요","재문의 0건   /   불편 없음으로 집계",
		"집계 유지","사후 신고 경로 열기","사서   쪽지 6건을 현장 확인 대상으로 등록했습니다."]}

# Incoming clues are queued once, separately from paid dispatch. The first
# outstanding request gets a card only after the training prerequisites.
static func enqueue(s, key: String) -> void:
	if key in s.story.get("done",{}): return
	var queue: Array=s.story.get("queue",[])
	if key not in queue: queue.append(key)
	s.story.queue=queue

static func incoming(s, live: Array, received: Array) -> String:
	if not s.campaign: return ""
	var done: Dictionary=s.story.get("done",{})
	# Attachments arrive with their corresponding service. Enqueue simultaneous
	# claims in desk order, even while a practice report occupies the last slot.
	if "lookup" in received: enqueue(s,"edition")
	if s.story.get("received",false) or "edition" in done: enqueue(s,"access")
	if "recommend" in received and "pickup" in received: enqueue(s,"club")
	if "edition" in done and "lookup" in received: enqueue(s,"alley")
	if "trace" in received and "pickup" in received: enqueue(s,"paper")
	if live: enqueue(s,"zero")
	var queue: Array=s.story.get("queue",[])
	return "" if queue.is_empty() else queue[0]

static func previous(s, kind: String) -> String:
	for k in KINDS:
		if KINDS[k]!=kind or k not in s.story.get("done",{}): continue
		var lines: Array=s.story.done[k].lines
		if lines.size()>1: return "현장 기록    /    "+NAMES[k]+"    ·    "+lines[1][1]
	return ""

static func build(key: String, owner: String, flip: int) -> Dictionary:
	var d: Array=DATA[key]
	var rows:=[d[1],d[2]]
	if flip==1: rows.reverse()
	var actions:=[d[3],d[4]]
	var reply: String=d[5]
	if key=="zero" and owner=="patron":
		actions[1]="가려진 재개 버튼 복구"
		reply="카렌   확대하면 가려지던 버튼을 복구했어요. 익명 번호로 재개할 수 있어요."
	return {"kind":KINDS[key],"prompt":d[0],"rows":rows,"proof":flip,"decision":0 if key=="club" else 1,
		"actions":actions,"policy":d.size()==7,"reason":reply}

static func complete(s, c: Dictionary) -> void:
	var k: String=c.field
	var reply: String=c.item.reason
	if c.action==2 or c.score<100:
		reply="당직 사서가 이어서 근거를 대조합니다. 현장 결과는 확인 중입니다."
		if k not in s.handover: s.handover.append(k)
	elif c.item.policy and c.action==1: reply=DATA[k][6]
	c.item.reason=reply
	var lines:=[c.item.prompt,c.item.rows[c.item.proof]]
	if c.action!=2: lines.append(c.item.actions[c.action])
	lines.append(reply)
	Story.record(s,k,c.day,lines,false)
	s.story.done[k].title=NAMES[k]
	s.story.queue.erase(k)
