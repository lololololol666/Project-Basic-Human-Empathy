extends RefCounted
## Coverage follows the stationary laptop's property. Recompute only on relocation.
## All networks, devices and passphrases here are fictional simulation data.
const Layout = preload("layout.gd")
const Registry = preload("population/registry.gd")
const START := 22 * 3600
const WEAK := -77
const WORDLISTS := {
	"orvel":["anchor","bridge","canyon","delta","ember","falcon","glacier","harbor","island","jetty","lagoon","meadow","nectar","orchard","prairie","summit"],
	"kettle":["anise","basil","clove","cumin","fennel","ginger","mace","nutmeg","paprika","pepper","saffron","sage","sumac","thyme","vanilla","wasabi"],
	"brightline":["array","beacon","cipher","dynamo","encoder","filter","grid","handset","lattice","matrix","node","packet","relay","signal","tensor","vector"],
	"pets":["biscuit","bubbles","clover","coco","luna","mango","mochi","noodle","olive","peanut","pickle","pumpkin","shadow","sprout","waffle","ziggy"],
	"garden":["aster","bramble","cedar","dahlia","fern","hazel","iris","jasmine","laurel","lilac","maple","moss","orchid","poppy","willow","yarrow"],
	"stars":["altair","andromeda","antares","aquila","cassini","comet","cygnus","draco","lyra","meteor","nebula","nova","orion","pulsar","quasar","vega"]}
const NAMES := {"orvel":"ORVEL","kettle":"Kettle","brightline":"BrightLine",
	"pets":"PawPrints","garden":"PottingShed","stars":"NightSky"}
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
var visited := {}
var solved := {}
var echoes := {}
var secrets := {}
var registry: Dictionary
var tools = preload("air.gd").new()
var _stations := {}


func build(net):
	var plan := Layout.build(net.registry)
	home = plan.home
	registry = net.registry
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
	var origin: Vector3 = plan.buildings[home].center
	var neighbors := []
	for id in plan.buildings:
		var building: Dictionary = plan.buildings[id]
		# The market has no public Wi-Fi.
		if id==home or building.type=="commercial":
			continue
		var office: bool = building.type=="corporate_office"
		if not office:
			neighbors.append(id)
		var zone: String = "exchange" if office else id
		var code: String = (str(seed_id)+"/"+id).sha256_text().to_upper()
		aps[id] = {"ssid":org+"-Staff" if office else "","zone":zone,
			"center":[int(building.center.x*10),int(building.center.z*10)],
			"radius":85 if office else 42,"security":"WPA2","hidden":not office and _number(code+"h")%6==0,
			"internet":true,"channel":[1,6,11][_number(code)%3],"speed":72,
			"bssid":"02:%s:%s:%s:%s:%s" % [code.substr(0,2),code.substr(2,2),code.substr(4,2),code.substr(6,2),code.substr(8,2)]}
	# The nearest homes are in range. Two that have a device connected at the
	# start use guessable passphrases; a third does not.
	neighbors.sort_custom(func(a,b): return origin.distance_squared_to(plan.buildings[a].center)<origin.distance_squared_to(plan.buildings[b].center))
	# Prefer homes with someone awake at the start, so there is no forced wait.
	var lively := neighbors.filter(func(id): return stations(id,START).any(func(s): return s.state!="asleep"))
	var present := neighbors.filter(func(id): return not lively.has(id) and not stations(id,START).is_empty())
	var easy: Array = (lively+present).slice(0,2)
	var near: Array = easy.duplicate()
	for id in neighbors:
		if near.size()<3 and not near.has(id):
			near.append(id)
	for id in near:
		aps[id].hidden = false
		aps[id].radius = maxi(60,ceili(origin.distance_to(plan.buildings[id].center)*1.5))
	for id in aps:
		var base := "%d/%s" % [seed_id,id]
		var guessable: bool = easy.has(id) or (not near.has(id) and aps[id].zone!="exchange" and _number(base+"/weak")%2==0)
		var list: String = WORDLISTS.keys()[_number(base+"/list")%WORDLISTS.size()] if guessable else ""
		var key: String = (base+"/strong").sha256_text().left(16)
		if list!="":
			key = WORDLISTS[list][_number(base+"/word")%16]+str(1975+_number(base+"/year")%30)
		secrets[id] = {"list":list,"key":key}
		keys[id] = key
		if aps[id].zone!="exchange":
			aps[id].ssid = "%s-%s" % [NAMES[list] if list!="" else "HomeNet",aps[id].bssid.right(5).replace(":","")]
	relocate(origin)

