extends RefCounted

const Jobs := preload("res://assignments.gd")
const Lab := preload("res://research.gd")
const Rules := preload("res://reading_rules.gd")
const Texts := preload("res://excerpts.gd")

static func _resume(jobs: Jobs) -> Jobs:
	var cfg := ConfigFile.new()
	jobs.store(cfg)
	var loaded := Jobs.new()
	loaded.restore(cfg)
	return loaded

static func _solve_lookup(jobs: Jobs, i: int) -> void:
	jobs.begin(jobs.tasks[i])
	jobs.note().place=jobs.current().target
	jobs.note().loan=jobs.current().target
	jobs.submit()

static func _readers() -> Jobs:
	var jobs := Jobs.new()
	_solve_lookup(jobs,0)
	jobs.accept()
	_solve_lookup(jobs,1)
	_solve_lookup(jobs,2)
	jobs.accept()
	# Exercise the old 6.6 P tutorial credit in tests that need late-game skills.
	return _legacy_credit(jobs,{"Q-001":20,"Q-002":23,"Q-003":23})

static func _legacy_credit(jobs: Jobs, tenths: Dictionary, owned := []) -> Jobs:
	var cfg := ConfigFile.new()
	jobs.store(cfg)
	cfg.erase_section_key("tiamat","parameter_scale")
	cfg.erase_section_key("tiamat","parameter_awards_hundredths")
	cfg.set_value("tiamat","parameter_awards_tenths",tenths)
	cfg.erase_section_key("research","paid")
	cfg.set_value("research","owned",owned)
	var upgraded := Jobs.new()
	upgraded.restore(cfg)
	return upgraded

static func _night() -> Jobs:
	var jobs := _readers()
	for i in [3,4,5]:
		jobs.begin(jobs.tasks[i])
		jobs.advance_response(120000)
	return jobs

# Unit fixtures can represent prior deployments even on the fixed tutorial order.
static func _grant(jobs: Jobs, key: String) -> bool:
	return jobs.lab.purchase(key,jobs.balance_hundredths())

static func _both(d: Dictionary, id: int) -> void:
	for i in 2:
		d.slot=i
		Rules.pick(d,id)

static func verify(check: Callable) -> void:
	var jobs := Jobs.new()
	check.call(not jobs.train("index") and not jobs.train("top") and not jobs.train("slots"),"no initial upgrades")
	_solve_lookup(jobs,0)
	check.call(jobs.balance_hundredths()==30 and not _grant(jobs,"floor") and jobs.lab.events.pending.is_empty(),"no first-question grant")
	jobs=_legacy_credit(jobs,{"Q-001":20})
	jobs.accept()
	jobs.begin(jobs.tasks[1])
	check.call(_grant(jobs,"floor") and not _grant(jobs,"floor") and jobs.balance_hundredths()==100,"one exact debit")
	check.call(not _grant(jobs,"expand") and not _grant(jobs,"beam"),"no credit or early company research")
	jobs.begin(jobs.tasks[2])
	check.call("floor" in jobs.note().skills and jobs.notes["Q-002"].skills.is_empty(),"new abilities stay out of active drafts")
	jobs=_resume(jobs)
	check.call(jobs.balance_hundredths()==100 and jobs.lab.owned==["floor"] and jobs.notes["Q-002"].skills.is_empty(),"ledger and skills survive save")
	_solve_lookup(jobs,1)
	jobs=_legacy_credit(jobs,{"Q-001":20,"Q-002":23},["floor"])
	var balance := jobs.balance_hundredths()
	check.call(jobs.lab.offered and jobs.lab.profile=="" and jobs.lab.unlocked.is_empty(),"second question proposes but never installs")
	check.call(not _grant(jobs,"beam") and "top" not in jobs.lab.visible_keys(),"the profile cannot be selected before reading the offer")
	jobs.lab.events.acknowledge(["offer"])
	check.call(_grant(jobs,"beam") and not _grant(jobs,"top") and jobs.balance_hundredths()==balance and jobs.lab.chance()==15,"one exclusive free profile")
	check.call(not _grant(jobs,"verify") and _grant(jobs,"rag") and jobs.lab.chance()==45,"independent branches and prerequisites")
	_solve_lookup(jobs,2)
	jobs.accept()
	check.call(jobs.lab.guaranteed and jobs.lab.unlocked.is_empty(),"lookup preserves RAG and smooth run earns no patch")
	jobs=_resume(jobs)
	jobs.begin(jobs.tasks[3])
	var d := jobs.note()
	check.call(d.fill and not jobs.lab.guaranteed and jobs.lab.profile=="beam" and "beam" in d.skills,"first reader filled exactly once")
	for i in 2:
		var pool := Rules.choices(d,d.page,i)
		check.call(pool.size()==3 and 0 in pool and Rules.choices(_resume(jobs).note(),d.page,i)==pool,"same initial options on reload")
	var lab := Lab.new()
	check.call(not lab.purchase("decode",1000) and lab.chance()==0 and lab.purchase("rag",200) and lab.chance()==30,"RAG first tier")
	check.call(lab.purchase("decode",400) and lab.chance()==60,"decoding rate")
	lab.offered=true
	check.call(lab.purchase("beam",0) and lab.chance()==75,"beam bonus after decoding")
	_updates(check)
	_generation(check)
	_live_campaign(check)
	_upgrade_night(check)

