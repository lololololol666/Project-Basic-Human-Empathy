extends RefCounted
## Wireless survey jobs operate on Reed simulation state and virtual files.

const MANUAL := {
	"reed-radio":"usage: reed-radio [start|stop <interface>] [channel]\n\nWith no arguments, lists wireless interfaces. 'start wlan0' creates the monitor interface reed-monitor and drops any Wi-Fi connection. 'stop reed-monitor' returns the card to normal use.",
	"reed-survey":"usage: reed-survey [--network <AP>] [--channel <channel>] [--output <prefix>] reed-monitor [&]\n\nLive table of access points and stations. Without --channel the card hops between channels and cannot record a handshake.\n  --output prefix   write prefix-01.cap and prefix-01.csv\n  --network AP  show one network only\n  &           run in the background\nCtrl+C stops. Ctrl+Z moves it to the background (jobs, fg, kill %N).\nPWR is signal in dBm: closer to 0 is stronger. A station appears while its device is connected.",
	"reed-pulse":"usage: reed-pulse --burst <count> --network <AP> [--station <station>] reed-monitor\n\nSends an in-game pulse. A device that responds reconnects and emits an access echo. 'ACKs' shows how many frames the device answered. The card must be on the network's channel. Sleeping or weak devices may not answer.",
	"reed-analyse":"usage: reed-analyse [--list <wordlist>] [--network-id <AP>] <file.cap> [&]\n\nWithout --list, lists the networks in a capture. With --list, compares entries against the fictional key for a recorded echo. A passphrase that is not in the list is not found.\nLists are in /usr/share/wordlists. Network names often hint at which one fits. You can also write your own.\n\nTypical sequence:\n  reed-radio start wlan0\n  reed-survey reed-monitor\n  reed-survey --network AP --channel CH --output cap reed-monitor &\n  reed-pulse --burst 5 --network AP --station STATION reed-monitor\n  reed-analyse --list /usr/share/wordlists/NAME.txt cap-01.cap\n  reed-radio stop reed-monitor\nThen join with Network Manager.",
	"jobs":"usage: jobs\nLists background tools.", "fg":"usage: fg [%N]\nBrings a background tool to the screen.",
	"kill":"usage: kill %N\nStops a background tool."}
const RECONNECT := 180.0
const WEAK := -77

var monitor := false
var channel := 1
var jobs := {}
var serial := 0
var foreground := 0
var pending := []
var feed: Array[String] = []
var error := ""

func _fail(message: String) -> String:
	error = message
	return message

func _say(message: String):
	feed.append(message)
	if feed.size()>30:
		feed.pop_front()

func _capture() -> Dictionary:
	for job in jobs.values():
		if job.kind=="airodump":
			return job
	return {}

func run(pc, session: Dictionary, op: String, args: Array) -> String:
	error = ""
	var net = pc.network
	var w = net.wifi
	if args.has("--help"):
		return MANUAL[op]
	var background: bool = not args.is_empty() and args.back()=="&"
	if background:
		args = args.slice(0,-1)
	match op:
		"reed-radio": return _airmon(net,w,args)
		"reed-survey": return _airodump(pc,session,w,args,background)
		"reed-pulse": return _aireplay(net,w,args)
		"reed-analyse": return _aircrack(pc,session,w,args,background)
		"jobs":
			var rows := PackedStringArray()
			for id in jobs:
				rows.append("[%d]  Running    %s" % [id,jobs[id].line])
			return "\n".join(rows)
	var id: int = int(str(args[0]).trim_prefix("%")) if args else (jobs.keys().back() if jobs else 0)
	if not jobs.has(id):
		return _fail("bash: %s: no such job" % op)
	if op=="fg":
		foreground = id
		return ""
	stop(id)
	return "[%d]+  Terminated" % id

