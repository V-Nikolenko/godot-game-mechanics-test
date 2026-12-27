# Launcher options for the Carrier's hangars (t1)

## Problem

Nothing changes for the player in this task. Phase 18 moves the Carrier's drones onto the launcher the two bosses use, and that launcher cannot
yet do what the Carrier's hangars do today: wait with shut doors until there is room, launch on a level's cue, hurry up while a support ship lives.
This task adds those abilities, switched off by default.

## Design

The interface is the epic plan's §2.1, unchanged. Below: how it fits the code, and the points §2.1 leaves open.

### Tick, per bay (dead bays skipped)

1. `active` false and the bay may not run on -> `_hold()` and next bay (today's rule). It **may run on** while a cue cycle runs, or with
   `finish_cycle` while its doors are not CLOSED.
2. `active`, activated, PERIODIC: `clock += delta`. Only a bay **without** `wait_for_room` queues from the clock (today's loop).
3. A cue opened since the last tick: skip the doors once (`cue_fresh`), so a cue fired before the launcher's tick comes out `ceil(door_seconds / dt)`
   ticks after the call, as today on the Carrier.
4. `door_time += delta`, then one door state:
   - CLOSED: a queued launch -> `_open()`; else a `wait_for_room` PERIODIC bay that is activated, `clock >= due`, under its Assault limit and with
     room -> doors open for `count`. Neither when inactive (step 1 makes this unreachable: only a bay with open doors runs on).
   - OPENING done: `_launch()`, or the first cue child.
   - OPEN: with cue children left, the next one when its wait is over; only with none left, close after `open_hold_seconds`.

`_open()` keeps its order of refusals (Assault limit clears the queue; no room skips and counts). What follows splits in two:

- `_open_doors(s, state)`, shared by **every** opening, cue and `hold_open()` included: door state and time, light, `set_vulnerable`, `door_changed`.
- `_open_launch(s, count)`, only for a **real launch** (clock, surge, loss): on a `wait_for_room` bay `due = clock + max(period * scale, MIN_PERIOD)`,
  then `_open_doors()`, then today's immediate `_launch()` when `door_seconds` is 0. So a refused launch, a cue and `hold_open()` all leave
  `due`, `launches()`, `skipped()` and the rng alone, whatever the door time.

### Cue state ends with its cycle

`_end_cue(s)` clears every cue field. `_close()`, `_kill()` and `_start_breach()` call it: a part that dies mid-cue on an ON_OWN_DESTROYED bay then breaches as
today (its own `count`, no cue child), and the next launch of any bay after a cue is a normal one.

### Caps

`_room(s) = min(total cap + bonus - live_count(), live_cap + bonus - children of s)`, the second term only for `live_cap >= 0`. Each `BayState` keeps the
nodes it launched (pruned when read: valid and not queued for deletion). With the defaults this is today's expression.

### Decisions the epic plan leaves open

| Point | Choice | Why |
|---|---|---|
| Does a cue cycle count in `launches()`? | Yes, once, with its first child that really comes out | That is what `launches()` says today; the Carrier counts one per cycle too |
| `launched` for a cue | Once per child, `[child]` | As on the Carrier; the release is spread over time |
| `config_overrides` on a cue child | Not applied | §2.1 lists what a cue child gets; the caller builds and configures it |
| Cue child's position | At the mouth, set by the launcher | As on the Carrier |
| A cue bay with `open_hold_seconds` 0 | Closes with its last child | Same as a normal launch with hold 0 |
| `hold_open()` and `due` | Untouched; no launch counted. On an OPEN bay it restarts the hold; refused (no-op) while OPENING or in a cue cycle, dead or breaching | It replaces `force_open()`; it must not eat a launch that is on its way |
| `cue_launch()` on a breaching bay | Refused | Its part is a wreck; a breach has one launch |
| `loss_count` before the bay's phase | Queues nothing | The file's rule: no trigger counts before activation |
| `loss_count` on an ON_SECTOR_LOSS bay | Both launches are queued | "also ... whatever the trigger" |
| `loss_count` on a breaching bay | Queues nothing | "none after the bay's own part died" |
| `pull_forward()` | Only PERIODIC, activated bays under their Assault limit; first in module order on a tie | As `CarrierHangars._may_launch()`; naming a bay that cannot open would be a lie |
| `clock()` / `due()` of an unknown id | 0.0 | Like the other queries |
| Re-entrancy | A cue release sets the door state before it calls `make_child` / emits, and looks at the state again afterwards. A child returned by a call that ended the cue (part destroyed, bay sealed) or that has no container to go to is `free()`d: not announced, not counted | A callback that destroys the part or seals the bay must win, and an orphan node would leak with every row green |

### `EscortContainer.linger(host, seconds)`

Finds the host's container (none = nothing to do), disconnects `host.tree_exiting -> container.queue_free` and adds one `Timer` child `Linger` (one shot,
physics clock, `timeout -> container.queue_free`), started when the host leaves the tree. If the container is itself outside the tree at that moment (the
whole level is going) it is freed at once, the old rule (children leave in reverse order, so on a level's end the container is out before the host).
The handler takes untyped arguments and checks them: a container freed before the host (as both bosses' `_finish_death()` does) must not raise. A second call only changes the time; `seconds <= 0` leaves today's rule. `ensure()` / `of()` are unchanged: a
lingering container still names its freed host in its meta and matches no other host.

### Rejected

- A subclass of `BossReinforcements` for the Carrier: the options touch the middle of `tick()`; the subclass would copy it.
- A second `Bay` per hangar for loss launches: the launcher reads one `Bay` per part.
- One shared list of children derived from the container: it cannot tell which bay launched whom.

## Build sequence

1. One-off recorder of both shipped bosses' escorts, run on an untouched copy of the repo.
2. Test rows of §4.1, failing.
3. `reinforcement_bay.gd`, then `boss_reinforcements.gd`, then `escort_container.gd`; rows green.
4. Recorder on the changed tree, diff; fortress / Dreadnought / route-escort suites unedited and green.
5. Docs (`global.md` → *Boss reinforcements*), gate time, leak check, gate.

## Test plan

`tests/integration/test_boss_reinforcements.gd`, appended after the existing rows, hand-ticked on the fixture. Rows that depend on the mode (Assault limit, cue ignoring
it, inactive bays) run in both harnesses, the rest in Open Space.

- `wait_for_room` at the cap: doors shut, `skipped()` still 0; an escort freed, doors opening on the next tick. Control: the same bay without it skips and keeps its beat.
- `due` = opening + period after a clock opening, a surge and a loss launch; `set_tempo` leaves a `due` already set alone, scales the next one, and its bonus lifts both caps.
- `live_cap` 1 under a total of 20; two bays under a total of 3.
- `finish_cycle` inactive mid-OPENING: launches, closes, opens nothing more, clock still; control: closes and re-queues.
- `loss_count`: one launch of that size per watched loss, none for an unwatched part, none after the bay's own part died, none at 0; both launches on ON_SECTOR_LOSS.
- A destroyed part launches nothing more: closed and due, mid-OPENING, queued, mid-cue (boundary: the tick before the first child, and between two children).
- Full `wait_for_room` bay: surge and loss launch each `skipped()` + 1, doors shut, `due` unmoved.
- `cue_launch`: accepted with a launch queued and the launcher inactive (the queued one still there afterwards); refused OPENING, OPEN, unknown, dead, count 0. Release ticks for spacing 0 / 0.5 / 3.0; null child; `seal_cue_bays()` mid-OPENING
  (light and lock restored); rng state unchanged; at both caps and past the Assault limit it still launches; container, group, exceptions, one `boss_escort_spawned` each, no orphan signal.
- `pull_forward`: earliest due wins, `due` becomes the clock, `&""` with none, a full bay passed over.
- Cue state: `due` unmoved by `cue_launch()` and `hold_open()`, also with `door_seconds` 0 (`launches()`, `skipped()`, rng unmoved by `hold_open()`); part
  destroyed mid-cue on an ON_OWN_DESTROYED bay gives a normal breach; the launch after a finished and after a sealed cue is the payload; sealing between two
  children; a normal cycle on the other bay untouched by a seal; `make_child` that destroys the part and returns a node: freed, not announced.
- `outward_from_part`: both settings for a part off the hull's axis. `hold_open`, `door_progress`, `children_of`.
- `linger`: container outlives the host by the time given, then goes; control without it; a second host beside a lingering container gets its own. Teardown: the whole level freed with both in it; the container freed before the host.

One-off, not committed: both shipped bosses, both modes, one seed: every escort's tick, position, seed, and the boss rng state.

## Risks

- **A changed draw or tick for the shipped bosses.** The recorder plus their unedited suites.
- **A bay stuck open or a cue child leaked** when a callback kills the part. Rows for mid-cue death; leak script.
- **Gate time.** All rows are hand-ticked; expected well under 2 s.

## Out of scope

The Carrier itself (t2), L15 (t3), any scene edit.

## Changes after review round 1

All four blocking findings taken: B1 (`_open_launch()` apart from `_open_doors()`), B2 (`_end_cue()` in `_kill()` / `_start_breach()` / `_close()`), B3 (the orphaned child is freed),
B4 (both teardown paths decided and tested). Also: the OPEN step reworded, seal rows added, and `clock()`'s doc comment says a dead bay's clock stands still.
