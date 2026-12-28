extends RefCounted
## One local session per materialized registry device. All paths are virtual.
signal changed
const OS_NAME = "GemOS 1.0"
const APPS = {"Network":28,"Terminal":32, "Files":48, "Editor":64, "System":24}
const TIERS = {"basic":1, "standard":2, "advanced":3}
var network
var device: Dictionary
var account: Dictionary
var home: String
var nodes := {}
var hardware: Dictionary
var history := []
var processes := {}
var now := 0.0
var boot := 0.0
var serial := 0
var error := ""
var shell = preload("shell.gd").new()
const Wireless = preload("wireless.gd")
const WIFI_NOTES := """Wireless field notes (game simulation)

For the complete beginner workflow, type: man wifi
All addresses, signals, passphrases and captures are fictional game data.

Start monitor mode
Type: airmon-ng start wlan0
Expected: monitor mode enabled on wlan0mon. This disconnects Wi-Fi.

Survey networks and stations
Type: airodump-ng wlan0mon
The AP table lists nearby networks with BSSID, CH, ESSID and AP PWR.
The STATION table lists connected devices with STATION, STA PWR, STATE, NOTE
and Frames. Copy a BSSID and CH from the AP table, then copy a STATION address
for that same network. Ctrl+C stops the survey and returns to the prompt.
A busy or idle station can answer a targeted pulse when STA PWR is stronger
than -77 dBm. Asleep and weak stations cannot answer.

Record a target and collect an access echo
Type: airodump-ng --bssid BSSID -c CH -w neighbor wlan0mon &
Expected: "[1] running in background" and a capture file neighbor-01.cap.
The final & returns you to the prompt. Keep the capture running on the AP's
channel. Type: aireplay-ng --deauth 5 -a BSSID -c STATION wlan0mon
Expected: about 58 ACKs, "Reconnect pulse accepted" and an access echo after
about 3 seconds of unpaused game time. The capture status changes to
"access echo recorded" when it is saved.
If the pulse fails, read the Reason line:
- 0 ACKs: the station is absent or asleep. Copy a current station address.
- 9 ACKs: STA PWR is too weak. Choose a stronger station or network.
- Wrong channel: restart the capture with -c followed by the AP's CH.
- No capture file: restart with -w followed by a prefix.
Check the capture with: aircrack-ng neighbor-01.cap
Expected: the network row shows "(1 handshake)".

Recover the passphrase
Type: aircrack-ng -w /usr/share/wordlists/universal.txt neighbor-01.cap
Expected: a progress screen, then "KEY FOUND! [ passphrase ]".
If you see "KEY NOT FOUND", this list does not contain the passphrase. Some
stronger networks use passphrases outside the list; try another network. You
can also write a custom list, one exact candidate per line, and pass its path
with -w. If you see "no ECHO data", repeat the capture and pulse steps.

Reconnect
Type: airmon-ng stop wlan0mon
Expected: monitor mode disabled and capture jobs stopped.
Click the Wi-Fi icon beside the clock, select the network and connect.
A recovered hidden network appears in Network Manager and can be selected.
Network Manager refuses connections while monitor mode is active.

Jobs and help
A single & runs a job in the background. Type jobs to list jobs, fg %N to
return to one and kill %N to stop one. Ctrl+C stops a foreground live tool.
Ctrl+Z keeps it running while returning to the shell.
Use man wifi for the full workflow and man COMMAND for each tool.
"""
var is_player_device: bool

func _init(registry: Dictionary, id: String, user: Dictionary, stamp: float, fresh := true):
	device = registry.devices[id]
	account = user
	is_player_device = user.user_id == registry.meta.player_id
	home = "/home/" + user.username
	var tier: int = TIERS[device.hardware]
	hardware = {"cpu":tier, "ram":512*tier, "storage":1048576*tier}
	now = stamp
	boot = stamp
	if fresh:
		for path in ["/","/bin","/etc","/home","/usr","/var","/var/log","/tmp"]:
			_put(path,null,"system",777 if path == "/tmp" else 755)
		_put("/etc/hostname",device.hostname,"system",644)
		_put("/var/log/boot",OS_NAME + " • " + device.hostname,"system",640)
		for suffix in ["","/Desktop","/Downloads","/Documents","/Pictures","/notes"]:
			_put(home + suffix,null,user.id,700)
		if is_player_device:
			_put("/usr/share",null,"system",755)
			_put("/usr/share/wordlists",null,"system",755)
			_put("/usr/share/wordlists/"+Wireless.WORDLIST_NAME+".txt",Wireless.lines(),"system",644)
			_put(home+"/readme","No handler. No salary. Pick your own jobs.\nSee notes/drop.",user.id,600)
			install_wifi_notes()
			_put(home+"/notes/drop","Someone left a second key under the mat. I live alone.",user.id,600)
		else:
			var person: Dictionary = registry.people[user.user_id]
			var note: String = person.first + " " + person.last + "\n" + person.occupation
			if user.organization_id != "" and registry.departments.has(person.department_id):
				note += "\n" + registry.organizations[user.organization_id].name + " / " + registry.departments[person.department_id].name
			_put(home+"/Documents/profile",note,user.id,600)
	if device.status == "online":
		start("kernel",96)

