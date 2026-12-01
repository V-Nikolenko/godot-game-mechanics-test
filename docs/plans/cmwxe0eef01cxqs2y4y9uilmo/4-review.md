VERDICT: CHANGES_REQUESTED

# Review of `3-plan.md`, Phase 12 t8 (Dreadnought weapons), round 1

Scope checked: the task plan and `1-context.md`, epic §2.8, with §2.1, §2.15, §2.16 and "For every task", and `CLAUDE.md`. Code read at HEAD:
`dreadnought.gd`, `dreadnought_brain.gd`, `dreadnought.tscn`, `dreadnought_config.*`, `turret_mount.gd`, `burst_cannon_mount.gd`, `rocket_battery_mount.gd`,
`torpedo_tube_mount.gd`, the mount `.tscn`s, `turret_mount_slot.gd`, `turret_mount_builder.gd`, `modular_hull.gd`, `bullet_pool.gd`, `enemy_rocket.gd`,
`enemy_ordnance.gd`, `dumb_rocket.tscn`, `energy_torpedo.tscn`, `heavy_shell.tscn`, `fortress_brain.gd`, `test_fortress_weapons.gd`, `dreadnought_fixture.gd`,
`enemy_ai_harness.gd`, `test_dreadnought.gd` and `test_dreadnought_movement.gd`. The working tree already has uncommitted code for D2–D5 (`git diff`). Those
changes follow the plan, so the findings below apply to that code too.

What is right: the signal names (`phase_changed(phase: int)`, `round_fired(projectile)`, `expired` with no arguments on both `EnemyRocket` and `EnemyOrdnance`)
and the refusal counters (`shots_refused`, `rockets_refused`, `torpedoes_refused`) exist as the plan names them. The rack and the tube spend no tick in FIRE
(`turret_mount.gd` TELEGRAPH branch: `_enter(FIRE)`, then `_fire_tick(0)` returns true, then `_end_fire()`), so their committed window is their charge, as
the plan says. A torpedo shot down emits `expired` synchronously (`enemy_ordnance.gd` `_on_hurt` → `_on_health_changed` → `_defuse` → `expired.emit()`), so
"frees the rack that tick" can work. The own-fire layer facts in row 9 hold: the shell's HitBox mask is 1152, the rocket's HurtBox mask is 96, the torpedo's
HurtBox is 512/96 and its Proximity mask is 128, and the parts' mask 1120 has no 256 bit. A 16× clock keeps a 1/60 s physics step (`tests/README.md` rule 1),
so row 12 cannot tunnel. Putting the wiring in the brain (`wire_mounts()`), raising the broadside cooldown only upward, the guarded cuts and the snapshot all
match §2.8. Nothing reinvents shared code, and the plan breaks no single-writer, flat-config or clock rule.

## Must-fix

**M1. With the separation rule as written, whichever of the rack and the tube fires first blocks the other for good. Rows 6 and 11, as specified, cannot
pass.** Gate rule 2 (§2.8; `dreadnought_brain.gd` WIP `attack_gate_for`) refuses the rack while any own torpedo is live, and the tube while any own fan rocket
is live. Neither weapon waits for its own ordnance. The numbers:
- `critical` + `crippled` (factor 0.45). Rack period = `charge_seconds` 0.5 + 6.0 × 0.45 = **3.2 s**, but a rocket lives **4.0 s** (`dumb_rocket.tscn`
  `max_time`; the plan's rows return rounds at `max_time`, as `test_fortress_weapons.gd:88-92` `_life()` does). The rack re-telegraphs (its own rule does
  not stop it) while its last fan is still live, so `live_own_rockets() > 0` holds forever and the tube never telegraphs again. Tube period = 1.0 + 7.0 × 0.45
  = **4.15 s**, against a 10 s torpedo life. If the tube goes first, the rack never fires.
- Shipped cooldowns. Tube period = 8.0 s, under the 10 s torpedo life (≈ 9 s for a real torpedo that misses: §2.4, 3 s at 160 px/s, then 320 px/s to 2400 px).
  While the player stays inside the tube's ±55°, the rack never fires again.

