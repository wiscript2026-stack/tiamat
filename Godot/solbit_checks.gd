extends RefCounted

const Jobs := preload("res://assignments.gd")
const Staff := preload("res://staff_checks.gd")
const Cases := preload("res://solbit_cases.gd")
const Lab := preload("res://research.gd")

static func ten_days() -> Jobs:
	var j:=Jobs.new()
	j.new_run(Jobs.new(),43762)
	for d in 10:
		if d: j.next_day()
		j.lab.events.acknowledge(j.lab.events.pending.duplicate())
		Staff.finish_day(j)
		j.lab.events.acknowledge(j.lab.events.pending.duplicate())
	return j

# A ten-day fixture may use the older award scale. Real games never get this grant.
static func fund(j: Jobs, cents: int, profile:="top") -> void:
	j.carried_hundredths=0
	for id in j.history:
		var n:=mini(100,cents-j.earned_hundredths())
		j.history[id][1]=n
		j.previous_awards[id]=true
		j.carried_hundredths+=n
	j.lab.sql_practiced=true
	j.lab.received=Lab.RECEIPTS.duplicate()
	for k in Lab.TREE+Lab.SQL: j.train(k)
	if profile!="": j.train(profile)

static func verify(check: Callable) -> void:
	var j:=ten_days()
	fund(j,4500)
	var s:=j.solbit
	check.call(s.closed_days(j)==10 and j.balance_hundredths()==100,"C1-01 ten shifts, sixteen skills")
	for group in s.REQUIRED:
		for k in s.REQUIRED[group]:
			j.lab.owned.erase(k)
			for candidate in Cases.GROUPS:
				check.call(s.ready(j,candidate)==(candidate!=group),"T04 "+k+" gates only "+group)
			check.call(not s.buy(j,group),"T04 reject partial prerequisites "+k)
			j.lab.owned.append(k)
	_independent(check)
	check.call(s.buy(j,"auto_lookup") and not s.buy(j,"auto_lookup") and j.balance_hundredths()==0,"lookup paid once")
	var pair:=s.pair("lookup")
	for i in 2:
		check.call(s.verify(j,"lookup",i,pair[i].proof,pair[i].decision),"evidence and action agree")
	var copy:=Staff.reload_run(j)
	check.call(copy.solbit.deployed(copy)==["lookup"] and copy.balance_hundredths()==0 and copy.solbit.pair("lookup")==pair,"C1-01 restored 1/10")
	_orders(check)
	_periods(check)
	_story(check)
	_trace(check)
	_dates(check)
	_safety(check)
	_day_changes(check)
	_case_routes(check)

static func _independent(check: Callable) -> void:
	# Isolate each branch with no experimental profile or unrelated research.
	for group in Cases.GROUPS:
		var j:=ten_days()
		var s:=j.solbit
		j.lab.sql_practiced=true
		j.lab.received=Lab.RECEIPTS.duplicate()
		for skill in s.REQUIRED[group]:
			check.call(j.train(skill),"independent prerequisite "+skill)
		check.call(j.lab.profile=="" and s.can_buy(j,group),"ten shifts and "+group+" alone unlock it")
		j.lab.events.post("slots")
		check.call(not s.buy(j,group),"briefing must precede purchase")
		j.lab.events.acknowledge(["slots"])
		var funds:=j.balance_hundredths()
		check.call(s.buy(j,group) and j.balance_hundredths()==funds-Cases.COST[group],"charge exactly once "+group)
		for other in Cases.GROUPS:
			check.call(not s.buy(j,other),"no duplicate or ineligible purchase "+other)
		var kind: String=Cases.GROUPS[group].front()
		for i in 2:
			var item: Dictionary=s.pair(kind)[i]
			check.call(s.verify(j,kind,i,item.proof,item.decision),"verify independent case")
			j=Staff.reload_run(j)
			s=j.solbit
			check.call(not s.damaged and s.verified_count(kind)==i+1 and s.deployed(j)==([kind] if i else []),"partial branch reload "+kind)
			check.call(j.balance_hundredths()==funds-Cases.COST[group],"persist independent cost")
		var cfg:=ConfigFile.new()
		j.store(cfg)
		cfg.set_value("research","owned",[])
		var broken:=Jobs.new()
		broken.restore(cfg)
		check.call(broken.solbit.damaged and broken.solbit.paid_auto.is_empty() and broken.solbit.deployed(broken).is_empty(),"unearned branch rejected "+group)

