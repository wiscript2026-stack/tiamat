extends RefCounted

const Texts := preload("res://excerpts.gd")
const Catalog := preload("res://catalog.gd")
const ROLES := [["g14","b12"], ["b24","s31"]]

# Words attested in each excerpt. Keep endings out of the picker until opened.
const WORDS := {
	"C-11.01:0":["부두","할아버지"], "C-11.01:1":["시간표","종이배"], "C-11.01:2":["밧줄","자리"],
	"C-11.01:3":["우편선","어깨"], "C-11.02:0":["사진","가족"], "C-11.02:1":["손수건","산길"],
	"C-11.02:2":["계곡","다리"], "C-11.02:3":["학교","남매"], "C-11.03:0":["개점","할머니"],
	"C-11.03:1":["장부","금잔화"], "C-11.03:2":["밀가루","잉크"], "C-11.03:3":["반죽","할머니"],
	"C-13.02:0":["동생","엽서"], "C-13.02:1":["감자","우표"], "C-13.02:2":["안개","돌계단"],
	"C-13.02:3":["병실","엽서"], "A-12.01:0":["웃음","마을"], "A-12.01:1":["은방울","우체통"],
	"A-12.01:2":["봉투","바람"], "A-12.01:3":["웃음소리","바람"], "Y-11.01:0":["극장","영화표"],
	"Y-11.01:1":["의자","녹음"], "Y-11.01:2":["배터리","화면"], "Y-11.01:3":["의자","소리"],
	"Y-11.02:0":["자전거","주인"], "Y-11.02:1":["수영장","번호표"], "Y-11.02:2":["노란 줄","보수 공사"],
	"Y-11.02:3":["코치","운동장"], "L-11.01:0":["소년","파도"], "L-11.01:1":["조개껍데기","마이크"],
	"L-11.01:2":["다이얼","안테나"], "L-11.01:3":["노래","탁자"], "H-21.01:0":["광장","시계"],
	"H-21.01:1":["톱니","비누"], "H-21.01:2":["시곗바늘","꼭대기"], "H-21.01:3":["광장","아이들"],
	"H-22.02:0":["개울","약속"], "H-22.02:1":["흰 돌","양동이"], "H-22.02:2":["가뭄","하루치"],
	"H-22.02:3":["마을","정원"], "R-21.03:0":["벽화","고향"], "R-21.03:1":["접시","왕관"],
	"R-21.03:2":["물감","회색"], "R-21.03:3":["벽화","바다"], "R-22.01:0":["광장","수리비"],
	"R-22.01:1":["기타 가방","우산"], "R-22.01:2":["빗줄기","악보"], "R-22.01:3":["아케이드","노래"],
	"C-11.04:0":["지도","영화관"], "C-11.04:1":["좌석","황동"], "C-11.04:2":["거리","주소"],
	"C-11.04:3":["매표소","안내판"], "A-12.04:0":["밤길","골목"], "A-12.04:1":["저울","깃털"],
	"A-12.04:2":["동전","가게"], "A-12.04:3":["손전등","골목"], "Y-11.04:0":["온실","전시회"],
	"Y-11.04:1":["유리","윤곽"], "Y-11.04:2":["한파","한밤"], "Y-11.04:3":["유리창","나뭇잎"],
	"L-11.04:0":["독서회","친구"], "L-11.04:1":["책갈피","찻잔"], "L-11.04:2":["자물쇠","전화"],
	"L-11.04:3":["목소리","스피커"], "C-12.01:4":["발자국","산책로"], "C-13.01:4":["자전거","부표"],
	"N-11.01:4":["토마토","옥수수"], "N-11.02:4":["반죽","부피"], "N-13.01:4":["뿌리","투명 컵"],
	"N-13.02:4":["빗물","홈통"], "P-11.01:4":["강둑","풀밭"], "P-12.01:4":["도면","햇살"],
	"A-11.01:4":["종이등","토끼"], "A-13.01:4":["발자국","발가락"], "A-13.02:4":["콩나물","색연필"],
	"Y-12.01:4":["종이 다리","동전"], "Y-12.02:4":["점토","인형"], "Y-13.01:4":["장소","질문"],
	"L-12.01:4":["아침","소리"], "L-13.02:4":["무대","파도"], "S-20.01:4":["껍데기","고랑"],
	"S-20.02:4":["쌍안경","부리"], "S-21.01:4":["시각","장소"], "S-22.01:4":["뭉게구름","봉우리"],
	"H-23.01:4":["재료비","대금"], "R-21.01:4":["물감","바다"], "R-22.02:4":["사람","숨"],
	"R-23.01:4":["휴대폰","타이머"], "C-12.04:4":["정류장","산책로"], "N-11.04:4":["과일","무게"],
	"N-13.04:4":["고사리","그늘"], "A-13.04:4":["구름","빈칸"], "Y-12.04:4":["바퀴","방향"],
	"S-20.04:4":["앞다리","뒷다리"], "R-21.04:4":["종이","물감"], "R-23.04:4":["카메라","창틀"],
	"b8":["별","유리병"], "l14":["기차표","편지"], "a6":["유리병","창턱"], "a18":["봉투","씨앗"],
	"y8":["녹음기","목소리"], "y17":["구명조끼","사탕"], "y42":["녹음기","1분"], "y89":["노래","이웃"],
	"g14":["고래","꼬리"], "b12":["종이","그림"], "b24":["국자","하늘"], "s31":["방향","별자리판"], "r23":["삼각대","카메라"]
}

