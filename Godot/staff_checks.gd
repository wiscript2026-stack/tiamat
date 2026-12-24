extends RefCounted
const Jobs := preload("res://assignments.gd")
const Staff := preload("res://staff_cases.gd")
const SQL := preload("res://staff_sql.gd")
const Lab := preload("res://research.gd")
const RotationChecks := preload("res://rotation_checks.gd")

static func reload_run(j: Jobs) -> Jobs:
	var cfg := ConfigFile.new()
	j.store(cfg)
	var copy := Jobs.new()
	copy.restore(cfg)
	return copy

# Play real generated groups and stop on the next unstarted staff request.
static func finish_day(j: Jobs) -> bool:
	for i in j.tasks.size()-j.closed_count():
		j.begin(j.pending()[0])
		if not RotationChecks._solve(j): return false
	return j.exhausted()

static func find_report(j: Jobs) -> Dictionary:
	for i in 16:
		if j.exhausted(): j.next_day()
		var task: Dictionary=j.pending()[0]
		if task.has("staff"): return task
		j.begin(task)
		if not RotationChecks._solve(j): return {}
	return {}

static func example(kind: String, skills: Array) -> Jobs:
	var j := Jobs.new()
	var task := Staff.build(kind,Staff.EXAMPLES[kind],j.collection,0)
	task.id="Q-020"
	j.tasks=[task]
	j.arrivals=[1]
	j.lab.owned=skills.duplicate()
	j.begin(task)
	return j

