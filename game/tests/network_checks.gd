extends RefCounted
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://phase23c-test.save"

static func write(data):
	var file := FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

static func recover(r,id):
	for step in 3:
		for dial in 15:
			if r.collect(id,dial):
				break
	return r.recovered(id)

static func wireless(check: Callable):
	var valid := true
	for seed_id in 20:
		var sample := World.new(seed_id+1)
		sample.ensure_world()
		var r = sample.network.wifi
		valid = valid and r.available().any(func(id): return r.aps[id].echo and r.aps[id].internet)
		valid = valid and r.available().all(func(id): return r.aps[id].security!="Open" or not r.aps[id].internet)
	check.call(valid,"generated worlds have viable protected neighbors without free internet")
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
	var r = n.wifi
	var name: String = r.domains.keys()[0]
	check.call(not r.aps.has(r.home) and r.profiles.is_empty() and not n.online(n.player) and n.resolve(n.player,name)=="","offline start")
	for id in r.available():
		if r.aps[id].security=="Open":
			n.join_wifi(id)
			w.advance(1)
			check.call(r.joined==id and not r.internet(n) and n.resolve(n.player,name)=="","open network is local only")
			n.disconnect_wifi()
	var targets = r.available().filter(func(id): return r.aps[id].echo)
	var sealed = r.available().filter(func(id): return not r.aps[id].echo and r.aps[id].internet)[0]
	check.call(recover(r,sealed)=="" and not r.fragments.has(sealed),"sealed signals resist collection")
	var a = targets[0]
	check.call(not r.collect(a,0) and r.recovered(a)=="","off peak rejected")
	for dial in 15:
		if r.collect(a,dial):
			break
	check.call(r.fragments[a]==1 and r.recovered(a)=="","partial evidence cannot reveal key")
	var key = recover(r,a)
	check.call(n.join_wifi(a,"wrong").contains("Incorrect") and not r.profiles.has(a) and r.joined=="","incorrect password")
	check.call(key!="" and n.join_wifi(a,key)=="Connecting","recovered credential accepted")
	w.advance(1)
	check.call(r.internet(n) and w.command("ping "+name).contains("Reachable") and w.command("ip addr").contains(r.leases[a]),"online with lease and route")
	var session = n.request(n.player,r.domains[name],"bulletin")
	var b = targets[1]
	check.call(n.join_wifi(b,key).contains("Incorrect") and r.joined==a,"failed switch preserves association")
	n.join_wifi(b,recover(r,b))
	w.advance(1)
	check.call(session.state=="interrupted" and r.joined==b and r.internet(n) and w.command("route").contains(r.gateway()),"switch updates route and interrupts sessions")
	n.disconnect_wifi()
	check.call(not n.online(n.player) and n.join_wifi(a)=="Connecting","disconnect and reconnect saved profile")
	w.advance(1)
	var copy := World.new(2)
	check.call(w.save_slot(SLOT) and copy.load_slot(SLOT) and copy.network.wifi.snapshot()==r.snapshot() and copy.network.wifi.internet(copy.network),"current save preserves evidence and connectivity")
	DirAccess.remove_absolute(SLOT)

