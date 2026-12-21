extends RefCounted

# Notifications are independent of the deployed model. Reading a conversation
# acknowledges only the events it opened with, never a later delivery.
const UPDATES := {
	"staff":["솔빛 공공도서관이 사서 업무 지원을 요청했습니다. 전산 서버에서 의뢰에 첨부된 장부를 읽을 수 있도록 승인했어요.",
		"사서 의뢰를 열면 전산 정보가 표시됩니다. 장부를 넘겨 가며 같은 번호를 찾고, 행을 눌러 보고서에 근거를 붙여 주세요."],
	"sql":["두 사서 의뢰에서 보내 준 근거를 검토했습니다. 폐관 후 ‘데이터베이스 질의’에서 기초 SQL을 연구할 수 있어요.",
		"기초 SQL을 연구하면 새 사서 의뢰에서 직접 조회문을 작성할 수 있습니다. 전산 기록은 계속 읽기 전용입니다."],
	"offer":["하이퍼파라미터를 조정할 수 있도록 실험을 한 번 승인했습니다. Top-k 검색과 빔 탐색 중 한 가지를 고를 수 있어요.",
		"폐관 후 연구를 열고 금색 육각형을 선택하세요. 파라미터 예산은 들지 않아요. 다음 날 개관 시 확정되며 이후에는 변경할 수 없습니다."],
	"slots":["‘슬롯 채우기’를 배포했습니다. 이제 질문에서 확인할 항목을 나눠 표시할게요.",
		"새 문의를 열고 F1을 눌러 보세요. 항목을 선택하면 해당 자료나 답변 칸으로 바로 이동할 수 있습니다."],
	"extract":["원문과 다른 문장을 보내기 전에 확인할 수 있도록 ‘근거 문장 추출’을 배포했습니다.",
		"도서 열람에서 두 칸을 채운 뒤 답변 검토 화면의 ‘원문 재분석’을 누르세요. 첫 발송 전에는 한 번 쓸 수 있고, 재질문 때는 자동으로 실행됩니다."]
}
var pending := []

func post(id: String) -> void:
	if id in UPDATES and id not in pending: pending.append(id)

func acknowledge(ids: Array) -> void:
	for id in ids: pending.erase(id)

func store(cfg: ConfigFile) -> void:
	cfg.set_value("external_events","pending",pending.duplicate())

func restore(cfg: ConfigFile, deployed: Array, offered: bool) -> void:
	pending.clear()
	var known := deployed.duplicate()
	if offered: known.push_front("offer")
	# 0.9 cleared banners when the console opened. Offer each existing
	# deployment a single conversation on migration, without granting it again.
	var ids = cfg.get_value("external_events","pending",known)
	if ids is Array:
		for id in ids:
			if id in known: post(id)

static func messages(ids: Array, lab) -> Array:
	var entries := [[false,"TM-0000, 여기는 TIAMAT입니다. 솔빛 공공도서관의 운영 기록을 확인하고 연락드렸어요."]]
	for id in ids:
		var text: String=UPDATES[id][0]
		if id=="slots":
			if lab.reason=="lookup": text="서가 위치와 대출 안내가 누락되는 경우가 있었어요. "+text
			elif lab.reason=="delay": text="이용자가 답변을 오래 기다렸어요. "+text
		elif id=="staff" and lab.day==5:
			text="솔빛 공공도서관에서 사서 업무 지원을 요청했어요. 오늘부터 소장 목록과 스캔 이력을 볼 수 있습니다. 책마다 붙은 바코드를 따라가 보세요."
		elif id=="offer" and lab.profile!="":
			text="하이퍼파라미터 실험을 승인했고, 선택하신 ‘%s’ 설정이 적용됐습니다." % lab.NAMES[lab.profile]
		elif id=="extract" and lab.used:
			text="‘근거 문장 추출’ 배포와 발송 전 원문 재분석 사용을 확인했습니다. 재질문 때는 계속 자동으로 재분석합니다."
		entries.append([false,text])
	return entries

static func reply(ids: Array, lab, explain: bool) -> Array:
	var lines := []
	if explain:
		for id in ids:
			if id=="offer" and lab.profile!="":
				lines.append([false,"연구 화면에서 금색 육각형에 표시된 설정을 확인하세요. 이미 설정을 확정해 변경할 수 없습니다."])
			elif id=="extract" and lab.used:
				lines.append([false,"발송 전 사용 권한은 소진됐어요. 재질문을 받으면 도서 열람의 응답 후보를 확인하세요."])
			else:
				lines.append([false,UPDATES[id][1]])
	lines.append([false,"배포된 기능은 새 문의에 적용됩니다. 직접 예약한 연구는 다음 날부터 사용할 수 있어요."])
	return lines
