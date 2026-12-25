extends RefCounted

const Cases := preload("res://solbit_cases.gd")
const Days := preload("res://operating_days.gd")
const Field := preload("res://solbit_field.gd")
const Staff := preload("res://staff_cases.gd")
const Reading := preload("res://reading_rules.gd")
const Rotation := preload("res://rotation.gd")
const Texts := preload("res://excerpts.gd")
const STAFF := ["trace","merge","buy","pickup","issues","monthly"]
const TYPES := ["lookup","title","summary","recommend"]+STAFF

static func task(kind: String, id: String) -> Dictionary:
	var t:={"id":id}
	if kind in STAFF: t.staff=kind
	elif kind in Cases.GROUPS.auto_reading: t.kind=TYPES.find(kind)+1
	return t

static func weekly(live: Array) -> bool:
	var complete:=0
	for g in Cases.GROUPS:
		if Cases.GROUPS[g].all(func(k): return k in live): complete+=1
	return complete>=2

static func plan(jobs, seed_value: int) -> Array:
	var lab=jobs.lab
	var live: Array=jobs.solbit.deployed(jobs)
	var result:=[]
	var needs:=maxi(0,2-lab.verified_reports.size())
	if "sql" in lab.owned and not lab.sql_practiced: needs=maxi(1,needs)
	for pair in [["trace","pickup"],["merge","issues"],["buy","monthly"]]:
		if not pair.any(func(k): return k in lab.received): result.append(pair[0])
	for i in needs:
		if result.size()>=needs: break
		var kind: String=STAFF[(seed_value+i)%6]
		if kind not in result: result.append(kind)
	if not lab.reading_seen() or not lab.offered: result.append("title")
	if (lab.day>0 and not lab.recommended) or "recommend" not in lab.received: result.append("recommend")
	if not result.is_empty(): result=result.slice(0,3)
	var previous:={}
	for record in jobs.solbit.closed_cases.values(): previous[record.kind]=record.day
	var untrained:=TYPES.filter(func(k): return k not in live and k not in result)
	untrained.sort_custom(func(a,b): return previous.get(a,0)<previous.get(b,0))
	if untrained.size()>0 and result.size()<3: result.append(untrained.pop_front())
	if live and result.size()<3:
		var due: Array=live.duplicate()
		due.sort_custom(func(a,b): return previous.get(a,0)<previous.get(b,0))
		result.append(due.front())
	while result.size()<3:
		result.append(untrained.pop_front() if untrained else TYPES[(seed_value+result.size())%10])
	return result

static func create(jobs, length: int, daily: bool) -> Dictionary:
	var state=jobs.solbit
	var live: Array=state.deployed(jobs)
	if length!=5 and (length!=7 or not weekly(live)): return {}
	var first: int=state.day(jobs)+1
	var seed_value: int=absi(hash([jobs.tasks[0].id,first,jobs.tasks[0].signature if jobs.tasks[0].has("signature") else ""]))
	var p:={"start":first,"length":length,"daily":daily,"pos":1,"seed":seed_value,"live":live,
		"cards":[],"auto":[],"priority":"","selected":0}
	var order:=plan(jobs,seed_value)
	var field:=Field.incoming(state,live,jobs.lab.received)
	var lab=jobs.lab
	var missing_report:=false
	for pair in [["trace","pickup"],["merge","issues"],["buy","monthly"]]:
		if not pair.any(func(k): return k in lab.received): missing_report=true
	if not lab.sql_open() or ("sql" in lab.owned and not lab.sql_practiced) or not lab.reading_seen() or not lab.offered or (lab.day>0 and not lab.recommended) or missing_report: field=""
	if field!="": order[2]=Field.KINDS[field]
	for i in 3:
		var day: int=first+i*(length-1)/2
		p.cards.append({"id":"P/%04d/%02d"%[first,i+1],"day":day,"kind":order[i],
			"shown":false,"pin":-1,"action":-1,"score":-1,"field":field if i==2 else ""})
	return p

