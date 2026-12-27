# Architecture
README.md describes the implemented subset. Remaining systems are proposals. GAME_DESIGN.md governs experience.

## Runtime
The official PBHE foundation is the offline Godot 4.8 Stable project in game/, using GDScript and the Compatibility renderer. Linux and Windows exports remain validation targets.

## Boundaries
Presentation (3D scenes, OS UI, audio) sends typed commands to authoritative simulation. Simulation validates commands, updates state and emits events. UI consumes player-visible projections only. No game terminal command executes host shell commands, accesses arbitrary host files, scans real networks or deploys malware. Fictional network addresses and sites never resolve externally. Optional AI provider is a separate opt-in adapter with restricted data and no tool execution.

## Modules
- World generator: seeded entity IDs, people, relationships, organizations, properties, records, devices and services; validate references.
- Clock/scheduler: continuous game time with fixed simulation ticks, queued events and explicit pause rules; rendering independent of simulation.
- Computer simulation: virtual files, accounts, permissions, services, fictional vulnerability definitions, network graph, device tiers and command registry.
- Economy: ledger, balances, recurring bills, purchases and inventory; atomic transactions.
- Knowledge/evidence: per-agent observations, source, timestamp, confidence and provenance. World truth separate from beliefs and player-visible information.
- Adversaries: rule-based state machines and scheduled decisions using only agent knowledge; actions require capabilities and preconditions. Searches use bounded areas and observations, not hidden player coordinates.
- Physical world: locations, occupancy, movement, interaction and abstract evidence; load nearby scenes only.
- Dialogue: engine checks speaker availability, knowledge, permissions, relationship and allowed disclosure before constructing a minimal context. LLM returns dialogue or proposed intent; validate schema and reject unauthorized state changes. No invented credentials or direct state mutation. Timeout, rate limit and offline fallback.
- Persistence: versioned saves, atomic writes, backups, seed and RNG state, event queue, simulation time and entity state. Keep secrets and saves out of Git.
- UI: desktop windows, terminal, browser, mail, file explorer, settings and accessible alerts; no hidden-state leakage.

## Implemented: world foundation
See WORLD.md for the schema, generation stages, seed rules, persistence, validation and the physical layout.

## Computer simulation
See [COMPUTER.md](COMPUTER.md) for the registry-backed sessions, mutable virtual files, command handlers, window manager and v4 save contract.

## Simulated networking
World owns the [Reed exchange](NETWORK.md). Registry devices share its routing, service and connection model. Wireless derives coverage from property geometry and supplies active membership and IPv4 mappings to the fabric. Terminal, System, the tray and Network Manager share this state. Only observable results enter the host inventory.

## Proposed layout
game/project.godot, game/scenes/, game/scripts/sim/, game/scripts/ui/, game/scripts/ai/, game/data/, game/tests/, docs/. Keep assets licensed and document provenance.

## Tests and invariants
Seed reproducibility; valid references; permission checks; no host command execution; no external network access by simulated tools; agent cannot act on unknown evidence; no alert without observable event; clock advances once per tick; economy balances reconcile; save/load round trip; invalid LLM output rejected; offline fallback. Add headless tests and manual Linux/Windows export smoke tests. Benchmark representative 10–35 NPC worlds before increasing scale. No performance claims until measured.

## Decisions pending
Long-term save format, tick rate, renderer benchmarks and provider choice require implementation evidence. Prefer simple data structures over premature distributed services.
