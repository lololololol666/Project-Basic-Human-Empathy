extends RefCounted

# usage, minimum arguments, maximum arguments, handler
const Net = preload("net_console.gd")
const Air = preload("air.gd")
const COMMANDS = {
	"ip":["addr|route",1,1,"network"],"ipconfig":["",0,0,"network"],"route":["",0,0,"network"],
	"ping":["name",1,1,"network"],"nslookup":["name",1,1,"network"],"netstat":["",0,0,"network"],
	"airmon-ng":["[start wlan0 [channel] | stop wlan0mon]",0,3,"air"],
	"airodump-ng":["[--bssid BSSID] [-c CHANNEL] [-w PREFIX] wlan0mon [&]",0,9,"air"],
	"aireplay-ng":["--deauth COUNT -a BSSID [-c STATION] wlan0mon",0,9,"air"],
	"aircrack-ng":["[-w WORDLIST] [-b BSSID] CAPTURE.cap [&]",0,7,"air"],
	"jobs":["",0,0,"air"], "fg":["[%N]",0,1,"air"], "kill":["%N",1,1,"air"],
	"netinfo":["",0,0,"network"], "routes":["",0,0,"network"], "resolve":["name",1,1,"network"],
	"reach":["name",1,1,"network"], "recon":["category",1,1,"network"], "probe":["name",1,1,"network"],
	"hosts":["",0,0,"network"], "connections":["",0,0,"network"], "netlog":["",0,0,"network"],
	"link":["name service",2,2,"network"], "unlink":["number",1,1,"network"],
	"help":["",0,0,"info"], "man":["command",1,1,"info"], "history":["",0,0,"info"],
	"pwd":["",0,0,"info"], "whoami":["",0,0,"info"], "id":["",0,0,"info"],
	"hostname":["",0,0,"info"], "uname":["",0,0,"info"], "date":["",0,0,"info"],
	"uptime":["",0,0,"info"], "ps":["",0,0,"info"], "free":["",0,0,"info"], "df":["",0,0,"info"],
	"clear":["",0,0,"info"], "exit":["",0,0,"info"], "echo":["text [> or >> file]",0,512,"echo_text"],
	"ls":["[directory]",0,1,"inspect_path"], "tree":["[directory]",0,1,"inspect_path"],
	"du":["[path]",0,1,"inspect_path"], "cd":["[directory]",0,1,"inspect_path"],
	"cat":["file",1,1,"inspect_path"], "stat":["path",1,1,"inspect_path"], "file":["path",1,1,"inspect_path"],
	"mkdir":["directory",1,1,"edit"], "touch":["file",1,1,"edit"], "rmdir":["directory",1,1,"edit"],
	"rm":["[-r] path",1,2,"edit"], "cp":["[-r] source destination",2,3,"edit"],
	"mv":["source destination",2,2,"edit"], "chmod":["mode path",2,2,"edit"]}
var error := ""
var redirect := -1
var append := false

func parse(line: String) -> Array:
	var words := []
	var token := ""
	var quote := ""
	var active := false
	redirect = -1
	for c in line + " ":
		if quote != "":
			if c == quote:
				quote = ""
			else:
				token += c
		elif c in ["'",'"']:
			active = true
			quote = c
		elif c in [" ","\t"]:
			if active:
				words.append(token)
				token = ""
				active = false
		elif c == ">":
			if active:
				words.append(token)
				token = ""
				active = false
			if redirect >= 0:
				if append or words.size()!=redirect:
					error = "Invalid redirection"
				append = true
			else:
				redirect = words.size()
				append = false
		else:
			token += c
			active = true
	if quote != "":
		error = "Unclosed quote"
	return words

func run(pc, session: Dictionary, line: String, clock: String) -> String:
	error = ""
	if line.length()>1024:
		error = "Input too long"
		return error
	var words := parse(line)
	if error != "" or words.is_empty():
		return error
	pc.history.append(line)
	if pc.history.size()>100:
		pc.history.pop_front()
	var op: String = words.pop_front()
	if not COMMANDS.has(op):
		error = "Unknown command. Type help."
	elif redirect >= 0 and ((op!="echo" and COMMANDS[op][3]!="network") or redirect<1 or redirect!=words.size()):
		error = "Use echo or a network command > file or >> file"
	else:
		var spec: Array = COMMANDS[op]
		var report: bool = redirect>=0 and spec[3]=="network"
		var destination := ""
		if report:
			destination = pc.resolve(words.pop_back(),session.cwd,true)
			if destination=="":
				error = pc.error
				return error
		if words.size()<spec[1] or words.size()>spec[2]:
			var usage: String = Net.MANUAL.get(Net.ALIAS.get(op,op),"")
			if usage=="":
				usage = Air.MANUAL.get(op,"Unexpected arguments")
			error = usage
		else:
			var result: String = call(spec[3],pc,session,op,words,clock)
			if report and error=="":
				error = pc.write(destination,Net.stamp(pc.now)+"   "+line+"\n"+result+"\n",append)
				return error
			return result if error=="" else error
	return error

