VERDICT: CHANGES_REQUESTED

Round 1 review of `3-plan.md` (Ph12 t6, the Dreadnought shell), checked against the epic plan
`docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` (*For every task*, §2.1, §2.6.1–§2.6.8, §2.15, §2.16) and the code @ `18e2d57`.

The plan is close. It builds §2.6 faithfully, reuses the Phase 11 machinery without changing it, and its geometry holds up. I checked every lane
against the §2.6.2 rectangles. The changes below are all small, but three of them hit an explicit rejection criterion: a regression with no test,
an epic API item dropped without saying so, and a numeric claim that is off. Fix them in the plan before the unattended run, so the implementer
does not copy the template's bug or pin the wrong number.

## Required changes

**R1. The sticky attack cap has no test, and the template has exactly the bug it should catch.**
`fortress_brain.gd:273-277` (`_set_attacks`) resets `_max_attacks = config.max_concurrent_attacks` on every phase except `critical`. The
Dreadnought has two tracks, so an implementer who copies that shape gets this: on path P3 (core 35 % → `critical`, then an engine → `listing`),
the `listing` entry drops the cap from 3 back to 2. The plan states the right rule ("`critical_max_concurrent_attacks` once `critical` or
`crippled` has been entered"). But row 5 only checks "2 at spawn, 3 after `crippled`", which passes on the broken build. Add these to row 5 (with
`quiet: false`):
- `critical` then `listing` keeps 3.
- `crippled` alone keeps 3 through a later `critical`.

The plan also names no accessor for the cap. With `committed_parts()` 0, `attack_gate_for()` returns true for a cap of 2 and of 3 alike, so it
cannot tell them apart. Name an accessor, e.g. `DreadnoughtBrain.attack_cap() -> int`.

**R2. The epic's `phase()` brain API is dropped without being listed.**
The epic plan (*For every task*, Brain API, line 53) lists `phase()`. The task plan uses a `phase` var instead, and it has to:
`test_base_enemy.gd::test_every_phase_refusers_refuse_a_tow_in_every_phase` (around line 565) writes `brain.phase = phases[...]`, and GDScript will
not compile a class that declares both `var phase` and `func phase()`. So the deviation is right, but it is silent. Later tasks (t7, t8, t10) read
the epic API. Record "`phase` is a var, not `phase()`" in the plan, and add it to the `### Phase 12, built in t6` DECISIONS line that build step 5
already writes.

**R3. The `rocket_clear_radius()` value is wrong.**
`Vector2(208, 448).length() / 2 + 8` = **254.9656**, not 254.98. Row 7 pins it. Either assert the formula's value, or use 254.966 with a tolerance
of 0.001. A test typed as "≈ 254.98" with the fortress's 0.001 tolerance (`test_space_fortress.gd:775`) fails on a correct build.

**R4. The ≥ 2 rule on the crippled-then-critical path is deferred, and should be listed as deferred.**
Epic §2.6.7 row 6 requires "≥ 2 aspects on the crippled-then-critical path". In t6 that cannot be met: only `visuals` is built, and the cap does
not change at `critical` after `crippled`. Row 6 already says t7 raises it. Also add it to **Out of scope** with the reason (MOVEMENT's
thruster-rate field is t7), so t7's plan cannot miss it.

## Should fix (small; the implementer would otherwise find them red at step 4)

**S1. The fixture's rejection of an unknown key needs a testable design.**
The plan specifies "`assert(key in config)` plus a `push_error`". A failing GDScript `assert` raises a script error and aborts `spawn()` without
cleanup. The instantiated Dreadnought then leaks as an orphan, which `scripts/check-test-leaks.sh` flags. GUT 9.7.1 also fails the test on the
engine error unless it is consumed (`addons/gut/error_tracker.gd:34-36`, all three `treat_*_as` default to FAILURE). Do this instead:
1. Validate every key before `instantiate()`, or free the instance on failure.
2. `push_error` and return null.
3. In row 8, assert the null result and `assert_push_error(...)`. `tests/unit/test_anchor_idle.gd` is the precedent.

**S2. State the real-physics frame budgets for rows (a) and (b).**
The fortress mirror's 40 and 30 frames are marginal on these longer lanes:
- (a) Homing missile, 500 px/s, hit radius 7 (`homing_missile.tscn:47`): about 280 px to the tube, so contact around frame 34.
- (b) Warhead, 640 px/s, radius 7: 285 px from local (84, 400) to the broadside's bottom edge, so contact around frame 27.