static func _orders(check: Callable) -> void:
	var j:=ten_days()
	fund(j,5000,"")
	check.call(j.lab.profile=="" and Cases.GROUPS.keys().all(func(g): return j.solbit.ready(j,g)),"experimental profile is independent")
	j.lab.events.post("offer")
	check.call(not j.train("top"),"no early selection")
	j.lab.events.acknowledge(["offer"])
	for profile in Lab.PROFILE:
		for a in Cases.GROUPS:
			for b in Cases.GROUPS:
				if a==b: continue
				var keys:=Cases.GROUPS.keys()
				keys.erase(a)
				keys.erase(b)
				var run:=Staff.reload_run(j)
				var s:=run.solbit
				check.call(run.train(profile) and run.balance_hundredths()==600,"T05 "+profile)
				for group in [a,b,keys.front()]:
					check.call(s.buy(run,group) and not s.buy(run,group),"T06 "+group)
					for kind in Cases.GROUPS[group]:
						var pair:=s.pair(kind)
						for i in 2:
							var item: Dictionary=pair[i]
							check.call(not s.verify(run,kind,i,1-item.proof,item.decision) and not s.verify(run,kind,i,item.proof,1-item.decision),"T07 wrong "+kind)
							check.call(s.verify(run,kind,i,item.proof,item.decision) and not s.verify(run,kind,i,item.proof,item.decision),"T07 retry "+kind)
							if i==0: check.call(kind not in s.deployed(run),"pair required")
					if group==b:
						run=Staff.reload_run(run)
						s=run.solbit
				check.call(run.balance_hundredths()==0 and s.phase=="invoice_pending" and s.deployed(run).size()==10,"T06 all types on final click")
	j.lab.profile="beam"
	j.solbit.buy(j,"auto_staff")
	j.solbit.buy(j,"auto_reading")
	for k in ["title","recommend","trace","merge","buy","issues","monthly"]: j.solbit.checks[k]=3
	var live:=j.solbit.deployed(j)
	check.call(live.size()==7 and not Period.weekly(live) and Cases.route(Cases.build("title",0,0),live)=="auto" and Cases.route(Cases.build("recommend",1,0),live)=="review" and Cases.route(Cases.build("summary",0,0),live)=="manual" and Cases.route({},live)=="review","T08 mixed deployment")

const Period := preload("res://solbit_period.gd")

static func missed() -> Jobs:
	var j:=Jobs.new()
	j.new_run(Jobs.new(),7241)
	for d in 10:
		if d: j.next_day()
		while not j.exhausted():
			j.begin(j.pending()[0])
			j.advance_response(999999)
		j.lab.events.acknowledge(j.lab.events.pending.duplicate())
	return j

static func approve(j: Jobs, index: int) -> bool:
	var c: Dictionary=j.solbit.period.cards[index]
	c.pin=c.item.proof
	return Period.submit(j,index,c.item.decision) and not Period.submit(j,index,c.item.decision)

static func acquire(j: Jobs) -> void:
	j.lab.events.acknowledge(j.lab.events.pending.duplicate())
	for k in ["top","sql"]+Lab.TREE+Lab.SQL: j.train(k)

static func deploy(j: Jobs) -> void:
	var s:=j.solbit
	for group in Cases.GROUPS:
		if group not in s.paid_auto and not s.buy(j,group): continue
		for kind in Cases.GROUPS[group]:
			for i in 2:
				var item: Dictionary=s.pair(kind)[i]
				s.verify(j,kind,i,item.proof,item.decision)

