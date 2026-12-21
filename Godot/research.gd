extends RefCounted

# Campaign state lives beside the award ledger. Each task gets a frozen copy
# of its capabilities, never a reference to the changing list of purchases.
const TREE := ["index","expand","nli","verify","rag","decode"]
const PROFILE := ["top","beam"]
const SQL := ["sql","sort","complete","join","group","complex"]
const COST := {"index":20,"expand":40,"nli":20,"verify":40,"rag":20,"decode":40,
	"sql":20,"sort":20,"complete":20,"join":40,"group":40,"complex":40}
const PARENT := {"expand":"index","verify":"nli","decode":"rag","sort":"sql","complete":"sql","join":"sql","group":"sql"}
const NAMES := {
	"sql":"기초 SQL","sort":"조건 검색과 정렬","complete":"코드 자동 완성","join":"스키마 연결","group":"집계 연산","complex":"복합 질의",
	"index":"역색인 검색", "expand":"질의 확장", "nli":"자연어 추론", "verify":"사실 검증",
	"rag":"검색 증강 생성", "decode":"어휘 제약 디코딩", "top":"Top-k 검색", "beam":"빔 탐색",
	"slots":"슬롯 채우기", "extract":"근거 문장 추출"
}
# Day zero is the unrestricted rotation used by pre-0.15 saves.
var day := 0
var recommended := false
var sql_practiced := false
var owned := []
# Bookmarks and unpaid reservations are separate from the deployed skills.
var interests := []
var interest_book := ""
var plan := []
var newly_open := []
var profile := ""
var offered := false
var guaranteed := false
var used := false
var low := []
var invented := []
var delays := []
var unlocked := []
const ExternalEvents := preload("res://external_events.gd")
var events := ExternalEvents.new()
var reason := ""
var authorized := false
var staff_ids := []
var verified_reports := []
var template := ""
var recent_query := ""

func sql_open() -> bool:
	return verified_reports.size()>=2

func sql_visible() -> bool:
	return sql_open() or (day>0 and authorized)

func open_day(stage: int) -> void:
	day=stage
	if day==2 and "index" in owned: newly_open.append("expand")

# Calendar and experience gates are independent of price and prerequisites.
# A reservation is not a deployed skill, even if its cost is fully covered.
func gate(key: String) -> String:
	if day==0: return ""
	if key=="expand" and day<2: return "2일차 밤부터 연구 가능"
	if (key in ["nli","rag"] or key in PROFILE) and not offered:
		return "3일차 밤부터 연구 가능" if day<3 else "첫 도서 열람 종료 후 개방"
	if key in ["verify","decode"] and not recommended:
		return "4일차 밤부터 연구 가능" if day<4 else "첫 도서 추천 종료 후 개방"
	if key=="sql" and not sql_open(): return "사서 의뢰 2건에 근거 제출 필요"
	if key in SQL and key!="sql" and not sql_practiced: return "기초 SQL 적용 후 사서 의뢰 1건 종료 필요"
	return ""

func record_report(id: String, verified: bool) -> void:
	if id in staff_ids: return
	staff_ids.append(id)
	if day>0 and "sql" in owned and not sql_practiced:
		sql_practiced=true
		newly_open.append_array(SQL.filter(func(k): return k!="sql" and missing(k).is_empty()))
	if verified and not sql_open():
		verified_reports.append(id)
		if sql_open():
			events.post("sql")
			newly_open.append("sql")

static func prerequisites(key: String) -> Array:
	if key=="complex": return ["join","group"]
	return [PARENT[key]] if key in PARENT else []

func missing(key: String, reserved := []) -> Array:
	return prerequisites(key).filter(func(k): return k not in owned and k not in reserved)

func available(key: String, funds: int, reserved := []) -> bool:
	if key in reserved or gate(key)!="": return false
	if key in PROFILE: return offered and profile=="" and not reserved.any(func(k): return k in PROFILE)
	return (key in TREE or (key in SQL and sql_open())) and key not in owned and missing(key,reserved).is_empty() and funds>=COST[key]

func bookmarkable(key: String) -> bool:
	if key in PROFILE: return profile=="" and (offered or day>0)
	if day>0 and key in SQL and not sql_visible(): return false
	return key in COST and key not in owned

func bookmark(key: String, book := "") -> void:
	if key in interests:
		interests.erase(key)
		if key=="index": interest_book=""
	elif bookmarkable(key):
		interests.append(key)
		if key=="index": interest_book=book

func spent() -> int:
	var total := 0
	for key in owned: total+=COST[key]
	return total

func reserved_cost() -> int:
	var total := 0
	for key in plan: total+=COST.get(key,0)
	return total

func reserve(key: String, balance: int) -> bool:
	if not available(key,balance-reserved_cost(),plan): return false
	plan.append(key)
	return true

# Reservations are always in dependency order. Removing a parent also
# removes descendants, including the two-parent complex SQL node.
func cancellation(key: String) -> Array:
	var remove := []
	for item in plan:
		if item==key or prerequisites(item).any(func(k): return k in remove):
			remove.append(item)
	return remove

func cancel(key: String) -> void:
	for item in cancellation(key): plan.erase(item)

func deploy_plan(balance: int) -> void:
	for key in plan:
		if purchase(key,balance):
			balance-=COST.get(key,0)
			interests.erase(key)
			newly_open.append_array((TREE+SQL).filter(func(k): return key in prerequisites(k) and missing(k).is_empty() and gate(k)==""))
	plan.clear()
	interests=interests.filter(bookmarkable)
	if "index" not in interests: interest_book=""
	newly_open=newly_open.filter(bookmarkable)