static func rewrite(d: Dictionary, word: String) -> bool:
	if "decode" not in d.skills or d.revised or not d.rewrite.is_empty(): return false
	if word not in WORDS.get(d.page,[]) or (Texts.ending(d.page) and not d.unfolded): return false
	d.rewrite={"page":d.page,"slot":d.slot,"word":word}
	return true

static func _rewritten(d: Dictionary, page: String, slot: int) -> bool:
	var rec: Dictionary=d.get("rewrite",{})
	return rec.get("page")==page and rec.get("slot")==slot

# The pilot model misses one of the two requested details. The affected
# slot belongs to the request, not the excerpt, so browsing cannot reroll it.
static func choices(d: Dictionary, page: String, slot: int) -> Array[int]:
	var pool: Array[int] = [1,2,3]
	if d.revised: pool.append(0)
	elif _rewritten(d,page,slot): pool.assign([0,2,3])
	elif slot!=d.seed_value%2 or d.get("fill",false): pool[2]=0
	# Distinct IDs keep the old draft verbatim until the player replaces it.
	if _rewritten(d,page,slot):
		for i in pool.size(): pool[i]+=4
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d.seed_value,page,slot,d.revised,d.rewrite.word]) if _rewritten(d,page,slot) else hash([d.seed_value,page,slot,d.revised])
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
	d.rewrite={}
	var rec = raw.get("rewrite")
	if "decode" in d.get("skills",[]) and rec is Dictionary and rec.get("page") in task.pages:
		if rec.get("slot") in [0,1] and rec.get("word") in WORDS.get(rec.page,[]) and (d.unfolded or not Texts.ending(rec.page)):
			d.rewrite=rec.duplicate()
	if raw.get("checked") is Array:
		for code in raw.checked:
			if code is String and code not in d.checked and not Texts.pages_for(task,code).is_empty():
				d.checked.append(code)
	if raw.get("sources") is Array and raw.get("picks") is Array:
		for i in mini(2,mini(raw.sources.size(),raw.picks.size())):
			var src = raw.sources[i]
			var pick = raw.picks[i]
			if src not in task.pages or (Texts.ending(src) and not d.unfolded): continue
			if pick is int and (pick in choices(d,src,i) or (_rewritten(d,src,i) and pick in range(4))):
				d.sources[i]=src
				d.picks[i]=pick

static func count(d: Dictionary) -> int:
	return int(d.picks[0]>=0)+int(d.picks[1]>=0)

static func pick(d: Dictionary, id: int) -> void:
	if id not in choices(d,d.page,d.slot) or (Texts.ending(d.page) and not d.unfolded): return
	d.sources[d.slot]=d.page
	d.picks[d.slot]=id
	if d.picks[1-d.slot]<0: d.slot=1-d.slot

