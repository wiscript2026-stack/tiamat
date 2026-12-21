extends "res://staff_ledger.gd"

# The staff terminal and SQL evaluator both read this one immutable case file.
const Days := preload("res://operating_days.gd")
const Catalog := preload("res://catalog.gd")
const Reports := preload("res://staff_reports.gd")
const BOOK_CASES := ["trace","merge","buy"]
const KINDS := BOOK_CASES + Reports.KINDS
const EXAMPLES := {"trace":"S-21","merge":"C-12","buy":"A-12","pickup":"","issues":"","monthly":""}
const MAX_QUERY := 1800

static func difficulty(kind: String) -> int:
	return 2 if kind in ["trace","pickup"] else 3

static func eligible(kind: String, book: Dictionary) -> bool:
	if kind=="trace": return book.stock==1 and book.total==2 and book.due!="관내"
	if kind=="merge": return book.year<=2018
	return book.due!="관내"

static func build(kind: String, id: String, books: Collection, seed_value: int, date := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var t := {"staff":kind,"target":id,"targets":[id],"case_seed":seed_value,
		"difficulty":difficulty(kind),"patron":1,"signature":"staff/"+kind+"/"+id,
		"ledgers":{},"list":[],"choices":[],"farewell":"제가 이어서 장부를 확인하겠습니다. 보고는 여기서 마칠게요.",
		"timeout_reply":"회신이 늦어져서 담당자가 직접 확인하기로 했어요."}
	# Undated cases in pre-calendar saves keep the exact original ledger.
	if date!="": t.date=date
	else: date=Days.FIRST
	if kind in Reports.KINDS:
		Reports.build(t,rng)
		return t
	var book := books.book(id)
	t.title=book.title
	var other_id := "A-13" if id!="A-13" else "Y-11"
	var other := books.book(other_id)
	var sample: bool=id==EXAMPLES[kind] and seed_value==0
	match kind:
		"trace":
			t.role="사서 · 대출데스크"
			t.subject="한 권이 남았다는데"
			t.question="『%s』 한 권이 남았는데\n%s 서가에 없어요. 직원을 어디로\n보내면 좋을까요?" % [book.title,Catalog.stack(id)]
			t.hint="대출 가능한 사본과 그 사본의\n마지막 스캔을 찾아 주세요."
			t.rule="같은 바코드의 가장 최근 스캔을 확인하세요. 스캔 시각 이후에 책이 이동했을 수 있습니다."
			t.thanks="확인했어요. 마지막으로 스캔한 곳에 직원을 보내 볼게요."
			t.choices=["마지막 확인 장소에서 재점검","해당 위치에 있다고 확정","분실 처리 요청"]
			var n := 31 if sample else rng.randi_range(11,940)
			var tag := "B-%03d" % (n+int(sample or rng.randi()%2==0))
			var loan := "B-%03d" % (2*n+1-int(tag.substr(2)))
			var alt := "B-%03d" % (n+2)
			var code := "BK-021" if sample else "BK-%03d" % n
			var shelf := Catalog.stack(id)
			var spot: String="R-23" if sample else ["반납 카트","분류대","R-23","C-11"][rng.randi()%4]
			if spot==shelf: spot="반납 카트"
			_ledger(t,"copies","소장 목록","barcode book_id title status shelf","바코드 판본번호 도서명 상태 지정서가",
				[[loan,code,book.title,"대출 중",shelf],[tag,code,book.title,"대출 가능",shelf],
				[alt,"BK-998",other.title,"대출 가능",other_id],["B-998","BK-999",books.book("C-13").title,"대출 중","C-13"]],1,rng)
			_ledger(t,"scans","스캔 이력","barcode scanned_at location","바코드 스캔시각 확인장소",
				[[tag,date+" 09:17",spot],[tag,Days.shift(date,-2)+" 16:40",shelf],[loan,Days.shift(date,-3)+" 14:20","대출대"],
				[alt,date+" 09:19",shelf],[alt,date+" 09:10","자료실"],["B-998",Days.shift(date,-1)+" 11:57",null]],1,rng)
		"merge":
			t.role="사서 · 목록정리"
			t.subject="같은 책이 두 번 등록됐나요?"
			t.question="『%s』 검색 결과가 세 줄입니다.\n어느 두 줄을 중복으로 검토할지,\n나머지 한 줄은 어떻게 할지 알려 주세요." % book.title
			t.hint="서지 두 건과 각각의 발행 정보를\n고정하고 판과 형태를 비교하세요."
			t.rule="같은 제목의 세 기록 중 판·식별번호·발행처·형태가 일치하는 두 건을 찾으세요. 나머지 한 건의 처리도 제안하세요."
			t.thanks="두 기록만 중복 여부를 검토할게요. 다른 판은 따로 두겠습니다."
			t.choices=["두 건 중복 검토 · 다른 판 유지","세 건을 한 판으로 통합","선택한 두 건 모두 삭제"]
			var ids := ["M-14","M-27","M-32"]
			if not sample: Collection.shuffle(ids,rng)
			var code := "P-%03d" % rng.randi_range(100,599)
			var imprint := "항만기록회" if id=="C-12" else "솔빛출판"
			_ledger(t,"records","서지 목록","record_id title edition isbn","서지번호 도서명 판표시 식별번호",
				[[ids[0],book.title,"초판",code],[ids[1],book.title,"초판",code],[ids[2],book.title,"개정판",code+"R"],
				["M-41",other.title,"초판","P-711"]],2,rng)
			_ledger(t,"editions","발행 정보","record_id year publisher format copies","서지번호 발행년 발행처 형태 소장수",
				[[ids[0],book.year,imprint,"인쇄본",book.total],[ids[1],book.year,imprint,"인쇄본",0],
				[ids[2],2010 if sample else book.year+2,imprint,"부록 포함",0],["M-41",other.year,"나무책방","인쇄본",other.total]],2,rng)
		"buy":
			t.role="사서 · 수서"
			t.subject="몇 권을 더 살까요?"
			t.question="『%s』 구입 신청을\n올리려고 해요. 입고 예정분까지 고려해\n몇 권을 더 살지 알려 주세요." % book.title
			t.hint="예약과 소장, 발주 기록을 대조해\n추가 구입 수량을 제안하세요."
			t.rule="대출용 1권당 대기 2명까지 배정합니다. 대출 중인 책도 포함하고, 주문에서 취소분을 뺀 수량만 입고 예정으로 셉니다."
			t.thanks="입고 예정분까지 반영했군요. 이 수량으로 구입 계획을 검토할게요."
			var count := 7 if sample else rng.randi_range(3,14)
			var ordered := 2 if sample else rng.randi_range(1,4)
			var cancel := 1 if sample else rng.randi_range(0,ordered)
			var code := "BK-%03d" % rng.randi_range(100,850)
			var list := [[code,book.title,count,2,book.total,book.total-book.stock,ordered,cancel],
				["BK-920",other.title,9,3,other.total,other.total-other.stock,3,1]]
			for extra in ["C-11","H-22","N-12"]:
				if extra==id: continue
				var volume := books.book(extra)
				var first := list.size()==2
				list.append(["BK-921" if first else "BK-922",volume.title,4 if first else 8,int(first),volume.total,volume.total-volume.stock,2 if first else 1,2 if first else 0])
				if list.size()==4: break
			var holds := []
			var stock := []
			var orders := []
			for row in list:
				holds.append(row.slice(0,4))
				stock.append([row[0],row[1],row[4],row[5]])
				orders.append([row[0],row[1],row[6],row[7]])
			_ledger(t,"holds","예약 현황","book_id title waiting cancelled","판본번호 도서명 대기 취소",holds,1,rng)
			_ledger(t,"stock","소장 현황","book_id title total loaned","판본번호 도서명 대출용전체 대출중",stock,1,rng)
			_ledger(t,"orders","발주 내역","book_id title ordered cancelled","판본번호 도서명 주문 취소",orders,1,rng)
	if not t.choices.is_empty():
		var correct: String=t.choices.front()
		Collection.shuffle(t.choices,rng)
		t.answer=t.choices.find(correct)
	return t

static func describe(t: Dictionary, source: String) -> String:
	var a := row(t,source)
	var key := source.get_slice("/",0)
	if t.staff in Reports.KINDS: return Reports.describe(key,a)
	match key:
		"copies": return "%s  ·  %s  ·  %s" % [a[0],a[3],a[4]]
		"scans": return "%s  ·  %s  ·  %s" % [a[0],a[1].substr(5),a[2] if a[2]!=null else "미상"]
		"records": return "%s  ·  %s  ·  %s" % [a[0],a[2],a[3]]
		"editions": return "%s  ·  %s  ·  %s  ·  %s" % [a[0],a[1],a[2],a[3]]
	return "%s  ·  %s %d  ·  %s %d" % [a[0],t.ledgers[key].labels[2],a[2],t.ledgers[key].labels[3],a[3]]

static func pin(t: Dictionary, d: Dictionary, source: String, query := "") -> void:
	if row(t,source).is_empty(): return
	if not d.pins.erase(source):
		var key := source.get_slice("/",0)
		var existing := selected(d,key)
		var limit: int=t.ledgers[key].need
		if limit>0 and existing.size()>=limit: d.pins.erase(existing.front())
		d.pins[source]=query
	if t.staff in Reports.KINDS: Reports.pin_changed(t,d,source)

static func setup(t: Dictionary,d: Dictionary,saved: Dictionary) -> void:
	d.pins={}
	d.ledger=t.list.find(saved.get("table",""))
	if d.ledger<0: d.ledger=0
	d.table=t.list[d.ledger]
	d.action=-1
	var count: int=10 if t.staff=="buy" else 2 if t.staff=="monthly" else t.choices.size()
	if saved.get("action") is int and saved.action in range(count): d.action=saved.action
	d.sql_mode="sql" in d.skills and saved.get("sql_mode")==true
	d.query=str(saved.get("query","")).left(MAX_QUERY)
	if saved.get("pins") is Dictionary:
		for src in saved.pins:
			if src is String: pin(t,d,src,str(saved.pins[src]).left(MAX_QUERY))
	if t.staff in Reports.KINDS: Reports.setup(t,d,saved)

static func ready(t: Dictionary,d: Dictionary) -> bool:
	if t.staff in Reports.KINDS: return Reports.pending_step(t,d)==""
	return d.action>=0 and t.list.all(func(key):return selected(d,key).size()==t.ledgers[key].need)

static func recommendation(t: Dictionary,d: Dictionary) -> String:
	if d.action<0: return "판단을 선택해 주세요"
	if t.staff in Reports.KINDS: return Reports.recommendation(t,d)
	if t.staff=="buy": return "추가 구입  %d권" % d.action if d.action else "추가 구입 보류  ·  0권"
	var text: String=t.choices[d.action]
	if t.staff=="merge" and selected(d,"records").size()==2:
		var ids := selected(d,"records").map(func(src): return row(t,src)[0])
		for a in t.ledgers.records.rows:
			if a[1]==t.title and a[0] not in ids: return text+"   /   나머지 "+a[0]
	return text

# Recompute from the same data the player can inspect. Never award points
# for query text, the order of a pair, or merely seeing an unfiltered result.
static func solution(t: Dictionary) -> Dictionary:
	if t.staff in Reports.KINDS: return Reports.solution(t)
	var wanted := []
	var action: int=t.get("answer",0)
	var tables: Dictionary=t.ledgers
	match t.staff:
		"trace":
			var barcode := ""
			for a in tables.copies.rows:
				if a[2]==t.title and a[3]=="대출 가능":
					wanted.append(ref("copies",tables.copies.rows.find(a)))
					barcode=a[0]
			var latest := ""
			var index := -1
			for a in tables.scans.rows:
				if a[0]==barcode and a[1]>latest:
					latest=a[1]
					index=tables.scans.rows.find(a)
			wanted.append(ref("scans",index))
		"merge":
			var ids := []
			for a in tables.records.rows:
				if a[1]==t.title and a[2]=="초판":
					ids.append(a[0])
					wanted.append(ref("records",tables.records.rows.find(a)))
			for a in tables.editions.rows:
				if a[0] in ids: wanted.append(ref("editions",tables.editions.rows.find(a)))
		"buy":
			var values := {}
			for key in t.list:
				for a in tables[key].rows:
					if a[1]==t.title:
						values[key]=a
						wanted.append(ref(key,tables[key].rows.find(a)))
			action=maxi(0,ceili(values.holds[2]/2.0)-values.stock[2]-values.orders[2]+values.orders[3])
	return {"pins":wanted,"action":action}

static func evaluate(t: Dictionary,d: Dictionary) -> Dictionary:
	if t.staff in Reports.KINDS: return Reports.evaluate(t,d)
	var answer := solution(t)
	var score := 0
	var matched := 0
	var pair_details := 0
	for i in answer.pins.size():
		if d.pins.has(answer.pins[i]):
			matched+=1
			if t.staff!="merge": score+=[40,35][i] if t.staff=="trace" else [40,20,15][i]
			elif i<2: score+=20
			else: pair_details+=1
	var evidence: bool=matched==answer.pins.size()
	score+=roundi(35*pair_details/2.0)
	if evidence and d.action==answer.action: score+=25
	var feedback: String=t.thanks
	if score!=100:
		match t.staff:
			"trace": feedback="스캔 이후에도 책은 움직일 수 있어요. 확인할 방법을 제안해 주세요." if evidence else "대출 가능한 사본의 바코드가 맞나요? 같은 번호의 스캔 시각도 비교해 주세요."
			"merge": feedback="다른 판에 추가된 부록은 어떻게 보존하죠?" if evidence else "서지 두 건과 같은 번호의 발행 정보를 붙여 주세요. 판 표시와 형태도 확인해 주세요."
			"buy": feedback="대기 인원을 둘씩 묶고, 대출용 전체와 취소되지 않은 주문만큼 빼 주세요." if evidence else "같은 판본의 예약, 소장, 발주 기록이 모두 필요해요. 판본번호를 확인해 주세요."
	return {"score":score,"verified":matched>0,"reply":feedback}
