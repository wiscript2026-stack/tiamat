extends RefCounted

const Staff := preload("res://staff_cases.gd")
# Pre-release checkpoints may still refer to a private scene or an old
# after-hours choice. Neither is a pending library request.
const RETIRED := ["charger","bench","two_counts","button","minutes","sixth_name"]
const LOGS := {4:"thanks",5:"empty_shelf"}
const RETURN := ["return_claim","copy_48","sealed_bin","reply_a","reply_c","duty","contract"]
const PAY := ["return_claim","copy_48","sealed_bin","contract"]
const TITLES := {"thanks":"도서 조회 처리 내역","empty_shelf":"사본 추적 결과",
	"return_claim":"밤 11시 58분","copy_48":"마흔여덟 번째 책","sealed_bin":"어제의 마지막 수거함",
	"reply_a":"회신 1   /   사본 A","reply_c":"회신 2   /   사본 C","duty":"회신 3   /   당직 기록","contract":"솔빛 계약 보고"}
const PRIORITIES := ["창구에 기다리는 07번에게 먼저 접수증을 주세요.","같은 묶음의 통지 두 건을 우선 보류해 주세요."]
const BRIEF := {
	"reply_a":["수거함 2번의 봉인 기록을 확인해 사본 A의 연체 표시를 정정했습니다.","07번은 대출 기한을 지켰습니다. 정확한 투입 시각은 아직 모릅니다."],
	"contract":["반납함 사건의 처리 결과를 솔빛 공공도서관에 전달합니다.","접수된 문의와 정정된 사본을 구분하고, 재확인 시간은 기록이 있는 경우에만 기재하세요."]}

# Source rows, alternative interpretations and the correct source index.
const EVIDENCE := {
	"return_claim":[
		["07  /  A   대출대 원장 · 09.23까지","09.23 반납 기한","09.24 반납 기한",0],
		["07  /  문자에 남은 23:58","기계가 확인한 투입 시각","이용자의 진술",1],
		["수거 카트  /  09.24 00:12 × 48권","일괄 등록 시각","연체 확정 시각",0]],
	"copy_48":[
		["07   A · 23일 기한   B · 26일 기한","47명 전원 정정","서로 다른 사본 A와 B",1],
		["07   A 연체 표시  /  B 정상","A 보류 · B 유지","A와 B 모두 정정",0],
		["31   C · 23일 17:41 승인 → 30일까지","원래 기한을 유지","연장 승인으로 정정 요청",1]],
	"sealed_bin":[
		["사본 A  /  수거 목록 #02","수거함 2번","수거함 1번",0],
		["2번 봉인 대장  /  09.23 23:59","00:12에 봉인","23일 23:59에 봉인",1],
		["A  /  봉인 후 개봉까지 인계 서명 일치","기한 내 반납 확인","23:58 투입 확정",0]],
	"contract":[
		["이의 07번  /  정정 사본 A · C","문의 2건 · 정정 1건","문의 1건 · 정정 2건",1],
		["일괄 등록  /  47명 · 48권","검토 대상 47명","정정 대상 47명",0],
		["당직자의 재확인 시간  /  기록 없음","절감 시간 0분","절감 시간 미측정",1]]}

static func capture(j, t: Dictionary, d: Dictionary, solved: bool) -> void:
	var s=j.solbit
	if not s.campaign: return
	if j.days.day_number()!=4 or t.has("staff") or t.has("kind"): return
	var entries: Dictionary=s.story.get("lookups",{})
	entries[t.id]={"target":t.target,"outcome":"resolved" if solved else "timed_out" if j.active in j.timed_out else "departed","requests":d.requests,"thanks":t.thanks}
	s.story.lookups=entries

static func trace_lines(j) -> Array:
	var story: Dictionary=j.solbit.story
	var lines:=[]
	for t in j.tasks:
		if t.get("staff")!="trace": continue
		var previous: Dictionary={}
		for id in story.get("lookups",{}):
			var row: Dictionary=story.lookups[id]
			if row.target==t.target:
				previous=row
				story.match_id=id
				break
		var pins: Array=Staff.solution(t).pins
		var scan:=Staff.row(t,pins[1])
		lines.append("『%s』    /    %s    /    %s    /    %s"%[t.title,scan[0],scan[1],scan[2]])
		lines.append("사서가 제출된 스캔 기록을 확인했습니다." if j.tasks.find(t) in j.done else "사서가 장부를 대조해 사본을 직접 추적했습니다.")
		if previous.is_empty():
			lines.append("오늘 사본은 찾았지만 어제 서가에 누가 왔는지는 확인할 수 없습니다.")
			break
		match previous.outcome:
			"resolved": lines.append("이용자는 처음 안내에 고맙다고 답했지만, 당일에는 책을 찾지 못했습니다.")
			"departed": lines.append("이용자는 직접 찾아보겠다고 한 뒤에도 책을 찾지 못했습니다.")
			"timed_out": lines.append("응답 시간 초과 후 안내 데스크에서 문의를 접수했습니다.")
		lines.append(story.match_id+"   /   안내 당일 미수령. 다음 날 직원이 직접 전달했습니다.")
		story.received=true
	return lines if lines else ["대조할 추적 기록이 없습니다. 수령 결과는 미확인 상태입니다."]

