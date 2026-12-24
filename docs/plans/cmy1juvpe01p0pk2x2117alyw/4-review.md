VERDICT: CHANGES_REQUESTED

The design is right and fits the code. It covers epic §2.1 completely, t2 can be built on it, and the defaults leave both shipped bosses
alone. Four edge cases are undecided or have no test row. Each needs a sentence and a row, not a redesign.

## Checked and sound

- **Carrier door ticks.** Per bay: clock, then `cue_fresh`, then `door_time`, then one door state. This is `carrier_hangars.gd:116-146`. `due` is
  read after `clock += delta`, as in `_open()` there (:338). Skipping doors on the cue's own tick gives 48 ticks for 0.8 s, as today.
- **Rng draws.** Still one `randi_range` per brained escort (`boss_reinforcements.gd:367`, `carrier_hangars.gd:432`). `carrier.tscn:266,299` lists port
  before starboard, so module order equals the Carrier's port-first order when both launch on one tick.
- **Caps.** Assault ignores the caps today (`carrier_hangars.gd:347`) and will be clamped, but with count 2, one launch per hangar and caps 3 / 6
  the clamp never bites.
- **Defaults.** `_room(s)` reduces to `_live_cap - live_count()` (:258). The `while` queue loop, `_hold()` and `_kill()` are reached as before. The
  only callers are `space_fortress.gd:129` and `dreadnought.gd:135`.
- **`linger()` identity.** In Godot 4.6.3 a freed host in the meta compares false with a live one, so `of()` really needs no change.
- **Structure.** No simpler design found; the three rejected alternatives are rejected for good reasons.

## Blocking

**B1. The `due` rule contradicts the table, and no row would catch it.**
"Caps" / "Tick" says every opening shares `_open_doors()`, and that "a non-cue opening of a `wait_for_room` bay sets `due`" there. `hold_open()` is a
non-cue opening, but the table says it leaves `due` untouched. `_open()` also ends with `if door_seconds <= CLOCK_EPS: _launch(s)`
(`boss_reinforcements.gd:290`); if that moves into the shared function, a cue or `hold_open()` on a bay with no door time makes a normal launch.
- Fix: say that `due` and the zero-door-time `_launch()` belong only to a real launch opening (clock, surge, loss).
- Rows: `due()` unmoved by `cue_launch()` and by `hold_open()`; `launches()`, `skipped()` and the rng unmoved by `hold_open()`.

**B2. A cue cycle on an ON_OWN_DESTROYED bay whose part dies is undecided.**
`cue_launch()` accepts such a bay while its part lives. When the part dies, `_start_breach()` (:456-463) replaces "whatever was queued or opening" but
knows nothing of cue state. If the cue flag survives, the breach's OPENING ends in "the first cue child" and the breach launch is lost. The table
covers only a cue fired after the breach starts.
- Fix: both `_kill()` and `_start_breach()` clear all cue state; the breach then runs as today.
- Rows: part destroyed mid-cue on an ON_OWN_DESTROYED bay gives `count` normal escorts and no cue child. Also, after a cue ends or is sealed, that bay's
  next queued or clock launch is a normal one (a stale flag is the likeliest bug in this design).

**B3. The fate of a child whose own `make_child` call killed or sealed the bay is undecided.**
"A callback that destroys the part or seals the bay must win" does not say what happens to the node the callback just returned. It is not in the tree
yet, so dropping it leaks it. GUT stays green on such a leak. The planned mid-cue death rows act between ticks, not inside the callback.
- Fix: the returned child is `free()`d and not announced or counted. Do the same when `EscortContainer.ensure()` returns null.
- Row: `make_child` destroys the part and still returns a node: that node is freed, no `boss_escort_spawned`, `is_cue_cycle()` false, bay dead.

**B4. `linger()` has no row for either teardown path, and both raise engine errors if coded the obvious way.** I ran both in 4.6.3:
- Level freed with the host in it: children exit in reverse order, so the container is already out of the tree when the host's `tree_exiting` fires,
  and `Timer.start()` errors. The plan decides this correctly ("freed at once") but no row tests it.