Row 6 ("launches from all four parts (non-vacuous)", arcs opened, 30 s) and row 11's stress ("both kinds launched", 60 s in `critical` + `crippled`, player
600 px ahead of the bow) therefore fail on any seed: only the first of the two ever launches. The non-vacuity clauses are right to ask for. What they expose
is a gameplay defect: in the extreme-weapons phase the boss throws only one of its two ordnance weapons, and which one depends on initial aim. The plan has
to settle this explicitly and record it in `DECISIONS.md` (`### Phase 12, built in t8`) and in `ENEMY.md`. Two acceptable routes:
- (a) **Preferred: alternate the two.** For example, rule 2b: the rack or the tube is also refused while its own ordnance is live, and when both may go,
  the one that launched less recently goes first. This adds to the epic's rule 2 and contradicts none of it. It needs a row showing that both alternate in
  the 60 s stress.
- (b) Accept the monopoly as an owner choice, write it down, and make the rows feasible. Row 6's pool stress then runs per pool: the rack with the tube
  dead and the tube with the rack dead. That is the worst case for each pool anyway, because pools are per mount. Row 11's stress then asserts the
  separation plus exactly which part holds the slot, not "both launched".

**M2. Row 2 (ripple order) and the whole-volley half of row 3 rely on seed luck.** At `setup()` each mount starts at a random scan offset:
`turret_mount.gd:96` `_scan_offset = rng.randf_range(-half, half)`, with half = min(45°, 20°) for a 40° traverse. A HEAVY_CANNON turns at 0.9 rad/s and
fires only with `aim_error()` inside ±3°, so the three mounts of a side become ready up to ≈ 0.6–0.8 s apart, in an order set by the seed. The brain's
bow → mid → stern tick order makes the ripple run bow-first only when all three are ready on the same tick, which is what §2.8 says ("with all three
ready"). As written, row 2's "first-shell times bow < mid < stern" passes or fails depending on seed 1201's draws, and on draw-order changes (see S7).

The row must set readiness up deliberately. One way: park the player on the abeam line but beyond `fire_range` from every mount's pivot (more than 900 px
from the stern mount; ≈ 1000 px from the hull centre works). The mounts are in their arc and track (`_aim_and_turn` runs in TRACK), but `_wants_telegraph`
is false. Wait until every mount's `aim_error() <= deg_to_rad(fire_cone_deg) / 2`, then move the player to 600 px. Assert that precondition in the row.
Row 3 needs the same setup, or its "port mid and stern still telegraph" can fall outside the bow's committed window for reasons the row is not testing.

**M3. No row covers D4's mode and engagement rules.** "In Assault nothing the Dreadnought owns fires outside `EnemyWorld.view_rect()`" is a For-every-task
rule. D4 swaps the fortress's hull-centre test for a new per-mount pivot test and argues the change is needed ("its centre can be in view with the bow tube
outside it"). No row checks it, nor "not engaged → scan" (Assault ENTER, Open Space IDLE). The fortress has the equivalent row
(`test_fortress_weapons.gd:340` `test_assault_fires_nothing_until_enter_ends`). Add, in the Assault harness:
- the hull nose-down with its centre in view and the tube pivot below the view's bottom edge (hull y ≈ 600 → tube at y ≈ 796, view 0–720), player ahead
  of the bow: no tube TELEGRAPH. Control: the hull moved so the tube pivot is in view → it telegraphs.
- spawned above `assault_leg_high_y` (ENTER): every mount in SCAN and no TELEGRAPH until HUNT.

Reverting D4 to the hull-centre test must make the first row fail.

## Should-fix

