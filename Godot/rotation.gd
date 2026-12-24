extends RefCounted

const Catalog := preload("res://catalog.gd")
const Collection := preload("res://collection.gd")
const Anthology := preload("res://anthology.gd")
const Texts := preload("res://excerpts.gd")
const Patrons := preload("res://patrons.gd")
const Staff := preload("res://staff_cases.gd")
# Each alternate brief names two different pieces of evidence.
const BRIEFS := {
	"C-11.01":["아이가 서두른 이유와 종이배의 재료를","달린 이유","배의 재료",0,1],
	"C-11.02":["길을 어떻게 표시했고 어디서 막혔는지","길 안내","막힌 길",1,2],
	"C-11.03":["장부에서 나온 것과 읽지 못한 내용을","장부 속 물건","번진 기록",1,2],
	"C-13.02":["엽서를 모은 이유와 표식을 만드는 법을","여행 목적","표식 만들기",0,1],
	"A-12.01":["우체통에 단 것과 편지가 못 날던 이유를","우체통 장식","봉투의 문제",1,2],
	"Y-11.01":["지우와 윤서가 각각 남기려던 것을","지우의 기록","윤서의 기록",0,1],
	"Y-11.02":["자전거에 남은 단서와 조사가 막힌 이유를","안장의 단서","막힌 이유",1,2],
	"L-11.01":["수리공의 목적과 물소리를 만든 방법을","수리공의 뜻","물소리",0,1],
	"H-21.01":["톱니를 본뜬 방법과 고장 난 부분을","본뜨기","고장 원인",1,2],
	"H-22.02":["정원사의 약속과 개울에서 한 행동을","지킬 약속","개울의 행동",0,1],
	"R-21.03":["화가가 모은 것과 색에 생긴 변화를","모은 재료","색의 변화",1,2],
	"R-22.01":["소녀가 건넨 것과 연주가 멈춘 이유를","소녀의 선물","멈춘 이유",1,2],
	"C-11.04":["무엇을 찾던 중 어떤 단서를 발견했는지","찾던 곳","땅속 단서",0,1],
	"A-12.04":["저울에 놓인 것과 별을 못 산 이유를","저울 위 물건","거래의 조건",1,2],
	"Y-11.04":["전시를 여는 이유와 창문에 그린 것을","전시 목적","창의 그림",0,1],
	"L-11.04":["책갈피의 흔적과 조사가 막힌 이유를","책갈피","막힌 이유",1,2],
}
const Days := preload("res://operating_days.gd")
const Opening := preload("res://opening_week.gd")
var day := 0
var needs_guidance := true
var intro_floors := []
var special_loans := []
var size := Days.LEGACY_COUNT
var date := Days.FIRST
const QUEUE_LIMIT := 3

# Each role can have more than one valid book. Conditional titles are
# filtered against today's collection before a patron is assigned.
const PAIRS := [
	["주말에 강과 바다를 둘러보려고 해요.","산책 지도","자전거 여행","C-12.01 C-12.04","C-13.01"],
	["동네 장터에 빵집을 열고 싶어요.","발효 빵 만들기","가게 장부 쓰기","N-11.02","H-23.01"],
	["아이랑 콩이 자라는 걸 볼 거예요.","씨앗 싹틔우기","키를 그려 보기","N-13.01","A-13.02"],
	["비 오는 날의 환경 수업을 준비해요.","빗물 모으기","강둑 변화 기록","N-13.02","P-11.01"],
	["집 안의 채광을 조사하려고 해요.","창과 햇빛","고정 촬영","P-12.01","R-23.01 R-23.04"],
	["아이들 공연에서 빛과 바다를 표현해요.","그림자 놀이","파도 연기","A-11.01","L-13.02"],
	["아이와 갯벌에서 흔적을 찾아볼래요.","새 발자국","조개 구별","A-13.01","S-20.01"],
	["과학 시간에 모형 실험을 찍어 봐요.","종이 다리","촬영 방법","Y-12.01","Y-12.02 R-23.01"],
	["동네 소리를 모아 작품을 만들 거예요.","주민 인터뷰","소리로 시 쓰기","Y-13.01","L-12.01"],
	["하늘 관찰 일기를 쓰고 싶어요.","새의 부리","구름 그리기","S-20.02","S-22.01"],
	["바다 풍경과 소리로 발표를 준비해요.","물감으로 명암","둘이서 합창","R-21.01 R-21.04","R-22.02"],
	["낮과 밤에 하늘을 그리려 해요.","구름 모양","달의 모양","S-22.01","S-21.01 A-13.04"],
	["청소년 영화 모임을 준비하고 있어요.","극장 배경 소설","휴대폰 촬영","Y-11.01","R-23.01"],
	["소풍 때 먹고 노는 활동을 찾고 있어요.","채소 요리","그림자 놀이","N-11.01","A-11.01"],
	["학교 동아리에서 관찰 영상을 찍어요.","곤충 관찰","고정 촬영","S-20.04","R-23.04 R-23.01"],
	["집에서 작은 공방을 열려고 해요.","잼 만들기","가게 장부 쓰기","N-11.04","H-23.01"],
	["베란다에 식물을 놓고 싶어요.","고사리 키우기","채광 조사","N-13.04","P-12.01"],
	["동생과 장난감 영상을 만들어 볼래요.","바퀴 실험","한 장씩 촬영","Y-12.04","Y-12.02"],
]
var rng := RandomNumberGenerator.new()
var books: Collection
var used := {}
var previous := []
var last_first := []
var recent_shelves := []
var recent_rooms := []
var first := false

