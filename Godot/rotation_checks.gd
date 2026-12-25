extends RefCounted

const Jobs := preload("res://assignments.gd")
const Rotation := preload("res://rotation.gd")
const Catalog := preload("res://catalog.gd")
const Rules := preload("res://reading_rules.gd")
const Texts := preload("res://excerpts.gd")

static func _valid_key(run: Jobs) -> bool:
	var t := run.current()
	var d := run.note().duplicate(true)
	var key := preload("res://developer_answer.gd").new(run)
	if key.draft.is_empty() or key.rows.is_empty() or run.note()!=d: return false
	d.merge(key.draft,true)
	if run.is_staff(): return Jobs.Staff.ready(t,d) and Jobs.Staff.evaluate(t,d).score==100
	if run.is_reading():
		for i in 2:
			if d.picks[i] not in Rules.choices(d,d.sources[i],i): return false
		return Rules.evaluate(t,d).score==100
	return d.place==t.target and d.loan==t.target

static func _solve(jobs: Jobs) -> bool:
	var t := jobs.current()
	var d := jobs.note()
	if jobs.is_staff():
		var report := Jobs.Staff.solution(t)
		for src in report.pins: Jobs.Staff.pin(t,d,src)
		d.action=report.action
		match t.staff:
			"pickup":
				d.routes=report.routes
				if report.priorities: d.priority=report.priorities[0]
			"issues": Jobs.Staff.Reports.attach_register(t,d)
			"monthly":
				d.desk=report.desk
				d.month=report.month
				d.cause=report.cause
		if not Jobs.Staff.ready(t,d): return false
	elif jobs.is_reading():
		var solution := Rules.solution(t)
		if solution.size()!=2: return false
		for i in 2:
			if solution[i] not in t.pages: return false
			d.slot=i
			d.page=solution[i]
			Rules.pick(d,1)
		if not Rules.consult(d): return false
		for i in 2:
			d.slot=i
			d.page=solution[i]
			Rules.pick(d,0)
			if t.kind==4:
				var id := Texts.shelf(solution[i])
				if jobs.collection.status(id)!="대출 가능": return false
				d.checked.append(id)
			if Rules.draft(t,d,i).is_empty(): return false
	else:
		d.place=t.target
		d.loan=t.target
		if jobs.draft().is_empty(): return false
		if (t.difficulty==1)!=(jobs.collection.status(t.target)=="대출 가능"): return false
	return jobs.submit().score==100

static func _roundtrip(jobs: Jobs) -> bool:
	var config := ConfigFile.new()
	jobs.store(config)
	var loaded := Jobs.new()
	loaded.restore(config)
	return loaded.tasks==jobs.tasks and loaded.collection.records==jobs.collection.records and loaded.collection.shelves==jobs.collection.shelves and loaded.pending()==jobs.pending() and loaded.active==jobs.active and loaded.awards_hundredths==jobs.awards_hundredths and loaded.notes.get(loaded.current().id)==jobs.notes.get(jobs.current().id)

# Rebuild the mixed opening used by version 2 saves. Keep every legacy
# combination under test even though new games now start with lookups.
static func ordinary(previous: Jobs, seed_value: int) -> Jobs:
	var run := Jobs.new()
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var mix := Rotation.new().build(run.collection,previous.tasks,previous.issued(),seed_value,previous.collection.shelves,run.days.draw(rng))
	run.tasks=mix.tasks
	run.arrivals=mix.arrivals
	return run

static func verify(check: Callable) -> void:
	var prev := Jobs.new()
	var previous_kinds := []
	var previous_questions := []
	var first := {}
	var all_books := {}
	var queries := {}
	var types := {}
	var max_held := 0
	var counts := {}
	var titles := {}
	for n in 120:
		var run := ordinary(prev,123456789+n)
		var inventory := run.collection
		var changed := 0
		var full := true
		for code in inventory.shelves:
			var stack: Array=inventory.shelves[code]
			if stack.size()!=12: full=false
			for id in stack:
				if id not in prev.collection.shelves[code]: changed+=1
				all_books[id]=true
				titles[inventory.book(id).title]=true
				if Catalog.stack(id)!=code or not inventory.records.has(id) or inventory.book(id).intro.is_empty(): full=false
		check.call(full and inventory.records.size()==324 and (n==0 or changed==108),"inventory in run %d" % n)
		var order := []
		var tiers := []
		var questions := []
		var targets := []
		var clean := true
		for task in run.tasks:
			var kind: int=5 if task.has("staff") else task.get("kind",1)
			tiers.append(task.difficulty)
			order.append(kind)
			types[kind]=true
			questions.append(task.signature)
			queries[task.signature]=true
			if task.signature in previous_questions: clean=false
			for id in task.targets:
				if id not in inventory.records or id in targets: clean=false
				if n>0 and task.id=="Q-001" and id in prev.tasks[0].targets: clean=false
				targets.append(id)
			for page in task.get("pages",[]):
				if Texts.shelf(page) not in inventory.records: clean=false
		first[order[0]]=true
		check.call(clean and Rotation.valid(tiers) and [1,2,3,4].all(func(k): return k in order) and previous_kinds!=order,"unique feasible schedule %d" % n)
		previous_kinds=order
		previous_questions=questions
		for i in run.tasks.size():
			var queue := run.pending()
			max_held=maxi(max_held,queue.size())
			if queue.is_empty() or queue.size()>3:
				check.call(false,"invalid queue size")
				return
			run.begin(queue.back() if n%2 else queue.front())
			if not _valid_key(run):
				check.call(false,"invalid developer key "+run.current().signature)
				return
			run.advance_response(2831)
			if n<6: check.call(_roundtrip(run),"resume out of order %d/%d" % [n,i])
			if n%3==1:
				run.advance_response(120_000)
			elif n%3==2:
				while not run.is_closed(run.active): run.submit()
			else:
				if not _solve(run):
					check.call(false,"unsolvable "+run.current().signature)
					return
		check.call(run.pending().is_empty() and run.awards_hundredths.size()==run.tasks.size() and (run.balance_hundredths()==tiers.reduce(func(p,t): return p+30+10*(t-1),0) if n%3==0 else run.balance_hundredths()==0),"settlement %d" % n)
		counts[n%3]=run.patron_totals()[["resolved","timed_out","departed"][n%3]]==run.tasks.size()-1
		prev=run
	check.call(counts[0] and counts[1] and counts[2],"staff reports excluded from patron counters")
	check.call(types.size()==5 and first.size()==4 and max_held==3,"mixed first questions and batches")
	check.call(all_books.size()==432 and titles.size()==432,"all 432 editions and titles")
	print("ROTATION 120 runs / ",queries.size()," different requests / ",titles.size()," books")
