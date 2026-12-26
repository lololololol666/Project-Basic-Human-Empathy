# Reed OS networking · Phase 2.3C.1

## First session

Aim at the laptop and press **E**. Click the signal bars beside the clock or open **Network** from the desktop or Reed launcher. **System** also shows a summary and a shortcut. Everything here runs inside the game, including DNS, passwords and reports.

- **Wi-Fi** shows the current network first. SSID means the name of a wireless network. The percentage measures signal strength. Open networks need no password. WPA2 here means a simplified game password check. Never enter a real password. Home starts connected with a saved profile.
- Select a row to see its security and saved profile. **Disconnect** drops the current connection. **Connect** starts a short wait. A wrong password leaves the old link intact. **Refresh** lists advertised networks in range. A guest network may have local access only. Return home to restore normal access.
- Bars show connectivity. A cross indicates disconnection or unavailability, dots indicate connection in progress and an exclamation mark warns of weak signal or no internet. Hover for the state. Green means success, red failure, amber pending, warning or guidance, blue information and gray secondary or unknown data. A reply says nothing about trust.
- In **Training**, choose **Guided** for objectives and highlighted controls, **Standard** for brief hints or **Unassisted** for direct results. Manuals work in every mode. These preferences affect presentation and training only.

## Guided practice

In Terminal enter `training start`. Complete each action in order. Opening Network Manager from its own Training tab already satisfies the first objective.

1. Click the taskbar bars to identify the connected Wi-Fi.
2. Enter `ip addr` to see the laptop name and its local address.
3. Enter `ip route`. The default gateway is the router used to leave the local network.
4. Enter `nslookup NAME`, replacing NAME with the suggested public name. DNS translates a name to an address.
5. Enter `recon`. Use Up and Down, Enter on **Public listings**, then Enter on a host. Choosing the category performs discovery. A host offers functions on a network. It is distinct from a Wi-Fi name.
6. Choose **Inspect services**. Ports distinguish programs listening at the same address. A reply does not grant access. **Save report** writes under Documents. **Last observation** recalls stored evidence. Esc backs up one level at a time, then restores the normal prompt and history.
7. Try `ping missing.example`. A missing name differs from a host that refuses a service. Check Wi-Fi and DNS first.
8. Enter `probe NAME > ~/report.txt`, then `cat ~/report.txt`. Double-click the report in Files to read it in Editor. Use `hosts` to compare past observations.

Pause freezes progress. Resume restores it. Repeat goes back one objective. Skip advances one. Exit switches to Standard and retains progress. Start or restart begins again. Use the pause menu to save the game before quitting.

## Terminal reference

| Command | Purpose |
|---|---|
| `netinfo`, `ip addr`, `ipconfig` | Interface, address, mask, router, DNS, MAC and link |
| `routes`, `ip route`, `route` | Local subnet and default route |
| `resolve NAME`, `nslookup NAME` | Name lookup |
| `reach TARGET`, `ping TARGET` | Reply and delay in milliseconds |
| `recon` | Interactive category, target and action menus |
| `recon local`, `recon hidden`, `recon public`, `recon known` | Current devices, hidden wireless signals, public listings or remembered hosts |
| `probe TARGET` | Advertised ports, transport, service, software and access |
| `hosts` | Last inspection or reachability record per host |
| `link TARGET https`, `link TARGET smtp` | Request an available simulated session |
| `connections`, `netstat` | Local session IDs, endpoints, state, Mbps and change time |
| `unlink NUMBER` | Close a session |
| `netlog` | Recent local outcomes in game day and time |
| `nethelp` | Show assistance, or supply guided, standard or unassisted |
| `training ACTION` | start, pause, resume, repeat, skip, exit or restart |
| `man COMMAND` | Built-in help |

TARGET accepts a visible IPv4 address or name. Use `>` to replace a virtual report and `>>` to append. Redirection still performs the action. For a discovery report specify a category. Outside menus, Up and Down browse history and Tab completes commands or paths.

## Addressing and radio model

The stationary laptop uses wlan0 with a simulated seed-derived MAC. Home uses 192.168.1.0/24. Other segments use separate /24 networks under 10.0.0.0/8. The mask 255.255.255.0 leaves the last number for hosts. The router and DNS use .1, static assignments start at .10 and the laptop receives a stable per-network DHCP-style lease in .180–.229. Disconnect deactivates the lease. Switching changes the subnet, route, discovery and available services and interrupts sessions.

Public listings use documentation addresses 203.0.113.100 and .101 and generated www and mail names under .example. Original identifiers remain private keys for compatibility. No host network API is involved.

Wireless builds one access point per building. Coverage uses distance to the residence laptop, cached until relocation. Residential, shop and office radii are 42, 135 and 85 world units. Shops offer guest access, with external access at the first shop. Offices and selected homes are hidden. Hidden discovery is informational. The manager lists advertised networks only. Signal affects link speed and delay. Association takes 30 game seconds. There is no packet exchange, radio interference, Ethernet or portable laptop movement.