Write ≥ 50 and ≥ 40 frames (or move the warhead's start to y 300), with the arithmetic in a comment as the fortress file does.

**S3. `damage_part` should break the bubble only while it is up.**
The plan's condition "if the part's hurtbox holds an absorber" stays true while the bubble reboots: `ShieldSector` keeps it attached
(`enemy_shield.gd:152-154`, `shield_sector.gd`). So the second step of a core ladder (324 → 315) fires a 0-damage HitBox that reaches
`received_damage(0)` and emits `damaged(0)`. That is harmless but noisy. Gate the break on `shield_of(id) != null and shield_of(id).is_up()`.

## Checked and correct (no change needed)

- **Part rectangles (§2.6.2).** Every part lies inside x ±104 / y ±224. The broadside's outer edge (x 104) and the engines' stern edges (y −224) are
  flush, which the inside check allows. No two parts overlap. Row 1's boundary is right: x +90 + 20 = 110 > 104. `WakePoint` (±56, −264) is
  outside the hull, and (0, −72) in the part's frame is right.
- **Homing lane (a).** From local (300, 260), the tube's homing point is at 306.75 and broadside_port's at 322.89, so the tube is nearest. Rack 335.4
  and generator 378 are further. `homing_missile.gd:_fly_to_target` turns instantly and re-asks `homing_point()` every tick. The tube stays nearest
  along the whole path: at the hull entry (104, 218.2) it is 106 px against the broadside's 199. The path meets the tube at x 20 (y 200.3, inside
  172–220) and stays clear of the broadside (y 209–218 > 108).
- **Warhead lane (b), bullet lane x +84 (row 2), and the y +150 crossing.**
  - Nothing lies on x 84 between y 224 and the broadside's bottom edge at 108.
  - The y 150 crossing passes 16 px from the rack (top 134) and 22 px from the tube (bottom 172).
  - The bullet capsule is about 2.4 px half-width (`bullet.tscn`, scale 0.236). The warhead and rocket hitboxes are radius 7.
- **Asteroid rows (c) and (d).** (c) clears the tube by 41.76, the rack by 41.23 and the broadside by 52.15, all more than the asteroid's 28 px
  radius (`big_asteroid.tscn`, contact 1024 / 0). (d) at (84, 20) sits over the broadside.
- **Beam rows.** `beam_behavior.gd:97-101` picks targets by **node centre** within 12 px of the line, not by hurtbox overlap.
  - On x 0 the beam hits the root, tube, rack, generator and core (a direct emit, so it bypasses the core's bubble).
  - On x +84 it hits only broadside_port. So (f)'s "root unchanged" is vacuous for the beam (the root's centre is 84 px off the line). That is
    harmless, because the armour still covers it.
  - (g)'s near edge at y +224 is right.
- **HEALTH boundary.** 0.35 × 900 evaluates to exactly 315.0 in doubles, and `floori` gives 315. The driver's test is
  `current <= ratio * max + 1e-6` (`boss_phase_driver.gd:160-161`), so 315 enters `critical` and 324 (0.36) does not.
- **Driver wiring.** `phase_entered(index, phase_id)` with `.bind(track)` calls `_on_phase_entered(index, phase_id, track)`, because Godot 4
  appends bound arguments. The epic's `(track, index, id)` was only notation, and the plan says so.
  - Both drivers' `bind()` enter phase 0 synchronously (`boss_phase_driver.gd:45-47`).
  - `BossReinforcements` takes `PhaseDriver` (`boss_reinforcements.gd:91-116`).
  - `validate()` passes: listing / crippled use `module_ids` [2 ids] with counts 1 and 2, every mask has ≥ 2 bits, and critical's `health_module`
    `core` exists.
  - `test_boss_phase_rules.gd` pre-filters scenes on the driver script's path text (line 46). A hand-written `.tscn` naming
    `res://global/boss/boss_phase_driver.gd` is found.
- **Core death.** Killing the core through `kill_part` first lowers the core's `Health`, which enters `critical` (handler runs, not yet dying). Then
  `destroy()` → `destroyed` → `set_health(0)` → death latch. That matches the fortress. Row 4's engine kill after the latch is ignored by the
  `_dying` guard. `scuttle_all()` kills any `BaseEnemy` in `EscortContainer.of(host)`, so the `ensure()`d drone is scuttled
  (`boss_reinforcements.gd:169-184`).
