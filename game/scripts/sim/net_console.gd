extends RefCounted
const ALIAS = {"ipconfig":"netinfo","route":"routes","ping":"reach","nslookup":"resolve","netstat":"connections"}
const PORT = {"bulletin":"443 TCP HTTPS","mail":"25 TCP SMTP","files":"445 TCP SMB","directory":"389 TCP LDAP","notes":"80 TCP HTTP"}
const MANUAL = {
	"netinfo":"Your IPv4 address identifies your laptop on this network. Use ip addr or ipconfig.",
	"routes":"The default gateway forwards traffic beyond your local subnet. Firewalls still control access.",
	"resolve":"DNS translates a domain name into an IP address. Use resolve NAME or nslookup NAME.",
	"reach":"Use ping NAME or reach IP to request a reply. Latency is the round-trip delay.",
	"recon":"Choose local, hidden, known or public. In Terminal, recon alone opens the selector.",
	"probe":"Use probe IP to see advertised ports. A service can require a login even if it replies.",
	"hosts":"Last observations may be stale. Repeat probe to refresh a service.",
	"connections":"Local connections and bandwidth. Close a session with unlink NUMBER.",
	"netlog":"Recent local events only. No reply can mean a network or service is unavailable.",
	"link":"Use link NAME https or link NAME smtp to request a session. No login is performed.",
	"unlink":"End a local session by number, e.g. unlink 1.",
	"nethelp":"Choose guided, standard or unassisted. Use training start for hands-on help.",
	"training":"training start | pause | resume | repeat | skip | exit | restart",
	"ip":"ip addr shows your interface. ip route shows how traffic leaves the network."}

static func stamp(seconds) -> String:
	return "Day %d, %02d:%02d" % [1+int(seconds/86400),int(seconds/3600)%24,int(seconds/60)%60]

static func lesson(net) -> String:
	var w = net.wifi
	if w.lesson<0 or w.mode!="guided" or w.paused:
		return ""
	if w.lesson==8:
		return "Training complete · use hosts to review observations or training restart to replay."
	var name := listing(net)
	var steps := [
		"Click the taskbar signal bars to open Network Manager. The SSID is a Wi-Fi name. Open needs no password. WPA2 needs a saved profile or a game password.",
		"Open Terminal and type ip addr. The hostname is your laptop’s name. Its IPv4 address identifies it among devices on the same local network.",
		"Type ip route. Local traffic stays on the subnet. Your gateway forwards other traffic. A firewall may still block it.",
		"DNS turns names into addresses. Try nslookup "+name,
		"Type recon. Select Public listings, then a host with Enter. Wi-Fi names identify networks. Hosts are devices or public endpoints.",
		"Choose Inspect services or type probe "+name+". Services answer requests. Different ports let one host offer several. A reply does not grant access.",
		"Try ping missing.example. DNS cannot find that name. No reply can mean an outage. Refused means the service declined. Check Wi-Fi, then DNS.",
		"Save an observation with probe "+name+" > ~/report.txt then read it with cat ~/report.txt. Use hosts to review past results. They can go stale."]
	if w.lesson>0 and not w.internet(net):
		return "Reconnect to your home Wi-Fi using the taskbar signal bars to continue."
	return "LESSON %d/8   %s" % [w.lesson+1,steps[w.lesson]]

static func listing(net) -> String:
	for domain in net.wifi.domains:
		if net.resolve(net.player,domain)!="":
			return domain
	return "a name from recon public"

static func training(net,action) -> String:
	var w = net.wifi
	match action:
		"pause": w.paused = true
		"exit": w.mode = "standard"
		"skip": w.lesson = mini(8,w.lesson+1)
		"repeat": w.lesson = maxi(0,w.lesson-1)
		"start","restart","resume":
			w.mode = "guided"
			w.paused = false
			if action!="resume" or w.lesson<0:
				w.lesson = 0
		_: return MANUAL.training
	return "Training "+action+" · "+MANUAL.training

static func symptom(state) -> String:
	return {"filtered":"No reply","timeout":"Timed out","unreachable":"No reply","disabled":"Disconnected",
		"unresolved":"DNS lookup failed","resolved":"DNS lookup succeeded","discovery":"Discovery started",
		"requested":"Connection requested","established":"Connection established","refused":"Connection refused"}.get(state,str(state).capitalize())

static func target(net,label) -> String:
	var w = net.wifi
	if label==w.leases[w.zone()] or label==net.registry.devices[net.interfaces[net.player].device].hostname:
		return net.interfaces[net.player].address
	var key: String = w.reverse.get(label,"")
	if key!="" and key!=net.interfaces[net.player].address and net.visible_target(net.player,key):
		return key
	if label.ends_with(".reed"):
		return ""
	return net.resolve(net.player,label.to_lower())

static func known(net,key) -> String:
	var e: Dictionary = net.observations[key]
	var age := "stale" if net.now-e.at>3600 else "recent"
	return "%s   %s   %s\n%s   %s   %s   %s\n%s" % [e.ip,e.host,e.category,stamp(e.at),age,e.source,symptom(e.state),"\n".join(e.services)]

