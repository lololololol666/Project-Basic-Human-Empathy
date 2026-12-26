extends RefCounted
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://phase23c-test.save"

static func write(data):
	var file := FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

static func wireless(check: Callable):
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
	var radio = n.wifi
	var home: String = radio.home
	var name: String = radio.domains.keys()[0]
	var info := w.command("ip addr")
	check.call(info.contains("255.255.255.0") and info.contains("192.168.1.1") and info.contains(radio.mac) and info==w.command("ipconfig"),"interface, gateway and mask")
	var valid := true
	for ip in radio.ips.values():
		valid = valid and ip.is_valid_ip_address() and radio.reverse.has(ip)
	check.call(valid and radio.ips.size()==radio.reverse.size() and w.command("nslookup "+name).contains("203.0.113."),"unique private and public IPv4")
	var guest := ""
	var offline := ""
	var secured := ""
	for id in radio.available():
		var ap = radio.aps[id]
		if ap.security=="Open":
			if ap.internet:
				guest = id
			else:
				offline = id
		elif id!=home:
			secured = id
	check.call(guest!="" and offline!="" and secured!="" and radio.available()[0]==home and radio.nearby[home]==100,"advertised coverage and ordering")
	var hidden: Array = radio.available(true)
	check.call(hidden.size()>0 and not radio.available().has(hidden[0]) and w.command("recon hidden").contains(radio.aps[hidden[0]].ssid),"hidden networks require separate discovery")
	check.call(n.join_wifi(secured,"wrong").contains("Incorrect") and radio.joined==home,"failed authentication preserves connection")
	var session = n.request(n.player,radio.domains[name],"bulletin")
	var local := w.command("recon local")
	check.call(n.join_wifi(guest)=="Connecting" and session.state=="interrupted" and not n.online(n.player),"switch interrupts existing sessions")
	w.advance(1)
	check.call(radio.joined==guest and radio.internet(n) and w.command("ip addr").contains(radio.leases[guest]) and w.command("route").contains(radio.gateway()) and w.command("recon local")!=local,"guest DHCP, routes and discovery")
	w.command("probe "+name)
	w.command("recon public")
	check.call(w.command("hosts").contains("443 TCP HTTPS"),"discovery preserves inspection")
	n.join_wifi(offline)
	w.advance(1)
	check.call(radio.status(n)=="No internet" and w.command("ping "+radio.gateway()).contains("Reachable") and not w.command("recon public").contains(name),"local access without internet")
	n.disconnect_wifi()
	check.call(radio.status(n)=="Disconnected" and not w.command("recon local").contains("Router"),"disconnect clears live visibility")
	n.join_wifi(secured,radio.keys[secured])
	w.advance(1)
	check.call(radio.joined==secured and radio.profiles.has(secured),"game password and profile")
	w.command("training start")
	n.objective("manager")
	w.command("ip addr")
	w.command("training pause")
	w.command("route")
	var copy := World.new(2)
	check.call(w.save_slot(SLOT) and copy.load_slot(SLOT) and copy.network.wifi.snapshot()==radio.snapshot() and radio.lesson==2,"wireless and paused training round trip")
	n.disconnect_wifi()
	radio.relocate(Vector3(9000,0,9000))
	check.call(radio.available().is_empty() and n.join_wifi(home)=="Network unavailable","out of range")

static func run(check: Callable):
	wireless(check)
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
	var prior: Dictionary = n.observations.duplicate(true)
	w.command("recon")
	check.call(n.observations==prior,"opening selector does not discover hosts")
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
	check.call(w.command("nethelp guided").contains("guided") and w.command("resolve unknown").contains("LESSON") and w.command("nethelp unassisted").contains("unassisted") and w.command("resolve unknown")=="No record or reply.","network: assistance")
	check.call(w.save_slot(SLOT) and copy.load_slot(SLOT) and copy.network.disabled.has(service) and copy.command("hosts")==seen and copy.network.sessions.is_empty() and copy.network.events.back().outcome=="interrupted","network: persistent state and session termination")
	var good := w.snapshot()
	var held := JSON.stringify(copy.snapshot())
	for kind in ["lease","membership","lesson","address","binding","rule","log","observation","session"]:
		var broken = good.duplicate(true)
		var net = broken.network
		match kind:
			"lease": net.wifi.leases[n.wifi.home] = "invalid"
			"membership": net.wifi.joined = "missing"
			"lesson": net.wifi.lesson = 9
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
