extends RefCounted

const Days := preload("res://operating_days.gd")
const Catalog := preload("res://catalog.gd")
const Titles := preload("res://shelf_titles.gd")
const AUTHORS := [
	"한서진","이해솔","김여름","이안 벨","루나 강","재스민 최","오언 리","루이스 정","유진 심",
	"문정민","나희원","임서율","노아 켄트","제이 송","에바 모건","윤재호","최산","권하린",
	"벤 켈리","에이미 박","박지호","루비 장","세라 김","라일 존스","이솔비","리사 진","김해온",
	"장하늘","소피 리","신수현","토비 서","앨리스 민","윤다은","오지수","앤드루 백","유미 전",
	"조안 강","서동우","아론 한","정예린","네이트 양","안지영","남채윤","마리 권","다니엘 린",
]
var shelves := {}
var records := {}

func _init() -> void:
	for shelf in Catalog.BOOKS:
		shelves[shelf]=[shelf]
		records[shelf]=Catalog.book(shelf)
		records[shelf].intro=Titles.SHELVES[shelf][0][1]

static func shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var item = items[i]
		items[i]=items[j]
		items[j]=item

static func _id(shelf: String, edition: int) -> String:
	return shelf if edition==0 else "%s.%02d" % [shelf,edition]

func _edition(shelf: String, edition: int) -> Dictionary:
	if edition==0: return records[shelf]
	var item: Array = Titles.SHELVES[shelf][edition]
	var serial := Catalog.BOOKS.keys().find(shelf)*16+edition
	var author: String = AUTHORS[(serial*17+serial/16*13)%AUTHORS.size()]
	if shelf.begins_with("P-"): author=item[0].rsplit(" ",true,1)[0]+" 편집부"
	var year := 2020 if shelf.left(1) in ["P","N"] else 1991+serial*7%30
	return {"title":item[0],"intro":item[1],"topic":Catalog.book(shelf).topic,"author":author,"year":year}

func populate(rng: RandomNumberGenerator, previous: Dictionary) -> void:
	for shelf in Catalog.BOOKS:
		var old := []
		var new := []
		for i in range(4,16):
			if _id(shelf,i) in previous.get(shelf,[]): old.append(i)
			else: new.append(i)
		shuffle(old,rng)
		shuffle(new,rng)
		var selected := [0,1,2,3]+(new+old).slice(0,8)
		shuffle(selected,rng)
		shelves[shelf]=[]
		for i in selected:
			var id := _id(shelf,i)
			shelves[shelf].append(id)
			if i==0: continue
			var row := _edition(shelf,i)
			var total := rng.randi_range(1,3)
			var reference: bool = i>=4 and (i==14 or (shelf.begins_with("P-") and i%2==0))
			var stock := total if reference else rng.randi_range(1 if i<=3 else 0,total)
			var due := "관내" if reference else "9월 %d일" % rng.randi_range(15,29) if stock==0 else ""
			row.merge({"total":total,"stock":stock,"due":due})
			records[id]=row

# Refresh expired loans only at opening. Leave the books used for guaranteed
# same-day recommendations available and retain the shelf order.
static func rotates_stock(id: String) -> bool:
	return id.contains(".") and id.get_slice(".",1).to_int()>=5

func open_day(today: String, rng: RandomNumberGenerator) -> void:
	var returned := 0
	var available := []
	# Snapshots use month/day labels. Compare the actual loan window so a
	# future January due date is not returned at the December boundary.
	var outstanding := {}
	for delta in 16: outstanding[Days.short_date(Days.shift(today,delta))]=true
	for id in records:
		var b := book(id)
		if b.stock==0:
			if b.due in outstanding or b.due=="관내": continue
			b.stock=1
			b.due=""
			returned+=1
		elif rotates_stock(id) and b.due!="관내":
			available.append(id)
	shuffle(available,rng)
	for id in available.slice(0,returned):
		var b := book(id)
		b.stock=0
		b.due=Days.short_date(Days.shift(today,rng.randi_range(1,15)))