func _init(stage := 0) -> void:
	day=stage

static func _type(tier: int) -> int:
	return maxi(1,tier-1)

static func valid(tiers: Array, minimum_types := 4) -> bool:
	var cap := 0
	var types := {}
	var last := 0
	var chain := 0
	for tier in tiers:
		if not tier is int or tier<1 or tier>5: return false
		var kind := _type(tier)
		chain=chain+1 if last==kind else 1
		if chain>2: return false
		last=kind
		types[kind]=true
		# Schedule weights are independent of the current payout scale.
		cap+=20+3*(tier-1)
	return tiers.size() in Days.LOADS and types.size()>=minimum_types and cap*6>=141*tiers.size() and cap*6<=165*tiers.size()

func _draw_order(prior: Array) -> Array:
	# Whole-sequence rejection preserves relative weights within the valid set.
	while true:
		var order := []
		var kinds := []
		for i in size:
			var roll := rng.randi_range(1,100)
			var tier := 1 if roll<=20 else 2 if roll<=40 else 3 if roll<=65 else 4 if roll<=85 else 5
			order.append(tier)
			kinds.append(_type(tier))
		if kinds!=prior and valid(order): return order
	return []

func _draw_arrivals() -> Array:
	var counts := [1]
	var held := 1
	var left := size-1
	for i in size-1:
		held-=1
		var roll := rng.randi_range(1,100)
		var amount := (1 if roll<=60 else 2 if roll<=90 else 3) if held==0 else (0 if roll<=50 else 1 if roll<=90 else 2)
		if day==1 and i==0: amount=1
		amount=mini(amount,mini(QUEUE_LIMIT-held,left))
		left-=amount
		held+=amount
		counts.append(amount)
	return counts

func build(collection: Collection, old: Array, issued: int, seed_value: int, old_shelves: Dictionary, count := 6) -> Dictionary:
	size=count
	rng.seed=seed_value
	books=collection
	books.populate(rng,old_shelves)
	return _assign(old,issued)

func refill(collection: Collection, old: Array, offset: int, legacy: bool, preferred: Array, count: int, today: String) -> Dictionary:
	size=count
	date=today
	rng.randomize()
	books=collection
	# A fixed-order legacy save only contains the original 27 books.
	if legacy: books.populate(rng,{})
	books.open_day(today,rng)
	return _assign(old,old.size(),offset,preferred)