func start(app: String, ram := 0):
	if not processes.has(app):
		serial += 1
		processes[app] = {"pid":serial,"name":app,"user":"system" if ram else account.username,
			"ram":ram if ram else APPS[app],"since":int(now),"state":"running"}

func memory() -> int:
	var total := 0
	for p in processes.values():
		total += p.ram
	return total

func snapshot() -> Dictionary:
	return {"account":account.id,"boot":boot,"nodes":nodes,"history":history}

func restore(data: Variant) -> bool:
	if not data is Dictionary or data.size()!=4 or data.get("account") != account.id or not data.get("nodes") is Dictionary:
		return false
	if not data.get("history") is Array or data.history.size() > 100 or not data.history.all(func(s): return s is String and s.length() <= 1024):
		return false
	if not data.get("boot") is float or not is_finite(data.boot) or data.boot < 0 or data.boot > now:
		return false
	nodes = data.nodes
	for path in nodes:
		var n = nodes[path]
		if not n is Dictionary or n.size()!=5 or not n.has("text") or (n.text != null and not n.text is String):
			return false
		if n.get("owner") not in ["system",account.id] or not n.get("mode") is int or n.mode < 0 or not valid_mode("%03d" % n.mode):
			return false
		if not n.get("created") is int or not n.get("modified") is int or n.created < 0 or n.created > n.modified or n.modified > now:
			return false
		if path.contains("//") or not path.begins_with("/") or path.length()>512 or (path != "/" and not valid_name(path.get_file())):
			return false
	for path in nodes:
		if not directory(parent(path)):
			return false
	if not directory(home) or not directory("/") or nodes[home].owner != account.id or nodes["/"].owner != "system":
		return false
	boot = data.boot
	processes.clear()
	serial = 0
	if device.status == "online":
		start("kernel",96)
		processes.kernel.since = int(boot)
	history = data.history
	if usage("/") > hardware.storage:
		return false
	if is_player_device:
		install_wifi_notes()
	return true

func install_wifi_notes():
	var path := home+"/Documents/wifi-guide.txt"
	if not nodes.has(path) and directory(parent(path)) and usage("/") + WIFI_NOTES.to_utf8_buffer().size() <= hardware.storage:
		_put(path,WIFI_NOTES,account.id,600)

func _put(path, content, owner, mode):
	nodes[path] = {"text":content,"owner":owner,"mode":mode,"created":int(now),"modified":int(now)}

func directory(path: String) -> bool:
	return nodes.has(path) and nodes[path].text == null

func parent(path: String) -> String:
	return "/" if path == "/" else path.get_base_dir()

func valid_name(part: String) -> bool:
	return part not in ["",".",".."] and part.length() <= 128 and not part.contains("/") and not part.contains("\\") and part.validate_filename() == part

func valid_mode(mode: String) -> bool:
	return mode.length()==3 and mode.is_valid_int() and mode[0] in "01234567" and not mode.contains("8") and not mode.contains("9")

func allowed(path: String, bits: int) -> bool:
	var n: Dictionary = nodes[path]
	var mask: int = int(n.mode / 100) if n.owner == account.id else n.mode % 10
	return account.role == "administrator" or (mask & bits) == bits

func fail(reason: String) -> String:
	error = reason
	return ""

func resolve(raw: String, cwd: String, missing := false) -> String:
	error = ""
	if raw == "~" or raw.begins_with("~/"):
		raw = home + raw.substr(1)
	if raw == "" or raw.length() > 512:
		return fail("Invalid path")
	var path := "/" if raw.begins_with("/") else cwd
	var parts := raw.split("/",false)
	for i in parts.size():
		if not directory(path):
			return fail("Expected directory")
		if not allowed(path,1):
			return fail("Permission denied")
		var part := parts[i]
		if part == "..":
			path = parent(path)
		elif part != ".":
			if not valid_name(part):
				return fail("Invalid name")
			path = path.path_join(part)
			if path.length()>512:
				return fail("Path too long")
			if not nodes.has(path) and not (missing and i == parts.size()-1):
				return fail("No such path")
	if raw.ends_with("/") and nodes.has(path) and not directory(path):
		return fail("Expected directory")
	return path

