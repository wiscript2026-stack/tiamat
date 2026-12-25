extends RefCounted

const Cases := preload("res://solbit_cases.gd")
const Days := preload("res://operating_days.gd")
# Solbit automation is earned independently for each of the three work areas.
const MIN_SHIFTS := 10
# Keep the confirmation checkpoint number for compatibility with older invoices.
const INVOICE_CONFIRM := 4
const REQUIRED := {
	"auto_lookup":["floor","facets","topic","match_title","index"],
	"auto_reading":["nli","rag","expand","verify","decode"],
	"auto_staff":["sql","sort","complete","join","group","complex"]
}
const Story := preload("res://solbit_story.gd")
const Period := preload("res://solbit_period.gd")
var period := {}
var periods := []
var daily_view := false
var length := 5
# Honor the earlier patron opt-in. Otherwise verify before sending.
var review_owner := ""
var priority := ""
var campaign := false
var story := {}
var phase := "daily"
var anchor_day := 0
var elapsed := 0
var paid_auto := {}
var checks := {}
var orders := {}
var selection := {}
var tab := ""
var focus := ""
var ledger := {}
var closed_cases := {}
var invoice := {}
var handover := []
var chapter := 1
var site := "solbit"
var resume_tab:=false
var damaged := false

func day(jobs) -> int:
	if phase=="connected": return invoice.day+1
	if anchor_day==0: return jobs.days.day_number()
	return anchor_day+elapsed+int(period.get("pos",0))

func closed_days(jobs) -> int:
	return jobs.days.completed.size()+int(jobs.exhausted())

func night(jobs) -> bool:
	return jobs.exhausted() and phase in ["daily","night"]

func missing(lab, group: String) -> Array:
	return REQUIRED[group].filter(func(k): return k not in lab.owned)

func ready(jobs, group: String) -> bool:
	return group in REQUIRED and closed_days(jobs)>=MIN_SHIFTS and missing(jobs.lab,group).is_empty()

func verified_count(kind: String) -> int:
	var mask: int=checks.get(kind,0)
	return int((mask&1)!=0)+int((mask&2)!=0)

func total(items: Dictionary) -> int:
	var result := 0
	for v in items.values(): result+=v
	return result

func can_buy(jobs, key: String) -> bool:
	return key in Cases.COST and key not in paid_auto and ready(jobs,key) and night(jobs) and jobs.lab.events.pending.is_empty() and jobs.balance_hundredths()>=Cases.COST[key]

func buy(jobs, key: String) -> bool:
	if not can_buy(jobs,key): return false
	paid_auto[key]=Cases.COST[key]
	for kind in Cases.GROUPS[key]: orders[kind]=randi_range(0,7)
	return true

func pair(kind: String) -> Array:
	var order: int=orders.get(kind,0)
	var items := []
	for i in 2: items.append(Cases.build(kind,i,(order>>(i+1))&1))
	if order&1: items.reverse()
	return items

func passed(item: Dictionary) -> bool:
	return (checks.get(item.kind,0)&(1<<item.decision))!=0

func deployed(jobs) -> Array:
	var result := []
	for group in Cases.GROUPS:
		if group not in paid_auto or not ready(jobs,group): continue
		for kind in Cases.GROUPS[group]:
			if checks.get(kind)==3: result.append(kind)
	return result

func count_group(group: String, live: Array) -> int:
	return Cases.GROUPS[group].filter(func(k): return k in live).size()

func verify(jobs, kind: String, index: int, row: int, action: int) -> bool:
	var group:=Cases.group(kind)
	if index not in [0,1] or not night(jobs) or group not in paid_auto or not ready(jobs,group): return false
	if not jobs.lab.events.pending.is_empty(): return false
	var item: Dictionary=pair(kind)[index]
	if passed(item) or Cases.judge(item,row,action)!=100: return false
	checks[kind]=checks.get(kind,0)|(1<<item.decision)
	selection.erase(item.key)
	if deployed(jobs).size()==Cases.NAMES.size():
		invoice={"id":"I/solbit","day":day(jobs),"step":INVOICE_CONFIRM,"next":"library_02","invoice_seen":false}
		for id in Story.RETURN+Period.Field.NAMES.keys():
			if id not in story.get("done",{}) and id not in handover: handover.append(id)
		for c in period.get("cards",[]):
			if c.score<0 and c.id not in handover: handover.append(c.id)
		phase="invoice_pending"
	return true