static func _periods(check: Callable) -> void:
	var j:=missed()
	var original:=j.history.duplicate(true)
	_incidents(j,false)
	j.solbit.daily_view=true
	check.call(j.balance_hundredths()==0 and not j.lab.sql_open(),"T09 no experience for unsubmitted reports")
	var approved:=0
	var first_auto:=0
	var sql_wait:=0
	var under_budget:=0
	for n in 17:
		if not j.lab.sql_open() or not j.lab.sql_practiced: sql_wait+=1
		if j.earned_hundredths()+j.solbit.total(j.solbit.ledger)<5000: under_budget+=1
		if not j.solbit.advance(j):
			check.call(false,"period opening "+str(n))
			return
		if n==0:
			check.call(not j.solbit.period.cards[1].shown and approve(j,0) and Period.finish(j),"first daily card only")
			approved+=1
			acquire(j)
			check.call(j.solbit.advance(j) and j.solbit.day(j)==19,"one real day at a time")
			var p:=j.solbit.period.duplicate(true)
			j=Staff.reload_run(j)
			check.call(j.solbit.period==p and not j.solbit.damaged,"T10 resume day two")
			j.solbit.toggle(j)
		for i in range(1 if n==0 else 0,3):
			check.call(approve(j,i),"T10 single approval")
			approved+=1
		check.call(Period.finish(j) and not Period.finish(j),"close once")
		acquire(j)
		deploy(j)
		j=Staff.reload_run(j)
		if first_auto==0 and j.solbit.deployed(j): first_auto=j.solbit.day(j)
		check.call(not j.solbit.damaged and j.history==original and j.solbit.total(j.solbit.ledger)==(n+1)*300,"T15 isolated earnings "+str(n))
		if n==0: check.call(j.lab.sql_open() and "sql" in j.lab.owned and not j.lab.sql_practiced,"T09 SQL purchase not retroactive")
		if n==1: check.call(j.lab.sql_practiced and j.lab.verified_reports.size()==2,"T09 real practice and saved evidence")
	check.call(j.solbit.phase=="invoice_pending" and j.solbit.day(j)==102 and j.balance_hundredths()==100,"T15 reach 10/10 with 51 P")
	print("SOLBIT 0 P / first deployment day ",first_auto," / below 50 P ",under_budget," periods / SQL wait ",sql_wait," periods / ",approved," approvals / day ",j.solbit.day(j)," / ",j.solbit.deployed(j).size(),"/10")

const Story := preload("res://solbit_story.gd")
static func _story(check: Callable) -> void:
	var seed_run:=ten_days()
	seed_run.solbit.campaign=true
	# Old saves can be on either page of the removed choice or contain
	# retired records in both the conversation history and the handover.
	for key in Story.RETIRED:
		var legacy:=Staff.reload_run(seed_run)
		var s:=legacy.solbit
		s.phase="story"
		s.handover=Story.RETIRED.duplicate()+["minutes","return_claim","empty_shelf"]
		s.story.active={"id":key,"lines":["legacy"],"answers":[-1,-1,-1],"step":int(key=="sixth_name"),"replay":false}
		for prior in Story.RETIRED:
			if prior!=key: Story.record(s,prior,1,["legacy"])
		var copy:=Staff.reload_run(legacy)
		Story.at_night(copy)
		check.call(not copy.solbit.damaged and copy.solbit.night(copy) and not copy.solbit.story.has("active") and copy.solbit.story.done.is_empty(),"T03 retire old scene "+key)
		check.call(copy.solbit.handover==["return_claim"] and copy.history==legacy.history and copy.balance_hundredths()==legacy.balance_hundredths(),"T03 preserve pending work "+key)
		check.call(copy.solbit.advance(copy) and copy.solbit.story.active.id=="return_claim","T03 next shift from "+key)
	for owner in ["","model","patron"]:
		seed_run.solbit.review_owner=owner
		for first in 2:
			var j:=Staff.reload_run(seed_run)
			var before:=j.earned_hundredths()
			Story.at_night(j)
			check.call(j.solbit.review_owner==owner and j.solbit.night(j) and not j.solbit.story.has("active"),"T03 no required owner choice")
			for id in Story.RETURN:
				check.call(j.solbit.advance(j) and j.solbit.story.active.id==id,"T03 scheduled "+id)
				if id=="return_claim": check.call(j.solbit.story.active.lines[0].contains("23시" if owner=="patron" else "47명"),"first clue")
				if id=="copy_48": check.call(j.solbit.story.active.lines[0].contains("31번" if first==0 else "07번"),"notice priority")
				if id=="duty": check.call(j.solbit.story.active.lines[0].contains("익명" if owner=="patron" else "발송 전"),"T03 handover honors prior review mode")
				if id in Story.PAY:
					j.solbit.story.active.answers=Story.EVIDENCE[id].map(func(row): return row[3])
					check.call(Story.settle(j,false) and not Story.settle(j,false),"single incident award")
					j=Staff.reload_run(j)
					check.call(not j.solbit.damaged and not Story.settle(j,false),"resume after decision "+id)
				check.call(Story.finish(j,first),"complete "+id)
			j=Staff.reload_run(j)
			check.call(j.solbit.day(j)==17 and j.balance_hundredths()==before+600 and j.solbit.phase=="night","T03 four capped incidents")