func _assign(old: Array, issued: int, offset := 0, preferred := []) -> Dictionary:
	var prior := []
	for i in old.size():
		var t: Dictionary=old[i]
		prior.append(_type(t.difficulty))
		if i<issued:
			previous.append(t.get("signature",""))
			if i==0: last_first=t.get("targets",[t.get("target","")])
	if day==1:
		intro_floors=[0,1,2]
		Collection.shuffle(intro_floors,rng)
		intro_floors=[0,0]+intro_floors
	if day==2:
		recent_rooms.append(old.back().target.left(1))
		special_loans=["대출 중","관내 열람"]
		Collection.shuffle(special_loans,rng)
	var order := []
	var staff_index := -1
	var kind := ""
	if day in range(1,Opening.LAST+1):
		order=Opening.draw(day,size,rng)
		for i in size:
			if order[i] is String:
				staff_index=i
				kind=order[i]
	var staff_turn := {}
	if order.is_empty() or staff_index>=0:
		staff_turn=_staff_turn(old,offset,preferred,kind)
		kind=staff_turn.kind
	# In ordinary play use a spare slot without displacing any patron type.
	if order.is_empty():
		var tier_needed := Staff.difficulty(kind)
		var slots := []
		while slots.is_empty():
			order=_draw_order(prior)
			var types := order.map(_type)
			if size>=7 and types.count(1)-int(tier_needed==2)<2: continue
			if types.count(_type(tier_needed))<=1: continue
			for i in range(1,size):
				if order[i]==tier_needed: slots.append(i)
		staff_index=slots[rng.randi()%slots.size()]
	# Revisit yesterday's shelf from the circulation desk. Reserve that copy
	# before assigning today's patrons so they cannot take the same title.
	var target := ""
	if day==5:
		for t in old:
			if not t.has("kind") and Staff.eligible(kind,books.book(t.target)):
				target=t.target
				used[target]=true
				break
	var tasks := []
	tasks.resize(size)
	# Allocate scarce paired sources before single works, then use the
	# remaining holdings for lookups. Reserve the opening question first.
	var indices := range(size) if day in [1,2] else [0]
	if day not in [1,2]:
		for tier in [5,4,3,2,1]:
			for i in range(1,size):
				if i!=staff_index and order[i]==tier: indices.append(i)
	for i in indices:
		if i==staff_index: continue
		first=i==0
		var tier: int=order[i]
		var t: Dictionary
		match tier:
			1,2: t=_lookup(tier)
			3,4: t=_story(tier)
			5: t=_pair()
		if t.has("pages"):
			t.titles={}
			for page in t.pages:
				var code := Texts.shelf(page)
				t.titles[code]=books.book(code).title
		t.id="Q-%03d" % (offset+i+1)
		t.difficulty=tier
		t.patron=rng.randi_range(Patrons.HURRIED,Patrons.PATIENT)
		tasks[i]=t
		for id in t.targets:
			used[id]=true
			recent_shelves.append(Catalog.stack(id))
			recent_rooms.append(id.left(1))
	if staff_index<0: return {"tasks":tasks,"arrivals":_draw_arrivals()}
	if target=="" and kind in Staff.BOOK_CASES:
		var options := []
		for id in books.records:
			if not used.has(id) and Staff.eligible(kind,books.book(id)): options.append(id)
		target=Staff.EXAMPLES[kind] if offset==0 and Staff.EXAMPLES[kind] in options else _pick(options)
	var staff := Staff.build(kind,target,books,0 if offset==0 and kind in Staff.BOOK_CASES else rng.randi(),date)
	staff.id="Q-%03d" % (offset+staff_index+1)
	staff.next_staff=staff_turn.bag
	staff.previous_staff=staff_turn.last
	tasks[staff_index]=staff
	return {"tasks":tasks,"arrivals":_draw_arrivals()}

# Maintain the same six-case bag across refills, saves and the first week.
func _staff_turn(old: Array, offset: int, preferred: Array, kind: String) -> Dictionary:
	var bag := []
	var last := ""
	var prior_staff := ""
	for task in old:
		if task.has("staff"):
			last=task.staff
			if offset>0:
				prior_staff=task.get("previous_staff","")
				bag=task.next_staff.duplicate()
				# 0.12 bags contain book cases only. Keep the current six jobs intact.
				if not task.has("previous_staff"):
					bag.append_array(Staff.Reports.KINDS)
					Collection.shuffle(bag,rng)
	if bag.is_empty():
		bag=Staff.KINDS.duplicate()
		Collection.shuffle(bag,rng)
	var recent := [last,prior_staff]
	if day in range(7,11):
		kind=Opening.staff_case(day,size,bag,preferred)
	if kind=="":
		for requested in preferred:
			if requested not in recent:
				kind=requested
				break
	if kind=="":
		for i in range(bag.size()-1,-1,-1):
			if bag[i] not in recent:
				kind=bag[i]
				break
	if kind=="": kind=bag.back()
	bag.erase(kind)
	return {"kind":kind,"bag":bag,"last":last}

func _free(id: String) -> bool:
	return not used.has(id) and (not first or id not in last_first)

func _pick(ids: Array) -> String:
	var fresh := []
	var other := []
	for id in ids:
		if id.left(1) not in recent_rooms: fresh.append(id)
		elif Catalog.stack(id) not in recent_shelves: other.append(id)
	var options: Array=ids
	if rng.randf()<0.75:
		if not fresh.is_empty(): options=fresh
		elif not other.is_empty(): options=other
	return options[rng.randi_range(0,options.size()-1)]

