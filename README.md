# Project-Basic-Human-Empathy

The offline Godot 4.8 project in `game/` is the official PBHE foundation.

## Phase 2.3C.1 owner playtest

Start a fresh game offline. Open Terminal and read `man reed-analyse` to get a neighbor's connection. See the [network guide](NETWORK.md) for the full workflow.

See the [Reed OS guide](COMPUTER.md) for desktop controls, command examples, migration and tests.

Open Godot 4.8 Stable and import `game/project.godot` from the repository folder,
then press **F5**. On Bazzite, from the repository folder, run this command.

```sh
flatpak run org.godotengine.Godot --path game
```

1. Select **New Game**. Move with WASD, hold Left Shift to run and look with the mouse. Check collisions against the desk, bed and walls. The window is scenery; the front door leads outside.
2. Aim at the laptop screen from nearby and press **E**. Open **Applications** or use the taskbar. In Terminal try `help`, `cat readme`, `cd notes`, `ls`, then `cat drop`. Compare with Files. Use `exit` to close Terminal.
3. Watch the taskbar clock advance. **Esc** leaves the laptop. Press **Esc** again to pause, then **Save Game**. Return to Main Menu and choose **Continue** or select the residence in **Load Game**. Check position, clock and terminal folder.
4. Check mouse capture, sensitivity, fullscreen, text readability and frame rate on your hardware. Look for brighter window light near dawn, about eight minutes after starting.

## Scope and provisional choices

- `game/project.godot` launches `main.tscn` with the Compatibility renderer. All room geometry and lighting are built locally in `scripts/room.gd`. No asset downloads or services are needed.
- `scripts/ui/main.gd` handles menus, input, movement and laptop entry. The desktop in `scripts/ui/desktop.gd` supports Network, Terminal, Files, Editor and System. Wireless profiles and recovered keys are saved with the world. General settings last for this session. Master volume controls the audio bus but this build has no sound content.
- `scripts/sim/world.gd` holds the seeded operator and device IDs, persistent virtual computers and clock. Adjust `rate` there to change the default 60 simulated seconds per real second. Physics updates advance time while walking and using the laptop.
- One manual save replaces the previous slot in Godot application data (`user://residence.save`, JSON version 6, including the generated world and whether you are indoors; see WORLD.md). Save before returning to the menu. View direction and open windows reset. Missing or invalid saves disable loading.
- Phase 2.2D adds an outdoor neighbourhood. Look at your front door and press **E** to leave; press **E** on the tan door to return. Other doors are locked.
- Run `flatpak run org.godotengine.Godot --headless --path game --script res://tests/run.gd --quit-after 3000` from the repository root. Require `Failures: 0` and no script errors. Tests write separate temporary slots.
- The owner verified launch, saving, terminal commands and fullscreen. Performance, Windows and Linux/Windows exports remain unverified. No export presets are included.


⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡭⣿⣿⣿⣿⣿
⣿⣿⣿⣿⣿⣿⣿⡿⠿⠛⠛⠛⠉⠉⠉⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⠙⠛⢿⣇⣽⣿⣿⣿⣿
⣿⣿⣿⣿⡿⠛⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢿⣿⣿⣿⣿
⣿⣿⡿⠋⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢻⣿⣿⣿
⣿⡟⠁⠀⠀⠀⣀⡴⠚⠁⠀⠀⠀⠀⣀⣤⣤⣤⣤⣤⣤⣤⣴⣤⣤⣄⣀⠀⠀⠀⠀⠈⣿⣿⣿
⣿⠁⠀⠀⢀⣾⡟⠁⢀⣴⣶⣶⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣇⠀⠀⠀⠀⣿⣿⣿
⣏⠀⠀⢀⣾⣿⡇⠀⠸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠀⡄⠀⠀⢸⣿⣿
⣿⡀⠀⢸⣿⣿⠁⠀⢸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡇⣷⡀⣀⣾⣿⣿
⣿⣷⡆⢻⣿⣿⠀⠀⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡇⢺⠁⣿⣿⣿⣿
⣿⣿⡧⠘⠿⠿⠀⣰⡿⠛⠛⠛⠛⠛⠿⣿⣿⡍⣿⡆⣿⣿⣿⡿⠿⠿⠿⠿⣧⠈⠈⢻⣿⣿⣿
⣿⡏⠀⠀⠀⠀⠀⣿⣤⣤⣤⣤⡀⠀⢀⠀⢐⣾⣿⣿⡞⠉⠁⠀⠀⠀⠀⣠⣴⠀⠀⢸⣿⣿⣿
⣿⡇⠀⠀⠀⠀⠀⣭⣿⣟⣿⣿⣿⣿⡌⣿⣯⢙⣿⠿⢣⣤⢿⣿⣿⣿⣿⣽⡥⠀⠀⢸⣿⣿⣿
⣿⣿⡀⠀⠀⠀⠀⣿⣿⣿⣾⢭⠭⢷⣫⣿⣏⣾⣿⣿⣸⣿⣊⢽⣿⣭⣾⣿⡇⠀⠀⢸⣿⣿⣿
⣿⣿⣷⡀⠀⠀⠀⢙⣿⣿⣿⣚⣻⣛⣻⡯⢼⣿⣿⣿⣷⣹⣿⠿⠶⠿⠿⠿⠇⠀⠀⣼⣿⣿⣿
⣿⣿⣿⣧⠀⠀⠀⠸⣿⣿⣿⣿⣿⣿⡟⢱⣿⣿⣿⣿⣿⡜⢿⣿⣿⣿⣿⣿⢇⣀⣠⣿⣿⣿⣿
⣿⣿⣿⣿⣇⣀⣀⣤⢹⣿⣿⣿⣿⣟⣶⡸⠿⠿⠿⢟⣛⣩⡸⣿⣿⣿⣿⣿⢸⣿⣿⣿⠏⢿⣿
⣿⣿⣿⣿⣿⣿⣿⣿⢸⣿⣿⣿⡟⣼⣿⣿⣿⢿⡇⢿⣿⣿⣷⢻⣿⣿⣿⡇⣾⣿⠏⠉⣰⣬⣽
⣿⣿⣿⣿⣿⣿⣿⣿⡇⣿⣿⡟⣼⣿⡿⢟⣋⣈⣛⣭⣝⠿⣿⣦⣻⣿⡿⢸⣿⣿⣶⣾⣿⣿⣿
⣿⣿⣿⣿⣿⣿⣿⣿⣧⠹⣿⣿⣿⢠⡲⣿⣿⣿⣿⣿⣿⡶⣠⡻⣿⠟⣱⣿⣿⣿⣿⣿⣿⣿⣿
⣿⣿⣿⣿⣿⣿⣿⣿⣿⣷⣝⠻⣷⣿⣿⣶⣯⣭⣭⣭⣭⣾⣿⡿⣣⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿
⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣦⡝⢿⣿⢿⣫⣶⣶⣾⣝⡿⣫⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿
⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣦⣙⡿⠿⠿⠿⢟⣫⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿

Work in progress and everything here is subject to change giga!

## License

PBHE's original project code is licensed under GPL-3.0-or-later (GNU General Public License version 3 or, at your option, any later version). See [LICENSE](LICENSE). Previously released Apache-2.0 versions retain their original permissions; the [Apache 2.0 license text](LICENSES/Apache-2.0.txt) is preserved. Third-party materials retain their applicable licenses and notices. External software used as a design reference is not thereby incorporated or relicensed.
