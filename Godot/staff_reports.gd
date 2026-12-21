extends "res://staff_ledger.gd"

# Open-ended reports have no fixed number of target rows. A pin identifies
# the same original row whether it came from a paper ledger or a SQL group.
const KINDS := ["pickup","issues","monthly"]
const ACTIVITIES := ["신규","연장","관내"]
const CAUSES := ["연장 반영","취소 포함","관내 포함","같은 기준"]
const CUTOFF := "09:30"
const Days := preload("res://operating_days.gd")

static func as_of(t: Dictionary) -> String:
	return t.get("date",Days.FIRST)

static func period(t: Dictionary) -> String:
	return Days.month(as_of(t),-1)

static func _month_label(month: String) -> String:
	return "%d월" % month.right(2).to_int()
const ROUTES := ["다음 예약","일반 서가"]
const SEND := ["초안 발송","수정 후 발송"]

static func build(t: Dictionary, rng: RandomNumberGenerator) -> void:
	t.targets=[]
	t.signature="staff/%s/%d" % [t.staff,t.case_seed]
	match t.staff:
		"pickup": _pickup(t,rng)
		"issues": _issues(t,rng)
		"monthly": _monthly(t,rng)

static func _pickup(t: Dictionary, rng: RandomNumberGenerator) -> void:
	t.role="사서 · 대출데스크"
	t.subject="예약 서가 정리"
	t.title="예약 서가  ·  09:30"
	t.question="지금 아홉 시 반이에요. 예약 서가에서\n꺼낼 책과 보낼 곳을 알려 주세요.\n어느 책부터 처리하면 좋을까요?"
	if t.has("date"):
		t.question="오늘 오전 9시 30분 기준으로 예약 서가에서\n꺼낼 책과 보낼 곳을 알려 주세요.\n어느 책부터 처리하면 좋을까요?"
	t.hint="수령 시각과 연장 승인을 대조하고\n대기 순서에 따라 배정하세요."
	t.rule="09:30 전에 만료된 미수령분만 회수합니다. 승인된 연장만 반영하고, 대기가 많을수록 먼저 처리합니다. 동률이면 원래 만료가 빠른 순입니다."
	t.thanks="이 순서대로 예약 서가를 정리할게요. 연장 여부까지 확인해 주셔서 고마워요."
	var codes := ["B-711","B-804","B-751","B-743","B-799","B-773"]
	var holds := [2,0,3,1,2,1]
	var variant := 0
	if t.case_seed!=0:
		variant=rng.randi_range(0,7)
		Collection.shuffle(codes,rng)
		Collection.shuffle(holds,rng)
		if variant==1: holds.fill(0)
		if variant==2: holds[5]=holds[0]
	var pickup := [
		["H11",codes[0],"09:00",null,holds[0]],["H12",codes[1],"08:30",null,holds[1]],
		["H13",codes[2],"08:15",null,holds[2]],["H14",codes[3],"09:30",null,holds[3]],
		["H15",codes[4],"09:15","09:12",holds[4]],["H16",codes[5],"09:10",null,holds[5]]]
	var extensions := [["H12","신청 중","11:00"],["H13","승인","10:30"]]
	if variant in [3,4]: extensions[0][1]="승인"
	if variant==4:
		pickup[0][2]="09:40"
		pickup[5][3]="09:05"
	if variant==5: extensions[1][2]="09:20"
	if variant==6: extensions[0][1]="반려"
	if variant==7:
		pickup[5][2]="09:00"
		pickup[0][4]=3
		pickup[5][4]=3
	_ledger(t,"pickup","예약 서가","hold_id barcode expires_at picked_at waiting","예약번호 바코드 원래만료 수령시각 대기인원",pickup,0,rng)
	_ledger(t,"extensions","연장 처리","hold_id decision new_until","예약번호 처리상태 연장기한",extensions,0,rng)