**S1. Row 12 (real physics, 16×) leaves the hull's motion and the timing unspecified.** "The brain ticked each physics frame" could mean fixture
`physics: true`. In that case `BaseEnemy._physics_process` steps the mover: the hull flies the Assault stadium, turns off the bow line, and closes on the
parked torpedo. At 90 px/s, the torpedo's distance from the launcher can drop below the rocket's arming distance (`enemy_rocket.gd` `_update_arming`:
`rocket_clear_radius()` + `body_radius` + `arm_clearance`, measured from the launcher's current position), and the rocket then passes through unarmed. State
the setup: fixture `physics: false`, `turn_request = STRAIGHT`, brain ticked from a physics-frame await, and the torpedo launched (speed 0) on the tick the
rack enters TELEGRAPH. Its `steer_window` 3.0 s holds it at `_launch_speed` (`enemy_ordnance.gd` `_move`), after which it accelerates to 320 px/s.
Also assert the torpedo's health before the hit, so "drops by exactly `impact_damage`" cannot pass without a hit.

**S2. Row 7's jets hold can pass vacuously.** Before the jets, the player sits in the stern arc, outside the broadsides' ±20°, so the mounts are clamped at
the arc edge and still have to slew. Assert that the first broadside TELEGRAPH comes within one tick of `jets_active()` going false, or that during the jets
some broadside mount has `cooldown_left() == 0` and `aim_error()` inside the cone. That shows the jets were what held fire.

**S3. Row 8 computes the orbit's turn rates from config (`cruise_speed / loiter_radius`, ×`one_engine_speed`) instead of measuring them.** §2.8 quotes
0.171–0.197 rad/s for the hunting orbit, a range that includes the radial correction (`_circle_desired`), and the only thing that lets a broadside fire in the
real hunt is `commanded_turn_rate()` staying under 0.30. Every planned row holds the heading STRAIGHT on a static hull, so nothing shows a broadside ever
firing in the actual orbit. A regression in the steering or the side mapping would silence the boss's main weapon with the whole suite green. Add a
measured row: hand-tick (fixture `hand_tick`) a settled Open Space orbit round a parked player, twin and `listing`. Assert the maximum
`commanded_turn_rate()` over the settled part is ≤ `broadside_fire_turn_cap`, and that the engaged side's broadside telegraphs at least once.

**S4. Float equality in row 6.** 0.6 × 0.75 = 0.44999999999999996 in double, and the slots author 0.45. "Every slot's `pool_period_factor` == the config
product" with `assert_eq` (the fortress precedent, `test_fortress_weapons.gd:452`, compares a single factor) will fail. Use `assert_almost_eq` for the
factor, the snapshot's `_cooldown_factor` and the cut cooldowns ("product 0.45, either order").

**S5. Row 3's boundary does not say how the starboard mount gets into TELEGRAPH.** With the player abeam port, the starboard side is out of its ±20° arc.
Name the route: opened arcs on the instanced mounts plus a reachable player, or a real second ready state. Do not call `TurretMount._enter()` (private, and
it emits `phase_changed`, which the brain records).

**S6. The `_expire` helper copied from `test_fortress_weapons.gd:141-155` re-emits `expired` at `max_time` on every recorded round.** In row 11, a torpedo
that was shot down has already emitted `expired` and been recycled, and by its `max_time` it may be back in flight from the same pool. A second
`expired.emit()` then ends that live instance early, erasing it from `_own_torpedoes` and recycling it. Remove a round from the row's live list when it ends
early.

**S7. Mount setup consumes brain rng draws.** `TurretMountBuilder.build()` → `setup()` makes 2 draws per mount (`turret_mount.gd:96-97`) from the brain's
rng before `DreadnoughtBrain._start()` draws `_side` (`dreadnought_brain.gd:475`). Eight mounts shift every seeded spawn's engaged side and every later draw.
The t7 rows read `engaged_side()` rather than assuming one, so they should hold, but say so in the plan. Note too that the `opts.bare` lever, if used, gives
movement rows a different draw sequence from weapon rows. Record it with the gate-time line.

## Acceptance criteria versus the plan

- Rows 1–12 in both harnesses where required: **not yet**. Row 6 and row 11's stress are infeasible (M1), row 2 is nondeterministic (M2), and D4 is
  untested (M3).
- Fairness row 270 ≤ 0.8 × `cruise_speed()` for both player scenes: covered (row 8). S3 asks for the measured counterpart.
- No pool empty in the 30 s worst-case stress: covered once M1's option is chosen. The pools are oversized: `pool_period_factor` scales the whole period,
  while the cut touches only the cooldown.
- `ENEMY.md` bow-chaser text, with angles from the tube's pivot: covered (build step 6).
- 2.8 s gate time: measurement plan and the pre-approved `opts.bare` lever are in place.

# Round 2
VERDICT: CHANGES_REQUESTED

Scope: the plan's "Revision after review round 1", checked against the uncommitted code (`git diff`, `tests/integration/test_dreadnought_weapons.gd`) and epic
§2.8. I ran the file, which is green (25/25, 494 asserts, GUT `Time` 3.679 s). I made two mutations, and probed the rows with a moving player, on a scratch copy
of the tree in `/tmp`. The repo was not touched.

## Round-1 findings, verified in code and tests

- **M2 resolved.** `_aimed_port_volley()` (`test_dreadnought_weapons.gd` ~l.276) closes the config cap for 2 s. It then asserts that every port mount is in
  TRACK, cooled down and inside its cone before the cap reopens, and that the bow telegraphs on the reopening tick. Rows 2 and 3 no longer depend on the
  seed.
- **M3 resolved, and the new rows can fail.** Mutation: `dreadnought_brain.gd:364` `view.has_point(mount.global_position)` changed to
  `view.has_point(actor.global_position)` (hull centre). Result: `test_assault_a_mount_outside_the_view_holds_fire_while_the_hull_centre_is_in_view` fails
  ("[1] expected to equal [0]"), deterministically over 3 runs. Row 12 also fails (see S-b). The ENTER and Open Space IDLE rows each have a working control.
- **S1–S7 resolved.** S1: row 12 runs with physics off, STRAIGHT, and the torpedo full before the hit. S2: `held[1] > 0`, and the first telegraph comes within
  one tick of the jets ending. S3: section 14 is hand-ticked, measures peak ≤ cap and telegraphs in all three engine states. S4: every factor comparison is
  `assert_almost_eq`. S5: no `_enter()`. S6: the live set is erased on each round's own `expired`. S7: recorded in DECISIONS, and the fixture now has
  `opts.bare`.
- **M1 only partly resolved. See N1.** Mutation: `_turn_claimed_by()` forced to return false. Result: the 60 s stress fails in both harnesses (19 rack
  launches, 0 tube launches) and so does row 6's 30 s pool stress (tube never launched). These rows can catch a missing turn-taking rule. They cannot catch
  N1.

Turn-taking logic (`dreadnought_brain.gd:185-200`, `:404-405`), case by case. There is no deadlock: there is one claim slot, and the claimant can be refused
only by the other's commit (bounded by the charge, because the other cannot newly commit while the claim is fresh), by the other's live ordnance (bounded by
its life, because nothing new launches), or by the cap (both broadside arcs cannot hold the player at once). The claim cannot get stuck: it lapses one tick
after the claimant stops asking. That covers a claimant that dies (its mounts are UNPOWERED and stop asking), leaves its arc, or is refused by ram rule 1,
which returns before rule 2. EMP freezes `_clock`, so the claim survives the window, which is harmless. A claimant refused by the cap keeps its claim
(l.198), which is correct. Tick order does not matter. The two can never be committed together, and the two kinds can never be in flight together, because
rule 2 is checked before anything else can pass, and `round_fired` and `expired` update the record synchronously.

## Must-fix

**N1. The turn passes cleanly only for a near-stationary player. With any realistic player movement, the one-ordnance monopoly from round 1 comes back.**
`_turn_claimed_by()` (`dreadnought_brain.gd:405`) keeps a claim for exactly one tick without a request. A claimant asks only while it is in TRACK, cooled
down, in range and **aimed inside its cone**: the rack's cone is ±4° at 2.0 rad/s, the tube's ±5° at 1.2 rad/s. When the player changes velocity, the
lead point jumps (`lead_blend` 0.6), so the claimant spends a few ticks out of its cone. The claim lapses, and at the cut cooldowns the other weapon is
already cooled and fires again at once. The rack's period is 3.2 s against a 4 s rocket life; the tube's is 4.15 s against a 10 s torpedo life.

I probed this on a copy: the row-11 stress setup (`critical` + `crippled`, player 600 px ahead of the tube), with the player moved every tick and its
velocity set accordingly. TELEGRAPH order over 60 s, identical in both harnesses:
- parked (the shipped row): rack, tube, rack, tube … (alternates)
- sine ±30 px over 4 s, or ±60 px over 3 s: alternates
- sine ±100 px over 2 s (peak 314 px/s, under either `cruise_speed()`): **18 rack launches, 0 tube**
- square jink ±20 px every 1.5 s at ±360 px/s: **1 rack launch, then 13 tube launches**

A player in the extreme phase is never parked, so the shipped rule still lets the boss throw only one of its two ordnance weapons, depending on which one
happens to lose aim. That is the defect round-1 M1 asked to remove. The parked stress and row 6 cannot see it.

As a check, I replaced l.405 with a 1.0 s grace (`_clock - _turn_claim_clock <= 1.0`). Alternation came back in every case above except a ±250 px
teleport every 0.6 s. Required:
- Make the claim survive a claimant's brief aim loss while staying bounded. For example, a config `ordnance_turn_grace`, or holding the claim while the
  claimant part is alive and the target is inside its arc and range.
- Add a moving-player stress row in both harnesses (a sine strafe at or below `cruise_speed()` plus a jink) that asserts ≥ 2 launches of each kind and
  alternation.
- Keep a bounded-lapse row: a claimant whose target leaves its arc frees the other within the grace.
- Update the "stops asking for a tick" wording at `ENEMY.md:196` and `DECISIONS.md:4759`.

**N2. The gate-time allotment (2.8 s, acceptance criterion) is not met on current measurements, and the pre-approved lever is already used.** Per-file GUT
`Time`, HEAD versus the working tree:
- `test_dreadnought.gd`: 1.976 → 2.21 s
- `test_dreadnought_incoming_damage_paths.gd`: 0.956 → 0.878 s
- `test_dreadnought_movement.gd`: 1.007 → 1.021 s, with `opts.bare` already applied
- `test_dreadnought_weapons.gd` (new): **3.679 s**

That predicts ≈ +3.8 s of whole-suite delta against 2.8 s. Plan build step 5 (two `scripts/gate-time.sh` runs) has not been done yet: there is no
`tests/README.md` t8 line. Required: measure it. If it is over, trim the file or take the overrun to the owner. Do not record it as inside the allotment.
Candidates that keep each row's meaning:
- run row 5's two 60 s stresses and row 11's 60 s stress at `COARSE` where the assertion is about counts, not single ticks (the committed windows are
  ≥ 0.5 s);
- end row 1's control runs and row 14's settle earlier;
- shorten row 5's second minute once the peak of 3 is reached (the `until` callable already supports an early end).

## Should-fix

**S-a. The tube's cut period is misquoted in three places.** `dreadnought_brain.gd:180`, `ENEMY.md:197` and `DECISIONS.md:4757` say "the tube's 3.6 s". The
period is `charge_seconds` 1.0 + 7.0 × 0.45 = **4.15 s**, which is the number round 1 used. The conclusion does not change.

**S-b. Row 12 works only because the Assault camera has panned.** At the hit, `EnemyWorld.view_rect()` is (0, 380)–(1280, 1100) because the player is at
y 1060. The hull centre (640, 360) is outside the view, and the rack's pivot (640, 470) is inside it by 90 px. That is correct under the per-mount rule, and
it is why the hull-centre mutation also failed row 12. But a later camera or harness change would fail this row on "the fan left", for a reason that has
nothing to do with rule 2. Assert the rack pivot is in view before the loop. Or place the player and torpedo so the camera does not pan (for example,
everything 100 px higher), so the row's precondition is stated rather than incidental.

## Acceptance criteria

- Rows 1–12 pass in `test_dreadnought_weapons.gd`, with rows 1 and 11 in both harnesses: yes, all green, and both mutations are caught. N1 adds a row.
- Fairness 270 ≤ 0.8 × `cruise_speed()`: yes (row 8, from instantiated nodes), and the measured orbit row 14 covers it.
- No pool empty in the 30 s worst-case stress: yes, in both harnesses. It is non-vacuous only because of turn-taking (the mutation fails it).
- ENEMY.md bow-chaser text: present (`ENEMY.md` *Weapons*), with angles from the tube's pivot.
- 2.8 s gate time: **not met on current numbers** (N2).
- CLAUDE.md conventions: no new UIDs (slots are path-only), a flat config, accumulated clocks, signals with their declared arity, and the brain only
  requests. Nothing else found.

# Round 3 (confirmation)
VERDICT: APPROVED

Scope: only round 2's N1, N2, S-a and S-b, checked against the uncommitted working tree. The file is green in the repo (26/26, 542 asserts, GUT `Time`
2.561 s). Every mutation and probe ran on a scratch copy (`/tmp/r3rev/repo`). Nothing under `/workspaces` was edited except this section.

