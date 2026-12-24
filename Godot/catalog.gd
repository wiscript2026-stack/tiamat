extends RefCounted

# Rooms run west to east by rows, from the northwest corner. The same shelf
# keys drive the plan, holdings, circulation desk and the reader's reply.
const BRANCH := "솔빛 공공도서관"
const FLOORS := [
	{"title":"안내와 지역 문화", "info":"남쪽 출입구에서 대출과 반납을 처리합니다. 북쪽에는 지역 기록과 새 책이 있습니다.",
	"rooms":[
		{"title":"지역자료실","shelves":["C-11","C-12","C-13"]},
		{"title":"신착도서실","shelves":["N-11","N-12","N-13"]},
		{"title":"안내 데스크","shelves":[],"type":"desk","hint":"대출 · 반납 · 회원 등록",
		 "lines":["대출과 반납은 이곳에서 처리합니다.","관내 열람 자료는 건물 안에서만 볼 수 있어요."]},
		{"title":"정기간행물실","shelves":["P-11","P-12","P-13"]}
	]},
	{"title":"어린이와 문학", "info":"서쪽에는 어린이와 가족을 위한 공간이, 동쪽에는 청소년 도서와 문학 작품이 있습니다.",
	"rooms":[
		{"title":"아동자료실","shelves":["A-11","A-12","A-13"]},
		{"title":"청소년자료실","shelves":["Y-11","Y-12","Y-13"]},
		{"title":"이야기방","shelves":[],"type":"story","hint":"낭독 · 가족 프로그램",
		 "lines":["가족이 함께 책을 읽는 낭독 공간입니다.","그림책과 동화는 북쪽 아동자료실에 있습니다."]},
		{"title":"문학자료실","shelves":["L-11","L-12","L-13"]}
	]},
	{"title":"주제 자료와 연구", "info":"자연과학, 인문사회, 예술 분야의 책을 모았습니다. 남동쪽 열람실에서는 조용히 읽을 수 있습니다.",
	"rooms":[
		{"title":"자연과학실","shelves":["S-20","S-21","S-22"]},
		{"title":"인문사회실","shelves":["H-21","H-22","H-23"]},
		{"title":"예술자료실","shelves":["R-21","R-22","R-23"]},
		{"title":"열람실","shelves":[],"type":"study","hint":"개인 열람 · 연구",
		 "lines":["개별 좌석에서 소장 자료를 읽는 공간입니다.","책은 같은 층 자료실에서 찾아 가져오세요."]}
	]}
]

# Original editions also identify their home shelf for pre-0.8 saves. An empty stock with a due
# date means every copy is out. Reference-only copies stay in the room.
const BOOKS := {
	"C-11":["바닷가 마을의 기억","이사벨 리",2014,"지역사",1,1,""],
	"C-12":["옛 항구 지도집","마야 로웰",1996,"지도",1,1,"관내"],
	"C-13":["캘리포니아의 등대","톰 리드",2012,"여행",0,1,"9월 18일"],
	"N-11":["작은 숲의 식탁","루시 벨",2020,"요리",2,2,""],
	"N-12":["걷는 연습","윤하림",2020,"건강",0,2,"9월 19일"],
	"N-13":["창가의 식물들","미아 한",2020,"원예",1,2,""],
	"P-11":["월간 바다 9월호","바다 편집부",2020,"환경",1,1,"관내"],
	"P-12":["오늘의 건축 가을호","모아 편집부",2020,"건축",1,1,"관내"],
	"P-13":["시민 과학 8월호","시민 과학회",2020,"과학",1,1,""],
	"A-11":["고래가 꾸는 꿈","엘리 박",2017,"그림책",1,2,""],
	"A-12":["달의 정원","민하늘",2018,"동화",0,2,"9월 17일"],
	"A-13":["별을 세는 아이","제인 문",2019,"어린이 과학",1,1,""],
	"Y-11":["열여섯의 항해","린 하퍼",2018,"성장 소설",1,1,""],
	"Y-12":["처음 만나는 로봇","박이준",2017,"기술",0,1,"9월 21일"],
	"Y-13":["나는 기록자가 될래","다니엘 유",2016,"진로",2,2,""],
	"L-11":["별이 지는 밤","노아 킴",2015,"소설",0,1,"9월 16일"],
	"L-12":["세 번째 파도","문서윤",2019,"시",1,1,""],
	"L-13":["잃어버린 편지","레아 스톤",2011,"희곡",1,2,""],
	"S-20":["깊은 바다의 생물","조엘 리",2017,"생물",0,1,"9월 23일"],
	"S-21":["밤하늘 지도","에밀리 윤",2019,"천문",1,2,""],
	"S-22":["광물 도감","루카 베넷",2008,"지구과학",1,1,"관내"],
	"H-21":["도시의 시간","제이 우",2016,"역사",1,1,""],
	"H-22":["생각을 걷는 법","김다인",2017,"철학",0,2,"9월 22일"],
	"H-23":["이웃의 경제학","데이비드 홍",2019,"경제",1,1,""],
	"R-21":["빛으로 그린 풍경","엘라 그린",2018,"회화",1,1,"관내"],
	"R-22":["리듬을 읽는 법","조은수",2013,"음악",1,1,""],
	"R-23":["밤하늘 사진 수업","류준",2016,"사진",0,1,"9월 20일"]
}

