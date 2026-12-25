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
	_discovery(check)
	_lookup_path(check)
	for mode in 3: _campaign(check,mode)
	print("OPENING ",schedules.size()," calendars / manual, on-time and delayed SQL")

static func _lookup_path(check: Callable) -> void:
	for shelf in Catalog.BOOKS:
		var peer: String=Catalog.NEARBY[shelf]
		var level := Catalog.room_label(shelf).get_slice(" ",0)
		var clue := Catalog.lookup_clue(shelf,Jobs.Research.LOOKUP)
		check.call(peer!=shelf and level==Catalog.room_label(peer).get_slice(" ",0) and Catalog.book(shelf).topic in clue and Catalog.book(peer).topic in clue,"two distinct same-floor subjects for "+shelf)
		check.call(Catalog.lookup_clue(shelf,["slots"])=="" and Catalog.lookup_clue(shelf,["floor","match_title"])==level,"no unearned hints for "+shelf)
	var rooms: Array=Catalog.FLOORS[2].rooms
	var books := Jobs.Collection.new()
	check.call(books.search_titles(rooms[0],"밤하늘지도")==["S-21"] and books.search_titles(rooms[2],"밤하늘 지도").is_empty() and books.search_titles(rooms[0],"에밀리 윤").is_empty(),"title matching excludes other rooms and authors")
	for first in ["topic","match_title"]:
		var run := Jobs.new()
		run.new_run(Jobs.new(),3571)
		var second := "match_title" if first=="topic" else "topic"
		for day in range(1,6):
			for i in run.tasks.size():
				run.begin(run.pending()[0])
				if not Play._solve(run):
					check.call(false,"lookup campaign solution")
					return
			match day:
				1:
					var start := "floor" if first=="topic" else "facets"
					check.call(run.train(start) and not run.train(start) and run.balance_hundredths()==50,"choose just one starting skill")
					check.call(not run.lab.available("match_title",5000),"matching requires both foundations")
				2:
					if first=="match_title": check.call(run.train("floor"),"floor after room filters")
					check.call(run.train(first) and run.lab.missing("index")==[second] and not run.lab.available("index",5000),"index requires "+second+" even with unlimited funds")
				3:
					if first=="topic": check.call(run.train("facets"),"room filters after topic")
					check.call(run.train(second) and run.lab.missing("index").is_empty() and not run.train("index"),"both prerequisites completed before full funding")
				4: check.call(not run.train("index"),"index unaffordable through day four")
				5:
					var before := run.balance_hundredths()
					check.call(run.train("index") and not run.train("index") and run.balance_hundredths()==before-500,"one debit for final search")
			run=Checks._resume(run)
			check.call(run.next_day(),"open next lookup day")
		run.begin(run.current())
		check.call(run.lab.spent()==1000 and "index" in run.note().skills,"full 10 P path deployed after "+first+" first")

static func _discovery(check: Callable) -> void:
	# Same date and deck, different issued prefixes. Observing a request
	# does not require starting, completing or purchasing anything.
	var run := Jobs.new()
	run.lab.day=8
	run.tasks=[Jobs.TASKS[0],Jobs.TASKS[4],Jobs.TASKS[3],Jobs.TASKS[5]]
	run.arrivals=[1,1,1,1]
	run._publish()
	check.call(run.lab.visible_keys()==Jobs.Research.LOOKUP,"a late day alone must not reveal the planned summary")
	run.arrivals=[2,1,1,0]
	run._publish()
	run._publish()
	check.call(run.lab.received==["lookup","summary"] and run.lab.visible_keys()==Jobs.Research.LOOKUP+["nli","rag","expand"],"first summary reveals both paths once without an offer")
	run.begin(run.tasks[1])
	run.advance_response(120000)
	check.call("offer" in run.lab.events.pending and "top" not in run.lab.visible_keys(),"timeout queues approval without revealing the profile")
	run.lab.events.acknowledge(["offer"])
	check.call(run.lab.visible_keys()==Jobs.Research.LOOKUP+["nli","rag","expand","top","beam"],"first timeout keeps reading and adds only approved settings")
	check.call("title" in run.lab.received and "recommend" not in run.lab.received,"a different reading uses the same research")
	run.begin(run.tasks[0])
	run.advance_response(120000)
	check.call("verify" in run.lab.visible_keys() and run.lab.gate("verify")!="","first recommendation reveals gated research before completion")
	var fresh := Jobs.new()
	fresh.new_run(run,7183)
	check.call(fresh.lab.visible_keys()==Jobs.Research.LOOKUP and fresh.lab.reviewed.is_empty(),"research discoveries stay in their own campaign")

static func _legacy_copy(run: Jobs) -> Jobs:
	var cfg := ConfigFile.new()
	run.store(cfg)
	for key in ["received","presented","reviewed","offered","recommended"]:
		cfg.erase_section_key("research",key)
	var loaded := Jobs.new()
	loaded.restore(cfg)
	return loaded