static func _issues(t: Dictionary, rng: RandomNumberGenerator) -> void:
	t.role="사서 · 정기간행물"
	var today := as_of(t)
	var current := today.left(7)
	var last := period(t)
	var prior := Days.month(today,-2)
	var issue := _month_label(last)+"호"
	var older := _month_label(prior)+"호"
	t.subject="사라진 "+issue
	t.title="보존용 정기구독"
	t.question="보존용 잡지 몇 호가 보이지 않아요.\n오늘 출판사에 재배송을 요청할 호만\n골라 주세요."
	t.hint="단독 발행과 문의 가능일을 확인하고\n반송 후 입고된 호를 제외하세요."
	t.rule="문의 가능일이 "+Days.short_date(today)+" 이전이거나 오늘인 단독 발행분만 확인합니다. 반송은 입고로 세지 않습니다. 장부가 최신이 아니면 요청을 보류하세요."
	t.thanks="보존용 구독본의 발행 일정과 납품 기록을 확인했어요. 이대로 처리할게요."
	var variant := 0 if t.case_seed==0 else rng.randi_range(0,7)
	var names := ["월간 바다","시민 과학","오늘의 건축"]
	if t.case_seed!=0: Collection.shuffle(names,rng)
	var issues := [
		["I71",names[0],older,"단독",last+"-10"],["I81",names[0],issue,"단독",current+"-10"],
		["I91",names[0],_month_label(current)+"호","단독",Days.month(today,1)+"-10"],["I82",names[1],issue,"합본",null],
		["I83",names[2],issue,"휴간",null],["I84",names[1],older,"단독",last+"-08"]]
	var receipts := [["I71",last+"-05","입고"],["I81",today if today<current+"-08" else current+"-08","반송"],
		["I84",last+"-03","반송"],["I84",last+"-06","입고"]]
	t.covered_until=Days.shift(today,-1) if variant==7 else today
	if variant==7 and receipts[1][1]>t.covered_until: receipts[1][1]=t.covered_until
	if variant in [1,2,3]:
		issues[3][3]="단독"
		issues[3][4]=as_of(t)
	if variant==1:
		issues[1][3]="합본"
		issues[1][4]=null
		receipts.remove_at(1)
	if variant in [3,4]: receipts.append(["I81",as_of(t),"입고"])
	if variant==5: receipts.remove_at(3)
	if variant==6: receipts.remove_at(1)
	_ledger(t,"issues","발행 예정표","issue_id magazine issue_no form claim_on","발행번호 간행물 호수 발행형태 문의가능일",issues,0,rng)
	_ledger(t,"receipts","입고 이력","issue_id received_on status","발행번호 처리일 처리상태",receipts,0,rng)

static func _monthly(t: Dictionary, rng: RandomNumberGenerator) -> void:
	t.role="사서 · 운영통계"
	t.subject="월보의 숫자가 다르다"
	var label := _month_label(period(t))
	t.title=label+" 대출 통계"
	t.hint="창구별 건수와 "+label+" 기준을 대조해\n두 보고서의 집계 항목을 고르세요."
	t.rule=label+" 기준표와 두 보고서에 필요한 활동의 확정분만 고정하세요. 보고서마다 포함할 활동을 고르고 초안에 오류가 있으면 수정을 제안하세요."
	t.thanks="창구별 기록과 월보 기준을 대조했어요. 확인한 수치로 월보를 준비할게요."
	var variant := 0 if t.case_seed==0 else rng.randi_range(0,4)
	var quantities := [34,7,29,6,23,5,9,4,12]
	if t.case_seed!=0:
		for i in quantities.size(): quantities[i]+=rng.randi_range(-2,5)
		# The draft discrepancy must identify only one excluded activity.
		if quantities[6]==quantities[7]: quantities[6]+=1
	var counts := []
	t.counter=0
	var renewals := 0
	for i in 3:
		var branch: String=["중앙","아동","무인"][i]
		counts.append([period(t),branch,"신규","확정",quantities[i*2]])
		counts.append([period(t),branch,"연장","확정",quantities[i*2+1]])
		t.counter+=quantities[i*2]
		renewals+=quantities[i*2+1]
	counts.append([period(t),"중앙","관내","확정",quantities[6]])
	counts.append([period(t),"무인","신규","취소",quantities[7]])
	counts.append([as_of(t).left(7),"아동","신규","확정",quantities[8]])
	var include := variant in [0,4]
	t.draft=t.counter+(renewals if include else 0)
	if variant==1: t.draft+=quantities[7]
	if variant==2: t.draft+=quantities[6]
	t.question=label+" 대출대 마감표는 %d건, 월보 초안은\n%d건이에요. 두 수치의 집계 기준을\n확인하고 발송할 수치를 정해 주세요." % [t.counter,t.draft]
	_ledger(t,"counts","창구별 집계","period desk activity status qty","기준월 창구 활동 상태 건수",counts,0,rng)
	_ledger(t,"report_rules","보고 기준","period counter monthly status","기준월 대출대 월보 대상상태",
		[[period(t),"신규","신규+연장" if include else "신규","확정"],[Days.month(as_of(t),-2),"신규","신규" if include else "신규+연장","확정"]],1,rng)