# Day 4 must outlive the daily notes and must refer to the exact book on day 5.
static func _trace(check: Callable) -> void:
	var j:=Jobs.new()
	j.new_run(Jobs.new(),984)
	j.solbit.campaign=true
	for d in 4:
		Staff.finish_day(j)
		j.next_day()
	var trace: Dictionary=j.tasks.filter(func(t): return t.get("staff")=="trace").front()
	var matched: String=""
	for id in j.solbit.story.lookups:
		if j.solbit.story.lookups[id].target==trace.target: matched=id
	check.call(matched!="" and j.notes.is_empty(),"T02 keep day-four trace after rotating")
	Staff.finish_day(j)
	var earned:=j.balance_hundredths()
	for outcome in ["resolved","departed","timed_out","missing"]:
		var copy:=Staff.reload_run(j)
		var state:=copy.solbit
		var lookups: Dictionary=state.story.lookups
		var record: Dictionary=lookups[matched]
		lookups.clear()
		if outcome!="missing":
			record.outcome=outcome
			lookups[matched]=record
		else:
			record.target=copy.collection.records.keys().filter(func(k): return k!=trace.target).front()
			lookups[matched]=record
		var thanks:=" ".join(Story.lines(copy,"thanks"))
		var scene:=" ".join(Story.trace_lines(copy))
		var expected: String={"resolved":"고맙다고","departed":"직접 찾아보","timed_out":"안내 데스크","missing":"누가 왔는지"}[outcome]
		check.call(scene.contains(expected) and scene.contains("09:17") and state.story.get("received",false)==(outcome!="missing"),"T02 follow-up "+outcome)
		if outcome in ["timed_out","departed"]: check.call(not thanks.contains(record.thanks),"T02 no invented thanks")
		var after:=Staff.reload_run(copy)
		check.call(after.balance_hundredths()==earned and after.patron_totals()==j.patron_totals(),"T02 no payment for conversations")
	var index:=j.tasks.find(trace)
	j.done.erase(index)
	j.timed_out.append(index)
	check.call(" ".join(Story.trace_lines(j)).contains("직접 추적"),"T02 failed report hands off to librarian")

static func _incidents(j: Jobs, correct: bool) -> void:
	j.solbit.campaign=true
	Story.at_night(j)
	for id in Story.RETURN:
		j.solbit.advance(j)
		if id in Story.PAY:
			if correct: j.solbit.story.active.answers=Story.EVIDENCE[id].map(func(row): return row[3])
			Story.settle(j,not correct)
		Story.finish(j,0)