## Round-2 findings, verified in code and tests

- **N1 resolved.** `_turn_claimed_by()` (`dreadnought_brain.gd:404-405`) now holds a claim for `config.ordnance_turn_grace` + `CLOCK_EPS` since the
  claimant's last ask. The field is in `dreadnought_config.gd:69-72` (flat, Weapons group) and `dreadnought_config.tres:40` (1.0). The refresh paths
  are unchanged (`:194-199`): the claim is taken on a rule-2 refusal, refreshed while the claimant asks, and cleared on its TELEGRAPH (`:398-399`). The
  bound holds. A claimant that dies, leaves its arc or is held by rule 1 stops asking, so the other is refused for at most 1.0 s. An EMP freezes `_clock`,
  which is harmless, as round 2 found. I found no new deadlock: there is still one claim slot, and the claimant is refused only for a bounded reason.
  - The rows: `MINUTE_CASES` × `_motion` (`test_dreadnought_weapons.gd:730-781`) covers parked, strafe (±100 px over 2 s, peak 314 px/s) and jink (±20 px
    every 1.5 s at 360 px/s), in both harnesses. They assert no tick with both kinds live or both committed, at least 2 launches of each kind, and strict
    alternation. At the shipped values all six cases give `RTRTRTRT`.
  - Mutations:
    - `grace` 0.0 fails parked and jink in both harnesses (`R` then 14 `T`).
    - `grace` 0.05 (one COARSE tick, the round-2 rule at this step) fails jink in both harnesses.
    - A claim that never lapses (time bound removed) fails the lapse row.
  - At the game's own 1/60 s step (scratch copy, `_run` and `_motion` at `DT`), the shipped 1.0 s gives `RTRTRTRT` in all six cases. A 1/60 s grace
    reproduces round 2's probe exactly: strafe gives 18 × `R`, jink gives `R` then 13 × `T`. So the fix holds at the real tick rate, not only at COARSE.
  - The bounded-lapse row (`:783-807`) is present and can fail (see note 1).
  - The wording is updated: `ENEMY.md:194-199` and `DECISIONS.md:4757-4762` now say "has not asked for `ordnance_turn_grace`". Neither says "a tick" any
    more.
