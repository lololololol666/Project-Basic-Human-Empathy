# Reed exchange · Phase 2.3C

## First session

In the residence aim at the laptop and press **E**. Open Terminal. Enter one line
at a time. These names and addresses exist only inside the save.

```text
nethelp guided
netinfo
routes
recon
resolve beacon.reed
reach beacon.reed
probe beacon.reed > ~/notice
cat ~/notice
link beacon.reed bulletin
connections
hosts
netlog
```

A segment is a group of nearby interfaces. Each interface has an address.
A gateway links segments. Names are shortcuts for addresses. A service is a
particular function offered at an address. A reply does not grant access.

Open **Files** → **notice** to read the same report in Editor. Open **System**
and scroll below processes for link status, sessions and observations. To end
a session, use `unlink 1` with the number shown by `connections`. Try
`reach absent` to see a missing record. **Esc** leaves Reed. Pause and save
the game to keep reports and observations.

| Command | What it shows or changes |
|---|---|
| nethelp [guided/standard/unassisted] | Help or hint level for the current world session |
| netinfo | Local hardware token, link, address, capacity and gateway |
| routes | Local prefix and configured route to the exchange |
| resolve name | Current name binding from this network |
| reach name | Observable reply and simulated delay |
| recon | Responding neighbours and listed public services |
| probe name | Advertised category, software, version and login requirement |
| hosts | Most recent observation per address, including simulation timestamp |
| link name category | Request a simulated session without signing in |
| connections | Current local session IDs, rate and state |
| unlink number | Close a local session |
| netlog | Recent local outcomes |

Use `man probe` or `man` followed by any command above. Standard provides
failure hints. Guided adds examples. Unassisted hides automatic hints.
Manuals remain available. Commands support existing history, completion and
virtual `>` or `>>` report output. Redirection still performs the action.
Use `probe` again after a broad discovery to refresh detailed observations.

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
- Each segment has a unique prefix. Internal tokens such as `r5~53` use a
  deterministic ordinal. Public tokens such as `arc~100` forward to one
  bound service. Only bulletin and mail are published. Name scope includes
  the local segment, permitted corporate records and public aliases.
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
- The last 96 events are shared storage. Source records and service receipts
  are selected by interface. A failed attempt does not notify a hidden
  recipient. The player projection restricts logs to local outgoing actions.
  `hosts` retains a separate timestamped snapshot per observed address.
  Hidden changes never refresh it. New observations replace old detail.
- `net_console.gd` supplies terminal and System projections. Neither exposes
  raw policy decisions or server identities. Help levels affect text only.
  Phase 2.3D can attach session capabilities after establishment and use
  service ID, version, binding and authentication metadata. No authentication,
  remote shell, exploitation, browser, remote acquisition or adversary AI yet.

## Save v5

The network section stores the blueprint, disabled assets, event ring,
observations and endpoint references for open sessions. Load checks the full
blueprint against the deterministic model from the saved world and validates
overrides, references, observations and open bindings before swapping state.
Open sessions produce interruption records on reload. Live handles and hint
level reset. Changes to generation require a blueprint migration. Versions
1–4 derive missing network data. Existing v4 computer data loads directly.
Older backup handling continues, including the first .v4.bak on overwrite.
The 8 MiB total limit still applies.

## Verification and scale

From the repository root use the README regression command. Targeted commands
use `flatpak run org.godotengine.Godot --headless --path game --script res://tools/check_network.gd`.
Append `-- --benchmark` for measurements. For the scripted graphics workflow
omit `--headless` and append `-- --graphical`, then repeat with `--resume`
after `--graphical`. These use separate test saves.

Linux Godot 4.8 Flatpak, seed 37, one sample per size with a fresh slot.
World includes network construction. Fabric measures a separate build.
Lookup and route are means of 1,000 calls, discovery of 100. Measurements
precede the final receipt field and active-session count validation.

| NPCs | World ms | Fabric ms | Resolve µs | Route µs | Discovery µs | Save ms | Load ms | Bytes |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 24 | 2.70 | 0.42 | 1.98 | 12.21 | 35.04 | 3.34 | 5.26 | 87856 |
| 200 | 22.44 | 3.44 | 1.96 | 11.87 | 34.69 | 29.16 | 45.26 | 701447 |
| 1000 | 121.75 | 19.11 | 1.98 | 12.03 | 34.98 | 150.99 | 232.36 | 3472506 |

Discovery checks only local members and public listings. Load validates the
whole world synchronously. Menu previews and backup checks also read saves,
so large populations can cause visible pauses. Compared with the earlier
1,000 NPC laptop sample, this save used about 0.99 MB more and loaded about
70 ms slower. These are individual development runs, not frame rate tests.
