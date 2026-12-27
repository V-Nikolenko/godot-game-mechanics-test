VERDICT: CHANGES_REQUESTED

The extraction itself is sound. I traced every ram path in `dreadnought_brain.gd` against the plan and found no change in behaviour. Three gaps
in the proof need closing (1-3). Each is a line or two in the plan; no redesign. Items 4-6 are small and can be fixed in the same edit.

## Must change

1. **An unwired parameter would pass every check.** The plan gives `Params` defaults equal to "the Dreadnought's Open Space numbers". Those are also the shipped
   Normal values (`dreadnought_config.tres:49-63`). If `bind()` forgets to copy, say, `ram_lead_max` or `ram_wind_up_seconds`, the differential run at Normal still shows zero
   differences and every suite stays green. The loss would be real: `ram_wind_up_seconds`, `ram_lead_min` and `ram_lead_max` are difficulty-tuned
   (`dreadnought_config.gd:16-22`), and `test_difficulty_heavies.gd:279-302` reads only `d.config`, never the ram in motion. In the ram suite, `ram_line_up_cap` is the only
   cycle parameter a row overrides (`test_dreadnought_ram.gd:710`). It also contradicts the plan's own line that the ship's config "stays the only authored source",
   and a field the Carrier forgets would silently get a Dreadnought number.
   Fix: give the `Params` fields no meaningful default (0; `min_length` 0.0 as in §2.8), so a forgotten field shows in the differential at once. Alternatively, add a
   differential case with every ram field set to a non-shipped value.

2. **The unit rows do not cover the crawl after the freeze.** Today the charge length is measured from the current position to the fixed `_charge_end`
   (`dreadnought_brain.gd:988, 998`), because the hull keeps crawling at speed x 0.3 after the line freezes (`:962`). In the planned fixture the cycle requests no motion in WIND_UP, so
   the body stands still, and a cycle that wrongly charged the full `charge_length()` would pass the "whole-tick length" row. §4.7 asks for "never past the limit", and
   the Carrier's promise in §2.10 (its centre never leaves the leash circle) rests on this.
   Fix: in that row the owner requests forward motion during WIND_UP; assert that the distance from the **freeze position** is <= the limit and > limit - one tick.

3. **Death in mid-ram is not in the differential, and no suite covers it.** The plan's extra cases are `listing`, EMP, both engines lost and a short cap. `silence()`
   (`:288-290`) is the third cancel path, with a different cooldown (`ram_cooldown`), and it runs after `suspend_ai()` has already ended the boost (`dreadnought.gd:402-407`), so
   it is the one path where CHARGE is cancelled with `is_boosting()` false. No row in `test_dreadnought_ram.gd` or `test_dreadnought.gd` kills the core during a cycle.
   Fix: add "core killed in WIND_UP, CHARGE and RECOVER". Also log the values that can drift without moving the hull at once: `heading()`, `ram_line_frozen()`,
   `ram_aim_point()`, `edge_limit()` and `_ram_ready_in`. The planned log has none of the first three by name, nor the timer.

## Should change (small)

4. **State what survives the end of a cycle.** Today `_ram_line_frozen` and the planned line stay as they were after RECOVER, an abort or a cancel, until the next
   `_begin_line_up` (`:900-906`); `begin()` clears only the frozen flag and the aim. The plan says this only for `charge_limit()`. Write it in the API comment and assert it in the
   cancel and step-order rows. The Carrier needs it too: its white light "from the frozen line to the charge's end" cannot be `line_frozen()` alone.

5. **Null safety before `bind()`.** Today every query and `_cancel_ram_cycle()` work with no `bind()` or a null host (`:165`, `:1061-1065`, `:1073`), and the file promises that a bare
   brain stays steppable (`:605`). One-line forwards to a null `_ram` would crash. No current test does this, so either always build the cycle, or guard and say so.

6. **Docs missing from step 5.** The epic plan ("For every task", Docs) wants departures recorded in `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`: add the invalid `Callable()`
   instead of an identity `clamp_dir`, and the extra `charge_limit()`. `tests/README.md` gets the before / after gate time and the new file. In `ENEMY.md:252` the bare
   `ram_lane.gd` needs its new folder; `PROJECT.md:613` lists what lives in `global/boss/`. The header of `dreadnought_brain.gd` should point to the cycle.

## Checked and found correct

- **Tick order.** RECOVER is counted in `_update_phase()` after `_enter_hold` and before the leash rules (`:718-756`), and the plan ticks it there, so the ending tick flies as HUNT and the
  `elif` still prevents a new line-up on that tick. The movement branch covers only LINE_UP to CHARGE, so there is no double tick.
