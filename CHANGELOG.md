# Changelog
Record implemented changes separately from proposals. Dates and version numbers describe documented milestones, not unverified releases.

## Unreleased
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
