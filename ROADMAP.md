# PBHE Development Roadmap

Milestones are scope gates, not promised dates. This document records the long-term ambition as well as the current development sequence. Planned features are not implementation claims; provisional designs require owner approval before implementation. GAME_DESIGN.md and ARCHITECTURE.md provide the baseline and technical boundaries; where older wording conflicts with the owner decisions recorded here, use the newer decisions and reconcile the relevant documents before implementation.

## Direction and scope

PBHE is a single-player hacking immersive sim and survival horror sandbox. The player is an independent operator, not an authorized investigator. Computer simulation is the primary depth; physical survival, economics, investigations and horror must interact with it. The world should support independent objectives, contracts, discovery, moral choices and emergent stories rather than a fixed sequence of puzzles.

- Start with one deeply simulated procedural corporation and a persistent surrounding population. Expand the fictional internet before expanding the number of equally detailed corporations.
- Generate consistent identities, devices, records, organizations, accounts and evidence. Discover information through gameplay, not hidden-state access.
- OPSEC is a central, demanding long-term mechanic. Carelessness can have delayed and severe consequences.
- Physical combat is intended to be direct gameplay, not merely an abstract menu or dice roll. Exact mechanics remain open.
- No player relationship-management system, mandatory personal scheduling routine, employment ladder or corporate rank progression. NPC schedules, background associations and organizational roles remain simulation data. The player's family exists off-map in name and narrative only.
- All computer, wireless, criminal and forensic mechanics are fictional game-state systems. No host shell, real targets, operational malware or real-world evasion guidance. Offline-first; no mandatory VM or paid AI.

## Phase 2: immersive foundations

### 2.1: Godot foundation (implemented)
- Low-poly residence, first-person movement, laptop interaction, menu, settings, continuous clock and day/night.
- Local desktop, virtual terminal, files and manual save/load.
- Owner verified launch, saving, terminal commands and fullscreen. Linux/Windows export and performance validation remain open.

### 2.2: persistent world
- 2.2A-C: seeded population, one corporation, departments, properties, devices, accounts, records, background associations and NPC schedules; stable identifiers, validation and persistence. Implemented and tested.
- 2.2D: explorable prototype neighborhood, doors, collision and location persistence. Owner playtest passed. The flat generated neighborhood is a prototype, not the final map.
- 2.2E: generation progress screen and clear loading feedback remain pending.
- Initially target 10-35 people, with 24 as the working default. Expand only when simulation quality and measured performance justify it.

### 2.3: computer and network foundation
- 2.3A-B: shared device simulation, independent virtual files, permissions, processes and GemOS desktop with Terminal, Files, Editor and System. Owner graphical checks passed.
- 2.3C/C.1: fictional Reed exchange, routing, service metadata, observations, IPv4, wireless coverage, profiles, Network Manager and offline start. Redesigned simulated wireless tools, virtual captures, background jobs and field notes; owner verified wireless connection workflow. Terminal and Editor tabs persist during the current game session; restart persistence is deferred.
- GemOS rename and generated laptop hostname update completed.
- Current wireless refinement: consolidate themed lists into one universal list, clarify manuals and live feedback, investigate hidden-network connection issues. Pending implementation acceptance; longer-term password recovery redesign remains open.

### 2.3D: accounts, authentication and remote access (next major milestone)
- Make accounts, roles, credentials, permissions and session lifetimes functional across devices and services.
- Support persistent fictional remote sessions with meaningful guest, user and administrative access boundaries.
- Define synthetic service weaknesses, compatibility, prerequisites, outcomes and remediation; keep access mechanics bounded to the game.
- Make acquired files actual virtual filesystem objects with provenance and access restrictions.
- Integrate service access, process state, logs and filesystem changes through the authoritative simulation.
- Establish discoverable service documentation and useful failure feedback. No automatic solution disclosure.
- Apply the same underlying rules to player-owned and NPC-owned computers.

Gate: multiple reproducible access scenarios, correct permissions, session expiry/revocation, persistent remote changes, no hidden-state leaks or host access.

### 2.4: fictional internet foundation
- Browser, search, email, messaging, downloads and bookmarks within the simulated network.
- Public websites, business directories, employee and property records, news, forums, research pages and public service indexes.
- Generate pages on demand from shared world entities; records may be incomplete, outdated, misleading or private.
- Discover corporations and services through fictional search and service-index tools; no real internet scanning.
- Introduce shallow surrounding organizations and decoys so the primary corporation is not automatically identifiable.
- Introduce fictional underground sites, anonymous boards, information exchanges and markets with distinct access rules and content.
- Maintain offline starter paths and coherent links between documents, people, devices and locations.

