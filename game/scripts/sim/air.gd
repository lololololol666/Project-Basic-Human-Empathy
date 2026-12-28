extends RefCounted
## Wireless survey jobs operate on Reed simulation state and virtual files.

const WIFI_MANUAL := """WIFI WORKFLOW (game simulation)

Goal: recover a nearby network's passphrase, then connect with Network Manager.
Every address, signal, passphrase and capture is fictional game state.

BEFORE YOU START
- Use Terminal on the laptop. A new game starts offline.
- Keep the game unpaused: jobs and reconnect delays use game time.
- Monitor mode disconnects Wi-Fi. Recover the passphrases you need before joining.

1. ENABLE MONITOR MODE
  airmon-ng start wlan0
Expected: "(monitor mode enabled on wlan0mon)".
If it reports monitor mode already enabled, run: airmon-ng stop wlan0mon

2. SURVEY NETWORKS AND STATIONS
  airodump-ng wlan0mon
Expected: a live AP table and a STATION table. For your target, copy BSSID and
CH from the AP table, then copy a STATION address for the same AP.
Press Ctrl+C to stop this survey and return to the shell.
The STATE and NOTE columns show whether a station can answer:
  busy or idle with strong STA PWR -> can answer a targeted pulse
  asleep or weak STA PWR -> cannot answer

3. RECORD A TARGET AND COLLECT AN ACCESS ECHO
Start a channel-locked background capture:
  airodump-ng --bssid BSSID -c CH -w neighbor wlan0mon &
Expected: "[1] running in background ... writing neighbor-01.cap".
The final & is required. Keep this capture running on the AP's channel.
Send a reconnect pulse to a station:
  aireplay-ng --deauth 5 -a BSSID -c STATION wlan0mon
Expected: about 58 ACKs, "Reconnect pulse accepted", and an access echo after
about 3 seconds of unpaused game time. The capture status changes to
"access echo recorded". Verify the capture with:
  aircrack-ng neighbor-01.cap
Expected: the network row shows "(1 handshake)".
If the pulse fails:
- 0 ACKs: the station is absent or asleep. Copy a current station address.
- 9 ACKs: STA PWR is too weak. Choose a stronger station or network.
- "but the AP uses channel N": restart the capture with -c N.
- No access echo: confirm the capture has -c CH and -w PREFIX, the station is
  awake, and the game is unpaused; read the warning printed by aireplay-ng.

4. RECOVER THE PASSPHRASE
  aircrack-ng -w /usr/share/wordlists/universal.txt neighbor-01.cap
Expected: a progress screen, then "KEY FOUND! [ passphrase ]".
If the capture has several handshakes, add -b BSSID.
If the result is "KEY NOT FOUND", the shipped universal list does not contain
this passphrase. Some stronger networks use passphrases outside the list; try
another network. You can also create a custom word list (one exact candidate
per line) and pass its path with -w.
If the result is "no ECHO data", the capture has no handshake: repeat step 3.

5. STOP MONITOR MODE AND CONNECT
  airmon-ng stop wlan0mon
Expected: "(monitor mode disabled)" and capture jobs stop.
Open Network Manager from the Wi-Fi icon, select the network and connect with
the recovered passphrase. A recovered hidden network becomes visible in the
list and can be selected normally.
Failures: "monitor mode" means step 5 is unfinished; "Incorrect password"
means the passphrase must match exactly, including capitalization.

MANAGING JOBS
  jobs          list background jobs as [N]
  fg %N         bring job N back to the screen
  kill %N       stop background job N
  Ctrl+C        stop the foreground live tool
  Ctrl+Z        return to the shell while keeping the live tool running
  man TOOL      details for airmon-ng, airodump-ng, aireplay-ng or aircrack-ng
Concise field notes are in Documents/wifi-guide.txt.
"""
const AIRMON_MANUAL := """NAME
  airmon-ng - switch the simulated Wi-Fi adapter between normal and monitor mode

USAGE
  airmon-ng
  airmon-ng start wlan0 [channel]
  airmon-ng stop wlan0mon

PREREQUISITES
  None. The laptop has one simulated wireless interface, wlan0.

ARGUMENTS
  (no arguments)      List the interface, driver and current mode.
  start wlan0         Enable monitor mode as wlan0mon and disconnect Wi-Fi.
  channel             Optional starting channel from 1 to 13.
  stop wlan0mon       Leave monitor mode and stop airodump-ng captures.

EXPECTED RESULT
  start: "(monitor mode enabled on wlan0mon)". Network Manager cannot connect
  until you run stop. stop: "(monitor mode disabled)".

FAILURE CONDITIONS AND RECOVERY
  "monitor mode already enabled": run airmon-ng stop wlan0mon first.
  "monitor mode is not enabled": run airmon-ng start wlan0 first.
  "invalid channel": use a whole number from 1 to 13.
  Network Manager says wlan0 is in monitor mode: run airmon-ng stop wlan0mon.
"""
const AIRODUMP_MANUAL := """NAME
  airodump-ng - survey simulated Wi-Fi and record virtual capture files

USAGE
  airodump-ng [--bssid BSSID] [-c CHANNEL] [-w PREFIX] wlan0mon [&]

PREREQUISITES
  Monitor mode: airmon-ng start wlan0
  Use wlan0mon, not wlan0.

ARGUMENTS
  wlan0mon          Monitor-mode interface.
  --bssid BSSID     Show only this AP. Use the six-part address from the table.
  -c CHANNEL        Lock the radio to channel 1-13. Required to record echoes.
  -w PREFIX         Save a capture as PREFIX-01.cap (then -02, and so on).
  &                 Run in the background and return to the shell.
  Without -c the radio hops channels: useful for a survey, but it cannot
  record an access echo. Without -w, echoes cannot be saved.

EXPECTED RESULT
  A live table of nearby APs (BSSID, PWR, CH, ESSID) and their stations
  (STATION, STA PWR, STATE, NOTE, Frames). Hidden ESSIDs appear as
  <length: 0>. AP PWR and STA PWR are separate signal readings.
  Ctrl+C stops a foreground survey. Ctrl+Z returns to the shell while it runs.
  A capture file also creates a .csv summary when the survey stops.

STATION AVAILABILITY
  busy or idle with STA PWR stronger than -77 dBm can answer a targeted pulse.
  asleep and weak stations do not answer. Station lists follow schedules.
  A device arriving home can also produce an access echo when the capture is
  recording on the right channel.

FAILURE CONDITIONS AND RECOVERY
  "not in monitor mode": run airmon-ng start wlan0.
  "busy": another airodump-ng is running; stop it with kill %N or Ctrl+C.
  "not a valid BSSID": copy all six colon-separated pairs from the table.
  "invalid channel": choose a whole number from 1 to 13.
  "Could not create capture file": choose a writable path or prefix.
  "survey only" or "no capture file" in live status: restart with -c CH -w prefix.
"""
const AIREPLAY_MANUAL := """NAME
  aireplay-ng - send a simulated reconnect pulse to a wireless station

USAGE
  aireplay-ng --deauth COUNT -a BSSID [-c STATION] wlan0mon

PREREQUISITES
  Monitor mode (airmon-ng start wlan0), an active nearby AP, and normally a
  running airodump-ng capture on the same channel with -w PREFIX.

ARGUMENTS
  --deauth COUNT    Number of simulated frames, 1-64. Use 5 for a normal pulse.
                    The alias -0 is also accepted.
  -a BSSID          Target access point BSSID from the AP table.
  -c STATION        Optional station address. Recommended: targets one device.
                    Omit -c for an area pulse (needs COUNT 5+ and a busy station).
  wlan0mon          Monitor-mode interface.

EXPECTED RESULT
  Targeted active or idle station with strong STA PWR: about 58 ACKs and
  "Reconnect pulse accepted". The station reconnects after about 3 seconds of
  unpaused game time and the capture saves an access echo if it is recording.
  If no capture is running, or it is missing -w, the right channel or the right
  BSSID filter, a warning explains why the echo cannot be saved.

FAILURE CONDITIONS AND RECOVERY
  "wlan0mon not found": run airmon-ng start wlan0.
  "No such BSSID available": copy a current BSSID from airodump-ng.
  "AP uses channel N": restart the capture with -c N on that channel.
  "0 ACKs": absent or asleep station; copy a current busy or idle station.
  "9 ACKs" / weak signal: STA PWR is too weak; choose a stronger station or AP.
  No access echo: read the warning line, keep the capture on the right channel
  with -w, wait for the reconnect while unpaused, then check with aircrack-ng.
"""
const AIRCRACK_MANUAL := """NAME
  aircrack-ng - inspect captures and test passphrases against a recorded echo

USAGE
  aircrack-ng CAPTURE.cap
  aircrack-ng [-w WORDLIST] [-b BSSID] CAPTURE.cap [&]

PREREQUISITES
  A virtual capture file created by airodump-ng -w that contains an access
  echo (handshake) for the target. Monitor mode is not required for analysis.

ARGUMENTS
  CAPTURE.cap       Capture path, for example neighbor-01.cap.
  -w WORDLIST       Word list path. Use /usr/share/wordlists/universal.txt
                    or your own text file (one candidate per line).
  -b BSSID          Choose the target if the capture has several handshakes.
  &                 Run in the background and return to the shell.
  Omit -w to list captured networks and their handshake counts.

EXPECTED RESULT
  With -w: a progress screen with keys tested, time left and current
  passphrase, followed by "KEY FOUND! [ passphrase ]" or "KEY NOT FOUND".
  Candidate entries are matched exactly and are case-sensitive.

FAILURE CONDITIONS AND RECOVERY
  "Opening ... failed" / "Opening dictionary ... failed": wrong path, empty
  file or no permission; check with ls/cat and use ~ or an absolute path.
  "No networks found": unreadable or non-REEDCAP file; record it again.
  "no ECHO data": capture has no handshake; repeat the aireplay-ng step with
  airodump-ng recording on the AP's channel with -w.
  "No recorded Reed access echo": forged, edited or incomplete capture; record
  a fresh capture.
  "Several networks have handshakes": add -b BSSID.
  "No matching network": BSSID is not in this capture; inspect without -w.
  "KEY NOT FOUND": the passphrase is not in that word list. The shipped list
  cannot recover some stronger networks; try another network or pass a custom
  word list. There is one shipped list: universal.txt.
"""
const JOBS_MANUAL := """usage: jobs

Lists background wireless jobs as [N] Running command. Empty output means no
jobs are running. Jobs run in game time and keep running when you leave the
desktop; closing Terminal stops them.
"""
const FG_MANUAL := """usage: fg [%N]

Brings background job N to the live screen. Without N, uses the most recent
job. Ctrl+C stops it; Ctrl+Z returns it to the background.
"""
const KILL_MANUAL := """usage: kill %N

Stops background job N and removes it from jobs. N is the job number shown by
jobs or when the job started.
"""
const MANUAL := {
	"wifi":WIFI_MANUAL,
	"airmon-ng":AIRMON_MANUAL,
	"airodump-ng":AIRODUMP_MANUAL,
	"aireplay-ng":AIREPLAY_MANUAL,
	"aircrack-ng":AIRCRACK_MANUAL,
	"jobs":JOBS_MANUAL, "fg":FG_MANUAL, "kill":KILL_MANUAL}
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
		"airmon-ng": return _airmon(net,w,args)
		"airodump-ng": return _airodump(pc,session,w,args,background)
		"aireplay-ng": return _aireplay(net,w,args)
		"aircrack-ng": return _aircrack(pc,session,w,args,background)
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
		return "PHY     Interface    Driver      Chipset\n\nphy0    %-12s reedwl      Reed Tier 1 wireless" % ("wlan0mon" if monitor else "wlan0")
	if args.size()>=2 and args[0]=="start" and args[1]=="wlan0":
		if monitor:
			return _fail("monitor mode already enabled on wlan0mon. Run: airmon-ng stop wlan0mon")
		if args.size()>2:
			if not args[2].is_valid_int() or int(args[2])<1 or int(args[2])>13:
				return _fail("invalid channel. Choose a whole number from 1 to 13.")
			channel = int(args[2])
		var dropped: bool = w.joined!=""
		if dropped:
			net.disconnect_wifi()
		w.pending = ""
		monitor = true
		var message: String = "PHY     Interface    Driver      Chipset\n\nphy0    wlan0        reedwl      Reed Tier 1 wireless\n\n                (monitor mode enabled on wlan0mon)"
		if dropped:
			message += "\n                (Wi-Fi disconnected)"
		return message
	if args.size()==2 and args[0]=="stop" and args[1]=="wlan0mon":
		if not monitor:
			return _fail("monitor mode is not enabled; wlan0mon does not exist. Run: airmon-ng start wlan0")
		for id in jobs.keys():
			if jobs[id].kind=="airodump":
				stop(id)
		pending.clear()
		monitor = false
		return "PHY     Interface    Driver      Chipset\n\nphy0    wlan0        reedwl      (monitor mode disabled)"
	return _fail(MANUAL["airmon-ng"])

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
	var o := _options(args,["--bssid","-c","-w"])
	if o.is_empty() or o.rest.size()!=1:
		return _fail(MANUAL["airodump-ng"])
	if o.rest[0]!="wlan0mon" or not monitor:
		return _fail("Interface %s is not in monitor mode. Try: airmon-ng start wlan0" % o.rest[0])
	if not _capture().is_empty():
		return _fail("Reed radio busy (airodump-ng is already running). Stop it with kill %N or Ctrl+C.")
	var job := {"kind":"airodump","line":"airodump-ng "+" ".join(args),"start":pc.now,"pc":weakref(pc),
		"bssid":"","channel":0,"file":"","shake":"","present":{},"checked":pc.now}
	if o.has("--bssid"):
		if str(o["--bssid"]).split(":").size()!=6:
			return _fail("\"%s\" is not a valid BSSID. Copy all six colon-separated pairs from the AP table." % o["--bssid"])
		job.bssid = o["--bssid"].to_upper()
	if o.has("-c"):
		if not o["-c"].is_valid_int() or int(o["-c"])<1 or int(o["-c"])>13:
			return _fail("invalid channel. Choose a whole number from 1 to 13.")
		job.channel = int(o["-c"])
		channel = job.channel
	if o.has("-w"):
		var number := 1
		var path := ""
		while path=="" or pc.nodes.has(path):
			path = pc.resolve("%s-%02d.cap" % [o["-w"],number],session.cwd,true)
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
		var notes := PackedStringArray()
		notes.append("channel %d locked" % job.channel if job.channel else "survey only (no -c channel lock; echoes cannot be recorded)")
		notes.append(("writing "+job.file) if job.file else "no capture file (add -w PREFIX to save echoes)")
		return "[%d] running in background   %s" % [serial,"   ".join(notes)]
	foreground = serial
	return ""

