# Changelog
Record implemented changes separately from proposals. Dates and version numbers describe documented milestones, not unverified releases.

## Unreleased
- Renamed the desktop operating system from Reed OS to GemOS, including the generated `gem-` laptop hostname prefix; legacy `reed-` saves migrate on load.
- Added tabs to Editor and Terminal. Closing Terminal stops its jobs. Jobs run in the background when you leave the desktop.
### Wireless redesign
- Consolidated all wireless wordlist candidates into one deduplicated `/usr/share/wordlists/universal.txt`, rewrote the wireless manuals around a canonical `man wifi` workflow, and clarified live capture status, station availability, failure reasons and completion notices. Recovered hidden networks now appear in Network Manager and connect.
- Fixed the survey network filter, clarified AP versus station signal labels, made live controls visible above the table, and added in-game wireless field notes in Documents.
- Replaced airscan and the tuning dial with simulated airmon-ng, airodump-ng, aireplay-ng and aircrack-ng: live tables, background jobs, virtual capture files and word lists, station presence from NPC schedules.
- Kali-style terminal with inline two-line prompt.
- One market per world (generator 2), with no market Wi-Fi. Start a new game.
### Phase 2.3C.1
- Added offline IPv4 addressing, scoped leases, wireless coverage and profiles, Network Manager and a taskbar indicator.
- Added interactive discovery, familiar terminal aliases, service reports, readable logs and eight guided objectives.
- Save v6 migrates v5 observations and retains assistance and wireless state. Human playtesting remains pending.

### Phase 2.3C
- Added the fictional Reed exchange, scoped names, ordered policies, services, timed sessions and bounded activity records.
- Added network commands, manuals, assistance levels, report redirection and a System panel section.
- Save v5 preserves the network and observed information. Older saves initialize networking from their world.
- Godot 4.8 Flatpak passed 154 headless checks. Scripted graphical report and restart checks passed. Owner verification remains pending.

### Phase 2.3A–2.3B
- Added Reed OS window management, Terminal, Files, Editor and System using independent registry device sessions.
- Added mutable files, permissions, history, simulated hardware and processes. Save v4 migrates versions 1–3.
- Increased walking speed from 2.7 to 3.3 m/s and added Left Shift to run at 5.8 m/s.
- Godot 4.8 Flatpak passed 123 headless checks. Scripted graphical input and restart checks passed. Human playtest pending.

### Added (Phase 2.2D)
- Explorable flat neighbourhood built from registry properties; working front door; layout, collision, transition and persistence tests.
### Changed
- Save format 3 records indoors/outdoors. Version 1 and 2 saves migrate; originals kept. Validator now limits plot coordinates to the street grid.
### Added (Phase 2.2A-2.2C)
- Seeded persistent world: people, one corporation, properties, devices, accounts, relationships, records and schedules, with validation, developer tools and tests (WORLD.md).
### Changed
- Save format 2 stores the world. Phase 2.1 saves migrate; original kept.
### Fixed
- Saving over a damaged or incompatible save now keeps a copy of it first.
### Design
- Revised direction to standalone low-poly hacking immersive sim and survival horror.
- Added design, architecture, roadmap, engineering and independent review documents.
- Proposed procedural population, fictional internet, device tiers, economy and evidence-limited adversaries.
- Optional LLM dialogue with engine authority and offline fallback.
### Status
Phase 2.1 adds an offline Godot residence, movement and laptop interaction, desktop, virtual terminal and files, settings, continuous lighting and time, and one versioned manual save. Godot 4.8 Flatpak passed headless startup and 18 checks. The owner verified launch, saving, terminal commands and fullscreen. Export validation remains pending.
- Established the Godot project under game/ as the official PBHE foundation.