static func describe(key: String,a: Array) -> String:
	match key:
		"pickup": return "%s  ·  %s  ·  %s 만료  ·  대기 %d명" % [a[0],a[1],a[2],a[4]]
		"extensions": return "%s  ·  %s  ·  %s까지" % a
		"issues": return "%s  ·  %s %s  ·  %s" % a.slice(0,4)
		"receipts": return "%s  ·  %s  ·  %s" % a
		"counts": return "%s  ·  %s  ·  %s  ·  %s  ·  %d건" % a
		"report_rules": return "%s  ·  대출대 %s  ·  월보 %s  ·  %s" % a
	return ""

static func setup(t: Dictionary,d: Dictionary,saved: Dictionary) -> void:
	if t.staff=="monthly":
		d.cause=-1
		if saved.get("cause") is int and saved.cause in range(CAUSES.size()): d.cause=saved.cause
		for key in ["desk","month"]:
			d[key]=[]
			if saved.get(key) is Array:
				for activity in saved[key]:
					if activity in ACTIVITIES and activity not in d[key]: d[key].append(activity)
		return
	var targets := selected(d,t.staff)
	d.action=0 if targets else -1
	if not targets and saved.get("action") is int and saved.action in ([1,2] if t.staff=="issues" else [1]):
		d.action=saved.action
	if t.staff=="issues":
		d.scope=saved.get("scope")==true and selected(d,"receipts").size()==t.ledgers.receipts.rows.size()
	else:
		d.routes={}
		d.priority=""
		if saved.get("routes") is Dictionary:
			for src in targets:
				if saved.routes.get(src) is int and saved.routes[src] in [0,1]: d.routes[src]=saved.routes[src]
		if saved.get("priority") in targets: d.priority=saved.priority

static func pin_changed(t: Dictionary,d: Dictionary,src: String) -> void:
	var key := src.get_slice("/",0)
	if key==t.staff:
		d.action=-1 if selected(d,key).is_empty() else 0
		if key=="pickup" and src not in d.pins:
			d.routes.erase(src)
			if d.priority==src: d.priority=""
	if key=="receipts": d.scope=false

# Explicitly attach the entire secondary register. Coverage is never inferred
# from arbitrary SQL text, including a zero-row result or a filtered JOIN.
static func attach_register(t: Dictionary,d: Dictionary) -> void:
	var key: String=t.list[1]
	for i in t.ledgers[key].rows.size():
		var src := ref(key,i)
		if src not in d.pins: d.pins[src]=""
	if t.staff=="issues": d.scope=true