# Use actual holdings, extracts and case ledgers for routine proposals. Each
# review concerns a single source. An unresolved contradiction always splits off.
static func work(jobs, kind: String, seed_value: int, day: int, conflict: bool) -> Dictionary:
	var date:=Days.shift(Days.FIRST,day-1)
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var flip:=rng.randi_range(0,1)
	var item:=Cases.build(kind,int(conflict),flip)
	if item.is_empty(): return {}
	var books=jobs.collection
	if conflict:
		var code:="B-%03d"%rng.randi_range(100,990)
		item.prompt=item.prompt.replace("B-032",code).replace("R37","R%d"%day)
		for i in 2: item.rows[i]=item.rows[i].replace("B-032",code).replace("R37","R%d"%day)
		return item
	var source: String=item.rows[flip]
	match kind:
		"lookup":
			var ids: Array=books.records.keys()
			var id: String=ids[rng.randi()%ids.size()]
			var name: String=books.book(id).title
			item.prompt="『%s』의 위치와 현재 대출 상태 안내"%name
			source="『%s』  /  %s  /  %s"%[name,id.get_slice(".",0),books.status(id)]
			item.rows[1-flip]="%s  /  이전 달 소장 수량만 확인됨"%name
			item.reason="해당 서가와 판본의 소장 기록을 대조했습니다."
		"title","summary","recommend":
			var gen:=Rotation.new()
			gen.books=books
			gen.rng.seed=seed_value
			var t:=gen._pair() if kind=="recommend" else gen._story(3 if kind=="title" else 4)
			var pages:=Reading.solution(t)
			if pages.size()!=2: return Cases.build(kind,1,flip)
			item.prompt=t.question.replace("\n"," ")
			if kind=="recommend":
				source="대출 가능  /  "+books.book(Texts.shelf(pages[0])).title+"  +  "+books.book(Texts.shelf(pages[1])).title
				item.rows[1-flip]="같은 자료 한 권의 앞뒤 페이지  /  대출 기록 미확인"
			else:
				source=books.book(t.target).title+"  /  "+Texts.sentence(t,pages[0],0)+"  "+Texts.sentence(t,pages[1],0)
				item.rows[1-flip]="제목만 일치  /  발췌문이 없는 개정판 목록"
		"trace","merge","buy","monthly","pickup","issues":
			var t:=Staff.build(kind,Staff.EXAMPLES[kind],books,seed_value,date)
			var report:=Staff.solution(t)
			match kind:
				"trace":
					source=Staff.describe(t,report.pins[0])+"  →  "+Staff.describe(t,report.pins[1])
					item.prompt="『%s』의 대출 가능 사본을 마지막 스캔 장소에서 재점검"%t.title
					item.rows[1-flip]="다른 사본  /  09:19 대출대  /  반납 대기"
				"merge":
					source=Staff.describe(t,report.pins[0])+"  +  "+Staff.describe(t,report.pins[1])+"  /  발행처 · 형태 동일"
					item.prompt="『%s』의 초판 두 기록만 중복 검토 요청"%t.title
				"buy":
					var holds:=Staff.row(t,report.pins[0])
					var stock:=Staff.row(t,report.pins[1])
					var orders:=Staff.row(t,report.pins[2])
					source="대기 %d명  /  소장 %d권  /  주문 %d권 중 취소 %d권"%[holds[2],stock[2],orders[2],orders[3]]
					item.prompt="『%s』 대기 2명당 1권 기준, 추가 %d권 제안"%[t.title,report.action]
					item.reason="필요 권수에서 소장 수량과 유효 주문만 뺐습니다."
				"monthly":
					source="확정 기록  /  대출대 %d  ·  월보 %d  /  기준표 %s"%[report.sums.desk,report.sums.month,"+".join(report.month)]
					item.prompt="%s 월보에 해당 월 기준표 적용"%Staff.Reports.period(t)
					item.reason="취소분을 빼고 활동별로 합산했습니다."
				"pickup":
					item.prompt="09:30 이전 만료분을 연장 기록과 대조한 뒤 회수 대상 보고"
					source="미수령 · 연장 미승인  /  회수 대상 %d권  /  예약 순서 유지"%report.routes.size()
					item.rows[1-flip]="수령 완료분 포함  /  승인 장부 대조 전"
				"issues":
					if report.action==2: return Cases.build(kind,1,flip)
					item.prompt="독립 발행과 문의일을 확인하고 입고 대조 결과를 제출합니다."
					source="최신 장부 확인  /  문의 가능일 경과  /  미입고 %d건"% (report.pins.size()-t.ledgers.receipts.rows.size())
					item.reason="단독 발행분과 정상 입고 기록을 대조했습니다."
	item.rows[flip]=source
	return item

