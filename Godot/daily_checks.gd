extends RefCounted

const Jobs := preload("res://assignments.gd")
const Days := preload("res://operating_days.gd")
const Cases := preload("res://staff_cases.gd")
const Play := preload("res://rotation_checks.gd")
const Checks := preload("res://research_checks.gd")

static func verify(check: Callable) -> void:
	var run := Jobs.new()
	run.new_run(Jobs.new(),91763)
	var loads := []
	var previous := 0
	var total := 0
	var shelves := run.collection.shelves.duplicate(true)
	var income := 0
	for i in 30:
		var size := run.tasks.size()
		loads.append(size)
		check.call(size in Days.LOADS and (size<=6 or previous in [5,6]),"no consecutive busy days")
		previous=size
		if i%10==9:
			loads.sort()
			check.call(loads==Days.LOADS,"ten-day distribution")
			loads.clear()
		var staff := run.tasks.filter(func(t): return t.has("staff"))
		var kinds := run.tasks.filter(func(t): return not t.has("staff")).map(func(t): return t.get("kind",1))
		if i<6:
			check.call(Jobs.Rotation.Opening.valid(i+1,run.tasks,run.collection),"opening day %d" % (i+1))
		else:
			check.call(staff.size()==1 and not run.tasks[0].has("staff") and staff[0].date==run.days.today and [1,2,3,4].all(func(k): return k in kinds) and (size<7 or kinds.count(1)>1),"daily mix")
		check.call(run.clock()=="09:30" and run.days.today==Days.shift(Days.FIRST,i) and run.days.day_number()==i+1 and run.pending().size()==1 and run.current().id=="Q-%03d" % (total+1),"morning date and next ID")
		check.call(run.collection.shelves==shelves and run.carried_hundredths==income and not run.next_day(),"stable catalog, budget and date")
		if i==17: check.call(run.days.today=="2020-10-01" and run.days.weekday()=="목","October opening")
		if i==4: check.call(run.collection.status("A-12")=="대출 가능","loan returned after September 17")
		for n in size:
			var waiting := run.pending()
			if waiting.is_empty() or waiting.size()>3:
				check.call(false,"work must be available before closing")
				return
			run.begin(waiting.back())
			var time := run.clock()
			if n==0:
				run.advance_response(1271)
				var resumed := Checks._resume(run)
				check.call(resumed.tasks==run.tasks and resumed.days.upcoming==run.days.upcoming and resumed.note()==run.note() and resumed.clock()==time,"resume during the morning")
				run=resumed
			if i==0:
				run.advance_response(120000)
			elif i==1:
				var response := run.submit()
				if not response.ended:
					check.call(run.clock()==time and run.note().remaining_ms==120000,"follow-up is not a completed request")
				while not run.is_closed(run.active): run.submit()
			else:
				if not Play._solve(run):
					check.call(false,"solve "+run.current().id)
					return
			if run.clock()<=time or run.exhausted()!=(n==size-1):
				check.call(false,"clock advances once per terminal outcome")
				return
		total+=size
		income=run.earned_hundredths()
		check.call(run.pending().is_empty() and run.clock()=="18:00" and not run.advance_response(120000),"night has no response timer")
		if i<=1:
			check.call(not run.train("nli") and not run.lab.offered and not run.train("beam"),"no profile before reading")
		if i==2:
			check.call(not run.train("beam"),"pending approval blocks profile selection")
			run.lab.events.acknowledge(["offer"])
			check.call(run.lab.offered and run.train("beam") and not run.train("top") and run.train("nli") and not run.train("verify"),"first reading unlocks one free profile and NLI")
			check.call(run.lab.owned==["nli"] and run.lab.profile=="beam" and run.balance_hundredths()==income-200,"immediate changes at night")
		if i==3: check.call(not run.train("nli"),"never buy the same research twice")
		if i==4: check.call(run.train("verify") and run.lab.spent()==600,"buy the child after saving enough budget")
		if i==5: check.call(run.lab.owned==["nli","verify"] and run.lab.spent()==600,"no morning charge")
		var saved := Checks._resume(run)
		check.call(saved.exhausted() and saved.balance_hundredths()==run.balance_hundredths() and saved.lab.owned==run.lab.owned and saved.lab.profile==run.lab.profile and saved.days.upcoming==run.days.upcoming,"night roundtrip")
		run=saved
		check.call(run.next_day() and run.balance_hundredths()==income-run.lab.spent(),"opening never spends more P")
	check.call(total==180 and run.history.size()==180 and run.lab.staff_ids.size()==26,"thirty days of distinct outcomes")
	_dates(check)
	_old_save(check)
	print("DAILY 30 days / ",total," requests / 3 full cycles")

static func _dates(check: Callable) -> void:
	var books := Jobs.Collection.new()
	var rng := RandomNumberGenerator.new()
	rng.seed=8912
	books.populate(rng,{})
	for date in ["2020-12-31","2021-01-01","2021-01-09","2021-01-10","2021-02-01"]:
		var issue := Cases.build("issues","",books,0,date)
		var month := Cases.build("monthly","",books,0,date)
		check.call(Cases.solution(issue).action==(1 if date.right(2).to_int()<10 else 0),"issue claim deadline "+date)
		check.call(Cases.solution(month).pins.size()>1 and Cases.Reports.period(month)==Days.shift(date.left(7)+"-01",-1).left(7),"monthly solution "+date)
	var item := books.book("A-12")
	item.due="1월 3일"
	for date in ["2020-12-31","2021-01-01","2021-01-03","2021-01-04"]:
		books.open_day(date,rng)
		check.call(item.stock==int(date=="2021-01-04"),"loan across year "+date)

	item.stock=0
	item.due="2월 1일"
	books.open_day("2021-01-31",rng)
	check.call(item.stock==0,"February loan remains out in late January")

static func _old_save(check: Callable) -> void:
	var j := Jobs.new()
	for seed_value in range(21491,21511):
		j=Play.ordinary(Jobs.new(),seed_value)
		if j.tasks.size()==6: break
	j.begin(j.current())
	j.advance_response(7090)
	var cfg := ConfigFile.new()
	j.store(cfg)
	cfg.set_value("run","version",1)
	cfg.erase_section_key("run","completed_days")
	cfg.erase_section_key("run","upcoming")
	var records: Array=cfg.get_value("run","tasks")
	for t in records:
		if t.has("staff"):
			var undated := Cases.build(t.staff,t.target,j.collection,t.case_seed)
			t.merge(undated,true)
			t.erase("date")
	var copy := Jobs.new()
	copy.restore(cfg)
	check.call(copy.rotating() and copy.tasks==records and copy.note()==j.note() and copy.days.day_number()==1,"keep legacy schedule, ledgers and timer")