static func _upgrade_night(check: Callable) -> void:
	# 0.14 and 0.15 saved an unpaid list alongside applied skills.
	var run := _night()
	run=_legacy_credit(run,{"Q-001":20,"Q-002":23,"Q-003":23},["index"])
	check.call(run.lab.owned==Lab.LOOKUP and run.balance_hundredths()==460 and not run.train("index"),"former index includes all prerequisites without repricing")
	var cfg := ConfigFile.new()
	run.store(cfg)
	cfg.set_value("research","plan",["expand","beam"])
	cfg.set_value("research","interests",["index","nli"])
	cfg.set_value("research","interest_book","A-12")
	var copy := Jobs.new()
	copy.restore(cfg)
	check.call(copy.exhausted() and copy.lab.owned==Lab.LOOKUP and copy.lab.profile=="" and copy.balance_hundredths()==460,"old unpaid choices discarded and paid skills kept")
	var current := ConfigFile.new()
	copy.store(current)
	for key in ["plan","interests","interest_book"]:
		check.call(not current.has_section_key("research",key),"removed obsolete key "+key)
	check.call(copy.next_day() and copy.balance_hundredths()==460 and copy.lab.profile=="" and copy.lab.owned==Lab.LOOKUP,"opening cannot commit legacy choices")

	# A v0.18 purchase included tab switching and local search for 2 P.
	var older := _readers()
	older.begin(older.tasks[3])
	var saved := ConfigFile.new()
	older.store(saved)
	saved.set_value("research","owned",["floor","match_title"])
	saved.set_value("research","paid",{"floor":100,"match_title":200})
	var notes: Dictionary=saved.get_value("library","notes")
	notes[older.current().id].skills=["floor","match_title"]
	saved.set_value("library","notes",notes)
	var split := Jobs.new()
	split.restore(saved)
	for i in 2:
		check.call(split.lab.owned==["floor","facets","match_title"] and split.balance_hundredths()==360,"filters and matching together still cost two points")
		check.call(split.note().skills==split.lab.owned,"existing title searches retain tabs in the active turn")
		split=_resume(split)

	# Simulate v0.17 with both a closed day and a reward on the current day.
	var prior := Jobs.new()
	prior.new_run(Jobs.new(),3101)
	for i in prior.tasks.size(): _solve_lookup(prior,i)
	prior.next_day()
	_solve_lookup(prior,0)
	for record in prior.history.values(): record[1]=20
	var upgraded := _legacy_credit(prior,{"Q-006":20},["index","expand"])
	for i in 2:
		upgraded=_resume(upgraded)
		check.call(upgraded.carried_hundredths==1000 and upgraded.earned_hundredths()==1200 and upgraded.balance_hundredths()==600,"old history, daily rewards and purchase prices scale exactly once")
		check.call(upgraded.lab.owned==Lab.LOOKUP+["expand"] and upgraded.lab.visible_keys()==Lab.LOOKUP,"early expansion works without disclosing future requests")
	_solve_lookup(upgraded,1)
	check.call(_resume(upgraded).balance_hundredths()==600+Jobs._maximum_hundredths(upgraded.tasks[1]),"new rewards alongside old credit")