# Patrons supply context while the model cannot infer the floor yet.
const CONTEXT := {
	"C":"이 지역에 대해 알아보고 있어요.",
	"N":"새로 들어온 생활책을 찾고 있어요.",
	"P":"잡지 한 권을 찾고 있어요.",
	"A":"어린아이와 같이 읽으려고 해요.",
	"Y":"십 대에게 선물하기 전에 읽어 보려고요.",
	"L":"문학 모임에서 함께 읽기로 했어요.",
	"S":"자연을 관찰할 때 참고하고 싶어요.",
	"H":"사람과 사회를 다룬 수업 자료예요.",
	"R":"예술 수업에 쓸 자료를 찾고 있어요."
}

func _lookup(tier: int) -> Dictionary:
	var status := "대출 가능" if tier==1 else ("관내 열람" if rng.randi()%2==0 else "대출 중")
	if day==2 and tier==2: status=special_loans.pop_back()
	var pool := []
	var preferred := []
	var position := used.size()
	for id in books.records:
		if not _free(id) or books.status(id)!=status or "lookup/"+id in previous: continue
		if day in [1,2] and not recent_rooms.is_empty() and id.left(1)==recent_rooms.back(): continue
		if day==1:
			if not Catalog.on_floor(id,intro_floors[position]): continue
			if position<2 and books.shelves[Catalog.stack(id)].find(id)<2: preferred.append(id)
		# Copies on permanent display keep their stock when tomorrow opens.
		if day==4 and first and not Collection.rotates_stock(id) and Staff.eligible("trace",books.book(id)):
			preferred.append(id)
		pool.append(id)
	var code := _pick(pool if preferred.is_empty() else preferred)
	if day==1 and position<2 and preferred.is_empty():
		# In a new collection the first six titles can all be on loan.
		# Keep guided examples on page one without changing any loan.
		var shelf: Array=books.shelves[Catalog.stack(code)]
		shelf.erase(code)
		shelf.push_front(code)
	var b := books.book(code)
	var q := "『%s』" % b.title
	var subject := "서가와 대출 가능 여부"
	var thanks := "지금 바로 빌리러 갈게요."
	var prompt := "어느 서가에 있나요?"
	var guided := needs_guidance and (position<2 if day==1 else first)
	var room := Catalog.room_label(code).get_slice(" ",1)
	var context: String="\n"+(room+"에서 봤던 책이에요." if guided else CONTEXT[code.left(1)]) if needs_guidance else ""
	match status:
		"대출 중":
			subject="서가와 반납 예정일"
			q+=context+"\n어느 서가에 있고, 빌려 갔다면 언제 돌아오나요?"
			thanks="%s에 다시 확인할게요." % b.due
		"관내 열람":
			subject="자료 위치와 관외 대출"
			q+=context+"\n어디에 있나요? 집에 가져가도 되나요?"
			thanks="도서관 안에서만 봐야겠군요."
		_:
			if guided:
				if first: q+="\n%s에서 어느 서가를 찾아야 하나요?\n오늘 빌릴 수 있을까요?" % room
				else: q+="\n%s에서 찾고 있어요.\n서가 위치와 대출 가능 여부를 알려 주세요." % room
			elif needs_guidance:
				q+=context+"\n오늘 빌릴 수 있나요? "+prompt
			elif rng.randi()%2==0 or code.begins_with("P-"):
				q+="\n오늘 빌릴 수 있나요? "+prompt
			else:
				q+="\n%s 작가의 책을 찾고 있어요.\n서가 위치와 대출 여부를 알려 주세요." % b.author
	return {"subject":subject,"signature":"lookup/"+code,"target":code,"targets":[code],
		"question":q,"thanks":thanks+"\n위치까지 알려 주셔서 고마워요.",
		"farewell":"찾는 책을 계속 설명하니 지치네요.\n직접 서가를 둘러볼게요.",
		"timeout_reply":"이제 그만 기다리고 안내 데스크에 물어볼게요."}

