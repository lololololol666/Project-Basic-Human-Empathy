extends RefCounted
## Player projections only. No registry dumps or hidden decision strings.
const MANUAL = {
	"netinfo":"Your link, local address and gateway. A gateway joins networks. Try routes.",
	"routes":"Shows the local path and public exchange. Internal paths stay private.",
	"resolve":"Look up a name from here. Example: resolve beacon.reed",
	"reach":"Ask for a reply. Example: reach beacon.reed",
	"recon":"Listen for local neighbours and public listings. Try recon > ~/report",
	"probe":"Read advertised services. Example: probe beacon.reed",
	"hosts":"Last observations in game seconds. They can become stale. Repeat probe to refresh.",
	"connections":"List current local sessions, including their IDs.",
	"netlog":"Recent local events in simulation seconds. No reply can have many causes.",
	"link":"Request a simulated service session. Example: link beacon.reed bulletin",
	"unlink":"End a local session by number. Example: unlink 1",
	"nethelp":"Set hints with nethelp guided, standard or unassisted. Use man COMMAND at any level."}

static func symptom(state) -> String:
	match state:
		"filtered","timeout","unreachable": return "no reply"
		"disabled": return "link down"
	return state

static func render(net, op: String, args: Array) -> String:
	var src: String = net.player
	var nic: Dictionary = net.interfaces[src]
	var zone: String = nic.zone
	var segment: Dictionary = net.segments[zone]
	var lines := PackedStringArray()
	var hint: String = "" if net.assistance=="unassisted" else " Check netinfo, then try recon."
	match op:
		"nethelp":
			if args:
				if args[0] not in ["guided","standard","unassisted"]:
					return MANUAL.nethelp
				net.assistance = args[0]
			return "Reed exchange  /  "+net.assistance+"\nStart with netinfo, then recon. Use probe NAME to see services.\n"+"   ".join(MANUAL.keys())+"\nUse man COMMAND for examples."
		"netinfo":
			return "%s   %s   %s   %d KiB/s\n%s   address %s   gateway %s" % [
				nic.type,nic.hardware,"online" if net.online(src) else "down",nic.capacity,segment.kind,nic.address,segment.gateway]
		"routes":
			return "%s~*  local\narc~*  via %s  %s" % [segment.prefix,segment.gateway,
				"down" if net.disabled.has("route/"+zone) or net.disabled.has("gate/"+zone) else "configured"]
		"hosts":
			for target in net.observations:
				var seen: Dictionary = net.observations[target]
				var name: String = net.publications[target].name if net.publications.has(target) else "local"
				lines.append("%ds   %s   %s   %s   %s   %s" % [seen.at,name,target,seen.source,symptom(seen.state),", ".join(seen.services)])
		"netlog":
			for e in net.records_for(src):
				if e.src==src and (e.target=="" or net.visible_target(src,e.target)):
					lines.append("%ds   %s   %s" % [e.at,e.target,symptom(e.outcome)])
		"connections":
			for item in net.sessions.values():
				if item.src==src:
					lines.append("#%s   %s   %s   %s   %d KiB/s" % [item.id,item.target,item.kind,item.state,item.rate])
		"unlink":
			var item = net.sessions.get(args[0])
			if item and item.src==src:
				net.transition(item,"closed","local")
				return "Closed."
			return "No such local session."
		_:
			if not net.online(src):
				return "Local link down."+hint
			if op=="resolve":
				var address: String = net.resolve(src,args[0])
				net.log_event(src,address,"resolved" if address!="" else "unresolved")
				return "No record."+hint if address=="" else args[0]+"  →  "+address
			if op=="link":
				var target: String = args[0] if net.visible_target(src,args[0]) else net.resolve(src,args[0])
				if target=="":
					return "No record."+hint
				var result: Dictionary = net.request(src,target,args[1])
				return "#"+result.id+" connecting. Use connections." if result.state=="connecting" else symptom(result.state)+hint
			var report: String = net.discover(src) if op=="recon" else net.inspect(src,args[0],op=="probe")
			return report+hint if report.begins_with("No ") else report
	return "No local records." if lines.is_empty() else "\n".join(lines)