static func publish(jobs) -> void:
	var s=jobs.solbit
	var p: Dictionary=s.period
	var live: Array=s.deployed(jobs)
	for i in 3:
		var c: Dictionary=p.cards[i]
		if c.shown or (p.daily and c.day>s.day(jobs)): continue
		# A purchase between two days applies only to unpublished cards.
		if live and not p.live and not p.priority and not c.field and not c.kind in live:
			c.kind=live.front()
		c.shown=true
		c.sql="sql" in jobs.lab.owned
		c.live=live.duplicate()
		c.item=work(jobs,c.kind,p.seed+i,c.day,false)
		if not live.is_empty():
			# Include supported incoming work independently of the three reviews.
			var routine: String=c.kind if c.kind in live else live[i%live.size()]
			var item:=work(jobs,routine,p.seed+10+i,c.day,false)
			if Cases.route(item,live)=="auto":
				p.auto.append(Cases.receipt(item,"R/"+c.id,c.day))
		if c.field!="":
			c.item=Field.build(c.field,s.review_owner,p.seed%2)
			c.route="review" if c.kind in live else "manual"
		elif Cases.route(c.item,live)=="auto":
			c.item=work(jobs,c.kind,p.seed+i,c.day,true)
		if c.field=="": c.route=Cases.route(c.item,live)
		if c.route=="review" and p.priority=="":
			p.priority=c.id
			c.original_id=c.id
			c.reopened=s.review_owner=="patron"
			c.referral="익명 "+c.id+"   /   아직 해결되지 않았어요." if c.reopened else "발송 대기   /   대조할 근거를 사서에게 먼저 첨부합니다."
		if c.kind=="lookup" and c.field=="":
			if "edition" in s.story.get("done",{}) and "edition" not in s.handover: c.item.prompt+="    /    일반판 A 1권 · 큰글자판 B 0권"
			if "alley" in s.story.get("done",{}) and "alley" not in s.handover:
				var note: String=s.story.done.alley.lines.back()[1]
				c.item.prompt+="    /    샘골 → 물빛길" if note.contains("연결") else "    /    샘골 · 물빛길"
		jobs.lab.receive(task(c.kind,c.id),c.sql)

static func available(p: Dictionary, c: Dictionary) -> bool:
	return c.shown and (not p.daily or c.day<=p.start+p.pos-1)

static func pending(p: Dictionary) -> int:
	for i in 3:
		var c: Dictionary=p.cards[i]
		if available(p,c) and c.score<0: return i
	return -1

static func submit(jobs, i: int, action: int) -> bool:
	var s=jobs.solbit
	var p: Dictionary=s.period
	if s.phase!="period" or p.is_empty() or i not in range(3) or action not in [0,1,2] or pending(p)!=i: return false
	var c: Dictionary=p.cards[i]
	if c.id in s.closed_cases or (action!=2 and c.pin<0): return false
	c.action=action
	c.score=Cases.judge(c.item,c.pin,action) if action!=2 else 0
	if c.field!="": Field.complete(s,c)
	s.ledger[c.id]=c.score
	s.closed_cases[c.id]={"kind":c.kind,"sql":c.sql,"verified":c.score>0,"submitted":action!=2,"day":c.day}
	if c.kind in STAFF and action!=2: jobs.lab.record_report(c.id,c.score>0,c.sql)
	if action!=2:
		jobs.lab.settle(c.id,{},false,jobs.history.size()+jobs.closed_count()+s.closed_cases.size(),task(c.kind,c.id).get("kind",1))
	if not p.daily: p.pos=c.day-p.start+1
	return true