### 2.5: economy and daily world operation
- Authoritative balances, transaction history, income, purchases, recurring bills and inventory.
- Income from fictional contracts, information trading and independent objectives; no mandatory career ladder.
- Costs for housing, electricity, connectivity, food, equipment, software, transport and recovery.
- NPC and corporate activity progresses with simulated time: service availability, work hours, transactions, deliveries and background events.
- Define pause, sleep/time acceleration and background job behavior without unnecessary real-time waiting. Offline progression remains a design decision.
- Meaningful economic tradeoffs, financial setbacks and recovery options.

Phase 2 gate: playable offline vertical slice connecting discovery, fictional access, information acquisition, money and persistent world consequences. Reproducible generation, current-version save/load, owner playtest and no hidden-state leaks.

## Phase 3: computer depth and underground ecosystem

### 3.1: GemOS and device ecosystem
- Mature window management, terminal, browser, email, messaging, file manager, editor, notes, settings and software management.
- Persistent virtual filesystem, accounts, processes, resource consumption, permissions, logs and device-specific state.
- Laptop, mobile and desktop categories with three proposed tiers each. Start with a Tier 1 laptop; balance portability, processing, memory, storage, battery, power and cost.
- Functional hardware upgrades and compatibility tradeoffs, not cosmetic statistics. Exact specifications remain open.
- Specialized corporate workstations and servers; independent device identities and security configurations.
- Decide restart persistence for desktop sessions, tabs and background jobs.

### 3.2: discovery, access and analysis tools
- Fictional network explorer, service index, vulnerability scanner, modular access framework and diagnostic utilities.
- Synthetic vulnerabilities with version compatibility, prerequisites, reliability, patching and limited access outcomes.
- Incomplete observations, stale reports, network segmentation and service availability; no omniscient scanners.
- Virtual packet, file, metadata, encryption and password analysis using synthetic data and game-specific mechanics.
- Meaningful wireless gameplay with coverage, obstructions, interference, equipment, bandwidth and simulated security differences. Revisit repetitive password recovery after usability refinement.
- Optional bounded in-game scripting and automation over discovered game entities; never execute host code.
- Guided, Standard and Unassisted assistance modes, separate from difficulty. Concise manuals, consistent terminology and clear failure recovery.

### 3.3: information and corporate depth
- Distinct departments, employee roles, internal communications, shared services, restricted files and operational records.
- Coherent public and private information, provenance, timestamps, authenticity, sensitivity and economic value.
- Discover hidden affiliations and misconduct through corroborated fictional evidence, not labels.
- Organizations may be legitimate, corrupt, criminal fronts or connected to fictional intelligence or organized-crime groups.
- Dark narratives may involve exploitation, trafficking, forced labor, corruption, disappearances, illegal experiments and financial crimes. Use original fictional organizations and appropriate content settings.
- Allow players to retain, trade, disclose or otherwise use acquired information through game-defined choices.

### 3.4: underground economy and player security
- Fictional software vendors, information brokers, underground forums, contracts, equipment and intelligence exchanges.
- Uncertain reliability, scams, rival buyers and possible stings driven by simulated actors.
- Player computers subject to the same simulated security rules as other devices: updates, permissions, logs, backups and observable compromise symptoms.
- Security tools and recovery choices must have real in-game effects without revealing hidden compromise automatically.
- Economic progression through better tools, devices, housing and options rather than arbitrary rank gates.

