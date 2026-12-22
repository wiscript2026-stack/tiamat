extends RefCounted

# A small, read-only dialect for the case ledgers. No file names, engine
# objects, or executable expressions enter the interpreter. A result carries
# its original row IDs even through joins, grouping and nested queries.
const Staff := preload("res://staff_cases.gd")
const Lab := preload("res://research.gd")
const FEATURES := {
	"sql":"select from as where and is null",
	"sort":"or in like between order by asc desc limit > < >= <= <> !=",
	"join":"join left inner on",
	"group":"count sum min max distinct group having",
	"complex":"with exists not case when then else end"
}
const AGG := ["count","sum","min","max"]
const MAX_ROWS := 256
const MAX_WORK := 22000
var tokens := []
var pos := 0
var depth := 0
var work := 0
var error := ""
var nested := false
var discovered := []
var db := {}
var reserved := {}

static func run(text: String, tables: Dictionary, skills: Array, visible_skills := []) -> Dictionary:
	var parser := new()
	parser.discovered=visible_skills
	return parser._run(text,tables,skills)

func _run(text: String, tables: Dictionary, skills: Array) -> Dictionary:
	if "sql" not in skills: return {"error":"기초 SQL 연구가 필요합니다."}
	if text.length()>Staff.MAX_QUERY: return {"error":"조회문을 %d자 이내로 줄여 주세요." % Staff.MAX_QUERY}
	var lexer := RegEx.create_from_string(r"(?s)\s+|'(?:[^']|'')*'|[가-힣a-zA-Z_][가-힣a-zA-Z_0-9]*|[0-9]+|>=|<=|!=|<>|.")
	for feature in FEATURES:
		for word in FEATURES[feature].split(" "): reserved[word]=feature
	for m in lexer.search_all(text):
		var token: String=m.get_string()
		if token.strip_edges().is_empty(): continue
		if token=="'": return {"error":"문자열의 작은따옴표를 닫아 주세요."}
		if not token.begins_with("'"): token=token.to_lower()
		if token in reserved and reserved[token] not in skills and token!="by":
			if reserved[token] not in discovered:
				return {"error":"현재 %s 문법을 사용할 수 없습니다. 장부에서도 직접 확인할 수 있어요." % token.to_upper()}
			return {"error":"%s 문법은 ‘%s’ 연구가 필요합니다. 장부에서도 직접 확인할 수 있어요." % [token.to_upper(),Lab.NAMES[reserved[token]]]}
		tokens.append(token)
	if tokens.size()>360: return {"error":"조회문이 너무 깁니다. 조건을 나눠서 실행해 주세요."}
	if not tokens.is_empty() and tokens.back()==";": tokens.pop_back()
	if ";" in tokens or _peek() not in ["select","with"]: return {"error":"한 번에 SELECT 조회문 한 개만 실행할 수 있습니다."}
	nested="complex" in skills
	for key in tables:
		var table: Dictionary=tables[key]
		var refs := []
		for i in table.rows.size(): refs.append([Staff.ref(key,i)])
		db[key]={"cols":table.cols,"rows":table.rows,"refs":refs}
	var plan := _select()
	if _peek()!="": _fail("예상하지 못한 입력 ‘%s’" % _peek())
	if error!="": return {"error":error}
	var result := _query(plan,db,{})
	return result if error=="" else {"error":error}

func _fail(msg: String) -> void:
	if error.is_empty(): error=msg
	pos=tokens.size()

func _peek() -> String:
	return tokens[pos] if pos<tokens.size() else ""

func _pop() -> String:
	var v := _peek()
	if v=="": _fail("조회문이 끝나지 않았습니다. 조건과 열 이름을 확인하세요.")
	else: pos+=1
	return v

func _eat(word: String) -> bool:
	if word!=_peek(): return false
	pos+=1
	return true

func _need(word: String) -> void:
	if not _eat(word): _fail("‘%s’ 위치에 %s이(가) 필요합니다." % [_peek() if _peek()!="" else "끝",word.to_upper()])

func _identifier() -> String:
	var key := _pop()
	if not key.is_valid_unicode_identifier() or key in reserved: _fail("장부 이름이나 열 이름을 확인하세요.  "+key)
	return key

func _alias(fallback: String) -> String:
	if _eat("as") or (_peek().is_valid_unicode_identifier() and _peek() not in reserved): return _identifier()
	return fallback

