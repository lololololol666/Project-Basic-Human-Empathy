# GemOS • Phase 2.3A–2.3B

## Try it

Aim at the laptop and press **E**. Click a desktop shortcut or open **GemOS**
on the bottom panel. Select **Terminal** and start typing.

```sh
mkdir case
cd case
echo "last night" > "door notes.txt"
echo "check the spare key" >> "door notes.txt"
cat "door notes.txt"
```

Open **Files**, double-click case, then double-click the document. Change it
in **Editor**, press **Save**, select Terminal on the panel and repeat the
last command with Up and Enter. Save As selects the path field. Enter a new
virtual path and press Save. A conflicting edit requires another filename.
Use the Files toolbar or right-click for operations and properties. Cut then
Paste moves an item. Delete accepts files and empty folders.

Use **New tab** in Editor to start another note. Opening a file from Files
also opens it in a tab. Switching tabs keeps unsaved text in memory.
Use **+ New shell** to open another terminal tab. Each shell shows its own
prompt and scrollback. The tabs share the same job list. Closing Terminal
with the window close button or `exit` closes every shell tab and stops
its jobs. Leaving the desktop keeps jobs running in the background.
Reopen Terminal and use `jobs` to see them.

Drag a window title to move it. Drag the bottom edge to resize. Double-click
the title or press the square to maximize and restore. Click a task to switch
to it or minimize the active window. **System** shows this device's resources and Wi-Fi state. Open **Network** or click the signal bars to manage connections using keys recovered in Terminal (`man wifi`).
**Esc** disconnects and ends the apps. Confirm before discarding unsaved edits.
Press **Esc** again for game settings and **Save Game**. Editor saves update
the simulated disk in memory. Save Game is required to keep changes across
game launches. The world clock runs during laptop use.

Walk with WASD at 3.3 m/s. Hold Left Shift to run at 5.8 m/s inside or outside.
These are provisional speeds.

## Console

- Use Up/Down for the last 100 commands and your unfinished input. Left/Right,
  Home/End, selection, copy and paste use Godot text controls. Ctrl+A/E move
  to start/end, Ctrl+L clears output and Ctrl+C clears unselected input.
  Tab completes a unique command or simple path and lists ambiguous choices.
- Use single or double quotes for spaces, `~` for home, `.` for here and
  `..` for parent. Absolute paths start at the virtual root. Names are
  case sensitive. The parser accepts one command of up to 1024 characters.
  Echo and [network commands](NETWORK.md) redirect. No pipes, wildcard expansion, escapes, substitution,
  scripting, executable loading or remote sessions.
- **Help and session** — `help`, `man COMMAND` (usage; start with `man wifi`), `history`, `clear`, `exit`.
- **Navigation** — `pwd`, `cd [dir]`, `ls [dir]`, `tree [dir]`.
- **Text and metadata** — `cat file`, `stat path`, `file path`, `echo text`,
  `echo text > path` replaces, `echo text >> path` appends a line.
- **Changes** — `touch file`, `mkdir dir`, `cp [-r] src dst`, `mv src dst`,
  `rm [-r] path`, `rmdir dir`, `chmod 600 path`. Use -r for recursive copy or
  removal. Copy and move refuse overwrites. Move and removal protect the home
  and the shell's working directory.
- **Device** — `whoami`, `id`, `hostname`, `uname`, `date`, `uptime`, `df`,
  `du [path]`, `free`, `ps`.

## Simulation and storage

World.computer(id) materializes a session on first access using the saved
registry device and its assigned account. The player laptop hostname is
generated deterministically as `gem-NNNN` from the world seed; saves with the
earlier `reed-` prefix upgrade on load. Only the local laptop reaches
the desktop. Each session owns a separate path dictionary, history, process
table and shell. NPC profiles use registry people, departments and organizations.
The current generator assigns one account per device. No login switching yet.
Power comes from registry status. The current OS and app catalogue are fixed.
Hardware derives from the saved basic, standard or advanced profile. CPU rating
1–3 scales 512 MiB RAM and 1 MiB text capacity per level. Storage counts UTF-8
content bytes. RAM reports kernel and application use. CPU speed is descriptive.
Online devices start a simulated kernel. App processes have a PID, user, start
time, RAM and state. Minimizing keeps them running. Boot time begins at first
access and persists. Window positions, buffers and app processes are temporary.

Computer nodes store text (null for directories), owner account ID or system,
three-digit mode and creation/modification seconds on the world clock. The
owner and other octal digits control read (4), write (2) and directory traversal
(1). The middle digit is reserved. Administrators bypass mode checks. A writable
parent controls removal. Changes notify Files. Shell handlers and graphical
tools share the same mutation checks. The command table in shell.gd associates
usage, argument limits and a handler. A future simulated session should bind
an authorized account and device before invoking handlers. For acquired files,
extend the versioned node schema and copy validation with provenance before
adding any transfer mechanism.

Save v6 includes networking and stores only initialized device states under computers by registry ID.
The player entry is mandatory. A saved filesystem is validated and restored
without reseeding deleted files. Versions 1–3 initialize the previously fixed
filesystem on migration. V1 generates its missing world, v2 and v3 retain the
registry, v3 retains outdoor position. Loading alone does not upgrade disk data.
The first overwrite keeps a .vN.bak alongside the rolling backup. Earlier builds
cannot read v6. The whole save has an 8 MiB limit including JSON metadata.
Large numbers of modified devices can reach that limit before local disks fill.
If saving fails, reduce stored data and retry before quitting.

## Verification

Run from the repository root with Godot 4.8 Flatpak.

```sh
flatpak run org.godotengine.Godot --headless --path game --script res://tests/run.gd --quit-after 3000
flatpak run org.godotengine.Godot --headless --path game --script res://tools/benchmark_computers.gd
```

Require the final failure count to be zero and inspect output for script errors.
For scripted graphical verification run both commands in order. They use a
separate temporary slot and capture the viewport in game/.godot/reed.png.

```sh
flatpak run org.godotengine.Godot --path game --script res://tools/check_desktop.gd --quit-after 180
flatpak run org.godotengine.Godot --path game --script res://tools/check_desktop.gd --quit-after 180 -- --resume
```

Single development samples on Linux, Godot 4.8 Flatpak, seed 37, laptop only.
Times in ms include registry validation during generation. Load samples
preceded the final account validation changes.

| NPCs | World | Laptop | Save | Load | Bytes |
|---:|---:|---:|---:|---:|---:|
| 24 | 2.31 | 0.02 | 2.73 | 3.33 | 57473 |
| 200 | 19.54 | 0.03 | 24.10 | 30.97 | 499106 |
| 1000 | 112.75 | 0.13 | 128.37 | 162.25 | 2483023 |

Graphical desktop plus terminal construction measured 30–46 ms in two
scripted launches with the Compatibility renderer on an RTX 2080. This excludes
frame presentation. Human input latency, Windows and exports remain unverified.
