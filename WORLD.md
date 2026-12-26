# World foundation (Phase 2.2A-2.2C)

Code: `game/scripts/sim/population/`. `generator.gd` builds, `validator.gd` checks,
`registry.gd` answers questions. `world.gd` owns the data (`registry`) and saves it.

## Data
One Dictionary of ID-keyed collections. All numbers are integers.

| Collection | ID | References |
|---|---|---|
| meta | - | seed, generator_version, population, player_id, corporation_id |
| organizations | org-0001 | director_id |
| departments | dept-NNNN | organization_id, manager_id |
| people | person-NNNN, operator-SEED | employer, department, manager, residence, workplace; traits 0-100 |
| properties | prop-NNNN | owner_id; type, address, plot [x,y], playable_scene |
| devices | device-NNNN, machine-SEED | owner_id, user_id ("" for servers), property_id |
| accounts | account-NNNN | owner_id, user_id, device_id, organization_id |
| relationships | list | directed: from_id, to_id, familiarity, trust, suspicion |
| schedules | person ID | blocks: activity, start, end, property_id (minutes; end <= start crosses midnight) |
| records | record-NNNN | kind, subject_id, device_id |

Lists such as department members, occupants and a person's devices are derived
(`registry.gd`), not stored. Record text is rendered from current entities, so it
cannot disagree with them. If records must later go stale or be forged, they will
need stored snapshots.

## Generation
Stages: identity, organization/departments, people, employment, properties and
homes/workplaces, relationships, devices, accounts, records, schedules; then
validation. Relationships run after properties because households and jobs define them.
Each stage has its own RNG stream derived from generator version, seed and stage name.
Same seed, population, generator version and Godot version reproduce the world.
Bump `Generator.VERSION` when output changes. Saved worlds are never regenerated.
Population: default 24, range 10-1000.

## Persistence (introduced as save version 2; see version 3 below)
The whole world is stored in `user://residence.save`. Invalid data rejects the
whole load and leaves the running state untouched. Version 1 (Phase 2.1) saves are
migrated in memory, using the saved seed; the file changes only on the next save,
and the original is kept as `residence.save.v1.bak`. A damaged or newer save is
copied to `residence.save.unreadable*.bak` before being overwritten.

## Validation
Shape and types first, then: unique IDs, references, one corporation and player,
department/manager agreement, ownership and location of property and devices,
account placement, inverse relationships, 24-hour schedule coverage.

## Developer tools (hidden information, not for the game UI)
    godot --headless --path game --script res://tools/inspect_world.gd -- --seed=37 --population=24
    godot --headless --path game --script res://tools/benchmark.gd

## Measured performance
Godot 4.8 stable headless, Linux container, 1 core Xeon 2.30 GHz, 20 seeds.

| NPCs | generate median | validate median | world JSON |
|---|---|---|---|
| 24 | 1.2 ms | 1.8 ms | 54 KB |
| 100 | 5.0 ms | 8.8 ms | 245 KB |
| 500 | 32 ms | 46 ms | 1.2 MB |
| 1000 | 70 ms | 97 ms | 2.4 MB |

## Limitations and future points
- The main menu re-reads and validates the save; large worlds would make this noticeable.
- Schedules repeat daily: no weekends, travel time or decisions.
- Department headcounts are even; names come from a small pool.
- Every building is owned by a resident or the corporation; no rent yet.
- Phase 2.1 builds cannot read version 2 saves and can overwrite them.
- Device filesystems now attach by device ID (see COMPUTER.md). Authentication remains future work.
  Per-agent knowledge must be stored separately from this truth data.

# Physical world (Phase 2.2D)

## Layout
`sim/layout.gd` turns registry properties into positions. It is pure data, derived
from the saved registry, and is not stored. Each building is keyed by property ID.
`plot.x` selects one of 16 streets (the same value that picked the street name) and
`plot.y` the position along it (house numbers rise with it). Streets form a 4 x 4
grid of blocks joined by cross roads, so the map grows longer with population.
Every lot is separate and off the road; every door faces west onto its street.
The layout works from any property count the generator produces (10-1000 NPCs).

## Geometry
`scripts/outside.gd` builds boxes and prisms with shared meshes, materials and
shapes. Homes have pitched roofs, shops have wide windows and an awning, offices
are tall with window bands. The player's door is tan. All doors have the same lamp.
The residence interior (`room.gd`) is unchanged except that its door works.
Only the space the player occupies is in the scene tree. The outdoor scene is built
on first exit and kept until another world is started or loaded.

## Privacy
Buildings carry no signs. Looking at a door shows only the street address.
Business names are withheld because they contain the owner's surname.
Building type is visible from its shape, as it would be in reality.

## Save version 3
Adds `area` ("residence" or "outside"); `position` is relative to that area.
Versions 1 and 2 load indoors. The first overwrite keeps the old file as
`residence.save.vN.bak`. An outdoor position that is no longer clear is moved to
the player's front door. Phase 2.2 builds reject version 3 and copy it to
`.unreadable*.bak` before overwriting.

## Extension points
`Layout.height()` is the place for terrain elevation; ground, roads and collision
must then follow it (they are flat boxes now). Interiors, floors and occupants can
attach by property ID. Chunking by street block is the natural next step for large
worlds; it is not implemented.

## Measured performance
Godot 4.8 stable headless, Linux container, 1 core Xeon 2.30 GHz. Medians of 7 seeds.

| NPCs | buildings | layout | scene build | nodes |
|---|---|---|---|---|
| 24 | 21 | 0.1 ms | 2.6 ms | 268 |
| 100 | 73 | 0.4 ms | 5.6 ms | 792 |
| 500 | 340 | 2.1 ms | 21 ms | 3462 |
| 1000 | 703 | 3.3 ms | 28 ms | 7092 |

Default population in the full game scene (3 runs): menu instantiation about 57 ms,
new game 3.5 ms, first exit 1.4-1.7 ms. These exclude GPU work; frame rate on real
hardware is unmeasured.

## Save version 4

[Reed OS](COMPUTER.md) adds device state while retaining the registry and physical location from version 3.

## Save version 6

The [Reed exchange](NETWORK.md) binds segments to existing properties and departments, and interfaces and services to device IDs. Version 6 adds wireless configuration, profiles, scoped leases and training progress. See the network guide for migration.