func store(cfg: ConfigFile) -> void:
	cfg.set_value("solbit","schema",1)
	for key in ["resume_tab","period","periods","daily_view","length","review_owner","priority","campaign","story","paid_auto","checks","orders","selection","tab","focus","phase","anchor_day","elapsed","ledger","closed_cases","invoice","handover","chapter","site"]:
		var value=get(key)
		cfg.set_value("solbit",key,value.duplicate(true) if value is Dictionary or value is Array else value)

func dictionary(cfg: ConfigFile, key: String) -> Dictionary:
	var raw=cfg.get_value("solbit",key,{})
	if raw is Dictionary: return raw.duplicate(true)
	damaged=true
	return {}

# Validate extra income before restoring purchases, then validate deployments.
func restore_ledger(cfg: ConfigFile, jobs) -> void:
	resume_tab=cfg.get_value("solbit","resume_tab",false)==true
	if not cfg.has_section("solbit"):
		campaign=true
		story={"old_greeting":true}
		if jobs.days.day_number()>10: handover.append_array(Story.RETURN)
		return
	if cfg.get_value("solbit","schema",0)!=1:
		damaged=true
		return

	campaign=cfg.get_value("solbit","campaign",false)==true
	var owner=cfg.get_value("solbit","review_owner","")
	if owner in ["model","patron"]: review_owner=owner
	var choice=cfg.get_value("solbit","priority","")
	if choice in ["receipt","hold"]: priority=choice
	daily_view=cfg.get_value("solbit","daily_view",false)==true
	if cfg.get_value("solbit","length",5)==7: length=7
	var follow=cfg.get_value("solbit","handover",[])
	if follow is Array:
		for k in follow:
			if k is String and k not in Story.RETIRED and k not in Story.LOGS.values() and k not in handover: handover.append(k)
	var saved_phase=cfg.get_value("solbit","phase","daily")
	var anchor=cfg.get_value("solbit","anchor_day",0)
	if not jobs.exhausted() or closed_days(jobs)<10 or anchor==0:
		if anchor!=0 or not dictionary(cfg,"ledger").is_empty() or not dictionary(cfg,"period").is_empty() or not dictionary(cfg,"closed_cases").is_empty(): damaged=true
		Story.restore(self,cfg,jobs,{})
		return
	if not anchor is int or anchor!=jobs.days.day_number():
		damaged=true
		return
	anchor_day=anchor
	phase="night"
	var prior=cfg.get_value("solbit","periods",[])
	var current:=dictionary(cfg,"period")
	var amounts:=dictionary(cfg,"ledger")
	Story.restore(self,cfg,jobs,amounts)
	var closed:=dictionary(cfg,"closed_cases")
	if not prior is Array:
		damaged=true
		return
	var live:=[]
	var paid:=dictionary(cfg,"paid_auto")
	var bits:=dictionary(cfg,"checks")
	for k in Cases.NAMES:
		var g:=Cases.group(k)
		if bits.get(k)==3 and paid.get(g)==Cases.COST[g]: live.append(k)
	for i in prior.size()+1:
		var finished: bool=i<prior.size()
		var p=prior[i] if finished else current
		if not finished and current.is_empty(): break
		if not Period.valid(p,anchor_day+elapsed+1,finished,live):
			damaged=true
			break
		for c in p.cards:
			if c.score<0: continue
			var expected:={"kind":c.kind,"day":c.day,"sql":c.sql,"verified":c.score>0,"submitted":c.action!=2}
			if amounts.get(c.id)!=c.score or not amounts.get(c.id) is int or closed.get(c.id)!=expected:
				damaged=true
				c.score=0
				c.action=2
				expected.verified=false
				expected.submitted=false
			ledger[c.id]=c.score
			closed_cases[c.id]=expected
		if finished:
			periods.append(p)
			elapsed+=p.length
		else:
			period=p
			if saved_phase=="period" or Period.pending(period)>=0: phase="period"
	if amounts.size()!=ledger.size() or closed.size()!=closed_cases.size(): damaged=true