func _airmon(net, w, args: Array) -> String:
	if args.is_empty():
		return "PHY     Interface    Driver      Chipset\n\nphy0    %-12s reedwl      Reed Tier 1 wireless" % ("reed-monitor" if monitor else "wlan0")
	if args.size()>=2 and args[0]=="start" and args[1]=="wlan0":
		if monitor:
			return _fail("monitor mode already enabled on reed-monitor")
		if args.size()>2:
			if not args[2].is_valid_int() or int(args[2])<1 or int(args[2])>13:
				return _fail("invalid channel")
			channel = int(args[2])
		if w.joined!="":
			net.disconnect_wifi()
		w.pending = ""
		monitor = true
		return "PHY     Interface    Driver      Chipset\n\nphy0    wlan0        reedwl      Reed Tier 1 wireless\n\n                (monitor mode enabled on reed-monitor)"
	if args.size()==2 and args[0]=="stop" and args[1]=="reed-monitor" and monitor:
		for id in jobs.keys():
			if jobs[id].kind=="airodump":
				stop(id)
		pending.clear()
		monitor = false
		return "PHY     Interface    Driver      Chipset\n\nphy0    wlan0        reedwl      (monitor mode disabled)"
	return _fail(MANUAL["reed-radio"])

## Splits "-x value" options from the rest. Returns {} on a bad command line.
func _options(args: Array, known: Array) -> Dictionary:
	var found := {"rest":[]}
	var i := 0
	while i<args.size():
		if args[i] in known:
			if i+1>=args.size():
				return {}
			found[args[i]] = args[i+1]
			i += 2
		elif str(args[i]).begins_with("-"):
			return {}
		else:
			found.rest.append(args[i])
			i += 1
	return found

func _airodump(pc, session: Dictionary, w, args: Array, background: bool) -> String:
	var o := _options(args,["--network","--channel","--output"])
	if o.is_empty() or o.rest.size()!=1:
		return _fail(MANUAL["reed-survey"])
	if o.rest[0]!="reed-monitor" or not monitor:
		return _fail("Interface %s is not in monitor mode. Try: reed-radio start wlan0" % o.rest[0])
	if not _capture().is_empty():
		return _fail("Reed radio busy (reed-survey is already running)")
	var job := {"kind":"airodump","line":"reed-survey "+" ".join(args),"start":pc.now,"pc":weakref(pc),
		"bssid":"","channel":0,"file":"","shake":"","present":{},"checked":pc.now}
	if o.has("--network"):
		if str(o["--network"]).split(":").size()!=6:
			return _fail("\"%s\" is not a valid BSSID" % o["--network"])
		job.bssid = o["--network"].to_upper()
	if o.has("--channel"):
		if not o["--channel"].is_valid_int() or int(o["--channel"])<1 or int(o["--channel"])>13:
			return _fail("invalid channel")
		job.channel = int(o["--channel"])
		channel = job.channel
	if o.has("--output"):
		var number := 1
		var path := ""
		while path=="" or pc.nodes.has(path):
			path = pc.resolve("%s-%02d.cap" % [o["--output"],number],session.cwd,true)
			if path=="":
				return _fail("Could not create capture file: "+pc.error)
			number += 1
		job.file = path
		var text := "REEDCAP 1\n"
		for id in _visible(w,job):
			text += "NET %s %d %s\n" % [w.aps[id].bssid,w.aps[id].channel,w.aps[id].ssid]
		var problem: String = pc.write(path,text)
		if problem!="":
			return _fail("Could not create capture file: "+problem)
	for id in _visible(w,job):
		job.present[id] = w.stations(id,pc.now).map(func(s): return s.mac)
	serial += 1
	jobs[serial] = job
	if background:
		return "[%d] running in background%s" % [serial,("   writing "+job.file) if job.file else ""]
	foreground = serial
	return ""