func _source() -> Dictionary:
	if _eat("("):
		var sub := _select()
		_need(")")
		return {"sub":sub,"name":_alias("sub")}
	var name := _identifier()
	return {"table":name,"name":_alias(name)}

func _select() -> Dictionary:
	if not nested and depth>0:
		_fail("하위 질의는 ‘복합 질의’ 연구가 필요합니다." if "complex" in discovered else "현재 하위 질의를 사용할 수 없습니다.")
	depth+=1
	if depth>12: _fail("괄호가 너무 깊습니다."); return {}
	var p := {"ctes":[],"fields":[],"joins":[],"group":[],"order":[],"limit":MAX_ROWS}
	if _eat("with"):
		while error=="":
			var name := _identifier()
			_need("as")
			_need("(")
			p.ctes.append([name,_select()])
			_need(")")
			if not _eat(","): break
	_need("select")
	p.distinct=_eat("distinct")
	while error=="":
		var start := pos
		var field := _expr()
		var label := " ".join(tokens.slice(start,pos))
		if field[0]=="col": label=field[1].get_slice(".",field[1].count("."))
		p.fields.append([field,_alias(label)])
		if not _eat(","): break
	p.source=_source_after_from()
	while _peek() in ["left","inner","join"]:
		var outer := _eat("left")
		if not outer: _eat("inner")
		_need("join")
		var join := _source()
		_need("on")
		p.joins.append([outer,join,_expr()])
	if _eat("where"): p.filter=_expr()
	if _eat("group"):
		_need("by")
		p.group.append(_expr())
		while _eat(","): p.group.append(_expr())
	if _eat("having"): p.having=_expr()
	if _eat("order"):
		_need("by")
		while error=="":
			var field := _expr()
			var desc := _eat("desc")
			if not desc: _eat("asc")
			p.order.append([field,desc])
			if not _eat(","): break
	if _eat("limit"):
		var n := _pop()
		if not n.is_valid_int() or n.length()>6: _fail("LIMIT에는 양의 정수 또는 0을 입력하세요.")
		p.limit=mini(MAX_ROWS,int(n))
	depth-=1
	return p

func _source_after_from() -> Dictionary:
	_need("from")
	return _source()

const PRIORITY := {"or":1,"and":2,"=":3,">":3,"<":3,">=":3,"<=":3,"<>":3,"!=":3,"like":3,"in":3,"between":3,"is":3}
func _expr(level := 1) -> Array:
	depth+=1
	if depth>12:
		_fail("조건의 중첩을 줄여 주세요.")
		return ["lit",null]
	var a := _atom()
	while error=="" and PRIORITY.get(_peek(),0)>=level:
		var op := _pop()
		match op:
			"is":
				var negative := _eat("not")
				_need("null")
				a=["is",a,negative]
			"between":
				var low := _expr(4)
				_need("and")
				a=["between",a,low,_expr(4)]
			"in":
				_need("(")
				if _peek() in ["select","with"]:
					a=["subset",a,_select()]
				else:
					var items := [_expr()]
					while _eat(","): items.append(_expr())
					a=["in",a,items]
				_need(")")
			_: a=[op,a,_expr(PRIORITY[op]+1)]
	depth-=1
	return a

func _atom() -> Array:
	if _eat("("):
		var e := ["scalar",_select()] if _peek() in ["select","with"] else _expr()
		_need(")")
		return e
	if _eat("not"): return ["not",_expr(3)]
	if _eat("exists"):
		_need("(")
		var sub := _select()
		_need(")")
		return ["exists",sub]
	if _eat("case"):
		var conditions := []
		while _eat("when"):
			var test := _expr()
			_need("then")
			conditions.append([test,_expr()])
		var fallback := _expr() if _eat("else") else ["lit",null]
		if conditions.is_empty(): _fail("CASE 다음에 WHEN 조건을 입력하세요.")
		_need("end")
		return ["case",conditions,fallback]
	if _peek() in AGG:
		var func_name := _pop()
		_need("(")
		var unique := _eat("distinct")
		var col := _expr()
		_need(")")
		return ["aggregate",func_name,col,unique]
	if _eat("*"): return ["star",""]
	if _eat("null"): return ["lit",null]
	if _peek().begins_with("'"): return ["lit",_pop().substr(1).trim_suffix("'").replace("''","'")]
	if _peek().is_valid_int(): return ["lit",int(_pop())]
	var name := _identifier()
	if _eat("."):
		if _eat("*"): return ["star",name]
		name+="."+_identifier()
	return ["col",name]