static func lines(j, id: String) -> Array:
	var s=j.solbit
	match id:
		"thanks":
			var result:=[]
			for q in s.story.get("lookups",{}):
				var entry: Dictionary=s.story.lookups[q]
				var who: String=q+"   "+j.collection.book(entry.target).title+"   /   "
				match entry.outcome:
					"resolved": result.append(who+entry.thanks+"  (재질문 %d회)"%entry.requests)
					"departed": result.append(who+"이용자가 직접 찾기로 하고 떠났다.")
					"timed_out": result.append(who+"응답 시간 초과. 창구로 연결되지 않았다.")
			return result if result else ["당일에 접수한 도서 조회가 없습니다."]
		"empty_shelf": return trace_lines(j)
		"return_claim":
			var clues:=["사서   47명분을 한 번에 등록했어요.","이용자   23시 58분에 동생에게 책 넣었다고 보냈어요."]
			if s.review_owner=="patron": clues.reverse()
			return clues+["07  /  어젯밤에 반납함에 넣었는데 왜 연체죠?"]
		"copy_48":
			return ["07번이 회신을 받으러 다시 왔다." if s.priority=="hold" else "31번에게 문자가 발송됐다. 잘못 보낸 통지에는 정정 안내가 필요하다.",
				"47명  ·  48권  ·  연체 표시 2건  ·  이의 1건    /    24일 00:12 일괄 등록","나머지 45명은 한 권씩, 모두 25일 이후가 기한이다. C의 원래 기한은 23일이다."]
		"sealed_bin": return ["사서   수거 담당자의 인계 서명이 도착했어요.","수거함은 봉인한 뒤 24일 00:12에 처음 열었습니다."]
		"reply_c": return ["31번 C의 연장 승인이 확인됐다.","사서   발송을 보류해 잘못된 문자가 나가지 않았어요." if s.priority=="hold" else "사서   문자를 받은 31번에게 정정 안내를 보냈어요."]
		"duty": return ["당직표  /  "+("이용자의 익명 재개 요청" if s.review_owner=="patron" else "발송 전 사서에게 재확인 요청"),"07번  /  대출대 회신 완료.  31번  /  정정 완료.","담당자 확인 후 다음 근무자에게 인계합니다."]
	return BRIEF.get(id,[]).duplicate()

static func begin(j, id: String, replay:=false) -> void:
	if id not in RETURN: return
	var s=j.solbit
	s.phase="story"
	s.story.active={"id":id,"lines":lines(j,id),"answers":[-1,-1,-1],"step":0,"replay":replay}

# Only file operational records. Reopening the console must not post them
# twice, change the player's choices, or interrupt a shift with a cutscene.
static func at_night(j) -> void:
	var s=j.solbit
	if not s.campaign or not j.exhausted() or s.phase!="daily": return
	var day: int=j.days.day_number()
	var id: String=LOGS.get(day,"")
	if id!="" and id not in s.story.get("done",{}):
		record(s,id,day,lines(j,id))

static func record(s, id: String, day: int, transcript: Array, night:=true) -> void:
	var done: Dictionary=s.story.get("done",{})
	if id in done: return
	done[id]={"day":day,"night":night,"ids":[id],"title":TITLES.get(id,id),"lines":transcript.map(func(t): return [false,t])}
	s.story.done=done

static func grade(id: String, values: Array) -> int:
	var score:=0
	for i in 3:
		if values[i]==EVIDENCE[id][i][3]: score+=50
	return score

static func settle(j, delegate: bool) -> bool:
	var s=j.solbit
	var a: Dictionary=s.story.get("active",{})
	if a.get("id") not in PAY or a.has("score") or (-1 in a.answers and not delegate): return false
	a.score=grade(a.id,a.answers)
	a.submitted=a.answers.duplicate()
	a.delegate=delegate
	if not a.replay: s.ledger["S/"+a.id]=a.score
	return true