- Container freed before the host (the Fortress and the Dreadnought already do this in `_finish_death()`, `space_fortress.gd:444`): a static handler
  with the container bound as a typed argument fails with "Cannot convert argument 1 from Object to Object". The plan does not mention this case.
- Fix: the handler must tolerate a freed container. Rows: parent freed with host and lingering container (container gone at once, no error);
  container freed first, then the host (no error).

## Decisions table

| Row | Verdict |
|---|---|
| Cue counts once in `launches()` | Agree. The reason is slightly off: `_cue_first()` (`carrier_hangars.gd:369`) counts even when the child is null. No test reads that |
| `launched` once per child | Agree (:403) |
| `config_overrides` not applied to cue children | Agree; not on §2.1's list of what a cue child gets |
| Position set by the launcher at the mouth | Agree (:394) |
| Cue bay with hold 0 closes with its last child | Agree |
| `hold_open()` and `due` | Agree with the choice; the Design text must match it (B1) |
| `cue_launch()` on a breaching bay refused | Agree; the opposite order is missing (B2) |
| `loss_count` before the bay's phase queues nothing | Agree |
| `loss_count` on ON_SECTOR_LOSS queues both | Agree |
| `loss_count` on a breaching bay queues nothing | Agree |
| `pull_forward()` filter and tie rule | Agree (:170-180) |
| `clock()` / `due()` of an unknown id is 0.0 | Agree |
| Re-entrancy: set state first, look again after | Agree, but incomplete (B3) |

## Not blocking

- `seal_cue_bays()` is tested only mid-OPENING. Add a seal between two children, and a normal cycle on the other bay left untouched. The Carrier's
  rule says "a schedule cycle is never touched" (:220), and `CarrierRouteActions.cancel()` can hit either state.
- "OPEN: next cue child when its wait is over; else close after the hold" can be read as closing between children when spacing exceeds the hold.
  Write "close only with no child left". The spacing 3.0 row covers it.
- Dead bays are skipped, so `clock(id)` freezes when the part dies. The Carrier's single `clock()` does not. Note it in the doc comment so that t2
  reads a live bay.
- While this review ran, `escort_container.gd` and `reinforcement_bay.gd` changed in the working tree: implementation started before the verdict. This
  review is of the plan and the committed code. From a glance at that diff, `linger()` already handles both B4 cases in code; the plan
  text and the two test rows are still needed. That code was not reviewed further.

# Round 2

VERDICT: APPROVED

Checked against the revised `3-plan.md`. This is about the plan; the changed files in the working tree were not reviewed.

- **B1 closed.** `_open_launch()` (due, zero-door-time `_launch()`) is now apart from `_open_doors()` (lines 26-31), so text and table agree. For a
  default bay the order is still today's: refusals, light, `set_vulnerable`, `door_changed`, then the immediate launch. The row at line 98 covers `due`
  and zero door time.
- **B2 closed.** `_end_cue()` runs in `_close()`, `_kill()` and `_start_breach()` (lines 33-36). Rows cover the breach and the launch after a finished
  and after a sealed cue.
- **B3 closed.** The orphaned child is freed, not announced, not counted, also with no container (line 59). The row at line 100 covers the callback case.
- **B4 closed.** Both teardown paths are decided (lines 64-66) and have rows (line 102).
- **Earlier notes taken:** the OPEN step closes only with no child left, seal rows added, the dead bay's clock documented.
- **Decisions table:** I now agree with every row, the re-entrancy one included.

New in the revision, nothing blocking. One order to keep when coding:

- In `_close()` and `_start_breach()`, call `_end_cue(s)` **before** `door_changed.emit(...)`. After it, a listener that answers "closed" with a new
  `cue_launch()` on that bay would have its fresh cue wiped while the doors stay OPENING, and the cycle would end in a normal `_launch()`.
  `_kill()` is safe either way: it sets `dead` first, so the cue is refused.