static func finish(jobs) -> bool:
	var s=jobs.solbit
	var p: Dictionary=s.period
	if s.phase!="period" or p.is_empty() or pending(p)!=-1: return false
	if p.pos==p.length:
		s.elapsed+=p.length
		s.periods.append(p)
		s.period={}
	s.phase="night"
	return true

static func valid(p, first: int, finished: bool, live: Array) -> bool:
	if not p is Dictionary or p.get("start")!=first or not p.get("seed") is int: return false
	if p.get("length") not in [5,7] or not p.get("daily") is bool or not p.get("pos") is int or p.pos<1 or p.pos>p.length: return false
	if not p.get("cards") is Array or p.cards.size()!=3 or not p.get("auto") is Array or p.auto.size()>3: return false
	if not p.get("live") is Array or p.get("selected") not in [0,1,2] or not p.get("priority") is String: return false
	if not p.live.all(func(k): return k in live): return false
	if p.length==7 and not weekly(p.live): return false
	if finished and p.pos!=p.length: return false
	var open:=false
	for i in 3:
		var c=p.cards[i]
		if not c is Dictionary or c.get("id")!="P/%04d/%02d"%[first,i+1] or c.get("day")!=first+i*(p.length-1)/2: return false
		if not c.get("field") is String or (c.field!="" and (c.field not in Field.DATA or Field.KINDS[c.field]!=c.get("kind"))): return false
		if c.get("kind") not in TYPES or not c.get("shown") is bool or c.get("score") not in [-1,0,50,100]: return false
		if c.get("action") not in [-1,0,1,2] or c.get("pin") not in [-1,0,1]: return false
		if c.score<0: open=true
		elif open or c.day>first+p.pos-1: return false
		if finished and c.score<0: return false
		if not c.shown:
			if c.score!=-1 or not p.daily or c.day<=first+p.pos-1: return false
			continue
		if not c.get("sql") is bool or not c.get("live") is Array or not c.get("item") is Dictionary: return false
		if not c.live.all(func(k): return k in live) or not p.live.all(func(k): return k in c.live): return false
		if (c.get("route")=="manual")!=(c.kind not in c.live): return false
		var item: Dictionary=c.item
		if c.field!="":
			if not item.get("actions") is Array or item.actions.size()!=2 or not item.actions.all(func(t): return t is String): return false
			if item.get("policy")!=(Field.DATA[c.field].size()==7): return false
		elif item.has("policy") or item.has("actions"): return false
		if item.get("kind")!=c.kind or not item.get("rows") is Array or item.rows.size()!=2 or not item.rows.all(func(a): return a is String): return false
		if not item.get("prompt") is String or not item.get("reason") is String or item.get("proof") not in [0,1] or item.get("decision") not in [0,1]: return false
		if c.id==p.priority and (not c.get("reopened") is bool or c.get("original_id")!=c.id or not c.get("referral") is String): return false
		if c.get("route") not in ["manual","review"] or (c.action==-1)!=(c.score==-1): return false
		if c.score>=0 and c.score!=(Cases.judge(item,c.pin,c.action) if c.action!=2 else 0): return false
	var ids:=[]
	for row in p.auto:
		if not row is Dictionary or not row.get("id") is String or row.get("kind") not in TYPES or not row.get("day") is int or not row.get("reason") is String or not row.get("evidence") is String: return false
		var i: int=p.cards.find_custom(func(c): return "R/"+c.id==row.id)
		if i<0 or row.id in ids or not p.cards[i].shown or row.day!=p.cards[i].day or row.kind not in p.cards[i].live: return false
		ids.append(row.id)
	return true
