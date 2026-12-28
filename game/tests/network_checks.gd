extends RefCounted
const World = preload("../scripts/sim/world.gd")
const Wireless = preload("../scripts/sim/wireless.gd")
const SLOT = "user://phase23c-test.save"

static func write(data):
	var file := FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

## Waits until the network has a connected device that will answer a deauth.
static func victim(w, id) -> Dictionary:
	var r = w.network.wifi
	for attempt in 1440:
		for s in r.stations(id,w.seconds):
			if s.state!="asleep" and r.power(id)+s.offset>r.WEAK:
				return s
		w.advance(1)
	return {}

## The whole offline sequence, typed as terminal commands.
static func recover(w, id) -> String:
	var r = w.network.wifi
	if r.recovered(id)!="":
		return r.recovered(id)
	var ap: Dictionary = r.aps[id]
	var station := victim(w,id)
	var tools = r.tools
	for job in tools.jobs.keys():
		tools.stop(job)
	w.command("airmon-ng start wlan0")
	w.command("airodump-ng --bssid %s -c %d -w /tmp/c wlan0mon &" % [ap.bssid,ap.channel])
	var file: String = tools.jobs[tools.serial].file
	w.command("aireplay-ng --deauth 5 -a %s -c %s wlan0mon" % [ap.bssid,station.mac])
	w.advance(3.1)
	w.command("aircrack-ng -w /usr/share/wordlists/%s.txt %s &" % [r.secrets[id].list,file])
	w.advance(60)
	w.command("airmon-ng stop wlan0mon")
	return r.recovered(id)