static func run(check: Callable):
	wireless(check)
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
	var target_id = n.wifi.available().filter(func(id): return n.wifi.aps[id].echo)[0]
	n.join_wifi(target_id,recover(n.wifi,target_id))
	w.advance(1)
	var src: String = n.player
	var copy := World.new(37)
	copy.ensure_world()
	check.call(n.blueprint()==copy.network.blueprint(),"network: deterministic layout")
	var other := World.new(38)
	other.ensure_world()
	check.call(other.network.segments!=n.segments,"network: capacity variation")
	var valid := true
	var it := ""
	var ordinary := ""
	for nic in n.interfaces:
		var item: Dictionary = n.interfaces[nic]
		valid = valid and n.addresses[item.address]==nic and n.segments.has(item.zone) and w.registry.devices.has(item.device)
		if w.registry.departments.has(item.zone):
			if w.registry.departments[item.zone].name=="Information Technology":
				it = nic
			else:
				ordinary = nic
	check.call(valid and n.interfaces.size()==w.registry.devices.size(),"network: membership and unique addresses")
	var domain: String = n.wifi.domains.keys()[0]
	var target: String = n.resolve(src,domain)
	var vault: String = n.resolve(it,"srv-directory")
	check.call(target!="" and vault!="" and n.resolve(src,"srv-directory")=="" and n.resolve(ordinary,"srv-directory")=="","network: name scope")
	check.call(n.evaluate(it,vault,"directory").state=="reachable" and n.evaluate(ordinary,vault,"directory").state=="filtered","network: department boundary")
	check.call(n.evaluate(src,vault,"directory").state=="filtered" and n.evaluate(src,target,"directory").state=="refused","network: public forwarding restricted")
	var path: Dictionary = n.evaluate(src,target)
	var service: String = path.service
	check.call(path.route.has("arc") and path.rate>0 and n.evaluate(src,"missing").state=="unreachable","network: routing and metrics")
	n.set_enabled("route/exchange",false)
	check.call(n.evaluate(src,target).state=="unreachable","network: route outage")
	n.set_enabled("route/exchange",true)
	n.set_enabled("rule/"+src+"/0",false)
	check.call(n.evaluate(src,target).state=="filtered" and not w.command("reach "+n.wifi.ips[target]).contains("rule"),"network: ordered device rules and ambiguous failure")
	n.set_enabled("rule/"+src+"/0",true)
	n.set_enabled("record/beacon.reed",false)
	check.call(n.resolve(src,domain)=="" and n.evaluate(src,target).state=="reachable","network: unavailable record independent of route")
	n.set_enabled("record/beacon.reed",true)
	var transfer: Dictionary = n.request(src,target,"bulletin",10000)
	w.paused = true
	w.advance(10)
	check.call(transfer.state=="connecting","network: pending during pause")
	w.paused = false
	w.advance(0.01)
	check.call(transfer.state=="established" and transfer.finish>n.now,"network: scheduled transfer")
	check.call(n.records_for(path.dest).back().outcome=="established" and n.records_for(it).is_empty(),"network: service receipt isolation")
	w.advance(20)
	check.call(transfer.state=="closed" and n.sessions.is_empty(),"network: transfer complete")
	for i in n.services[service].limit:
		n.request(src,target,"bulletin")
	check.call(n.request(src,target,"bulletin").reason=="capacity","network: service limit")
	n.set_enabled(src,false)
	check.call(n.sessions.is_empty() and n.events.back().outcome=="interrupted","network: interface interruption")
	n.set_enabled(src,true)
	var session: Dictionary = n.request(src,target,"bulletin")
	n.set_enabled("gate/exchange",false)
	check.call(session.state=="interrupted","network: live gateway interruption")
	n.set_enabled("gate/exchange",true)
	session = n.request(src,target,"bulletin")
	var report := w.command("recon public")
	check.call(report.contains(domain) and not report.contains(vault) and not report.contains("srv-"),"network: discovery boundary")
	check.call(w.command("probe "+domain+" > ~/notice")=="" and w.command("cat notice").contains("Lantern"),"network: redirect observable report")
	var seen := w.command("hosts")
	n.set_enabled(service,false)
	check.call(session.state=="interrupted" and n.evaluate(src,target).state=="refused" and w.command("hosts")==seen,"network: service failure does not update knowledge")
	var log_before := w.command("netlog")
	n.request(it,vault,"directory")
	check.call(w.command("netlog")==log_before,"network: events scoped to device")
	for i in 525:
		w.command("resolve missing")
	check.call(n.events.size()==n.KEEP,"network: bounded logs")
	check.call(w.save_slot(SLOT) and copy.load_slot(SLOT) and copy.network.disabled.has(service) and copy.command("hosts")==seen and copy.network.sessions.is_empty() and copy.network.events.back().outcome=="interrupted","network: persistent state and session termination")
	var good := w.snapshot()
	var held := JSON.stringify(copy.snapshot())
	for kind in ["lease","membership","fragment","address","binding","rule","log","observation","session"]:
		var broken = good.duplicate(true)
		var net = broken.network
		match kind:
			"lease": net.wifi.leases[n.wifi.home] = "invalid"
			"membership": net.wifi.joined = "missing"
			"fragment": net.wifi.fragments[target_id] = 9
			"address": net.fabric.interfaces[src].address = vault
			"binding": net.fabric.services[service].interface = src
			"rule": net.disabled["rule/unknown"] = true
			"log": net.events[0].src = "missing"
			"observation": net.seen[target].services = ["private"]
			"session": net.open = [["missing",target,service]]
		write(broken)
		check.call(not copy.load_slot(SLOT) and JSON.stringify(copy.snapshot())==held,"network: atomic rejection "+kind)
	var legacy := good.duplicate(true)
	legacy.version = 5
	legacy.network.open = []
	legacy.network.erase("wifi")
	for e in legacy.network.seen.values():
		for field in ["ip","host","category"]:
			e.erase(field)
	legacy.network.seen[target].services = ["bulletin • Lantern "+n.services[service].version+" • public"]
	write(legacy)
	check.call(copy.load_slot(SLOT) and copy.command("hosts").contains("443 TCP HTTPS") and copy.registry==w.registry and copy.network.disabled.has(service),"v5 observations and outages migrated")
	good.erase("network")
	good.version = 4
	write(good)
	check.call(copy.load_slot(SLOT) and copy.loaded_version==4 and copy.registry==w.registry and copy.command("cat notice").contains("Lantern") and copy.network.blueprint()==n.blueprint() and copy.save_slot(SLOT) and FileAccess.file_exists(SLOT+".v4.bak"),"network: v4 migration and backup")
	for suffix in ["",".bak",".v4.bak"]:
		DirAccess.remove_absolute(SLOT+suffix)