func _visible(w, job: Dictionary) -> Array:
	var found: Array = w.nearby.keys().filter(func(id):
		return w.active(id) and (job.bssid=="" or w.aps[id].bssid==job.bssid) and (job.channel==0 or w.aps[id].channel==job.channel))
	found.sort_custom(func(a,b): return w.nearby[a]>w.nearby[b])
	return found

func _aireplay(net, w, args: Array) -> String:
	var o := _options(args,["--deauth","-0","-a","-c"])
	if o.is_empty() or o.rest!=["wlan0mon"] or not o.has("-a") or not (o.has("--deauth") or o.has("-0")):
		return _fail(MANUAL["aireplay-ng"])
	if not monitor:
		return _fail("Interface wlan0mon not found. Try: airmon-ng start wlan0")
	var count: String = str(o.get("--deauth",o.get("-0","")))
	if not count.is_valid_int() or int(count)<1 or int(count)>64:
		return _fail("Deauth count must be 1-64. Use --deauth 5 for a normal pulse.")
	var id: String = w.by_bssid(o["-a"])
	var job := _capture()
	var on: int = job.channel if job and job.channel else channel
	if job and job.channel==0:
		on = 1+int((net.now-job.start)/60)%11
	var clock := "%02d:%02d:%02d" % [int(net.now/3600)%24,int(net.now/60)%60,int(net.now)%60]
	var waiting := "%s  Waiting for beacon frame (BSSID: %s) on channel %d" % [clock,str(o["-a"]).to_upper(),on]
	if id=="" or not w.active(id):
		return _fail(waiting+"\n"+clock+"  No such BSSID available. Check the BSSID in the airodump-ng live table.")
	if w.aps[id].channel!=on:
		return _fail(waiting+"\n%s  wlan0mon is on channel %d, but the AP uses channel %d.\nRestart airodump-ng with -c %d." % [clock,on,w.aps[id].channel,w.aps[id].channel])
	var present: Array = w.stations(id,net.now)
	var wanted: String = str(o.get("-c","")).to_upper()
	var lines := PackedStringArray([waiting])
	var scheduled := 0
	if wanted=="":
		lines.append("Area pulse: no -c station selected. Only busy stations answer a broadcast pulse (count 5+).")
	else:
		present = present.filter(func(s): return s.mac==wanted)
		if present.is_empty():
			# Frames go out, but nothing is there to answer them.
			lines.append("%s  Simulated pulse. Station: [%s] [ 0| 0 ACKs]" % [clock,wanted])
			lines.append("Reason: station is not currently connected to this network. Check the live station table in airodump-ng.")
			return "\n".join(lines)
	for s in present:
		var power: int = w.power(id)+s.offset
		var acks := 0 if s.state=="asleep" else (58 if power>WEAK else 9)
		if wanted!="":
			lines.append("%s  Simulated pulse. Station: [%s] [%2d|%2d ACKs]" % [clock,s.mac,acks,mini(63,acks+3) if acks else 0])
		# A broadcast only reaches devices that are actively listening.
		var accepted: bool = acks>=40 and (wanted!="" or (s.state=="busy" and int(count)>=5))
		if accepted:
			pending.append({"ap":id,"mac":s.mac,"due":net.now+RECONNECT})
			scheduled += 1
			if wanted!="":
				lines.append("Reconnect pulse accepted for station %s on channel %d. Keep the capture running and wait about 3 seconds of unpaused game time for the access echo." % [s.mac,w.aps[id].channel])
		elif wanted!="":
			if s.state=="asleep":
				lines.append("Reason: station is asleep and will not answer. Wait or choose a busy/idle station from airodump-ng.")
			elif power<=WEAK:
				lines.append("Reason: station signal is too weak (STA PWR must be stronger than %d dBm). Choose a stronger station or network." % WEAK)
			else:
				lines.append("Reason: pulse was not accepted. Try a current busy or idle station from airodump-ng.")
	if wanted=="":
		lines.append("%s  Simulated area pulse. Network: [%s]" % [clock,w.aps[id].bssid])
		if scheduled>0:
			lines.append("Reconnect pulse accepted for %d station(s). Keep the capture running and wait about 3 seconds of unpaused game time." % scheduled)
		elif int(count)<5:
			lines.append("Reason: an area pulse needs --deauth 5 or more. Use -c STATION for a focused pulse.")
		else:
			lines.append("Reason: no busy station answered an area pulse. Use -c STATION to target a busy or idle station with strong STA PWR.")
	if scheduled>0:
		var warning := _capture_warning(w,_capture(),id,w.aps[id].bssid)
		if warning!="":
			lines.append(warning)
	return "\n".join(lines)