func _tick() -> bool:
	work+=1
	if work>MAX_WORK: _fail("조회 범위가 너무 큽니다. 먼저 장부를 좁혀 주세요.")
	return error==""

func _value(expr: Array, env: Dictionary, group: Array, tables: Dictionary):
	if not _tick(): return null
	var op: String=expr[0]
	match op:
		"lit": return expr[1]
		"col":
			if not env.has(expr[1]): _fail("열 ‘%s’을 찾지 못했습니다. 장부와 열 이름을 확인하세요." % expr[1])
			elif env[expr[1]] is Dictionary: _fail("‘%s’ 앞에 장부 이름과 점을 붙여 주세요." % expr[1])
			return env.get(expr[1])
		"case":
			for pair in expr[1]:
				if _value(pair[0],env,group,tables): return _value(pair[1],env,group,tables)
			return _value(expr[2],env,group,tables)
		"exists","scalar","subset":
			var result := _query(expr[2] if op=="subset" else expr[1],tables,env)
			if error!="": return null
			if op=="exists": return not result.rows.is_empty()
			if result.cols.size()!=1: _fail("하위 질의에서 열 하나만 선택하세요."); return null
			if op=="subset":
				var v = _value(expr[1],env,group,tables)
				return v!=null and [v] in result.rows
			if result.rows.size()>1: _fail("하위 질의 결과가 한 줄을 넘었습니다."); return null
			return null if result.rows.is_empty() else result.rows[0][0]
		"aggregate":
			var vals := []
			if expr[2][0]=="star" and (expr[1]!="count" or expr[3]):
				_fail("COUNT(*) 외에는 집계할 열을 지정하세요.")
				return null
			for item in group:
				var v = 1 if expr[2][0]=="star" else _value(expr[2],item.env,[],tables)
				if v!=null and (not expr[3] or v not in vals): vals.append(v)
			if expr[1]=="count": return vals.size()
			if vals.is_empty(): return null
			var total := 0
			for value in vals:
				if typeof(value)!=typeof(vals[0]): _fail("같은 종류의 값을 집계하세요."); return null
				if expr[1]=="sum":
					if not value is int: _fail("SUM에는 숫자 열을 선택하세요."); return null
					total+=value
			if expr[1]=="sum": return total
			return vals.min() if expr[1]=="min" else vals.max()
		"star": _fail("* 대신 조건에 사용할 열을 선택하세요."); return null
	var left = _value(expr[1],env,group,tables)
	match op:
		"is": return (left==null)!=expr[2]
		"not": return not left if left!=null else null
		"in":
			for e in expr[2]:
				if left!=null and left==_value(e,env,group,tables): return true
			return false
	var right = _value(expr[2],env,group,tables)
	if op=="and": return left and right
	if op=="or": return left or right
	if left==null or right==null: return null
	if typeof(left)!=typeof(right): return op in ["!=","<>"]
	match op:
		"=": return left==right
		"<>","!=": return left!=right
		"<": return left<right
		"<=": return left<=right
		">": return left>right
		">=": return left>=right
		"between":
			var end = _value(expr[3],env,group,tables)
			return typeof(left)==typeof(end) and left>=right and left<=end
		"like": return _like(str(left).to_lower(),str(right).to_lower())
	return null

# SQL wildcards are data, never regular expressions supplied to the engine.
func _like(value: String, pattern: String) -> bool:
	var i := 0
	var j := 0
	var wildcard := -1
	var offset := 0
	while i<value.length() and _tick():
		if j<pattern.length() and pattern[j]=="%":
			wildcard=j
			j+=1
			offset=i
		elif j<pattern.length() and (pattern[j]=="_" or value[i]==pattern[j]):
			i+=1
			j+=1
		elif wildcard>=0:
			j=wildcard+1
			offset+=1
			i=offset
		else: return false
	return pattern.substr(j).replace("%","")==""

func _read(src: Dictionary,tables: Dictionary,outer: Dictionary) -> Dictionary:
	if src.has("sub"): return _query(src.sub,tables,outer)
	if src.table not in tables:
		_fail("이 의뢰에는 ‘%s’ 장부가 없습니다." % src.table)
		return {}
	return tables[src.table]

