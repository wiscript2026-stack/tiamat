extends RefCounted

# All updates delivered together share one conversation and one player reply.
const TITLES := {
	"staff":"사서 업무 지원", "sql":"기초 SQL 연구 승인", "offer":"하이퍼파라미터 승인",
	"slots":"슬롯 채우기 배포", "extract":"근거 문장 추출 배포"
}
const UPDATES := {
	"staff":["솔빛 공공도서관이 사서 업무 지원을 요청했습니다. 전산 서버에서 의뢰에 첨부된 장부를 읽을 수 있도록 승인했어요.",
		"사서 의뢰를 열면 전산 정보가 표시됩니다. 장부를 넘겨 가며 같은 번호를 찾고, 행을 눌러 보고서에 근거를 붙여 주세요."],
	"sql":["두 사서 의뢰에서 보내 준 근거를 검토했습니다. 폐관 후 ‘사서 전산’에서 기초 SQL을 연구할 수 있어요.",
		"기초 SQL을 연구하면 새 사서 의뢰에서 직접 조회문을 작성할 수 있습니다. 전산 기록은 계속 읽기 전용입니다."],
	"offer":["하이퍼파라미터를 조정할 수 있도록 실험을 한 번 승인했습니다. Top-k 검색과 빔 탐색 중 한 가지를 고를 수 있어요.",
		"폐관 후 연구를 열고 금색 육각형을 선택하세요. 파라미터 예산은 들지 않아요. 한 번 확정하면 변경할 수 없습니다."],
	"slots":["‘슬롯 채우기’를 배포했습니다. 이제 질문에서 확인할 항목을 나눠 표시할게요.",
		"새 문의를 열고 F1을 눌러 보세요. 항목을 선택하면 해당 자료나 답변 칸으로 바로 이동할 수 있습니다."],
	"extract":["원문과 다른 문장을 보내기 전에 확인할 수 있도록 ‘근거 문장 추출’을 배포했습니다.",
		"도서 열람에서 두 칸을 채운 뒤 답변 검토 화면의 ‘원문 재분석’을 누르세요. 첫 발송 전에는 한 번 쓸 수 있고, 재질문 때는 자동으로 실행됩니다."]
}
var pending := []
var history := []
var previous := []
var reply_index := -1

func post(id: String) -> void:
	if id in UPDATES and id not in pending and id not in previous and not history.any(func(record): return id in record.ids):
		pending.append(id)

func acknowledge(ids: Array) -> void:
	for id in ids: pending.erase(id)
	reply_index=-1

func complete(ids: Array, lines: Array, day: int, night: bool) -> void:
	if ids.is_empty() or not ids.all(func(id): return id in pending): return
	# Keep the exact text. A later profile selection or use of an ability can
	# change both the announcement and the optional explanation.
	history.append({"ids":ids.duplicate(),"day":day,"night":night,"lines":lines.duplicate(true)})
	acknowledge(ids)

func store(cfg: ConfigFile) -> void:
	cfg.set_value("external_events","pending",pending.duplicate())
	cfg.set_value("external_events","history",history.duplicate(true))
	cfg.set_value("external_events","reply_index",reply_index)

func restore(cfg: ConfigFile, deployed: Array, offered: bool) -> void:
	pending.clear()
	history.clear()
	previous.clear()
	reply_index=-1
	var known := deployed.duplicate()
	if offered: known.push_front("offer")
	# 0.9 cleared banners when the console opened. Offer each existing
	# deployment a single conversation on migration, without granting it again.
	var ids = cfg.get_value("external_events","pending",known)
	if ids is Array:
		for id in ids:
			if id in known: post(id)
	var choice=cfg.get_value("external_events","reply_index",-1)
	if not pending.is_empty() and choice is int and choice in [0,1]: reply_index=choice
	var records=cfg.get_value("external_events","history",[])
	if not records is Array: return
	var seen := pending.duplicate()
	for record in records:
		if not record is Dictionary or not record.get("ids") is Array or record.ids.is_empty(): continue
		if not record.ids.all(func(id): return id in known and id in TITLES and id not in seen): continue
		if not record.get("day") is int or record.day<1 or not record.get("night") is bool: continue
		if not record.get("lines") is Array or record.lines.is_empty(): continue
		if not record.lines.all(func(line): return line is Array and line.size()==2 and line[0] is bool and line[1] is String): continue
		history.append(record.duplicate(true))
		seen.append_array(record.ids)
	# Older saves kept granted updates and unread IDs only. The difference
	# identifies past announcements, but gives us no date or player response.
	if ids is Array:
		for id in known:
			if id in TITLES and id not in seen: previous.append(id)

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
	if "offer" in ids and lab.profile=="":
		lines.append([false,"대화를 마치면 야간 연구에서 설정을 선택할 수 있어요. 선택한 설정은 다음 날부터 새 문의에 적용됩니다." if explain else "이제 야간 연구에서 설정 하나를 선택할 수 있어요. 파라미터 예산은 들지 않습니다."])
	elif ids==["staff"]:
		lines.append([false,"사서 의뢰가 들어오면 전산 정보에서 장부를 확인해 주세요."])
	else:
		lines.append([false,"배포된 기능은 새 문의에 적용됩니다. 폐관 후에는 파라미터 예산으로 직접 연구할 수 있어요."])
	return lines
