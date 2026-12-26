extends RefCounted
## Coverage follows the stationary laptop's property. Recompute only on relocation.
const Layout = preload("layout.gd")
var aps := {}
var nearby := {}
var profiles := {}
var keys := {}
var home := ""
var joined := ""
var pending := ""
var ready := 0.0
var ips := {}
var reverse := {}
var leases := {}
var zone_ip := {}
var domains := {}
var mac := ""
var blocked := {}
var mode := "standard"
var lesson := -1
var paused := false
var visited := {}
var last := ""

func build(net):
	var plan := Layout.build(net.registry)
	home = plan.home
	joined = home
	profiles[home] = true
	visited[home] = true
	var seed_id: int = net.registry.meta.seed
	mac = "02:52:%02X:%02X:%02X:%02X" % [(seed_id>>24)&255,(seed_id>>16)&255,(seed_id>>8)&255,seed_id&255]
	var org: String = net.registry.organizations[net.registry.meta.corporation_id].name.get_slice(" ",0)
	var number := 0
	for zone in net.segments:
		number += 1
		zone_ip[zone] = "192.168.1." if zone==home else "10.%d.%d." % [number/256,number%256]
		var index := 10
		for nic in net.members.get(zone,[]):
			var token: String = net.interfaces[nic].address
			var address: String = zone_ip[zone]+str(index)
			ips[token] = address
			reverse[address] = token
			index += 1
		leases[zone] = zone_ip[zone]+str(180+seed_id%50)
	var serial := 0
	for token in net.publications:
		var domain := ("www." if serial==0 else "mail.")+org.to_lower()+".example"
		domains[domain] = token
		ips[token] = "203.0.113."+str(100+serial)
		reverse[ips[token]] = token
		serial += 1
	var first_shop := true
	for id in plan.buildings:
		var building: Dictionary = plan.buildings[id]
		var tag := str((seed_id+int(id.right(4)))%9000+1000)
		var shop: bool = building.type=="commercial"
		var office: bool = building.type=="corporate_office"
		var zone: String = "exchange" if office else id
		var ssid := "HomeWiFi-"+tag
		if shop:
			ssid = "Market-"+tag+"-Guest"
		if office:
			ssid = org+"-Staff-"+tag
		var hidden: bool = id!=home and not shop and (office or int(id.right(4))%5==0)
		var radius := 135 if shop else (85 if office else 42)
		aps[id] = {"ssid":ssid,"zone":zone,"center":[int(building.center.x*10),int(building.center.z*10)],"radius":radius,
			"security":"Open" if shop else "WPA2","hidden":hidden,"internet":not shop or first_shop,
			"speed":24 if shop else 72}
		if shop:
			first_shop = false
		else:
			keys[id] = (tag+str(seed_id)+id).sha256_text().left(12)
	relocate(plan.buildings[home].center)

func relocate(point: Vector3):
	nearby.clear()
	for id in aps:
		var ap: Dictionary = aps[id]
		var strength := roundi(100.0*(1.0-Vector2(point.x,point.z).distance_to(Vector2(ap.center[0],ap.center[1])/10.0)/ap.radius))
		if strength>0:
			nearby[id] = strength

func available(hidden := false) -> Array:
	var result := nearby.keys().filter(func(id): return aps[id].hidden==hidden)
	result.sort_custom(func(a,b): return (nearby[a]+(101 if a==joined else 0))>(nearby[b]+(101 if b==joined else 0)))
	return result

func active(id: String) -> bool:
	return nearby.has(id) and not blocked.has(id)

func zone() -> String:
	return aps[joined].zone if joined!="" else home

func gateway() -> String:
	return zone_ip[zone()]+"1"

func speed() -> int:
	return maxi(1,aps[joined].speed*nearby[joined]/100) if active(joined) else 0

func internet(net) -> bool:
	if not active(joined) or not aps[joined].internet or not net.online(net.player):
		return false
	for hop in net.path_to(zone()):
		for part in ["switch/","gate/","route/"]:
			if net.disabled.has(part+hop):
				return false
	return true

func status(net) -> String:
	if pending!="":
		return "Connecting"
	if joined=="":
		return "Disconnected"
	if not net.online(net.player):
		return "Unavailable"
	if not internet(net):
		return "No internet"
	return "Weak signal" if nearby[joined]<35 else "Connected"

func address(net,token: String) -> String:
	if token==net.interfaces[net.player].address:
		return leases[zone()]
	return ips.get(token,"")

func snapshot() -> Dictionary:
	return {"aps":aps,"profiles":profiles,"visited":visited,"joined":joined,"leases":leases,
		"blocked":blocked,"mode":mode,"lesson":lesson,"paused":paused}

func restore(data) -> bool:
	if not data is Dictionary or data.size()!=9 or data.get("leases")!=leases or data.get("aps")!=aps:
		return false
	if data.get("mode") not in ["guided","standard","unassisted"] or not data.get("paused") is bool:
		return false
	if not data.get("lesson") is int or data.lesson < -1 or data.lesson>8:
		return false
	for field in ["profiles","visited","blocked"]:
		if not data.get(field) is Dictionary:
			return false
		for id in data[field]:
			if not aps.has(id) or data[field][id]!=true:
				return false
	if not data.get("joined") is String or (data.joined!="" and (not nearby.has(data.get("joined")) or not data.profiles.has(data.joined) or not data.visited.has(data.joined))):
		return false
	for field in ["profiles","visited","joined","blocked","mode","lesson","paused"]:
		set(field,data[field])
	return true