func _story(tier: int) -> Dictionary:
	var ids := []
	var family := "find/" if tier==3 else "summary/"
	for id in Anthology.STORIES:
		if books.records.has(id) and _free(id) and family+id not in previous: ids.append(id)
	var id := _pick(ids)
	var clues: Array=Anthology.STORIES[id]
	var t := {"signature":family+id,"kind":tier-1,"targets":[id],"target":id,
		"hint":"원문에서 두 대목을 골라 보세요.\n확인한 내용만 먼저 보낼 수 있어요."}
	if tier==3:
		t.subject="장면으로 제목 찾기"
		t.question="%s\n%s\n%s" % [clues[0],clues[1],["제목이 기억나지 않아요.","어떤 책이었을까요?","이 두 장면이 나온 책을 찾아주세요."][rng.randi()%3]]
		t.clue=clues[2]
		t.goal="한 권  ·  단서 두 가지"
		t.slots=["처음 단서","두 번째 단서"]
		t.answer=[id+":0",id+":1"]
		t.thanks="맞아요, 『%s』! 그 장면이 떠올랐어요." % books.book(id).title
		t.farewell="기억나는 건 다 말씀드렸는데… 제가 직접 찾아볼게요."
		t.timeout_reply="책 제목은 사서에게 다시 물어볼게요."
		var others := ids.duplicate()
		for entry in Anthology.STORIES:
			if books.records.has(entry) and entry not in others: others.append(entry)
		others.erase(id)
		Collection.shuffle(others,rng)
		var candidates := others.slice(0,3)+[id]
		Collection.shuffle(candidates,rng)
		t.pages=[]
		for book in candidates: t.pages.append_array([book+":0",book+":1"])
	else:
		var second := day!=3 and rng.randi()%2==0
		t.subject="두 문장으로 소개하기"
		var brief: Array=BRIEFS[id] if second else ["주인공의 목적과 겪은 어려움을","처음 목적","겪은 문제",0,2]
		t.question="『%s』에서\n%s\n결말 없이 두 문장으로 알려 주세요." % [books.book(id).title,brief[0]]
		t.goal="두 문장  ·  결말 제외"
		t.slots=[brief[1],brief[2]]
		t.answer=[id+":"+str(brief[3]),id+":"+str(brief[4])]
		t.pages=[id+":0",id+":1",id+":2",id+":3"]
		t.thanks="궁금한 부분이 풀렸어요. 결말은 직접 읽어 볼게요!"
		t.farewell="이대로는 소개하기 어렵겠어요. 제가 직접 읽어 볼게요."
		t.timeout_reply="모임 시간에 늦겠어요. 책을 직접 볼게요."
	return t

static func _page(id: String) -> String:
	return id+(":0" if id in Anthology.STORIES else ":4")

func _pair() -> Dictionary:
	var candidates := []
	for spec in PAIRS:
		if "pair/"+spec[0] in previous: continue
		var sides := [[],[]]
		for i in 2:
			for id in spec[3+i].split(" "):
				if books.records.has(id) and _free(id) and books.status(id)=="대출 가능":
					sides[i].append(id)
		if not sides[0].is_empty() and not sides[1].is_empty():
			candidates.append([spec,sides])
	var chosen: Array = candidates[rng.randi_range(0,candidates.size()-1)]
	var pair: Array=chosen[0]
	var ids := [_pick(chosen[1][0]),_pick(chosen[1][1])]
	var options := ids.duplicate()
	var distractors := []
	for id in books.records:
		if _page(id) in Anthology.EXTRACTS and id not in options and _free(id):
			distractors.append(id)
	Collection.shuffle(distractors,rng)
	# Expose alternatives when both fit. All valid displayed pairings score.
	for side in chosen[1]:
		for id in side:
			if id not in options and options.size()<4: options.append(id)
	for id in distractors:
		if options.size()>=4: break
		if id not in options: options.append(id)
	Collection.shuffle(options,rng)
	var roles := [[],[]]
	var pages := []
	var loans := {}
	var targets := []
	for id in options:
		var page := _page(id)
		pages.append(page)
		loans[id]=books.status(id)
		for slot in 2:
			if id in pair[3+slot].split(" "):
				roles[slot].append(page)
				targets.append(id)
	return {"signature":"pair/"+pair[0],"kind":4,"targets":targets,"roles":roles,"loans":loans,
		"subject":"용도에 맞는 두 권 추천","goal":"두 권  ·  오늘 대출","slots":[pair[1],pair[2]],
		"question":"%s\n%s%s %s에 쓸 책을\n오늘 한 권씩 빌리고 싶어요." % [pair[0],pair[1],
			"와" if (pair[1].unicode_at(pair[1].length()-1)-0xac00)%28==0 else "과",pair[2]],
		"pages":pages,"hint":"용도별로 다른 책을 고르고\n두 권의 대출 기록을 확인하세요.",
		"thanks":"두 권을 어떻게 쓰면 될지 알겠어요. 오늘 바로 빌려 갈게요!",
		"farewell":"두 권을 고르는 데 너무 오래 걸리네요. 직접 고를게요.",
		"timeout_reply":"이제 출발해야겠어요. 다음에 다시 올게요."}