func _visible(w, job: Dictionary) -> Array:
	var found: Array = w.nearby.keys().filter(func(id):
		return w.active(id) and (job.bssid=="" or w.aps[id].bssid==job.bssid) and (job.channel==0 or w.aps[id].channel==job.channel))
	found.sort_custom(func(a,b): return w.nearby[a]>w.nearby[b])
	return found

func _aireplay(net, w, args: Array) -> String:
	var o := _options(args,["--burst","--network","--station"])
	if o.is_empty() or o.rest!=["reed-monitor"] or not o.has("--network") or not o.has("--burst"):
		return _fail(MANUAL["reed-pulse"])
	if not monitor:
		return _fail("Interface reed-monitor not found. Try: reed-radio start wlan0")
	var count: String = o["--burst"]
	if not count.is_valid_int() or int(count)<1 or int(count)>64:
		return _fail("Deauth count must be 1-64.")
	var id: String = w.by_bssid(o["--network"])
	var job := _capture()
	var on: int = job.channel if job and job.channel else channel
	if job and job.channel==0:
		on = 1+int((net.now-job.start)/60)%11
	var clock := "%02d:%02d:%02d" % [int(net.now/3600)%24,int(net.now/60)%60,int(net.now)%60]
	var waiting := "%s  Waiting for beacon frame (BSSID: %s) on channel %d" % [clock,str(o["--network"]).to_upper(),on]
	if id=="" or not w.active(id):
		return _fail(waiting+"\n"+clock+"  No such BSSID available.")
	if w.aps[id].channel!=on:
		return _fail(waiting+"\n%s  reed-monitor is on channel %d, but the AP uses channel %d" % [clock,on,w.aps[id].channel])
	var present: Array = w.stations(id,net.now)
	var wanted: String = str(o.get("--station","")).to_upper()
	var lines := PackedStringArray([waiting])
	if wanted=="":
		lines.append("Select a station for a focused game pulse.")
	else:
		present = present.filter(func(s): return s.mac==wanted)
		if present.is_empty():
			# Frames go out, but nothing is there to answer them.
			lines.append("%s  Simulated pulse. Station: [%s] [ 0| 0 ACKs]" % [clock,wanted])
			return "\n".join(lines)
	for s in present:
		var power: int = w.power(id)+s.offset
		var acks := 0 if s.state=="asleep" else (58 if power>WEAK else 9)
		if wanted!="":
			lines.append("%s  Simulated pulse. Station: [%s] [%2d|%2d ACKs]" % [clock,s.mac,acks,mini(63,acks+3) if acks else 0])
		# A broadcast only reaches devices that are actively listening.
		if acks>=40 and (wanted!="" or (s.state=="busy" and int(count)>=5)):
			pending.append({"ap":id,"mac":s.mac,"due":net.now+RECONNECT})
	if wanted=="":
		lines.append("%s  Simulated area pulse. Network: [%s]" % [clock,w.aps[id].bssid])
	return "\n".join(lines)

static func receipt(world_seed: int, bssid: String, station: String) -> String:
	return ("%d/echo/%s/%s" % [world_seed,bssid,station]).sha256_text().left(32)

## A device just (re)joined network id. Record it if the card can hear it.
func _handshake(w, id: String, station: String, power: int):
	var job := _capture()
	if job.is_empty() or job.channel!=w.aps[id].channel or not _visible(w,job).has(id) or power<=WEAK:
		return
	var bssid: String = w.aps[id].bssid
	job.shake = bssid
	_say("[ reed-survey ] Access echo: "+bssid)
	var pc = job.pc.get_ref()
	if pc and job.file!="" and pc.nodes.has(job.file):
		var text: String = pc.read(job.file)
		if pc.error!="":
			return
		if not text.contains("NET "+bssid+" "):
			text += "NET %s %d %s\n" % [bssid,w.aps[id].channel,w.aps[id].ssid]
		var problem: String = pc.write(job.file,text+"ECHO %s %s %s\n" % [bssid,station,receipt(w.registry.meta.seed,bssid,station)])
		if problem!="":
			_say("[ reed-survey ] write failed: "+problem)
		else:
			w.echoes.get_or_add(id,{})[station] = true

