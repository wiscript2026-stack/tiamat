extends RefCounted

# The calendar uses local civil dates in the story, independent of the PC clock.
const FIRST := "2020-09-14"
const WEEK := ["일","월","화","수","목","금","토"]
const LOADS := [5,5,5,6,6,6,6,6,7,8]
const LEGACY_COUNT := 6
const OPEN := 570
const CLOSE := 1080
# Only new campaigns have a phased opening. Existing runs keep their rotation.
var guided := false
var completed := []
var upcoming := []
var today := FIRST

static func shift(date: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date)+days*86400)

static func month(date: String, offset := 0) -> String:
	var index := date.left(4).to_int()*12+date.substr(5,2).to_int()-1+offset
	return "%04d-%02d" % [index/12,index%12+1]

static func short_date(date: String) -> String:
	return "%d월 %d일" % [date.substr(5,2).to_int(),date.right(2).to_int()]

func weekday() -> String:
	return WEEK[(1+completed.size())%7]

func day_number() -> int:
	return completed.size()+1

func stage() -> int:
	return day_number() if guided else 0

func clock(closed: int, size: int) -> String:
	var minutes := OPEN+5*roundi((CLOSE-OPEN)*closed/(5.0*size))
	return "%02d:%02d" % [minutes/60,minutes%60]

func draw(rng: RandomNumberGenerator) -> int:
	if upcoming.is_empty() and stage()==1:
		var second := rng.randi_range(5,6)
		var fifth := rng.randi_range(5,6)
		upcoming=[5,second,11-second,6,fifth,11-fifth]
		# Two different gaps around the normal days keep the busy days apart.
		var tail := [6,6]
		var gaps: Array=[[0,1],[0,2],[1,2]][rng.randi_range(0,2)]
		var busy := rng.randi_range(7,8)
		tail.insert(gaps[1],busy)
		tail.insert(gaps[0],15-busy)
		upcoming.append_array(tail)
	elif upcoming.is_empty():
		# Place the two busy days into separate gaps around the eight quiet/normal days.
		upcoming=LOADS.slice(0,8)
		var busy := LOADS.slice(8)
		var gaps := range(0 if not completed.is_empty() and completed.back()<=6 else 1,9)
		for items in [upcoming,busy,gaps]:
			for i in range(items.size()-1,0,-1):
				var other := rng.randi_range(0,i)
				var swap = items[i]
				items[i]=items[other]
				items[other]=swap
		upcoming.insert(maxi(gaps[0],gaps[1]),busy[0])
		upcoming.insert(mini(gaps[0],gaps[1]),busy[1])
	return upcoming.pop_front()

func advance(size: int) -> int:
	completed.append(size)
	today=shift(today,1)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return draw(rng)

func valid_schedule(count: int) -> bool:
	if not guided: return true
	var schedule := completed+[count]+upcoming
	if schedule.size()%10!=0: return false
	if schedule[0]!=5 or schedule[3]!=6: return false
	for i in [1,4]:
		if schedule[i]+schedule[i+1]!=11: return false
	for start in range(0,schedule.size(),10):
		var cycle := schedule.slice(start,start+10)
		cycle.sort()
		if cycle!=LOADS: return false
	for i in range(1,schedule.size()):
		if schedule[i]>6 and schedule[i-1]>6: return false
	return true

func store(cfg: ConfigFile) -> void:
	cfg.set_value("run","completed_days",completed.duplicate())
	cfg.set_value("run","upcoming",upcoming.duplicate())

func restore(cfg: ConfigFile, history_size: int) -> bool:
	guided=cfg.get_value("run","version",1)==3
	if cfg.get_value("run","version",1)==1:
		if history_size%LEGACY_COUNT!=0: return false
		completed.resize(history_size/LEGACY_COUNT)
		completed.fill(LEGACY_COUNT)
	else:
		var past = cfg.get_value("run","completed_days")
		var future = cfg.get_value("run","upcoming")
		if not past is Array or not future is Array or future.size()>=LOADS.size(): return false
		var total := 0
		for count in past:
			if count not in LOADS: return false
			total+=count
		if total!=history_size: return false
		var remaining := LOADS.duplicate()
		for count in future:
			if count not in remaining: return false
			remaining.erase(count)
		completed=past.duplicate()
		upcoming=future.duplicate()
	today=shift(FIRST,completed.size())
	return true