# Earn the actual cost through the random generator, save a rewritten draft
# and submit it with the same grading rules as a hand-picked original.
static func _live_campaign(check: Callable) -> void:
	var jobs := preload("res://rotation_checks.gd").ordinary(Jobs.new(),93741)
	var expanded := jobs.collection.search("입장권",true)
	check.call("Y-11.01" in expanded and not "Y-11.01" in jobs.collection.search("입장권"),"expanded catalog includes cinema synonyms")
	for i in jobs.tasks.size():
		jobs.begin(jobs.tasks[i])
		check.call(preload("res://rotation_checks.gd")._solve(jobs),"reference solution on generated run")
	for day in 2:
		check.call(jobs.next_day(),"earn another day of budget for advanced research")
		for i in jobs.tasks.size():
			jobs.begin(jobs.pending()[0])
			check.call(preload("res://rotation_checks.gd")._solve(jobs),"earn research from live missions")
	var funds := jobs.balance_hundredths()
	jobs.lab.events.acknowledge(["offer"])
	check.call(jobs.train("rag") and jobs.train("decode") and jobs.train("top") and not jobs.train("beam"),"complete both levels and one profile")
	check.call(jobs.balance_hundredths()==funds-600 and jobs.lab.owned==["rag","decode"] and jobs.lab.profile=="top","all selections are paid and active immediately")
	jobs=_resume(jobs)
	check.call(jobs.next_day() and jobs.balance_hundredths()==funds-600 and jobs.lab.profile=="top" and not jobs.next_day(),"no second debit at opening")
	var used := false
	for i in jobs.tasks.size():
		if not used and jobs.tasks[i].has("kind"):
			jobs.begin(jobs.tasks[i])
			var task := jobs.current()
			var d := jobs.note()
			var answer := Rules.solution(task)
			for j in 2:
				d.slot=j
				d.page=answer[j]
				Lab.visit(d,d.page)
				if j==0: Rules.rewrite(d,Rules.WORDS[d.page][0])
				Rules.pick(d,4 if j==0 else 0)
				if task.kind==4: d.checked.append(Texts.shelf(d.page))
			check.call(preload("res://rotation_checks.gd")._valid_key(jobs),"developer key supports rewritten choices")
			var saved := _resume(jobs)
			check.call(d==saved.note() and saved.lab.owned==["rag","decode"] and saved.balance_hundredths()==jobs.balance_hundredths(),"rotating draft, constrained wording and exact balance restored")
			jobs=saved
			check.call(jobs.submit().score==100,"ordinary scoring on new campaign after reload")
			used=true
		else:
			jobs.begin(jobs.tasks[i])
			check.call(preload("res://rotation_checks.gd")._solve(jobs),"reference solution on generated run")
	check.call(used and jobs.done.size()==jobs.tasks.size() and jobs.train("floor"),"funded research also works between batches")

	_continuation(check,jobs)

static func _continuation(check: Callable, jobs: Jobs) -> void:
	var delays := 0
	var final_staff := jobs.lab.staff_ids.size()+4
	for cycle in range(1,5):
		var before := jobs.tasks.map(func(t): return t.signature)
		var budget := jobs.balance_hundredths()
		var offset := jobs.history.size()+jobs.tasks.size()
		var totals := jobs.patron_totals()
		check.call(jobs.exhausted() and jobs.pending().is_empty(),"night has no pending requests")
		jobs=_resume(jobs)
		check.call(jobs.next_day() and not jobs.next_day(),"open once and only once")
		jobs=_resume(jobs)
		check.call(jobs.patron_totals()==totals and jobs.balance_hundredths()==budget and jobs.lab.profile=="top" and "floor" in jobs.lab.owned,"carry outcomes, budget and abilities across batches")
		check.call(jobs.collection.records.size()==324 and jobs.tasks.all(func(t):return t.signature not in before),"new questions on the same collection")
		check.call(jobs.pending().size()==1 and jobs.current().id=="Q-%03d" % (offset+1),"unique IDs, one opening inquiry")
		for i in jobs.tasks.size():
			jobs.begin(jobs.pending().back())
			if i%2==0:
				jobs.advance_response(120000)
				delays+=1
			else: check.call(preload("res://rotation_checks.gd")._solve(jobs),"continuation is playable")
	var totals := jobs.patron_totals()
	check.call(totals.resolved+totals.timed_out==jobs.history.size()+jobs.tasks.size()-final_staff and totals.departed==0 and jobs.lab.staff_ids.size()==final_staff,"separate lifetime patron and staff counters")
	check.call(jobs.lab.events.pending.count("slots")==1 and jobs.lab.delays.size()==delays,"linked event issued once across batches")
	var saved := ConfigFile.new()
	jobs.store(saved)
	saved.erase_section("external_events")
	var legacy := Jobs.new()
	legacy.restore(saved)
	check.call(legacy.lab.events.pending.has("slots") and legacy.lab.events.pending.has("offer"),"0.9 deployments get one conversation")
	legacy.lab.events.acknowledge(["slots"])
	var remaining := _resume(legacy).lab.events.pending
	check.call("offer" in remaining and "staff" in remaining and "slots" not in remaining and remaining==legacy.lab.events.pending,"do not acknowledge unrelated updates")