func tick(net, now: float):
	var w = net.wifi
	for item in pending.duplicate():
		if now<item.due:
			continue
		pending.erase(item)
		for s in w.stations(item.ap,now):
			if s.mac==item.mac and w.active(item.ap):
				_handshake(w,item.ap,s.mac,w.power(item.ap)+s.offset)
	var job := _capture()
	if job and now-job.checked>=60:
		job.checked = now
		# Passive capture: a device arriving home shakes hands on its own.
		for id in _visible(w,job):
			var before: Array = job.present.get(id,[])
			var after := []
			for s in w.stations(id,now):
				after.append(s.mac)
				if job.present.has(id) and not before.has(s.mac):
					_handshake(w,id,s.mac,w.power(id)+s.offset)
			job.present[id] = after
		screen_dump(net,job)
	for id in jobs.keys():
		if jobs[id].kind=="aircrack":
			_advance(w,id,now)

func _parse_cap(text: String) -> Dictionary:
	var found := {}
	if not text.begins_with("REEDCAP 1\n"):
		return found
	for row in text.split("\n",false):
		var part := row.split(" ",false)
		if part.size()>=4 and part[0]=="NET":
			found.get_or_add(part[1],{"ssid":"","shakes":[]}).ssid = " ".join(part.slice(3))
		elif part.size()==4 and part[0]=="ECHO":
			found.get_or_add(part[1],{"ssid":"","shakes":[]}).shakes.append([part[2],part[3]])
	return found

func _aircrack(pc, session: Dictionary, w, args: Array, background: bool) -> String:
	var o := _options(args,["--list","--network-id"])
	if o.is_empty() or o.rest.size()!=1:
		return _fail(MANUAL["reed-analyse"])
	var path: String = pc.resolve(o.rest[0],session.cwd)
	var text: String = pc.read(path) if path!="" else ""
	if pc.error!="":
		return _fail("Opening %s failed: %s" % [o.rest[0],pc.error])
	var found := _parse_cap(text)
	if found.is_empty():
		return _fail("Reading packets, please wait...\nNo networks found, exiting.")
	if not o.has("--list"):
		var rows := PackedStringArray(["Reading packets, please wait...","","   #  BSSID              ESSID                     Encryption",""])
		var n := 0
		for bssid in found:
			n += 1
			rows.append("%4d  %s  %-24s  WPA (%d handshake)" % [n,bssid,found[bssid].ssid,found[bssid].shakes.size()])
		return "\n".join(rows)
	var bssid: String = str(o.get("--network-id","")).to_upper()
	if bssid=="":
		var ready: Array = found.keys().filter(func(k): return not found[k].shakes.is_empty())
		if ready.size()>1:
			return _fail("Several networks have handshakes. Choose one with --network-id.")
		bssid = ready[0] if ready else found.keys()[0]
	if not found.has(bssid):
		return _fail("No matching network in this capture.")
	if found[bssid].shakes.is_empty():
		return _fail("Packets contained no ECHO data; unable to process this AP.")
	var ap: String = w.by_bssid(bssid)
	var authentic: bool = found[bssid].shakes.any(func(row):
		return w.echoes.get(ap,{}).has(row[0]) and row[1]==receipt(w.registry.meta.seed,bssid,row[0]))
	if not authentic:
		return _fail("No recorded Reed access echo in this file.")
	var list: String = pc.resolve(o["--list"],session.cwd)
	var words: String = pc.read(list) if list!="" else ""
	if pc.error!="" or words.strip_edges()=="":
		return _fail("ERROR: Opening dictionary %s failed (%s)" % [o["--list"],pc.error if pc.error else "empty file"])
	serial += 1
	jobs[serial] = {"kind":"aircrack","line":"reed-analyse "+" ".join(args),"start":pc.now,"bssid":bssid,
		"words":words.split("\n",false),"index":0}
	if background:
		return "[%d] running in background" % serial
	foreground = serial
	return ""