func children(path: String) -> Array:
	var items := nodes.keys().filter(func(p): return p != "/" and parent(p)==path)
	items.sort()
	return items

func within(p: String, root: String) -> bool:
	return root=="/" or p==root or p.begins_with(root+"/")

func size(path: String) -> int:
	return 0 if directory(path) else nodes[path].text.to_utf8_buffer().size()

func usage(path: String) -> int:
	var sum := 0
	for p in nodes:
		if within(p,path):
			sum += size(p)
	return sum

func describe(path: String) -> String:
	var n: Dictionary = nodes[path]
	return "%s  %03d  %s  %d B  created %ds  modified %ds" % ["directory" if directory(path) else "text",n.mode,n.owner,size(path),n.created,n.modified]

func read(path: String) -> String:
	if resolve(path,home)=="":
		return ""
	if directory(path):
		return fail("Expected file")
	if not allowed(path,4):
		return fail("Permission denied")
	return nodes[path].text

func write(path: String, content: String, append := false) -> String:
	return mutate("append" if append else "write",[path,content],home)

func mutate(op: String, args: Array, cwd: String) -> String:
	var path := resolve(args[0],cwd,op in ["mkdir","touch","write","append"])
	if path == "":
		return error
	var base := parent(path)
	if op == "chmod":
		if not valid_mode(args[1]):
			return "Use three octal digits"
		if nodes[path].owner != account.id and account.role != "administrator":
			return "Permission denied"
		nodes[path].mode = int(args[1])
		nodes[path].modified = int(now)
	elif op in ["mkdir","touch","write","append"]:
		var exists := nodes.has(path)
		if exists and op == "mkdir":
			return "Already exists"
		if exists and directory(path):
			return "Expected file"
		if not (allowed(path,2) if exists else allowed(base,3)):
			return "Permission denied"
		var value = nodes[path].text if exists else ""
		if op in ["write","append"]:
			value = (value if op == "append" else "") + args[1]
		if usage("/") + value.to_utf8_buffer().size() - (size(path) if exists else 0) > hardware.storage:
			return "Storage full"
		if not exists:
			_put(path,null if op=="mkdir" else value,account.id,700 if op=="mkdir" else 600)
		else:
			nodes[path].text = value
			nodes[path].modified = int(now)
	else:
		if op not in ["cp","cp -r","mv","rm","rm -r","rmdir"]:
			return "Unknown operation"
		var copying := op in ["cp","cp -r"]
		if not copying and (within(home,path) or within(cwd,path)):
			return "Directory in use"
		if not copying and not allowed(base,3):
			return "Permission denied"
		if directory(path) and op in ["rm","cp"]:
			return "Use -r for directories"
		if op=="rmdir" and (not directory(path) or not children(path).is_empty()):
			return "Expected empty directory"
		var paths := nodes.keys().filter(func(p): return within(p,path))
		var dest := ""
		if copying or op=="mv":
			dest = resolve(args[1],cwd,true)
			if dest=="":
				return error
			if directory(dest):
				dest = dest.path_join(path.get_file())
			if nodes.has(dest) or within(dest,path):
				return "Destination exists or inside source"
			if not allowed(parent(dest),3):
				return "Permission denied"
			if copying and usage("/") + usage(path)>hardware.storage:
				return "Storage full"
		for p in paths:
			if copying and not allowed(p,5 if directory(p) else 4):
				return "Permission denied"
			if op=="rm -r" and directory(p) and not allowed(p,7):
				return "Permission denied"
			if dest != "" and dest.length()+p.length()-path.length()>512:
				return "Path too long"
		for p in paths:
			if dest != "":
				var entry: Dictionary = nodes[p].duplicate()
				if copying:
					entry.owner = account.id
					entry.created = int(now)
					entry.modified = int(now)
				nodes[dest+p.substr(path.length())] = entry
			if not copying:
				nodes.erase(p)
		if dest!="":
			nodes[parent(dest)].modified = int(now)
	if nodes.has(base) and op not in ["chmod","cp","cp -r"]:
		nodes[base].modified = int(now)
	changed.emit()
	return ""
