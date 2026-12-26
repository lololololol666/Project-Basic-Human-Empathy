# Engineering instructions
Read GAME_DESIGN.md, ARCHITECTURE.md, ROADMAP.md and CHANGELOG.md before changes. Owner controls creative direction; ChatGPT coordinates engineering; Codex implements scoped tasks; Claude provides independent review when available.

Preserve the dark immersive hacking survival-horror identity. Do not turn the player into an authorized investigator or replace computer depth with generic riddles. Treat brainstormed details and proposed defaults as provisional. Ask before major scope or architecture changes.

Work in small reviewable branches. Inspect existing files and tests first. The Godot project under game/ is the official PBHE foundation. Preserve unrelated work and licensing. Do not force-push or merge without authorization. Record assumptions, changed files, tests actually run, results and blockers. Never claim untested features work. Update relevant docs and changelog when behavior changes.

Use authoritative simulation and per-agent knowledge. No omniscient enemies, automatic hidden-compromise alerts or LLM state authority. Engine generates credentials. All hacking, wireless, criminal and forensic mechanics remain fictional and confined to game state; never implement real malware, credential theft, host shell access, real target scanning or operational evasion. No mandatory VM, paid API or host security changes. Do not disable antivirus or alter firewalls. Keep private data, API keys, real network addresses and saves out of repository. Use licensed assets.

Prefer offline-first, minimal dependencies, accessible UI and Linux/Windows exports. Provide simple installation and playtest instructions for a nontechnical owner. Run headless tests and export smoke tests where available; explicitly identify unavailable environments.