- **N2 resolved.**
  - The figures: `tests/README.md:774` records 216.933 / 217.245 s (mean 217.09) against 214.635 / 214.655 s (mean 214.645). That is +2.44 s against
    the 2.8 s allotment, and the `opts.bare` lever is disclosed.
  - The logs (`/tmp/t8/{base,after}{1,2}.log`) match these figures: 3220 → 3246 tests, all passing, output ≈ 432 KB of the 1 MiB limit.
  - Both "after" runs started after the last source edit. The `.tres` was saved at 12:23:59, and `after1` ended at 12:28:13 after ≈ 234 s of steps.
  - The baseline was taken at the t7 close (08:17) and not re-measured beside the after runs. The README says so. The margin, 0.36 s, is under the
    ≈ 0.5 s run noise the README itself quotes. It is within the two-run-mean rule, but it is not a comfortable margin.
- **S-a resolved.** "4.15 s" appears at `dreadnought_brain.gd:180`, `ENEMY.md:198` and `DECISIONS.md:4757`. No "3.6 s" remains.
- **S-b resolved.** Row 12 (`test_dreadnought_weapons.gd:847-860`) records `EnemyWorld.view_rect().has_point(rack.global_position)` at each of the five
  launches. It asserts `[true × 5]` with a "precondition" message, so a camera or harness change now fails with a named cause.

