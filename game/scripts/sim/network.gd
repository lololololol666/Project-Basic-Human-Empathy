extends "fabric.gd"
## The exchange advances only on world ticks. Sessions are transient.
const View = preload("net_console.gd")
const KEEP = 512
var events := []
var observations := {}
var sessions := {}
var serial := 0
var now := 0.0
var player := ""


func generate(data: Dictionary, stamp: float) -> bool:
	now = stamp
	player = "link/machine-"+str(data.meta.seed)
	if not build(data) or not interfaces.has(player):
		return false
	wifi.build(self)
	return true

func disconnect_wifi():
	for item in sessions.values():
		if item.src==player or item.dest==player:
			transition(item,"interrupted","disconnected")
	wifi.joined = ""
	wifi.pending = ""

func join_wifi(id: String, password := "") -> String:
	if not wifi.active(id) or disabled.has(player):
		return "Network unavailable"
	if wifi.aps[id].security!="Open" and not wifi.profiles.has(id) and password!=wifi.keys[id]:
		return "Incorrect simulated password"
	disconnect_wifi()
	wifi.profiles[id] = true
	wifi.pending = id
	wifi.ready = now+30
	return "Connecting"

func objective(action: String):
	if wifi.mode=="guided" and not wifi.paused and wifi.lesson>=0 and wifi.lesson<8:
		if ["manager","netinfo","routes","resolve","select","probe","failure","save"][wifi.lesson]==action:
			wifi.lesson += 1

func set_enabled(key: String, enabled: bool) -> bool:
	if not assets.has(key):
		return false
	if enabled:
		disabled.erase(key)
	else:
		disabled[key] = true
	log_event("",key,"enabled" if enabled else "disabled")
	advance(now)
	return true

func log_event(src: String, target: String, outcome: String, receiver := ""):
	events.append({"at":int(now),"src":src,"target":target,"outcome":outcome,"receiver":receiver})
	if events.size()>KEEP:
		events.pop_front()

## Only participating interfaces have local evidence. A denied request
## never creates a receipt on a hidden service behind the boundary.
func records_for(nic: String) -> Array:
	if not interfaces.has(nic):
		return []
	return events.filter(func(e): return e.src==nic or e.receiver==nic)

func transition(session: Dictionary, state: String, reason := ""):
	session.state = state
	session.changed = now
	session.reason = reason
	var receiver := ""
	if state in ["established","closed"] and services[session.service].log:
		receiver = session.dest
	log_event(session.src,session.target,state,receiver)
	if state in ["closed","interrupted","refused","timeout"]:
		sessions.erase(session.id)

func request(src: String, target: String, category: String, kib := 0) -> Dictionary:
	if not interfaces.has(src) or not (publications.has(target) or addresses.has(target)) or kib<0:
		return {"state":"unreachable"}
	serial += 1
	var item := {"id":str(serial),"src":src,"target":target,"kind":category,"size":kib,"start":now}
	transition(item,"requested")
	var result := evaluate(src,target,category)
	if result.state!="reachable" or result.service=="":
		transition(item,"refused" if result.state=="refused" else "timeout",result.state)
		return item
	var service: Dictionary = services[result.service]
	var count := 0
	for active in sessions.values():
		if active.service==result.service:
			count += 1
	if count>=service.limit:
		transition(item,"refused","capacity")
		return item
	item.service = result.service
	item.dest = result.dest
	item.rate = result.rate
	item.ready = now + result.delay/1000.0
	item.finish = item.ready + float(kib)/result.rate if kib else -1.0
	sessions[item.id] = item
	transition(item,"connecting")
	return item

func advance(stamp: float):
	now = stamp
	if wifi.pending!="" and stamp>=wifi.ready:
		if wifi.active(wifi.pending) and not disabled.has(player):
			wifi.joined = wifi.pending
			wifi.visited[wifi.joined] = true
		wifi.pending = ""
	if sessions.is_empty():
		return
	for item in sessions.values():
		var result := evaluate(item.src,item.target,item.kind)
		if result.state!="reachable":
			transition(item,"interrupted",result.state)
			continue
		if item.state=="connecting" and now>=item.ready:
			transition(item,"established")
		if item.finish>=0 and now>=item.finish:
			transition(item,"closed","complete")

func visible_target(src: String, target: String) -> bool:
	return publications.has(target) or (addresses.has(target) and zone_of(addresses[target])==zone_of(src))

func banner(key: String) -> String:
	var s: Dictionary = services[key]
	return "%s   %s %s   %s" % [View.PORT[s.kind],s.software,s.version,"login required" if s.auth else "public"]

func inspect(src: String, label: String, detail: bool) -> String:
	var target := label if visible_target(src,label) else resolve(src,label)
	if target=="":
		log_event(src,"","unresolved")
		return "No record or reply."
	var result := evaluate(src,target)
	var outcome: String = result.state
	var exposed := []
	if outcome=="reachable" and detail:
		var candidates: Array = [publications[target].service] if publications.has(target) else bindings[result.dest]
		for key in candidates:
			var s: Dictionary = services[key]
			if evaluate(src,target,s.kind).state=="reachable":
				exposed.append(banner(key))
	log_event(src,target,outcome)
	if src==player and (detail or not observations.has(target) or observations[target].source!="probe"):
		var host: String = wifi.domains.find_key(target) if publications.has(target) else "Unknown"
		if not publications.has(target) and outcome=="reachable":
			host = registry.devices[interfaces[result.dest].device].hostname
		observations[target] = {"at":int(now),"state":outcome,"source":"probe" if detail else "reach","services":exposed,
			"ip":wifi.address(self,target),"host":host,"category":"Public service" if publications.has(target) else "Local device"}
	if outcome!="reachable":
		return "No reply."
	var text := "%s   Reachable   Latency %d ms   %s" % [wifi.address(self,target),result.delay,View.stamp(now)]
	if detail:
		text += "\nPORT  PROTOCOL  SERVICE  SOFTWARE  ACCESS\n"+("No advertised services" if exposed.is_empty() else "\n    ".join(exposed))
	return text

