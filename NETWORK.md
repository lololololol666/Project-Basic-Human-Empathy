# GemOS networking

New games start offline. The wireless tools imitate a fictional Reed wireless console but are written from scratch in GDScript: they read and write game state and virtual files only.

For the canonical beginner walkthrough, use `man wifi` in Terminal.

```
airmon-ng start wlan0                              # monitor mode; Wi-Fi drops
airodump-ng wlan0mon                               # find a network (Ctrl+C to stop)
airodump-ng --bssid AP -c CH -w cap wlan0mon &     # record it in the background
aireplay-ng --deauth 5 -a AP -c STATION wlan0mon   # make one device reconnect
aircrack-ng -w /usr/share/wordlists/universal.txt cap-01.cap
airmon-ng stop wlan0mon                            # then join with Network Manager
```

- Each home's stations are its residents' phones (present when they are home, asleep when they sleep) and computers left online. A device arriving home also produces a handshake.
- A handshake needs the capture running on the network's channel with `-w`, a strong enough signal and an awake station. The live table shows each station's state and whether it can answer a pulse. Sleeping and weak stations do not answer.
- `/usr/share/wordlists/universal.txt` is the one shipped virtual word list. Some stronger networks use passphrases outside it. You can create custom word lists with one exact candidate per line; editing captures cannot grant a key.
- A recovered hidden network appears in Network Manager and can be selected normally. Monitor mode disconnects Wi-Fi and blocks Network Manager until you stop it.
- `jobs`, `fg`, `kill %N`, `&`, Ctrl+Z and Ctrl+C manage live tools. `man wifi` is the complete workflow; `man NAME` or `NAME --help` documents each tool, including failure recovery.
- Jobs and monitor mode end on reload. Each world has one market, without Wi-Fi.
- **Start a new game: saves from earlier builds are not supported.**

The signal bars open Network Manager. All visible networks need a password. A failed password leaves the current link intact. Switching interrupts sessions and changes the active lease, gateway and discovery scope.

## Terminal reference

| Command | Purpose |
|---|---|
| `netinfo`, `ip addr`, `ipconfig` | Interface, address, mask, router, DNS, MAC and link |
| `routes`, `ip route`, `route` | Local subnet and default route |
| `resolve NAME`, `nslookup NAME` | Name lookup |
| `reach TARGET`, `ping TARGET` | Reply and delay in milliseconds |
| `airmon-ng`, `airodump-ng`, `aireplay-ng`, `aircrack-ng` | Simulated wireless tools |
| `jobs`, `fg`, `kill` | Background tools |
| `recon local`, `recon public`, `recon known` | Current devices, public listings or remembered hosts |
| `probe TARGET` | Advertised ports, transport, service, software and access |
| `hosts` | Last inspection or reachability record per host |
| `link TARGET https`, `link TARGET smtp` | Request an available simulated session |
| `connections`, `netstat` | Local session IDs, endpoints, state, Mbps and change time |
| `unlink NUMBER` | Close a session |
| `netlog` | Recent local outcomes in game day and time |
| `man COMMAND` | Command documentation |

The offline simulation uses generated property locations, distance-based signal, synthetic activity and per-network private /24 leases. Public listings use documentation addresses and .example names. The wireless mechanics are entirely fictional. No wireless hardware, real passwords or host networking are involved.