## One key per game second on a Tier 1 laptop (60 a second on screen).
func _advance(w, id: int, now: float):
	var job: Dictionary = jobs[id]
	var limit := mini(job.words.size(),int(now-job.start))
	while job.index<limit:
		var word: String = job.words[job.index]
		job.index += 1
		var ap: String = w.by_bssid(job.bssid)
		if ap!="" and w.keys[ap]==word and not w.secrets[ap].list.is_empty():
			w.solved[ap] = true
			_finish(id,"                         KEY FOUND! [ %s ]" % word)
			return
	if job.index>=job.words.size():
		_finish(id,"KEY NOT FOUND\n%d keys tested. The passphrase is not in this word list." % job.index)

func _finish(id: int, result: String):
	_say(screen_crack(jobs[id])+"\n"+result)
	jobs.erase(id)
	if foreground==id:
		foreground = 0

func stop(id: int):
	var job: Dictionary = jobs.get(id,{})
	if job.get("kind")=="airodump" and job.file!="":
		var pc = job.pc.get_ref()
		if pc:
			pc.write(job.file.trim_suffix(".cap")+".csv",job.get("table",""))
	jobs.erase(id)
	if foreground==id:
		foreground = 0

## Text of the live screen for a job.
func screen(net, id: int) -> String:
	var job: Dictionary = jobs.get(id,{})
	if job.is_empty():
		return ""
	return screen_crack(job) if job.kind=="aircrack" else screen_dump(net,job)

func screen_crack(job: Dictionary) -> String:
	var word: String = job.words[maxi(0,job.index-1)]
	var total: int = job.words.size()
	var seconds := int(job.index/60.0)
	return "                               Reed Wireless (Reed simulation)\n\n      [00:%02d:%02d] %d/%d keys tested (0.06 k/s)\n\n      Time left: %d seconds%s%5.2f%%\n\n                          Current passphrase: %s" % [
		seconds/60,seconds%60,job.index,total,ceili((total-job.index)/60.0)," ".repeat(28),100.0*job.index/total,
		word]

func screen_dump(net, job: Dictionary) -> String:
	var w = net.wifi
	var elapsed := int(net.now-job.start)
	var on: int = job.channel if job.channel else 1+int(elapsed/60)%11
	var head := " CH %2d ][ Elapsed: %d s ][ Day %d %02d:%02d" % [on,elapsed/60,1+int(net.now/86400),int(net.now/3600)%24,int(net.now/60)%60]
	if job.shake:
		head += " ][ Access echo: "+job.shake
	var rows := PackedStringArray([head,""," BSSID              PWR  Beacons  #Data  CH   MB   ENC  CIPHER AUTH ESSID",""])
	var clients := PackedStringArray()
	for id in _visible(w,job):
		var ap: Dictionary = w.aps[id]
		var data := 0
		for s in w.stations(id,net.now):
			var rate: int = {"busy":7,"idle":1,"asleep":0}[s.state]
			var frames: int = 2+elapsed*rate/60
			data += frames*rate/8
			clients.append(" %s  %s  %4d   54e- 1e %6d %7d" % [ap.bssid,s.mac,w.power(id)+s.offset,0 if w.power(id)+s.offset>WEAK else 12,frames])
		rows.append(" %s  %3d  %7d  %5d  %2d  130   WPA2 CCMP   PSK  %s" % [ap.bssid,w.power(id),2+elapsed/6,data,ap.channel,"<length:  0>" if ap.hidden else ap.ssid])
	rows.append_array(PackedStringArray([""," BSSID              STATION            PWR   Rate    Lost   Frames",""]))
	rows.append_array(clients)
	job.table = "\n".join(rows)
	return job.table