static func workflow(check: Callable):
	var markets := true
	var viable := true
	for seed_id in 40:
		var sample := World.new(seed_id+1)
		sample.ensure_world([10,24,100][seed_id%3])
		var shops: Array = sample.registry.properties.values().filter(func(p): return p.type=="commercial")
		var r = sample.network.wifi
		markets = markets and shops.size()==1 and not r.aps.has(shops[0].id) and r.aps.values().all(func(a): return a.security=="WPA2")
		var open: Array = r.available().filter(func(x): return r.secrets[x].list!="" and r.power(x)+6>r.WEAK and r.stations(x,sample.seconds).any(func(s): return s.state!="asleep"))
		viable = viable and open.size()>=2
	check.call(markets,"one market per world, with no market Wi-Fi")
	check.call(viable,"two breakable networks with an awake device at the start (40 worlds)")
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
	var r = n.wifi
	var tools = r.tools
	var id: String = r.available().filter(func(x): return r.secrets[x].list!="")[0]
	var ap: Dictionary = r.aps[id]
	var words := "/usr/share/wordlists/universal.txt"
	var listed: Array = w.command("ls /usr/share/wordlists").split("\n",false)
	var entries: Array = w.command("cat "+words).strip_edges().split("\n",false)
	var unique := {}
	for entry in entries:
		unique[entry] = true
	check.call(listed==["universal.txt"] and entries.size()==Wireless.WORDLIST.size()*Wireless.WORDLIST_YEARS and unique.size()==entries.size() and entries.has(r.keys[id]),"air: one deduplicated universal word list is a real file")
	var wifi_man: String = w.command("man wifi")
	var manuals_ok: bool = wifi_man.contains("airmon-ng start wlan0") and wifi_man.contains(words) and wifi_man.contains("KEY NOT FOUND") and wifi_man.contains("MANAGING JOBS")
	var manual_texts: Array = [wifi_man]
	for tool in ["airmon-ng","airodump-ng","aireplay-ng","aircrack-ng"]:
		var text: String = w.command("man "+tool)
		manual_texts.append(text)
		manuals_ok = manuals_ok and text.contains("USAGE") and text.contains("FAILURE CONDITIONS AND RECOVERY")
	manuals_ok = manuals_ok and w.command("aircrack-ng --help")==w.command("man aircrack-ng")
	var guide: String = w.command("cat Documents/wifi-guide.txt")
	manual_texts.append(guide)
	var stale_list := false
	for text in manual_texts:
		if text.contains("Choose a list name") or text.contains("another listed") or text.contains("hint at"):
			stale_list = true
		for line in text.split("\n"):
			if line.contains("wordlists/") and not line.contains("universal.txt"):
				stale_list = true
	check.call(manuals_ok and not stale_list,"air: beginner manuals and canonical man wifi workflow")
	check.call(guide.contains("man wifi") and guide.contains(words),"air: field notes match the universal workflow")
	check.call(w.command("airodump-ng wlan0mon").contains("not in monitor mode") and w.command("aireplay-ng --deauth 5 -a %s wlan0mon" % ap.bssid).contains("not found"),"air: monitor mode required")
	check.call(w.command("airmon-ng start wlan0").contains("wlan0mon") and r.status(n)=="Monitor mode" and n.join_wifi(id,r.keys[id]).contains("monitor"),"air: monitor mode blocks Network Manager")
	w.command("airodump-ng wlan0mon")
	var hop: int = tools.foreground
	var table: String = tools.screen(n,hop)
	check.call(hop>0 and table.contains(ap.bssid) and table.contains(ap.ssid) and table.contains("STATION"),"air: live table")
	check.call(table.contains("Capture:") and table.contains("hopping") and table.contains("STATE") and table.contains("NOTE"),"air: live table shows capture status and station availability")
	check.call(not table.contains(r.keys[id]) and w.registry.people.values().all(func(p): return p.is_player or not table.contains(p.last+" ")),"air: table exposes no key or identity")
	check.call(w.command("airodump-ng wlan0mon").contains("busy") and w.command("jobs").contains("airodump-ng"),"air: one capture at a time")
	tools.stop(hop)
	var station := victim(w,id)
	var other: int = [1,6,11].filter(func(c): return c!=ap.channel)[0]
	w.command("airodump-ng -c %d wlan0mon &" % other)
	var mismatch: String = w.command("aireplay-ng --deauth 5 -a %s -c %s wlan0mon" % [ap.bssid,station.mac])
	check.call(mismatch.contains("but the AP uses channel") and mismatch.contains("Restart airodump-ng with -c %d" % ap.channel),"air: channel mismatch diagnosed")
	w.command("kill %"+str(tools.serial))
	w.command("airodump-ng --bssid %s -c %d wlan0mon &" % [ap.bssid,ap.channel])
	var no_file: String = w.command("aireplay-ng --deauth 5 -a %s -c %s wlan0mon" % [ap.bssid,station.mac])
	check.call(no_file.contains("Reconnect pulse accepted") and no_file.contains("no output file"),"air: pulse warns when capture has no output file")
	tools.pending.clear()
	w.command("kill %"+str(tools.serial))
	w.command("airodump-ng --bssid %s -c %d -w cap wlan0mon &" % [ap.bssid,ap.channel])
	var file := "cap-01.cap"
	var expected_note: String = "active - answers pulse" if station.state=="busy" else "idle - target with -c"
	var capture_screen: String = tools.screen(n,tools.serial)
	check.call(capture_screen.contains("Capture:") and capture_screen.contains(file) and capture_screen.contains("waiting for access echo") and capture_screen.contains(station.mac) and capture_screen.contains(station.state) and capture_screen.contains(expected_note),"air: live capture shows progress and station state")
	check.call(w.command("cat "+file).begins_with("REEDCAP") and w.command("aircrack-ng -w %s %s" % [words,file]).contains("no ECHO"),"air: capture without handshake")
	var absent: String = w.command("aireplay-ng --deauth 5 -a %s -c 00:00:00:00:00:00 wlan0mon" % ap.bssid)
	check.call(absent.contains("0| 0 ACKs") and absent.contains("not currently connected") and tools.pending.is_empty(),"air: absent station gives no ACKs and a reason")
	w.command("aireplay-ng --deauth 5 -a %s -c %s wlan0mon" % [ap.bssid,station.mac])
	w.paused = true
	w.advance(10)
	check.call(not w.command("cat "+file).contains("ECHO"),"air: nothing happens while paused")
	w.paused = false
	w.advance(4)
	check.call(w.command("cat "+file).contains("ECHO "+ap.bssid) and tools.feed.any(func(m): return m.contains("Access echo")),"air: handshake saved to capture")
	check.call(tools.screen(n,tools.serial).contains("access echo recorded for "+ap.bssid),"air: live capture reports recorded access echo")
	check.call(w.command("aircrack-ng "+file).contains("(1 handshake)"),"air: inspect capture")
	w.command("echo wrong1234 > mine.txt")
	w.command("aircrack-ng -w mine.txt "+file+" &")
	w.advance(1)
	check.call(r.recovered(id)=="" and tools.feed.back().contains("KEY NOT FOUND"),"air: wrong list fails")
	w.command("echo \"REEDCAP 1\" > fake.cap")
	w.command("echo NET %s %d x >> fake.cap" % [ap.bssid,ap.channel])
	w.command("echo ECHO %s aa invalid >> fake.cap" % ap.bssid)
	w.command("echo forged1999 > forged.txt")
	var forged := w.command("aircrack-ng -w forged.txt fake.cap &")
	w.advance(1)
	check.call(forged.contains("No recorded Reed access echo") and r.recovered(id)=="" and r.solved.is_empty(),"air: forged capture grants nothing")
	w.command("airmon-ng stop wlan0mon")
	check.call(not tools.monitor and w.command("jobs")=="","air: monitor stop ends capture")
	w.command("cp "+file+" /tmp/kept.cap")
	var restored := World.new(0)
	var loaded := w.save_slot(SLOT) and restored.load_slot(SLOT)
	if loaded:
		restored.command("echo %s > /tmp/custom.txt" % r.keys[id])
		restored.command("aircrack-ng -w /tmp/custom.txt /tmp/kept.cap")
		restored.advance(1)
	check.call(loaded and restored.network.wifi.recovered(id)==r.keys[id],"air: recorded echo remains usable after reload with a custom word list")
	DirAccess.remove_absolute(SLOT)
	w.command("aircrack-ng -w %s /tmp/kept.cap" % words)
	var job: int = tools.foreground
	w.advance(0.5)
	check.call(job>0 and tools.screen(n,job).contains("keys tested") and tools.screen(n,job).contains("Current passphrase"),"air: progress output")
	w.advance(60)
	check.call(r.recovered(id)==r.keys[id] and tools.foreground==0 and tools.feed.back().contains("KEY FOUND! [ %s ]" % r.keys[id]),"air: copied capture cracked offline")
	n.join_wifi(id,r.keys[id])
	w.advance(1)
	check.call(r.internet(n) and w.command("ping "+r.domains.keys()[0]).contains("Reachable"),"air: offline to online")
	var passive := false
	for seed_id in 10:
		var sample := World.new(seed_id+1)
		sample.ensure_world()
		var s = sample.network.wifi
		for x in s.available():
			sample.command("airmon-ng start wlan0")
			sample.command("airodump-ng -c %d -w /tmp/p wlan0mon &" % s.aps[x].channel)
			for minute in 1440:
				sample.advance(1)
				if s.tools.feed.any(func(m): return m.contains("Access echo")):
					passive = true
					break
			sample.command("airmon-ng stop wlan0mon")
			if passive:
				break
		if passive:
			break
	check.call(passive,"air: passive handshake when a device arrives home")
	var hidden_checked := false
	var hidden_ok := false
	for seed_id in 60:
		var sample := World.new(seed_id+1)
		sample.ensure_world()
		var s = sample.network.wifi
		var candidates: Array = s.nearby.keys().filter(func(x): return s.aps[x].hidden and s.secrets[x].list!="" and s.power(x)+6>s.WEAK)
		for hid in candidates:
			if s.available().has(hid) or victim(sample,hid).is_empty():
				continue
			hidden_checked = true
			var hidden_key: String = recover(sample,hid)
			if hidden_key!="":
				sample.network.join_wifi(hid,hidden_key)
				sample.advance(1)
				hidden_ok = s.available().has(hid) and s.solved.has(hid) and s.joined==hid and s.internet(sample.network)
			break
		if hidden_checked:
			break
	check.call(hidden_checked and hidden_ok,"air: recovered hidden network appears in Network Manager and connects")
	var strong: Array = r.available().filter(func(x): return r.secrets[x].list=="")
	check.call(not strong.is_empty() and r.keys[strong[0]].length()==16,"air: some networks resist word lists")
	var solvable := true
	for seed_id in 15:
		var sample := World.new(seed_id+100)
		sample.ensure_world()
		var s = sample.network.wifi
		for x in s.available().filter(func(a): return s.secrets[a].list!="" and s.power(a)+6>s.WEAK):
			solvable = solvable and recover(sample,x)==s.keys[x]
	check.call(solvable,"air: every breakable network in 15 worlds can be opened by commands")