func _capture_warning(w, job: Dictionary, id: String, bssid: String) -> String:
	if job.is_empty():
		return "Warning: no airodump-ng capture is running; start one with -c %d -w PREFIX to save the access echo." % w.aps[id].channel
	if job.channel==0:
		return "Warning: capture is hopping channels; restart it with -c %d to record the access echo." % w.aps[id].channel
	if job.channel!=w.aps[id].channel:
		return "Warning: capture is on channel %d; restart it on channel %d to record the access echo." % [job.channel,w.aps[id].channel]
	if job.bssid!="" and job.bssid!=bssid:
		return "Warning: capture is filtered to %s, not this network; restart with --bssid %s." % [job.bssid,bssid]
	if job.file=="":
		return "Warning: capture has no output file; restart with -w PREFIX to save the access echo."
	return ""

static func receipt(world_seed: int, bssid: String, station: String) -> String:
	return ("%d/echo/%s/%s" % [world_seed,bssid,station]).sha256_text().left(32)

## A device just (re)joined network id. Record it if the card can hear it.
func _handshake(w, id: String, station: String, power: int):
	var job := _capture()
	if job.is_empty() or job.channel!=w.aps[id].channel or not _visible(w,job).has(id) or power<=WEAK:
		return
	var bssid: String = w.aps[id].bssid
	var pc = job.pc.get_ref()
	if job.file=="" or not pc or not pc.nodes.has(job.file):
		if not job.get("missed",false):
			job.missed = true
			if job.file=="":
				_say("[ airodump-ng ] Access echo missed: no capture file (start with -w PREFIX)")
			else:
				_say("[ airodump-ng ] Access echo missed: capture file is missing; restart the capture with -w PREFIX")
		return
	var text: String = pc.read(job.file)
	if pc.error!="":
		_say("[ airodump-ng ] Access echo read failed: "+pc.error)
		return
	if not text.contains("NET "+bssid+" "):
		text += "NET %s %d %s\n" % [bssid,w.aps[id].channel,w.aps[id].ssid]
	var problem: String = pc.write(job.file,text+"ECHO %s %s %s\n" % [bssid,station,receipt(w.registry.meta.seed,bssid,station)])
	if problem!="":
		_say("[ airodump-ng ] write failed: "+problem)
		return
	w.echoes.get_or_add(id,{})[station] = true
	job.shake = bssid
	_say("[ airodump-ng ] Access echo recorded: %s (saved in %s)" % [bssid,job.file.get_file()])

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
	var o := _options(args,["-w","-b"])
	if o.is_empty() or o.rest.size()!=1:
		return _fail(MANUAL["aircrack-ng"])
	var path: String = pc.resolve(o.rest[0],session.cwd)
	var text: String = pc.read(path) if path!="" else ""
	if pc.error!="":
		return _fail("Opening %s failed: %s" % [o.rest[0],pc.error])
	var found := _parse_cap(text)
	if found.is_empty():
		return _fail("Reading packets, please wait...\nNo networks found, exiting.\nThe file is unreadable or not a REEDCAP capture. Record a new capture with airodump-ng -w PREFIX.")
	if not o.has("-w"):
		var rows := PackedStringArray(["Reading packets, please wait...","","   #  BSSID              ESSID                     Encryption",""])
		var n := 0
		for bssid in found:
			n += 1
			rows.append("%4d  %s  %-24s  WPA (%d handshake)" % [n,bssid,found[bssid].ssid,found[bssid].shakes.size()])
		return "\n".join(rows)
	var bssid: String = str(o.get("-b","")).to_upper()
	if bssid=="":
		var ready: Array = found.keys().filter(func(k): return not found[k].shakes.is_empty())
		if ready.size()>1:
			return _fail("Several networks have handshakes. Choose one with -b BSSID.")
		bssid = ready[0] if ready else found.keys()[0]
	if not found.has(bssid):
		return _fail("No matching network in this capture. Inspect it without -w to see captured BSSIDs.")
	if found[bssid].shakes.is_empty():
		return _fail("Packets contained no ECHO data; unable to process this AP.\nNo access echo is saved for this network. Keep airodump-ng recording with -w on the AP's channel while a device reconnects.")
	var ap: String = w.by_bssid(bssid)
	var authentic: bool = found[bssid].shakes.any(func(row):
		return w.echoes.get(ap,{}).has(row[0]) and row[1]==receipt(w.registry.meta.seed,bssid,row[0]))
	if not authentic:
		return _fail("No recorded Reed access echo in this file.\nRecord a fresh capture with airodump-ng -w while a device sends a real reconnect pulse.")
	var list: String = pc.resolve(o["-w"],session.cwd)
	var words: String = pc.read(list) if list!="" else ""
	if pc.error!="" or words.strip_edges()=="":
		return _fail("ERROR: Opening dictionary %s failed (%s)\nCheck the path with ls/cat and use one exact candidate per line." % [o["-w"],pc.error if pc.error else "empty file"])
	serial += 1
	jobs[serial] = {"kind":"aircrack","line":"aircrack-ng "+" ".join(args),"start":pc.now,"bssid":bssid,
		"wordlist":str(o["-w"]),"words":words.split("\n",false),"index":0}
	if background:
		return "[%d] running in background   testing %s against %s" % [serial,o["-w"],bssid]
	foreground = serial
	return ""

