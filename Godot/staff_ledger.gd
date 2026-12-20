extends RefCounted

# Stable row references are shared by the ledgers, query results and drafts.
const Collection := preload("res://collection.gd")

static func _ledger(t: Dictionary, key: String, title: String, fields: String, headings: String, rows: Array, count: int, rng: RandomNumberGenerator) -> void:
	Collection.shuffle(rows,rng)
	t.ledgers[key]={"title":title,"cols":Array(fields.split(" ")),"labels":Array(headings.split(" ")),"rows":rows,"need":count}
	t.list.append(key)

static func ref(key: String, index: int) -> String:
	return key+"/"+str(index)

static func row(t: Dictionary, source: String) -> Array:
	var key := source.get_slice("/",0)
	if not key in t.ledgers: return []
	var i := int(source.get_slice("/",1))
	var rows: Array=t.ledgers[key].rows
	return rows[i] if i>=0 and i<rows.size() and ref(key,i)==source else []

static func selected(d: Dictionary, key: String) -> Array:
	return d.pins.keys().filter(func(src): return src.begins_with(key+"/"))