## Non-blocking notes (no change required for t8)

1. **The lapse row measures the grace only because the grace (1.0 s) is longer than the rack's slew to the port beam (≈ 0.82 s).**
   (`test_dreadnought_weapons.gd:783-806`.)
   - The row's comment says the rack is "ready and aimed" when the player moves. It is not.
   - Probe: the rack first comes inside its 8° cone 0.833 s after `_place(h, d, PORT_ABEAM)`. With any grace from 0.0 to 0.5 the rack telegraphs at
     0.817 s, and the row fails on "within a tick or two of it". The cause is the slew, not the claim.
   - At the shipped 1.0 s the row is correct and discriminating. A later retune of `ordnance_turn_grace` to ≤ ≈ 0.85 s would fail it on a correct build,
     with a misleading message.
   - If it is touched again: assert that the rack has been inside its cone for some tick before `grace − DT`, so the precondition is stated, the way S-b
     was handled.
2. **At COARSE the strafe cases no longer catch the round-2 rule on their own.**
   - With `grace` set to one COARSE tick, strafe still alternates. Only jink fails.
   - At 1/60 s the strafe case does fail: the 18 × `R` above.
   - The requirement is still met, because the jink cases fail in both harnesses. Keep jink in `MINUTE_CASES` if the row is ever trimmed.

No new defect found in the fixes.