static func verify(check: Callable) -> void:
	var run := RotationChecks.ordinary(Jobs.new(),127366)
	var seen := []
	for n in 3:
		var task := find_report(run)
		seen.append(task.staff)
		check.call(run.lab.authorized and run.lab.events.pending.count("staff")==1,"one staff approval")
		check.call(run.lab.sql_open()==(n==2),"earned reports only")
		check.call(not run.train("sql"),"no SQL training during the day")
		run.begin(task)
		var solution := Staff.solution(task)
		var d := run.note()
		Staff.pin(task,d,solution.pins.front())
		check.call(run.submit().verified and d.requests==1 and d.remaining_ms==120000,"partial evidence resets response clock")
		if n==0:
			run.submit()
			run.advance_response(120000)
			check.call(run.lab.verified_reports==[task.id],"retries never double count a report")
		else:
			if n==2:
				check.call(not run.train("sort") and "sort" not in d.skills,"purchases affect fresh reports only")
				d.query="SELECT * FROM "+d.table
				d.sql_mode=true
			run=reload_run(run)
			check.call(run.note()==d and run.lab.owned.size()==(1 if n==2 else 0),"draft, SQL, skills and order restored")
			Staff.pin(task,run.note(),solution.pins.front())
			check.call(RotationChecks._solve(run),"staff resubmission accepted")
		if n==1:
			check.call(finish_day(run),"close second day")
			check.call(run.train("sql") and not run.train("join") and not run.train("complex"),"basic SQL alone until another report appears")
	for i in 9:
		check.call(finish_day(run),"finish deployed reports")
		if "complex" in run.lab.visible_keys() and run.balance_hundredths()>=1200: break
		run.next_day()
	check.call(run.train("join") and not run.train("complex") and run.train("group") and run.train("complex"),"both prerequisites required")
	check.call(run.lab.owned==["sql","join","group","complex"] and not run.train("join"),"SQL dependencies applied immediately and only once")
	run.lab.template="SELECT * FROM "+run.current().get("list",["copies"])[0]
	check.call(reload_run(run).lab.template==run.lab.template,"template restored")
	check.call(seen.all(func(kind):return kind in Staff.KINDS and seen.count(kind)==1) and run.lab.events.pending.count("sql")==1,"first three requests without replacement and single event")
	var expired := example("trace",[])
	expired.advance_response(120000)
	check.call(expired.lab.visible_keys()==["sql"] and "0/2" in expired.lab.gate("sql") and expired.balance_hundredths()==0,"first timeout reveals basic SQL without credit")
	for kind in Staff.BOOK_CASES:
		var manual := example(kind,[])
		var q := example(kind,Lab.SQL)
		var t := manual.current()
		var expected := Staff.solution(t)
		var target := {"trace":"B-032","merge":"M-14","buy":"달의 정원"}
		var queries := {
			"trace":"SELECT c.barcode, s.scanned_at, s.location FROM copies AS c LEFT JOIN scans AS s ON c.barcode=s.barcode WHERE c.book_id = 'BK-021' AND c.status = '대출 가능' ORDER BY s.scanned_at DESC LIMIT 1;",
			"merge":"SELECT r.record_id, e.year FROM records r JOIN editions e ON r.record_id=e.record_id WHERE r.title='옛 항구 지도집' AND r.edition='초판' ORDER BY r.record_id",
			"buy":"SELECT h.title, waiting, total, ordered, o.cancelled FROM holds h JOIN stock s ON h.book_id=s.book_id JOIN orders o ON s.book_id=o.book_id WHERE h.title='달의 정원'"}
		var output := SQL.run(queries[kind],t.ledgers,q.note().skills)
		check.call(not output.has("error") and output.rows[0][0]==target[kind],"direct SQL "+kind+" "+output.get("error",""))
		if output.has("error"): continue
		if kind=="trace": check.call(output.rows[0][2]=="R-23","latest valid scan")
		if kind=="merge": check.call(output.rows.size()==2 and output.rows[1][0]=="M-27","exclude revised edition")
		if kind=="buy": check.call(expected.action==1 and output.rows[0].slice(1)==[7,2,2,1],"net incoming orders")
		for refs in output.refs:
			for src in refs: Staff.pin(t,q.note(),src,queries[kind])
		q.note().action=expected.action
		for src in expected.pins: Staff.pin(t,manual.note(),src)
		manual.note().action=expected.action
		check.call(Staff.ready(t,q.note()) and q.submit().score==100 and manual.submit().score==100 and q.reward_hundredths()==manual.reward_hundredths(),"equal settlement "+kind)
	var t := example("trace",[]).current()
	var tables: Dictionary=t.ledgers
	for pair in [["SELECT COUNT(*) FROM scans","group"],["SELECT * FROM (SELECT * FROM scans) x","complex"]]:
		var hidden := SQL.run(pair[0],tables,["sql"],["sql"])
		var visible := SQL.run(pair[0],tables,["sql"],["sql",pair[1]])
		check.call(Lab.NAMES[pair[1]] not in hidden.error and Lab.NAMES[pair[1]] in visible.error,"SQL feedback only names discovered research")
	for query in ["SELECT * FROM scans ORDER BY barcode","SELECT * FROM copies JOIN scans ON copies.barcode=scans.barcode","SELECT count(*) FROM scans","SELECT * FROM (SELECT * FROM scans) x","SELECT * FROM scans; DELETE FROM scans","UPDATE scans","SELECT * FROM personal","SELECT missing FROM scans","SELECT * FROM scans WHERE barcode='","SELECT * FROM scans WHERE","SELECT * FROM scans WHERE barcode LIKE 'B%'"]:
		check.call(SQL.run(query,tables,["sql"]).has("error"),"reject unavailable query "+query)
	for pair in [
		["SELECT scanned_at, location FROM scans WHERE barcode = 'B-032';",2],
		["SELECT * FROM scans WHERE location IS NULL",1],
		["SELECT * FROM scans WHERE barcode='B-000'",0],
		["SELECT COUNT(*) AS n, barcode FROM scans GROUP BY barcode HAVING COUNT(*) > 1",2],
		["SELECT DISTINCT barcode FROM scans WHERE barcode IN ('B-031','B-032') OR location LIKE 'R-%'",2],
		["SELECT * FROM scans WHERE scanned_at BETWEEN '2020-09-14 09:15' AND '2020-09-14 09:20'",2],
		["SELECT * FROM copies c WHERE EXISTS (SELECT * FROM scans s WHERE s.barcode=c.barcode)",4],
		["SELECT * FROM copies c WHERE NOT EXISTS (SELECT * FROM scans s WHERE s.barcode=c.barcode)",0],
		["SELECT * FROM scans WHERE barcode IN (SELECT barcode FROM copies WHERE status='대출 가능')",4],
		["SELECT * FROM scans WHERE scanned_at=(SELECT MAX(scanned_at) FROM scans)",1],
		["WITH review AS (SELECT CASE WHEN location IS NULL THEN '확인' ELSE '정상' END AS decision FROM scans) SELECT decision, COUNT(*) AS books FROM review GROUP BY decision",2]]:
		var result := SQL.run(pair[0],tables,Lab.SQL)
		check.call(not result.has("error") and result.rows.size()==pair[1],pair[0]+" "+result.get("error",""))
	var group := SQL.run("SELECT COUNT(*), COUNT(location) FROM scans",tables,Lab.SQL)
	check.call(group.rows==[[6,5]] and group.refs[0].size()==6,"count nulls and retain contributing sources")
	var total := SQL.run("SELECT SUM(waiting), MIN(waiting), MAX(waiting) FROM holds",example("buy",[]).current().ledgers,Lab.SQL)
	check.call(total.rows==[[28,4,9]],"numeric aggregate")
	_more_reports(check)