static func _number(text: String) -> int:
	return text.sha256_text().left(7).hex_to_int()

## A shipped word list: each word followed by a year.
static func lines(list: String) -> String:
	var out := PackedStringArray()
	for word in WORDLISTS[list]:
		for year in range(1975,2005):
			out.append(word+str(year))
	return "\n".join(out)+"\n"

## Devices belonging to a home: each resident's phone and any computer left on.
func _devices(id: String) -> Array:
	if not _stations.has(id):
		var found := []
		for person in Registry.residents(registry,id):
			if person.is_player:
				continue
			found.append({"person":person.id,"phone":true,"key":person.id+"/phone"})
			for device in Registry.devices_of(registry,person.id):
				if device.property_id==id and device.status=="online":
					found.append({"person":person.id,"phone":false,"key":device.id})
		for i in found.size():
			var code: String = (str(registry.meta.seed)+"/"+found[i].key).sha256_text().to_upper()
			found[i].mac = "06:%s:%s:%s:%s:%s" % [code.substr(0,2),code.substr(2,2),code.substr(4,2),code.substr(6,2),code.substr(8,2)]
			found[i].offset = 6 if i==0 else _number(code)%17-10
		_stations[id] = found
	return _stations[id]

## Devices associated right now, following their owners' schedules. A phone
## leaves with its owner; a computer stays. state: busy, idle or asleep.
func stations(id: String, now: float) -> Array:
	var result := []
	for d in _devices(id):
		var block := Registry.activity(registry,d.person,now)
		var at_home: bool = block.property_id==id
		if d.phone and not at_home:
			continue
		var state := "idle"
		if at_home and block.activity!="sleep":
			state = "busy"
		elif at_home and d.phone:
			state = "asleep"
		result.append({"mac":d.mac,"state":state,"offset":d.offset})
	return result

## Received power in dBm.
func power(id: String) -> int:
	return -90+int(nearby.get(id,0)*0.55)

func by_bssid(bssid: String) -> String:
	for id in aps:
		if aps[id].bssid==bssid.to_upper():
			return id
	return ""

func recovered(id: String) -> String:
	return keys[id] if solved.has(id) else ""

func tick(net, now: float):
	tools.tick(net,now)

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
	if tools.monitor:
		return "Monitor mode"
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
		"blocked":blocked,"solved":solved,"echoes":echoes}

func restore(data) -> bool:
	if not data is Dictionary or data.size()!=8 or data.get("leases")!=leases or data.get("aps")!=aps:
		return false
	for field in ["profiles","visited","blocked","solved"]:
		if not data.get(field) is Dictionary:
			return false
		for id in data[field]:
			if not aps.has(id) or data[field][id]!=true:
				return false
	if not data.get("echoes") is Dictionary:
		return false
	for id in data.echoes:
		if not aps.has(id) or not data.echoes[id] is Dictionary:
			return false
		var devices: Array = _devices(id)
		for station in data.echoes[id]:
			if data.echoes[id][station]!=true or not devices.any(func(d): return d.mac==station):
				return false
	for id in data.solved:
		if secrets[id].list=="":
			return false
	if not data.get("joined") is String or (data.joined!="" and (not nearby.has(data.get("joined")) or not data.profiles.has(data.joined) or not data.visited.has(data.joined))):
		return false
	for field in ["profiles","visited","joined","blocked","solved","echoes"]:
		set(field,data[field])
	return true