## Authoritative model

World owns one Network. Computers reference that object, and only the local
laptop has a player console. No runtime dependencies, sockets, host utilities,
real addresses or name services are involved. Files stay on simulated devices.

- `fabric.gd` builds version 1 from the saved seed and sorted registry IDs
  with a separate RNG stream. Hardware tokens, capacity, delay, service
  versions, connection limits, local services and department grants vary.
  Each device starts with one interface. The device index stores lists.
- Residential and shop segments reference property IDs. Department segments
  reference departments. Corporate routing crosses the exchange hub. The
  file and mail devices use a server segment. The directory lives in a
  restricted segment. The public backbone carries selected mappings.
  Switch, gateway, resolver and parent route are logical assets per segment.
  No extra population devices or UI nodes are allocated.
- Public mappings forward to one service. Name scope includes the local
  segment, permitted corporate records and public aliases.
- A connection evaluates interface and registry power, forwarding, parent
  paths, switch and gateway availability, ordered policies and the endpoint.
  Private cross-segment traffic requires a corporate path. The first matching
  enabled rule wins at each device and segment boundary. All boundaries must
  permit traffic. Staff outbound is allowed. Department grants govern files,
  and only IT receives the directory grant. Filtering exposes a missing reply.
- `network.gd` owns operational overrides, observations, bounded evidence and
  sessions. Use `set_enabled` for named assets, including rules, records and
  mappings. The generated configuration is fixed for blueprint version 1.
  Future editable allocations and software updates need versioned overrides.
- Lookups and diagnostic summaries return immediately. Session requests log
  an attempt, then connect, time out or are refused. The world clock advances
  connecting sessions to established. Pause stops time. Finite synthetic
  transfers finish after aggregate route delay plus KiB divided by bottleneck
  KiB/s. No individual packets, contention or file transfers. Idle sessions
  remain until closed, interrupted or reloaded. Only active sessions incur
  recurring work. Endpoint capacity is shared.
- The last 512 events are shared storage. Source records and service receipts
  are selected by interface. A failed attempt does not notify a hidden
  recipient. The player projection restricts logs to local outgoing actions.
  `hosts` retains a separate timestamped snapshot per observed address.
  Hidden changes never refresh it. Discovery preserves detailed inspection.
  Probe again to refresh. Observations older than one game hour show as stale.
  The shared cap bounds memory and save size to 512 small event dictionaries.
  Heavy activity can evict old evidence across all interfaces.
- `net_console.gd` supplies terminal and System projections. Neither exposes
  raw policy decisions or server identities. Help levels affect text only.
  Phase 2.3D can attach session capabilities after establishment and use
  service ID, version, binding and authentication metadata. No authentication,
  remote shell, exploitation, browser, remote acquisition or adversary AI yet.

## Save v6

The loader validates the deterministic blueprint, operational changes, observations, event ring, session references and wireless state before replacing the live world. Wireless configuration, profiles, visits, active membership, leases, assistance and lesson position persist. Open sessions become interrupted records. Pending joins, windows and selector position reset.

Versions 1–4 derive missing network data. Version 5 retains the original blueprint and outages, converts observed service descriptions and adds home Wi-Fi defaults. Old virtual text files remain unchanged. Loading alone leaves the original slot intact. The first overwrite preserves a versioned backup alongside the rolling backup. The total save limit remains 8 MiB. Changing generated assignments requires a migration.

## Verification and scale

From the repository root use the README regression command. Targeted commands
use `flatpak run org.godotengine.Godot --headless --path game --script res://tools/check_network.gd`.
Append `-- --benchmark` for measurements. For the scripted graphics workflow
omit `--headless` and append `-- --graphical`, then repeat with `--resume`
after `--graphical`. These use separate test saves.

Linux Godot 4.8 Flatpak, seed 37, one sample per size with a fresh slot.
World includes network construction. Fabric measures a separate build.
Lookup and route are means of 1,000 calls, discovery of 100. Discovery measures the engine query, excluding UI rendering.

| NPCs | World ms | Fabric ms | Resolve µs | Route µs | Discovery µs | Save ms | Load ms | Bytes |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 24 | 2.88 | 0.57 | 3.57 | 17.46 | 55.47 | 3.58 | 5.44 | 91576 |
| 200 | 23.32 | 4.07 | 3.48 | 16.72 | 55.19 | 29.29 | 47.65 | 727519 |
| 1000 | 124.72 | 24.29 | 3.47 | 16.76 | 55.37 | 153.76 | 245.49 | 3598365 |

Load validates the world synchronously. Large saves may cause pauses during menu preview and backup checks. Frame rate and exported builds remain unmeasured.