static func finish(j, choice: int) -> bool:
	var s=j.solbit
	var a: Dictionary=s.story.get("active",{})
	if a.is_empty(): return false
	var id: String=a.id
	if id in PAY and (not a.has("score") or a.get("reviewing",false)): return false
	if id=="return_claim" and choice not in [0,1]: return false
	var transcript: Array=a.lines.duplicate()
	if id=="return_claim" and s.priority=="":
		s.priority=["receipt","hold"][choice]
		transcript.append(PRIORITIES[choice])
	if id in PAY:
		var results: Dictionary=s.story.get("results",{})
		results[id]={"values":a.submitted,"replay":a.replay}
		s.story.results=results
		for i in 3:
			var row: Array=EVIDENCE[id][i]
			transcript.append(("직접 확인    " if row[3]==a.submitted[i] else "사서 재확인    ")+row[1+row[3]])
	if a.has("submitted") and a.answers!=a.submitted: transcript.append("사서가 확인한 근거를 다시 대조해 기록을 수정했습니다.")
	if id=="contract": transcript.append("당직 인계 절차를 포함한 계약 보고를 완료했습니다.")
	record(s,id,s.day(j),transcript,id not in RETURN)
	s.story.erase("active")
	s.phase="night" if s.anchor_day else "daily"
	s.handover.erase(id)
	return true

static func valid_answers(arr) -> bool:
	return arr is Array and arr.size()==3 and arr.all(func(n): return n is int and n in [-1,0,1])

static func restore(s, cfg: ConfigFile, j, amounts: Dictionary) -> void:
	var raw: Dictionary=s.dictionary(cfg,"story")
	var st: Dictionary=s.story
	for k in ["received","old_greeting"]:
		if raw.get(k)==true: st[k]=true
	if raw.get("match_id") is String: st.match_id=raw.match_id
	st.queue=[]
	if raw.get("queue") is Array:
		for k in raw.queue:
			if k in ["edition","access","club","alley","paper","zero"] and k not in st.queue: st.queue.append(k)
	st.lookups={}
	if raw.get("lookups") is Dictionary:
		for q in raw.lookups:
			var r=raw.lookups[q]
			if q is String and r is Dictionary and r.get("target") in j.collection.records and r.get("requests") is int and r.get("thanks") is String and r.get("outcome") in j.OUTCOMES: st.lookups[q]=r
	st.done={}
	if raw.get("done") is Dictionary:
		for k in raw.done:
			if k in RETIRED: continue
			var r=raw.done[k]
			if not r is Dictionary or not r.get("lines") is Array or not r.get("day") is int or not r.get("title") is String or r.get("ids")!=[k] or not r.get("night") is bool: continue
			if r.lines.is_empty() or not r.lines.all(func(l): return l is Array and l.size()==2 and l[0] is bool and l[1] is String): continue
			if k in LOGS.values() and r.title!=TITLES[k]:
				# Retain the old task evidence without the surrounding dialogue.
				if k=="thanks":
					record(s,k,r.day,lines(j,k))
				else:
					var report:=["사본 추적 결과를 확인할 수 없습니다."]
					if st.get("received",false): report=[st.get("match_id","도서 조회")+"   /   안내 당일 미수령. 다음 날 직원이 직접 전달했습니다."]
					if r.lines[0][1].begins_with("『"): report.push_front(r.lines[0][1])
					record(s,k,r.day,report)
			else: st.done[k]=r
	st.results={}
	if raw.get("results") is Dictionary:
		for k in raw.results:
			var r=raw.results[k]
			if k in PAY and k in st.done and r is Dictionary and valid_answers(r.get("values")) and r.get("replay") is bool: st.results[k]=r
	var a=raw.get("active")
	if j.exhausted() and a is Dictionary and a.get("id") in RETURN and not a.id in st.done and a.get("replay") is bool and valid_answers(a.get("answers")) and a.get("lines") is Array and a.lines.all(func(l): return l is String) and a.get("step") in range(10):
		if a.has("score") and (a.id not in PAY or not valid_answers(a.get("submitted")) or a.score!=grade(a.id,a.submitted)):
			a.erase("score")
			s.damaged=true
		if not a.has("score") or not a.get("reviewing") is bool: a.erase("reviewing")
		st.active=a
		s.phase="story"
	if s.anchor_day!=10: return
	for id in RETURN:
		var current: bool=st.get("active",{}).get("id")==id
		if current and st.active.replay: break
		if not current and id not in st.done: break
		if not current and st.done[id].day!=s.anchor_day+s.elapsed+1:
			s.damaged=true
			break
		s.elapsed+=1
		if id in PAY:
			var data: Dictionary=st.results.get(id,{})
			var values=st.active.get("submitted") if current else data.get("values")
			if values!=null and not data.get("replay",false):
				var key: String="S/"+id
				var reward:=grade(id,values)
				if amounts.get(key)==reward and amounts[key] is int: s.ledger[key]=reward
				else: s.damaged=true
		if current: break
