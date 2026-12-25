extends RefCounted

const GROUPS := {"auto_lookup":["lookup"], "auto_reading":["title","summary","recommend"],
	"auto_staff":["trace","merge","buy","pickup","issues","monthly"]}
const COST := {"auto_lookup":100,"auto_reading":200,"auto_staff":300}
const LABELS := {"auto_lookup":"도서 조회","auto_reading":"도서 열람","auto_staff":"사서 전산"}
const NAMES := {"lookup":"도서 조회","title":"제목 찾기","summary":"두 문장 요약","recommend":"두 권 추천",
	"trace":"사본 추적","merge":"중복 서지","buy":"구입 검토","pickup":"예약 서가","issues":"잡지 입고","monthly":"월보 대조"}
const MODES := ["normal","exception"]

static func group(kind: String) -> String:
	for key in GROUPS:
		if kind in GROUPS[key]: return key
	return ""

static func kind_of(task: Dictionary) -> String:
	if task.has("staff"): return task.staff if task.staff in GROUPS.auto_staff else ""
	return {1:"lookup",2:"title",3:"summary",4:"recommend"}.get(task.get("kind",1),"")

# The locked row belongs to the request, even when another edition has stock.
const PAIRS := {
	"title":[
		["비 오는 역에서 ‘표 대신 잎을 건넸다’는 책을 찾습니다.  후보  ·  초록 표",
		 "초록 표  p.12  /  비 오는 역에서 표 대신 잎을 건넸다.","첫차  p.7  /  비 오는 역에서 우산을 폈다.","장면과 인용문이 모두 맞는 책이 하나입니다."],
		["‘비 오는 역에서 기다리는 장면’만 기억납니다.  후보  ·  초록 표",
		 "초록 표 · 첫차  /  두 책 모두 비 오는 역에서 기다린다.","초록 표  /  초판 발행 2017년","두 작품을 구분할 인용문이나 다른 단서가 없습니다."]],
	"summary":[
		["초판 요약  ·  해가 졌다. 등대에 불이 켜졌다.",
		 "초판  p.5 ‘해가 졌다’  /  p.8 ‘등대에 불이 켜졌다’","개정판  p.9 ‘아침이 밝았다’","초판의 서로 다른 두 대목에서 확인됩니다."],
		["결말을 뺀 초판 요약  ·  해가 졌다. 범인은 선장이었다.",
		 "초판 p.5 ‘해가 졌다’  /  ‘범인은 선장’은 개정판 마지막 장에만 있음","초판  p.8 ‘등대에 불이 켜졌다’","두 번째 문장은 다른 판의 결말입니다."]],
	"recommend":[
		["낮에는 숲, 밤에는 별을 보고 싶어요. 각각 한 권씩 빌려 주세요.",
		 "숲 산책  /  낮길 지도 1권  +  밤하늘  /  별자리표 1권","숲 산책  /  낮길 지도 1권  +  숲 산책  /  부록","용도가 다른 두 책 모두 대출할 수 있습니다."],
		["숲 산책과 밤하늘을 오늘 빌릴 수 있다고 추천할까요?",
		 "숲 산책  /  1권  +  밤하늘  /  전권 대출 중","밤하늘  /  대출용 총 3권","전체 소장 권수와 지금 빌릴 수 있는 권수를 구분하세요."]],
	"trace":[
		["B-032의 재점검 장소로 분류대를 제안합니다.",
		 "B-032  /  08:55 대출대 → 09:17 분류대","B-023  /  09:19 대출대","해당 바코드의 마지막 스캔입니다. 현재 위치 확정은 아닙니다."],
		["B-032의 마지막 위치를 분류대로 보고할까요?",
		 "B-032  /  09:17 스캔 분류대  ·  09:17 수기 이동표 1층","B-023  /  09:18 분류대","같은 사본의 같은 시각 기록이 서로 다릅니다."]],
	"merge":[
		["『항만』 M14와 M27을 중복 검토 대상으로 보고합니다.",
		 "M14 · M27 모두 P-413  /  초판  /  항만기록회  /  인쇄본","M32  /  P-413R  /  개정판  /  부록 포함","식별번호와 판, 발행처, 형태가 모두 일치합니다."],
		["『항만』 M14와 M32를 같은 판으로 보고할까요?",
		 "M14  /  초판     M32  /  제목만 기록, 판 표시 없음","M27  /  항만기록회  /  초판","제목만으로 판본을 결정할 수 없습니다."]],
	"buy":[
		["대기 2명당 1권 기준입니다. 추가 1권을 제안합니다.",
		 "대기 8명  /  소장 2권  /  주문 2권 중 취소 1권","누적 대출 8건  /  대출 중 2권","필요한 4권에서 소장 2권과 유효 주문 1권을 뺍니다."],
		["대기 8명을 기준으로 추가 구입 수량을 계산할까요?",
		 "예약 장부 8명  /  창구 12명  /  취소자 포함 여부 미상","소장 2권  /  주문 2권","취소를 반영한 실제 대기 인원부터 확인해야 합니다."]],
	"pickup":[
		["09:30 개관 전 만료된 미수령분 R37을 회수 대상으로 제안합니다.",
		 "R37  /  09:00 만료  /  미수령  /  승인 연장 없음","R73  /  09:40 만료  /  미수령","기한이 지났고 유효한 연장 승인이 없습니다."],
		["09:30 현재 회수 지시가 내려온 R37을 넘길까요?",
		 "R37  /  회수 지시 09:10  /  어제 승인한 연장 12:00까지 유효","R73  /  09:00 만료  /  미수령","유효한 연장과 회수 지시가 충돌합니다."]],
	"issues":[
		["독립 발행 3호의 입고를 문의하자고 보고합니다.",
		 "3호  /  문의 가능일 경과  /  최신 장부에 2·4호만 입고","다른 잡지  /  3·4호 합본 발행","개별 발행과 장부 기준일을 확인했습니다."],
		["3호의 입고 기록이 없습니다. 누락으로 보고할까요?",
		 "3호  /  문의 가능일 경과  /  입고 장부 동기화 진행 중","2호  /  지난달 입고 완료","동기화가 끝나지 않아 입고 누락으로 판단할 수 없습니다."]],
	"monthly":[
		["대출대 8건, 월보 10건으로 제출합니다.",
		 "대출 8 · 연장 2  /  이달 기준표  ·  대출대 연장 제외, 월보 포함","열람 2건  /  반납 8건","월보에만 연장 2건을 합산합니다."],
		["대출 8건과 연장 2건을 합쳐 월보 10건으로 제출할까요?",
		 "이달 기준표 없음  /  연장 포함 여부 미확인","지난달 기준표  /  월보에 연장 포함","지난달 기준을 이달에 그대로 적용할 수 없습니다."]],
	"lookup":[
		["일반판 A를 빌릴 수 있나요?  초안  ·  S-21에 한 권 있습니다.",
		 "A  일반판  /  S-21  /  대출 가능 1권","B  큰글자판  /  S-22  /  대출 중","일반판의 서가와 재고가 모두 일치합니다."],
		["큰글자판 B를 찾습니다.  초안  ·  일반판 A가 한 권 있습니다.",
		 "B  큰글자판  /  S-22  /  대출 중","A  일반판  /  S-21  /  대출 가능 1권","요청한 큰글자판의 대출 기록을 확인하세요. 일반판 재고로 대신할 수 없습니다."]]
}