static func _updates(check: Callable) -> void:
	var jobs := Jobs.new()
	jobs.begin(jobs.current())
	jobs.note().place="A-12"
	jobs.submit()
	jobs.note().place=jobs.current().target
	jobs.submit()
	jobs=_resume(jobs)
	_solve_lookup(jobs,0)
	check.call(jobs.lab.low==["Q-001"],"two errors and correction on one question count once")
	jobs.accept()
	jobs.begin(jobs.tasks[1])
	jobs.note().loan="S-21"
	jobs.submit()
	jobs.advance_response(120000)
	check.call(jobs.lab.low.size()==2 and jobs.lab.delays.size()==1 and jobs.lab.unlocked.is_empty(),"two distinct errors held until third closure")
	_solve_lookup(jobs,2)
	check.call(jobs.lab.unlocked==["slots"] and jobs.lab.events.pending.count("slots")==1,"slot grant after repeated lookup failures")
	jobs=_resume(jobs)
	check.call(jobs.lab.unlocked==["slots"] and jobs.lab.events.pending.count("slots")==1,"grant survives without replay")
	var lab := Lab.new()
	lab.settle("a",{"low":true},false,1)
	lab.settle("b",{"invented":true},true,2)
	lab.settle("c",{},false,3)
	check.call(lab.unlocked.is_empty(),"mixed signals never add together")
	lab.settle("d",{"invented":true},true,4)
	check.call(lab.unlocked==["slots","extract"] and lab.reason=="delay","simultaneous independent grants")
	jobs=_readers()
	for i in [3,4]:
		jobs.begin(jobs.tasks[i])
		var d := jobs.note()
		Rules.pick(d,2)
		check.call(not jobs.reanalyze() and not jobs.submit().ended and d.revised and d.remaining_ms==120000,"partial invented answer triggers automatic recovery")
		jobs.advance_response(120000)
	check.call(jobs.lab.invented.size()==2 and "extract" in jobs.lab.unlocked and not jobs.lab.used,"two separate fabricated replies with follow-ups")
	jobs=_resume(jobs)
	jobs.begin(jobs.tasks[5])
	check.call(not jobs.reanalyze() and not jobs.lab.used,"no consumption on incomplete draft")
	_both(jobs.note(),1)
	var picks: Array=jobs.note().picks.duplicate()
	jobs.advance_response(11111)
	check.call(jobs.reanalyze() and not jobs.reanalyze() and jobs.note().picks==picks and jobs.note().remaining_ms==108889 and jobs.note().requests==0,"manual reanalysis preserves clock and selections")
	jobs=_resume(jobs)
	check.call(jobs.lab.used and jobs.note().revised and not jobs.train("rag") and not jobs.note().fill,"daytime research cannot affect a saved draft")
	jobs=_readers()
	jobs.begin(jobs.tasks[3])
	Rules.pick(jobs.note(),1)
	jobs.submit()
	jobs.advance_response(120000)
	check.call(jobs.lab.invented.is_empty(),"unspecific answer is not invented evidence")

static func _generation(check: Callable) -> void:
	var jobs := _readers()
	jobs.lab.events.acknowledge(["offer"])
	check.call(_grant(jobs,"rag") and _grant(jobs,"decode") and _grant(jobs,"top") and jobs.balance_hundredths()==60,"advanced price and Top-k")
	jobs.begin(jobs.tasks[3])
	var d := jobs.note()
	d.page="a6"
	Rules.pick(d,1)
	d.slot=0
	var old := Rules.sentence(jobs.current(),d,0)
	check.call(not Rules.rewrite(d,"유령") and Rules.rewrite(d,"유리병") and not Rules.rewrite(d,"창턱"),"one constraint on selected passage only")
	var pool := Rules.choices(d,d.page,0)
	check.call(pool.size()==3 and 4 in pool and not 4 in Rules.choices(d,d.page,1),"constrained support only in one slot")
	for id in pool:
		check.call("유리병" in Rules.option_text(jobs.current(),d,d.page,id),"keyword in each rewritten option")
	for id in ["a6","a18","A-12","a18"]: Lab.visit(d,id)
	jobs=_resume(jobs)
	d=jobs.note()
	check.call(Rules.sentence(jobs.current(),d,0)==old and Rules.choices(d,d.page,0)==pool and d.visited==["a18","A-12","a6"],"rewritten candidates, unchanged draft and history survive")
	Rules.pick(d,4)
	d.page="a18"
	Rules.pick(d,0)
	check.call(jobs.submit().score==100,"constrained supported wording uses ordinary scoring")
	for page in Texts.PAGES:
		var words: Array=Rules.WORDS.get(page,[])
		check.call(words.size()==2 and words.all(func(word):return word in Texts.PAGES[page][3]),"attested constraints "+page)
	check.call(Rules.WORDS.size()==Texts.PAGES.size(),"all passages have keywords")