func restore(cfg: ConfigFile, jobs) -> void:
	if cfg.get_value("solbit","schema",0)!=1: return
	var paid:=dictionary(cfg,"paid_auto")
	var bits:=dictionary(cfg,"checks")
	# Older saves can point to the former purchase screen without a paid group.
	# Keep that focus so the router can reopen the matching research node.
	if not dictionary(cfg,"invoice").is_empty() and paid.size()<Cases.GROUPS.size(): damaged=true
	var saved_orders:=dictionary(cfg,"orders")
	var picks:=dictionary(cfg,"selection")
	for g in paid:
		if g not in Cases.COST or not ready(jobs,g) or not paid[g] is int or paid[g]!=Cases.COST[g] or jobs.balance_hundredths()<paid[g]:
			damaged=true
			continue
		paid_auto[g]=paid[g]
		for k in Cases.GROUPS[g]:
			var order=saved_orders.get(k)
			if order is int and order>=0 and order<=7: orders[k]=order
			else:
				damaged=true
				orders[k]=0
				bits.erase(k)
			for item in pair(k):
				if picks.get(item.key) in [0,1]: selection[item.key]=picks[item.key]
	for k in bits:
		if k in Cases.NAMES and Cases.group(k) in paid_auto and bits[k] is int and bits[k]>=0 and bits[k]<=3:
			checks[k]=bits[k]
		else: damaged=true
	var selected=cfg.get_value("solbit","tab","")
	if selected in Cases.GROUPS:
		tab=selected
		var kind=cfg.get_value("solbit","focus","")
		if kind in Cases.GROUPS[tab]: focus=kind
	if deployed(jobs).size()==Cases.NAMES.size():
		var saved:=dictionary(cfg,"invoice")
		if saved.get("id")=="I/solbit" and saved.get("next")=="library_02" and saved.get("day")==day(jobs) and saved.get("step") is int and saved.step in range(INVOICE_CONFIRM+1) and not damaged and night(jobs) and jobs.lab.events.pending.is_empty():
			invoice=saved
			# Steps 0–3 used to play a conversation before showing the request.
			phase="invoice_pending"
			var target=cfg.get_value("solbit","phase","")
			if invoice.step==INVOICE_CONFIRM and invoice.get("invoice_seen")==true and invoice.get("reserved")==invoice.day+1 and target in ["next_open","connected"]:
				phase="next_open"
				if target=="connected" and cfg.get_value("solbit","site","")=="library_02" and cfg.get_value("solbit","chapter",1)==2:
					connect_site()
			invoice.step=INVOICE_CONFIRM
		else:
			damaged=true
			checks.erase("monthly")

func advance(jobs) -> bool:
	if not night(jobs) or closed_days(jobs)<10 or not jobs.lab.events.pending.is_empty(): return false
	if anchor_day==0: anchor_day=jobs.days.day_number()
	if campaign and anchor_day==10 and elapsed<7:
		elapsed+=1
		Story.begin(jobs,Story.RETURN[elapsed-1])
		return true
	if period.is_empty():
		period=Period.create(jobs,length if Period.weekly(deployed(jobs)) else 5,daily_view)
	elif period.pos<period.length: period.pos+=1
	else: return false
	phase="period"
	Period.publish(jobs)
	return true

func toggle(jobs) -> void:
	daily_view=not daily_view
	if phase=="period":
		period.daily=daily_view
		Period.publish(jobs)

func gain(jobs) -> int:
	if anchor_day==0: return jobs.earned_hundredths()-jobs.carried_hundredths
	if elapsed in range(1,8) and anchor_day==10 and period.is_empty() and campaign:
		return ledger.get("S/"+Story.RETURN[elapsed-1],0)
	var sum100:=0
	for id in closed_cases:
		if closed_cases[id].day==day(jobs): sum100+=ledger[id]
	return sum100

func advance_invoice() -> bool:
	if phase!="invoice_pending" or invoice.is_empty(): return false
	invoice.step=INVOICE_CONFIRM
	invoice.invoice_seen=true
	invoice.reserved=invoice.day+1
	phase="next_open"
	return true

func connect_site() -> bool:
	if phase!="next_open" or invoice.get("invoice_seen")!=true: return false
	site=invoice.next
	chapter=2
	phase="connected"
	return true

func local_permissions(jobs) -> Array:
	return deployed(jobs) if site=="solbit" else []

func followup() -> String:
	for id in Story.RETURN:
		if id in handover and id not in story.get("done",{}): return id
	return ""
