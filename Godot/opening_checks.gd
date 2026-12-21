extends RefCounted

const Jobs := preload("res://assignments.gd")
const Play := preload("res://rotation_checks.gd")
const Checks := preload("res://research_checks.gd")
const Staff := Jobs.Staff
const Catalog := Jobs.Catalog

static func verify(check: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=70578
	var schedules := {}
	for sample in 300:
		var days := Jobs.Days.new()
		days.guided=true
		var start := days.draw(rng)
		schedules[str(days.upcoming)]=true
		if not days.valid_schedule(start):
			check.call(false,"invalid opening calendar")
			return
	check.call(schedules.size()==24,"all 24 opening calendars are possible")
	# Repeat from actual new games, processing the newest available task
	# first. Cover a run with no research, one on time and one delayed.
	for mode in 3: _campaign(check,mode)
	print("OPENING ",schedules.size()," calendars / manual, on-time and delayed SQL")

static func _campaign(check: Callable, mode: int) -> void:
	var run := Jobs.new()
	run.new_run(Jobs.new(),43761+mode)
	var titles := []
	var last_room := ""
	var cases := []
	var revisit := ""
	var sql_night := 6 if mode==1 else 7
	run.lab.bookmark("beam")
	run.lab.bookmark("sql")
	check.call(run.lab.interests==["beam"] and not run.lab.sql_visible(),"only non-staff bookmarks at opening")
	for day in range(1,11):
		var lab := run.lab
		var size := run.tasks.size()
		var counts := [0,0,0,0,0]
		check.call(lab.day==day and run.days.stage()==day and not run.train("index"),"daytime reservations closed")
		for task in run.tasks:
			if task.has("staff"):
				cases.append(task.staff)
				counts[4]+=1
				if day==5:
					check.call(task.staff=="trace" and run.tasks.find(task) in [1,2] and task.target==revisit,"revisit a patron title as the first report")
				if day==6: check.call(task.staff=="merge","second report compares editions")
				if day==7: check.call(task.staff=="pickup","first normal day has reservations")
				if task.staff=="monthly": check.call(day>=9 and size==6,"monthly report on a quiet late day")
			else: counts[task.get("kind",1)-1]+=1
			if day<=2:
				var code: String=task.target
				var title: String=run.collection.book(code).title
				check.call(title not in titles and code.left(1)!=last_room and title in task.question,"unique titles and alternating rooms")
				titles.append(title)
				last_room=code.left(1)
				if day==1 and titles.size()<=2:
					check.call(Catalog.on_floor(code,0) and Catalog.room_label(code) in task.question and run.collection.shelves[Catalog.stack(code)].find(code)<6,"guided lookup on first page")
		if day==3:
			# Force a full queue so the summary would otherwise be selectable.
			run.arrivals=[1,3,1,0,0] if size==5 else [1,3,1,1,0,0]
		if day==4: revisit=run.tasks[0].target
		if day<=6:
			var expected: Array=[[5,0,0,0,0],[size,0,0,0,0],[size-2,1,1,0,0],[3,1,1,1,0],[size-3,1,1,0,1],[size-3,1,0,1,1]][day-1]
			check.call(counts==expected and not run.current().has("kind") and not run.is_staff(),"phased workload on day "+str(day))
		for i in size:
			var queue := run.pending()
			if queue.is_empty() or queue.size()>3:
				check.call(false,"no gap in held arrivals")
				return
			if day<5 or (day==5 and cases.size()==1 and lab.staff_ids.is_empty()):
				check.call(lab.authorized==queue.any(func(t): return t.has("staff")),"authorize at first staff arrival")
			if day==3 and not lab.offered:
				check.call(not queue.any(func(t): return t.get("kind")==3),"summary held until title closes")
			var task: Dictionary=queue.back()
			run.begin(task)
			if task.has("staff"):
				check.call(("sql" in run.note().skills)==(mode>0 and day>sql_night),"report uses deployed SQL only")
			if day==3 and task.get("kind")==2:
				run.advance_response(4577)
				run=Checks._resume(run)
				lab=run.lab
				check.call(not lab.offered and "offer" not in lab.events.pending and run.note().remaining_ms==115423 and run.pending()==queue,"resume with summary held")
				run.advance_response(120000)
				check.call(lab.offered and "offer" in lab.events.pending and lab.gate("rag")=="" and not run.train("rag"),"first reading timeout opens the offer without daytime training")
			elif task.has("staff") and day==6 and mode==2:
				run.advance_response(120000)
			elif not Play._solve(run):
				check.call(false,"opening solve "+task.id)
				return
		check.call(lab.offered==(day>=3) and lab.recommended==(day>=4),"reading milestones persist")
		if day==1:
			check.call(run.earned_tenths()==100 and not run.train("nli") and not run.train("top") and not run.train("rag"),"only indexing on first night")
			if mode>0: check.call(run.train("index") and not run.train("expand"),"cannot chain before its day")
		if day==2:
			check.call(run.earned_tenths()==100+size*20+6 and "offer" not in lab.events.pending,"two special loan rewards and no early approval")
			if mode>0: check.call(lab.owned==["index"] and run.train("expand") and not run.train("rag"),"query expansion on second night")
		if day==3 and mode>0:
			check.call(run.train("nli") and run.train("rag") and run.train("beam") and not run.train("decode") and not run.train("verify"),"reading research after a timeout")
		if day==4 and mode>0:
			check.call(lab.profile=="beam" and run.train("verify") and run.train("decode"),"advanced reading after recommendation")
		if day==5:
			lab.bookmark("sql")
			check.call(lab.sql_visible() and not run.train("sql") and lab.interests.has("sql") and "staff" in lab.events.pending,"first report reveals locked SQL")
		if day==6 and mode==2: check.call(not run.train("sql") and lab.verified_reports.size()==1,"unsent report does not qualify")
		if day==sql_night and mode>0:
			check.call(lab.sql_open() and "sql" in lab.events.pending and run.train("sql") and not run.train("sort") and not run.train("join"),"SQL reservation never opens its children")
		if day==sql_night+1 and mode>0:
			check.call(lab.sql_practiced and run.train("join") and not run.train("complex") and run.train("group") and run.train("complex"),"SQL children after one deployed report")
		if mode==0: check.call(lab.owned.is_empty() and not lab.sql_practiced and not run.train("group"),"entire opening by hand")
		run=Checks._resume(run)
		check.call(run.lab.owned==lab.owned and run.lab.profile==lab.profile and run.lab.plan==lab.plan and run.lab.sql_practiced==lab.sql_practiced and run.lab.events.pending==lab.events.pending and run.lab.interests==lab.interests,"restore at each research boundary")
		check.call(run.next_day(),"advance opening day")
	check.call(run.history.size()==60 and run.patron_totals().values().reduce(func(a,b): return a+b)==54 and cases.size()==6 and Staff.KINDS.all(func(k): return k in cases),"first cycle has 54 patron and six distinct staff requests")