static func _dates(check: Callable) -> void:
	var j:=ten_days()
	fund(j,2400)
	_incidents(j,true)
	acquire(j)
	check.call(j.balance_hundredths()==0 and j.solbit.day(j)==17,"T11 24 P at day ten plus four incidents")
	var field_ids:=[]
	for n in 7:
		if n==6: j.solbit.length=7
		check.call(j.solbit.advance(j) and j.solbit.period.length==(7 if n==6 else 5),"T10 choose period length")
		for i in 3:
			var c: Dictionary=j.solbit.period.cards[i]
			if c.field!="": field_ids.append(c.field)
			check.call(approve(j,i),"T11 approval on original card "+c.id)
		Period.finish(j)
		acquire(j)
		deploy(j)
		j=Staff.reload_run(j)
		var s:=j.solbit
		check.call(not s.damaged,"T11 clean period restore "+str(n))
		# With no global skill gate, spare P now unlocks the first two branches
		# before SQL is complete. The 7-day period is still chosen at day 47.
		check.call(s.day(j)==[22,27,32,37,42,47,54][n] and s.deployed(j).size()==[1,4,4,4,4,4,10][n] and j.balance_hundredths()==[0,100,0,300,200,100,100][n],"T11 independent milestone "+str(n))
		check.call(j.earned_hundredths()+s.total(s.ledger)==3300+300*n and s.total(s.paid_auto)==[100,300,300,300,300,300,600][n],"T11 income and per-branch costs "+str(n))
		print("SOLBIT day ",s.day(j)," / ",s.deployed(j).size(),"/10 / ",j.balance_hundredths()/100.0," P")
	check.call(field_ids.size()==6 and Period.Field.NAMES.keys().all(func(k): return field_ids.count(k)==1 and k in j.solbit.story.done),"C1-04 six field cases once each")
	check.call(j.solbit.phase=="invoice_pending" and j.solbit.invoice.day==54,"T11 early invoice")
	for step in j.solbit.INVOICE_CONFIRM:
		var older:=Staff.reload_run(j)
		older.solbit.invoice.step=step
		var pending:=Staff.reload_run(older)
		check.call(pending.solbit.phase=="invoice_pending" and pending.solbit.invoice.step==j.solbit.INVOICE_CONFIRM and not pending.solbit.invoice.invoice_seen and pending.solbit.day(pending)==54,"T12 legacy invoice resumes before confirmation "+str(step))
	check.call(j.solbit.advance_invoice() and not j.solbit.advance_invoice(),"T12 acknowledge one delivery request")
	check.call(j.solbit.connect_site() and j.solbit.day(j)==55 and not j.solbit.connect_site(),"T11 connect once on day 55")

	# Leave one pair unverified for ten five-day periods.
	j=ten_days()
	fund(j,5000)
	j.solbit.review_owner="model"
	for g in Cases.GROUPS:
		j.solbit.buy(j,g)
		for k in Cases.GROUPS[g]:
			if k=="monthly": continue
			for i in 2:
				var item: Dictionary=j.solbit.pair(k)[i]
				j.solbit.verify(j,k,i,item.proof,item.decision)
	for n in 11:
		j.solbit.advance(j)
		for i in 3: approve(j,i)
		Period.finish(j)
		if n==9:
			j=Staff.reload_run(j)
			check.call(j.solbit.day(j)==60 and j.solbit.deployed(j).size()==9 and j.solbit.invoice.is_empty(),"T11 no forced transition")
	deploy(j)
	j=Staff.reload_run(j)
	check.call(j.solbit.day(j)==65 and j.solbit.phase=="invoice_pending" and j.balance_hundredths()==3300,"T11 no penalty after day sixty")

static func _safety(check: Callable) -> void:
	var j:=ten_days()
	fund(j,4499)
	check.call(j.balance_hundredths()==99 and not j.solbit.buy(j,"auto_lookup") and j.solbit.paid_auto.is_empty(),"T06 one hundredth short")
	j.done.erase(j.done.back())
	check.call(j.solbit.closed_days(j)==9 and Cases.GROUPS.keys().all(func(g): return not j.solbit.ready(j,g) and not j.solbit.buy(j,g)),"T04 ten days last request still open")
	j=ten_days()
	fund(j,5000)
	j.solbit.buy(j,"auto_reading")
	for k in Cases.GROUPS.auto_reading:
		var item: Dictionary=j.solbit.pair(k)[0]
		j.solbit.verify(j,k,0,item.proof,item.decision)
	j=Staff.reload_run(j)
	check.call(j.solbit.checks.size()==3 and j.solbit.deployed(j).is_empty(),"T07 cannot pass with one answer")
	var cfg:=ConfigFile.new()
	j.store(cfg)
	cfg.set_value("solbit","checks",{"summary":4,"trace":3,"unknown":3})
	cfg.set_value("solbit","ledger",{"S/contract":30000})
	var copy:=Jobs.new()
	copy.restore(cfg)
	check.call(copy.solbit.damaged and copy.solbit.deployed(copy).is_empty() and copy.balance_hundredths()==j.balance_hundredths(),"T13 unknown, unpaid and excess credits ignored")
	j.solbit.advance(j)
	for i in 3: approve(j,i)
	Period.finish(j)
	j.store(cfg)
	var periods: Array=cfg.get_value("solbit","periods")
	periods[0].cards[2].id=periods[0].cards[1].id
	copy.restore(cfg)
	check.call(copy.solbit.damaged and copy.solbit.ledger.is_empty() and copy.history==j.history and copy.balance_hundredths()==400,"T13 reject duplicate period receipt, preserve daily ledger")
	j.store(cfg)
	var ledger: Dictionary=cfg.get_value("solbit","ledger")
	ledger[ledger.keys()[0]]=999
	copy.restore(cfg)
	check.call(copy.solbit.damaged and copy.balance_hundredths()==600,"T13 reject invalid payment")