func discover(src: String) -> String:
	var lines := []
	log_event(src,"","discovery")
	for token in publications:
		var alias: String = publications[token].name
		if resolve(src,alias)==token:
			var report := inspect(src,token,false)
			if report.contains("Reachable"):
				lines.append(str(wifi.domains.find_key(token))+"   "+report)
	var zone: String = zone_of(src)
	for nic in members.get(zone,[]):
		if nic!=src:
			var token: String = interfaces[nic].address
			var report := inspect(src,token,false)
			if report.contains("Reachable"):
				lines.append(registry.devices[interfaces[nic].device].hostname+"   "+report)
	return "No replies." if lines.is_empty() else "\n".join(lines)

# Blueprint v1 is deterministic. Check persisted bindings against the saved world
# before accepting state changes. Runtime indexes are never deserialized.
func blueprint() -> Dictionary:
	return {"segments":segments,"interfaces":interfaces,"names":names,"policies":policies,
		"services":services,"publications":publications}

func snapshot() -> Dictionary:
	var open := []
	for item in sessions.values():
		open.append([item.src,item.target,item.service])
	return {"version":VERSION,"disabled":disabled,"events":events,"seen":observations,
		"fabric":blueprint(),"open":open,"wifi":wifi.snapshot()}

func restore(saved: Variant, legacy := false) -> bool:
	if not saved is Dictionary or saved.size()!=7 or saved.get("version")!=VERSION:
		return false
	if not saved.get("disabled") is Dictionary or not saved.get("events") is Array or not saved.get("seen") is Dictionary or saved.events.size()>KEEP:
		return false
	if not saved.get("fabric") is Dictionary or saved.fabric!=blueprint() or not saved.get("open") is Array:
		return false
	if not wifi.restore(saved.get("wifi")):
		return false
	for key in saved.disabled:
		if not assets.has(key) or not saved.disabled[key] is bool or not saved.disabled[key]:
			return false
	for e in saved.events:
		if not e is Dictionary or e.size()!=5 or not e.get("at") is int or e.at<0 or e.at>now or not e.get("target") is String:
			return false
		if e.get("receiver")!="":
			if not interfaces.has(e.get("receiver")) or e.get("outcome") not in ["established","closed"]:
				return false
			var recipient: String = addresses.get(e.target,"")
			if publications.has(e.target):
				recipient = services[publications[e.target].service].interface
			if recipient!=e.receiver:
				return false
		if e.get("src")=="":
			if not assets.has(e.target) or e.get("outcome") not in ["enabled","disabled"]:
				return false
		elif not interfaces.has(e.get("src")) or e.get("outcome") not in ["requested","connecting","established","interrupted","closed","refused","timeout","unreachable","filtered","disabled","reachable","unresolved","discovery","resolved"]:
			return false
		elif e.target!="" and not visible_target(e.src,e.target) and not addresses.has(e.target):
			return false
	for target in saved.seen:
		var entry = saved.seen[target]
		if legacy and entry is Dictionary and entry.get("services") is Array and (publications.has(target) or addresses.has(target)):
			entry.ip = wifi.address(self,target)
			entry.host = wifi.domains.find_key(target) if publications.has(target) else "Unknown"
			entry.category = "Public service" if publications.has(target) else "Local device"
			var converted := []
			for key in ([publications[target].service] if publications.has(target) else bindings[addresses[target]]):
				var s: Dictionary = services[key]
				if "%s • %s %s • %s" % [s.kind,s.software,s.version,"login required" if s.auth else "public"] in entry.services:
					converted.append(banner(key))
			entry.services = converted
		if not (publications.has(target) or (addresses.has(target) and wifi.visited.has(interfaces[addresses[target]].zone))) or not entry is Dictionary or entry.size()!=7 or not entry.get("at") is int or entry.at<0 or entry.at>now:
			return false
		if entry.get("state") not in ["reachable","filtered","timeout","unreachable","refused","disabled"] or entry.get("source") not in ["reach","probe"] or not entry.get("services") is Array:
			return false
		if publications.has(target):
			if entry.get("host")!=wifi.domains.find_key(target) or entry.get("category")!="Public service":
				return false
		else:
			if entry.get("host") not in ["Unknown",registry.devices[interfaces[addresses[target]].device].hostname] or entry.get("category")!="Local device":
				return false
		if entry.get("ip")!=wifi.ips[target] and not (target==interfaces[player].address and entry.get("ip") in wifi.leases.values()):
			return false
		var options: Array = [publications[target].service] if publications.has(target) else bindings[addresses[target]]
		if entry.services.size()>options.size():
			return false
		for line in entry.services:
			var valid := false
			for key in options:
				if line==banner(key):
					valid = true
			if not valid:
				return false
	disabled = saved.disabled
	events = saved.events
	var counts := {}
	for item in saved.open:
		if not item is Array or item.size()!=3 or not interfaces.has(item[0]) or not item[1] is String or not services.has(item[2]):
			return false
		var result := evaluate(item[0],item[1],services[item[2]].kind)
		counts[item[2]] = counts.get(item[2],0)+1
		if result.get("service")!=item[2] or counts[item[2]]>services[item[2]].limit:
			return false
		log_event(item[0],item[1],"interrupted")
	observations = saved.seen
	return true