static func choices(net,category: String) -> Array:
	var w = net.wifi
	var rows := []
	if category=="known":
		for key in net.observations:
			var e = net.observations[key]
			rows.append([e.ip,e.category+"   "+e.host,key])
		return rows
	if category=="hidden":
		for id in w.available(true):
			if w.active(id):
				rows.append([w.aps[id].ssid,"Hidden Wi-Fi   %d%%   %s" % [w.nearby[id],w.aps[id].security],id])
		return rows
	if not net.online(net.player):
		return rows
	net.log_event(net.player,"","discovery")
	if category=="public":
		for domain in w.domains:
			var key: String = net.resolve(net.player,domain)
			if key!="" and net.evaluate(net.player,key).state=="reachable":
				net.inspect(net.player,key,false)
				rows.append([w.ips[key],"Public service   "+domain,key])
	elif category=="local":
		if not net.disabled.has("switch/"+w.zone()):
			rows.append([w.gateway(),"Router   Default gateway","router"])
		rows.append([w.leases[w.zone()],"This laptop",net.interfaces[net.player].address])
		for nic in net.members.get(w.zone(),[]):
			var key: String = net.interfaces[nic].address
			if nic!=net.player and net.evaluate(net.player,key).state=="reachable":
				net.inspect(net.player,key,false)
				rows.append([w.ips[key],"Local device   "+net.observations[key].host,key])
	return rows

static func render(net, op: String, args: Array) -> String:
	var src: String = net.player
	var w = net.wifi
	var lines := PackedStringArray()
	var hint: String = "" if w.mode=="unassisted" else " Check netinfo, then recon public."
	op = ALIAS.get(op,op)
	if op=="ip":
		if args[0] not in ["addr","route"]:
			return MANUAL.ip
		op = "routes" if args[0]=="route" else "netinfo"
	match op:
		"training": return training(net,args[0])
		"nethelp":
			if args:
				if args[0] not in ["guided","standard","unassisted"]:
					return MANUAL.nethelp
				w.mode = args[0]
				if w.mode=="guided" and w.lesson<0:
					w.lesson = 0
			return "NETWORK HELP   "+w.mode+"\n"+"  ".join(MANUAL.keys())+"\nUse man COMMAND for examples. "+MANUAL.training
		"hosts":
			for key in net.observations:
				lines.append(known(net,key))
		"netlog":
			for e in net.records_for(src):
				if e.src==src:
					var ip: String = w.ips.get(e.target,"")
					if e.target==net.interfaces[src].address:
						ip = "This laptop"
					elif e.outcome=="resolved" and net.publications.has(e.target):
						ip = w.domains.find_key(e.target)
					lines.append("%s   %-23s  %s" % [stamp(e.at),symptom(e.outcome),ip])
		"connections":
			for item in net.sessions.values():
				if item.src==src:
					lines.append("#%s  %s  %s  %s  %.2f Mbps  %s" % [item.id,w.address(net,item.target),PORT[item.kind],item.state,item.rate*0.008192,stamp(item.changed)])
		"unlink":
			var item = net.sessions.get(args[0])
			if item and item.src==src:
				net.transition(item,"closed","local")
				return "Closed."
			return "No such local connection."
		"recon":
			var category: String = args[0] if args else "public"
			if category not in ["local","public","known","hidden"]:
				return MANUAL.recon
			for row in choices(net,category):
				lines.append("%-18s  %s" % [row[0],row[1]])
			return category.to_upper()+"   "+stamp(net.now)+"\n"+("No results."+hint if lines.is_empty() else "\n".join(lines))
		_:
			if not net.online(src):
				return w.status(net)+" · wlan0  Wi-Fi"+hint
			var ip: String = w.leases[w.zone()]
			var gateway: String = w.gateway()
			match op:
				"netinfo":
					return "NETWORK INTERFACE   wlan0   Wi-Fi   "+w.status(net)+"\nHostname          "+net.registry.devices[net.interfaces[src].device].hostname+"\nSSID              "+w.aps[w.joined].ssid+"\nIPv4 (DHCP)       "+ip+"\nSubnet mask       255.255.255.0\nDefault gateway   "+gateway+"\nDNS server        "+gateway+"\nMAC address       "+w.mac+"\nSignal            %d%%    Link speed  %d Mbps" % [w.nearby[w.joined],w.speed()]
				"routes":
					return "DESTINATION         GATEWAY           INTERFACE   TYPE\n%-20s%-18s%s\n%-20s%-18s%s" % [w.zone_ip[w.zone()]+"0/24","On-link","wlan0       Local","0.0.0.0/0",gateway,"wlan0       Default" if w.internet(net) else "wlan0       Offline"]
			var key := target(net,args[0])
			if args[0]==gateway and op in ["reach","probe"]:
				return gateway+"   Router   "+("No reply" if net.disabled.has("switch/"+w.zone()) else "Reachable · DNS 53 UDP" if not net.disabled.has("resolver/"+w.zone()) else "Reachable")
			if key=="":
				net.log_event(src,"","unresolved")
				if args[0].is_valid_ip_address():
					return "No reply."+hint
				return "No record or reply."+hint
			if op=="resolve":
				net.log_event(src,key,"resolved")
				return "DNS   "+args[0]+"  →  "+w.address(net,key)
			if op=="link":
				var kind: String = {"https":"bulletin","smtp":"mail","http":"notes"}.get(args[1].to_lower(),args[1])
				var result: Dictionary = net.request(src,key,kind)
				return "#"+result.id+" connecting. Use connections." if result.state=="connecting" else symptom(result.state)+hint
			var report: String = net.inspect(src,key,op=="probe")
			return report+hint if report.begins_with("No ") else report
	if lines.is_empty():
		return "No local records."
	if op=="netlog":
		lines.insert(0,"TIME            EVENT                    DESTINATION")
	if op=="connections":
		lines.insert(0,"ID   DESTINATION    PORT / SERVICE    STATE    RATE    CHANGED")
		if w.mode!="unassisted":
			lines.append("Use unlink NUMBER to close a connection.")
	return "\n".join(lines)