static func _campaign(check: Callable, mode: int) -> void:
	var run := Jobs.new()
	run.new_run(Jobs.new(),43761+mode)
	var titles := []
	var last_room := ""
	var cases := []
	var revisit := ""
	var sql_night := 6 if mode==1 else 7
	check.call(not run.lab.sql_visible(),"no staff research at opening")
	for day in range(1,11):
		var lab := run.lab
		var size := run.tasks.size()
		var counts := [0,0,0,0,0]
		check.call(lab.day==day and run.days.stage()==day and not run.train("index"),"no daytime research")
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
					check.call(Catalog.on_floor(code,0) and Catalog.room_label(code).get_slice(" ",1) in task.question and "1층" not in task.question and run.collection.shelves[Catalog.stack(code)].find(code)<2,"guided lookup on first page")
		if day==3:
			check.call(Checks._resume(run).lab.visible_keys()==Jobs.Research.LOOKUP and _legacy_copy(run).lab.visible_keys()==Jobs.Research.LOOKUP,"restore does not inspect the unissued part of day three")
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
				check.call(lab.authorized==(day==5) and lab.sql_visible()==queue.any(func(t): return t.has("staff")),"announce staff access at opening, reveal research at first arrival")
			if day==3 and not lab.offered:
				check.call(lab.reading_seen()==queue.any(func(t): return t.get("kind")==2) and "summary" not in lab.received,"only public titles reveal the reading branch")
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
		if day==3:
			check.call("top" not in lab.visible_keys() and not run.train("beam"),"no profile before the conversation")
			lab.events.acknowledge(["offer"])
		if day<=2: check.call(lab.visible_keys()==Jobs.Research.LOOKUP,"no hints about later work on lookup days")
		if day==3: check.call(lab.visible_keys()==Jobs.Research.LOOKUP+["nli","rag","expand","top","beam"],"summary shares the two reading roots")
		if day==1:
			check.call(run.earned_hundredths()==150 and not run.train("nli") and not run.train("top") and not run.train("index"),"only the lookup foundations on first night")
			if mode>0: check.call(run.train("floor") and not run.train("topic") and run.balance_hundredths()==50,"first night funds one technology")
		if day==2:
			check.call(run.earned_hundredths()==150+size*30+20 and "offer" not in lab.events.pending,"two special loan rewards and no early approval")
			if mode==2: check.call(run.train("facets"),"filters precede title matching")
			if mode>0: check.call(run.train("topic" if mode==1 else "match_title") and not run.train("index") and not run.train("expand"),"either middle node first, no reading shortcut")
		if day==3 and mode>0:
			check.call(lab.gate("expand")=="" and run.train("beam") and not run.train("decode") and not run.train("verify"),"reading research after a timeout")
		if day==4 and mode>0:
			check.call(lab.profile=="beam" and run.train("rag") and lab.gate("decode")=="" and not run.train("verify"),"advanced reading after recommendation")
		if day==5:
			check.call(lab.sql_visible() and not run.train("sql") and "staff" in lab.events.pending,"first report reveals locked SQL")
		if day==6 and mode==2: check.call(not run.train("sql") and lab.verified_reports.size()==1,"unsent report does not qualify")
		if day==sql_night and mode>0:
			check.call(lab.sql_open() and "sql" in lab.events.pending and run.train("sql") and not run.train("sort") and not run.train("join"),"SQL needs a subsequent report to open its children")
		if day==sql_night+1 and mode>0:
			check.call(lab.sql_practiced and run.train("join") and not run.train("complex") and "sort" in lab.visible_keys() and "complete" in lab.visible_keys(),"new SQL report recognizes earlier manual work")
		if mode>0 and day>sql_night:
			var totals := "buy" in cases or "monthly" in cases
			check.call(("group" in lab.visible_keys())==totals and ("complex" in lab.visible_keys())==totals,"no aggregation or joint node without a matching report")
			if not totals: check.call(not run.train("group"),"hidden purchase rejected")
			elif "group" not in lab.owned and run.balance_hundredths()>=800:
				check.call(run.train("group") and run.train("complex"),"complex research needs both branches")
		if mode==0: check.call(lab.owned.is_empty() and not lab.sql_practiced and not run.train("group"),"entire opening by hand")
		var legacy := _legacy_copy(run)
		check.call(legacy.lab.owned==lab.owned and legacy.lab.profile==lab.profile and legacy.balance_hundredths()==run.balance_hundredths() and legacy.lab.visible_keys()==lab.visible_keys(),"migrate v0.16 purchases and discoveries on night %d" % day)
		run=Checks._resume(run)
		check.call(run.lab.received==lab.received and run.lab.visible_keys()==lab.visible_keys(),"same discovered branches across night save")
		check.call(run.lab.owned==lab.owned and run.lab.profile==lab.profile and run.lab.sql_practiced==lab.sql_practiced and run.lab.events.pending==lab.events.pending and run.balance_hundredths()==run.earned_hundredths()-lab.spent(),"restore at each research boundary")
		check.call(run.next_day(),"advance opening day")
	if mode>0: check.call("complex" in run.lab.owned,"advanced SQL funded by day ten")
	check.call(run.history.size()==60 and run.patron_totals().values().reduce(func(a,b): return a+b)==54 and cases.size()==6 and Staff.KINDS.all(func(k): return k in cases),"first cycle has 54 patron and six distinct staff requests")