- **Step-change ticks.** LINE_UP to WIND_UP, the cap abort and WIND_UP to CHARGE all request motion at the old step's speed (`:934`, `:962`); "the step the tick began in" keeps that. The
  freeze tick requests along the snapped heading, which is what the cycle returns. CHARGE requests none, including the tick that enters RECOVER (`:1007-1017`).
- **Request after boost.** `request_velocity` and `boost` write separate fields and `step()` picks the boost (`enemy_mover.gd:106, 123, 254-258`). Order does not matter.
- **Float identity.** Skipping an invalid Callable keeps Open Space off `pos + dir * length`; the Assault form is the same expression as `:1026` and `:973`. An identity function would indeed
  have changed bits. Keep `_charge_end` a `Vector2`, and keep the nested `minf` order of `:987`.
- **Cancel paths.** `_cancel_ram_cycle` captures the phase first and writes the timer last, so the `step_changed(IDLE)` handler's own timer is overwritten. EMP gives `ram_retry_delay`, HOLD and
  death `ram_cooldown`. `_enter_hold` then sets HOLD. Setting the engine lights OFF twice is harmless (`StateLight.set_state`).
- **Construction.** `config`, `assault`, the brain's `mover`, the difficulty-tuned private config and `contact_hit_box` are all ready before `bind()` (`dreadnought.gd` `_ready()`). No test
  writes a ram field after the spawn except `test_difficulty_heavies.gd:409`, which only evaluates a rule, so reading once is safe.
- **External `phase` writes** (`test_dreadnought.gd:574, 600`, `test_dreadnought_weapons.gd:821-829`, `test_base_enemy.gd:609`, `test_dreadnought_wake.gd:163`): none ticks in a ram phase
  with the cycle idle. The plan names the risk honestly.
- **Carrier (§2.10).** Turn factor in `turn`, leash circle in `length_limit`, `min_length`, `rest_damage`, no cone, own lights and cooldowns: all served. Beam and mount gates read the
  brain's phase or `step()`.
- **Conventions and reuse.** No timer, no motion writes, no self-reference. `RamLane` is named by class only (no scene or script path), so the `git mv` with its `.uid` is safe. Not merging
  `RouteDash` or the Ram Corvette is right. No unnecessary churn.

Tip: run the differential with `--fixed-fps 60`. A hand-ticked `move_and_slide()` moves by the idle delta before the mover measures its face point (`enemy_mover.gd:291-295`), so exact
rotation bytes may otherwise differ between two runs of the same code.

# Round 2

VERDICT: APPROVED

All six findings are closed. I read the revised `3-plan.md` and `/tmp/diff_ram.gd`, and decoded the recorded baseline (`/tmp/ram_before.log`) to check that it really
reaches the paths it claims to. I did not run the game or the suite.

1. **Unwired parameter: closed.** Every `Params` field starts at 0, and the `retuned` case (`diff_ram.gd:66-70`) writes every ram field, `collision_damage` and `jets_turn_factor`
   to a non-shipped value. The rarely binding ones do bind: `ram_max_time` caps five Open Space charges at 912 px (480 x 1.9), and in Assault the player comes as close as 55 px, below
   the 144 px at which `ram_lead_min` takes over.
2. **Crawl after the freeze: closed.** The "whole-tick length" row now crawls through the wind-up and measures from the freeze position.
3. **Death in mid-ram: closed.** The baseline kills the core in LINE_UP, WIND_UP, CHARGE and RECOVER in both harnesses, logs the instant after each kill, and records `heading()`, the frozen
   flag, the aim, `edge_limit()` and `_ram_ready_in`.
4. **The surviving line: closed.** Stated as adjustment 5 (with the warning for the Carrier's light) and asserted in the cancel row and after a full cycle.
5. **Before `bind()`: closed.** An empty cycle with a guarded `cancel()`, and its own unit row.
6. **Docs: closed.** All the missing files are in build step 5.

**The baseline, checked.** The two recordings are byte-identical, 52,852 lines each. Every 60 s critical run holds 2 to 8 charges. The EMP case reaches all four steps in both harnesses,
`engines_lost` goes WIND_UP to HOLD, `short_cap` gives 7 aborts, and the edge limit binds in several Assault charges. An empty comparison is therefore not possible.

**Nothing open.** One note for the implementer, no plan change needed: in the "whole-tick length" row keep the crawl speed and direction exact in binary (along an axis). Otherwise a limit that is an
exact multiple of the tick's travel can lose one tick to rounding and fail the `> limit - one tick` assert.