- **Shields.** `ShieldSector` takes its params and frees every bubble in the generator's destroy call (`shield_sector.gd:117-137`). The bubble
  radius is the rectangle's half-diagonal plus the pad (`_hurt_radius`). Parts default to `hull_share` 0 (`enemy_module.gd:70`), so "root HP
  unchanged" holds. `Health` i-frames are off by default (`health_component.gd:17`), so ladder steps in the same frame all land.
- **Mounts.** `ModularHull.build_mounts(..., Callable(), 0)` followed by a per-part rebind works: `TurretMount` checks
  `telegraph_gate.is_valid()` (`turret_mount.gd:282`).
- **Fixture and gates.** The fixture matches §2.6.1, including the quiet fields the brain reads and the `hand_tick` pattern, and t7+ can use it
  (`physics: true`, `anchor`, `engaged`). The roster and invariant gates in §2.6.6 are all covered. Placeholder PNGs exist (Carrier and fortress
  folders). Nothing builds into t7–t13 beyond the `WakePoint` markers §2.6.2 places, and rules 4–5 of the t8 gate, which agree with epic §2.8.

## Round 2

VERDICT: APPROVED

I checked the "## Revision 2" section of `3-plan.md` (lines 179–193) and the amended *Out of scope* line (176) against round 1 and the code.

**Every round-1 finding is resolved:**
- **R1.** `attack_cap() -> int` is named. The cap is computed from both tracks' recorded phases and is never reset by the other track. Row 5 now
  checks for the fortress's reset bug: a second boss going `critical` then `listing` must stay at 3. That assertion fails on a copy of
  `fortress_brain.gd:273-277`, which is what it is for.
- **R2.** The `phase` field is kept, with the reason (GDScript does not allow a var and a method with the same name; `test_base_enemy.gd` writes
  `brain.phase`), and it is logged in DECISIONS.
- **R3.** The row asserts the computed expression (254.9656…) at a tolerance of 0.001. Correct.
- **R4.** *Out of scope* now lists the deferral with its reason and t7 as the owner.
- **S1.** Keys are checked against `DreadnoughtConfig.new()` before `instantiate()`, so a rejected spawn has nothing to leak. A fresh script
  instance exposes the same script and `ShipConfig` properties as the `.tres`, so `key in cfg` is a valid check. The failure path is `push_error`
  then `return null`. GUT 9.7.1 has `assert_push_error` (`addons/gut/test.gd:2389`), and `tests/unit/test_anchor_idle.gd:128` already uses it.
- **S2.** 60 frames gives a margin of about 26 frames for the homing rocket (contact around frame 34) and about 33 for the warhead (around
  frame 27). The clock scaling keeps each step at 1/60 game-second, as in the fortress file.
- **S3.** `EnemyShield.is_up()` (`enemy_shield.gd:141`: not rebooting, not lapsed, `points() > 0`) and `points()` (`:137`,
  `floori(capacity - _lost)`) both exist and behave as the plan assumes. A `HitBox` of `points()` always breaks the bubble, even after a partial
  regen leaves `_lost` fractional. Example: `_lost` 10.5 gives `points()` 109, so `_lost` becomes 119.5 and `points()` floors to 0, and
  `absorbs_hit` calls `_break()` (`:170-173`). A rebooting bubble gets no hit.

**Nothing new is broken.** Two editorial notes for the implementer, neither blocking:
1. **Stale body text.** Where the body and Revision 2 disagree, Revision 2 wins. The body still has the round-1 wording at four places:
   - line 68, `≈ 254.98`
   - line 84, `assert(key in config)`
   - line 88, "if the part's hurtbox holds an absorber"
   - line 145, `≈ 254.98`

   Edit those lines to match Revision 2 when starting, so nobody follows the old wording.
2. **The cap must come from the config, not literal numbers.** "→ 3, else 2" in R1 is the shipped values. `attack_cap()` must return
   `config.critical_max_concurrent_attacks` / `config.max_concurrent_attacks`, as line 74 says. Typed literals would break the quiet fixture: its
   cap is 0, and t8's gate relies on that.