static func build(kind: String, mode: int, flip: int) -> Dictionary:
	if kind not in PAIRS or mode not in [0,1]: return {}
	var pair: Array=PAIRS[kind][mode]
	var rows := [pair[1],pair[2]]
	if flip==1: rows.reverse()
	return {"kind":kind,"key":kind+"."+MODES[mode],"prompt":pair[0],"rows":rows,
		"proof":flip,"decision":mode,"reason":pair[3]}

static func judge(item: Dictionary, row: int, action: int) -> int:
	if item.get("kind") not in NAMES or not item.get("rows") is Array or row<0 or row>=item.rows.size(): return 0
	if row!=item.get("proof") or str(item.rows[row]).is_empty(): return 0
	return 100 if action==item.get("decision") or (action in [0,1] and item.get("policy",false)) else 50

# A deployment grants permission only for a fully supported proposal.
static func route(item: Dictionary, live: Array) -> String:
	if item.get("kind") not in NAMES: return "review"
	if item.kind not in live: return "manual"
	if not item.get("rows") is Array or item.rows.size()!=2 or not item.rows.all(func(r): return r is String and not r.strip_edges().is_empty()): return "review"
	if not item.get("prompt") is String or not item.get("reason") is String or item.get("decision")!=0: return "review"
	if not item.get("proof") is int or judge(item,item.proof,0)!=100: return "review"
	return "auto"

static func receipt(item: Dictionary, id: String, day: int) -> Dictionary:
	return {"id":id,"day":day,"kind":item.kind,"evidence":item.rows[item.proof],"reason":item.reason}