static func wireless(check: Callable):
	workflow(check)
	var valid := true
	for seed_id in 20:
		var sample := World.new(seed_id+1)
		sample.ensure_world()
		var r = sample.network.wifi
		valid = valid and r.available().any(func(id): return r.secrets[id].list!="" and r.power(id)+6>r.WEAK)
	check.call(valid,"generated worlds have viable protected neighbors without free internet")
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
	var r = n.wifi
	var name: String = r.domains.keys()[0]
	check.call(not r.aps.has(r.home) and r.profiles.is_empty() and not n.online(n.player) and n.resolve(n.player,name)=="","offline start")
	var targets = r.available().filter(func(id): return r.secrets[id].list!="" and r.power(id)+6>r.WEAK)
	var a = targets[0]
	var key: String = recover(w,a)
	# Monitor mode drops Wi-Fi, so gather the second key before connecting.
	var second: String = recover(w,targets[1])
	check.call(n.join_wifi(a,"wrong").contains("Incorrect") and not r.profiles.has(a) and r.joined=="","incorrect password")
	check.call(key!="" and n.join_wifi(a,key)=="Connecting","recovered credential accepted")
	w.advance(1)
	check.call(r.internet(n) and w.command("ping "+name).contains("Reachable") and w.command("ip addr").contains(r.leases[a]),"online with lease and route")
	var session = n.request(n.player,r.domains[name],"bulletin")
	var b = targets[1]
	check.call(n.join_wifi(b,key+"x").contains("Incorrect") and r.joined==a,"failed switch preserves association")
	n.join_wifi(b,second)
	w.advance(1)
	check.call(session.state=="interrupted" and r.joined==b and r.internet(n) and w.command("route").contains(r.gateway()),"switch updates route and interrupts sessions")
	n.disconnect_wifi()
	check.call(not n.online(n.player) and n.join_wifi(a)=="Connecting","disconnect and reconnect saved profile")
	w.advance(1)
	var copy := World.new(2)
	check.call(w.save_slot(SLOT) and copy.load_slot(SLOT) and copy.network.wifi.snapshot()==r.snapshot() and copy.network.wifi.internet(copy.network),"current save preserves keys and connectivity")
	DirAccess.remove_absolute(SLOT)

