extends RefCounted
## Reed's fictional exchange. All addresses are local tokens, never host endpoints.
const VERSION = 1
var wifi = preload("wireless.gd").new()
var registry: Dictionary
var segments := {}
var interfaces := {}
var by_device := {}
var addresses := {}
var members := {}
var names := {}
var services := {}
var bindings := {}
var publications := {}
var policies := {}
var assets := {}
var disabled := {}
var rng := RandomNumberGenerator.new()

func segment(id: String, kind: String, site: String, via: String):
	var prefix := "r%d" % (segments.size()+1)
	segments[id] = {"kind":kind,"site":site,"prefix":prefix,"via":via,
		"gateway":prefix+"~gate","capacity":rng.randi_range(32,256),"delay":rng.randi_range(1,5)}
	for part in ["switch/","gate/","route/","resolver/"]:
		assets[part+id] = true
	policy(id,kind in ["staff","vault","servers"])

func policy(id: String, private: bool):
	policies[id] = {"default":not private,"rules":[]}
	assets["policy/"+id] = true

func rule(id: String, direction: String, peer: String, kind: String, allow: bool):
	var key := "rule/"+id+"/"+str(policies[id].rules.size())
	assets[key] = true
	policies[id].rules.append({"key":key,"direction":direction,"peer":peer,"kind":kind,"allow":allow})

func permits(id: String, direction: String, peer: String, kind: String) -> String:
	var policy_data: Dictionary = policies[id]
	if disabled.has("policy/"+id):
		return ""
	for item in policy_data.rules:
		if not disabled.has(item.key) and item.direction==direction and item.peer in ["*",peer] and item.kind in ["*",kind]:
			return "" if item.allow else item.key
	return "" if policy_data.default else "policy/"+id

func bind(nic: String, kind: String, software: String, auth := true):
	var key := nic+"/"+kind
	services[key] = {"device":interfaces[nic].device,"interface":nic,"kind":kind,
		"endpoint":"slot-"+kind,"software":software,"version":"1."+str(rng.randi_range(0,8)),
		"auth":auth,"limit":rng.randi_range(2,6),"log":true,"public":false}
	assets[key] = true
	bindings[nic].append(key)

func publish(alias: String, key: String):
	var token := "arc~"+str(100+publications.size())
	publications[token] = {"name":alias,"service":key}
	services[key].public = true
	names["arc/"+alias] = token
	assets["record/"+alias] = true
	assets["forward/"+token] = true

func build(data: Dictionary) -> bool:
	registry = data
	rng.seed = ("reed/1/"+str(data.meta.seed)).sha256_text().left(15).hex_to_int()
	segment("arc","backbone","","")
	segment("exchange","corporate",data.meta.corporation_id,"arc")
	segment("servers","servers",data.meta.corporation_id,"exchange")
	segment("vault","vault",data.meta.corporation_id,"exchange")
	var sites: Array = data.properties.keys()
	sites.sort()
	for id in sites:
		var kind: String = data.properties[id].type
		if kind!="corporate_office":
			segment(id,"shop" if kind=="commercial" else "home",id,"arc")
	var departments: Array = data.departments.keys()
	departments.sort()
	for id in departments:
		segment(id,"staff",id,"exchange")
		rule(id,"out","*","*",true)
		rule("servers","in",id,"mail",true)
		if data.departments[id].name=="Information Technology":
			rule("vault","in",id,"directory",true)
			rule("servers","in",id,"files",true)
		elif rng.randi_range(0,1)==1:
			rule("servers","in",id,"files",true)
	for kind in ["bulletin","mail"]:
		rule("servers","in","arc",kind,true)
	var ids: Array = data.devices.keys()
	ids.sort()
	var servers := {}
	for id in ids:
		var device: Dictionary = data.devices[id]
		var zone: String = device.property_id
		if device.category=="workstation":
			zone = data.people[device.user_id].department_id
		elif device.category=="server":
			zone = "vault" if device.hostname=="srv-directory" else "servers"
		if policies.has("link/"+id) or not segments.has(zone) or names.has(zone+"/"+device.hostname):
			return false
		var nic: String = "link/"+id
		var address: String = segments[zone].prefix+"~"+str(interfaces.size()+10)
		interfaces[nic] = {"device":id,"zone":zone,"address":address,"hardware":"reed-"+str(interfaces.size()+1),
			"type":"fixed" if device.category!="laptop" else "portable","capacity":rng.randi_range(24,192)}
		by_device[id] = [nic]
		members.get_or_add(zone,[]).append(nic)
		addresses[address] = nic
		names[zone+"/"+device.hostname] = address
		assets[nic] = true
		bindings[nic] = []
		policy(nic,false)
		rule(nic,"out","arc","bulletin",true)
		if rng.randi_range(0,1)==1:
			rule(nic,"in","*","notes",false)
		rule(nic,"out","*","bulletin",false)
		if device.category=="server":
			servers[device.hostname] = nic
		elif rng.randi_range(0,2)==0:
			bind(nic,"notes","Slate")
	for host in ["srv-files","srv-mail","srv-directory"]:
		if not servers.has(host):
			return false
	for id in departments:
		for host in servers:
			if host!="srv-directory" or data.departments[id].name=="Information Technology":
				names[id+"/"+host] = interfaces[servers[host]].address
	bind(servers["srv-files"],"files","Folio")
	bind(servers["srv-directory"],"directory","Cabinet")
	bind(servers["srv-mail"],"mail","Courier")
	bind(servers["srv-mail"],"bulletin","Lantern",false)
	publish("beacon.reed",servers["srv-mail"]+"/bulletin")
	publish("post.reed",servers["srv-mail"]+"/mail")
	return true