### 3.5: player networking and relay infrastructure (provisional)
- Give the player a simulated router and gateway they can configure and operate: local network membership, device addressing, port forwarding, access rules, service exposure, diagnostics, power and uptime constraints. All protocols, devices and traffic remain fictional engine state.
- Allow player-owned infrastructure to host game-state services and relays, including fictional command-and-control (C2) servers, reverse-session handlers, remote administration toolkits and forwarding or tunneling chains. These are simulated equivalents confined to the game, never real network tools, host shells, malware, target scanning or endpoints.
- Provide routers, relays, storage, power, bandwidth and software through in-game vendors, rewards or assembly, with meaningful tradeoffs in capability, reliability, cost, visibility and maintenance.
- Make remote sessions and relay chains persistent world state: reachability, credentials, device power, service availability and simulated time determine whether links work. Interruptions and failures produce observable diagnostics and recovery options rather than silent success.
- Integrate infrastructure with the knowledge and evidence model: logs, connection records, purchases, configuration history, physical ownership and simulated traffic create evidence and potential attribution. Reusing infrastructure links operations, while exposing services creates attack surface.
- Tie player networking directly to OPSEC and consequences: poorly secured routers, relays and remote tools can be discovered, compromised or traced through permitted observations. Adversaries act from acquired evidence, access and resources, never hidden omniscience. Compromise may expose credentials, files, money, location patterns or intelligence; recovery may require reconfiguration, replacement, relocation or fictional identity repair.
- Keep player networking interoperable with accounts and authentication (2.3D), device and process simulation (3.1), access tools (3.2), the underground market (3.4) and Phase 4 investigation and OPSEC rules.
- Manuals and feedback should explain prerequisites, failure causes, security tradeoffs and recovery without automatically solving objectives or revealing hidden compromise.

Gate: several meaningful approaches to objectives, useful information and tools, tested permissions and progression, coherent persistent state, accessible documentation, tested player-owned networking boundaries and no real network or host access.

## Phase 4: adversaries, OPSEC and consequences

### 4.1: knowledge and evidence foundation
- Separate authoritative world truth, player observations and each actor's beliefs.
- Store evidence source, time, confidence, provenance, ownership and access; allow stale or incorrect beliefs.
- Actors acquire and share information only through permitted simulated observations and events.
- UI exposes only information the player can actually know. No global danger meter or automatic hidden-compromise notification.
- Persistent digital, financial and physical evidence with causal links across systems.

### 4.2: investigations and independent actors
- Corporate security, independent hackers, authorities, criminal organizations and information brokers with distinct objectives, resources and constraints.
- Persistent rival identities, capabilities, motives and reputations. Actors may compete, investigate, abandon objectives, make mistakes or target other actors.
- Corporate responses include simulated account revocation, patching, investigation and reporting.
- Investigations develop over time and may connect previously unrelated evidence.
- Knowledge-Based Pursuit: searches and responses depend on acquired observations, confidence, last known information and available resources, never hidden player coordinates.
- Searches can fail or target incorrect locations; no teleporting enemies or unavoidable omniscient raids.

### 4.3: deep OPSEC and identity compromise
- OPSEC is a continuous responsibility, not a one-time upgrade or cosmetic score.
- Represent privacy, exposure and identity links through fictional game mechanics across accounts, devices, transactions, properties and physical events.
- Carelessness accumulates evidence; consequences may emerge much later and affect multiple parts of the player's life.
- Different factions have different knowledge, capabilities and willingness to share information.
- Simulated counter-compromise can affect player devices, accounts, money and acquired intelligence; symptoms must be observable rather than magically announced.
- Recovery consumes time, money and opportunities. Relocation, replacement equipment and fictional identity replacement are possible costly recovery systems, not universal resets.
- Player-owned network infrastructure, relays and remote tools are part of OPSEC: configuration, reuse and exposed services generate evidence and can become avenues for simulated counter-compromise.
- No guaranteed immunity, arbitrary punishment or real-world operational evasion procedures.

### 4.4: legal and criminal consequences
- Evidence-driven complaints, investigations, warrants, searches, seizure, arrest and legal outcomes.
- Potential fines, legal expenses, conviction and imprisonment; exact playable scope remains open.
- Criminal factions may use coercion, threats, financial harm, destruction of intelligence or physical attacks within fictional narrative systems.
- Serious outcomes require established causal evidence and faction capabilities.
- Integrate physical consequences with the Phase 5 world; prototype abstract investigation state first, not abstract player combat.

Gate: reproducible evidence-driven scenarios, meaningful prevention and recovery, bounded adversary resources, no omniscient AI, fair observable consequences and long-term persistence.

## Phase 5: physical world, survival and horror

### 5.1: map and residence direction (provisional)
- Proposed large handcrafted map with fixed terrain, roads, forests, towns, buildings and selected interiors; procedural residents, organizations, devices, records and events populate that geography.
- Proposed starting residence: rundown isolated woodland cabin, minimal furnishings and floor mattress.
- Isolation should create meaningful tradeoffs in connectivity, access to shops, travel, utilities and exposure.
- Do not rebuild the prototype map until computer gameplay is sufficiently meaningful and the owner approves the physical design.
- Stream or load nearby scenes and interiors; avoid unnecessary simulation of distant physical detail.