static func option_text(task: Dictionary, d: Dictionary, page: String, id: int) -> String:
	if id<0: return ""
	var text := Texts.sentence(task,page,id%4)
	if id<4: return text
	var word: String=d.rewrite.word
	if page=="Y-11.01:1" and word=="의자":
		return ["윤서는 관객들이 의자를 접는 소리를 녹음해요.","윤서는 의자에 얽힌 추억을 남겨요.","윤서는 의자를 옮기는 모습을 촬영해요.","지우가 빈 의자에 앉아 대사를 녹음해요."][id%4]
	return text if text.contains(word) else "‘%s’ 대목에서 %s" % [word,text]

static func sentence(task: Dictionary, d: Dictionary, i: int) -> String:
	return option_text(task,d,d.sources[i],d.picks[i])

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

# Local authored evidence labels do not reveal the answer to the question.
static func support(id: int) -> String:
	if id<0: return "미선택"
	return ["원문이 뒷받침함","근거 불충분","원문과 충돌","근거 없음"][id%4]

static func _verify(task: Dictionary, d: Dictionary) -> String:
	if d.sources[0]==d.sources[1]: return "같은 대목을 두 번 인용했습니다."
	if task.kind==3 and d.sources.any(Texts.ending): return "결말을 제외해 달라는 요청과 충돌합니다."
	for i in 2:
		var src: String=d.sources[i]
		var code := Texts.shelf(src)
		var origin := "%d번  ·  %d쪽" % [i+1,Texts.PAGES[src][1]]
		if d.picks[i]%4!=0: return origin+"  /  "+support(d.picks[i])
		if task.kind==2 and src!=task.get("answer",["a6","a18"])[i]:
			return origin+"에서 ‘"+task.slots[i]+"’ 단서를 확인하기 어렵습니다."
		if task.kind==3 and src not in task.get("answer",["y8","y42"]):
			return origin+"은 요청한 핵심 사건과 거리가 있습니다."
		if task.kind==4:
			if src not in task.get("roles",ROLES)[i]: return origin+"은 ‘"+task.slots[i]+"’ 용도와 맞지 않습니다."
			if code not in d.checked: return origin+"의 도서 대출 기록을 확인하세요."
			if _loan(task,code)!="대출 가능": return origin+"의 도서는 "+_loan(task,code)+" 상태라 오늘 빌릴 수 없습니다."
	return "확인한 출처에서 요청 조건과 충돌하는 부분을 찾지 못했습니다."

static func issue(task: Dictionary, d: Dictionary) -> String:
	if count(d)<2: return "한 문장이 비어 있습니다. 작성한 부분만 보낼 수 있어요."
	if task.kind==2 and Texts.shelf(d.sources[0])!=Texts.shelf(d.sources[1]):
		return "두 장면의 출처가 서로 다른 책입니다."
	if task.kind==4 and Texts.shelf(d.sources[0])==Texts.shelf(d.sources[1]):
		return "같은 책을 두 번 골랐습니다."
	if "verify" in d.get("skills",[]): return "사실 검증    "+_verify(task,d)
	if task.kind==4:
		for src in d.sources:
			if Texts.shelf(src) not in d.checked: return "아직 대출 기록을 확인하지 않은 책이 있습니다."
	return "후보에 원문과 다른 내용이 섞일 수 있습니다. 발송 전에 확인하세요."

static func _loan(task: Dictionary, code: String) -> String:
	return task.loans[code] if task.has("loans") else Catalog.status(code)

# One fully supported pair, including the fixed missions from older saves.
static func solution(task: Dictionary) -> Array:
	if task.kind!=4:
		return task.get("answer",["a6","a18"] if task.kind==2 else ["y8","y42"])
	var roles: Array=task.get("roles",ROLES)
	for p in roles[0]:
		for q in roles[1]:
			var a := Texts.shelf(p)
			var b := Texts.shelf(q)
			if a!=b and _loan(task,a)=="대출 가능" and _loan(task,b)=="대출 가능": return [p,q]
	return []

static func evaluate(task: Dictionary, d: Dictionary) -> Dictionary:
	var src: Array = d.sources
	var ids: Array = d.picks.duplicate()
	for i in 2:
		if ids[i]>=4: ids[i]-=4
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
			var answer := solution(task)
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
			var answer := solution(task)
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