## One key per game second on a Tier 1 laptop (60 a second on screen).
func _advance(w, id: int, now: float):
	var job: Dictionary = jobs[id]
	var limit := mini(job.words.size(),int(now-job.start))
	var ap: String = w.by_bssid(job.bssid)
	while job.index<limit:
		var word: String = job.words[job.index]
		job.index += 1
		if ap!="" and w.keys[ap]==word and not w.secrets[ap].list.is_empty():
			w.solved[ap] = true
			_finish(id,"                         KEY FOUND! [ %s ]" % word)
			return
	if job.index>=job.words.size():
		_finish(id,"KEY NOT FOUND\n%d keys tested. The passphrase is not in this word list.\nSome networks use stronger passphrases; try another network or a custom word list." % job.index)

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

func stop_all():
	for id in jobs.keys():
		stop(id)
	foreground = 0
	pending.clear()
	feed.clear()
	monitor = false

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
	return "                               Aircrack-ng-style analysis (game simulation)\n\n      Target: %s    Word list: %s (%d entries)\n\n      [00:%02d:%02d] %d/%d keys tested (0.06 k/s)\n\n      Time left: %d seconds%s%5.2f%%\n\n                          Current passphrase: %s" % [
		job.bssid,job.get("wordlist","wordlist"),total,seconds/60,seconds%60,job.index,total,ceili((total-job.index)/60.0)," ".repeat(28),100.0*job.index/total,
		word]