### 5.2: housing, transport and survival
- Potential rentals, purchased homes, apartments, motels, cabins, temporary accommodation, storage units and squatting.
- Property access, occupancy, rent, utilities, equipment storage, relocation and multiple properties.
- Portable devices and meaningful travel between residences, shops, public connectivity locations and other destinations.
- Transport, food, power and connectivity costs tied to the economy. Avoid mandatory personal schedule chores.
- Environmental differences in terrain, vegetation, weather, fog, lighting, sound and building interiors.
- Ordinary events such as deliveries, visitors, outages, vehicles, strange noises and equipment failures alongside genuine threats.
- No expensive CCTV simulation.

### 5.3: direct physical gameplay
- Direct first-person combat and physical defense are intended; exact controls, equipment, damage and balance require prototypes.
- Physical NPC presence, movement, perception and interactions near the player, with inexpensive background simulation elsewhere.
- Fictional physical crime and permanent NPC consequences may affect employment records, access, investigations and news.
- Abstract evidence and legal consequences connect physical events to the knowledge system. Equipment is not guaranteed immunity.
- Avoid instructional depictions of real-world crime or forensic evasion.

### 5.4: survival horror and escalation
- Horror emerges from uncertainty, isolation, established threats and consequences rather than constant scripted jumpscares.
- Distinct corporate, criminal and legal threats with different motives and constraints.
- The player's off-map family may be referenced or threatened in fictional narratives; no family management, simulated family residences or relationship gameplay.
- Severe coercion and rare lethal outcomes require established narrative and evidence; preserve meaningful player choices and content controls.
- Financial ruin, loss of equipment, loss of intelligence, relocation and recovery create lasting consequences.

Gate: meaningful physical exploration and direct gameplay supporting computer depth, believable threats, tested transitions and persistence, measured performance and owner acceptance.

## Phase 6: optional AI, dialogue and emergent campaigns

### 6.1: layered NPC behavior
- Baseline inexpensive schedules and rule-based behavior for all relevant NPCs.
- More detailed decision systems for active investigations, rivals and nearby actors.
- Optional LLM dialogue for selected interactions, not a requirement for intelligence or offline play.
- Engine controls availability, knowledge, permissions, credentials, disclosure and action outcomes.
- Minimal context, validated proposed intents, bounded calls, timeouts and deterministic offline fallback.
- No LLM authority over world state or access to arbitrary tools.

### 6.2: dialogue and narrative
- Fictional conversations, negotiation, coercion, bribery and information exchange through engine-gated mechanics.
- NPC motives and knowledge affect responses without adding player relationship meters or maintenance.
- Optional authored campaigns alongside emergent objectives and long-term stories.
- Independent player goals and moral choices; no forced authorized-investigator role.
- Difficulty and adaptive behavior may change resources and challenge, never grant hidden knowledge.
- Content settings for disturbing themes, readable presentation and reduced visual effects.

Gate: adversarial dialogue tests, privacy review, bounded cost, consistent state and complete offline playability.

## Release preparation
- Linux and Windows exports, installation and launch checks.
- Accessibility: readable text, contrast, scalable UI, input options and reduced effects.
- Performance measurements on representative hardware and worlds before increasing scale.
- Current-version save/load, corruption handling and regression coverage; decide release-era migration policy when formats stabilize. During early development, fresh saves are acceptable and new legacy migrations are not required unless approved.
- Asset provenance, licensing and third-party notices.
- Independent code review, owner acceptance, packaging and distribution.
- No release date or feature-completion claims without evidence.

## Development priorities and open decisions
Computer depth comes before large physical expansion. Build small integrated slices, test actual gameplay and preserve the authoritative simulation boundary. Do not implement every roadmap item at once.

Immediate sequence: finish wireless usability refinement, then design and implement Phase 2.3D. Later milestone ordering may change with documented rationale and owner approval.

Open decisions include final wireless recovery design, player networking and relay-system scope, map scale and layout, cabin details, economy balance, device specifications, combat mechanics, legal outcomes, difficulty, time acceleration, offline progression, content intensity and optional AI provider. These are ambitions and design questions, not permission to silently expand an implementation task.