static func book(shelf: String) -> Dictionary:
	var row: Array = BOOKS[shelf]
	return {"title":row[0], "author":row[1], "year":row[2], "topic":row[3],
		"stock":row[4], "total":row[5], "due":row[6]}

static func topics(area: Dictionary) -> String:
	if area.shelves.is_empty(): return area.hint
	var result := PackedStringArray()
	for shelf in area.shelves: result.append(book(shelf).topic)
	return " · ".join(result)

static func stack(id: String) -> String:
	return id.get_slice(".",0)

static func on_floor(id: String, floor_index: int) -> bool:
	var shelf := stack(id)
	for area in FLOORS[floor_index].rooms:
		if shelf in area.shelves: return true
	return false

# Curated alternatives stay on the same floor. Ordering conveys no rank.
const NEARBY := {
	"C-11":"P-11", "C-12":"P-12", "C-13":"P-11",
	"N-11":"N-12", "N-12":"N-11", "N-13":"P-13",
	"P-11":"C-13", "P-12":"C-12", "P-13":"N-13",
	"A-11":"A-12", "A-12":"Y-11", "A-13":"Y-12",
	"Y-11":"L-11", "Y-12":"A-13", "Y-13":"Y-12",
	"L-11":"Y-11", "L-12":"L-13", "L-13":"L-11",
	"S-20":"S-22", "S-21":"R-23", "S-22":"S-20",
	"H-21":"R-21", "H-22":"H-23", "H-23":"H-22",
	"R-21":"H-21", "R-22":"R-21", "R-23":"S-21"
}

# Only derived hints are gated. Public signs and inspected records are facts.
static func lookup_clue(id: String, skills: Array) -> String:
	if "floor" not in skills: return ""
	var shelf := stack(id)
	var clue := room_label(shelf).get_slice(" ",0)
	if "topic" in skills:
		var pair := [book(shelf).topic,book(NEARBY[shelf]).topic]
		pair.sort()
		clue+="  ·  후보  "+" / ".join(pair)
	return clue

static func room_label(id: String) -> String:
	var shelf := stack(id)
	for f in FLOORS.size():
		for area in FLOORS[f].rooms:
			if shelf in area.shelves:
				return "%d층 %s" % [f+1,area.title]
	return ""

static func location(id: String) -> String:
	var room := room_label(id)
	return "%s %s 서가" % [room,stack(id)] if room!="" else ""

static func status(shelf: String) -> String:
	var b := book(shelf)
	if b.due == "관내": return "관내 열람"
	if b.stock == 0: return "대출 중"
	return "대출 가능"

static func circulation(shelf: String) -> String:
	var b := book(shelf)
	match status(shelf):
		"관내 열람": return "관내 열람 전용"
		"대출 중": return "대출 중 · %s 반납 예정" % b.due
	return "대출 가능 · %d권 남음" % b.stock
