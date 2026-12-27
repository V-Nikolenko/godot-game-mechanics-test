# The Dreadnought's ram, extracted

## Problem

Nothing changes for the player. The Carrier (t10) needs the same final ram, and today it lives inside `DreadnoughtBrain`. A second copy would have to be kept
fair twice, so the cycle becomes one shared class.

## Design

`global/boss/ram_cycle.gd`, `class_name RamCycle extends RefCounted`; `ram_lane.gd` moves beside it (`git mv`, `.uid` included, so its UID is kept).

### Who owns what

| The cycle | The brain |
|---|---|
| step and step clock, aim point, freeze, planned line (direction, point, length, end, limit), the lane, the whole-tick boost, the contact damage, aborts and charges counters | movement `Phase`, speed while turning and in recovery, `_heading`, engine lights, start conditions, `_ram_ready_in` (cooldowns), the turning rule, the boundary, the dive cone |

### API (as §2.8, with the adjustments it allows)

```
enum Step { IDLE, LINE_UP, WIND_UP, CHARGE, RECOVER }
signal step_changed(step: int)          # last thing a step entry does; every other field is already written
class Params: the fields of §2.8, every one 0 until the owner writes it (a forgotten field shows at once)
func _init(params: Params, mover: EnemyMover, lane: RamLane, contact_box: HitBox, hull_size: Vector2)
func begin(pos, heading)                # ignored unless IDLE
func tick(delta, pos, heading, target, turn: Callable, length_limit := Callable(), clamp_dir := Callable()) -> Vector2
func cancel() -> bool                   # true if a step was running
func step() / is_active() / line_frozen() / aborts() / charges() / charge_dir() / charge_point() / charge_length() / charge_limit() / aim_point() / lane()
```

Adjustments and why:

1. **`length_limit` and `clamp_dir` may be an invalid `Callable()`** = no boundary (INF) / no cone. An identity function for `clamp_dir` would still make the aim go
   through `pos + dir * length`, which is not the same float as the aim itself. Skipping the call keeps Open Space bit-identical.
   `clamp_dir(v) -> Vector2` takes any vector and returns a **unit** direction; the cycle multiplies the aim's distance back (what the Assault code does now).
2. **`charge_limit()`** is added, so `edge_limit()` is a forward too (INF before the first plan and with no boundary, as today).
3. **`is_active()` is any step but IDLE**, RECOVER included (it is what `cancel()` returns). The brain's own `_ram_active()` (LINE_UP to CHARGE) reads the phase and is
   folded into the one place that still needs it.
4. **`min_length`** is checked once, on the freeze tick, after the line is planned: `min_length > 0` and `charge_length < min_length - 1e-6` ends the cycle to IDLE
   with the lane hidden and `aborts()` + 1. An equal length charges.

5. **The last line outlives its cycle.** `line_frozen()`, `aim_point()` and `charge_*()` keep their last values after RECOVER, an abort or a cancel, until the next `begin()`
   (which clears the frozen flag and resets the aim; the line itself is overwritten at WIND_UP), exactly as today. So a light that means "line frozen or charging" must also ask `step()`.

### `tick()` per step

The same operations in the same order as today:

- IDLE: returns `heading`.
- LINE_UP: clock; update the aim if there is a target; `heading = turn.call(heading, aim - pos, delta)`; within tolerance (and > 1 px away) -> WIND_UP and plan the line
  (lane shown on that tick); else at the cap -> IDLE, `aborts` + 1.
- WIND_UP: clock; while not frozen: aim, turn, then freeze at `wind_up x track_fraction` (heading snapped by `clamp_dir`) or re-plan; at `wind_up_seconds` -> CHARGE: whole
  ticks of `speed x delta` in what is left to the fixed end, boost for `(n - 0.5) x delta`, contact damage `damage`.
- CHARGE: `mover.face_toward(pos + charge_dir * 10000)`, returns `charge_dir`; when the boost has ended -> RECOVER, contact damage back, lane hidden.
- RECOVER: clock; at `recover_seconds` -> IDLE. Returns `heading` unchanged: recovery movement is the brain's.

### The brain side

- `bind()` builds `RamLane` (as now) and the cycle from the config and `assault` (both written before `bind()`), and connects `step_changed` to `_on_ram_step`.
- Before `bind()` the field holds an empty cycle (`RamCycle.new(Params.new(), null, null, null, Vector2.ZERO)`), so every forward and `_cancel_ram_cycle()` work on a bare brain, as
  today; `cancel()` guards a null mover, lane and box.
- `_on_ram_step(step)`: LINE_UP / WIND_UP / CHARGE / RECOVER set `phase` and the engine lights (CHARGING at WIND_UP, COMMIT at CHARGE, OFF at RECOVER). IDLE sets
  `phase = HUNT` and the timer: `ram_cooldown` when `phase` was RECOVER, else `ram_retry_delay`. (As built: no lights rule for a `min_length` abort, which the
  Dreadnought never has. The Carrier needs one.)
- `_update_phase()`: in RECOVER it ticks the cycle at the exact place where it counted the recovery before (after `_enter_hold`, before the leash rules), so the tick
  that ends recovery already flies as HUNT. HUNT and `_ram_may_start()` -> zero the jets, `_ram.begin()`.
- `_tick_movement()` in LINE_UP / WIND_UP / CHARGE: read the step first, tick the cycle, then request motion at the speed factor of the step the tick **began** in (LINE_UP 0.5,
  WIND_UP 0.3, CHARGE none). Request and boost are separate mover fields, so requesting after the boost instead of before changes nothing.