static func pending_step(t: Dictionary,d: Dictionary) -> String:
	match t.staff:
		"pickup":
			if d.action<0: return "회수할 예약을 고르거나 ‘오늘 회수 없음’을 선택하세요."
			if d.action==0:
				if d.routes.size()!=selected(d,"pickup").size(): return "각 책을 보낼 곳을 선택하세요."
				if d.priority=="": return "가장 먼저 처리할 책에 ‘우선’을 표시하세요."
			if selected(d,"extensions").is_empty(): return "연장 기록을 확인해 보고서에 붙이세요."
		"issues":
			if d.action<0: return "재배송을 요청할 호를 고르거나 요청하지 않는 이유를 선택하세요."
			if not d.scope: return "‘입고 이력 대조’에서 장부의 확인 범위를 첨부하세요."
		"monthly":
			if selected(d,"report_rules").is_empty(): return "해당 월의 보고 기준을 고정하세요."
			if selected(d,"counts").is_empty(): return "창구별 집계에서 근거를 고정하세요."
			if d.desk.is_empty() or d.month.is_empty(): return "대출대와 월보에 각각 포함할 활동을 선택하세요."
			if d.cause<0 or d.action<0: return "수치의 원인과 발송 방법을 선택하세요."
	return ""

static func totals(t: Dictionary,d: Dictionary) -> Dictionary:
	var sums := {"신규":0,"연장":0,"관내":0,"desk":0,"month":0}
	for src in selected(d,"counts"):
		var a := row(t,src)
		sums[a[2]]+=a[4]
		for key in ["desk","month"]:
			if a[2] in d[key]: sums[key]+=a[4]
	return sums

static func recommendation(t: Dictionary,d: Dictionary) -> String:
	match t.staff:
		"pickup":
			return "오늘 회수 없음" if d.action==1 else "먼저 처리   "+row(t,d.priority)[1] if d.priority!="" else "우선 처리 미지정"
		"issues": return ["재배송 요청  ·  %d건" % selected(d,"issues").size(),"문의할 호 없음","동기화 후 확인"][d.action]
		"monthly":
			var sums := totals(t,d)
			return "대출대 %d건   /   월보 %d건   ·   %s" % [sums.desk,sums.month,SEND[d.action]]
	return ""

static func solution(t: Dictionary) -> Dictionary:
	if t.staff=="monthly": return _monthly_solution(t)
	var wanted := []
	var routes := {}
	var priority := []
	var secondary: String=t.list[1]
	var register: Array=t.ledgers[secondary].rows
	for i in register.size(): wanted.append(ref(secondary,i))
	var incomplete: bool=t.staff=="issues" and t.covered_until<as_of(t)
	var rows: Array=t.ledgers[t.staff].rows
	for i in rows.size():
		var a: Array=rows[i]
		var src := ref(t.staff,i)
		if t.staff=="pickup":
			var until: String=a[2]
			for ext in register:
				if ext[0]==a[0] and ext[1]=="승인": until=ext[2]
			if a[3]!=null or until>=CUTOFF: continue
			routes[src]=0 if a[4]>0 else 1
			if not priority.is_empty():
				var best := row(t,priority.front())
				if a[4]>best[4] or (a[4]==best[4] and a[2]<best[2]): priority.clear()
				elif a[4]==best[4] and a[2]==best[2]: priority.append(src)
			if priority.is_empty(): priority.append(src)
		else:
			if incomplete or a[3]!="단독" or a[4]==null or a[4]>as_of(t): continue
			if register.any(func(rec): return rec[0]==a[0] and rec[2]=="입고"): continue
		wanted.append(src)
	var action := 2 if incomplete else 1 if wanted.size()==register.size() else 0
	return {"pins":wanted,"action":action,"routes":routes,"priorities":priority}

static func _monthly_solution(t: Dictionary) -> Dictionary:
	var rules: Array=t.ledgers.report_rules.rows
	var rule: Array=rules.filter(func(a): return a[0]==period(t)).front()
	var wanted := [ref("report_rules",rules.find(rule))]
	var desk := Array(rule[1].split("+"))
	var month := Array(rule[2].split("+"))
	var rows: Array=t.ledgers.counts.rows
	var cancelled := 0
	for i in rows.size():
		var a: Array=rows[i]
		if a[0]!=period(t) or (a[2] not in desk and a[2] not in month): continue
		if a[3]==rule[3]: wanted.append(ref("counts",i))
		elif a[3]=="취소": cancelled+=a[4]
	var pins := {}
	for src in wanted: pins[src]=""
	var sums := totals(t,{"pins":pins,"desk":desk,"month":month})
	var correct: bool=t.draft==sums.month
	var cause := 0 if "연장" in month else 3
	if not correct: cause=1 if t.draft-sums.month==cancelled else 2
	return {"pins":wanted,"desk":desk,"month":month,"sums":sums,"cause":cause,"action":int(not correct)}

