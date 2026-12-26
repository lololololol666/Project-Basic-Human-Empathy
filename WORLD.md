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

## Persistence (save version 2)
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
- Future: device file systems attach by device ID; authentication by account ID;
  per-agent knowledge must be stored separately from this truth data.