- `_cancel_ram_cycle(cooldown)`: `was` = `phase` in LINE_UP..RECOVER; `_ram.cancel()`; if `was`: lights OFF, `phase = HUNT`, `_ram_ready_in = cooldown`. `cancel()` always restores
  the contact damage and hides the lane, also from IDLE, as today; it ends a boost only from CHARGE.
- The turning rule is `_ram_turn(heading, to, delta)` (`turn_asym` at `_ram_turn_rates()`), the cone `_clamp_to_dive(v)`, the boundary `_edge_limit_for(pos, dir)`.
- All public queries become one-line forwards. `phase` stays a plain, externally writable field.

### Rejected

- A copy in the Carrier's brain (epic plan). A `Node` cycle with its own `_physics_process`: a second clock beside the brain's.
- `Params` as a `Resource`: the numbers belong to each ship's flat config, which stays the only authored source.
- Merging the Ram Corvette's or `RouteDash`'s charge into it: other rules, out of scope.

## Build sequence

1. Baseline: `scripts/gate-time.sh`, and the differential script (in `/tmp`, never committed) on the untouched code, twice, to prove the log itself is deterministic.
2. `tests/unit/test_ram_cycle.gd`, red. Move `ram_lane.gd`; write `ram_cycle.gd`; unit rows green.
3. Switch `DreadnoughtBrain`; the eleven suites that spawn it green, unedited.
4. Differential run against the baseline: zero differing lines.
5. Docs: `global.md` (new section), `assault.md`, `PROJECT.md` (what lives in `global/boss/`), the Dreadnought's `ENEMY.md` (the `ram_lane.gd` path), `CLAUDE.md`, `tests/README.md` (new
   file, gate time before / after), `DECISIONS.md` (the signature adjustments 1-3), the header of `dreadnought_brain.gd`. Then `check-test-leaks.sh`, `gate-time.sh`, the gate.

## Test plan

`tests/unit/test_ram_cycle.gd`: a bare `CharacterBody2D` + `EnemyMover` + `HitBox` + `RamLane`, the position written from the velocity, dt 1/64 (exact in binary).

| Row | Asserts |
|---|---|
| step order | LINE_UP, WIND_UP, CHARGE, RECOVER, IDLE from `step_changed`, one `charges()`, no `aborts()`; the step clocks last what the params say |
| damage window | the box deals `damage` on CHARGE ticks and `rest_damage` on all others; the lane is shown in WIND_UP and CHARGE only |
| line-up cap | never aimed (a `turn` that does not turn) -> IDLE at `line_up_cap`, `aborts()` 1, no lane, no boost |
| freeze | the line is not frozen one tick before `wind_up x track_fraction`, frozen on it; moving the target afterwards moves neither direction, point nor length; before it, both follow |
| whole-tick length | for limits that are and are not a multiple of the tick's travel (boundary: shorter than one tick's travel): the owner **crawls forward through the wind-up**, and the distance from the **freeze position** to where the charge ends is <= limit and > limit - one tick; and with `max_time` binding |
| `min_length` | limit 239 with `min_length` 240 -> IDLE on the freeze tick, `aborts()` 1, `charges()` 0, lane hidden; exactly 240 charges; `min_length` 0 with limit 0 still charges (the Dreadnought's rule) |
| cancel | in each of the four steps: true, contact damage back, lane hidden, no boost, IDLE; when IDLE: false and no signal; the frozen flag and the line stay readable until the next `begin()` (also asserted after a full cycle) |
| empty cycle | with null mover, lane and box `cancel()` and every query are safe |
| cone | `clamp_dir` bends the aim and snaps the returned heading on the freeze tick; without one the aim is exactly the predicted position |
| aim | lead is `clamped_lead_time`; losing the target keeps the last aim |
| begin while running | ignored |

**Refactor proof:** every `test_dreadnought*.gd`, `test_difficulty_heavies.gd`, `test_difficulty_roster.gd`, `test_base_enemy.gd`, `test_boss_phase_rules.gd` unedited and green, and the
differential run (`--fixed-fps 60`): seed 1201, each harness, 60 s of `critical` (3600 ticks), against a scripted moving player. Per tick it logs the exact bytes of position, velocity,
rotation, `phase`, contact damage, `heading()`, the lane, the charge line, `edge_limit()`, `ram_aim_point()`, `ram_line_frozen()`, both counters, `is_boosting()`, the engine lights,
`movement_snapshot()`, committed parts, commanded turn rate and `_ram_ready_in`. Beyond the criterion, per harness: `listing`; an EMP in each of the four steps; both engines lost in a
wind-up; a 0.5 s cap (7 aborts); **every ram field at a non-shipped value** (an unwired one shows); **the core killed in LINE_UP, WIND_UP, CHARGE and RECOVER**; 60 s with all weapons on
real physics. The baseline (52,852 lines, recorded on the untouched code) is byte-identical between two runs. A control (`ram_track_fraction` 0.41) must produce differences.

## Risks

- **Phase written from outside** (tow sweeps, gate rows): the cycle stays IDLE. Those rows never tick in a ram phase. If one did, `tick()` returns the heading and the hull holds
  course; the old code would have flown a ram from a zero aim. Nothing in the game does this.
- **Params are read once, at `bind()`**, where the brain used to read the config live. Nothing writes the config after `_ready()` in the game.
- **Class cache:** a moved script needs one `--import` before the first run.

## Out of scope

The Carrier's ram (t10), the exhaust trail (t9), any number, `test_dreadnought_ram.gd`.