const Reports := Staff.Reports
const SORT_QUERY := "SELECT hold_id, barcode, waiting FROM pickup WHERE picked_at IS NULL AND expires_at < '09:30' ORDER BY waiting DESC, expires_at"
const JOIN_QUERY := "SELECT i.issue_id, i.issue_no, i.claim_on FROM issues i LEFT JOIN receipts r ON i.issue_id = r.issue_id AND r.status = '입고' WHERE i.form = '단독' AND r.issue_id IS NULL"
const GROUP_QUERY := "SELECT activity, SUM(qty) AS total FROM counts WHERE period = '2020-08' AND status = '확정' GROUP BY activity"
const PICK_QUERY := "SELECT p.hold_id, p.barcode, p.waiting FROM pickup p LEFT JOIN extensions e ON p.hold_id=e.hold_id AND e.decision='승인' WHERE p.picked_at IS NULL AND p.expires_at < '09:30' AND (e.new_until IS NULL OR e.new_until < '09:30') ORDER BY p.waiting DESC, p.expires_at"
const ISSUE_QUERY := "SELECT i.issue_id FROM issues i WHERE i.form='단독' AND i.claim_on<='2020-09-14' AND NOT EXISTS (SELECT 1 FROM receipts r WHERE r.issue_id=i.issue_id AND r.status='입고')"
const MONTH_QUERY := "SELECT SUM(qty) AS monthly FROM counts WHERE period='2020-08' AND status='확정' AND activity IN ('신규','연장')"

