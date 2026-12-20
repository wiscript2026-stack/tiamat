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
static func find_report(j: Jobs) -> Dictionary:
	for i in 12:
		if j.exhausted(): j.advance_arrivals(5000)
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
	var run := Jobs.new()
	run.new_run(Jobs.new(),127366)
	var seen := []
	for n in 3:
		var task := find_report(run)
		seen.append(task.staff)
		check.call(run.lab.authorized and run.lab.events.pending.count("staff")==1,"one staff approval")
		check.call(run.lab.sql_open()==(n==2),"earned reports only")
		if n==2:
			check.call(run.train("sql") and not run.train("complex") and run.train("join") and not run.train("complex") and run.train("group") and run.train("complex"),"both prerequisites required")
		else: check.call(not run.train("sql"),"no purchase before two reports")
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
				check.call(run.train("sort") and "sort" not in d.skills,"purchases affect fresh reports only")
				d.query="SELECT * FROM "+d.table
				d.sql_mode=true
				run.lab.template=d.query
			run=reload_run(run)
			check.call(run.note()==d and run.lab.owned.size()==(5 if n==2 else 0),"draft, SQL, skills and order restored")
			if n==2: check.call(run.lab.template==d.query,"template restored")
			Staff.pin(task,run.note(),solution.pins.front())
			check.call(RotationChecks._solve(run),"staff resubmission accepted")
	check.call(Staff.KINDS.all(func(kind):return kind in seen) and run.lab.events.pending.count("sql")==1,"all three requests without replacement and single event")
	var expired := example("trace",[])
	expired.advance_response(120000)
	check.call(expired.lab.verified_reports.is_empty() and expired.balance_tenths()==0,"unanswered timeout cannot unlock research")
	for kind in Staff.KINDS:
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
		check.call(Staff.ready(t,q.note()) and q.submit().score==100 and manual.submit().score==100 and q.reward_tenths()==manual.reward_tenths(),"equal settlement "+kind)
	var t := example("trace",[]).current()
	var tables: Dictionary=t.ledgers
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