func purchase(key: String, funds: int) -> bool:
	if not available(key,funds): return false
	if key in PROFILE:
		profile=key
	else:
		owned.append(key)
		if key=="rag": guaranteed=true
	return true

func chance() -> int:
	return (60 if "decode" in owned else 30 if "rag" in owned else 0)+(15 if profile=="beam" else 0)

func start(task: Dictionary, d: Dictionary, roll := 0) -> void:
	d.skills=owned+unlocked
	if profile!="": d.skills.append(profile)
	d.visited=[]
	if task.has("kind"):
		d.fill=guaranteed or (roll if roll>0 else randi_range(1,100))<=chance()
		guaranteed=false

func can_extract(d: Dictionary) -> bool:
	return not d.revised and ("legacy" in d.skills or ("extract" in d.skills and not used))

func _deploy(key: String) -> void:
	if key in unlocked: return
	unlocked.append(key)
	events.post(key)

# Called exactly once, with the final note, even on timeout. Count distinct
# questions, not attempts. A late correction does not erase an earlier issue.
func settle(id: String, d: Dictionary, timeout: bool, closed: int, kind := 1) -> void:
	if d.get("low",false) and not id in low: low.append(id)
	if d.get("invented",false) and not id in invented: invented.append(id)
	if timeout and not id in delays: delays.append(id)
	if day>0 and kind==4 and not recommended:
		recommended=true
		newly_open.append_array(["verify","decode"].filter(func(k): return missing(k).is_empty()))
	if not offered and (closed>=2 if day==0 else kind>=2):
		offered=true
		if day>0: newly_open.append_array(["nli","rag"])
		newly_open.append_array(PROFILE)
		events.post("offer")
	if closed<3: return
	if "slots" not in unlocked and (low.size()>=2 or delays.size()>=2):
		reason="both" if low.size()>=2 and delays.size()>=2 else "lookup" if low.size()>=2 else "delay"
		_deploy("slots")
	if invented.size()>=2: _deploy("extract")

func store(cfg: ConfigFile) -> void:
	events.store(cfg)
	for key in ["owned","interests","interest_book","plan","newly_open","profile","guaranteed","used","low","invented","delays","unlocked","reason","authorized","staff_ids","verified_reports","sql_practiced","recent_query","template"]:
		var v = get(key)
		cfg.set_value("research",key,v.duplicate() if v is Array else v)

static func _list(cfg: ConfigFile, key: String, valid: Array) -> Array:
	var raw = cfg.get_value("research",key,[])
	var values := []
	if raw is Array:
		for v in raw:
			if v in valid and v not in values: values.append(v)
	return values

func restore(cfg: ConfigFile, earned: int, closed: Array, tasks := []) -> void:
	# The opening requires each milestone before closing its day, so no
	# extra completion flags are needed for past readings or recommendations.
	offered=closed.size()>=2 if day==0 else day>3 or (day==3 and tasks.any(func(t): return t.get("kind")==2 and t.id in closed))
	recommended=day>4 or (day==4 and tasks.any(func(t): return t.get("kind")==4 and t.id in closed))
	staff_ids=_list(cfg,"staff_ids",closed)
	verified_reports=_list(cfg,"verified_reports",staff_ids)
	sql_practiced=day>=7 and staff_ids.size()>=3 and cfg.get_value("research","sql_practiced",false)==true
	authorized=cfg.get_value("research","authorized",false)==true or not staff_ids.is_empty()
	for key in _list(cfg,"owned",TREE+SQL):
		purchase(key,earned-spent())
	if "complete" in owned: recent_query=str(cfg.get_value("research","recent_query","")).left(1800)
	if "complex" in owned: template=str(cfg.get_value("research","template","")).left(1800)
	guaranteed="rag" in owned and cfg.get_value("research","guaranteed",false)==true
	var chosen = cfg.get_value("research","profile","")
	if offered and chosen in PROFILE: profile=chosen
	interests=_list(cfg,"interests",TREE+SQL+PROFILE).filter(bookmarkable)
	if "index" in interests: interest_book=str(cfg.get_value("research","interest_book",""))
	newly_open=_list(cfg,"newly_open",TREE+SQL+PROFILE).filter(bookmarkable)
	low=_list(cfg,"low",closed)
	invented=_list(cfg,"invented",closed)
	delays=_list(cfg,"delays",closed)
	unlocked=_list(cfg,"unlocked",["slots","extract"])
	used="extract" in unlocked and cfg.get_value("research","used",false)==true
	var known := unlocked.duplicate()
	if authorized: known.append("staff")
	if sql_open(): known.append("sql")
	events.restore(cfg,known,offered)
	var trigger = cfg.get_value("research","reason","")
	if trigger in ["both","delay","lookup"]: reason=trigger

func restore_note(data: Dictionary, clean: Dictionary, task: Dictionary, records: Dictionary, legacy: bool) -> void:
	clean.skills=[]
	if legacy:
		clean.skills=["legacy","index"]
	elif data.get("skills") is Array:
		var allowed := owned+unlocked
		if profile!="": allowed.append(profile)
		if "legacy" in data.skills: allowed.append_array(["legacy","index"])
		for key in data.skills:
			if key in allowed and key not in clean.skills: clean.skills.append(key)
	for key in ["low","invented"]:
		if data.get(key)==true: clean[key]=true
	clean.visited=[]
	if data.get("visited") is Array:
		for i in range(data.visited.size()-1,-1,-1):
			var id = data.visited[i]
			if id in records or id in task.get("pages",[]): visit(clean,id)
	if task.has("kind"): clean.fill=data.get("fill")==true

static func visit(d: Dictionary, id: String) -> void:
	if "top" not in d.skills or id=="": return
	d.visited.erase(id)
	d.visited.push_front(id)
