SLAICLIND | PHASE 1 | v0.1.0
============================
A local, single-player corporate investigation prototype. (NO THIS IS A SNACKY SNARPY EVIL SIM I WANT IT THE PLAYER BE SUPER HECKIN UNWHOLESOME AND EVIL O ALGO THE COMPUTER THE PLAYER IS AGAINTS IT SUPPOSED TO BE THE "corporate investigation" TEAM NOT THE PLAYER WE ARE SUPPOSED TO BE EVIL!!!!) *Whips*

BAZZITE INSTALLATION
1. Extract this ZIP using your file manager. Open a terminal in the
   extracted Slaiclind-Phase1 folder (right-click > Open Terminal Here).
2. Run: bash Install-Slaiclind.sh
3. Run: bash ~/Slaiclind/Start-Slaiclind.sh
4. Open http://127.0.0.1:8766/ in your browser if it does not open.
   Keep the terminal open; Ctrl+C stops the dashboard. Your save persists.
   If the port is busy: bash ~/Slaiclind/Start-Slaiclind.sh --port 8770
5. Begin with mail or help. Case 001 is an introductory investigation.

OPTIONAL STANDALONE TERMINAL
  bash ~/Slaiclind/Start-Terminal.sh
This uses the same save as the dashboard. Type exit to leave.

WINDOWS 11 SETUP (OPTIONAL FOR PHASE 1)
1. Transfer ~/Slaiclind/Windows-Setup.zip into the Windows 11 VM using
   your existing VM file-transfer method. The generated ZIP includes
   the same corporate identity as your game. Extract all files.
2. Double-click Setup-Corporate.bat. No administrator rights required.
   It writes fictional records beneath %LOCALAPPDATA%\Slaiclind\Corporate.
   It does not add users, services, persistence, or modify Defender.
3. Optional connectivity check: put both machines on your own Radmin
   network. On Bazzite run bash ~/Slaiclind/Start-Link-Test.sh and enter
   its Radmin IPv4 (26.x.x.x). Then run Test-Link.bat in Windows and
   enter the address, port and one-time token shown in Bazzite.
   Only a fixed test response is supported. The listener closes after
   a successful request, five minutes, or Ctrl+C. The dashboard itself
   remains loopback-only. No automatic firewall changes. If the Radmin
   AppImage does not expose a bindable host address, the test will fail
   without changing settings. Do not publish the token or open ports on
   the public internet. This checks Windows-to-Bazzite connectivity,
   not a bidirectional game-service connection.

SAVE / REINSTALL
The world is saved automatically in ~/Slaiclind/data/world.sqlite3.
Rerunning the installer preserves existing world data. Before copying
or backing up the database, stop both the dashboard and terminal.
To keep a backup, copy the entire data folder to another location.
For a fresh world, stop the game and move the data folder to a safe
backup location; rerun the installer. The Windows kit is regenerated
from that world. Existing Windows records are preserved, not replaced.

SCOPE AND LIMITATIONS
- A single persistent procedural corporation, 24 staff, six departments,
  eight machine records (including one optional physical VM), fictional
  archive data, internal mail, turn-based events and a single case.
- All in-game machine identities are database-backed simulations. The
  WIN11 entry has a matching file deployed to the actual VM, but no live
  remote file access, execution, or orchestration in this release.
- No genuine encryption challenge, advanced security AI, network scans,
  exploitation, continuous background simulation or LLM integration yet.
- No game engine, Python packages, Podman images, VM changes, system
  configuration changes or network/firewall modifications are required.
- Python 3.10+ with SQLite, Bash, and an existing browser are required.
- No internet connection is needed for the core game. The optional Radmin
  test depends on your existing VPN. Windows 10 is untouched.
- This is a new independent build; the earlier lab files are untouched.
- The batch wrappers use a process-scoped PowerShell execution policy
  override solely to launch the included scripts. They do not change the
  machine or user policy, or bypass Defender. Scripts are readable text.