func network(pc,_session,op,args,_clock) -> String:
	if pc.network.player!="link/"+pc.device.id:
		error = "No local console"
		return error
	return Net.render(pc.network,op,args)

func air(pc,session,op,args,_clock) -> String:
	if pc.network.player!="link/"+pc.device.id:
		error = "No local console"
		return error
	var tools = pc.network.wifi.tools
	var result: String = tools.run(pc,session,op,args)
	error = tools.error
	return result

func info(pc, session, op, args, clock) -> String:
	match op:
		"help": return "  ".join(COMMANDS.keys())+"\nWireless workflow: man wifi. Other commands: man COMMAND."
		"man":
			if Air.MANUAL.has(args[0]):
				return Air.MANUAL[args[0]]
			if Net.MANUAL.has(Net.ALIAS.get(args[0],args[0])):
				return Net.MANUAL[Net.ALIAS.get(args[0],args[0])]
			if COMMANDS.has(args[0]):
				return "Usage: " + args[0]+" "+COMMANDS[args[0]][0]
			error = "Unknown command"
		"history": return "\n".join(pc.history)
		"pwd": return session.cwd
		"whoami": return pc.account.username
		"id": return pc.account.id+" "+pc.account.username+" ("+pc.account.role+")"
		"hostname": return pc.device.hostname
		"uname": return pc.OS_NAME
		"date": return clock
		"uptime": return "%d seconds" % int(pc.now-pc.boot)
		"free": return "RAM   %d / %d MiB used" % [pc.memory(),pc.hardware.ram]
		"df": return "Disk   %d / %d bytes used" % [pc.usage("/"),pc.hardware.storage]
		"ps":
			var rows := ["PID   USER   MiB   START(s)   STATE   NAME"]
			for p in pc.processes.values():
				rows.append("%3d   %-6s %3d   %8d   %s   %s" % [p.pid,p.user,p.ram,p.since,p.state,p.name])
			return "\n".join(rows)
	return ""

func echo_text(pc, session, _op, args, _clock) -> String:
	if redirect < 0:
		return " ".join(args)
	var path = pc.resolve(args.pop_back(),session.cwd,true)
	error = pc.error if path=="" else pc.write(path," ".join(args)+"\n",append)
	return ""

func edit(pc, session, op, args, _clock) -> String:
	if op=="chmod":
		args.reverse()
	if op in ["rm","cp"] and args.size()==COMMANDS[op][2]:
		if args.pop_front()!="-r":
			error = "Expected -r"
			return ""
		op += " -r"
	error = pc.mutate(op,args,session.cwd)
	return ""

func inspect_path(pc, session, op, args, _clock) -> String:
	var path: String = pc.resolve(args[0] if args else ("~" if op=="cd" else "."),session.cwd)
	if path=="":
		error = pc.error
		return ""
	match op:
		"stat": return pc.describe(path)
		"file": return "directory" if pc.directory(path) else "UTF-8 text"
		"cat":
			var content: String = pc.read(path)
			error = pc.error
			return content
		"du":
			for p in pc.nodes:
				if pc.within(p,path) and pc.directory(p) and not pc.allowed(p,5):
					error = "Permission denied"
					return ""
			return str(pc.usage(path))+" B"
	if not pc.directory(path):
		error = "Expected directory"
	elif not pc.allowed(path,1 if op=="cd" else 5):
		error = "Permission denied"
	elif op=="cd":
		session.cwd = path
	elif op=="tree":
		return listing(pc,path,"")
	else:
		var names := []
		for p in pc.children(path):
			names.append(p.get_file()+("/" if pc.directory(p) else ""))
		return "    ".join(names)
	return ""

func listing(pc,path,prefix) -> String:
	var lines := []
	for p in pc.children(path):
		lines.append(prefix+"└ "+p.get_file())
		if pc.directory(p):
			lines.append(listing(pc,p,prefix+"  ") if pc.allowed(p,5) else prefix+"  Permission denied")
	return "\n".join(lines)