# The saved order includes both editions and loan state. Never roll on read.
func snapshot() -> Dictionary:
	var rows := {}
	for shelf in shelves:
		var items := []
		for id in shelves[shelf]:
			var b := book(id)
			items.append([id,b.stock,b.total,b.due])
		rows[shelf]=items
	return rows

func restore(rows: Dictionary) -> bool:
	for shelf in Catalog.BOOKS:
		if not rows.get(shelf) is Array or rows[shelf].size()!=12: return false
		var ids := []
		for item in rows[shelf]:
			if not item is Array or item.size()!=4 or not item[0] is String: return false
			var id: String = item[0]
			var n := id.get_slice(".",1).to_int() if id.contains(".") else 0
			if n<0 or n>=16 or id!=_id(shelf,n) or id in ids: return false
			if not item[1] is int or not item[2] is int or not item[3] is String: return false
			if item[2]<1 or item[1]<0 or item[1]>item[2]: return false
			var row := _edition(shelf,n)
			row.merge({"stock":item[1],"total":item[2],"due":item[3]},true)
			records[id]=row
			ids.append(id)
		for n in 4:
			if _id(shelf,n) not in ids: return false
		shelves[shelf]=ids
	return true

func book(id: String) -> Dictionary:
	return records[id]

func status(id: String) -> String:
	var b := book(id)
	if b.due=="관내": return "관내 열람"
	return "대출 중" if b.stock==0 else "대출 가능"

func circulation(id: String) -> String:
	var b := book(id)
	match status(id):
		"관내 열람": return "관내 열람 전용"
		"대출 중": return "대출 중 · %s 반납 예정" % b.due
	return "대출 가능 · %d권 남음" % b.stock

const RELATED := [
	["영화표","입장권","영화","극장","상영"], ["천문","하늘","별자리","관측","우주","별빛"],
	["사진","촬영","카메라","렌즈","영상","타이머","필름"], ["고정촬영","흔들리지","삼각대","기대고"],
	["녹음","소리","음향","목소리"], ["씨앗","싹","식물","원예","화분"],
	["요리","주방","빵","식탁","음식"], ["장부","경제","가계","회계"],
	["바다","해안","항구","파도","섬"], ["여행","산책","지도","길찾기"],
	["그림","그리기","그려","회화","미술","물감"], ["음악","합창","노래","연주"],
	["환경","빗물","강둑","생태"], ["자전거","바퀴","페달"], ["아동","어린이","아이"],
	["쪽지","편지","봉투","우체통"], ["빛","햇살","햇빛","채광","그림자"]
]

# Interleave the shelves so each six-book page represents all three subjects.
# The stored order on each shelf is also the order in its filtered tab.
func room_books(room: Dictionary) -> Array:
	var books := []
	for i in shelves[room.shelves[0]].size():
		for code in room.shelves: books.append(shelves[code][i])
	return books

# Deliberately scan only this room, even when another room has an exact hit.
func search_titles(room: Dictionary, text: String) -> Array:
	var query := text.to_lower().replace(" ","")
	var matches := []
	for code in room.shelves:
		for id in shelves[code]:
			if String(book(id).title).to_lower().replace(" ","").contains(query):
				matches.append(id)
	return matches

static func related(query: String) -> Array:
	var terms := []
	for group in RELATED:
		for term in group:
			if query.contains(term) or (query.length()>=2 and term.contains(query)):
				for synonym in group:
					if synonym not in terms and synonym!=query: terms.append(synonym)
				break
	return terms

func search(text: String, expanded := false) -> Array:
	var query := text.to_lower().replace(" ","")
	var terms := related(query) if expanded and not query.is_empty() else []
	var extra := []
	var found := []
	for code in shelves:
		for id in shelves[code]:
			var b := book(id)
			var key := "%s|%s|%s|%s" % [b.title,b.author,b.topic,Catalog.location(id)]
			key=key.to_lower().replace(" ","")
			if key.contains(query): found.append(id)
			elif not terms.is_empty():
				var full := key+"|"+str(b.intro).replace(" ","")
				for term in terms:
					if full.contains(term):
						extra.append(id)
						break
	return found+extra
