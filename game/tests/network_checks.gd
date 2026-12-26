extends RefCounted
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://phase23c-test.save"

static func write(data):
	var file := FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

static func run(check: Callable):
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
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
	var target: String = n.resolve(src,"beacon.reed")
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
	check.call(n.evaluate(src,target).state=="filtered" and not w.command("reach "+target).contains("rule"),"network: ordered device rules and ambiguous failure")
	n.set_enabled("rule/"+src+"/0",true)
	n.set_enabled("record/beacon.reed",false)
	check.call(n.resolve(src,"beacon.reed")=="" and n.evaluate(src,target).state=="reachable","network: unavailable record independent of route")
	n.set_enabled("record/beacon.reed",true)
	var transfer: Dictionary = n.request(src,target,"bulletin",10000)
	w.paused = true
	w.advance(10)
	check.call(transfer.state=="connecting","network: pending during pause")
	w.paused = false
	w.advance(1)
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
	var report := w.command("recon")
	check.call(report.contains("beacon.reed") and not report.contains(vault) and not report.contains("srv-"),"network: discovery boundary")
	check.call(w.command("probe beacon.reed > ~/notice")=="" and w.command("cat notice").contains("Lantern"),"network: redirect observable report")
	var seen := w.command("hosts")
	n.set_enabled(service,false)
	check.call(session.state=="interrupted" and n.evaluate(src,target).state=="refused" and w.command("hosts")==seen,"network: service failure does not update knowledge")
	var log_before := w.command("netlog")
	n.request(it,vault,"directory")
	check.call(w.command("netlog")==log_before,"network: events scoped to device")
	for i in 120:
		w.command("resolve missing")
	check.call(n.events.size()==n.KEEP,"network: bounded logs")
	check.call(w.command("nethelp guided").contains("guided") and w.command("resolve unknown").contains("Example") and w.command("nethelp unassisted").contains("unassisted") and w.command("resolve unknown")=="No record.","network: assistance")
	check.call(w.save_slot(SLOT) and copy.load_slot(SLOT) and copy.network.disabled.has(service) and copy.command("hosts")==seen and copy.network.sessions.is_empty() and copy.network.events.back().outcome=="interrupted","network: persistent state and session termination")
	var good := w.snapshot()
	var held := JSON.stringify(copy.snapshot())
	for kind in ["address","binding","rule","log","observation","session"]:
		var broken = good.duplicate(true)
		var net = broken.network
		match kind:
			"address": net.fabric.interfaces[src].address = vault
			"binding": net.fabric.services[service].interface = src
			"rule": net.disabled["rule/unknown"] = true
			"log": net.events[0].src = "missing"
			"observation": net.seen[target].services = ["private"]
			"session": net.open = [["missing",target,service]]
		write(broken)
		check.call(not copy.load_slot(SLOT) and JSON.stringify(copy.snapshot())==held,"network: atomic rejection "+kind)
	good.erase("network")
	good.version = 4
	write(good)
	check.call(copy.load_slot(SLOT) and copy.loaded_version==4 and copy.registry==w.registry and copy.command("cat notice").contains("Lantern") and copy.network.blueprint()==n.blueprint() and copy.save_slot(SLOT) and FileAccess.file_exists(SLOT+".v4.bak"),"network: v4 migration and backup")
	for suffix in ["",".bak",".v4.bak"]:
		DirAccess.remove_absolute(SLOT+suffix)
