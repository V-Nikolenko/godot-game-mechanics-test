# t20b — every retired row and what replaces it

Line numbers are those at the pre-t20b HEAD (`1fe870c`); `git show 1fe870c:<file>` shows the row.
"L*n*" = a `LayoutLint` rule, enforced by `test_layout_lint.gd`: its sweep over every `*_layout.tscn` (it must find `level_1_layout.tscn`)
plus one synthetic failing layout per rule.

## test_engagement_deadline.gd (47 rows, file deleted): epic plan §2.21.2 table
| Rows | Replaced by |
|---|---|
| `:117` drone exits, `:290` fighter entries, `:599` sniper/ram entries, `:1438` cloud_descent heavies clear the timeout | L8 (a) (exact route life + worst exit over the pan box + ordnance tail); tested empirically by `test_level1_layout_play.gd`'s parked-high / parked-low cloud_descent replays |
| boundaries `:144, :323, :353, :399, :653, :729, :853, :906, :1053, :1059, :1070, :1477, :1498` | L8's synthetic failing layouts in `test_layout_lint.gd` (over-long route, exit that fails only at the worst pan, INF tail, OWN structures) |
| bans `:421` gatling, `:754` bomber, `:793` corvette, `:805` support, `:884` mine layer, `:941` twin pair, `:959` tender, `:975` carrier, `:1138` hacker, `:1174` disruptor | L8 (a): a route ship may sit in an ENEMIES_CLEARED section only if it provably clears (deliberate, §2.21.2) |
| bans `:819` turret group, `:925` laser fence, `:1106` jammer | L8 (b): OWN in ENEMIES_CLEARED only for `cleared_own_allowlist` (fortress) |
| EMP `:1124, :1189, :1225, :1292, :1309` | L13 `no_emp_in_assault` + its four synthetic layouts |
| persistent ordnance `:1585, :1607, :1640` | L8's per-cue `ordnance_tail` (equal to scene numbers per t14 / t15 rows) and L8 (b) |
| fortress tail `:1620` | `test_layout_boss_tails.gd` (sweep + synthetic 1 s-short section) |
| AI-budget mechanics `:166, :441, :634, :674, :842, :897, :1013, :1459` | none: no level ship runs an AI budget (the end rule's own rows cover `projectile_world_rect()`) |

## The four pin files (97 rows, files deleted)
**Content pins → none (owner choice 5: no gate pins a level's waves, offsets or paths).**
fighter `:218, :230, :250, :497`; drone `:226, :236, :290, :319, :451`; specialist `:143, :152, :170, :180, :194, :654, :662, :677, :697, :848, :856, :870, :884, :1138, :1146, :1174, :1716, :1724, :1746`;
heavy `:227, :241, :255, :597, :613`.

**Density → L10 `density`** (ceilings in `level_1_budget.tres` = these files' frozen legacy peaks × the approved multipliers; L10's synthetic row proves it fails).
fighter `:415, :444, :566, :582`; drone `:340, :377, :407, :473`; specialist `:261, :281, :484, :506, :762, :956, :1848`; heavy `:300, :322, :335, :347`.

**No-rail rows → L7 `strict_only`** (a scene with a Brain must be ROUTE; OWN only for the allowlist) plus the 16× smoke row of `test_level1_layout_play.gd` (every `BaseEnemy` route-driven and AI-suspended).
fighter `:475, :521`; drone `:253, :272`; specialist `:354, :362, :714, :726, :898, :910, :1190, :1198, :1762, :1770`; heavy `:283, :288`.

**AI lifetimes / measured exits → none** (a route ship's life is exact; L8 / L10 use it).
specialist `:469, :742, :925, :931, :1215, :1263, :1787, :1824, :1833`; heavy `:315, :451`.

**Lit-laser / column clearance → L9 `laser_crossing` WARNING** (owner choice 10: level lasers hit only the player, gated by `test_level_clock.gd`'s hit-mask rows).
specialist `:1361, :1377, :1394, :1875`; heavy `:435, :442, :623, :643, :653`.

**Spill-over past the next ENEMIES_CLEARED section → no error-level replacement** (L8 checks an ENEMIES_CLEARED section's own copies; L12 only warns on a ship alive past its DURATION section). Said plainly in DECISIONS t20b.
specialist `:1475, :1502, :1518, :1550`; heavy `:390, :401, :687, :694`.

**Ordnance pools → L8 `ordnance_tail`** (`test_route_actions_heavy.gd` asserts `describe()`'s tail equals the scene's).
specialist `:1587`.

Count: 4 + 5 + 19 + 5 = 33 pins, 19 density, 16 no-rail, 11 lifetimes, 9 lasers, 8 spill-over, 1 pool = 97 rows, every `func test_` of the four files
(fighter 10, drone 11, specialist 54, heavy 22).
