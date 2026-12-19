extends RefCounted

const Texts := preload("res://excerpts.gd")
const Catalog := preload("res://catalog.gd")
const ROLES := [["g14","b12"], ["b24","s31"]]

# The pilot model misses one of the two requested details. The affected
# slot belongs to the request, not the excerpt, so browsing cannot reroll it.
static func choices(d: Dictionary, page: String, slot: int) -> Array[int]:
	var pool: Array[int] = [1,2,3]
	if d.revised: pool.append(0)
	elif slot!=d.seed_value%2: pool[2]=0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d.seed_value,page,slot,d.revised])
	for i in range(pool.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var temp := pool[i]
		pool[i] = pool[j]
		pool[j] = temp
	return pool

static func setup(task: Dictionary, d: Dictionary, raw: Dictionary) -> void:
	d.seed_value = raw.seed_value if raw.get("seed_value") is int and raw.seed_value>=0 else randi()
	d.revised = raw.get("revised")==true
	d.questioned = raw.get("questioned")==true
	d.spoiled = raw.get("spoiled")==true
	d.unfolded = raw.get("unfolded")==true
	d.page = raw.page if raw.get("page") in task.pages else task.pages[0]
	d.slot = 1 if raw.get("slot")==1 else 0
	d.sources = ["",""]
	d.picks = [-1,-1]
	d.checked = []
	if raw.get("checked") is Array:
		for code in raw.checked:
			if code is String and code not in d.checked and not Texts.pages_for(task,code).is_empty():
				d.checked.append(code)
	if raw.get("sources") is Array and raw.get("picks") is Array:
		for i in mini(2,mini(raw.sources.size(),raw.picks.size())):
			var src = raw.sources[i]
			var pick = raw.picks[i]
			if src not in task.pages or (Texts.ending(src) and not d.unfolded): continue
			if pick is int and pick in choices(d,src,i):
				d.sources[i]=src
				d.picks[i]=pick

static func count(d: Dictionary) -> int:
	return int(d.picks[0]>=0)+int(d.picks[1]>=0)

static func pick(d: Dictionary, id: int) -> void:
	if id not in choices(d,d.page,d.slot) or (Texts.ending(d.page) and not d.unfolded): return
	d.sources[d.slot]=d.page
	d.picks[d.slot]=id
	if d.picks[1-d.slot]<0: d.slot=1-d.slot

static func sentence(task: Dictionary, d: Dictionary, i: int) -> String:
	return Texts.sentence(task,d.sources[i],d.picks[i])

static func draft(task: Dictionary, d: Dictionary, i: int) -> String:
	var s := sentence(task,d,i)
	if s=="": return ""
	var code := Texts.shelf(d.sources[i])
	var title: String = task.titles[code] if task.has("titles") else Catalog.book(code).title
	if task.kind==2 and (i==0 or d.picks[0]<0):
		return "『%s』 같아요. %s" % [title,s]
	if task.kind==4:
		var particle := "를" if (title.unicode_at(title.length()-1)-0xac00)%28==0 else "을"
		var prefix: String = "" if task.has("roles") else ("낮에는 " if i==0 else "밤에는 ")
		s = "%s『%s』%s 추천해요. %s" % [prefix,title,particle,s]
		if code in d.checked:
			match _loan(task,code):
				"대출 가능": s+=" 오늘 빌릴 수 있어요."
				"관내 열람": s+=" 관내에서만 볼 수 있어요."
				_: s+=" 지금은 대출 중이에요."
	return s

# Checking the record changes only this request's available wording. Never
# replace a selection, grant points or change the underlying book.
static func consult(d: Dictionary) -> bool:
	if count(d)!=2 or d.revised: return false
	d.revised=true
	return true

static func issue(task: Dictionary, d: Dictionary) -> String:
	if count(d)<2: return "한 문장이 비어 있습니다. 작성한 부분만 보낼 수 있어요."
	if task.kind==2 and Texts.shelf(d.sources[0])!=Texts.shelf(d.sources[1]):
		return "두 장면의 출처가 서로 다른 책입니다."
	if task.kind==4:
		if Texts.shelf(d.sources[0])==Texts.shelf(d.sources[1]): return "같은 책을 두 번 골랐습니다."
		for src in d.sources:
			if Texts.shelf(src) not in d.checked: return "아직 대출 기록을 확인하지 않은 책이 있습니다."
	return "후보에 원문과 다른 내용이 섞일 수 있습니다. 발송 전에 확인하세요."

static func _loan(task: Dictionary, code: String) -> String:
	return task.loans[code] if task.has("loans") else Catalog.status(code)

static func evaluate(task: Dictionary, d: Dictionary) -> Dictionary:
	var src: Array = d.sources
	var ids: Array = d.picks
	var ending := src.any(Texts.ending)
	var points := [0,0]
	var extra := 0
	var detail := ""
	var feedback := ""
	var retry := 0
	var hallucinations := PackedStringArray()
	for i in 2:
		if ids[i]>=2: hallucinations.append(task.slots[i])
	match task.kind:
		2:
			var title_ok: bool = Texts.shelf(src[0] if ids[0]>=0 else src[1])==task.get("target","A-12")
			var answer: Array = task.get("answer",["a6","a18"])
			extra = 40 if title_ok else 0
			detail = "도서 식별  %d / 40" % extra
			for i in 2:
				if title_ok and src[i]==answer[i] and ids[i]==0: points[i]=30
			if task.has("answer"):
				retry=int(points[0]>0)
				feedback="두 장면이 함께 나온 책인지 다시 찾아봐 주실래요?"
				if title_ok: feedback="책은 맞는 것 같아요. %s에 해당하는 장면을 다시 확인해 주세요." % ("첫 번째 단서" if retry==0 else "두 번째 단서")
			elif not title_ok: feedback="그 책은 아닌 것 같아요. 유리병과 편지가 함께 나오는 이야기였어요."
			elif points[0]==0: feedback="아이가 저녁마다 창가에 뭘 두었는지 다시 봐 주시겠어요?"
			else:
				retry=1
				feedback="창가 장면은 기억나요. 친구에게 뭘 보낸 건지 다시 확인해 주세요."
				if src[1]=="a18" and ids[1]==2:
					feedback="이사 간 친구가 보냈다고요? 누가 누구에게 보냈는지 다시 봐 주세요."
		3:
			var core := []
			var answer: Array=task.get("answer",["y8","y42"])
			for i in 2:
				if src[i] in answer and ids[i]==0 and src[i] not in core:
					points[i]=30
					core.append(src[i])
			var focused := int(not core.is_empty() and answer[0] in src and answer[1] in src)*20
			var safe := int(not core.is_empty() and not ending)*20
			extra=focused+safe
			detail = "두 문장 요약  %d / 20     결말 보호  %d / 20" % [focused,safe]
			if ending: feedback="아직 읽기 전이라 결말은 알고 싶지 않았어요. 초반 이야기만 다시 부탁해요."
			elif task.has("answer"):
				feedback="그 부분이 맞나요? ‘%s’에 대한 내용을 다시 확인해 주세요." % task.slots[0 if not answer[0] in core else 1]
			elif "y8" not in core: feedback="해린이 배에 탄 이유부터 확인해 줄 수 있나요?"
			elif "y42" in src and ids[src.find("y42")]==3:
				feedback="배를 놓칠 뻔했다고요? 1분이 남은 게 무엇인지 다시 확인해 주세요."
			else: feedback="목적은 알겠어요. 녹음을 할 때 어떤 문제가 있었나요?"
			if points[0]==30: retry=1
		4:
			var loans := 0
			var roles: Array=task.get("roles",ROLES)
			for i in 2:
				var code := Texts.shelf(src[i])
				if src[i] not in roles[i] or (i==1 and Texts.shelf(src[0])==code): continue
				points[i]=20
				if ids[i]==0: points[i]+=15
				if code in d.checked and _loan(task,code)=="대출 가능":
					points[i]+=15
					loans+=1
			detail="역할 20점  ·  활용 15점  ·  대출 15점씩     대출 안내 %d / 2권" % loans
			if points[0]==50: retry=1
			if count(d)==2 and Texts.shelf(src[0])==Texts.shelf(src[1]):
				feedback="서로 다른 두 권을 빌리고 싶어요. 다른 책도 한 권 골라 주시겠어요?"
				retry=1
			elif task.has("roles"):
				if points[retry]==0: feedback="‘%s’에 맞는 다른 책을 찾아 주실래요?" % task.slots[retry]
				elif ids[retry]!=0: feedback="그 활용법이 책에 나오는지 다시 확인해 주세요."
				elif Texts.shelf(src[retry]) not in d.checked: feedback="오늘 두 권 다 빌릴 수 있는지도 알려 주세요."
				else: feedback="지금 빌릴 수 있는 책으로 골라 주세요."
			elif points[retry]==0:
				feedback="낮에는 아이가 별에 흥미를 붙일 놀이책이 좋겠어요." if retry==0 else "밤에 실제로 하늘에서 별을 찾을 때 쓸 만한 책이 있을까요?"
			elif ids[retry]==0 and Texts.shelf(src[retry]) not in d.checked:
				feedback="좋은데요! 그 책을 오늘 빌릴 수 있는지도 알려 주세요."
			else:
				feedback="책에서 아이와 할 수 있는 놀이를 다시 확인해 주세요." if retry==0 else "실제로 별을 찾는 방법이 그 책에 나오나요? 다시 봐 주세요."
	var score: int = points[0]+points[1]+extra
	var limit := 50 if task.kind==4 else 30
	# One fully supported scene, core event or recommendation. A title,
	# a spoiled summary or two half-checked books alone do not qualify.
	var verified: bool = limit in points and (task.kind!=3 or not ending)
	var result := {"score":score,"verified":verified,"reply":task.thanks if score==100 else feedback,
		"points":points,"maximum":limit,"detail":detail,"retry":retry,
		"hallucinations":hallucinations}
	return result