static func _more_reports(check: Callable) -> void:
	var pickup := example("pickup",[]).current()
	var issues := example("issues",[]).current()
	var monthly := example("monthly",[]).current()
	for item in [[pickup,SORT_QUERY,"sort"],[issues,JOIN_QUERY,"join"],[monthly,GROUP_QUERY,"group"]]:
		var ledgers: Dictionary=item[0].ledgers
		var simple: String="SELECT * FROM "+item[0].list[0]
		check.call(SQL.run(simple,ledgers,[]).has("error") and SQL.run(simple,ledgers,["sql"]).rows.size()==ledgers[item[0].list[0]].rows.size(),"basic access "+item[0].staff)
		check.call(SQL.run(item[1],ledgers,["sql"]).has("error") and not SQL.run(item[1],ledgers,["sql",item[2]]).has("error"),"independent SQL unlock "+item[2])
	var ordered := SQL.run(SORT_QUERY,pickup.ledgers,["sql","sort"])
	check.call(ordered.rows.map(func(a): return a[0])==["H13","H11","H16","H12"],"include unverified approval, exclude exact deadline and collected")
	var moved := SQL.run(PICK_QUERY,pickup.ledgers,["sql","sort","join"])
	check.call(moved.rows.map(func(a): return a[1])==["B-711","B-773","B-804"],"approved extension vs application")
	var missing := SQL.run(JOIN_QUERY,issues.ledgers,["sql","join"])
	check.call(missing.rows.size()==2 and missing.rows.all(func(a): return a[0] in ["I81","I91"]),"returned, received, too early and special issues")
	check.call(SQL.run(ISSUE_QUERY,issues.ledgers,Lab.SQL).rows==[["I81"]],"claim window and absence in receipt register")
	var total := SQL.run(MONTH_QUERY,monthly.ledgers,["sql","sort","group"])
	check.call(total.rows==[[104]] and total.refs[0].size()==6,"monthly circulation counts exclude cancellations, reading room, September")
	var m := example("monthly",[])
	for src in Staff.solution(m.current()).pins: Staff.pin(m.current(),m.note(),src)
	var d := m.note()
	d.desk=["신규"]
	d.month=["신규","연장"]
	d.cause=0
	d.action=1
	var sums := Reports.totals(m.current(),d)
	check.call(sums.desk==86 and sums.month==104 and sums["연장"]==18,"manual grouped subtotals")
	m.advance_response(95000)
	check.call(m.submit().score==90 and d.remaining_ms==120000 and d.pins.size()==7,"wrong disposition preserves evidence and resets time")
	d.action=0
	check.call(m.submit().score==100 and m.reward_hundredths()==47,"settle corrected monthly report")
	var flags := {}
	for kind in Reports.KINDS:
		var solvable := true
		for seed_value in 100:
			var j := Jobs.new()
			var t := Staff.build(kind,"",j.collection,seed_value)
			t.id="Q-001"
			j.tasks=[t]
			j.arrivals=[1]
			j.begin(t)
			var answer := Staff.solution(t)
			if not RotationChecks._solve(j) or j.reward_hundredths()!=(40 if kind=="pickup" else 50):
				solvable=false
				break
			var original := j.note()
			var loaded := {"skills":[]}
			Staff.setup(t,loaded,original)
			for key in loaded:
				if loaded[key]!=original[key]: solvable=false
			if Staff.evaluate(t,loaded).score!=100: solvable=false
			match kind:
				"pickup":
					if answer.action==1: flags.empty_pickup=true
					if answer.priorities.size()==2:
						loaded.priority=answer.priorities[1]
						flags.tie=Staff.evaluate(t,loaded).score==100
					elif not answer.priorities.is_empty():
						var src: String=answer.priorities.front()
						loaded.routes[src]=1-loaded.routes[src]
						if Staff.evaluate(t,loaded).score==100: solvable=false
				"issues":
					if answer.action==1: flags.none=true
					if answer.action==2: flags.partial=true
					if Staff.selected(loaded,"issues").size()>1: flags.multiple=true
					Staff.pin(t,loaded,"receipts/0")
					if Staff.ready(t,loaded) or Staff.evaluate(t,loaded).score==100: solvable=false
				"monthly":
					flags["cause"+str(answer.cause)]=true
					loaded.cause=(loaded.cause+1)%4
					if Staff.evaluate(t,loaded).score!=85: solvable=false
		check.call(solvable,"100 varied ledgers, save, correct and incorrect reports "+kind)
	check.call(flags.size()==9 and flags.values().all(func(v):return v),"empty lists, ties, batch claims, sync lag, four reporting differences")
	_rotation(check)

static func _rotation(check: Callable) -> void:
	var run := RotationChecks.ordinary(Jobs.new(),397501)
	var seen := []
	for n in 12:
		var t := find_report(run)
		check.call(t.staff not in seen.slice(maxi(0,n-2)) and t.difficulty==Staff.difficulty(t.staff),"recent staff exclusions and tier")
		seen.append(t.staff)
		run.begin(t)
		check.call(RotationChecks._solve(run),"complete report "+t.staff)
		run=reload_run(run)
		if n%6==5: check.call(Staff.KINDS.all(func(k):return k in seen.slice(n-5)),"all six without replacement")
	check.call(finish_day(run),"finish twelfth day")
	var old := run.tasks.duplicate(true)
	check.call(run.train("sql") and not run.train("sort") and run.tasks==old,"training leaves issued tasks unchanged")
	check.call(run.next_day() and finish_day(run) and run.train("sort"),"apply sorting after a new report")
	run=reload_run(run)
	check.call(run.lab.owned==["sql","sort"] and run.preferred_staff==["pickup"],"new staff preference survives a night save")
	for n in 3:
		var task := find_report(run)
		run.begin(task)
		if task.staff=="pickup": break
		RotationChecks._solve(run)
	check.call(run.current().staff=="pickup" and "sort" in run.note().skills and run.preferred_staff.is_empty(),"prioritize a relevant new request without breaking recent exclusion")