static func _merge_sources(into: Array, refs: Array) -> void:
	for key in refs:
		if key not in into: into.append(key)

func _query(p: Dictionary, scope: Dictionary, outer: Dictionary) -> Dictionary:
	if not _tick(): return {}
	var tables := scope.duplicate()
	for cte in p.ctes:
		tables[cte[0]]=_query(cte[1],tables,outer)
		if error!="": return {}
	var data := [{"env":outer,"refs":[]}]
	var schema := {}
	var columns := {}
	for link in [[false,p.source,[]]]+p.joins:
		var alias: String=link[1].name
		if columns.has(alias): _fail("같은 장부를 연결할 때 서로 다른 별칭을 쓰세요."); return {}
		var tab := _read(link[1],tables,outer)
		if error!="": return {}
		columns[alias]=tab.cols
		var joined := []
		for item in data:
			var found := false
			for i in range(tab.rows.size()+int(link[0])):
				if not _tick(): return {}
				var omitted: bool=i==tab.rows.size()
				if omitted and found: break
				var env: Dictionary=item.env.duplicate()
				for j in tab.cols.size():
					var name: String=tab.cols[j]
					var val = null if omitted else tab.rows[i][j]
					env[alias+"."+name]=val
					env[name]={} if name in schema else val
				if not omitted and not link[2].is_empty() and not _value(link[2],env,[],tables): continue
				var refs: Array=item.refs.duplicate()
				if not omitted: _merge_sources(refs,tab.refs[i])
				joined.append({"env":env,"refs":refs})
				found=true
				if joined.size()>MAX_ROWS: _fail("연결 결과가 너무 많습니다. 연결 조건을 확인하세요."); return {}
		for name in tab.cols: schema[name]=true
		data=joined
	var cols := []
	var fields := []
	var aggregate := p.has("having")
	for field in p.fields:
		var expr: Array=field[0]
		if expr[0]=="star":
			if expr[1]!="" and not columns.has(expr[1]): _fail("장부 별칭을 확인하세요."); return {}
			for alias in columns:
				if expr[1]!="" and alias!=expr[1]: continue
				for name in columns[alias]:
					cols.append(name if name not in cols else alias+"."+name)
					fields.append(["col",alias+"."+name])
		else:
			aggregate=aggregate or expr[0]=="aggregate"
			cols.append(field[1])
			fields.append(expr)
	if cols.size()>24: _fail("한 번에 24개 이하의 열을 선택하세요."); return {}
	var groups := {}
	if aggregate and p.group.is_empty(): groups["all"]=[]
	for item in data:
		if error!="": return {}
		if p.has("filter") and not _value(p.filter,item.env,[],tables): continue
		var key := []
		for expr in p.group: key.append(_value(expr,item.env,[],tables))
		var bucket = key if not key.is_empty() else "all" if aggregate else groups.size()
		if not groups.has(bucket): groups[bucket]=[]
		groups[bucket].append(item)
	var output := []
	var distinct := {}
	for group in groups.values():
		if error!="": return {}
		var env: Dictionary=group[0].env if not group.is_empty() else {}
		var values := []
		var refs := []
		for item in group: _merge_sources(refs,item.refs)
		for expr in fields: values.append(_value(expr,env,group,tables))
		var projected := env.duplicate()
		for i in cols.size(): projected[cols[i]]=values[i]
		if p.has("having") and not _value(p.having,projected,group,tables): continue
		if p.distinct and distinct.has(values):
			_merge_sources(distinct[values],refs)
			continue
		distinct[values]=refs
		var sort_keys := []
		for order in p.order: sort_keys.append(_value(order[0],projected,group,tables))
		output.append({"values":values,"refs":refs,"sort_keys":sort_keys})
	if error!="": return {}
	if not p.order.is_empty(): output.sort_custom(func(a,b): return _before(a,b,p.order))
	var result := {"cols":cols,"rows":[],"refs":[]}
	for item in output.slice(0,p.limit):
		result.rows.append(item.values)
		result.refs.append(item.refs)
	return result

static func _before(a: Dictionary,b: Dictionary,order: Array) -> bool:
	for i in order.size():
		var x = a.sort_keys[i]
		var y = b.sort_keys[i]
		if x==y: continue
		if x==null or y==null: return (x==null)!=order[i][1]
		if typeof(x)!=typeof(y): return (typeof(x)<typeof(y))!=order[i][1]
		return (x<y)!=order[i][1]
	return false