func _station_note(state: String, power: int) -> String:
	if state=="asleep":
		return "asleep - no answer"
	if power<=WEAK:
		return "weak signal - no answer"
	if state=="busy":
		return "active - answers pulse"
	return "idle - target with -c"

func _target_label(w, job: Dictionary) -> String:
	if job.bssid=="":
		return "all nearby networks"
	var id: String = w.by_bssid(job.bssid)
	if id=="":
		return job.bssid+" (unknown BSSID)"
	return "%s (%s)" % [job.bssid,"<hidden>" if w.aps[id].hidden else w.aps[id].ssid]

func _target_note(w, job: Dictionary) -> String:
	var id: String = w.by_bssid(job.bssid)
	if id=="":
		return "target BSSID is not a nearby network; check the address in the AP table."
	if not w.active(id):
		return "target is out of range; check AP PWR in the survey table."
	if job.channel!=0 and w.aps[id].channel!=job.channel:
		return "target uses channel %d; restart the capture with -c %d." % [w.aps[id].channel,w.aps[id].channel]
	if not _visible(w,job).has(id):
		return "target is not visible with this filter; check BSSID and channel."
	return ""

func _has_pending(w, job: Dictionary) -> bool:
	for item in pending:
		if not w.aps.has(item.ap) or not w.active(item.ap):
			continue
		if w.aps[item.ap].channel!=job.channel:
			continue
		if job.bssid=="" or w.aps[item.ap].bssid==job.bssid:
			return true
	return false