static func _overlap(expected: Array,actual: Array) -> float:
	var hits := 0
	for item in actual:
		if item in expected: hits+=1
	var combined := expected.size()+actual.size()-hits
	return float(hits)/combined if combined else 1.0

static func evaluate(t: Dictionary,d: Dictionary) -> Dictionary:
	var answer := solution(t)
	var points := 0.0
	var verified: bool=answer.pins.any(func(src): return src in d.pins)
	var feedback := ""
	if t.staff=="monthly":
		var s := totals(t,d)
		var exact := _overlap(answer.pins,d.pins.keys())
		points=35.0*exact
		for key in ["desk","month"]:
			if s[key]==answer.sums[key] and _overlap(answer[key],d[key])==1.0: points+=20
			else: feedback="각 창구에서 처리한 건수를 합산해 주세요. 두 보고서에 포함할 활동도 확인해 주세요."
		if exact<1.0: feedback=_month_label(period(t))+" 기준과 대상 활동의 확정분만 붙여 주세요. 취소와 다른 달은 빼 주세요."
		if d.cause==answer.cause: points+=15
		elif feedback=="": feedback="두 수치의 차이가 연장 때문인지, 제외할 기록이 들어간 건지 확인해 주세요."
		if d.action==answer.action: points+=10
		elif feedback=="": feedback="계산한 월보 건수와 초안을 비교해 그대로 보낼지 다시 정해 주세요."
	else:
		var targets := selected(d,t.staff)
		var expected: Array=answer.pins.filter(func(src):return src.begins_with(t.staff+"/"))
		var ratio := _overlap(expected,targets) if d.action>=0 else 0.0
		points=40.0*ratio
		var hits: int=answer.pins.filter(func(src):return src in d.pins).size()
		var with_scope: bool=t.staff=="issues"
		points+=35.0*(hits+int(with_scope and d.scope))/(answer.pins.size()+int(with_scope))
		if with_scope:
			if d.action==answer.action and d.action>=0: points+=25
			if t.covered_until<as_of(t) and d.action!=2: feedback="입고 장부가 오늘까지 동기화됐나요? 빠진 시간이 있으면 판단을 미뤄 주세요."
			elif targets.any(func(src):return t.ledgers.receipts.rows.any(func(a):return a[0]==row(t,src)[0] and a[2]=="입고")):
				feedback="반송 뒤에 다시 들어온 호도 있어요. 같은 발행번호의 마지막 기록까지 봐 주세요."
			elif ratio<1 or d.action!=answer.action: feedback="단독 발행된 호 중 오늘부터 문의 가능한 호만 확인해 주세요."
			elif not d.scope: feedback="보존용 입고 이력의 확인 범위를 첨부해 주세요."
		else:
			var correct := 0
			for src in expected:
				if d.routes.get(src)==answer.routes[src]: correct+=1
			if expected.is_empty():
				if d.action==1: points+=25
			else:
				points+=15.0*correct/expected.size()
				if d.priority in answer.priorities: points+=10
			if ratio<1: feedback="수령 여부와 만료 시각을 다시 봐 주세요. 연장은 신청과 승인을 구분해야 해요."
			elif hits<answer.pins.size(): feedback="연장을 신청한 건과 승인된 건을 모두 근거로 붙여 주세요."
			elif correct!=expected.size(): feedback="대기가 있으면 다음 예약자에게, 없으면 일반 서가로 보내 주세요."
			elif d.action==0 and d.priority not in answer.priorities: feedback="먼저 대기가 많은 책을 보고, 같으면 원래 만료 시각을 비교해 주세요."
	var score := roundi(points)
	if feedback!="" or pending_step(t,d)!="": score=mini(score,99)
	return {"score":score,"verified":verified,"reply":t.thanks if score==100 else feedback if feedback!="" else pending_step(t,d)}