static func run(check: Callable):
	wireless(check)
	var w := World.new(37)
	w.ensure_world()
	var n = w.network
	var target_id = n.wifi.available().filter(func(id): return n.wifi.secrets[id].list!="")[0]
	n.join_wifi(target_id,recover(w,target_id))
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
	for kind in ["lease","membership","solved","address","binding","rule","log","observation","session"]:
		var broken = good.duplicate(true)
		var net = broken.network
		match kind:
			"lease": net.wifi.leases[n.wifi.home] = "invalid"
			"membership": net.wifi.joined = "missing"
			"solved": net.wifi.solved["missing"] = true
			"address": net.fabric.interfaces[src].address = vault
			"binding": net.fabric.services[service].interface = src
			"rule": net.disabled["rule/unknown"] = true
			"log": net.events[0].src = "missing"
			"observation": net.seen[target].services = ["private"]
			"session": net.open = [["missing",target,service]]
		write(broken)
		check.call(not copy.load_slot(SLOT) and JSON.stringify(copy.snapshot())==held,"network: atomic rejection "+kind)
	var old_host := good.duplicate(true)
	var local_token: String = n.interfaces[src].address
	old_host.network.seen[local_token] = {"at":int(n.now),"state":"reachable","source":"reach","services":[],
		"ip":n.wifi.address(n,local_token),"host":"reed-0037","category":"Local device"}
	old_host.device.hostname = "reed-0037"
	old_host.world.devices[old_host.device.id].hostname = "reed-0037"
	old_host.computers[old_host.device.id].nodes["/etc/hostname"].text = "reed-0037"
	old_host.computers[old_host.device.id].nodes["/var/log/boot"].text = "Reed OS 1.0 • reed-0037"
	for key in old_host.network.fabric.names.keys():
		if key.ends_with("/gem-0037"):
			old_host.network.fabric.names[key.left(key.length()-"gem-0037".length())+"reed-0037"] = old_host.network.fabric.names[key]
			old_host.network.fabric.names.erase(key)
	write(old_host)
	check.call(copy.load_slot(SLOT) and copy.device.hostname=="gem-0037"
		and copy.registry.devices[copy.device.id].hostname=="gem-0037"
		and copy.command("hostname")=="gem-0037"
		and copy.command("hosts").contains("gem-0037") and not copy.command("hosts").contains("reed-0037")
		and copy.computer().nodes["/etc/hostname"].text=="gem-0037"
		and copy.computer().nodes["/var/log/boot"].text=="GemOS 1.0 • gem-0037"
		and copy.network.blueprint()==n.blueprint(),"v6 legacy hostname migrated")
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