func screen_dump(net, job: Dictionary) -> String:
	var w = net.wifi
	var elapsed := int(net.now-job.start)
	var on: int = job.channel if job.channel else 1+int(elapsed/60)%11
	var head := " CH %2d ][ Elapsed: %d s ][ Day %d %02d:%02d" % [on,elapsed/60,1+int(net.now/86400),int(net.now/3600)%24,int(net.now/60)%60]
	if job.shake:
		head += " ][ Access echo: "+job.shake
	var rows := PackedStringArray([head,""])
	rows.append(" Capture: "+((job.file+" (recording)") if job.file else "none (add -w PREFIX to save echoes)"))
	var radio: String = ("locked channel %d" % job.channel) if job.channel else "hopping channels 1-11 (add -c CHANNEL to record echoes)"
	rows.append(" Target : "+_target_label(w,job)+"   Radio: "+radio)
	if job.channel==0:
		rows.append(" Progress: survey only; channel hopping cannot record an access echo")
	elif job.file=="":
		rows.append(" Progress: no capture file; add -w PREFIX to save an access echo")
	elif job.shake!="":
		rows.append(" Progress: access echo recorded for "+job.shake+" (saved in "+job.file.get_file()+")")
	elif _has_pending(w,job):
		rows.append(" Progress: waiting for access echo; reconnect pulse accepted, keep capture running and game unpaused")
	else:
		rows.append(" Progress: waiting for access echo (run aireplay-ng or wait for a device to reconnect)")
	if job.bssid!="":
		var note := _target_note(w,job)
		if note!="":
			rows.append(" Note   : "+note)
	rows.append("")
	rows.append(" BSSID              PWR  Beacons  #Data  CH   MB   ENC  CIPHER AUTH ESSID")
	rows.append("")
	var clients := PackedStringArray()
	for id in _visible(w,job):
		var ap: Dictionary = w.aps[id]
		var data := 0
		for s in w.stations(id,net.now):
			var rate: int = {"busy":7,"idle":1,"asleep":0}[s.state]
			var frames: int = 2+elapsed*rate/60
			var station_power: int = w.power(id)+s.offset
			data += frames*rate/8
			clients.append(" %s  %s  %4d   %-8s %-24s %6d" % [ap.bssid,s.mac,station_power,s.state,_station_note(s.state,station_power),frames])
		rows.append(" %s  %3d  %7d  %5d  %2d  130   WPA2 CCMP   PSK  %s" % [ap.bssid,w.power(id),2+elapsed/6,data,ap.channel,"<length:  0>" if ap.hidden else ap.ssid])
	if _visible(w,job).is_empty():
		rows.append(" No networks match this capture filter and channel.")
	rows.append_array(PackedStringArray([""," AP BSSID           STATION             STA PWR  STATE    NOTE                     Frames",""]))
	rows.append_array(clients)
	rows.append("")
	rows.append(" STA PWR must be stronger than -77 dBm to answer a pulse. Use aireplay-ng --deauth 5 -a BSSID -c STATION wlan0mon.")
	job.table = "\n".join(rows)
	return job.table