static func _day_changes(check: Callable) -> void:
	var j:=ten_days()
	fund(j,5000)
	var s:=j.solbit
	s.daily_view=true
	s.review_owner="patron"
	s.advance(j)
	var p:=s.period
	var original: Dictionary=p.cards[0].duplicate(true)
	check.call(approve(j,0) and Period.finish(j),"T10 finish first card before deployment")
	check.call(s.buy(j,"auto_lookup"),"T10 study between shifts")
	for i in 2:
		var item: Dictionary=s.pair("lookup")[i]
		s.verify(j,"lookup",i,item.proof,item.decision)
	check.call(s.advance(j) and Period.pending(p)<0 and Period.finish(j),"T10 day without new review")
	s.advance(j)
	check.call(p.cards[0].item==original.item and p.cards[0].live.is_empty() and p.cards[1].route=="review" and p.cards[1].reopened and p.priority==p.cards[1].id,"T10 future card becomes an exception with one anonymous ID")
	var second: Dictionary=p.cards[1].duplicate(true)
	s.toggle(j)
	s.toggle(j)
	check.call(p.cards[1]==second and p.cards[2].shown and not Period.available(p,p.cards[2]),"T10 switching views keeps same cards")
	check.call(approve(j,1) and Period.finish(j),"T10 close third day")
	j=Staff.reload_run(j)
	s=j.solbit
	check.call(not s.damaged and s.day(j)==13 and s.period.priority==second.id and s.period.cards[1].original_id==second.id,"T10 restore daily review and referral")
	deploy(j)
	j=Staff.reload_run(j)
	s=j.solbit
	check.call(s.phase=="invoice_pending" and s.invoice.day==13 and s.period.cards[2].id in s.handover and s.total(s.ledger)==200,"T12 mid-period invoice keeps unresolved work and only earned money")
	check.call(s.advance_invoice(),"T12 confirm transfer during a period")
	s.connect_site()
	j=Staff.reload_run(j)
	check.call(j.solbit.phase=="connected" and j.solbit.day(j)==14 and j.balance_hundredths()==200,"T12 mid-period boundary after restart")

	# Switch to a daily schedule after publishing all three reports. Buying
	# SQL in between cannot turn an existing ID into a new practice report.
	j=ten_days()
	j.lab.received=["title","recommend","lookup"]
	s=j.solbit
	s.advance(j)
	s.toggle(j)
	check.call(approve(j,0) and Period.finish(j) and j.train("sql"),"T09 purchase after first report")
	s.advance(j)
	Period.finish(j)
	s.advance(j)
	check.call(approve(j,1) and not j.lab.sql_practiced,"T09 no retroactive practice for known card")
	s.toggle(j)
	check.call(Period.submit(j,2,2) and not j.lab.sql_practiced and Period.finish(j),"T09 delegation is not practice")
	s.advance(j)
	check.call(s.period.cards[0].sql and approve(j,0) and j.lab.sql_practiced,"T09 fresh staff report unlocks practice")

static func _case_routes(check: Callable) -> void:
	var j:=ten_days()
	fund(j,5000)
	var s:=j.solbit
	for g in Cases.GROUPS: s.buy(j,g)
	for kind in Cases.NAMES:
		check.call(Cases.kind_of(Period.task(kind,"sample"))==kind,"T08 task mapping "+kind)
		for answer in 2:
			s.checks.clear()
			var order: Array=s.pair(kind)
			for i in 2: s.verify(j,kind,i,order[i].proof,answer)
			check.call(s.checks.get(kind)==1<<answer and s.deployed(j).is_empty(),"T07 uniform action cannot deploy "+kind)
			var copy:=Staff.reload_run(j)
			check.call(copy.solbit.pair(kind)==order and copy.solbit.checks==s.checks,"T07 save partial pass and order "+kind)
			for i in 2:
				if not copy.solbit.passed(order[i]):
					check.call(copy.solbit.verify(copy,kind,i,order[i].proof,order[i].decision) and copy.solbit.deployed(copy)==[kind] and copy.balance_hundredths()==0,"T07 retry missing case "+kind)
		var clean:=Cases.build(kind,0,1)
		var fault:=Cases.build(kind,1,1)
		check.call(Cases.route(clean,[kind])=="auto" and Cases.route(fault,[kind])=="review" and Cases.route(clean,[])=="manual","T08 route "+kind)
		clean.rows.clear()
		check.call(Cases.route(clean,[kind])=="review","T08 missing evidence "+kind)
	check.call(Cases.kind_of({"staff":"issues","kind":2})=="issues" and Cases.kind_of({"staff":"unknown"})=="","T08 staff takes priority")
