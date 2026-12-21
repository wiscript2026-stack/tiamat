extends RefCounted

const Collection := preload("res://collection.gd")
const Staff := preload("res://staff_cases.gd")
const LAST := 6

# Patron entries are difficulty tiers, staff entries are case names.
# Pick a valid pattern directly. The normal rotation cannot draw all lookups.
static func patterns(day: int, size: int) -> Array:
	var extra := [1] if size==6 else []
	match day:
		1: return [[1,1,1,1,1]]
		2: return [[1,2,1,2,1]+extra,[1,1,2,1,2]+extra,[1,2,1,1,2]+extra]
		3: return [[1,3,1,4,1]+extra,[1,1,3,1,4]+extra,[1,3,1,1,4]+extra]
		4: return [[1,5,1,3,1,4],[1,5,1,4,1,3],[1,3,1,5,1,4],[1,4,1,5,1,3]]
		5: return [[1,"trace",1,3,4]+extra,[1,"trace",1,4,3]+extra,[1,3,"trace",1,4]+extra,[1,4,"trace",1,3]+extra]
		6: return [[1,"merge",1,3,5]+extra,[1,"merge",1,5,3]+extra,[1,3,"merge",1,5]+extra,[1,5,"merge",1,3]+extra]
	return []

static func draw(day: int, size: int, rng: RandomNumberGenerator) -> Array:
	var options := patterns(day,size)
	var order: Array=options[rng.randi_range(0,options.size()-1)].duplicate()
	if day>=3:
		for i in range(1,size):
			if order[i] is int and order[i]==1 and rng.randf()<0.5: order[i]=2
	return order

static func valid(day: int, tasks: Array, books: Collection) -> bool:
	var shape := []
	var statuses := []
	var seen := []
	var room := ""
	for t in tasks:
		var tier = t.get("difficulty")
		if not tier is int or tier not in range(1,6): return false
		if t.has("staff"):
			if t.has("kind") or tier!=Staff.difficulty(t.staff): return false
			shape.append(t.staff)
		else:
			if t.get("kind",1)!=maxi(1,tier-1): return false
			shape.append(1 if day>=3 and tier==2 else tier)
			if day<=2:
				if tier>2 or t.target in seen or t.target.left(1)==room: return false
				room=t.target.left(1)
				seen.append(t.target)
				var status := books.status(t.target)
				if (tier==1)!=(status=="대출 가능"): return false
				statuses.append(status)
	if day==2 and (statuses.count("대출 중")!=1 or statuses.count("관내 열람")!=1): return false
	return shape in patterns(day,tasks.size())

# Finish the first six-case bag once, giving the monthly audit a quieter day.
static func staff_case(day: int, count: int, bag: Array, requested: Array) -> String:
	if day==7: return "pickup"
	if day==9 and count==6: return "monthly"
	if day==10: return bag.back()
	for key in requested+bag:
		if key in bag and key!="monthly": return key
	return bag.back()
