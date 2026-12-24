# The Carrier's hangars on the shared launcher

## Problem
Today a Carrier's drones are loose ships: they fight on after the ship that launched them is dead, pay full wave score, and an emergency deployment pops them out with no
warning. After this they are the Carrier's: out of its own hangars after a door warning, one extra launch when the gun beside a hangar is shot off, gone (unpaid) with the ship.

## Design
Epic plan §2.2, unchanged. What it leaves open:

**`CarrierHangars`** (`RefCounted`, `_init(host, hull, driver, config, rng, owner_group)`). For each HANGAR part with a `Bay`: write the config onto the bay, then build one
`BossReinforcements`. It keeps per hangar only: module, bay, door art and the last door state it reported.

- *Config -> bay:* `door_seconds`, `open_hold_seconds`, `period`, `first_delay` (starboard + its delay), `live_cap`, `count`, `assault_count`, `payload_scene`,
  `assault_payload_scene`, `loss_count`. The scene authors only what is not tuning: `bay_id`, `opens_part`, `wait_for_room`, `finish_cycle`, `outward_from_part`,
  `assault_launch_limit` 1, `watch_ids`.
- *`loss_count` is written from the launch count of the mode* (2 as shipped, what the plan says), not authored in the scene: a loss launch is one normal launch of that
  hangar, and a config with launch count 0 (every row of `test_carrier.gd`) stays silent when a gun is shot off.
- *Door translation:* one function `_sync(bay)` compares the launcher's state with the last one reported and emits the four-state `door_changed`: OPENING; OPENING -> OPEN as LAUNCH then
  OPEN; CLOSED -> OPEN (`hold_open`) as OPEN; CLOSED. It is called from the launcher's `door_changed` and `launched` (so LAUNCH / OPEN precede the forwarded `launched`) and once per bay
  after each launcher tick (a launch that put nothing out emits no signal).
- *A wreck keeps the state it died in* (`door()` as today, no CLOSED report): `_sync()` ignores a destroyed part. Its doors hang open, broken.
- *Door art:* `open_amount = max(door_progress, open_amount - delta / door_seconds)`. Identical to today for a normal cycle; a hangar reopening right after closing keeps sliding instead of
  snapping shut.
- *`clock()`* is the furthest of the bays' clocks: they run together, and a dead one stands still.
- *`emergency_deploy()`* skips a wreck, a hangar OPENING, one with `pending() > 0`, in Assault one that has launched, and returns at once while the host's AI is suspended.
- *`seal_cue_bays()`* shuts the art of the sealed bays at once, as today.

**`Carrier`**: `hangars()` as before; `is_dying()`; `_on_health_changed(0)`, once: `_dying = true`, `scuttle_all()`, `EscortContainer.linger(self, 1.0)`, then `super`. Every way
the hull dies ends there (the core sets the hull's health to 0), in all three contexts.

**`EncounterDirector._adopt(enemy, enc, launcher = null)`**: `_on_escort` passes the boss; without one the meta is read (the tender's drones). Only `dock_point()` makes an `idle_host`.

**Rejected:** forwarding the launcher's two signals alone (an empty launch and a cue whose first child is skipped would report no LAUNCH / OPEN); changing the launcher to
four states (both bosses' files must not move); keeping `launched_by` on the drones as well (two sources of one fact; nothing else reads it).

## Build sequence
1. Record today's behaviour with a throwaway script (doors, launches, seeds, positions: Open Space schedule with and without support, Assault schedule, a route cue script).
2. Rewrite / add the tests of the test plan; watch them fail.
3. Scene, `carrier_hangars.gd`, `carrier.gd`; then the director. Compare the recording.
4. Every listed test file, the boss files, the emergent replay; leak check; gate and its time.
5. Docs: `carrier/ENEMY.md`, roster row, `global.md`, `assault.md`, `open_space.md`, `PROJECT.md`, `CLAUDE.md`, `DECISIONS.md` for a departure.

## Test plan
`test_carrier_hangars.gd` (both harnesses unless said):
- *Kept:* H1, H2, H3, H5, the comms rows (door ticks, caps, period, pull forward) unedited except the `Mouth` path. They are the "nothing changed" proof.
- *A wreck never launches:* closed, mid-OPENING, **queued** (a surge waiting behind an open door), and as the last live hangar; also a loss of the gun beside a wreck.
- *Loss launch:* gun lost -> that side opens and launches once, the other side does not; boundary: gun lost while its hangar is full -> skipped, nothing out.
- *PANIC:* rewritten: no hangar launches on the entry tick, each comes out `door_open_seconds` later, once; a hangar mid-OPENING finishes its own launch; an Assault hangar that has launched
  stays shut; **gun as the third loss, Open Space:** one launch each and no second opening before a period has passed.
- *PANIC during a hold:* the surge follows once the doors have shut. *Suspended brain:* `emergency_deploy()` queues nothing.
- *Children:* in `<carrier>Escorts`, owner group, `boss_escort_spawned` once with the carrier, no orphan signal, no `launched_by` meta, seeds, squads, ring passes them.
- *Death:* `is_dying()` false before, true inside a drone's `died`; every live drone dies; the container outlives the hull; both gone after the linger. A carrier that is freed takes them unkilled.
- *Score (Assault, real `ScoreTracker`):* one shot down pays `score_value` x combo; a drone that leaves changes nothing; the Carrier's death with three alive adds only its own score.

`test_encounter_children.gd`: the adoption rows reach their launch by ticking the hangars; `idle_host`, `idle_tier`, control: the fortress escort has no `idle_host`.
`test_idle_escort.gd`: the dead-carrier row becomes "the children go with a carrier that leaves". `test_sector_hub_patrol.gd`: the hub drones are in `<carrier>Escorts`, members of the carrier's encounter.
`test_route_actions_carrier.gd`: escort spy, container; port gun lost before the port cue -> accepted, its drones come out, none on its own; control without the cue: nothing for 5 s. Seed row unedited.
`test_assault_determinism.gd`: `carrier_hangars.gd` leaves `SEEDED`.

## Risks
- *Script cycle leaking at exit* (`BossReinforcements` names `RouteFollower`): `scripts/check-test-leaks.sh`; fallback is the epic plan's runtime `load()` in `_spawn()`.
- *Drones vanish when a level Carrier leaves:* wanted; the level check is t3 (lint L15). Level 1's Carrier is checked by hand here.
- *Gate time:* the emergency rows grow by 0.8 s of hand ticks each; ceiling 219 s.

## Out of scope
The phase ladder and its driver (t4), lint L15 (t3), any change in `global/boss/`, the two bosses.