func zone_of(nic: String) -> String:
	return wifi.zone() if nic=="link/machine-"+str(registry.meta.seed) else interfaces[nic].zone

func online(nic: String) -> bool:
	if nic=="link/machine-"+str(registry.meta.seed) and not wifi.active(wifi.joined):
		return false
	return not disabled.has(nic) and registry.devices[interfaces[nic].device].status=="online"

func resolve(src: String, label: String) -> String:
	var zone: String = zone_of(src)
	if not online(src) or disabled.has("switch/"+zone) or disabled.has("resolver/"+zone):
		return ""
	if names.has(zone+"/"+label):
		var token: String = names[zone+"/"+label]
		if addresses[token]=="link/machine-"+str(registry.meta.seed) and zone_of(addresses[token])!=zone:
			return ""
		return token
	if disabled.has("record/"+label) or disabled.has("resolver/arc"):
		return ""
	for hop in path_to(zone):
		if disabled.has("switch/"+hop) or disabled.has("gate/"+hop) or disabled.has("route/"+hop):
			return ""
	if src=="link/machine-"+str(registry.meta.seed) and not wifi.aps[wifi.joined].internet:
		return ""
	if wifi.domains.has(label):
		var token: String = wifi.domains[label]
		return "" if disabled.has("record/"+publications[token].name) else token
	return names.get("arc/"+label,"")

func path_to(zone: String) -> Array:
	var path := []
	while zone!="":
		path.append(zone)
		zone = segments[zone].via
	return path

## Internal reasons never leave the simulation through the user console.
func evaluate(src: String, target: String, kind := "") -> Dictionary:
	if not interfaces.has(src) or not online(src):
		return {"state":"disabled"}
	var local: Dictionary = interfaces[src]
	var zone: String = zone_of(src)
	var public := publications.has(target)
	var dest: String = addresses.get(target,"")
	var key := ""
	if public:
		if src=="link/machine-"+str(registry.meta.seed) and not wifi.internet(self):
			return {"state":"unreachable"}
		if disabled.has("forward/"+target):
			return {"state":"filtered"}
		key = publications[target].service
		dest = services[key].interface
		if kind!="" and kind!=services[key].kind:
			return {"state":"refused"}
		kind = services[key].kind
	elif dest=="":
		return {"state":"unreachable"}
	else:
		key = dest+"/"+kind
	var remote: Dictionary = interfaces[dest]
	var other: String = zone_of(dest)
	var route := [zone]
	if zone!=other or public:
		if not public and (segments[zone].via!="exchange" or segments[other].via!="exchange"):
			return {"state":"filtered"}
		route = path_to(zone)
		var reverse := path_to(other)
		if not public:
			route.pop_back()
			reverse.pop_back()
		reverse.reverse()
		route.append_array(reverse.slice(1))
	var rate := mini(local.capacity,remote.capacity)
	var delay := 0
	for hop in route:
		if disabled.has("switch/"+hop) or (route.size()>1 and (disabled.has("gate/"+hop) or disabled.has("route/"+hop))):
			return {"state":"unreachable"}
		rate = mini(rate,segments[hop].capacity)
		delay += segments[hop].delay
	if src=="link/machine-"+str(registry.meta.seed):
		rate = mini(rate,wifi.speed()*122)
		delay += (100-wifi.nearby[wifi.joined])/3
	var peer: String = "arc" if public else zone
	for pair in [[src,"out","arc" if public else other],[zone,"out","arc" if public else other],[other,"in",peer],[dest,"in",peer]]:
		var denied := permits(pair[0],pair[1],pair[2],kind)
		if denied!="":
			return {"state":"filtered","decision":denied}
	if not online(dest):
		return {"state":"timeout"}
	if kind!="" and (not services.has(key) or disabled.has(key)):
		return {"state":"refused"}
	return {"state":"reachable","route":route,"dest":dest,"service":key if kind!="" else "",
		"delay":delay,"rate":rate}
