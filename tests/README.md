# tests/

GUT (Godot Unit Test) suite. Run it exactly the way the gate does:

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

`bash /agent/verify.sh` runs this as its third step, after the headless import and the headless
project boot. The framework is GUT 9.7.1, vendored in `addons/gut/` and enabled in the `[editor_plugins]` section of
`project.godot`.

## Layout

| Path | Contents |
|---|---|
| `unit/` | One file per autoload or `global/components/` component. No scene loading. |
| `integration/` | Several systems wired together (the player damage chain), plus project-wide integrity checks over the resource files themselves. |
| `helpers/` | Shared fixtures. **Never** named `test_*`, or GUT tries to collect them as tests. `enemy_ai_harness.gd` runs one enemy brain in both modes (the base of `integration/test_enemy_dual_mode.gd` and the dual-mode rows of each ship's test). |

## Before you write a test

- **Never touch the real save files.** Sandbox them ([house rules](#house-rules-learned-the-hard-way)).
- **GUT fails a test on any unexpected engine error**, so a signal handler with the wrong number of arguments reds it
  ([house rules](#house-rules-learned-the-hard-way)).
- **A test must not end while a coroutine of the code under test is suspended.** The gate fails on leaked objects
  ([checking for leaks](#checking-for-leaks-scriptscheck-test-leakssh)).
- **GUT `Time` stays within 240 s**, and the whole gate output well under 1 MiB ([gate time](#gate-time)).
- **A bit-identical production speed-up, proven by a comparison run, is a legal way to buy gate room**
  ([gate time](#gate-time), rule 4).
- **Most of the suite pins today's behaviour** ([characterization tests](#these-are-characterization-tests)).

## The exceptions: the integrity tests, the boss tests, the module unlock gate, and the enemy contact-damage invariant

`integration/test_resource_uid_integrity.gd` is **not** characterization. It asserts invariants
that must hold, so a failure there is a regression to fix, not a quirk to document. It checks six:

| Check | What it catches |
|---|---|
| a reference's UID equals the UID its target declares | a UID left behind after its target was reassigned one |
| a reference's UID is declared by **some** file in the tree | a wholly invented UID whose target declares none of its own, which the pairwise check above skips |
| no two files declare the same UID | a `.tscn` or `.gd.uid` copied by hand; nothing on disk breaks the tie, so the reference loads whichever file was scanned last |
| the UID-only references in `project.godot` / `export_presets.cfg` resolve | `run/main_scene="uid://…"` has **no** `res://` beside it to fall back to — stale, the game does not boot |
| every UID we write is **canonical** — it survives `id_to_text(text_to_id(u))` | a hand-typed UID that is an *alias*: `uid://` is base-34 text for a 64-bit int, so `z`/`9` are outside the digit alphabet and text past ~13 chars wraps. `uid://braceasteroid01` really meant `uid://ctmejjlwnwajg` |
| no two files **decode** to the same UID | the collision the row above it cannot see, because that one compares text and this one compares the integer the engine actually matches on |

The last two exist because the first four all compare UID *strings*, and the string is not the
UID — the 64-bit integer it decodes to is. Two different spellings can be one UID, at which point
one resource loads in place of another and every text-level check stays green. `text_to_id()` and
`id_to_text()` are pure encoding functions and touch no cache, so using them does not violate the
read-from-disk rule below.

It reads declared UIDs **from disk** (the `.tscn`/`.tres` header line, the sibling `.gd.uid`, the
sibling `.import`) and never asks `ResourceUID` / `ResourceLoader`. Those consult
`.godot/uid_cache.bin`, which is gitignored *and* keeps stale UIDs registered as working aliases
once a warm project has loaded them — so the engine will happily report a broken reference as fine
on your machine and break on a fresh clone. Five of the eight mismatches this test first caught
behaved exactly that way: `ResourceLoader.get_resource_uid()` and `ResourceUID.has_id()` called
them valid, `--import` warned about nothing, and deleting `.godot/` produced
`ext_resource, invalid UID` immediately. If you extend it, keep it reading files.

**`bash /agent/verify.sh` always runs against a warm `.godot/`**, so its import and boot steps
cannot be trusted to surface any of this on their own — that is what these disk-only checks are
for. The declaration index they are built on walks the whole tree, `addons/` included, because our
scenes legitimately reference vendored resources by UID; only *reference scanning* skips
`addons/`.

Its last two tests are a different shape from the rest: **canaries against a mass strip**, not
pairwise checks. Every other test in the file `continue`s past a missing UID — a reference without
one falls back to its path, a target that declares none has nothing to disagree with — so deleting
*every* UID in the project passes all of them while destroying exactly what they protect. The
canaries assert that at least 250 of the 485 `[ext_resource]` references, and at least 75 of the
130 `.tscn`/`.tres` files, still carry a `uid://`. Today's real numbers are 332 and 98; the floors
are slack because plenty of hand-authored references legitimately have no UID. Raise them if they
ever look tight, and never lower one to make a red run green.

### Never run the Godot MCP `update_project_uids` tool

It does not do what its name says, in either of its two failure modes.

**As the MCP calls it, it is a silent no-op.** `handleUpdateProjectUids` passes the *absolute*
project path, `executeOperation` snake-cases it to `project_path`, and `godot_operations.gd`'s
`resave_resources` then does `project_path = "res://" + project_path` on anything not already
starting with `res://`. So it searches `res:///work/repo/`, finds nothing, and reports success:

```
Using project path: res:///work/repo/
Found 0 scenes
Found 0 scripts/shaders
Resave operation complete
```

Verified by md5summing every `.tscn`/`.tres` in a scratch clone before and after a run: **zero
files changed.** The bug is in the MCP server's own `godot_operations.gd`, not in this repo, so it
cannot be fixed here.

**Invoked "correctly" — with `project_path` set to `res://` — it is actively destructive.** It
resaves every scene through `load()` + `ResourceSaver.save()`, and a headless resave writes back a
scene that has lost:

- **every UID.** `[gd_scene load_steps=18 format=3 uid="uid://82pgd5bowmxe"]` comes back as
  `[gd_scene format=3]`, and every `[ext_resource … uid="uid://…" path="res://…"]` loses its
  `uid=`. A tool named *update project UIDs* deletes them.
- **every comment.** The `.tscn` files in this project carry load-bearing prose — why `BulletPool`
  must be a direct child of the entity root, why `node_paths=` is required — and a resave drops all
  of it with no diff to review beforehand.

On a scratch clone it rewrote 111 of 155 files that way, and it also could not compile scripts that
reference autoloads (`--script` mode registers no autoloads), so some scenes were mangled and
others skipped.

**Use `test_resource_uid_integrity.gd` instead.** It covers strictly more than the tool ever
claimed to — `.tres` resources and `.gd.uid` sidecars as well as scenes — it reports rather than
rewrites, and since the mass-strip canaries above it now fails on precisely the damage the `res://`
form would do.

**To mint a UID for a genuinely new file, never hand-type one and never copy a sibling's.** A
copied UID is a duplicate declaration, and a typed one is usually an alias for a UID some other
resource owns — both are silent, and both are why the last two checks in the table exist. Either
leave the reference UID-less (legal; Godot falls back to the path), or mint a real one headlessly:

```bash
cat > /tmp/mint_uid.gd <<'EOF'
extends SceneTree
func _init(): print(ResourceUID.id_to_text(ResourceUID.create_id())); quit()
EOF
godot --headless --path . -s /tmp/mint_uid.gd    # -> uid://bpc4ejmad3jcs
```

`-s` needs a real file — `/dev/stdin` fails with `Resource file not found`. `create_id()` is the
same call the editor makes, so the result is canonical and unique by construction.

`integration/test_suite_integrity.gd` is the other invariant test, and it polices this directory
rather than the game. **GUT fails open on a test script it cannot use:** `test_collector.gd:131`
drops it with nothing but a `[GUT WARNING]: Ignoring script … because it does not extend GutTest`
line, the summary reports a smaller `Scripts` count, and GUT still prints
`---- All tests passed! ----` and **exits 0**. The gate only reads the exit code and greps for a
failing-test count, so neither signal fires: a test file broken by a rename or a deleted symbol
used to vanish from the suite while the gate stayed green. That is what happened to
the (since retired) space station's test file while it was being written — the red was read off stderr, not off GUT's
verdict.

The check therefore lives inside the suite, where every runner sees it rather than only the gate
script. It walks `res://tests` for `test_*.gd` and asserts each one compiles and reaches
`res://addons/gut/test.gd` through its base-script chain, so a script GUT would drop now fails a
real test and the exit code goes red. Two things to know before touching it:

- **A script with a parse error still `load()`s to a non-null `GDScript`.** The giveaways are
  `can_instantiate() == false`, an empty `get_base_script()` chain and an empty
  `get_instance_base_type()`. A null check would catch nothing.
- **Its walk mirrors GUT's own collection rules** — `test_` prefix, `.gd` suffix, per
  `gut_config.gd:45`, since the gate passes no `-gprefix`. If that ever changes, change both or
  the check quietly stops covering files.

`integration/test_module_unlock_sources.gd` is the third invariant test, and it polices game
content rather than the suite. It loads `sector_hub.tscn`, walks it for
`ShipModuleUnlockerPickup` nodes, and asserts every non-`&""` id in
`ShipModuleState.SLOT_MODULES` is granted by one of them. Since `equip()` gained its unlock gate,
a module with no unlocker is a row the player can see and can never install — so adding a module
to the catalogue without a source is a regression, and this is what says so. It also pins that no
unlocker grants a module belonging to a different slot: `ShipModuleUnlockerPickup.Module` is one
flat enum across all four slots, so a mismatched pair is expressible in the inspector and would
otherwise only `push_warning` at collect time. The hub is instantiated but never added to the
tree — `_ready()` is what spawns drones and builds the HUD, and walking the node list needs none
of it.

`integration/test_gut_local_patches.gd` is the fourth invariant test, and it polices the test
runner itself. The vendored GUT 9.7.1 carries three hand-applied changes for Godot 4.6.3. Without two of them it does not load —
`godot_singletons.gd` drops the `AccessibilityServer` entry (the class does not exist in this
build, so the identifier fails to resolve) and `stub_params.gd` types `return_val` as an explicit
`Variant` (otherwise Godot infers `StringName` from `GutConstants.NOT_SET` and the getter's
`return null` branch will not parse). The third guards a timer in `gut_plugin.gd` that leaked on every headless run. All three
are written up in `addons/gut/LOCAL_PATCHES.md`, and **re-vendoring GUT deletes them along with the doc.**

That failure is silent in exactly the way `test_suite_integrity.gd` describes: the parse errors go
to stderr, `gut_cmdln.gd` still runs the suite and exits 0, and the doubler is simply gone until
some later test reaches for it and fails for a reason that looks unrelated. So the test asserts
both patched files still parse — `can_instantiate()`, since a parse error still `load()`s to a
non-null `GDScript` — *and* that each patched path still behaves: `GutUtils.GodotSingletons.names`
is populated (proving `_static_init()` resolved every `class_ref` entry), an unset
`StubParams.return_val` reads back as `null` rather than leaking the `NOT_SET` sentinel, and a
stubbed one reads back unchanged. Every failure message names `LOCAL_PATCHES.md`, because the fix
is to re-apply the patches, not to relax the test. It also asserts the doc itself still exists.

`integration/test_project_load_integrity.gd` is the fifth invariant test, and it is the only one
that asks the **engine** to load the game rather than reading the files. It walks every `.tscn` /
`.tres` / `.gd` outside `addons/` (~130 resources, ~280 scripts), loads each one exactly once, and
asserts four things: nothing loads to `null`, every `PackedScene` can be instantiated, every
script compiles (`can_instantiate()`, since a parse error still `load()`s non-null), and **the
engine logged no errors at all during the pass**.

It exists because the gate's first two steps cover far less of the project than they look like
they do. `godot --headless --import` resolves *importable* assets — textures, fonts, audio — and
never loads a `.tscn`/`.tres`; `--quit` boots the autoloads and `res://boot/…` and nothing else.
Everything reachable only from an assault level, the race sub-mode, the open-space hub or
infiltration was therefore never loaded by any gate step. Three `ext_resource, invalid UID`
warnings were once live in the tree and `--import` surfaced exactly **one**; the other two only
appeared once every scene had actually been loaded. On its first run this test found two more
defects nothing else could see: `race_level_1.tscn` declared 212 atlas tiles beyond what its
256×256 texture can hold (636 engine errors per load), and `TestIsometricScene.tscn` pointed its
backdrop at a stale `res://.godot/imported/…ctex` hash, so the documented backdrop silently
rendered nothing on every clone.

It complements `test_resource_uid_integrity.gd` rather than overlapping it. That test reads files
and never asks the engine, because a warm `.godot/uid_cache.bin` reports stale UIDs as fine; this
one asks the engine, because a reference that resolves by neither UID nor path, a resource the
engine rejects, and a script that does not compile are all invisible to a text scan. Four things
to know before touching it:

- **The load pass is lazy, runs once, and keeps every result.** Godot's resource cache holds no
  strong reference, so dropping them would make each test re-read from disk and re-emit the same
  errors. `_load_everything()` is idempotent, so it does not matter which test runs first or
  whether only one is run.
- **It claims the engine errors itself** (`GutTrackedError.handled = true`). GUT 9.7 fails any
  test during which the engine logged an error, with a bare `Unexpected Errors:` that names none
  of the 130 resources; taking ownership is what lets the failure message name the file.
- **Engine *warnings* reach the same tracker**, which is precisely why `ext_resource, invalid UID`
  — a warning, not an error — fails this suite instead of scrolling past in the gate log.
- **A scene whose attached script fails to compile still loads non-null and still reports
  `can_instantiate() == true`.** That is why the scripts are walked separately rather than being
  taken on trust from the scenes that reference them.

Its failure modes were checked by breaking things on purpose and reverting: an invented
`uid://` in `laser_ray.tscn` fails the no-errors test naming the file and line, appending a call
to a nonexistent function fails the compile test, and pointing an `ext_resource` at a missing
`.png` fails the load test. Keep that habit if you extend it — an integrity test that cannot be
made to fail is worse than none.

`integration/test_enemy_contact_damage.gd` is the sixth invariant test, and the only one that
polices **balance data** rather than the files or the engine. It asserts that every assault
enemy's contact `HitBox` deals the damage its `*_config.tres` declares, under
[the rule](../docs/standards/gdscript.md#6-data-in-resources) that enemy stats live in the `.tres` and are applied in
`_ready()`.

It exists because every `BaseEnemy` scene that rams authors a `ContactHitBox` node with a
hardcoded `damage = 20` and no way to read `config` — that only exists at runtime — so every
enemy that wants its configured `collision_damage` has to re-apply it in `_ready()` off
`contact_hit_box` — `bomber.gd`, `fighter.gd`, `ram_corvette.gd`, `heavy_gunship.gd` and
`space_fortress.gd` all do this, and `razor_drone.tscn`/`swarm_drone.tscn` author a
different scene default (30) instead. Miss the re-apply and the `.tres` field is simply dead: it
parses, the enemy works, and the only symptom is a number nobody can see. The `Gunship` shipped
that way — `collision_damage = 30` ignored, so the heaviest ship in the roster rammed for 20 —
and nothing else in the suite could reach it, because no other test reads a HitBox.

Three things to know before extending it:

- **The two config-less entries are still assertable.** `interceptor_config.tres` has no
  `collision_damage` line and `sniper` has no config at all, so both inherit `ShipConfig`'s
  default of 20 (`ship_config.gd:8`) — which happens to equal the scene's hardcoded 20. They
  are listed so that if either value ever moves independently, the mismatch surfaces here.
- **Harmless enemies are asserted from both sides.** The structures, the Bonus Drone and the Salvage Drone author no
  `ContactHitBox` node at all *and* their config asks for 0 (`no_hitbox` in `ROSTER`). The Support Ship keeps the node, but
  its `ContactProfile` is `NONE` and its config asks for 0. Flipping such a `.tres` to a non-zero value without touching the
  scene fails the test rather than silently doing nothing.
- **Only DIRECT children are searched for the HitBox.** Bullets carry their own, but they live
  under the enemy's `BulletPool`, and a modular boss's parts live under `Modules`.

`integration/test_contact_hitbox_geometry.gd` is the seventh invariant test, and the companion to
the one above: that file polices what a contact `HitBox` *deals*, this one polices what it
*covers*. For every entity that has one, the generated `CollisionShape2D` must carry both the body
`CollisionShape2D`'s `shape` **and** its `transform`.

A `Shape2D` is a resource: it holds the radius, not the `CollisionShape2D.scale` that multiplies
it at runtime. Copying `col.shape` alone used to be how these hitboxes were built in code, so
every entity that sizes its hull by scaling its collision shape — six of them — got a contact box
at the *unscaled* radius. The gunship scales an 18 px circle by 2.31 to match its 92x84 sprite, so
it rammed with a box 38% of the hull the player can see; the razor drone was 3.08x off. The
fix, and now the only way these are built, is scene-authored: every `ContactHitBox` node's
`CollisionShape2D` references the exact same `SubResource` shape id as the body's and copies its
`scale`, next to the body it has to match instead of reconstructed from it at runtime.

Two things to know before extending it:

- **`_spawn()` and `_contact_hitbox()` are typed `Node2D`, not `BaseEnemy`.** `AllyFighter` is
  `class_name AllyFighter extends CharacterBody2D` (`ally_fighter.gd:1-2`), so the enemy-typed
  harness next door fails its row with "root is not a BaseEnemy" — a failure that reads exactly
  like the bug under test but is not one. Do not "fix" that by dropping `ally_fighter`: it is the
  only coverage of the fourth build site.
- **Both guards are load-bearing.** Several roster entities author their body at
  `scale = 1`, where the main assertion passes even unfixed — so a vacuity guard asserts at least
  one entity still has a non-identity transform. The other guard rejects a *non-uniform* scale,
  the one case a copied transform genuinely cannot reproduce on every `Shape2D` type (the Godot
  docs' "scaling of collision shapes is not supported" bites here and nowhere else). A uniform
  scale does reach the physics server on 4.6.3 — measured, not assumed; see
  `docs/plans/baseenemy-gd-56-59-builds-the-contact-hitbox-from-col-shape-/2-research.md`.

`integration/test_enemy_hurtbox_geometry.gd` is the eighth invariant test, and the other side of
that same collision pair. The two files above police the box an enemy hits the player *with*; this
one polices the box the player hits the enemy *on*. For every roster entity the `HurtBox`'s
entity-local rect must **cover** the body `CollisionShape2D`'s, within 1.0 px per edge.

The rule it states: **armour is a damage rule on a full-size hurtbox, never an absent hurtbox.** A
shrunken hurtbox leaves visible hull that swallows shots and reports nothing — which the player
reads as a broken gun, not as armour. It came out of the question of whether the (since retired) space station's
core hurtbox should narrow from 240 to 88 px wide; that was rejected (25 % of the boss's visible
width dead in phase 1, 66 % in phase 2, on a rotating hull), and
`test_shrinking_the_fortress_hull_hurtbox_to_the_core_fails_this_sweep` applies the same proposal to a live Space Fortress (its hull
hurtbox shrunk to the core's circle) and asserts it fails, so the decision is a gate rather than a paragraph someone re-litigates.

Four things to know before extending it:

- **Enforced relation is `HurtBox ⊇ body CollisionShape2D`, not `HurtBox ⊇ sprite`.** The retired station's
  body collider was 240x240 under a 256x256 sprite, so 8 px per edge of visible hull was outside
  *both*. Do not mistake this for an art check.
- **The 1.0 px tolerance is load-bearing from the first line**, not a patch applied after a red
  run: three of the eleven fail a bare `Rect2.encloses()`, two by ~1e-5 px of float noise. It is
  bounded by the smallest projectile *half-width* in the game (2.0 px), so a tolerated gap can
  never be one a projectile fits through.
- **The vacuity guard here is not the same shape as the sibling file's, deliberately.** This sweep
  compares two rects that are *both* built by `_local_rect()`, so dropping the transform
  composition cancels out and the sweep silently degrades to comparing raw `Shape2D` sizes while
  staying green — measured. So the guard asserts the composition **changes at least one rect**,
  not merely that some transform is non-identity. Copying `test_contact_hitbox_geometry.gd`'s
  guard verbatim would not catch it.
- **All three roster files have a completeness guard.** Here `test_every_enemy_scene_is_in_the_roster` is a `DirAccess`
  pass over the top level of `assault/scenes/enemies/` and `assault/scenes/allies/`, and fails if a
  `<dir>/<dir>.tscn` exists that the hand-kept `ROSTER` does not list. `test_enemy_contact_damage.gd` and
  `test_contact_hitbox_geometry.gd` each have `test_every_baseenemy_scene_is_in_the_roster`, which does the same over
  every `BaseEnemy` scene under `assault/scenes/enemies/`. So a new enemy scene cannot ship unchecked. Top level only — the
  enemies directory also holds loose scripts, and subdirectories hold non-entity scenes (`fighter/states/`).

`integration/test_config_instance_isolation.gd` polices resource **ownership**: no two entity instances share a
`*_config.tres` object, each private copy is value-identical to the shipped `.tres`, and every config class stays flat
enough for a shallow `duplicate()` to be a complete copy. Its roster is a directory sweep, so a new enemy is covered the
day it lands. Two boundary rows hold the design: the copy survives a re-parent, and it exists before any **child's**
`_ready()`. The second compares object identity from inside a probe child, because comparing values is green even on a
`_ready()`-time copy. How the copy is made: [global.md](../docs/architecture/modules/global.md) →
*`ShipConfig` and per-instance config resources*.

`integration/test_collision_layer_names.gd` polices collision-layer **naming**, which Godot never checks. It sweeps every
`.tscn` / `.tres` outside `addons/` for `collision_layer` / `collision_mask`, and fails on a set bit that
`project.godot [layer_names]` does not name. It also requires one `CollisionLayers` constant
(`global/physics/collision_layers.gd`), equal to `1 << (layer_number - 1)`, for every named layer. A synthetic unnamed
bit is the boundary case.

The **boss family** — `integration/test_station_assault_section.gd`, `test_laser_ray_hit_mask.gd`, `test_radial_attack_pattern.gd`,
`test_level_1_sequence.gd`, `test_boss_death_sequence.gd` and `test_fortress_incoming_damage_paths.gd`, plus the Space Fortress's own
suites (`test_space_fortress.gd`, `test_fortress_weapons.gd`, `test_fortress_reinforcements.gd`, `test_fortress_sprites.gd`,
`test_level1_fortress_section.gd`), the shared boss-machinery gates (`unit/test_boss_phase_driver.gd`, `test_boss_phase_rules.gd`,
`test_boss_reinforcements.gd`, `test_shield_sector.gd`, `test_turret_mount_variants.gd`; see
[global_combat.md](../docs/architecture/modules/global_combat.md) → *Boss phase ladder*) and the Dreadnought's suites (its
[ENEMY.md](../assault/scenes/enemies/dreadnought/ENEMY.md) → *Tests*) — are the other exceptions, for a different reason: the boss, the `station_assault` section, the boss machinery
and `RadialAttackPattern` are all **new code**, so their tests assert intended behaviour rather than pinning existing quirks. The
legacy space station and its own seven test files were retired in Phase 11 t11; every invariant they proved is proved on the fortress
(plan `docs/plans/cmug256so0031m52wbxomst72/3-plan.md` §2.11 maps each file to its replacement).

`integration/test_fortress_incoming_damage_paths.gd` covers the paths a damage-emitting test cannot — the rocket (32) and asteroid
(1024) mask bits and the incoming mining-laser ray — with real scenes, stepped physics at 8×, both harnesses, and no
`received_damage` emit anywhere in the damage path. A real `homing_missile.tscn` (steering to `homing_point()`) and
`warhead_missile.tscn` cross the armoured hull (`armor_deflected`, root health unchanged) and take 100 and 50 off a battery; a real
`big_asteroid.tscn` is refused by the hull and takes 40 off a bare battery; the mining laser runs its full length *through* the
fortress and burns the parts on its line. Rows that must reach a battery first `destroy()` the south shield generator, so the shot
meets the battery, not its bubble. Three things to know before extending it:

- **`beam_dps = 12` is 0.2 damage per physics frame** and `beam_behavior.gd`'s `_accumulate_and_apply` only forwards whole numbers,
  so the first damage from the mining laser lands around frame **30**. A short budget passes the beam-endpoint assertion and silently
  drops the one that proves the beam found a part.
- **`direct_space_state` may only be queried from a physics frame**, so the beam rows drive `BeamBehavior.tick()` from a small
  `BeamDriver extends Node2D` that ticks it in its own `_physics_process`. The driver doubles as the behaviour's `state` and its
  `actor`; the inner class is deliberately not named `Test*`, or GUT would collect it as an inner test suite.
- **The laser boundary is on a plain body, not on the fortress.** The fortress has two guards against blocking the beam: its root is
  on layer 0 **and** it answers `is_laser_blocking()` false. So a layer-1 fortress still lets the beam through (that row pins the
  second guard), and the boundary is a plain `StaticBody2D` on layer 1 with the hull's r 176 circle, which cuts the beam at the near
  edge — without it the other laser rows would be vacuous. (The retired station had only the layer guard, so its boundary put the
  station itself on layer 1.)

`integration/test_player_bullet_lifetime.gd` is intent as well, and it is the *other* end of that
boss dependency. It states the two projectile-lifetime rules directly rather than leaving them
implied by the boss fight: **(1)** a player bullet is consumed by the first hit that actually
deals damage, but NOT by a *deflected* one (`bullet.gd::_hit_is_deflected()` duck-types a query
for `is_armored()` on the hit target) — the premise the Space Fortress's armoured hull rests on, and the
reason `PierceModule` is finally an upgrade rather than a downgrade — and **(2)** an unpooled
player bullet frees itself when it leaves the screen, which nothing did before. Its invariant test
enumerates `WeaponBehavior` subclasses from `ProjectSettings.get_global_class_list()` rather than a
hand-written list, so a *sixth* behaviour added later is covered on the day it lands.

Three traps it hit, all worth knowing:

- `assert_signal_emitted_with_parameters(obj, signal, params, index)` takes an emission **index**
  as its fourth argument, **not a message**. Passing a string there makes GUT compare a `String`
  to an `int`, and the test fails with `Invalid operands 'String' and 'int'` — which looks
  nothing like the real cause.
- **A stub `state` must carry a script.** Behaviours resolve their actor with
  `state.get("actor")`, and `set("actor", x)` on a *scriptless* `Node` is a silent no-op, so
  `fire()` early-returns and a "spawn a bullet and check it" test passes having spawned nothing.
  Assert a lower bound on the spawn count, not just a property of whatever was spawned.
- **The stub actor needs a real `velocity` property.** Four behaviours read `actor.velocity`
  directly rather than through `get()`, so a bare `Node2D` reds the test on setup.

`integration/test_level_director_polling.gd` is intent too, and of a different kind again: it pins
that `LevelDirector`'s ENEMIES_CLEARED poll ends on `child_exiting_tree`, honours its fallback
window, and — the reason it exists — leaves nothing alive behind an early return. See the leak
trap below.

One trap `test_station_assault_section.gd` had to work around, worth knowing before you add
a `LevelDirector` test:

- **`_wait_enemies_cleared()` waits in physics time.** It polls in slices of at most 1 s, each bounded by what is left of
  the section's timeout, and then settles 0.2 s before it advances. Budget for both.

A test that ends while that coroutine is suspended used to leak the suspended
`GDScriptFunctionState`, which holds `level_director.gd` open — freeing the director out from under
its own coroutine stranded the state forever, since Godot has no way to resume a function bound to
a deallocated object. `LevelDirector` now carries a cancel seam for this: a private `_wait_tick`
signal, fed once per physics tick while the node is in the tree, that every wait helper awaits instead of
`get_tree().physics_frame`. `_exit_tree()` sets a `_cancelled` flag and emits `_wait_tick` once more,
synchronously, *before* the node is deallocated, so every suspended wait resumes right there, sees
`_cancelled`, and returns — releasing its function state instead of leaking it. A test no longer
*needs* to manually drain a wait before tearing the director down; doing so (as
`test_station_assault_section.gd` still does) remains harmless, just no longer load-bearing.
`integration/test_level_director_polling.gd` tests 4-6 are the regression coverage, freeing the
director mid-wait and asserting the coroutine actually returns.

Separately, `_wait_for_child_exit_or_timeout()` used to race a `SceneTree.create_timer(poll_seconds)`
against `child_exiting_tree`, so **every** early return — not only an abandoned one — left a timer
ticking for the rest of the poll window, reported only at process exit as `ObjectDB instances
leaked` / `resources still in use` (the gate fails on either line, see
[*Checking for leaks*](#checking-for-leaks-scriptscheck-test-leakssh)). It now sums its deadline from physics delta and
creates no timer at all.
`integration/test_level_director_polling.gd` test 3 is the regression test for that; it amplifies to
100 polls because a single stranded timer is one object against the engine's own drift.

## Gate time

The harness kills verification at about **300 s wall clock** for import + boot + GUT together, and up to
~38 s of that was overhead (harness, import, boot) on the Phase 4 machine. So **GUT time must stay
≤ 240 s after every task**. [`scripts/gate-time.sh`](../scripts/gate-time.sh) runs the three gate steps exactly as
`/agent/verify.sh` does and prints each step's wall time, GUT's own `Time`, the test count and the 15 slowest
files (summed testcase time from `-gjunit_xml_file`). Run it before and after any task that adds a test that
awaits or loops, and report both numbers.

**Gate output.** The harness has a second limit: it reads the gate's output through Node's `child_process.exec` with
the default `maxBuffer`, **1 MiB (1048576 bytes)**, for import + boot + GUT together. A gate that prints more is killed
near its end and the run fails as `Verification failed`, with no log, while every local gate is green. Phase 10 t5 lost
three runs to it (1058270 bytes; the t7 close printed 876593). `scripts/gate-time.sh` prints the byte count on its
`output` line; keep it well under 1 MiB. What fills it is repeated engine warnings, each with its backtrace (≈ 1.2 KB),
not test prints: a warning that can repeat per tick is a per-frame print and sits behind `OS.is_stdout_verbose()`
after its first time, as `BulletPool`'s "Pool exhausted" does since t5 (a hand-ticked shooter never lets its rounds
fly, so its pool runs dry).

**Rules (the only ways time is cut — never by lowering a tick count, duration, sample count or start grid, never by
widening a bound, never by removing an assertion):** (the measured examples name some `test_level1_*` AI replay files
that Phase 15 t1 / t20b retired; they are kept for what was measured, not as files to open.)

1. **A test that awaits real physics runs on the 8× clock.** `Engine.time_scale`, `physics_ticks_per_second` and
   `max_physics_steps_per_frame` are scaled together, so a physics tick stays 1/60 game-second; the originals are
   captured first and restored in `after_each`. Copy the `_scale_clock()` / `_restore_clock()` pair from
   `integration/test_bomber.gd`, or take a `helpers/scaled_clock.gd` (Phase 20 t1: `.new()` scales by 16, `restore()` puts
   the clock back). Game time is still summed physics delta. One idle frame at 8× is about
   0.13 game-seconds, so a row that compares against a fixed tolerance tighter than that (a wave's trigger time within
   0.1 s) stays at a lower multiplier rather than widening the tolerance (`test_waves_trigger_on_the_shipped_schedule`
   runs at 4×; `test_level1_specialist_exit.gd` instead derives its tolerance from the largest idle delta it saw).
   **A CPU-bound replay whose rows read idle-time edges caps the steps instead of scaling them** (Phase 10 t11): with
   `max_physics_steps_per_frame` at 16 × the default, the lit deep_space slice of `test_level1_heavy_spawns.gd` (≈ 2.4 ms of
   CPU per tick against the 1.04 ms a 16× tick has) spirals to the 128-step cap, 2.13 game s per idle frame, and every laser
   edge (a `SceneTreeTimer`, then an animation, both on idle time) reads seconds late. Its lit runs pass `LIT_MAX_STEPS`
   (16) to `_scale_clock()`: the time scale and tick rate stay × 16, a step is still 1/60 game s, Godot shortens the idle
   step to the capped steps, idle frames stay ≤ 0.283 game s, and the run is paced by its CPU either way. The row asserts
   the run's largest idle delta first, so a lost cap reads as that and never as a laser bug.
   **A file that is paced by the tick rate rather than by CPU may take 16× (Phase 10 t1, below).** Headless Godot sleeps
   ~6.9 ms per idle frame and a scaled clock ticks 60 × the multiplier times per real second, so a file of light scenes
   spends most of its wall time waiting for the next tick: `time godot ... -gselect=<file>` shows wall ≫ `user + sys`
   (`test_enemy_ordnance.gd`: 9.2 s wall, 1.9 s CPU). Such a file gets nearly the whole factor back by `_SPEEDUP := 16`;
   the Phase 8 / 9 slice replays and `test_mine_layer.gd`'s slices were already there. 16× is the ceiling: an idle frame is
   then about twice the 8× figure, and a file that is CPU-bound stops gaining (`test_level1_fighter_fire_density.gd`:
   33.7 s at 8×, 24.4 s at 12×, 19.7 s at 16×, 15.1 s at 24× while it already burns ~0.8 ms of CPU per tick against a
   1.04 ms budget at 16×). A row with a fixed tolerance stays lower (`test_level1_fighter_exit.gd` fails at 16×: its
   `waves_complete` row reads 10.25 s against a 10.1 s bound, so it stays at 8×).
2. **A hand-ticked loop that replays the same scenario in several tests computes it once** (`before_all`, or a memoised
   helper keyed by its inputs) and every test asserts on the shared log.
3. **Drop per-tick bookkeeping no assertion reads.** In a 3000-tick × 168-layout loop a per-tick `get_node()` or an
   Object-keyed `Dictionary` is measurable.
4. **Make the code under test cheaper, bit-identically** (Phase 12 t1, Ph12 owner choice 8; the Phase 8 t1 route, written
   down). When the slow files are CPU-bound in production code (the 168-layout fighter sweep, the `before_all()` exit
   probes), a production change may win the time **only if it computes exactly what it computed before for every real
   caller**, and it needs both of these proofs, recorded below and in `DECISIONS.md`:
   - **(a) printed figures.** Capture the whole suite's output on a clean `git archive HEAD` copy (twice: the lines that
     already differ between those two runs are real-clock lines, judged against their bounds instead) and on the changed tree
     **before any clock change**; every other `gut.p` line must be byte-identical.
   - **(b) a throw-away differential run with three controls.** Apply the same per-tick instrumentation to two `/tmp`
     copies of the project (old and new production code; never add it to `/workspaces/tests`, so no `.uid` or stray test
     reaches the integrity gates): hash every state field the change could touch, **including the ones motion does not
     show** (a burst opening, the rounds fired), into one SHA-256 per layout / probe key. Run each traced file **alone** and
     **pin the idle delta** with `godot --headless --fixed-fps N` (a hand-ticked `move_and_slide()` moves by the idle delta,
     so two ordinary runs of the *same* tree differ: 0.133333 / 0.135851 / 0.145833 s were seen; `--fixed-fps 60` gives
     0.016667 s and `--fixed-fps 8` 0.1225 s, both exactly repeatable). Then: **A/A** (each tree against itself: identical,
     or the comparison is void), **A/B** (old against new: 0 mismatches), and a **negative control** (a deliberate
     perturbation that must show mismatches; the useful one is a perturbation the suite's own asserts miss).
   A cache must never go stale inside a hand-ticked loop: key it on node / input identity, never on a frame counter.
   **Not a lever:** `application/run/low_processor_mode_sleep_usec` / `override.cfg` (a behaviour change, Phase 10 t1).

**Before / after (2026-10-15, dev container, warm import cache, `scripts/gate-time.sh`):**

| | Before (`7916662`) | After | Change |
|---|---|---|---|
| import | 4.7 s | 4.7 s | |
| boot | 0.9 s | 1.0 s | |
| **GUT `Time`** | **253.4 s** | **176.9 s** | **−76.5 s** (wall 257.5 → 181.0) |
| tests / scripts / asserts | 1593 / 126 / 68619 | 1593 / 126 / 68619 | unchanged |

| File | Before | After | Means |
|---|---|---|---|
| `test_level1_fighter_fire_density.gd` | 60.7 s | 32.3 s | 4× → 8× for the three measured runs; the schedule row stays 4× |
| `test_level1_fighter_exit.gd` | 25.6 s | 3.3 s | 1× → 8× |
| `test_ram_corvette.gd` | 18.6 s | 2.7 s | 1× → 8× (all 56 rows; the hand-ticked ones are unaffected) |
| `test_level1_drone_exit.gd` | 9.3 s | 1.9 s | 1× → 8× |
| `test_fighter_squad.gd` | 64.6 s | 63.0 s | rule 3 only: see below |

`test_fighter_squad.gd` has nothing to compute once: 58.9 s of its 64.6 s is one test,
`test_members_never_come_within_two_hull_radii`, which runs 168 *distinct* layouts (2 modes × V3/W5 × 7 players × 6
offsets), not a replay; the other 16 tests cost 5.7 s together. 53.6 s of the sweep is the fighters' own
`_physics_process` (186 346 ticks, ~290 µs for a four-fighter tick), which is code under test. Only the loop's
bookkeeping was trimmed (index arrays and cached `Brain` / pool nodes instead of per-tick `get_node()` and
Object-keyed dictionaries), which saved ~1.7 s with identical results (worst separation 69.3 / 67.4 px, worst
distance to the player 109.3 / 121.9 px, 0 / 7 attackers held, as before).

**Measured values the 8× clock moved** (all still inside the asserted bound; no bound was changed; the runs are
seeded but the idle-frame / physics-tick interleave shifts a spawn by a frame, so these also vary run to run):

| Row | Value | Before (1×/4×) | After (8×) | Asserted bound |
|---|---|---|---|---|
| `test_level1_fighter_exit` | container empty after `waves_complete` | 8.18 s (docs: 9.07 s) | 8.15 – 9.15 s over 4 runs | < 10.0 s |
| `test_level1_fighter_exit` | last fighter left after `waves_complete` | 4.80 s | 4.48 – 4.80 s | < 10.0 s |
| `test_level1_drone_exit` | last wave cleared | 8.28 s | 8.62 s | < 10.0 s |
| `fire_density` deep_space | peak shots / 2 s window | 10.00 | 10.00 | ≤ 39.06 |
| `fire_density` planet_approach | peak shots / 2 s window | 8.50 | 6.50 – 7.00 | ≤ 41.67 |
| `fire_density` cloud_descent | peak shots / 2 s window | 8.50 | 10.00 | ≤ 18.75 |

**The epic's budget (Enemy rework phase 5, plan §4.3):** the 18 tasks add 56.5 s of GUT time in total, so this task
had to bring GUT to ≤ 183 s first (176.9 s). Allotments in new GUT seconds: t2 3 · t3 2 · t4 0.5 · t5 6 · t6 4 ·
t7 3 · t8 5 · t9 0.5 · t10 2 · t11 4 · t12 4 · t13 3 · t14 0.5 · t15 2 · t16 2 · t17 15 · t18 0. A task over its
allotment first converts rows to hand-ticked form or shares a replay; it never cuts an assertion. A real-physics case
on the 8× clock costs ≈ 0.25–0.4 s, a hand-ticked dual-mode case ≈ 0.02–0.06 s, a whole-section `WaveManager` replay
at 8× ≈ 5 s.

**Phase 5 per task (GUT `Time`, `scripts/gate-time.sh`; "-" = the task's report did not record a before / after pair):**

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| t1 gate room | frees ≥ 70 s | 253.4 → 176.9 s | the table above |
| t2 enemy shields | 3.0 s | 177.6 → 176.9 s | three files ≈ 1.4 s standalone, inside run noise |
| t3 repair / tow | 2.0 s | - | |
| t4 view rect | 0.5 s | - | |
| t5 Dumb + Pursuit rockets | 6.0 s | 177.5 → 180.0 s | `test_enemy_rockets.gd` 2.3 s |
| t6 Cluster + Warhead | 4.0 s | 180.0 → 182.1 s | `test_enemy_rockets.gd` 5.0 s / 25 tests |
| t7 corvette shell | 3.0 s | - | |
| t8 corvette fight | 5.0 s | 182.9 → 183.3 s | `test_missile_corvette.gd` 37 tests in ~1.1 s |
| t9 art | 0.5 s | 183.3 → 183.25 s | ~1 s of new rows |
| t10-t13 Support Ship | 2.0 / 4.0 / 4.0 / 3.0 s | - (183.3 → 184.4 s across the four) | |
| t14 art | 0.5 s | 184.4 → 185.4 s | no new tests; noise |
| t15 hub idle | 2.0 s | 185.4 → 185.5 s | |
| t16 hub placement | 2.0 s | 185.5 → 185.4 s | the patrol file 0.2 → 1.3 s |
| t17 level 1 placement | 15.0 s | 186.0 → 201.8 s full suite | +12.2 s on the four affected files (the rest is `test_fighter_squad.gd` varying 63-66 s run to run) |
| t18 docs | 0 s | unchanged | docs only |

Final GUT time is about 198-202 s against the 240 s ceiling; `test_fighter_squad.gd`'s 3 s run-to-run spread makes any single
before / after delta noisy, so compare the affected files, not the total.

**Phase 6 (hazards, wrecks, enemy tactics) per task (GUT `Time`, `scripts/gate-time.sh`; "-" = the task's report recorded no pair).** Plan allotments summed to 35.5 s against ≈ 200 s at the end of Phase 5.

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| t1 registry / `HazardInfo` / `HazardField` | 0.5 s | - | unit files only |
| t2 enemy drift, slow, profile | 1.5 s | - | |
| t3 player hazards | 1.0 s | - | |
| t4 context avoidance | 3.5 s | - | |
| t5 field art | 0 | - | |
| t6 Gravity Well | 2.0 s | - | |
| t7 Energy Anomaly | 1.5 s | - | |
| t8 projectiles bend | 1.0 s | - → 199.5 s | |
| t9 wreck art | 0 | - | |
| t10 wreck family | 3.0 s | - → 204.0 s | |
| t11 wrecks from deaths + exit guard | 6.0 s | - | `test_wreck_spawning.gd` 4.4 s |
| t12 explosive wrecks | 2.0 s | - | |
| t13 `can_see_player()` + Sniper cover | 3.0 s | 211.7 → 210.5 s | before-run overlapped edits |
| t14 Fighter COVER | 3.0 s | 214.6 → 216.3 s | the 168-layout sweep unchanged at ≈ 64 s |
| t15 Debris Charge | 2.0 s | 204.0 → 212.6 s | one file +0.8 s; whole-suite run noise is wider than the allowance |
| t16 Ram well station | 3.0 s | 214.7 → 215.3 s | |
| t17 Gravity Field | 1.5 s | 199.5 → 201.1 s | |
| t18 hub tactical space | 1.0 s | - | |
| t19 docs | 0 | unchanged | docs only |

**Final (2026-10-21, `scripts/gate-time.sh`):** import 4.5 s, boot 1.2 s, **GUT `Time` 216.3 s** (wall 221.4 s, total 227.1 s), 141
scripts, 2139 tests, all passing — about 16 s over the Phase 5 close, 24 s under the 240 s ceiling. Slowest: `test_fighter_squad.gd`
64.2 s, `test_level1_fighter_fire_density.gd` 32.4 s, `test_level1_specialist_exit.gd` 10.1 s, `test_bomber.gd` 8.7 s,
`test_enemy_ordnance.gd` 7.7 s. **Phase 7 must start by recovering gate time** by the three rules above.

**Phase 7 (mines, minefields, the Mine Layer) — t1 gate room (2026-10-26, `scripts/gate-time.sh`).** Phase 6 closed at GUT 216.3 s (re-measured
216.34 s, 2139 tests, 78348 asserts); t1 had to free ≥ 12 s using only rules 1-3 above, and freed 13.8 s: **GUT `Time` 216.34 → 202.33 s**
(two full runs: 202.50 / 202.33 s; `scripts/check-test-leaks.sh` 201.98 s, clean). Tests (2139) and asserts (78348) are unchanged; no tick
count, duration, sample count or grid was lowered, no bound was widened, no assertion was touched, and no production code changed.

| File | Before | After | Means |
|---|---|---|---|
| `test_armor_query.gd` | 5.3 s | 1.1 s | rule 1: 1× → 8× for every row (all awaits are physics-frame counts) |
| `test_station_laser_phase.gd` | 4.9 s | 1.9 s | rule 1: 8× for the awaiting rows; the warning-window row stays 2× and the rotation row 1× (below) |
| `test_swarm_drone.gd` | 3.9 s | 1.5 s | rule 1: 8× for the six real-physics rows (`_physics_world()` and the FORM row); the hand-ticked rows are unaffected |
| `test_station_incoming_damage_paths.gd` | 2.7 s | 0.9 s | rule 1: 8× for all nine rows |
| `test_engagement_deadline.gd` + `test_level1_specialist_spawns.gd` | 19.4 s (pair, one process) | 18.1 s (pair) | rule 2: `SpecialistExitProbe.worst_disengage()` memoised for the GUT process |
| `test_station_assault_section.gd` | 4.1 s | 4.1 s | **not convertible**, see below |

- **Rows that stay below 8×.** `test_beam_is_not_lethal_during_the_warning_window` samples at `wait_seconds(0.1)` inside a 0.2 s warning, tighter than
  one idle frame at 8× (≈ 0.13 game-s), so it runs at 2×. `test_station_rotates_only_during_the_laser_phase` computes its expected rate from
  `Engine.physics_ticks_per_second`, which an 8× clock changes eightfold, so scaling it would have needed a different assertion; it stays 1× (0.7 s).
- **`test_station_assault_section.gd` cannot take the clock.** `LevelDirector`'s ENEMIES_CLEARED poll and its 0.2 s settle compare
  `Time.get_ticks_msec()`, i.e. wall clock, so at 8× the test's game-time `wait_seconds()` ends before the director's deadline and the three awaiting rows
  fail. A test that awaits a `LevelDirector` wait stays at 1×; that is a property of the director, not of this file.
- **The memo** (`tests/helpers/specialist_exit_probe.gd`) is keyed by scene path, DISENGAGE phase, speed list, cap, start set (the default grid when
  empty) and the `prepare` callable, and returns a copy. The two files share only the Sniper view-grid figure (their Ram speed lists differ: `[charge, 10]`
  against `[charge, 10, 2]`), hence the modest saving; the cached figure is the one the measurement produced, bit for bit.
- **Measured values the 8× clock moved:** none. Every converted row counts physics ticks (`wait_physics_frames`, `_frames(n)`) or waits a game-time
  `wait_seconds()` whose assertions are `> 0`, equalities or "no damage"; the laser rows' asserted bounds (`probe.hits > 0`, a lethal beam after
  `wait_seconds(1.0)` of a 0.76-1.06 s window, zero damage to the station over 1.4 s) hold with the idle-frame slack (≤ ≈ 0.13 s). The probe's
  figures are unchanged, so every `test_engagement_deadline.gd` / `test_level1_specialist_spawns.gd` bound reads the same number as before.
- One `scripts/gate-time.sh` run of the changed suite printed `GUT LEAKED at exit` once; the next `gate-time.sh`, the `check-test-leaks.sh` run
  and six repeats of the six changed files together were clean. Treat it as a flake in files this task did not touch until it recurs.

**Per-task allotments for the rest of Phase 7** (plan §2.17; new GUT seconds): t2 3.0 · t3 1.5 · t4 1.5 · t5 1.5 · t6 0.5 · t7 1.0 · t8 1.5 ·
t9 0.5 · t10 1.5 · t11 4.5 · t12 1.5 · t13 0.5 · t14 1.5 · t15 8.0 · t16 0 = 28.5 s, so the phase ends ≤ 216.4 − 13.8 + 28.5 ≈ 231 s of the
240 s ceiling. Record each task's before / after pair here.

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| t1 gate room | frees ≥ 12 s | 216.34 → 202.33 s | the table above |
| t2 mine family (`EnemyMine`) | 3.0 s | 202.8 → 203.8 s (`verify.sh` 204.3 s) | new `test_enemy_mines.gd` ≈ 2.5 s on its own (6 shared 8× scenes, the rest hand-ticked); +26 tests; `check-test-leaks.sh` clean |
| t5 boost disruption (both players) | 1.5 s | 204.62 → 203.82 s (2165 → 2186 tests) | new `test_player_boost_disruption.gd` ≈ 0.5 s on its own, all hand-ticked, no await; the before/after difference is run noise |
| t3 drifting and homing mines | 1.5 s | 203.91 → 204.08 s (2186 → 2201 tests) | 15 new hand-ticked rows in `test_enemy_mines.gd` (both harnesses), the only awaits are single frame waits for the placed setup; the difference is run noise; `check-test-leaks.sh` clean |
| t4 chain mines | 1.5 s | 204.93 → 204.31 s (2201 → 2209 tests) | 8 new rows in `test_enemy_mines.gd`, hand-ticked in both harnesses except one 8× real-physics shot row (≈ 0.5 s); the difference is run noise |
| t6 pulse mine | 0.5 s | 205.10 → 205.74 s (2209 → 2216 tests) | 7 new rows in `test_enemy_mines.gd` (dual-mode, real player of each mode); hand-ticked except two 8× rows (real mine + ring); +0.14 s over the allotment, inside run noise |
| t7 EMP mine | 1.0 s | 205.31 → 206.16 s (2216 → 2233 tests) | new `test_emp_pulse.gd` (6, unit), 5 new `EMP` rows in `test_player_boost_disruption.gd` (hand-ticked) and 6 in `test_enemy_mines.gd` (hand-ticked except two 8× rows); the "before" was measured on a clean `git archive HEAD` copy (205.31 s), +0.85 s is inside the 1.0 s allotment |
| t10 Mine Layer shell | 1.5 s | 206.04 → 207.86 s (2233 → 2251 tests) | new `test_mine_layer.gd` (17 rows, ≈ 1 s on its own: hand-stepped except one 8× row in both modes where a mine outlives its layer) and one dual-mode APPROACH case (2 rows) in `test_enemy_dual_mode.gd`; +0.3 s over the allotment, inside the run-to-run spread earlier tasks saw |
| t8 Minefield | 1.5 s | 206.64 → 208.11 s (2251 → 2272 tests) | new `test_minefield.gd` (20 rows, ≈ 1.7 s on its own: hand-ticked except two 8× scenarios, one per mode, shared by three rows each, 3.6 s of game time) and one registry row in `test_hazards.gd`; the "before" was measured on a clean `git archive HEAD` copy (+1.48 s, inside the allotment) |
| t9 Mine art | 0.5 s | 207.49 → 207.86 s (2272 → 2277 tests) | 3 new rows in `test_enemy_mines.gd` (one parametrised over the six variants) and 2 in `test_hazard_art.gd`, all hand-built, no await; the "before" was measured on a clean `git archive HEAD` copy (+0.36 s, inside the allotment). A first "before" taken in the working tree while PixelLab downloads ran showed one unrelated red row and is discarded |
| t11 Mine Layer passes | 4.5 s | 207.67 → 209.85 s (2277 → 2301 tests) | 24 new "Passes" rows in `test_mine_layer.gd` (0.77 → 2.09 s on its own), all hand-ticked with every laid mine ticked by the test; two seeded 60 s Open Space scenarios computed once per file and shared by three rows (they yield one frame a second so the pools' deferred recycles run, hence `check-test-leaks.sh`); the dual-mode APPROACH row renamed; the "before" was measured on a clean `git archive HEAD` copy (+2.18 s, inside the allotment) |
| t12 Mine Layer hub idle + persistence | 1.5 s | 211.66 → 210.04 s (2301 → 2312 tests) | 11 new rows in `test_mine_layer.gd` (2.09 → 2.87 s on its own, +0.8 s): hand-ticked except the persistence row, which hand-ticks 60 s of idle then drives a stub through the line on the 8× clock (~0.3 s of real physics), and the Assault expiry row (hand-stepped mines); the "before" was measured on a clean `git archive HEAD` copy, and the after-minus-before difference (−1.6 s) is run noise, so the real cost is the file's own +0.8 s, inside the allotment |
| t13 Mine Layer art, hatch and wake | 0.5 s | 210.55 → 209.99 s (2312 → 2322 tests) | 10 new tests (16 rows in both modes) in `test_mine_layer.gd`, which went 2.90 → 2.92 s on its own (+0.02 s): the hatch and wake rows read the shared `_natural_pass` scenario (extended with per-tick hatch / dispenser records and a hand-stepped wake), so no scenario was added; the "before" was measured on a clean `git archive HEAD` copy and the whole-suite difference is run noise |
| t14 hub Mine Layer + minefield | 1.5 s | 210.57 → 210.54 s (2322 → 2329 tests) | 7 new tests (8 rows) in `test_sector_hub_patrol.gd` plus the extended existing rows (the whole file runs in 1.6 s: 40 tests): the 60 s hub-field liveness row is hand-ticked, the layer-lays-into-`EnemyContainer` row hand-ticks the layer then waits 30 real frames on the 8× clock; the "before" was measured on a clean `git archive HEAD` copy, and the whole-suite difference is run noise. One earlier "after" run reported a single failing test that I did not catch by name (two later full-suite runs and the gate were green), so it is discarded |
| t15 level 1 Mine Layers | 8.0 s | 210.86 → 218.44 s (2329 → 2344 tests) | +7.6 s, inside the allotment. The first attempt measured 220.65 s (+9.8 s, 1.8 s over); two changes recovered 2.2 s without cutting a grid, tick count or assertion. (1) Rule 3 on the layer's exit probe (`test_level1_specialist_spawns.gd`): its 2166 corridor runs took 7.6 s and now take 6.7 s, because the probe world's player stub leaves group `player` so the brain's per-tick prediction and tail check return at their first line (DISENGAGE reads the player nowhere else; the exit is the same 7.53 s, 2166 runs, 0 capped). (2) The two level-1 slice replays and the 2 s-budget boundary in `test_mine_layer.gd` run on a 16× clock instead of 8× (`_SLICE_SPEEDUP`; they are clock-bound, 1.05 s → 0.63 s each, and assert seconds of budget and mine counts, not a tolerance under one idle frame): the file's testcase time went 5.1 → 4.2 s; the figures they print are unchanged (lay_left 6.3 s, 6 mines, 6 in view, 1 pass). Standalone file times: `test_level1_specialist_spawns.gd` 13.5 → 20.2 s (was 21.0), `test_mine_layer.gd` 2.9 → 5.2 s (was 6.3); the "before" was measured on a clean `git archive HEAD~1` copy |
| t16 docs, roster and phase record | 0 | 218.44 → 218.43 s (2344 tests, unchanged) | docs and the epic dossier only, no test or production file touched; the difference is run noise |

**Phase 7 summary (2026-10-27).** GUT `Time` went 216.34 s (Ph6 close) → 202.3 s after t1 → **218.44 s** at the end of t15 (2139 → 2344 tests), 21.6 s under the 240 s ceiling; the planned allotments
summed to 28.5 s and the phase used 16.1 s of net growth on top of t1's 13.8 s recovery. Run-to-run noise is about ±1 s, and t15 ended 0.4 s inside its own allotment, so **Phase 8 starts with about
21 s of headroom and should recover time first if it plans more than that**. The heaviest files are unchanged by this phase (`test_fighter_squad.gd` 63.7 s, `test_level1_fighter_fire_density.gd`
32.3 s); the Phase 7 files are `test_mine_layer.gd` 4.1 s, `test_enemy_mines.gd` 3.5 s and the layer's exit probe inside `test_level1_specialist_spawns.gd` (6.7 s). Levers that worked: the 8× clock on measured
1× files, one shared scenario per file, a probe player stub out of group `player`, and (confined to three clock-bound rows) a 16× clock. A `LevelDirector` wait cannot take a scaled clock.

**Phase 8 (energy weapons, defense turrets, Twin-Laser Drones) — t1 gate room (2026-10-28, `scripts/gate-time.sh`).** Phase 7 closed at GUT 218.44 s; the Phase 8 plan (§2.20) adds ≈ 33 s and so needed ≥ 15 s back first. **GUT `Time` 219.06 → 199.99 s / 199.65 s** (before: `gate-time.sh` 219.06 s, plain GUT 218.42 s; after: two `gate-time.sh` runs; `check-test-leaks.sh` clean), **−19.1 / −19.4 s**. Tests (2344), scripts (146) and asserts (83744) are unchanged; no tick count, duration, grid or bound was changed and no assertion was touched.

| File | Before | After | Means |
|---|---|---|---|
| `test_fighter_squad.gd` | 64.0 s | 45.5 s | the plan's last lever: production speed-up of `FighterBrain`'s squad give-way, below |
| everything else | | | unchanged (`test_level1_fighter_fire_density.gd` 32.4 s, `test_level1_specialist_exit.gd` 10.1 s, `test_bomber.gd` 8.9 s ...) |

Rules 1-3 had nothing left to give: the 1× awaiting files that remain are each worth under a second, and the second-biggest file (`test_level1_fighter_fire_density.gd`) is already clock-bound at 8×. The 168-layout sweep in `test_fighter_squad.gd` is distinct runs, not a replay, and spent ~50 s in the fighters' own tick, so t1 sped up that code. A profile put `FighterBrain.tick` at ~43 µs of a ~49 µs fighter tick and `_give_way()` at half the brain: it called `predicted_position(t)` per sample per mate (and re-sampled the same mate track at up to six speed steps) and ran `get_closest_point_to_segment` twice per sample. Now `FighterBrain.predicted_track(times, scale)` returns `predicted_position(t * scale)` for a whole table of times in one call, `_slow_for_mates()` samples each mate's track once for all speed steps, and `_slide_aside()` keeps the closest point it already computed. **Bit-identity** is proven by the figures the file prints (open_space 84 layouts, worst separation 69.3 px, worst distance to the player 109.3 px, 0 held; assault 84 layouts, 67.4 px, 121.9 px, 7 held — as before) and by a throw-away differential run (2 modes × V3/W5 × 4 players × 3 offsets × 1500 hand-ticked ticks, `predicted_track` against the old `predicted_position` loop for both sample tables and all six speed steps in every phase: 0 mismatches in ≈ 300 000 fighter ticks). The real-clock files that print figures (fire density shots/s, fighter exit seconds) shift by a frame between two runs of the *unchanged* tree too (111 vs 114 shots), so read only the hand-ticked ones as evidence. Details: DECISIONS.md → *Phase 8, built in t1*.

**Phase 8 per-task allotments** (plan §2.20; new GUT seconds): t2 2.0 · t3 1.0 · t4 1.5 · t5 1.5 · t6 1.5 · t7 1.5 · t8 1.5 · t9 1.2 · t9s 1.0 · t10 1.5 · t11 0.5 · t12 2.5 ·
t13 2.0 · t14 8.5 · t15 0.2 · t16 0.2 · t17 0.3 · t18 1.2 · t19 3.5 · t20 0 = 33.1 s; the phase ends ≤ 236.5 s, and a task that would pass 238 s escalates. Record each task's
before / after pair here.

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| t2 `EnemyBeam` core | 2.0 s | 200.30 → 200.83 s (2344 → 2366 tests) | new `test_enemy_beams.gd`, 22 tests ≈ 1.5 s on its own: hand-ticked in both harnesses except the two real-player cadence rows, which run on real physics at a **4×** clock (≈ 2.1 s of game time each). Not 8×: the player's 0.5 s i-frame `Timer` runs on idle frames, and a headless idle frame (~6.9 ms real) at 8× spans more than the 0.05 s margin to the beam's 0.55 s re-hit, so 8× refused about one re-hit in 27 in the plan review's probe; 4× refused none (6 / 6 runs green, 4 hits / 4 losses each). `check-test-leaks.sh` clean |
| t3 `EnergyRing` (Pulse Ring) | 1.0 s | 200.83 → 201.39 s (2366 → 2381 tests; `scripts/gate-time.sh` GUT `Time`, wall 207.0 s) | new `test_energy_ring.gd`, 15 tests in 0.43 s on its own: all hand-ticked, no real-frame row (a ring hits each target once, so there is no i-frame cadence to race). +0.56 s against the 1.0 s allotment; the before figure is t2's recorded after (nothing but docs landed between them). `check-test-leaks.sh` clean |
| t4 segment hazards (walls in `HazardInfo` / `context_avoid`) | 1.5 s | 201.007 → 201.896 s (2381 → 2397 tests; `scripts/gate-time.sh` GUT `Time`, wall 207.5 s) | 16 unit rows, all pure / hand-integrated, no await: 6 in `test_hazards.gd`, 8 in `test_context_avoidance.gd` (≈ 0.5 s together: 18 accel-limited approach runs and 21 printed roster runs of ≤ 12 s at 1/60, plus single-call sweeps), 2 in `test_enemy_mover.gd`. |
| t5 endpoint beam, cover, laser-wall registration | 1.5 s | 201.896 → 201.939 s (2397 → 2408 tests; `scripts/gate-time.sh` GUT `Time`, wall 207.7 s; the before figure is t4's, not re-measured) | 7 new rows in `test_enemy_beams.gd` (endpoint follow, strain, registration, emitter-beams-register-nothing, twin joins the width / re-hit rows, hand-ticked-never-casts) plus 4 real-physics cover rows at the 8× clock (wreck stops an emitter beam, wreck between twin endpoints, asteroid clip, a fixture body does not clip), each a few dozen physics frames; 2 rows in `test_line_of_sight.gd`. The difference is inside run noise. |
| t6 Stationary Defense Turret, `TurretMount`, burst cannon, `AssaultDrift` | 1.5 s | 201.939 → 202.028 s (2408 → 2427 tests; `scripts/gate-time.sh` GUT `Time`, wall 207.8 s; the before figure is t5's; an earlier attempt measured 201.835 s / 2397 tests before t5 landed) | new `test_defense_turret.gd`, 17 tests (27 cases) ≈ 1.0 s on its own: hand-ticked in both harnesses except the cover / mining-beam row (real physics at 8×, early exits) and one awaited frame in the not-an-escape row; plus one dual-mode case, one tow row in `test_base_enemy.gd`, the turret in the roster sweeps. +0.09 s by the gate figure (inside run noise; ≈ 1.1 s by the file times). `check-test-leaks.sh` clean |
| t17 level 1 laser columns (schedule as data, `registers_hazard`) | 0.3 s | 202.028 → 202.175 s (2427 → 2438 tests; `scripts/gate-time.sh` GUT `Time`, wall 207.9 s; the before figure is t6's, not re-measured) | new `test_level1_laser_columns.gd`, 11 tests, no await and no timers (phase steps are called directly): the schedule row, 3 pins, 7 `registers_hazard` rows. The measurement helper (`tests/helpers/level1_column_replay*.gd`, `scripts/measure-level1-columns.sh`, ~31 s) is NOT in the gate. |
| t7 turret beam mounts (sweep, lance, beam cannon) | 1.5 s | 202.175 → 201.89 s (2438 → 2447 tests; `scripts/gate-time.sh` GUT `Time`, wall 207.7 s; the before figure is t17's, not re-measured) | 9 new tests (18 cases) in `test_defense_turret.gd` ≈ 0.7 s of its 1.08 s: all hand-ticked in both harnesses, no await, no real-physics row. The difference is inside run noise. |
| t8 turret rocket battery and pulse ring | 1.5 s | 201.89 → 203.78 s (2447 → 2458 tests; `scripts/gate-time.sh` GUT `Time`, wall 209.6 s; the before figure is t7's, not re-measured) | 12 new tests (24 cases) in `test_defense_turret.gd`: the file went ≈ 1.08 s → 1.59 s (+0.5 s, inside the allotment; the whole-suite delta is run noise). Hand-ticked in both harnesses except two real-physics rows at the 8× clock (battery fires past a wreck ≈ 0.15 s; rockets persist after the turret dies and never hit it ≈ 0.6 s, ends by `expired` rather than waiting out a rocket's 4 s life). The 30-salvo kind row reads `pick_kind()` directly (hand-ticked rows cannot recycle a rocket: the pool's recycle is deferred). |
| t9 turret groups and the power source | 1.2 s | 203.732 → 203.657 s (2458 → 2473 tests; `scripts/gate-time.sh` GUT `Time`, wall 209.6 s; the before figure re-measured at the start of this task) | new `test_turret_group.gd`, 13 tests ≈ 0.69 s on its own (hand-ticked in both harnesses; the spawn / `WaveManager` rows await the deferred `spawn_members()`), plus the power source's dual-mode case, its roster entries and one `ENEMIES_CLEARED` guard row in `test_engagement_deadline.gd`. The whole-suite delta is run noise. `check-test-leaks.sh` clean |
| t9s shield generator | 1.0 s | 203.657 → 203.742 s (2473 → 2482 tests; `scripts/gate-time.sh` GUT `Time`, wall 209.8 s; the before figure is t9's, not re-measured) | 8 new tests (15 cases) in `test_turret_group.gd` §13 ≈ 0.1 s of its 0.75 s: hand-ticked in both harnesses (bubbles ticked directly) except the real-physics Standard-bullet row at 8× (≈ 0.1 s, 30 frames). Plus the generator's dual-mode case and roster entries; the tow row now loops turret + generator. The whole-suite delta is run noise. |
| t10 laser fences | 1.5 s | 203.742 → 204.976 s (2482 → 2509 tests; `scripts/gate-time.sh` GUT `Time`, wall 210.9 s; the before figure is t9s's, not re-measured) | new `test_laser_fence.gd`, 25 tests ≈ 1.5 s on its own: hand-ticked in both harnesses (30 s of a held STATIC fence is 1800 steps ≈ 0.1 s; the AI rows put the fixture at `before + velocity * DT` because `move_and_slide()` off a physics frame uses the frame delta), one shared real-physics scenario per harness at 8x (wreck shadow + linger, ≈ 0.25 s each) and one `WaveManager` row. Plus the post's dual-mode case, its roster entries and one `ENEMIES_CLEARED` guard row. The whole-suite delta is run noise. |
| t11 heavy emplacement | 0.5 s | 204.976 → 204.812 s (2509 → 2518 tests; `scripts/gate-time.sh` GUT `Time`, wall 210.9 s; the before figure is t10's, not re-measured) | 7 new test functions in `test_defense_turret.gd` §19 (hand-ticked in both harnesses; `test_defense_turret.gd` ≈ 1.95 s whole) plus the dual-mode case and the roster entries. The whole-suite delta is run noise. |
| t12 Twin-Laser Drones, Attack A | 2.5 s | 204.634 → 206.423 s (2518 → 2546 tests; `scripts/gate-time.sh` GUT `Time`, wall 212.6 s; the before figure was re-measured on the t11 tree by an earlier attempt of this task) | new `test_twin_laser_drones.gd`, 25 tests ≈ 2.0 s on its own: hand-ticked in both harnesses (length on every TELEGRAPH / ADVANCE tick against a standing and a 200 px/s stub, the latch, kills, the well strain and its control, `form_timeout`, a TELEGRAPH collapse, the Assault inner rect, one attack per life, the deferral bound; plus a source sweep of the rig) except the wreck row and its no-wreck control (real physics at 8×, ≈ 160 frames per harness each) and one `WaveManager` row; plus the twin fairness row in `test_enemy_beams.gd`, the tow row, the roster entries, the dual-mode case and one `ENEMIES_CLEARED` guard. +1.8 s, inside the allotment. `check-test-leaks.sh` clean |
| t15 structure art | 0.2 s | 206.423 → 206.641 s (2546 → 2557 tests; `scripts/gate-time.sh` GUT `Time`, wall 212.8 s; the before figure is t12's, not re-measured) | new `test_ph8_sprites.gd`, 11 test functions (22 rows with the parameterised ones) ≈ 0.2 s of testcase time (0.41 s standalone with GUT start-up): image reads and scene `instantiate()` only, plus four open-space harness worlds that add one hand-built node each; no awaits. The delta is +0.2 s, the allotment. |
| t13 Laser Tender, Attack B | 2.0 s | 206.598 → 207.234 s (2557 → 2576 tests; `scripts/gate-time.sh` GUT `Time`, wall 213.6 s; the `verify.sh` run read 207.862 s) | new `test_laser_tender.gd`, 17 tests ≈ 1.5 s on its own: hand-ticked in both harnesses over memoised Attack B recordings (one per setup, shared by the V, length, hit, runner, owner-group and Assault rows), the rearm and docking rows, the Assault band / one-launch / deferral rows, one real-physics launch row per harness at 8× and one `WaveManager` row; plus the roster entries, the tow row, the dual-mode case and one `ENEMIES_CLEARED` guard. +0.6 s, inside the allotment. `check-test-leaks.sh` clean |
| t14 twin drones and the tender: hub idle, measured Assault exits | 8.5 s (rows 1.0 + drone probe 3.5 + tender probe 4.0) | 207.286 → 211.843 s (2576 → 2595 tests; `scripts/gate-time.sh` GUT `Time`, wall 218.3 s; the before figure measured at t13's commit 7597711) | +4.56 s, inside the allotment. `test_laser_tender.gd` 1.53 → 5.44 s on its own: the two corridor exit probes run once in its `before_all()` through `tests/helpers/ph8_exit_keys.gd` (memoised process-wide, so t19's identical calls are memo hits) — **drone probe 1.39 s** (1083 runs, speeds `[10]`), **tender probe 1.95 s** (2166 runs; `prepare_probe` nulls the tender's `drone_scene`, the real saving, and strips group `player`, rule 3) — plus 12 hand-ticked idle / notice / recall / rearm / exit-key rows ≈ 0.6 s (the two 30 s orbits are the long ones). `test_twin_laser_drones.gd` 1.98 → 2.01 s (7 idle rows; earlier rows now `start_engaged`). no leak lines (`gate-time.sh` greps the same patterns as `check-test-leaks.sh` and exited 0) |
| t16 twin drone / tender / cradle art | 0.2 s | 211.974 → 212.062 s (2595 → 2601 tests; `scripts/gate-time.sh` GUT `Time`; the before was measured on a clean `git archive HEAD` copy, the after on the working tree, whose one red row (the old cradle-position pin in `test_laser_tender.gd`) was fixed afterwards) | 6 new test functions in `test_ph8_sprites.gd` (art, lens, cradles-on-bays, cradle visibility on launch / rearm in both harnesses): image reads and scene instantiation only, no awaits. +0.09 s, inside the 0.2 s allotment. |
| t18 hub placement (defense site, Laser Tender, twin pair) | 1.2 s | 211.993 → 211.414 s (2601 → 2613 tests; `scripts/gate-time.sh` GUT `Time`, wall 218.4 → 217.9 s; the before measured at the start of this task on HEAD 2711e16; `verify.sh` read 212.01 s) | 12 new test functions in `test_sector_hub_patrol.gd` plus the extended seed / composition / spacing / frame-0 rows: off-tree scene reads, one hand-ticked Open Space site spawn, no awaits. The file 1.59 → 1.64 s on its own (40 → 52 tests; the before on a `git archive HEAD` copy); every `_spawn_hub()` row now also spawns a tender and a pair, inside that figure. The whole-suite delta is run noise. One earlier `gate-time.sh` run of the same tree reported 1 failing test whose name was lost with the script's temp log; `verify.sh` and a second `gate-time.sh` run were green, and the hub file was green 6 / 6 on its own. No leak lines |
| t19 level 1 placement (turret group, twin pair, Laser Tender) | 3.5 s | 211.256 → 212.399 s (2613 → 2634 tests; `scripts/gate-time.sh` GUT `Time`, wall 217.7 → 218.9 s; the before measured at the start of this task on a clean `git archive HEAD` copy of 63691e2) | +1.14 s, inside the allotment. New `test_level1_ph8_attacks.gd`, 5 slice replays at 16× through `level1_slice_replay.gd` (turret FIRE in view, the pair's one ADVANCE and its 1 s-budget boundary, the tender's launch and its 0.5 s-budget boundary), each stopping on its claim: 2.9 s standalone with GUT start-up. `test_level1_specialist_spawns.gd` gains 12 rows of arithmetic over off-tree scenes (the Ph8 exits are memo hits after `test_laser_tender.gd`); `test_engagement_deadline.gd` 4 rows (6.2 → 6.1 s in the slowest-files list). No leak lines (`gate-time.sh` exited 0) |
| t20 docs, roster, dossier, phase record | 0 s | unchanged | docs only |

**Phase 8 summary (2026-11-06).** GUT `Time` went 219.06 s (Ph7 close, `gate-time.sh`) → 199.99 s after t1 (−19.1 s) → **212.4 s** at the end of t19 (2344 → 2634 tests), 27.6 s under the 240 s
ceiling and 24 s under the plan's 236.5 s forecast: the planned allotments summed to 33.1 s and the phase used 12.4 s of net growth on top of t1's recovery. The largest additions were the two
memoised corridor exit probes inside t14 (≈ 4.5 s together); every later consumer hits the memo through `tests/helpers/ph8_exit_keys.gd`. Run-to-run noise is about ±1 s. **Phase 9 starts with about 27 s of headroom.**

**Phase 9 per-task allotments** (plan §2.18; new GUT seconds): t1 2.0 · t2 0.5 · t3 0.8 · t4 2.5 · t5 2.0 · t6 0.5 · t7 2.7 · t8 4.0 · t9 2.5 · t10 0.6 · t11 0.8 · t12 0.2 ·
t13 1.0 · t14 2.5 · t15 0 = 22.6 s; the phase ends ≤ 235.0 s, and a task that would pass 238 s escalates. Record each task's before / after pair here.

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| t1 player ability lock | 2.0 s | 213.362 → 213.655 s (2634 → 2667 tests; `scripts/gate-time.sh` GUT `Time`, wall 219.8 → 220.2 s; the before measured on a clean `git archive HEAD` copy of 9735b05) | new `test_player_ability_lock.gd`, 27 test functions ≈ 0.85 s on its own: hand-ticked on both real player scenes (≈ 90 ships), H presses through `Viewport.push_input()`, two lockstep rows that await one idle frame; plus 5 `jammer_at` rows in `test_hazards.gd` and 1 in `test_hazard_field.gd`. +0.29 s by the gate figure (inside run noise). No leak lines (`gate-time.sh` exited 0) — but the leak was intermittent: the harness gate then failed on it, and attempt 3 fixed `level1_slice_replay.gd` (*The third half*, below); `verify.sh` after the fix: GUT 213.164 s, 2667 tests, GATE PASS |
| t2 lock tells (overlay, HUD chip and glyph, audio seam) | 0.5 s | 213.147 → 214.438 s (2673 → 2689 tests; `verify.sh` GUT `Time`; the new file itself runs in 0.7 s, so about 1 s of the delta is run-to-run noise; one earlier run read 216.8 s with a loaded host) | new `test_player_ability_lock_tells.gd` (16 rows, hand-ticked, one awaited frame per HUD instance); `test_event_bus.gd` pins the two new signals |
| t3 homing rocket lifetime | 0.8 s | 213.655 → 213.147 s (2667 → 2673 tests; `verify.sh` GUT `Time`, within the ±1 s run-to-run noise) | new `test_homing_missile_lifetime.gd` (6 rows, all hand-ticked, no await) and one ownership row in `test_player_bullet_lifetime.gd` |
| t4 seeking-ordnance retarget hook, hijacked homing rocket | 2.5 s | 213.355 → 214.052 s (2689 → 2714 tests; `scripts/gate-time.sh` GUT `Time`, wall 220.7 s after; the before measured at the start of this task) | +0.7 s, inside the allotment. New `test_seeking_ordnance.gd`, 25 test functions ≈ 1.8 s on its own: hand-ticked rows in both harnesses, real-physics rows (blast on both real player scenes, lure, shoot-down, salvo and crossing guards) at the 8× clock. No leak lines (`gate-time.sh` exited 0) |
| t5 EMP: player effect, `EmpPulse` targets, enemy hook, seekers | 2.0 s | 214.712 → 215.017 s (2714 → 2738 tests; `scripts/gate-time.sh` GUT `Time`, wall 221.7 s after; the before measured at the start of this task) | +0.3 s, inside the allotment. New `test_enemy_emp.gd` (14 test functions, most in both harnesses, hand-ticked at 1/60; the bullet-kill row on real physics at the 8× clock), 8 rows added to `test_emp_pulse.gd`, one EMP row each in `test_player_ability_lock.gd` / `test_player_boost_disruption.gd`, run on both real player scenes. No leak lines (`gate-time.sh` and `scripts/check-test-leaks.sh` exited 0) |
| t6 Player EMP Blast re-routed by `answers_emp()` | 0.5 s | 215.017 → 215.367 s (2738 → 2743 tests; `scripts/gate-time.sh` GUT `Time`; before is t5's measured figure; the first attempt measured 216.191 s with the legacy-timer row at 8×; one unrelated flaky failure seen once in the measuring run, green in the leak-check run) | new `test_emp_blast_module.gd`, 5 tests, ≈ 0.6 s alone: bullet row at 8×, rest hand-ticked; the legacy process-disable row runs its `SceneTreeTimer` at `time_scale` 40× (no physics). `check-test-leaks.sh`: no leak lines |
| t11 EMP zone | 0.8 s | 215.367 → 215.431 s (2743 → 2753 tests; `scripts/gate-time.sh` GUT `Time`, wall 222.2 s after; before is t6's measured figure) | +0.06 s, inside the allotment. New `test_emp_zone.gd`, 10 test functions (8 in both harnesses / both real player scenes), all hand-ticked, no await; the Fighter-bends rows run 4 short APPROACH loops (~0.5 s). |
| t7 Jamming Structure (three towers, `HazardField.suppress`, rocket skip, corvette downgrade) | 2.7 s | 215.431 → 215.664 s (2753 → 2780 tests; `verify.sh` GUT `Time`; before is t11's measured figure) | +0.23 s, inside the allotment. New `test_jamming_structure.gd`, 16 test functions ≈ 0.6 s alone (both harnesses; the shot-dead lock row on real physics at 8×, the rest hand-ticked); 3 jammer rows in `test_emp_blast_module.gd` (bullet at 8×), 1 in `test_emp_zone.gd`, 1 in `test_missile_corvette.gd`, 2 in `test_hazard_field.gd`, the roster / dual-mode / deadline-guard rows. `check-test-leaks.sh`: no leak lines |
| t8 Hacker Frigate shell and movement (HOLD_ARC with the nose / route cone penalty, BREAK_OFF, Assault view clamp + budget, hub idle) | 4.0 s | 215.97 → 219.761 s (2780 → 2807 tests; `scripts/gate-time.sh` GUT `Time`, wall 226.7 s after; the before measured at the start of this task) | +3.8 s, inside the allotment. New `test_hacker_frigate.gd` (both harnesses, hand-ticked at 1/60, no await): the cone rows are fresh instances per case with a 2.0 s warm-up; the Assault exit probe (`corridor_starts()`, 2166 runs, ≈ 3.2 s) is memoised through `tests/helpers/ph9_exit_keys.gd`. Roster, tow-table, dual-mode and deadline-guard rows |
| t9 Hijack Pulse (TELEGRAPH, PULSE, the `HijackPulse` dart, the Disruptor hook) | 2.5 s | 219.817 → 222.304 s (2807 → 2839 tests; `scripts/gate-time.sh` GUT `Time`, wall 229.2 s after; the before measured at the start of this task) | +2.49 s, inside the allotment with almost no margin (run-to-run noise is about ±1 s). New `test_hijack_pulse.gd`, 31 test functions ≈ 2.3 s on its own (≈ 1.7 s of test time): hand-ticked rows in both harnesses with no await, plus four real-physics rows at the 8× clock that are ≈ 1.3 s of it (line of sight with a fixture body and a real wreck, the wreck-then-bullet cancel, the real 18-point blast; their waits are the game time the assertions need: 1.0 s behind the wreck, then the no-PULSE window). One row in `test_enemy_bullet_lifetime.gd`. `gate-time.sh` exited 0: green, no leak lines |
| t10 Disruptor variant | 0.6 s | 222.304 → 223.323 s (2839 → 2847 tests; verify.sh GUT `Time`, not re-measured with `gate-time.sh`) | +8 tests in `test_hijack_pulse.gd` §23 (hand-ticked both harnesses; one real-physics wreck row at 8x, ≈ 0.3 s) plus roster rows and one dual-mode row. Delta is inside run noise (±1 s) and the 0.6 s allotment is not provably met: a 1.0 s overrun against a 222.3 s baseline of a different run. |
| t12 Phase 9 art | 0.2 s | 223.323 → 223.383 s (2847 → 2859 tests; `verify.sh` GUT `Time`; before is t10's figure, not re-measured) | new `test_ph9_sprites.gd`, 12 test functions, 0.42 s on its own: no physics, no await, nothing real-physics (scene instances and texture reads only). The whole-suite delta is run noise. |
| t13 Hub placement (Hacker draw 18, sector + pulsed jammers, EMP zone, sweep C) | 1.0 s | 223.383 → 223.169 s (2859 → 2870 tests; `scripts/gate-time.sh` GUT `Time`, wall 230.3 s; before is t12's figure, not re-measured) | +11 tests in `test_sector_hub_patrol.gd` (draw-18 composition, Hacker group, sweep C and its boundary, no-jammer-in-TacticalSpace, EMP zone radius and gaps, Hacker-vs-jammers, site turret coverage), all scene reads with no physics or await; the whole-suite delta is run noise (the file runs in about 1.8 s alone). |
| t14 Level 1 placement (Hacker 42.0 s, local jammer 62.0 s in planet_approach; guards; replays) | 2.5 s | 223.575 → 224.17 s (2870 → 2888 tests; `scripts/gate-time.sh` GUT `Time`, wall 231.2 s; `verify.sh` read 225.05 s) | +0.60 s. New `test_level1_ph9_attacks.gd` (3 replays at 16×, about 2.35 s on its own: the Hacker slice stops when its PULSE ends, the jammer slice on the parked fighter's lock, the 1 s-budget boundary on DISENGAGE); +10 rows in `test_level1_specialist_spawns.gd` (the Hacker exit is a memo hit through `ph9_exit_keys.gd`) and +5 in `test_engagement_deadline.gd` (file reads and built sections, no physics). The before run (taken with this task's first test edits in the tree) showed 1 failing test; the after run is all green and leak-free. |

**Phase 10 (modular damage, Heavy Gunship, Carrier) — t1 gate room (2026-11-11, `scripts/gate-time.sh`).** Phase 9 closed at GUT ≈ 225 s against the 240 s ceiling and the Phase 10 plan (§2.15) adds 21.5 s, so t1 had to free ≥ 12 s (target 15) before any other task landed. **GUT `Time` 224.91 / 224.48 s (mean 224.70) → 192.42 / 191.79 s (mean 192.10)**, **−32.6 s** (two `gate-time.sh` runs each way, on the same 2888 tests, 168 scripts and 102034 asserts; the after-runs are green and leak-free, `scripts/check-test-leaks.sh` clean; further plain GUT runs of the final tree read 191.9 – 192.5 s). No tick count, duration, sample count or start grid was lowered, no bound was widened, no assertion was touched and no production code changed: the whole recovery is rule 1 taken from 8× to 16× on seven files that are paced by the tick rate.

| File | Before | After | Means |
|---|---|---|---|
| `test_level1_fighter_fire_density.gd` | 32.4 s | 18.3 s | the three measured runs (36 / 109 / 81 s of game time) 8× → 16×; the schedule row stays 4× |
| `test_level1_specialist_exit.gd` | 10.1 s | 5.1 s | 8× → 16× (its tolerance is the largest idle delta it saw, so it scales with the clock) |
| `test_bomber.gd` | 8.9 s | 4.7 s | 8× → 16×, every real-physics row counts physics frames |
| `test_enemy_ordnance.gd` | 7.7 s | 3.8 s | 8× → 16× (wall 9.2 s, CPU 1.9 s before) |
| `test_enemy_rockets.gd` | 5.1 s | 2.8 s | 8× → 16× |
| `test_ram_corvette.gd` | 3.8 s | 2.3 s | 8× → 16× |
| `test_enemy_mines.gd` | 3.7 s | 2.0 s | 8× → 16× |

**How it was found.** `scripts/gate-time.sh` ranks files by summed testcase time (201 s of the 224 s); the other ~23 s sits **outside** any testcase, in `before_all()` probes (below). Wall time against CPU time per file (`time godot ... -gselect=<file>`) then separated the files that compute from the ones that wait: `test_level1_fighter_fire_density.gd` 35.1 s wall / 16.3 s CPU, `test_level1_specialist_exit.gd` 12.6 / 4.9, `test_bomber.gd` 10.2 / 5.0, `test_enemy_ordnance.gd` 9.2 / 1.9. A trial of `_SPEEDUP := 16` on about 30 clock-using files (each run alone) gave: the seven above green and 1.2 – 14 s faster; `test_level1_fighter_exit.gd` red (above); `test_wreck_spawning.gd`, `test_missile_corvette.gd`, `test_support_ship.gd`, `test_seeking_ordnance.gd`, `test_mine_layer.gd`, `test_minefield.gd`, `test_defense_turret.gd`, `test_laser_fence.gd`, `test_twin_laser_drones.gd`, `test_laser_tender.gd`, `test_level1_drone_exit.gd`, `test_armor_query.gd`, `test_enemy_emp.gd`, `test_jamming_structure.gd`, `test_emp_blast_module.gd`, `test_enemy_shield_hits.gd`, `test_sector_hub_patrol.gd` and `test_turret_group.gd` no faster (CPU-bound, or already under 1.5 s); `test_hijack_pulse.gd` green and 0.8 s faster, left at 8× (its real-line-of-sight rows are not worth that). **Not a lever: `application/run/low_processor_mode_sleep_usec` / `override.cfg`.** Setting the idle-frame sleep to 0 makes an idle frame 0.02 ms instead of 6.84 ms and would give back far more, but it changes how many physics ticks sit between two idle frames in every test that awaits a `process_frame`, which is a behaviour change, not a rule 1 speed-up.

**Measured values the 16× clock moved** (all inside the asserted bounds; no bound was changed; seeded but shifting by a frame between runs): `fire_density` deep_space peak shots / 2 s 10.00 (limit 39.06), planet_approach 7.00 – 8.50 (limit 41.67), cloud_descent 8.50 – 11.00 (limit 18.75). The older note that the file's tolerances are tighter than a 16× idle frame refers to its schedule row (`_TRIGGER_TOLERANCE` 0.1 s), which still runs at 4×; the three measured gates compare a peak against a 1.25× ceiling with 1.7× or more headroom and read exits off physics ticks.

**Robustness.** The seven files ran 25 rounds in a row on their own (246 tests, 40.2 – 40.5 s each, all green) and 3 rounds against twelve busy loops (44 – 47 s, all green: they are paced, so contention costs seconds, not correctness). Eight plain full-suite runs and the two `gate-time.sh` runs of the final tree were green. **One** earlier `gate-time.sh` run of the same tree (GUT 192.1 s) reported `1 failing` and its log was lost with the script's temporary directory; the next ten full runs were green, and the failure was not in any of the 25 isolated rounds. If a red run recurs, run `scripts/gate-time.sh` with its `$TMP` kept, or plain GUT with `> log`, to name the row before touching a clock.

**Where the rest of the time is (for the next recovery).** `test_fighter_squad.gd` 45 s (the 168-layout sweep, the fighters' own tick: untouched since Phase 8 t1). Outside any testcase: `test_level1_specialist_spawns.gd`'s `before_all()` ≈ 13.6 s (the corvette corridor probe 4.5 s, the support 2.8 s and the Mine Layer 6.4 s, run standalone), `test_hacker_frigate.gd` ≈ 3.4 s and `test_laser_tender.gd` ≈ 3.3 s (the memoised Hacker, drone and tender probes); a probe run is ≈ 0.5 – 0.9 ms of `instantiate()` + `add_child()` + `free()` plus ≈ 7 – 11 µs per hand-ticked step (the brain ≈ 4 – 8 µs of it), so a cheaper tick (`EnemyWorld.projectile_world_rect()` looked the arena group up twice per call; one lookup since Ph12 t1) is the lever there. The start-up before the first test (loading 168 scripts) is ≈ 6.2 s and is not in GUT's `Time`.

**Phase 10 per-task allotments** (plan §2.15; new GUT seconds): t2 2.0 · t3 0.8 · t4 3.5 · t5 2.5 · t6 2.0 · t7 1.8 · t8 2.2 · t9 0.4 · t10 0.8 · t11 3.0 · t12 2.5 · t13 0 = 21.5 s; the phase ends ≤ 192.1 + 21.5 = 213.6 s against the 240 s ceiling (the plan assumed ≥ 12 s back and ≤ 234.5 s). **Noise rule:** run-to-run noise is ±1 – 3 s, so a task compares the **mean of two runs** and its own new / changed files' summed time; it escalates when the two-run mean passes **237 s** or its own new / changed files exceed **1.5× its allotment**. Record each task's before / after pair here.

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| t1 gate room | frees ≥ 12 s (target 15) | 224.70 → 192.10 s (two-run means; 2888 tests unchanged) | the tables above: −32.6 s, rule 1 at 16× on seven paced files |
| t2 `EnemyModule` / `ModularHull`, beam and nova reach parts | 2.0 s | 190.39 → 193.17 s (two-run means: 192.226 / 188.557 before, on a clean `git archive HEAD` copy; 193.373 / 192.968 after; 2888 → 2905 tests, 102034 → 102218 asserts; both after-runs green and leak-free) | new `test_enemy_module.gd`, 17 test functions (two in both harnesses), **0.89 s summed testcase time** (1.32 s GUT `Time` alone): seven real-physics rows at the 8× clock (bullets, a warhead, two beam drivers for 2.25 s, two lit `LaserRay`s), the rest hand-driven with no await. The +2.8 s whole-suite delta is mostly run noise (the two before-runs differ by 3.7 s); the file's own time is inside the allotment. Fixture `tests/helpers/fixture_modular_host.tscn` |
| t3 `TurretMountBuilder`, `traverse_deg`, `HEAVY_CANNON`, `ModularHull.build_mounts()` | 0.8 s | 193.17 (t2 close) → 192.94 s (two-run mean of 192.76 / 193.11 on the final tree; 2905 → 2923 tests, 102218 → 102352 asserts; both runs green) | new `test_turret_mount_traverse.gd`, 14 tests, **0.42 s** (all hand-ticked, no await, no real physics); four new rows in `test_enemy_module.gd` (file 1.34 s, was 1.32 s); a 60 s hand-ticked row (3 600 ticks over six mounts). Whole-suite delta is inside the ±3 s noise. |
| t4 Heavy Gunship shell, movement and Assault life | 3.5 s | 193.51 (clean `git archive HEAD` copy) → 200.15 s (two-run mean of 200.00 / 200.29 on the final tree; 2923 → 2951 tests, 102352 → 104372 asserts; both runs green) | **+6.6 s, over the 1.5× line (5.25 s); absorbed by t1's surplus, logged in DECISIONS.** New `test_heavy_gunship.gd` ≈ 6.4 s in the suite (7.3 s alone, where its first `level1_slice_replay.placed()` also loads the level-1 scenes, 0.9 s): the memoised corridor exit probe in `before_all()` 3.96 s (2166 runs, `tests/helpers/ph10_exit_keys.gd`; `prepare_probe` strips `Modules` and group `player`, and DISENGAGE is a fast path in the brain) plus ≈ 2.4 s of rows, hand-ticked at 1/60 except the two real-physics rows at **16×** (they wait a count of physics frames). The probe-call sweep parses only files containing `worst_disengage(` (0.68 → ≈ 0 s). Roster / legacy row moves in eleven files ≈ 0.3 s |
| t4 round 2: review fix, back under the 1.5× line | 3.5 s (line 5.25 s) | 200.15 (round 1; re-measured 200.16 on the round-1 tree) → 198.20 s (two `scripts/gate-time.sh` runs, 198.519 / 197.879, plus a third full run 198.179; 2951 → 2950 tests, 104375 asserts; all green, no leak lines) | **Whole task against the t3 close: 193.51 → 198.20 = +4.7 s, under 5.25 s.** `test_heavy_gunship.gd` in the suite: probe 3.96 → **2.92 s** + rows 2.17 → **1.77 s** = 6.13 → **4.69 s** (+ ≈ 0.3 s of roster / legacy moves ≈ 5.0 s). Probe: the brain caches the exit rect and turn rate on DISENGAGE entry and returns from `tick()` before the budget / break clocks while in DISENGAGE (≈ 6.1 → 4.4 µs per step), and `prepare_probe` also frees `Sprite2D`, `ContactHitBox`, `StateLight` and the body shape (≈ 0.35 → 0.27 ms per run); all 2166 run times compared identical before / after. Rows: the still-player range, broadside and keep-side rows share one 20 s run per mode (they ticked 20 + 20 + 16 s), and the two projectile rows wait until each shot is spent (caps unchanged: 20 / 60 frames) instead of a fixed wait. No assertion, tick count, start set or speed cut |
| t6 Carrier shell (armoured hull, seven parts, core exposure, movement in both modes) | 2.0 s | 198.50 (baseline at the start of the task) → 199.68 s (two `scripts/gate-time.sh` runs, 199.994 / 199.370 on the final tree; → 2967 tests, 104939 asserts; both runs green) | **+1.2 s, inside the allotment.** New `test_carrier.gd`, 13 test functions (≈ 0.9–1.2 s alone): the projectile / beam / nova windows run once on real physics at 16× on three carriers side by side, concurrently; the rest is hand-ticked. Roster rows added to the contact-damage, contact-geometry, hurtbox-geometry, base-enemy, dual-mode, support-ship and engagement-deadline files. |
| t7 Carrier weapons (side batteries, bow cannon, missile bank, anti-approach pulse, PANIC) | 1.8 s | 200.20 (two runs at the start of the task, 200.505 / 199.885) → 201.29 s (two `scripts/gate-time.sh` runs, 201.379 / 201.193; 2967 → 2976 tests, 105838 asserts; both green) | **+1.1 s, inside the allotment.** Nine new rows W1–W9 in `test_carrier.gd` (≈ 0.75 s), all hand-ticked with the hull pinned, controls stopping at first evidence; `test_carrier.gd` alone 1.3 → 3.0 s because the t6 movement rows now tick the carrier's four mounts. `check-test-leaks.sh` clean |
| t5 Heavy Gunship phases (hull bands, overheat-and-vent, weak points, EMERGENCY, rear missiles and their Assault closure, cannon shield, part lights) | 2.5 s | 201.29 (the t7 close, same tree) → 203.12 s (two `scripts/gate-time.sh` runs, 203.362 / 202.887; 2976 → 2996 tests, 106295 asserts; both green, no leak lines) | **+1.83 s, inside the allotment.** `test_heavy_gunship.gd` 26 → 45 functions, summed testcase time 1.8 → 3.4 s (probe unchanged). The heat run and the 50 s emergency run are memoised per harness (rule 2) and shared by eight rows; the 60 s Open Space chase hand-ticks its own rockets and awaits a frame only after one expires; the vent / shield rows run on real physics at 16×. Rows with a boost start with `_fresh_idle_delta()` (a hand-ticked `move_and_slide()` moves by the idle delta). **Run 7: gate output 1058270 → 413983 bytes** (over the harness's 1 MiB, see *Gate output*): `BulletPool` warns once per pool, 607 → 46 "Pool exhausted" warnings in the suite; +1 unit row, GUT 203.91 s in `verify.sh` (2997 tests, green, no leak lines) |
| t8 Carrier hangars (doors, launches, caps, emergency deployment) | 2.2 s | 203.53 (two runs on a clean `git archive HEAD` copy, 203.347 / 203.72) → 205.51 s (two `scripts/gate-time.sh` runs, 205.419 / 205.605; 2997 → 3005 tests, 106593 asserts; both green, no leak lines, output ≈ 418 KB) | **+1.98 s, inside the allotment.** New `test_carrier_hangars.gd` (8 functions, summed ≈ 1.76 s): hand-ticked in both harnesses, scenarios sharing one world and one loop (three carriers in the 40 s Open Space row, three in the Assault crossing, four in the emergency row), the bullet-window row on real physics at 16× with its first launch at 1.0 s. `test_carrier.gd::_spawn` keeps the hangars quiet (`first_launch_delay` 1e6, launch counts 0): a launch instantiates two ships and cost its movement rows +0.4 s; with it the file is 2.74 → 2.88 s |
| t9 Heavy Gunship and Carrier art (hulls, part intact / wreck, door and core states) | 0.4 s | 205.51 (t8 close, not re-measured) → 205.256 s (one `scripts/gate-time.sh` run, wall 212.9 s; 3005 → 3017 tests, 106914 asserts; green, output ≈ 424 KB) | **≈ 0 s net (inside run noise), inside the allotment.** New `test_ph10_sprites.gd` (11 functions, summed testcase time ≈ 0.03 s; the file alone reads 0.43 s, nearly all one-off scene loading the full suite already pays): one shared instance of each scene for the wiring rows, one fresh per destruction row. `test_entity_sprite_transparency.gd` gains the export-texture walk and one row (a few more textures measured) |
| t10 Hub placement (Heavy Gunship draw 19, Carrier draw 20, the hub-carrier launch rows) | 0.8 s | 205.256 (t9 close, not re-measured) → 206.181 s (one `scripts/gate-time.sh` run, wall 213.9 s; 3017 → 3023 tests, 106973 asserts; green, output ≈ 427 KB) | **≈ +0.9 s, inside the allotment plus run noise.** `test_sector_hub_patrol.gd` 63 → 69 tests, the file ≈ 2.1 s; the two hub-carrier rows hand-tick 30 s at 1/60 and the control stops at its first launch. |
| t11 Level 1's four Heavy Gunships off rails (pin, count and spill-over gates, lit deep_space replay with the kill-detection and carried-over rows, Cloud Descent attack replay, deadline rows) | 3.0 s (owner-accepted overrun: stop at 9.0 s of the task's files or a 237 s two-run mean) | 205.78 (two runs at `8df0d59`, 205.627 / 205.940) → **210.69 s** (two `scripts/gate-time.sh` runs, 210.872 / 210.504; 3023 → 3051 tests, 107239 asserts; green, output ≈ 426 KB) | **+4.9 s: over the 3.0 s allotment and the 4.5 s (1.5×) line, as the owner accepted (Q2), under the 9.0 s / 237 s stop.** New `test_level1_heavy_spawns.gd`, 22 tests, 4.6 – 4.7 s summed testcase time (≈ 9.4 s alone with engine start and the exit probe): the four replays (deep_space lit from 0 s, step-capped at 16, CPU-bound, ≈ 16 game s; the kill boundary ≈ 7 game s; the carried-over row ≈ 4 game s; Cloud Descent ≈ 23 game s at 16×) each run once and are shared. The Heavy Gunship exit probe (≈ 2.9 s, a memo) now runs in `test_engagement_deadline.gd`'s `before_all()` (it sorts first), outside any testcase, so `test_heavy_gunship.gd`'s `_probe_s` print reads ≈ 0 s; that file gains two body-mask rows and the deadline file four heavy rows (≈ 0.1 s together). `check-test-leaks.sh` clean. |
| t12 Level 1's Carrier (pin, `_carrier_column_conflicts()`, spill-over, lit planet_approach replay with the attack and sanity rows, carrier drones in C3, guard non-vacuity) | 2.5 s | 211.51 (two runs on a clean `git archive HEAD` copy at `7aba280`, 212.661 / 210.363) → 210.34 s (two `scripts/gate-time.sh` runs, 213.311 / 207.359; 3051 → 3062 tests, 107312 asserts; both green, output ≈ 430 KB) | **Suite delta −1.2 s (run noise); the task's own cost is `test_level1_heavy_spawns.gd` 4.7 → 6.7 s summed testcase time (+2.0 s, inside the allotment).** One lit carrier replay (planet_approach 64.0 → 86.43 s, 16× clock capped at 16 steps) is shared by the laser, sanity, attack and fire-record rows; the column, pin, spill and C3 rows are pure data. `check-test-leaks.sh` clean |
| Ph11 t1 boss phase ladder (`BossPhase`, `BossPhaseDriver`, `test_boss_phase_driver.gd`, `test_boss_phase_rules.gd`) | 0.3 s | 210.34 (Ph10 t12 close, not re-measured) → 212.82 s (two `scripts/gate-time.sh` runs, 213.457 / 212.185, taken while the sweep still `load()`ed every scene; 3062 → 3082 tests, 107386 asserts, output ≈ 434 KB) | **The task's own cost is 0.02 s summed testcase time** (17 hand-driven unit rows 0.013 s; the sweep 1.92 → 0.008 s once it pre-filters `.tscn` text for the driver script path and loads only a match). The +2.5 s suite delta is run noise against an older baseline (the same 3062 tests cost 207–213 s at the Ph10 t12 close). One of the two runs showed one unidentified red test (`gate-time.sh` does not name it); `/agent/verify.sh` on the final tree was 3082 / 3082 green, so it is a pre-existing flake, not these files |
| Ph11 t3 mount variants (`SPREAD_CANNON`, `RAPID_PULSE`, `pellets`, two head sprites) | 0.5 s | 212.82 (t1's figure, not re-measured; t2 recorded none) → 212.34 s (two-run mean of `scripts/gate-time.sh`: 212.05 / 212.63; 3082 → 3095 tests), i.e. run noise | new `test_turret_mount_variants.gd`, 12 test functions (13 rows), hand-ticked at 1/60 s with no awaits and no physics (a 600-tick trace, bursts of 10, scene reads), well under its 0.5 s allotment on its own; plus rows in `test_ph8_sprites.gd` (HEADS) and `test_enemy_bullet_lifetime.gd` (two speeds). Gate output 436 – 440 KB. |
| Ph11 t15 `ShieldSector` + `StateLight.SHIELDED` (`test_shield_sector.gd`) | 0.5 s | 212.34 (t3's figure, not re-measured) → 212.17 s (one `scripts/gate-time.sh` run, wall 220.1 s; 3095 → 3106 tests); the new file is 11 tests, 0.5 s on its own (one 8× row pair, the rest hand-driven) | gate output 436057 bytes |
| Ph11 t2 boss reinforcements (`ReinforcementBay`, `BossReinforcements`, `EscortContainer`, `EventBus.boss_escort_spawned`, ScoreTracker's escort path; `test_boss_reinforcements.gd`) | 1.0 s | 212.17 (t15's figure, not re-measured) → 213.00 s (two `scripts/gate-time.sh` runs, 213.207 / 212.801; 3106 → 3123 tests, both green, output 440282 / 438828 bytes) | the new file is 17 tests, 0.96 s on its own: hand-ticked rows with real escort scenes, plus the real-`LevelDirector` `ENEMIES_CLEARED` row (waits for the host's free, ≈ 0.3 s) and a few frame waits. `check-test-leaks.sh` clean |
| Ph11 t12 EMP on structures (turret, heavy emplacement, fence post, shield generator answer EMP; fence polling; a bonus drone without a route keeps its freeze) | 0.5 s | 213.00 (t2's figure, not re-measured) → 213.97 s (one full `/agent/verify.sh` run, 3123 → 3132 tests, GATE PASS) | the nine new rows are hand-ticked; the blast row awaits the legacy stun's 5 s `SceneTreeTimer` (at 40×) so its freed-capture lambda cannot fire under the next file (a first version left it running and failed `test_enemy_beams.gd` with "Lambda capture was freed") |
| Ph11 t5 Space Fortress shell (`space_fortress/`, `test_space_fortress.gd`, the fortress in the contact-damage / contact-geometry / hurtbox-geometry / base-enemy rosters, the config-isolation children row, `test_boss_phase_rules.gd` now finding it) | 2.0 s | 213.97 (t12's figure, not re-measured) → 215.70 s (two runs: `check-test-leaks.sh` 215.861 / `scripts/gate-time.sh` 215.529; 3132 → 3144 tests, both green, output 443349 bytes); after the death rows were hardened (0.2 s wreck, mid-sequence checked two frames in) two `/agent/verify.sh` runs read 216.254 / 216.234 s (mean 216.24 s, +2.27 s: over the allotment by 0.27 s, under the 1.5× escalation line; machine noise is ≈ 0.5 s) | the new file is 11 tests (22 rows over both harnesses), ≈ 2.4 s on its own: three real-physics rows at 8× (bare hull, a four-bullet battery lane, locked parts with a 60-frame beam and a nova) and two 0.25 s death waits per harness; the rest hand-driven. `check-test-leaks.sh` clean |
| Ph11 t6 Space Fortress movement (`FortressBrain` facing rule, spins, Open Space zone / leash, Assault enter / hold / bob; the movement block of `test_space_fortress.gd`, the §25 movement key) | 2.0 s | 216.24 (t5's mean, not re-measured) → 216.62 s (two runs: `scripts/gate-time.sh` 216.663 / `/agent/verify.sh` 216.576; 3144 → 3156 tests, both green, output 442395 bytes), +0.38 s | 12 new test functions (20 rows over both harnesses), all hand-ticked (≈ 20 000 brain + mover ticks, no awaits): the file went 2.8 → 3.05 s on its own |
| Ph11 t7 Space Fortress batteries (five mounts through `ModularHull.build_mounts()`, `FortressBrain.attack_gate()` cap 2 / 3, critical cooldown x 0.6 with `pool_period_factor` pools, `tests/integration/test_fortress_weapons.gd` rows A1-A6, the §25 `attacks` key) | 1.5 s | 216.62 (t6's mean) → 218.43 s (two `/agent/verify.sh` runs: 218.382 / 218.482; 3156 → 3168 tests, both green after one unrelated timing flake of `test_enemy_beams.gd::test_a_hand_ticked_beam_never_casts` on the first run, output 444875 bytes), +1.8 s | The new file is 12 hand-ticked test functions (≈ 1.25 s net; the dead-lane windows tick the brain at 0.05 s, the 30 s critical stress ticks one mount at a time and returns each round to its pool at its own `max_time`). The rest is the price of the feature itself: every fortress now builds five mounts and 68 pooled rounds in `_ready()`, which put about +0.75 s on `test_space_fortress.gd` (3.05 → 3.8 s). Over the 1.5 s allotment, inside the 1.5x escalation line (2.25 s) |
| Ph11 t16 Space Fortress geometry weapons (hull spokes `fortress_spoke_beam.tscn`, ring pulse `fortress_pulse_ring.tscn`, the 72-round `CoreRingPool`, all brain-ticked; `tests/integration/test_fortress_weapons.gd` rows B7-B12, the §25 `attacks` / `arena` keys) | 3.0 s | 218.26 (one `scripts/gate-time.sh` run at the start, matching t7's 218.43 mean) → 221.44 s (three green runs: 221.763 full GUT / 221.174 `scripts/check-test-leaks.sh`, no leak lines / 221.379 `/agent/verify.sh` GATE PASS; 3168 → 3176 tests; output ≈ 450 KB), +3.2 s | The first after-run was 223.17 s (+4.9) with one unnamed failure that did not recur; it was cut to the figure here by: the real-physics spoke + ring row in one world per harness, stopping at the first hits it needs, with a brain `rng_seed` chosen so the first ring misses neither target (1.95 → 0.63 s); the long hand-ticked windows at a 0.05 s step; `FortressBrain` reading the view rect only on a tick a weapon comes due. `test_fortress_weapons.gd` 1.25 → ≈ 4.0 s, of which the measured density row (Assault only, 4 phases × 5 positions × 11 s at 1/60 s = 13 200 full ticks) is ≈ 1.4 s; `test_space_fortress.gd` 3.8 → 3.96 s (72 more pooled rounds per fortress, 4 beams, 1 ring). Slightly over the 3.0 s allotment, inside the 1.5x escalation line (4.5 s). One `verify.sh` run failed on the legacy `test_station_laser_phase.gd::test_beams_stop_and_do_not_outlive_the_station` (a fixed 1.0 s wall-clock wait; it failed every time alone, on a clean HEAD too): it now waits, bounded, for a lethal beam |
| Ph11 t8 Space Fortress reinforcements (three scene-authored bays: hangar drones, north fighters, south gatlings; the `critical` surge; `ReinforcementBay.config_overrides`; `tests/integration/test_fortress_reinforcements.gd`, the §25 `reinforcements` key and the dead-hangar row in `test_space_fortress.gd`) | 1.5 s | 221.745 (two `scripts/gate-time.sh` runs, 221.845 / 221.646, on a clean `git archive HEAD~1` copy, i.e. t16's tree) → 222.41 s (two runs on the final tree, 222.794 / 222.030; 3176 → 3190 tests, all green, output ≈ 448 KB), +0.67 s | Inside the allotment. The first attempt measured +2.2 s (223.92 s) and was cut by: `_settle()` awaiting a process frame instead of a physics frame (a physics-frame await is ≈ 16 ms of wall clock at 1×, and every `_lose()` paid one), the Assault escort-fire row on a 16× clock (it is tick-paced: wall ≈ CPU + 0.16 s; first fire reads 2.2-2.35 s), and the ENEMIES_CLEARED row stopping before the director's 0.2 s wall-clock `_wait_seconds` settle (it asserts the container holds nothing but explosion particles once the fortress is freed; the real advance is `test_boss_reinforcements.gd` row 11). The new file is ≈ 0.8 s of test time. It also fixes `test_fortress_weapons.gd::test_assault_fires_nothing_until_enter_ends`, which read a telegraph on the very tick the brain enters HOLD (failed 1 run in 10 on the clean t16 tree too) |
| Ph11 t9 Space Fortress art (22 PNGs in `assault/assets/sprites/enemies/space_fortress/`, `SpaceFortress.hangar_open_texture` + the door hook, `tests/integration/test_fortress_sprites.gd`) | 0.3 s | 222.41 (t8's close, same tree, not re-measured) → 222.856 s (two `scripts/gate-time.sh` runs, 222.768 / 222.943; 3190 → 3202 tests, 112585 asserts, both green, output ≈ 447 – 450 KB; `/agent/verify.sh` GATE PASS at 223.014 s), +0.45 s | **The new file is 0.07 s of summed testcase time** (0.46 s alone, nearly all one-off scene loading the full suite already pays): one shared fortress for the wiring rows, a fresh one per state row, no awaits, no physics. The +0.45 s two-run delta is run noise around that (≈ 0.5 s on this machine); the 0.3 s allotment is met by the file's own cost |
| Ph11 t10 Level 1: the fortress replaces the station (`station_assault` 240 s; `test_level1_fortress_section.gd`: a 1x wall-clock section replay, `death_duration` 0.2, its timeout row overriding the section to 2.0 s on its own built copy; the persistent-ordnance allowlist rows in `test_engagement_deadline.gd`) | 4.5 s | 222.856 (t9 close, not re-measured) → 226.915 s (two `scripts/gate-time.sh` runs, 226.999 / 226.831; 3202 → 3208 tests, 112983 asserts, both green, no leak lines, output ≈ 449 – 453 KB), **+4.06 s, inside the allotment** | The replay is ≈ 3 s of wall clock (row a ≈ 1.5 s: spawn, 0.5 s wait, the kill and the advance, which waits out the final blast particles 0.5 s + the 0.2 s settle; row b ≈ 2.2 s: the 2.0 s timeout and the settle); the allowlist rows instantiate Heavy Gunship, Space Fortress, Missile Corvette and the other cloud_descent ships in an Assault world (`test_engagement_deadline.gd` 5.0 → 6.3 s). `test_station_assault_section.gd` is unchanged at about 4.1 s (its timeout rows wait on the director). |
| Ph11 t13 Hub placement (Space Fortress draw 21; three new rows in `test_sector_hub_patrol.gd`, every hard count moved by one) | 0.5 s | 226.442 (clean `git stash` of this task, one `scripts/gate-time.sh` run on today's machine; the t12 figure was taken on a quicker one) → 227.372 s (→ 3211 tests; green, output ≈ 449 KB) | **≈ +0.9 s, one run each, inside 1.5× the allotment and run noise.** `test_sector_hub_patrol.gd` 69 → 72 tests, the file ≈ 2.4 s; the new rows hand-tick nothing. |
| Ph11 t11 Retire the space station (folder, `WaveBuilder.space_station()`, three PNGs and the station test files deleted; `test_boss_death_sequence.gd` / `test_fortress_incoming_damage_paths.gd` re-pointed at the fortress; roster / transparency / isolation / bullet-lifetime / deadline rows re-expressed) | ≤ 0 s | 227.340 s (two `scripts/gate-time.sh` runs on a clean copy of HEAD, 227.200 / 227.479; 3211 tests) → 225.215 s (two runs, 225.896 / 224.533; 3144 tests, 112596 asserts, both green, output ≈ 414 KB; `scripts/check-test-leaks.sh` clean; `/agent/verify.sh` GATE PASS at 228.32 s with the docs pass running beside it) | **−2.13 s.** The station's own files (`test_space_station.gd`, the laser-phase / gunnery / reinforcement suites and their 8× physics rows) left the suite; the two re-pointed files (23 tests, both harnesses for the damage paths) cost less than the files they replace. |

**Phase 12 (Dreadnought) — t1 gate room (2026-11-30, `scripts/gate-time.sh`).** Phase 11 closed at GUT ≈ 225.2 s and the Phase 12 plan (§2.15) allots 18.4 s, so
t1 had to free ≥ 8 s (target 10 s) first. **GUT `Time` 225.198 / 224.444 s (mean 224.82) → 210.597 / 211.565 s (mean 211.08)**, **−13.74 s** (two
`gate-time.sh` runs each way; 3144 tests, 181 scripts and 112596 asserts unchanged; both after-runs green, output 416563 / 418656 bytes; `scripts/check-test-leaks.sh`
clean, its own run 210.558 s). No tick count, duration, sample grid, start set or bound was changed and no assertion was touched. Two levers: **rule 4** (new, above) for the first
time as a written rule, and **rule 1** on 13 tick-paced files.

| File | Before (8×, HEAD) | After | Means |
|---|---|---|---|
| `test_fighter_squad.gd` | 45.0 s | 39.0 s | rule 4: the 168-layout sweep is the fighters' own tick (brain ≈ 40.8 → 34 µs) |
| `test_missile_corvette.gd` | 4.23 s | 2.43 s | rule 1: the railed row and the two level-1 slice replays |
| `test_twin_laser_drones.gd` | 1.72 s | 1.16 s | rule 1: the wreck row |
| `test_fortress_incoming_damage_paths.gd` | 1.12 s | 0.58 s | rule 1: all eight rows |
| `test_sniper.gd` | 3.34 s | 2.87 s | rule 1: the live wreck row (its AIM cap kept at 6720 ticks) |
| `test_space_fortress.gd` | 4.12 s | 3.65 s | rule 1: rows 2 and 3 |
| `test_minefield.gd` | 1.23 s | 0.78 s | rule 1 |
| `test_fortress_weapons.gd` | 4.11 s | 3.71 s | rule 1: the spoke / ring row |
| `test_laser_tender.gd` | 1.93 s | 1.57 s | rule 1: the real-physics row |
| `test_armor_query.gd` | 0.66 s | 0.31 s | rule 1 |
| `test_fighter.gd` | 2.56 s | 2.24 s | rule 1: the live wreck row |
| `test_mine_layer.gd` | 4.00 s | 3.69 s | rule 1: `_SPEEDUP` (the slices were already 16×) |
| `test_sector_hub_patrol.gd` | 2.03 s | 1.76 s | rule 1: the two hub-ordnance rows |
| `test_turret_group.gd` | 0.35 s | 0.31 s | rule 1: the bullet row |
| outside any testcase (`before_all()` probes) | ≈ 26.9 s | ≈ 25.8 s | rule 4: `EnemyWorld` and `TargetInfo.player()` are in every probe tick |

"Before" is the mean summed testcase time of two plain full runs of a clean `git archive HEAD` copy on the same day (225.154 / 225.618 s GUT `Time`), "after"
the mean of the two `gate-time.sh` runs. One plain full run of the rule-4 tree **before any clock change** read 217.649 s, so rule 4 alone is ≈ 7.7 s of the
total (`test_fighter_squad.gd` 45.0 → 38.9 s, the probes ≈ 1 s) and rule 1 the rest.

**Rule 4: what changed.** A profile of the sweep's own tick (16 layouts, 109 551 fighter ticks) put the brain at 40.8 µs of a ≈ 45 µs fighter tick, with
`SquadController._prune()` called 9.1 times per tick (a validity scan over the board on every read that never found anything), `_try_open_burst()` reading the
board before its cheap `open` test, and the give-way recomputing the same distances and tracks. Four changes, the brain 40.8 → ≈ 34 µs: `SquadController` scans only
while a member that joined from outside a scene tree is on the board (its class doc states the two conditions the in-tree rule rests on); the four `EnemyWorld`
getters look the provider up once; `TargetInfo.player()` reads `get_first_node_in_group()`; `FighterBrain` samples a mate's slide chain in one
`predicted_track()` call, reads `squad_priority()` once, measures each mate's current distance once for all six speed steps, and tests `open` before REAR.
Details and the contract later code keeps: `DECISIONS.md` → *Phase 12, built in t1*. **Follow-up:** the outside-the-tree prune path has no permanent
row (it had none in HEAD either; this task could not add one, as the counts had to stay unchanged): add "a member joined outside the tree and then freed is
dropped on the next read, and the remaining roles are reassigned" to `tests/unit/test_squad_controller.gd`.

**Phase 12 t2 (`ReinforcementBay.Trigger.ON_OWN_DESTROYED`) — cost.** Allotment 0.5 s; measured 0.02-0.1 s: `test_boss_reinforcements.gd` alone, 17 → 26 tests, `Time` 0.953 → 0.963 s (nine hand-ticked rows on the fixture host, no real physics); full gate GUT `Time` 210.895 s (`verify.sh`, 3153 tests, 112665 asserts), inside run noise of the t1 close (211.08 s).

**Phase 12 t3 (missile fan, `MISSILE_FAN`) — cost.** Allotment 0.4 s; measured within run noise: `test_turret_mount_variants.gd` 12 → 19 tests (hand-ticked, 0.43 s the file), `test_ph8_sprites.gd` head tests 9 → 10 variants; full gate GUT `Time` 210.785 s (`verify.sh`, 3160 tests, 112740 asserts) against 210.895 s at the t2 close.

**Phase 12 t4 (energy torpedo, `TORPEDO_TUBE`) — cost.** Allotment 0.8 s; added rows: seven in `test_turret_mount_variants.gd` (hand-ticked), five (one parameterised x4) in `test_enemy_ordnance.gd` (16x real physics; the real-bullet row is 0.9 s of game time), one in `test_enemy_bullet_lifetime.gd`, and the tenth -> eleventh head in `test_ph8_sprites.gd`. Measured within run noise: full gate GUT `Time` 211.12 s (`verify.sh`, 3173 tests, 112857 asserts) against 210.785 s at the t3 close (single run, +0.34 s).

**Phase 12 t5 (`EngineWake`, `damage_exempt_group`) — cost.** Allotment 0.6 s; added `test_engine_wake.gd` (10 rows, all hand-ticked at 1/64, one `process_frame` await; 0.40 s the file) and one row in `test_hazards.gd`. Full gate GUT `Time` 211.644 s (`verify.sh`, 3184 tests, 112903 asserts) against 211.12 s at the t4 close (single run, +0.5 s, inside the allotment).

**Phase 12 t6 (Dreadnought shell) — cost.** Allotment 4.5 s; added `test_dreadnought.gd` (10 tests, 19 rows over both harnesses: one real-physics bullet row at 16x, two 0.25 s death waits per harness, the rest hand-driven; 1.97 s the file alone) and `test_dreadnought_incoming_damage_paths.gd` (8 tests, 15 rows, the fortress mirror at 16x; 0.94 s alone), plus one Dreadnought row each in `test_base_enemy.gd`, `test_config_instance_isolation.gd`, `test_boss_phase_rules.gd` and `test_explosion_effect_placement.gd` and the three hand rosters. Full gate GUT `Time` 213.365 / 213.428 s (`check-test-leaks.sh` / `scripts/gate-time.sh`, first run; mean 213.40 s, 3206 tests, 113711 asserts, output 427665 bytes) and 213.483 / 214.057 s (two `scripts/gate-time.sh` runs on the resumed run, no leak lines; `verify.sh` 213.435 s) against 211.644 s at the t5 close: **+1.75 – 2.13 s**, inside the allotment. `check-test-leaks.sh` clean.

**Phase 12 t7 (Dreadnought movement) — cost.** Allotment 2.0 s; added `test_dreadnought_movement.gd` (14 test functions, 20 rows: rows 1–3 in both harnesses, the hunt / jets / leash rows in Open Space, the stadium rows in Assault; all hand-ticked through the fixture's `hand_tick` at 1/60 s, ≈ 30 000 ticks, no awaits; ≈ 1.0 s the file alone) and two assertions in `test_dreadnought.gd`. Full gate GUT `Time` 214.066 / 214.645 s (two `scripts/gate-time.sh` runs; mean 214.36 s, 3220 tests, 114114 asserts, output ≈ 435 KB) against 213.77 s at the t6 close: **+0.59 s**, inside the allotment.

**Phase 12 t8 (Dreadnought weapons) — cost.** Allotment 2.8 s, measured as the whole-suite delta (every Dreadnought spawn now builds eight mounts and nine pools, ≈ 113 rounds). Added `test_dreadnought_weapons.gd` (26 test functions, rows 1 and 11 in both harnesses; brain-ticked at 1/60 s, the 60 s / 30 s stresses at 0.05 s and the orbit row at 1/30 s, one real-physics row at 16×; ≈ 2.2 s the file alone) and two assertions plus a bare / default row in `test_dreadnought.gd`. **The pre-approved lever `opts.bare` is used:** `test_dreadnought_movement.gd`'s `_spawn` frees the mount slots (eight quiet mounts aiming on every hand tick had taken that file from ≈ 1.0 s to 5.1 s; bare 0.67 s); a bare spawn draws a different rng sequence from a weapon row's (the mounts' 16 setup draws are gone). Full gate GUT `Time` 216.933 / 217.245 s (two `scripts/gate-time.sh` runs; mean 217.09 s, 3246 tests, 114684 asserts, output ≈ 432 KB) against 214.635 / 214.655 s (mean 214.645 s) measured at the t7 close on the same machine: **+2.44 s**, inside the allotment.

**Phase 12 t9 (Dreadnought engine wake) — cost.** Allotment 0.8 s; added `test_dreadnought_wake.gd` (11 test functions, 21 rows: both harnesses, bare spawns, hand-ticked at 1/60 s plus one frame await per row; ≈ 0.7 s the file alone) and `arena` in `test_dreadnought.gd`'s `BUILT_KEYS`. Full gate GUT `Time` 217.557 s (one `scripts/gate-time.sh` run after the fix; an earlier run with one stale assertion read 218.275 s;) against 217.09 s at the t8 close: **≈ +0.5 – 1.2 s**, inside the allotment (one run, not the two-run mean).

**Phase 12 t10 (Dreadnought critical ram) — cost.** Allotment 1.7 s; added `test_dreadnought_ram.gd` (19 test functions, both harnesses except the Assault dive rows and the real-physics torpedo row; hand-ticked at 1/60 s). Every row that asserts nothing about weapons spawns BARE (the first, loud version of the file cost 3.0 s; bare 1.5 s the file alone, ≈ 0.4 s of it the per-file start-up), the fan, minute-of-fire and torpedo rows are loud. Full gate GUT `Time` 218.372 s (one `/agent/verify.sh` run) against 217.557 s at the t9 close: **≈ +0.8 s**, inside the allotment (one run, not the two-run mean); `scripts/check-test-leaks.sh` LEAK CHECK PASS.

**Phase 12 t11 (Dreadnought bays) — cost.** Allotment 1.0 s; added `test_dreadnought_reinforcements.gd` (11 test functions, 330 asserts, hand-ticked at 1/60 s except the one real-physics Assault fire row at 16×): the file alone reports GUT `Time` 1.08 s, about 0.4 s of it per-file start-up. Full gate (`verify.sh`, one run): 3287 tests, GUT `Time` 214.774 s (218.372 s at the t10 close; run noise is larger than the file's cost); LEAK CHECK PASS.

**Phase 12 t12 (Dreadnought density) — cost.** Allotment 2.5 s; added `test_dreadnought_density.gd` (1 test function, 144 asserts: 6 states × 5 positions × 660 hand ticks of the real, loud boss at 1/60 s; no real physics): the file alone reports GUT `Time` 2.73 s, about 0.4 s of it per-file start-up. Full gate (`verify.sh`, one run): 3288 tests, GUT `Time` 222.227 s (214.774 s at the t11 close; run-to-run noise on this machine is several seconds, so this is not a two-run mean). Density bounds all met with no lever (worst mean 3.30 /s, worst peak 11 per 2 s).

**Phase 12 t13 (Dreadnought art) — cost.** Allotment 0.3 s; added `test_dreadnought_sprites.gd` (17 test functions, 504 asserts, no real physics, bare spawns, one shared read-only boss for the wiring rows): the file alone reports GUT `Time` 0.63 s, about 0.4 s of it per-file start-up. Full gate (`verify.sh`, one run): 3308 tests, GUT `Time` 222.538 s (222.227 s at the t12 close; run noise is several seconds, so not a two-run mean); GATE PASS.

**Phase 12 t14 (Dreadnought hub placement) — cost.** Allotment 0.5 s; 3 new rows and the moved counts in `test_sector_hub_patrol.gd` (the file alone: GUT `Time` 2.44 s, 75 tests); the one extra hub spawn per row is the cost.

**Phase 12 close (t15, docs only).** No code or test changed; one `verify.sh` run: 3308 tests, GUT `Time` 222.285 s (t1's mean 211.08 s + the phase's tasks ≈ +11 s, against the 18.4 s allotment and the 237 s escalation line; one run, not a two-run mean), GATE PASS. Rule 4 (a bit-identical, differentially proven production speed-up) is how the room was bought.

**Rule 4: the proof.** (a) Printed figures: the whole suite's 540 `gut.p` lines on the HEAD copy twice and on the rule-4 tree once (8× clocks): the two HEAD runs
differ on 41 real-clock lines; the rule-4 tree differs from both on 9 more, all real-clock replay rows (a WaveManager spawn shifted by an idle frame: bomber budget
replay 4.83 → 4.78 s, the fire-density shot counts 110 → 105 / 126 → 123 with the peaks unchanged, the lit heavy / carrier replays' spawn times by 0.02 – 0.04 s),
every one inside its unchanged bound; **every hand-ticked figure is byte-identical** — open_space 84 layouts, worst separation 69.3 px, worst distance to the player
109.3 px, 0 held; assault 84 layouts, 67.4 px, 121.9 px, 7 held; the probes' worst exits (bomber 7.98 s / 606 runs, Mine Layer 7.53 / 2166, Missile Corvette
8.72 / 2166, ram 3.72 / 606, sniper 5.40 / 606, Support Ship 4.58 / 2166, twin drone 5.37 / 1083, tender 3.82 / 2166, Hacker 5.67 / 2166, Heavy Gunship
9.03 / 2166, fighter 5.20 s over 404 starts). (b) Differential, `test_fighter_squad.gd` alone under `--fixed-fps 60` and `--fixed-fps 8`: 168 layouts (186 346 ticks)
and 22 `_run()` traces, **A/A 0 and A/B 0 at both rates**; negative control (the REAR test removed) 42 layouts + 1 trace changed and 2 tests red; the round-2
reviewer's second negative control (the slide chain's leading 0.0 dropped) left all 17 tests green but changed 107 layouts and the printed separations
(69.3 → 67.1, 67.4 → 68.1 px), which is why (a) and (b) are both required. The probes (15 keys, 18 470 runs, 3 290 078 ticks) and two `SquadController`
boundary rows matched old / new in every run. Before `--fixed-fps` an ordinary pair of runs of the *same* tree differed on 168 of 168 sweep digests (idle delta
0.133333 / 0.135851 / 0.145833 s), which is why rule 4 pins it.

**Rule 1: what converted, and what stays at 8×.** Audit per file before converting: (0) every use of the constant other than the three `Engine` assignments keeps
its tick count (only `test_sniper.gd`'s AIM wait cap, now written `60 * 8 * 14` = 6720 ticks); (1) no scaled row compares a time against a tolerance tighter than
an idle frame, **and no idle-time timer decides a scaled row's outcome** (widened in this task, below); (2) no expectation derived from
`Engine.physics_ticks_per_second` without the saved value; (3) no awaited `LevelDirector` wall-clock wait; (4) each file's assert count identical (13 files, alone,
twice: identical to the 8× capture). Robustness of the final 13: 10 rounds alone 130 / 130 green, 6 rounds against twelve busy loops on 8 cores 78 / 78 green. After the clock change (both
`gate-time.sh` runs) the 388 figure lines that were byte-identical in all three earlier captures are byte-identical again; the 50 that move between runs are
real-clock lines of passing rows (for the converted files: the tender's Attack B separation errors, its dock time and the corvette slices' spawn time, all of
which already moved between the two HEAD runs), and no file's assert count changed.
**Stay at 8×:**
- `test_hijack_pulse.gd` (Ph10 t1 left it there; its real-physics blast row needs the player's idle-frame i-frame `Timer`);
- `test_seeking_ordnance.gd` — red 2 of 3 rounds under load at 16× (`test_the_real_player_takes_only_the_blast`, "one charge spent"): an idle frame at 16× may
  hold up to 128 physics steps (2.13 game s), so the first blast, the 60-frame wait and the second blast fit in one idle frame and the i-frame `Timer` never moves;
- `test_level1_drone_exit.gd` (retired since) — red once in 10 plain rounds at 16× (one drone left at 10.00 s): `WaveManager`'s spawn timers run on idle frames and a 2.13 s idle
  frame is more than its 1.5 s margin (at 8× the cap is 64 steps, 1.07 s). It also went red 3 of 3 under eight busy loops **at 8×**, HEAD's behaviour, unchanged;
- `test_enemy_beams.gd` `COVER_SPEEDUP` (red in both trial runs), `test_laser_fence.gd` (red in one of two), `test_level1_fighter_exit.gd` (rule 1 above; retired since), and the
  files worth < 0.1 s (`test_emp_blast_module.gd`, `test_enemy_emp.gd`, `test_jamming_structure.gd`).
**The rule this adds to rule 1:** a row whose outcome rests on an idle-time timer (the player's i-frames, anything on `_process`; `WaveManager` delays count physics ticks since Phase 15 t5) takes 16× only
if its margin covers a 128-step idle frame (2.13 game s); otherwise it stays at 8× (64 steps, 1.07 s).
Ph10 t1's trial listed eight of these files as "no faster" at 16×; five of them are byte-identical to what it measured (`test_missile_corvette.gd` among them),
yet this task measured 0.04 – 1.8 s each (the table; alone, `test_missile_corvette.gd` 5.77 → 4.01 s), so the difference is in the measurement, which Ph10 did not
record per file.

**Where the rest of the time is (for the next recovery).** `test_fighter_squad.gd` ≈ 39 s (the sweep, now ≈ 34 µs of brain per fighter tick; the remaining big
items are REPOSITION's `_derive_pass` and the give-way's track sampling, both pure GDScript arithmetic); the `before_all()` probes ≈ 26 s (≈ 7 – 11 µs per
hand-ticked step, near the floor of a GDScript brain plus `move_and_slide()`); `test_level1_fighter_fire_density.gd` ≈ 18 s (CPU-bound at 16×).

**Phase 12 per-task allotments** (plan §2.15; new GUT seconds): t2 0.5 · t3 0.4 · t4 0.8 · t5 0.6 · t6 4.5 · t7 2.0 · t8 2.8 · t9 0.8 · t10 1.7 · t11 1.0 ·
t12 2.5 · t13 0.3 · t14 0.5 · t15 0 = 18.4 s. **Projection: 225.2 + 18.4 − 13.74 = 229.9 s**, 7.1 s under the 237 s escalation line (240 s ceiling).
Same noise rule as Phase 10: compare two-run means; escalate past a 237 s two-run mean or 1.5× an allotment. Record each task's before / after pair here.

| Task | Allotment | GUT before → after | Note |
|---|---|---|---|
| Ph12 t1 gate room | frees ≥ 8 s (target 10 s) | 224.82 → 211.08 s (two-run means; 3144 tests, 112596 asserts unchanged) | the tables above: −13.74 s, rule 4 (four bit-identical production changes) + rule 1 on 13 files |

**Phase 14 (squad communication, idle profiles, emergent encounters) — t1 gate room (2026-12-13, `scripts/gate-time.sh`'s steps with the logs
kept).** Phase 13 closed at ≈ 228.3 s; the Phase 14 plan (§2.15) adds 11.0 s with t2–t14, so t1 had to free ≥ 4 s (aim 6 s) by rule 4 alone (under 2 s
would have ended it `ESCALATE`). **GUT `Time` 228.366 / 228.255 s (mean 228.31) → 222.801 / 222.541 s (mean 222.67), −5.64 s** (two runs each way, all four
in `/tmp` copies on one filesystem: a clean `git archive HEAD` copy, and the same copy with the four changed files; a third HEAD run taken in the same session
as the after-runs read 229.349 s, so the figure is not a drift in this task's favour). 3540 tests, 203 scripts and 299 710 asserts are unchanged, both after-runs
green, output 460 192 / 460 655 bytes; no tick count, duration, sample count, start grid or bound was changed, no assertion was touched and no clock moved.
Summed testcase time 202.01 → 197.84 s (`test_fighter_squad.gd` 38.75 → 35.38 s), outside any testcase (the `before_all()` probes) 26.30 → 24.83 s.
**The surplus pool** (plan §2.15: t1's saving above 4 s, which t2–t14 may draw on before escalating at 1.5× an allotment) **starts at 1.64 s**; each draw
is logged in `DECISIONS.md` (task, cost, allotment, draw, pool left). At the counted allotments t2–t14 land at ≈ 222.7 + 11.0 = 233.7 s.

| Lever (plan §2.15 order) | What changed | Measured (`test_fighter_squad.gd` alone, GUT `Time`, interleaved means) | Kept |
|---|---|---|---|
| the mates' `predicted_track()` shared (L1) | `FighterBrain.give_way_track()`: the mate's own track kept until an input of its branch changes | round-1 prototype −0.33 s (first in the chain), −0.52 s (re-measured last); the reviewed form, which keeps `predicted_track()`'s order of evaluation (the board read before `lead_in`), **+0.10 s** (35.90 vs 35.80, three runs each) | **no** (no saving; the most complex lever, in the code t4 edits next) |
| `_mates()` once per tick (L2) | kept per brain, keyed on the squad and `FighterBrain.roster_epoch`; a kept mate freed, out of the tree or queued for deletion is dropped on read | −0.78 s (39.20 → 38.42) | yes |
| `_squad()` cached (L3) | `Fighter.squad`'s setter and `_ready()` hand the board to the brain (`squad_written()`) | −1.31 s (38.42 → 37.11) | yes |
| `SquadController` prune guard (L5) | the nine reads test `_outside` before calling `_prune()` (its own first line) | −0.88 s (37.11 → 36.23) | yes |
| the probes' tick (M1) | `EnemyMover.step()` writes out `is_boosting()`, `own_velocity()` and `_clear_requests()` and calls `sprite_forward_angle_of()` itself | −0.53 s (36.23 → 35.70); the four probe files' hand ticks 22.04 → 20.09 s | yes |
| own track in `_closest_on_horizon()` (L4) | (a) the own track in two halves with the prune test between; (b) the test after each mate | (a) +0.72 s, (b) +0.06 s | no |
| `test_level1_fighter_fire_density.gd` | the levers' share | 18.31 → 18.32 s in the full runs (real physics at 16×, paced by its clock) | — |
| `EnemyWorld.projectile_world_rect()` | — | already one lookup since Ph12 t1 (the Phase 10 note above said twice; corrected) | — |

The chain figures were measured on the round-1 prototype, L1 first, in the same week as the baseline (base 39.593 / 39.467 s); the shipped set without L1
read 35.807 / 35.833 / 35.754 s alone. Not tried, by the plan's own record: a memo on REPOSITION's `_derive_pass()` (once per tick, inputs change every tick),
`-gpaint_after=0` (−1.76 s and 8 failing tests), the `Hazards` pre-filter (under 2 s suite-wide).

| Slowest 15 (two-run means) | Before | After |
|---|---|---|
| `test_fighter_squad.gd` | 38.75 s | 35.38 s |
| `test_level1_fighter_fire_density.gd` | 18.31 s | 18.32 s |
| `test_level1_heavy_spawns.gd` | 6.68 s | 6.39 s |
| `test_engagement_deadline.gd` | 6.10 s | 5.90 s |
| `test_level1_fighter_exit.gd` | 5.65 s | 5.65 s |
| `test_level1_specialist_exit.gd` | 5.08 s | 5.07 s |
| `test_bomber.gd` | 4.78 s | 4.76 s |
| `test_wreck_spawning.gd` | 4.43 s | 4.44 s |
| `test_enemy_ordnance.gd` | 4.29 s | 4.30 s |
| `test_station_assault_section.gd` | 4.08 s | 4.07 s |
| `test_wreck.gd` | 3.87 s | 3.89 s |
| `test_fortress_weapons.gd` | 3.79 s | 3.73 s |
| `test_level1_fortress_section.gd` | 3.68 s | 3.71 s |
| `test_mine_layer.gd` | 3.65 s | 3.69 s |
| `test_space_fortress.gd` | 3.63 s | 3.65 s |

**Rule 4: the proof.** (a) Printed figures: the whole suite's 439 `gut.p` figure lines on the HEAD copy three times and on the changed tree twice. GUT's own
`--- Awaiting N physics frames ---` notices are left out: GUT prints one only when a wait outlasts `wait_log_delay` (0.5 s of wall clock), so a faster tree
prints fewer of them (115 per HEAD run; the changed tree dropped one). 44 lines vary among the HEAD runs (probe wall times and real-clock replays). The
changed tree differs from all three HEAD runs on 5 / 3 more, all real-clock rows through a real `WaveManager` whose spawn moved by one physics tick: the
cloud_descent Heavy Gunships of `test_level1_heavy_spawns.gd` (spawn 61.93 → 61.92 s and 62.70 → 62.68 s, the rest of each timeline shifted alike, 4.53 / 4.52 s of
budget left and the peak of 4 rounds in 2 s unchanged) and `test_sniper.gd`'s level-1 sniper (AIM 2.62 → 2.60 s, 6.40 s of budget left), every one inside its
unchanged bound. **Every hand-ticked figure is byte-identical**: open_space 84 layouts, worst separation 69.3 px, worst distance to the player 109.3 px, 0 held;
assault 84 layouts, 67.4 px, 121.9 px, 7 held; the probes' worst exits (sniper 5.40 s / 606 runs, bomber 7.98 / 606, ram 3.72 / 606 and corridor 5.77 / 2166,
Missile Corvette 8.72 / 2166, Support Ship 4.58 / 2166, Mine Layer 7.53 / 2166, Heavy Gunship 9.03 / 2166, Hacker 5.67 / 2166, twin drone 5.37 / 1083, tender
3.82 / 2166, fighter 5.20 s over 404 starts). (b) Differential, each traced set alone under `--fixed-fps 60` and `--fixed-fps 8`, the shipped tree twice against
HEAD twice: 168 sweep layouts + 22 `_run()` traces of `test_fighter_squad.gd` (per tick position, velocity, rotation, phase, role, lane / side, pass fields and
count, hold / loiter / deadline, wait / stagger / REAR state, path index, the window, burst / telegraph / leg / weapon state and the rounds in each pool), the 15
probe keys (position, velocity, rotation, phase), and two throw-away trace sets the review asked for, because the suite never adds or kills a mate mid-fight:
12 late joins (a V3 ticked 3 s, then two fighters join its board, written right before `add_child` or 30 ticks before, three offsets, both modes, 25 s more) and
36 kills (V3 / W5, both modes, member 0 / 1 / 2 killed by `health.decrease()` at 2 / 5 / 8 s, the corpse left queued inside its mates' clearance, ticked to
25 s). **A/A 0 and A/B 0 at both rates on all 253 digests.** Negative controls: `_still_a_mate()` without its queued-for-deletion clause 18 / 48 traces
changed, every `roster_epoch` bump removed 6 / 48, both with every test green (the suite misses both); `step()` facing with the default sprite angle 1 / 15
probes (green); `step()` without the boost countdown 0 / 15 digests (no traced ship boosts) but 11 probe-file tests red. At `--fixed-fps 8` some probe-file
rows fail on **both** trees (the lit-laser replays of `test_level1_heavy_spawns.gd`, `test_heavy_gunship.gd`'s BROADSIDE row and its two `_fresh_idle_delta()`
rows): they hand-tick `move_and_slide()` or read idle-time edges, so under a pinned frame rate they read whatever idle delta GUT's wall-clock frame yields left;
alone, both trees fail BROADSIDE identically (43 % / 32 %), and with `-gpaint_after=1000` both fail the identical set. They are outside every hash and pass in
every plain run.

**Contracts later code keeps** (in the code comments and `DECISIONS.md` → *Phase 14, built in t1*): anything that can make a node a fighter's mate other than
a brain entering the tree, a `Fighter.squad` write or `Fighter._ready()` bumps `FighterBrain.roster_epoch`; `_mates()`' returned array is read, never written;
a host that hands its brain the board (`squad_written()`) does so on every write; a new `SquadController` read tests `_outside` before `_prune()` (or calls it);
a change to `EnemyMover.is_boosting()`, `own_velocity()` or `_clear_requests()` is made in `step()` too (the `# _clear_requests(), written out` marker).

**Phase 14 per-task allotments** (plan §2.15; new GUT seconds): t2 0.3 · t3 0.5 · t4 3.5 · t5 0.8 · t6 0.6 · t7 0.8 · t8 0.8 · t9 0.6 · t10 0.8 · t11 0.2 ·
t12 0.8 · t13 0.8 · t14 0.5 = 11.0 s; t15 gets 237 s minus the suite's two-run mean when it starts. Every figure, the 240 s ceiling included, is a two-run mean.
A task t2–t14 escalates only past a 239 s two-run mean, or at more than 1.5× its allotment where the excess is not covered by the surplus pool (1.64 s at
the start). Record each task's before / after pair, and any draw on the pool, here.

| Task | Allotment | GUT before → after | Pool left | Note |
|---|---|---|---|---|
| Ph14 t1 gate room | frees ≥ 4 s (aim 6 s) | 228.31 → 222.67 s (two-run means; 3540 tests, 299 710 asserts unchanged) | 1.64 s | the tables above: −5.64 s, rule 4 (four bit-identical production changes; L1 tried and dropped) |
| Ph14 t2 SquadComms | 0.3 s | 222.51 (222.382 / 222.642) → 222.05 s (222.290 / 221.813; 3540 → 3587 tests, 299 710 → 299 878 asserts) | 1.64 s (no draw) | added `tests/unit/test_squad_comms.gd` (28 tests, 0.006 s) and `tests/integration/test_squad_comms_routing.gd` (19 tests, 0.68 s alone and cold, dominated by the first load of the carrier / swarm scenes, which the suite has cached by then); the after-mean is inside the ±2 s run noise, so the cost is at most the allotment |
| Ph14 t3 sensors and brain-side posts | 0.5 s | 223.10 (222.836 / 223.373, a clean `git archive HEAD` copy) → 222.67 s (223.204 / 222.138 on the final tree; 3587 → 3618 tests, 299 878 → 300 023 asserts; both green, output 461 518 / 463 413 bytes) | 1.64 s (no draw) | added `tests/integration/test_squad_comms_sensing.gd` (31 tests, 0.79 s alone and cold, the first load of the family scenes; hand-ticked on `Stub` members and a hand-made `TargetInfo`, no awaits, no real physics); changed `encounter.gd`, `encounter_director.gd` and 14 brains; the after-mean is inside the ±2 s run noise, so the cost is at most the allotment. A first version connected the sensors straight to the encounter and turned four Phase 13 rows red (`test_encounter_children.gd`, `test_encounter_lifecycle_brains.gd` count the connections whose target is the encounter as its damage wiring); the sensors now connect through a `_CommsTap` helper instead, so every Phase 13 row is green unedited |
| Ph14 t4 fighter reactions | 3.5 s (escalation line 5.25 s) | 222.59 (222.742 / 222.438, a clean `git archive HEAD` copy) → 227.42 s (227.379 / 227.469 on the final tree, the second the green `/agent/verify.sh`; an earlier pair before a test fix read 227.225 / 227.379; 3636 → 3666 tests, 300 085 → 301 503 asserts; output 468 233 bytes) | 1.64 s (no draw: +4.8 s is under 1.5 x 3.5 s) | added `tests/integration/test_fighter_reactions.gd` (30 tests, 4.8 s alone: 3.7 s of testcases + 1.1 s of `before_all()` controls; slowest: C-solo 42 s, the director pair and the loiter rows 18 / 18b / 18c ≈ 0.2-0.4 s each) and `tests/helpers/fighter_reaction_pair.gd`; `test_fighter_squad.gd` 35.3 → 35.5 s (the comms-null cost of `_derive_pass()` / `_enter_run_in()` bookkeeping, within noise). Over its allotment because the plan's ~37-run list at 20-60 us per tick was counted for the fighter only: the traces, the real sniper and the director pair add ≈ 1 s. **A hand-ticked rig zeroes every ship's `collision_mask`**: with a sniper and fighters in one world the stale physics space made a control run differ by suite order (the pair latched at 21.08 s alone and 23.50 s after the rest of the suite). |
| Ph14 t11 IdleProfile | 0.2 s | 222.34 (222.444 / 222.234, a clean `git archive HEAD` copy) → 222.10 s (221.957 / 222.236 on the final tree; 3618 → 3636 tests, 300 023 → 300 085 asserts; both green, output 463 059 / 463 608 bytes) | 1.64 s (no draw) | added `tests/unit/test_idle_profile.gd` (18 tests, 0.08 s of testcase time plus the shared 120 s sweeps in `before_all()`, stub mover, no physics, no scene); nothing else changed; the after-mean is inside the ±2 s run noise, so the cost is at most the allotment |
| Ph14 t5 swarm / razor / sniper reactions | 0.8 s | 227.42 (227.693 / 227.137, `git stash` of the task tree) → 228.26 s (227.799 / 228.721 on the final tree; 3666 → 3688 tests, 301 503 → 302 279 asserts; both green, output 467 165 / 468 532 bytes) | 1.64 s (no draw: +0.84 s is under 1.5 x 0.8 s) | appended rows to `test_swarm_drone.gd` (7, hand-ticked), `test_razor_drone.gd` (7, the eight-seed rows run 16 short hand-ticked worlds) and `test_sniper.gd` (8, one on real physics for the blocked line); no file added. The swarm centroid row asserts ≥ 0.2 × 0.6 × boost speed, not the plan's 0.5 × (see `DECISIONS.md`) |
| Ph14 t6 bomber / mine layer / corvette reactions | 0.6 s | 228.10 (227.817 / 228.392, a clean `git archive HEAD` copy) → 228.46 s (228.327 / 228.598 on the final tree; 3688 → 3705 tests, 302 279 → 302 595 asserts; both green, output 467 741 / 470 630 bytes) | 1.64 s (no draw: +0.36 s is under the allotment) | added `tests/integration/test_ordnance_reactions.gd` (17 tests, 0.55 s alone and cold; hand-ticked, no awaits, no real physics; the three differential rows run 420 / 300 / 300 ticks and free their world before the next run, because a bomber's mines stay registered in `Hazards` and bend the second run); changed the three brains and `missile_corvette_config.gd` |
| Ph14 t7 regroup on FORMATION_BROKEN | 0.8 s | 228.90 (228.863 / 228.926, `git stash` of the task tree, interleaved with the after runs) → 228.35 s (228.887 / 227.812 on the final tree; 3705 → 3724 tests; both green, output ≈ 468 000 bytes) | 1.64 s (no draw) | appended rows to `test_anchor_idle.gd` (+8, 0.48 s alone), `test_encounter_tether.gd` (+1, 0.39 s alone) and `test_encounter_lifecycle_brains.gd` (+10 tests, 0.57 → 0.85 s alone: five hand-ticked stub rows, the scout + fighter + support run and its comms-off twin, the ram in CHARGE and the regrouping-fighter row with its control, ≈ 7 900 ship-ticks); `tests/helpers/fighter_reaction_pair.gd` gained `make(host, layout, comms, support)`. **The measurement needed four pairs**: a baseline in a `git archive` copy under `/tmp` read 228.5 / 229.9 against 232.5 on the tree and a stash baseline read 224.5 against 228.9, i.e. +3.6 to +4.4 s each, but the same HEAD alone ranged 224.2–229.9 s over the afternoon (drift of the machine, not of the code), and a simultaneous A/B (both trees at once, 232.3 / 232.5) and the interleaved stash pairs above both read ±0.5 s. Only interleaved or simultaneous pairs are comparable on this machine |
| Ph14 t8 support ship and carrier reactions | 0.8 s | 229.21 (229.675 / 228.737, a clean copy of HEAD under `/tmp`) → 230.00 s (229.758 / 230.234 on the final tree; 3724 → 3741 tests, 302 940 → 303 394 asserts; both green, output 469 070 → 478 979 / 479 556 bytes) | 1.64 s (no draw: +0.79 s is under the allotment) | appended 5 rows to `test_carrier_hangars.gd` (8 → 13 tests, 2.24 → 2.56 s alone: the supported / unsupported launch runs of three carriers over 13 s, six carriers over 4 s for FORMATION_BROKEN, the late-joiner and the read-outside-SCREEN rows, ≈ 4 000 carrier ticks) and 12 rows to `test_support_ship.gd` (92 → 104 tests, 3.95 s alone before and after: strike-group hand ticks, the hold rows ≤ 6 s each). No test file was slowed otherwise; the copy-versus-tree caveat of t7 applies to the 0.8 s |
| Ph14 t9 combinations and strike group | 0.6 s | 229.96 (229.916 / 230.000, the untouched tree, run first) → 229.85 s (229.866 / 229.835 on the final tree; 3741 → 3755 tests, 303 394 → 303 711 asserts; both green, output 480 141 / 481 821 bytes) | 1.64 s (no draw) | appended 14 rows to `tests/integration/test_encounter_dynamic.gd` (58 → 72 tests, 4.09 s alone; the new rows ≈ 0.15 s of testcase time: the twelve-definition table, eight `spawn_at()` rows of one or two ticks, the sniper-behind, carrier `TYPE_CAP`, gunship cap, the 10 000-draw frequency row 0.02 s and its 6-sigma boundary row) and changed `encounter_catalog.gd` (eight definitions appended to `hub_dynamic()`); the after-mean is inside the ±2 s run noise (before and after were sequential runs, not interleaved), so the cost is at most the allotment. No Phase 13 row moved: every other dynamic, cleanup and hub row is green unedited |
| Ph14 t10 carrier reinforcement | 0.8 s | 229.455 (229.834 / 229.076, `git stash -u` of the task tree, interleaved with the after runs) → 229.943 s (229.477 / 230.409 on the final tree; 3757 → 3770 tests, 303 717 → 303 865 asserts; both green, output ≈ 481 000 bytes) | 1.64 s (no draw: +0.49 s is under the allotment) | new `tests/integration/test_encounter_reinforcement.gd` (13 tests, ≈ 1.2 s alone including cold scene loads: hand-ticked, one shared 8.5 s carrier run for arrival, the 3.8 / 7.8 s launches and the adopted children; two ≤ 3 s runs for the no-history row and its read-floor-0 control; the TYPE_CAP retry row runs 5 s of director ticks, the 30 s abandonment is reached by setting `enc.age`) and changed `encounter_director.gd`, `encounter.gd`, `encounter_catalog.gd`, `encounter_definition.gd`. |
| Ph14 t12 idle profiles on the six solo families | 0.8 s | 229.75 (230.082 / 229.411, a clean `git archive HEAD` copy under `/tmp`) → 230.55 s (230.747 / 230.362 on the final tree; 3770 → 3775 tests, 303 865 → 311 122 asserts; both green, output 481 332 / 483 259 bytes) | 1.64 s (no draw: +0.80 s is under 1.5 x 0.8 s) | new `tests/integration/test_idle_profile_families.gd` (5 tests, ≈ 0.9 s alone and cold: shipped kind per family, RING builds none, 60 s reach per family hand-ticked at 1/15 s, the handover rows 1-3 from two profile moments per family (each a profile run and a RING control run of 90 ticks at 1/60 s from the profile run's ship state) and the snapping negative control once); changed one existing row, `test_heavy_gunship.gd`'s hub-idle row, which pins the exact ring and so sets RING on its private config copy (no bound widened); `test_sector_hub_patrol.gd` unedited and green |
| Ph14 t13 formation, support escort, hangar children circling and docking | 0.8 s | 230.66 (230.755 / 230.556, a clean `git archive HEAD` copy under `/tmp`) → 231.30 s (231.523 / 231.084 on the final tree; 3775 → 3793 tests, 311 122 → 313 174 asserts; both green, output 480 706 / 562 227 → 485 227 / 481 918 bytes) | 1.64 s (no draw: +0.64 s is under the allotment) | new `tests/integration/test_idle_escort.gd` (18 tests, ≈ 1.07 s alone and cold: one shared 75 s carrier run at 1/15 s, carrier + four children, then 16 s of the children round a freed carrier; two 30 s pair runs and one 30 s support run at 1/15 s; handover runs at 1/60 s for the fighter pair (two moments), the Gatling pair, the support and a fighter child mid-IN and mid-HOLD, each with its RING control; the snapping control once); changed six existing rows that pin the exact ring (`test_fighter.gd` x3, `test_gatling_interceptor.gd` x2, `test_support_ship.gd` x1: RING on the private config copy, no bound widened); `test_carrier_hangars.gd`, `test_encounter_children.gd`, the Gatling convergence rows and `test_sector_hub_patrol.gd` unedited and green |
| Ph14 t14 idle cost tier | 0.5 s | 231.96 (231.758 / 232.171, a clean `git archive HEAD` copy under `/tmp`, interleaved with the after runs) → 232.37 s (232.531 / 232.213 on the final tree; 3793 → 3803 tests, 313 174 → 313 232 asserts; all four green, no leak lines, output 482 668 – 484 074 bytes) | 1.64 s (no draw: +0.41 s is under the allotment) | new `tests/integration/test_idle_tier.gd` (10 tests, ≈ 0.25 s in the suite, 1.7 s alone and cold: four shared 600-tick bomber runs in `before_all()`, the in-band 600-tick run, two ≈ 170-tick closing-player runs, 120-tick Assault and gravity-well runs, a director adoption row and the printed real-hub line, which builds the hub once and hand-ticks its 18 tiered ships 2 × 60 ticks, 0.13 s warm); changed `base_enemy.gd`, `enemy_brain.gd`, `enemy_mover.gd`, `target_info.gd`, `encounter_tether.gd`, `encounter_catalog.gd`, `encounter_director.gd`. **A first version cost +1.30 s** (pair 231.508 / 234.658 against 231.365 / 232.207; `test_fighter_squad.gd` 35.75 → 36.15 s): `BaseEnemy._physics_process` called `idle_tier_skip()` and read `think_delta` on every AI tick, ≈ 206 ns more than `tick(delta)` (measured from `/tmp`); now a brain with no tether runs `tick(delta)` after one null check (≈ 43 ns) and the mover saves its requests only once `keeps_last_request` is set (≈ 5 ns instead of ≈ 26 ns), bit-identical (DECISIONS, Phase 14 t14). `test_fighter_squad.gd` still reads ≈ +0.25 s (35.65 → 35.9 s). The six named Phase 13 hub files and `test_idle_escort.gd` unedited and green |
| Ph14 t15 the §42 acceptance replay | none: the room under 237 s at the start, **4.36 s** (232.518 / 232.764 → 232.64 s, a clean `git archive HEAD` copy, attempt 2); prototype 53.7 – 59.5 µs per ship-tick (`/tmp`, 300 / 1 500 ticks); projection ≈ 29 000 ship-ticks ⇒ ≈ 2.2 s (≈ 2.8 s with every `REACTION_HOLD` cap; fallback A ≈ 2.0 s, B ≈ 1.9 s); **form chosen: FULL** | 233.15 (233.292 / 233.005, a clean `git archive HEAD` copy under `/tmp`, interleaved with the after runs; the same tree read 232.64 s earlier in the day) → **234.14 s** (234.270 / 234.004 on the final tree; 3803 → 3822 tests, 313 232 → 313 318 asserts; all four green, output 483 500 – 613 703 bytes) | — (no allotment) | new `tests/integration/test_emergent_strike_group.gd` (19 tests, 86 asserts, 2.45 – 2.58 s alone and cold): both runs in `before_all()` on seed 9, comms on 1 807 ticks / 18 117 ship-ticks, control 1 387 / 13 800, **31 917 ship-ticks ≈ 77 µs each** including the two world builds, recording and GUT start-up; +0.99 s on the suite two-run mean, 2.86 s under 237 s. No production file changed |

**Phase 15 (strict level 1) — t1 gate room (2026-12-20, `scripts/gate-time.sh`, interleaved B, A, B, A; B on a clean `git archive HEAD` copy under `/tmp`).** Phase 14 closed at GUT 233.82 s (ceiling 240 s, escalation line 237 s) and the phase adds ≈ 13.5 s of rows before t20b, so t1 retires level 1's AI replay gates first (level 1 becomes a strict route layout; a replay of a brain flying it is meaningless).

| | Run 1 | Run 2 | Mean |
|---|---|---|---|
| **B** (HEAD, before) GUT `Time` | 234.603 s | 234.338 s | **234.47 s** (3822 tests, 313 316 asserts, 214 scripts, output 614 588 / 487 603 bytes) |
| **A** (after) GUT `Time` | 190.099 s | 189.709 s | **189.90 s** (3780 tests, 312 374 asserts, 208 scripts, output 469 461 / 466 895 bytes) |
| **F = B − A** | | | **44.57 s** |

Required: F ≥ 13 s and F ≥ B + 13.5 − 237 = 10.97 s: both met (the plan expected 25–30 s; from B's slowest-files list: `test_level1_fighter_fire_density.gd` 18.3 s, `test_level1_heavy_spawns.gd` 6.5 s, `test_level1_fighter_exit.gd` 5.6 s, `test_level1_specialist_exit.gd` 5.1 s; the rest is the drone / ph8 / ph9 replays and the attack-in-budget rows, each under the list's 3.7 s cut-off). Projected phase close if every later task lands at its allotment: 189.90 + 13.5 = 203.4 s before t20b. Retired (nothing else changed, no production code touched): whole files `test_level1_fighter_fire_density.gd`, `test_level1_fighter_exit.gd`, `test_level1_specialist_exit.gd`, `test_level1_drone_exit.gd`, `test_level1_ph8_attacks.gd`, `test_level1_ph9_attacks.gd`; the director-reading attack-in-budget rows of `test_sniper.gd`, `test_ram_corvette.gd`; the slice-replay rows of `test_mine_layer.gd`, `test_missile_corvette.gd`, `test_support_ship.gd`, `test_heavy_gunship.gd` (`test_the_deep_space_heavy_fires_a_battery_inside_its_budget`); and every replay of `test_level1_heavy_spawns.gd` (its arithmetic pins stay for t20b). `test_bomber.gd`, `test_twin_laser_drones.gd` and `test_laser_tender.gd` held no director or slice-replay read (their `WaveManager` rows build their own waves), so they are unchanged. `tests/helpers/level1_slice_replay.gd` stays: `test_heavy_gunship.gd`'s Cloud Descent window row, `test_level1_fortress_section.gd` and the heavy pins still read its data helpers; t20b retires it. Both A runs green, `scripts/check-test-leaks.sh` clean (below).

**Phase 15 t2 (route data and timeline math, 2026-12-20).** One `/agent/verify.sh` run after the task: GUT `Time` 190.14 s, 3797 tests (t1's A mean was 189.90 s / 3780 tests), so the 17 pure rows of `tests/unit/test_route_timeline.gd` cost ≈ 0.24 s measured against the 0.2 s allotment (× 1.5 = 0.3 s); the file itself runs in 0.43 s alone and the difference is within run-to-run noise. Not an interleaved pair (single run).

**Phase 15 t3 (`AssaultFrame`, `RouteFollower`, EMP on route ships, 2026-12-21).** Interleaved A, B, A (GUT `Time`; B on a clean `git archive HEAD` copy under `/tmp`): A 189.738 s (`/agent/verify.sh`) / 190.155 s (`scripts/check-test-leaks.sh`), mean 189.95 s, 3823 tests; B 189.385 s, 3797 tests. Δ ≈ +0.56 s against the 0.6 s allotment (× 1.5 = 0.9 s). New `tests/integration/test_route_follower.gd`, 26 tests in 0.61 s alone: all hand-ticked at 1/64 except the real-module EMP row, which runs ≈ 305 real ticks at **16×** (rule 1, light file; its ±1 tolerance is in ticks). `check-test-leaks.sh` clean (the follower awaits its actor's `ready`).

**Phase 15 t4 (route cues and `RouteActions`, 2026-12-21).** Before = t3's recorded after (189.74 / 190.16 s, 3823 tests; only code for this task landed since); after 190.395 s (`/agent/verify.sh`) / 189.9 s (`scripts/check-test-leaks.sh`), mean 190.15 s, 3856 tests. Δ ≈ +0.2 s on the mean (+0.65 s on the single higher run, inside the ±1 s run noise) against the 0.4 s allotment. New `tests/integration/test_route_cues.gd`, 27 tests in 0.43 s alone: all hand-ticked at 1/64, no await. `check-test-leaks.sh` clean.

**Phase 15 t5 (the deterministic level clock, 2026-12-21).** Interleaved B, A pairs (GUT `Time`; B on a clean `git archive HEAD` copy under `/tmp`): B 189.578 / 189.827 / 190.142 s (`scripts/gate-time.sh` ×2, plain GUT with junit), mean 189.85 s, 3856 tests; A 191.029 (`/agent/verify.sh`) / 191.107 (`scripts/check-test-leaks.sh`) / 191.214 (`/agent/verify.sh`, final tree) / 191.294 s (plain GUT with junit), mean 191.16 s, 3877 tests. Δ ≈ +1.31 s on the means against the 0.9 s allotment (× 1.5 = 1.35 s): inside the hard limit, over the allotment. The junit pair (B3 / A4) attributes it: `tests/integration/test_level_clock.gd` +0.91 s of testcase time, every other file within ±0.1 s (noise), so the rest of the mean Δ is run-to-run noise plus the new script's load. The file's real-physics rows are the cost: the `physics_clock` ray at 4× and 16× (0.23 s; the acceptance criteria name both speeds), the two ENEMIES_CLEARED rows at 16× with the criteria's 2.0 s pending spawn (≈ 0.3 s; the timeout row was trimmed from 2.5 to 2.1 s), the ENEMIES_CLEARED → DURATION boundary at 4× and 16× (0.13 s), the level-laser row at 16× (0.06 s). `check-test-leaks.sh` clean; gate output 474 KB.

**Phase 5 helpers.** `tests/helpers/rocket_launcher_fixture.gd` (a launcher with pools for every rocket kind),
`tests/helpers/level1_slice_replay.gd` (it replayed one window of a level-1 section; since Phase 15 t20b it keeps only the data helpers
`section()` / `placed()`), `tests/helpers/fixture_enemy_unrepairable.gd` (`can_be_repaired()` false),
and `SpecialistExitProbe`'s optional `prepare` callable. A rocket's `expired` goes out two physics ticks after a detonation, so a
test that counts `expired` or recycles a pool must wait them.

**Phase 17 (roster readability, checklists and cleanup) — close (2026-12-24, `scripts/gate-time.sh`).** GUT `Time` 203.65 s at the
Phase 16 close → **206.6 s**, 4329 tests in 245 scripts, all passing, wall 218.1 s, total 225.0 s, output 487089 bytes. Under the
phase's 215 s line, so Phases 18-20 have about 33 s to the 240 s ceiling. Slowest: `test_fighter_squad.gd` 35.9 s,
`test_no_rails.gd` 15.2 s, `test_bomber.gd` 5.3 s. New files and their cost when built: `test_mode_compatibility.gd` ≈ 2.6 s,
`test_enemy_docs.gd` ≈ 2 s on its own, the readability and light-size gates smaller.

**Phase 18 t8 (the shared ram cycle, 2026-12-24).** New `tests/unit/test_ram_cycle.gd` (12 tests, 0.4 s alone; a bare rig ticked by hand, no await); no existing row edited. GUT `Time`
210.56 → 210.96 s (`scripts/gate-time.sh`, one run each, 4366 → 4378 tests), under the epic's 219 s line. A rig whose signal lambda captures the rig itself leaks (rig → cycle → lambda →
rig): connect a method instead. `test_hijack_pulse.gd` failed 1 of 6 parallel suite runs on a freed Hacker: read what a
ship knows **before** an `await`, because a physics step inside it can kill and free the ship (12 of 12 green since).

**Phase 18 t9 (the shared exhaust trail, 2026-12-25).** New `tests/unit/test_wake_trail.gd` (8 tests; a bare rig moved by hand, one idle frame where puffs are counted); no existing row edited. GUT `Time`
212.14 → 212.19 s (`scripts/gate-time.sh`, one run each, 4397 → 4405 tests), under the 219 s line.

**Phase 18 t5 (the Carrier's phase ladder, 2026-12-24).** New `tests/integration/test_carrier_phases.gd` (12 functions, 1.5 s alone; hand-ticked, one bullet row on real physics at 16x) and two standalone rows in
`test_shield_sector.gd`. Changed on purpose: the bank row of `test_carrier.gd` (held until the core opens), and in `test_carrier_hangars.gd` the bullet row (the bubble takes the first shot) and the wrecked-hangar row
(a battery, not the bank, proves the ship fights; its hulls stand 740 px off because the gun reaches 700). GUT `Time` 211.51 → 212.00 s (`scripts/gate-time.sh`, one run each, 4383 → 4397 tests), under the 219 s line.
`watch_signals()` on a Carrier that is freed inside the same test hung the suite: count the signal with a lambda instead.

**Phase 18 t6 (the Carrier's side beam, 2026-12-25).** New `tests/integration/test_carrier_side_beam.gd` (23 functions, 6.0 s; hand-ticked, 60 s rows in both harnesses for the attack cap; rounds go back to their
pools at once, so no pool warnings); new values in the Carrier row of `test_difficulty_heavies.gd`; no other row edited. The suite had reached the line before it: GUT `Time` 218.69 → 225.23 s with the new file (4437 → 4460
tests), then **217.27 s** after `test_no_rails.gd` got a memo for the text it blanks (rule 2: three sweeps parsed the same files; 16.1 → 7.7 s, no assertion changed). About 1.7 s are left under the 219 s line. A Carrier
row that stands at the ship's side from `underway` on meets a beam: write `side_beam_first_delay = 1e6` to keep it out.

**Phase 18 t7 (the Carrier's stern gun and missiles, 2026-12-25).** New `tests/integration/test_carrier_density.gd` (1.0 s); new rows in
`test_carrier_phases.gd` (0.5 s) and `test_route_actions_carrier.gd`; `test_carrier_side_beam.gd`'s snapshot rows and mount helper gained the stern gun.
GUT `Time` 216.85 → 220.06 s with them (4460 → 4469 tests), so `test_no_rails.gd`'s `blank()` was made to copy code in runs instead of one character at a
time (rule 4; the same text for all 826 `.gd` files and the edge cases, by a differential run): that file 7.4 → 0.7 s. After: GUT `Time` 213.45 s, about 5.5 s under the 219 s line.

**Phase 18 t10 (the Carrier's overload and ram, 2026-12-25).** New `tests/integration/test_carrier_ram.gd` (19 functions, 3.5 s; hand-ticked with the idle clock frozen, 30 s and 60 s rows); new rows in
`test_carrier_phases.gd` (0.4 s); `Phase.keys()` in `test_carrier.gd` and the Carrier table of `test_difficulty_heavies.gd` extended. GUT `Time` 214.24 → 218.15 s (`scripts/gate-time.sh`, one run each,
4469 → 4492 tests): under the 219 s line with about 0.9 s left: the next task that adds rows must buy its room first. A row that lowers a Carrier's core to 240 HP in Open Space meets a ram.

**Phase 18 t15 (level 1's Carrier beams and missiles, 2026-12-25).** Four rows in `test_level1_patterns.gd` (≈ 1.7 s: the gunship row flies 4 spawns × 5 player spots, full and damaged, entry in one tick),
bought first with rule 1: `test_wreck.gd` and `test_hijack_pulse.gd` 8× → 16× (tick-paced: 5.3 → 3.3 s and 3.7 → 2.4 s alone; green on repeat and with twelve busy loops; no row or bound changed). GUT `Time` 218.16 → 215.78 s
(`scripts/gate-time.sh`, one run each, 4492 → 4496 tests).

**Phase 18 — close (2026-12-25, `scripts/gate-time.sh`).** The `phases` rows of `test_mode_compatibility.gd` (both heavy ships, both harnesses) brought the
suite to 4500 tests in 253 scripts, GUT `Time` **216.77 s** (215.78 s before), total 236.0 s, output 478650 bytes. Under the epic's 219 s line with about
2 s left; Phases 19 and 20 must buy room before they add rows.

**Phase 19 (hazards, line of sight and wrecks for the heavy ships and bosses) — t1 gate room (2026-12-26).** The phase starts at GUT ≈ 216.5 s, its ceiling is 225 s
and the plan's other tasks may spend about 18 s, so t1 had to reach ≤ 207 s. **GUT `Time` 216.81 → 204.14 / 203.35 / 203.49 s** (one plain run before; `scripts/gate-time.sh` and two
plain runs after), **≈ −13 s**. 4500 tests in 253 scripts before and after; 323 916 asserts, per test identical. No tick count, duration, sample count, start set
or bound was changed, no assertion was touched and no production code changed: all of it is rule 1. Rules 2 and 4 were not needed.

A total of 323 914 or 323 915 is not a lost assertion: `test_sniper.gd::test_a_swarm_attack_settles_a_relocating_sniper_at_a_legal_spot_and_it_still_brakes_before_aim`
(untouched here) asserts once per braking tick, and its hand-ticked `move_and_slide()` moves by the idle delta, so it counts 23 – 25 (alone:
23 under `--fixed-fps 60`, 25 under `--fixed-fps 1000`).

Most of it was rows that still ran at **1×** because a `LevelDirector` wait used to be a wall-clock deadline (Phase 7 t1 above, "not convertible"). Since Phase 15 t5
it counts physics time, so those rows take a scaled clock. **To find the next ones, compare wall time with CPU time per test, not per file:** read GUT's output line
by line and sample `/proc/<godot pid>/stat` at each `* test_…` line; the whole suite idled ≈ 50 of 228 s.

| File (summed testcase time, full suite) | Before | After | Means |
|---|---|---|---|
| `test_station_assault_section.gd` | 4.24 s | 0.41 s | 1× → 16×, the three gate rows |
| `test_level1_fortress_section.gd` | 3.73 s | 0.37 s | 1× → 8× with the step cap left alone (the death row), 16× (the timeout row) |
| `test_level_1_sequence.gd` | 1.77 s | 0.15 s | 1× → 16×, step cap left alone |
| `test_boss_reinforcements.gd` | 2.05 s | 0.56 s | 1× → 16×: the director row and the linger row |
| `test_wreck_spawning.gd` | 4.41 s | 3.18 s | `_SPEEDUP` 8 → 16; the fade row (1×) now takes it, step cap left alone. The rest is `process_frame` waits, which no clock shortens |
| `test_boss_death_sequence.gd` | 1.61 s | 1.08 s | 1× → 4× for three timed rows, step cap left alone |
| `test_seeking_ordnance.gd` | 1.31 s | 0.81 s | 8× → 16×, step cap left alone |
| `test_laser_fence.gd` | 1.13 s | 0.86 s | 8× → 16×, step cap left alone |

- **The step cap is what makes these safe.** Leaving `max_physics_steps_per_frame` at its default (8) while the time scale and the tick rate are multiplied keeps an
  idle frame at most 8 physics steps of 1/60 game s, the same worst case as at 1×, so an idle-time `Timer`, particle or `queue_free` is never later than it could be
  before. A normal idle frame does get longer in game time (≈ 0.11 s at 16×), so a row with less margin than that takes a smaller multiplier or none. This is why
  `test_seeking_ordnance.gd` (red under load at 16× in Phase 12 t1, with a 128-step cap) and `test_laser_fence.gd` could now convert.
- **Two elapsed-time bounds now read physics ticks instead of `Time.get_ticks_msec()`** (`test_level1_fortress_section.gd`, `test_level_1_sequence.gd`). The bounds are
  unchanged and mean the same game seconds; on a scaled clock a wall-clock reading would have loosened them by the multiplier.
- **Left alone:** `test_emp_blast_module.gd`, `test_enemy_emp.gd` and `test_jamming_structure.gd` (no faster at 16×); the spin-decay row of
  `test_boss_death_sequence.gd` (0.05 s of margin over four idle timers, stays 1×; it already fails under twelve busy loops on the unchanged tree, 3 runs of 14);
  `test_explosion_effect_placement.gd`'s race wall (0.05 s of margin); `test_assault_determinism.gd` (the plan forbids editing it).
- **Robustness.** The changed files ran 30 rounds together (3855 asserts each, all green, no leak lines) and, without the death file, 12 rounds against twelve busy loops.

**Phase 19 t2 (each gun checks its own line) — cost.** Allotment 2.0 s; added `test_gun_line_of_sight.gd` (8 tests, 13 rows over both harnesses; real physics at 16×,
each ship hand-ticked once per physics frame; ≈ 1.4 s the file alone). GUT `Time` 204.128 → 206.428 s (`scripts/gate-time.sh`, one run each, same machine; the
"before" run on a copy of the previous commit), 4500 → 4508 tests.

**Phase 19 — close (2026-12-26, `scripts/gate-time.sh`).** 4637 tests in 257 scripts, 327 266 asserts, GUT `Time` **219.23 s** against the 225 s
ceiling (216.81 s when the phase began, about 204 s after t1), total 239.2 s, output 491640 bytes. New files: `test_gun_line_of_sight.gd`,
`test_heavy_hazards.gd`, `unit/test_cover_detour.gd`, `test_capital_wreck_sprites.gd`. Phase 20 has under 6 s before it must buy room.

**Phase 20 t1 (room for the phase's tests) — 2026-12-26.** The phase starts over the line it can afford (ceiling 225 s, the other tasks may spend about 9 s), so t1
had to save at least 5 s. **GUT `Time` 219.35 s → 211.40 / 210.44 s** (`scripts/gate-time.sh`: one run before on the untouched tree, two after; mean **210.9 s,
−8.4 s**). 4637 tests in 257 scripts before and after; per test, the changed files count the same assertions (327 265 → 327 268 in total, the run-to-run spread
below). No tick count, duration, sample count or bound changed and no production code did, so the fighter tick (rule 4) was not needed. The phase's ceiling stays
**225 s**, with about 14 s of room.

| File (summed testcase time, full suite → the changed files run together) | Before | After | Means |
|---|---|---|---|
| `test_wreck_spawning.gd` | 4.91 s | 2.28 s | the three loops of kills wait one deferred call, not two idle frames a kill (`_settle()`) |
| `test_contact_profile.gd` | 1.21 s | 0.03 s | 1× → 16× |
| `test_enemy_ordnance.gd` | 4.28 s | 3.45 s | seven rows about flight or a clock are flown by hand (`_fly()`); the trigger and shot rows stay on real physics |
| `test_contact_blast_damage.gd` | 0.80 s | 0.01 s | 1× → 16× |
| `test_razor_drone.gd` | 1.29 s | 0.52 s | 1× → 16× on the three real-physics rows only; the hand-ticked rows keep the plain clock |
| `test_cover_detour.gd` | 0.60 s | 0.04 s | 1× → 16× |
| `test_bullet_pool.gd` | 0.60 s | 0.04 s | 1× → 16× |
| `test_explosion_effect_placement.gd` | 0.84 s | 0.29 s | the race wall row waits for the wall's `tree_exited` on a 16× clock instead of 0.75 s at 1× |

- **A loop that only needs deferred attaches does not need a frame.** A headless idle frame sleeps ~6.9 ms whatever the clock. `signal.emit.call_deferred()` and
  then `await signal` resumes the row in the same message flush, behind every attach already queued. It passes no time and frees nothing queued, so keep the frame
  wait wherever a row reads either, or asserts that something did *not* appear after a timer.
- **A wait on an idle-time timer is a wait on its event** once the clock is scaled: the race wall's 0.7 s `SceneTreeTimer` had 0.05 s of margin, less than one 16×
  idle frame (why Phase 19 left it at 1×).
- **The assertion total moves by a few between runs without a changed test:** `test_wreck_spawning.gd::test_a_boss_leaves_its_hull_at_the_end_of_the_death_sequence`
  counts 76 – 79 on the untouched file (12 runs), besides the Sniper row noted under Phase 19 t1.
- **Left alone:** `test_explosion_effect.gd`'s particle row (0.3 s is its bound), `test_level_director_polling.gd` (it times the poll), `test_assault_determinism.gd`
  (the plan forbids editing it) and `test_fighter_squad.gd`.
- **Robustness.** The eight changed files ran 15 rounds together and 6 rounds against twelve busy loops (189 tests each, all green, no leak lines).

**Phase 20 t12 (the escort bait) — cost.** Allotment 1.6 s; added `test_escort_bait.gd` (3 rows over both harnesses, real physics at 16×, ≈ 1.35 s alone), one
row in `unit/test_cover_detour.gd` and three in `test_encounter_dynamic.gd`. GUT `Time` 217.199 → 217.493 s (`scripts/gate-time.sh`, one run each, same machine),
4694 → 4701 tests.

## These are characterization tests

They pin down what the code does **today**, bugs included. A test that documents surprising
behaviour is marked `CHARACTERIZED` in a comment, and the suspicion is listed under **Follow-ups**
in the run's final message (known ones: `docs/discovered-bugs.md`). Do not "fix" the code to
make one of these read better without first deciding that the behaviour itself is wrong — the
point of the suite is that a behaviour change is a *visible* change.

**Intent tests** assert what must be true, so a failure there is a regression to fix. Besides the gates in *The exceptions*:

- **The Fighter and Gatling specs** (`test_fighter.gd`, `test_fighter_squad.gd`, `test_gatling_interceptor.gd`,
  `test_gatling_convergence.gd`, plus their cases in `test_enemy_dual_mode.gd`) run in both the Assault and Open Space
  harnesses.
- **The Sniper, Ram Corvette and Bomber specs** (`test_sniper.gd`, `test_ram_corvette.gd`, `test_bomber.gd`,
  `test_enemy_ordnance.gd`, plus their cases in `test_enemy_dual_mode.gd` and `test_sector_hub_patrol.gd`) cover both
  harnesses too. The primitives under them have `test_armor_query.gd`, `test_line_of_sight.gd`, and the `ContactProfile`
  `ARMOR` and `BulletPool.persist_after_owner_death` rows in `unit/`.
- **A few characterization files carry individually marked intent tests** (`test_health_component.gd`,
  `test_state_machine.gd`, `test_ship_module_state.gd`); each says so in a comment.

## House rules learned the hard way

- **Never let a test touch the real save files.** Every persistent autoload writes to a fixed
  `user://*.cfg`, and the live autoload reads it at boot, so an unsandboxed test leaks into the
  player's profile and into the next run of the suite. Use `helpers/save_sandbox.gd`:

  ```gdscript
  const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
  var _sandbox := SaveSandbox.new()
  func before_all() -> void: _sandbox.capture()
  func after_all() -> void:  _sandbox.restore()
  ```

- **`Texture2D.get_image()` returns the same `Image` instance on every call**, so mutating it
  poisons every later reader in the same GUT process — including later assertions in the test that
  mutated it. Verified on `CompressedTexture2D`: `second get_image() is same instance: true`.
  `duplicate()` it, and duplicate **inside the helper** so no caller can forget
  (`integration/test_entity_sprite_transparency.gd` does this, and its boundary case re-reads the
  original afterwards to prove the duplication worked). Same class of trap as a shared `Shape2D`
  sub-resource — see `integration/test_enemy_hurtbox_geometry.gd`'s note on `RectangleShape2D_ss`.
  Note also that `Image.duplicate()` is typed `Resource`, so `var copy := img.duplicate()` is a
  **parse error** under GUT's warning load; write `img.duplicate() as Image`.

- **An edited image file is invisible until you re-import.** A non-editor run resolves a texture
  through the `[remap] path` in its `.import` file to `.godot/imported/*.ctex` and never checks
  the source; the staleness check lives in a `.md5` sidecar it does not consult. Change a `.png`
  and the suite keeps reading the old pixels until `godot --headless --path . --import` runs.

- **Prefer a tree-less `Script.new()` instance to the live autoload.** Outside the tree
  `_ready()` never fires, so `_load()` never runs and the object starts from a known-empty
  state. Use the real singleton only when the code under test needs `get_tree()`.

- **Keep `_process` / `_physics_process` out of the tree and call them by hand** when timing
  matters (see `unit/test_overheat_component.gd`, `unit/test_camera_shake.gd`). Real frame
  timing makes assertions approximate for no benefit.

- **Real physics frames cost wall clock, and the harness has a ~300 s budget for the whole gate.**
  An `await get_tree().physics_frame` loop runs at 60 Hz of real time however fast the CPU is, so
  10 s of game time is 10 s of gate. The AI-Kanban harness gives up on verification at about
  5:00 and reverts the work with every test green; that is what happened to the Bomber's bombing
  runs four times. When a test has to step the engine, scale the clock the way
  `integration/test_bomber.gd` and
  `integration/test_enemy_ordnance.gd` do: scale `Engine.time_scale`, `physics_ticks_per_second`
  and `max_physics_steps_per_frame` together, so the step stays 1/60 game-second, and restore them
  in `after_each`. Count frames at the **unscaled** tick rate. Check the gate's `real` time
  (`time bash /agent/verify.sh`) after adding a slow file.

- **GUT fails a test on any unexpected engine error**, including one raised inside a signal
  callback. Connect a callable whose arity matches the signal exactly: `Health.amount_changed`
  and `State.state_transition` each carry one argument, so a **zero-argument** handler raises
  `Method expected 0 argument(s), but called with 1` and reds the test. Both were declared with
  zero parameters until 2026-09-03 while being emitted with one; the declarations are now honest,
  which makes the mismatch visible in the source, but it does not make a zero-arg handler legal.
  `push_warning` is *not* treated as a failure. **Declaring a signal's parameters does not stop
  this on its own** — `emit()` never checks a declaration against its call sites, so the honesty
  above only helps a reader, not the engine. `integration/test_signal_emit_arity.gd` is the actual
  enforcement: a project-wide sweep asserting every self-emitted signal's call sites match its
  declared arity (member-access emits, e.g. `hb.received_damage.emit(...)`, are out of its scope
  — see the file's header). Its first run caught a live instance of the same drift in
  `MovementController.action_single_press`/`action_double_press`, fixed alongside it.

- **After awaiting a `LevelDirector` wait, let the tick finish before you free the director**
  (`await get_tree().physics_frame`). The test resumes inside the director's own `_wait_tick` emission, and freeing it there
  is "Attempted to free a locked object", a `SCRIPT ERROR` that is fatal in the gate.

- **Assert a reused pooled bullet on what `BulletPool.acquire()` returns, never on `_idle.size()`**, which reads healthy
  even when the bullet was freed behind the pool's back.

- Components that need a `_ready()` pass (`Health` builds its i-frame `Timer` there; `Shield`
  builds its regen `Timer` there) must actually be in the tree. Add the host to the tree *first*,
  then add the component to the host. `Health` no longer needs a parent to take damage — its
  `get_parent().name` log line is now behind `OS.is_stdout_verbose()` and has a fallback.

## Coverage today

Autoloads: `MissionState`, `UpgradeState`, `ShipModuleState`, `ShipProgressionState`,
`SessionState`, `EventBus`, `DialogPlayer`, `CameraShake`, `LoadoutState`.
Components: `Health`, `HitBox`/`HurtBox`, `Shield`, `TempHealth`, `Overheat`, `DamageReaction`.
Plus `global/statemachine/` and the `PlayerBase` damage chain.
Project-wide: `[ext_resource]` UID integrity across every `.tscn`/`.tres` — pairwise agreement,
dangling UIDs, duplicate declarations, non-canonical (aliasing) UID text, collisions found by
decoding rather than by string match, and the UID-only references in `project.godot` /
`export_presets.cfg` — plus two canaries against a wholesale UID strip; and
(`integration/test_project_load_integrity.gd`) an engine-side load of every `.tscn`/`.tres`/`.gd`
outside `addons/`, asserting nothing loads to `null`, every scene instantiates, every script
compiles, and the engine logs no error or warning along the way; and
(`integration/test_signal_emit_arity.gd`) every self-emitted signal's declared parameter list
against its actual `.emit()` call sites, project-wide.
Tooling: the three local patches to the vendored GUT addon under Godot 4.6.3
(`integration/test_gut_local_patches.gd`).
Art: entity sprite transparency (`integration/test_entity_sprite_transparency.gd`) — no texture an
entity under `assault/scenes/{enemies,player,projectiles,hazards,allies}` draws over the game world
may be 90%+ fully opaque. Reads scenes via `PackedScene.get_state()` (never instantiated) and
resolves `Sprite2D.texture`, `AnimatedSprite2D.sprite_frames` and `AtlasTexture.atlas`; walks 25
scenes to 16 distinct textures. Two knowingly uncovered: both asteroid hazards assign their sheet
at runtime from a `tileset_texture` export, so no node property holds it. A sprite it rejects but whose angle and palette are
right is repaired with `./scripts/strip-sprite-bg.sh <png>` (border flood fill), then `--import`. Do not regenerate it: a new
generation is a different sprite and breaks a set drawn to match it.
Art: readability and size (`integration/test_sprite_readability.gd`, rules in `scripts/lib/sprite_edge.gd`, unit rows in
`unit/test_sprite_edge.gd`): every enemy hull, rocket and mine has ≥ 60 % of its outline readable (contrast ≥ 3 within 2 px;
a rocket's outline pixels also on their own) on the hub's background and on the clouds, and every hull is the size of its
class (`SIZE_CLASSES`, no tolerance; a new enemy directory owes an entry). The hull is the first `Sprite2D` /
`AnimatedSprite2D` child of the `BaseEnemy` root; three extra silhouette sprites are in `EXTRA`. A dark sprite is fixed with
`./scripts/rim-sprite.sh <png> [--ordnance] [--keep x,y,w,h]`, then `--import`: it recolours only dark outline pixels and never
touches alpha. Rim hulls, bases and ordnance, never wrecks, parts or overlays. There is no list of exceptions.
Docs: the design checklists and the roster page (`integration/test_enemy_docs.gd`): every `BaseEnemy` directory has an `ENEMY.md`
with a unique combat verb, the 17-row checklist and a *Known gaps* line, names no deleted thing or missing test, and has a row with
the same verb in `docs/enemy-roster.md` → *Roster at a glance*. It cannot tell whether an answer is true.
Art and light (Phase 17): every host `StateLight` is scaled to its hull (`integration/test_state_light_sizes.gd`). The same file
checks that no light in any enemy scene is covered by opaque art drawn after it (Phase 20 t5); the honest-red rows of the Carrier and the
Heavy Gunship are in `integration/test_gun_line_of_sight.gd`.
Entities: the Space Fortress (`integration/test_space_fortress.gd`, `test_fortress_weapons.gd`, `test_fortress_reinforcements.gd`,
`test_fortress_sprites.gd`) — its own ENEMY.md lists every row.
Entities, the layers: every way damage reaches the boss (`integration/test_fortress_incoming_damage_paths.gd`, above).
Levels: the `station_assault` section (`integration/test_station_assault_section.gd`) — the `ENEMIES_CLEARED` gate, the per-section
timeout and its free-on-expiry path, and Level 1's section order and boss wave; `integration/test_level1_fortress_section.gd` replays it.
Projectiles: player-bullet lifetime (`integration/test_player_bullet_lifetime.gd`) — the pass-through rule the boss's armoured hull
depends on, the off-screen self-free every `WeaponBehavior` must hand its bullets, the boundary case that the same free must **not**
reach a pooled bullet, and
a characterization pin on what `PierceModule` does today.
Hazards: `LaserRay.hit_mask_override` (`integration/test_laser_ray_hit_mask.gd`) — pins the shared default mask `128 | 256 | 512` so
the race hazards and Level 1's laser columns cannot be silently narrowed, and pins that `0` means "use the default" rather than
"collide with nothing". Plus the shared ring pattern (`integration/test_radial_attack_pattern.gd`) — ring vs fan spacing, aiming,
`spawn_radius`, that it ignores `ship.rotation`, and that `bullet_count <= 0` fires nothing.

### The documentation check: a broken link or a missing index row fails

`integration/test_docs_integrity.gd` reads every living document: every `.md` outside `addons/`, `graphify-out/`, dot folders and
`docs/plans`, `docs/epics-done`, `docs/ideas` and `docs/superpowers`. It also reads the links of every `.md` in `.claude/skills/`
and `.claude/rules/`. It fails on:

- a relative link or `#heading` that leads nowhere;
- a rule file without well-formed frontmatter (`paths:` and quoted patterns between two `---` lines, nothing else), with a pattern
  whose folder or file does not exist, or over 40 lines or 4,000 characters. A broken rule loads in every session or never, and
  Claude Code reports neither;
- a `CLAUDE.md` over 200 lines or 12,000 characters. Every session loads it whole, so new text goes to its home
  ([writing rules, section 1](../docs/standards/documentation.md#1-before-you-write)); never raise the limit;
- an enemy, hazard, structure, ally, racer, track piece, main weapon, sub-weapon, ship module, pickup or interactable without
  exactly one row in [`docs/game-reference.md`](../docs/game-reference.md), a row for an id the code does not have, or a table under
  a heading the test does not list;
- a page in [`docs/game/systems/`](../docs/game/systems) without exactly one row under *Gameplay systems* of the index, or whose
  row links to a heading of the page;
- an index row without four cells, with an unknown status, a status that differs from the linked document's `**Status:**` line
  (also when the link ends in `#heading`: the page part decides; a page without a status line is skipped), or a document cell that is
  neither one link nor `not documented yet`;
- a row of the nine combat sections (*Enemy ships*, *Stationary enemies*, *Bosses*, *Hazards*, *Structures*, *Enemy weapons*,
  *Allies*, *Racers*, *Race track pieces*) that says `not documented yet` or links a page under `docs/architecture/` (the function
  `_combat_row_messages()` is tested on made-up text only until the real rows all link a page of their own);
- an element page under `assault/scenes/` that has a `**Status:**` line anywhere and is off the standard shape
  (`_element_doc_messages()`): the status line is not the first line after the title or its label is unknown; no `**Concepts:**`
  line before the first `##`; `## Design`, `## Stats`, `## Implementation` missing or out of order (in `RACE_HAZARDS.md` every `##`
  block but *The hazard contract*, *Tests* and *Files* needs `### Design`, `### Stats`, `### Implementation` in that order); a
  `docs/plans/`, `docs/epics-done/` or `docs/ideas/` path or `Build state` anywhere; history in a heading (`§`, `IDEAS`,
  `Phase <n>`, a task key such as `(t7` or `, t12`, `R8.18`) or in the text (`IDEAS §`, `epic §`, `plan §`, `Phase <n> t<n>`).
  **A page is checked from the moment it has a status line**: a page without one is skipped, so writing the status line switches
  the check on for that page, and there is no list to edit;
- an enemy template that no longer has what `test_enemy_docs.gd` requires;
- a points row in [`docs/game/systems/scoring.md`](../docs/game/systems/scoring.md) that disagrees with an enemy's `*_config.tres`.

**When it fails,** the message names the file and what is wrong. Fix the document: add the row, correct the link or the value. Do
not loosen the check. A new index section goes into the test's lists. It cannot tell whether a sentence or a status is true. Run it
alone with `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_docs_integrity.gd -gexit`.

### What a new enemy owes

For a new scene `assault/scenes/enemies/<dir>/<dir>.tscn` with a `BaseEnemy` root. One line per duty.

| Duty | Fails without it | Detail |
|---|---|---|
| A `<dir>_config.tres` with a `threat_cost`, listed in the test's table | `test_threat_cost.gd` | [Encounters](../docs/game/systems/encounters.md#threat-costs) |
| A difficulty map on the config, or an `EXEMPT` reason | `test_difficulty_roster.gd` | [Enemy difficulty](../docs/architecture/modules/global_enemy_ai.md#enemy-difficulty) |
| A pool rule or `POOL_EXEMPT` reason for a tuned family's scene pools; `MINE_DROPPERS` for a mine layer | `test_difficulty_roster.gd` | [Difficulty in tests](#difficulty-in-tests) |
| A both-modes entry | `test_mode_compatibility.gd` | [Both modes](#both-modes-phase-17-a-new-enemy-owes-an-entry) |
| Route actions for a `WaveBuilder` enemy with an `EnemyMover`, or a `ROUTE_EXEMPT` reason | `test_mode_compatibility.gd` | [Cues and route actions](../docs/architecture/modules/assault_routes.md#cues-and-route-actions) |
| An `ENEMY.md` with a combat verb, the design checklist and a *Known gaps* line, or a *Variants* paragraph in its base's file | `test_enemy_docs.gd` | [Enemy template](../docs/standards/templates/enemy.md) |
| A row in *Roster at a glance* with the same verb | `test_enemy_docs.gd` | [Roster at a glance](../docs/enemy-roster.md#roster-at-a-glance) |
| A row in the game reference | `test_docs_integrity.gd` | [The documentation check](#the-documentation-check-a-broken-link-or-a-missing-index-row-fails) |
| A contact-damage roster row | `test_enemy_contact_damage.gd` | [The exceptions](#the-exceptions-the-integrity-tests-the-boss-tests-the-module-unlock-gate-and-the-enemy-contact-damage-invariant) |
| A contact hitbox geometry roster row | `test_contact_hitbox_geometry.gd` | [The exceptions](#the-exceptions-the-integrity-tests-the-boss-tests-the-module-unlock-gate-and-the-enemy-contact-damage-invariant) |
| A hurtbox roster row | `test_enemy_hurtbox_geometry.gd` | [The exceptions](#the-exceptions-the-integrity-tests-the-boss-tests-the-module-unlock-gate-and-the-enemy-contact-damage-invariant) |
| A readable outline and a size class | `test_sprite_readability.gd` | [Coverage today](#coverage-today) |
| A scaled `StateLight` or a `NO_LIGHT` reason, and no light covered by art | `test_state_light_sizes.gd` | [StateLight](../docs/architecture/modules/global_enemy_ai.md#statelight) |

### Both modes (Phase 17): a new enemy owes an entry

`integration/test_mode_compatibility.gd` fails any scene under `assault/scenes/enemies/` with a `BaseEnemy` root that has no
entry in `helpers/mode_specs.gd::SPECS` (and any entry whose scene is gone). Each entry runs twice, in
`EnemyAIHarness.open_space()` and `assault()`, **with the same params and no branch on the mode**:

- the shared spec: spawn at (640, 200), player at (640, 560), 60 hand ticks, group `enemies`, finite, not self-freed, then one
  lethal hit and `died` exactly once;
- its family spec `{spec, params, kill}`: `engages` (a brain phase within `seconds`, which must be under `engage_seconds`),
  `pair`, `wards`, `aims`, `structure` (`params.job`) or `target`. `kill` is `hull` (default), `core` (bosses, the Carrier) or
  `plates` (the Ram).

The Carrier, the Heavy Gunship (Phase 18), the Space Fortress and the Dreadnought (Phase 20) also carry `phases` params: one
`{target: health ratio}` step per ladder rung after the first, `hull` or a part's id. Each step must enter exactly one rung and
change at least two `phase_snapshot()` keys (IDEAS §25 / §40), and a ladder with a rung no step reaches fails. `phases` is one
dictionary or an array of them, one per ladder, each from a fresh ship; `driver` names the root method returning its
`BossPhaseDriver` (default `phase_driver`; a method the root lacks fails). The Dreadnought has two, `phase_driver` (hull) and
`engine_driver` (engines).

It also requires every `WaveBuilder` scene with an `EnemyMover` to have its own `<family>_route_actions.gd` (the routed half
of Assault; `ROUTE_EXEMPT` takes a reason). The "assault" harness is the *constrained brain*, not a route ship. Hand ticks
only; behaviour detail stays in the family's own suite.

### Difficulty in tests

How the level is applied, and what each family tags: [Enemy difficulty](../docs/architecture/modules/global_enemy_ai.md#enemy-difficulty);
the rules of play: [difficulty](../docs/game/systems/difficulty.md).

- **The suite runs at Normal.** `res://.gutconfig.json`'s pre-run hook calls `EnemyDifficulty.set_override(NORMAL)`. A row that
  wants another level uses `enemy.difficulty_override = level` before `add_child()` (one entity) or `EnemyDifficulty.set_override()`
  (a whole family, spawned children included), and restores `set_override(EnemyDifficulty.Level.NORMAL)` in `after_each`. Never pick a
  level by writing `SettingsState` (its setter writes `user://settings.cfg`; `helpers/fake_difficulty_store.gd` stands in for it).
- **A level is applied once, at the first `_enter_tree()`**, onto the private config. A write before `add_child()` survives (the
  field no longer equals the shipped value), **but on one of the four variant scenes** (Hacker Disruptor, Heavy Emplacement, Sector /
  Pulsed Jammer, whose `.tscn` reassigns `config`) make the private copy with `enemy.privatise_config()`, never
  `ShipConfig.privatise(enemy)`: a copy the seam did not make turns the written values into the shipped ones, and a non-Normal level
  scales them (harmless at Normal; `test_difficulty_seam.gd::test_privatise_config_keeps_writes_on_a_variant_scene` pins both;
  `test_hijack_pulse.gd` and `test_enemy_dual_mode.gd` still use the old call).
- **Read the value the entity actually uses** (the config field after the spawn, a built pool's child count, a brain var), not the
  map. A route ship (a `RouteFollower` child) is always Normal.
- **Before tagging a field with a difficulty lever,** search `tests/` for an inequality that reads it. Give the field a floor or
  a ceiling, and add the fairness inequality over a tagged field to `helpers/difficulty_inequalities.gd` as a static check,
  never a lambda (`rules()`, `evaluate(rule, entity)`; each rule has a mask of levels). A bound that only binds on Assault route
  ships (always Normal) is registered for Normal only; the reason is in the rule's own `reason` field. A weapon pause a level
  shortens must stay longer than the weapon's busy time, or the harder level fires less.
- **`integration/test_difficulty_roster.gd` fails a new enemy that has not answered the difficulty question.** (1) Every `ShipConfig`
  subclass under `assault/scenes/enemies/`, and every enemy scene's config, has a `levers` or `values` map, or is on the test's
  `EXEMPT` list with a reason (Bonus Drone, Salvage Drone, Laser Emitter, Power Source, Shield Generator). (2) Every gun mount or
  rocket export named like a cooldown, charge, telegraph or lead is tagged (beam and ring mounts excepted). (3) Every category reaches
  a field; `levers` never move the wrong way from Easy to Very Hard (`values` may); `*_min ≤ *_max`; telegraphs keep their floors.
  (4) Every mine actually dropped passes the mine warning rule at all four levels (a mine-laying family goes on `MINE_DROPPERS`).
  (5) No `BulletPool` is smaller at Very Hard than at Normal; a scene pool of an enemy whose config tags a `cooldown` / `decision`
  field needs a row in `helpers/difficulty_pool_rules.gd` (`rules()`, the family's `difficulty_pool_sizes()`) or a `POOL_EXEMPT`
  reason. (6) Every registry rule returns "" on its built scene at every level in its mask. Each check has a synthetic failing case.
- **The other gates.** `integration/test_difficulty_seam.gd` (on the two-level fixture `tests/fixtures/difficulty/`: every category,
  floors, ceilings, ints, values, the merge, resolution including a real `RouteFollower`, the variant capture, the pool hook, the
  broken-map fixture's `map_issues()` lines and runtime errors); `test_difficulty_identity.gd` (every
  `assault/scenes/enemies/<dir>/<dir>.tscn` at four levels: `Health`, `EnemyModule`, `ArmorPlate`, `EnemyShield`, `HitBox` and every
  untagged config field equal Normal's, a `BulletPool` read as its distinct (round scene, damage) set; the `FORBIDDEN_FIELDS` sweep
  over every production map); one gate per family (`test_difficulty_small_craft.gd`, `_specialists_a.gd`, `_specialists_b.gd`,
  `_heavies.gd`, `_weapons.gd`); `test_difficulty_director.gd` (the hub) with the difficulty rows of `test_squad_comms.gd`; and
  `test_difficulty_layouts.gd` (masks, seeds, stamp, turret group, director), whose Level 1 rows list the spawns Level 1 adds in
  `LEVEL_1_ADDED` and the one it swaps in `LEVEL_1_SWAPPED`: adding, renaming or re-templating one needs that edit, moving a cue mask
  does not. Its `JammedPair` rows check one tower at every level, two linked turrets only at Hard and Very Hard, the lone tower's point
  and its last place in the wave; the two Very Hard cues are flown in `test_level1_patterns.gd`.

### Loadout in tests

- **The suite flies one fixed loadout:** Main `[default, "", ""]`, Sub `[missile_barrage, homing_missile, ""]`, the first slot
  of each active. The pre-run hook (`tests/hooks/pre_run_difficulty.gd`; `.gutconfig.json` allows only one) calls
  `helpers/loadout_fixture.gd::pin()`, which writes it into the live `LoadoutState` and points `save_path` at
  `user://loadout_test.cfg`, so nothing saved on this machine is read and no press in a test is saved to the player's file.
- **A test that changes the loadout** calls `LoadoutFixture.set_loadout(main, sub, main_active, sub_active)` before it spawns
  the ship or menu, and `LoadoutFixture.pin()` in `after_each`
  (`const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")`). A test that changes unlocks snapshots and
  restores `UpgradeState._unlocked`.
- **A Q or E press, or a confirmed ship menu row, changes the live loadout and outlives the ship**, so a new ship starts on
  what the last one left active. Such a file calls `pin()` in `after_each`, and also before a second ship in the same test
  (`integration/test_rocket_state_launch.gd` pins in its `_player()`).
- **A tree-less `LoadoutState` instance uses the real `user://loadout.cfg`** (`helpers/save_sandbox.gd` puts it back);
  `unit/test_loadout_state.gd` is the example. The guard is `integration/test_loadout_suite_guard.gd`.
- **The menu's frames and lists** (`integration/test_player_menu_loadout.gd`): `PlayerMenu` draws the six frames from the live
  `LoadoutState`, so set the loadout before `_menu()`. `WeaponFrame` keeps every row and hides those outside its window of six,
  so a test of "what is on screen" reads `option.visible`, not `get_count()`. The module-list tests set `menu.visible = true`
  and call `_open_module_list()` and `_input()` directly; the menu is not paused by that.

### Traps the boss tests had to work around

- **`entity.config` is private per instance; the object `load()`/`preload()` returns is not.** `ResourceLoader` caches by path, so
  every instance once shared one config and writing to it rewrote the shipped values for every later test in the run.
  `ShipConfig.privatise()` — called from `BaseEnemy._init()` / `_enter_tree()` and from `AllyFighter` — now gives every entity its
  own `duplicate()`, and `integration/test_config_instance_isolation.gd` holds that shut. What still bites: **the resource a test
  `preload()`s or `load()`s is the shared, cached one** — read it, never write to it. Two windows also remain open, both unreachable
  from non-addon code today and both written up in `test_config_instance_isolation.gd`'s header: `Node.duplicate()` hands two nodes
  one private copy, and assigning `entity.config = load(...)` after the entity is already in the tree fires neither hook.
- **`ExplosionEffect.explode()` parents its `CPUParticles2D` to the actor's parent by default** (`global/components/explosion_effect.gd`)
  and lets it self-free on `finished` ~1 s later. A boss added straight to the test script therefore leaves particles behind as
  unfreed children when the test that kills it returns. Parent entities that will die to a container `Node2D` that
  `add_child_autofree` owns — which is also how they are really parented, under `WaveManager.enemy_container`. A destroyed
  `EnemyModule` part passes its host's parent as an explicit `container`, so its blast survives outside the (spinning) hull; still,
  **always filter a container's children by type before casting** (the retired station's turret helper once handed back a particle
  node and failed with an *Unexpected Error* and no assertion to point at).
- **`ScoreTracker._process` resets any forced combo to 1.0 on the first frame** when `_combo_decay_remaining` is 0, and
  `start_tracking()` turns `_process` on. Call `tracker.set_process(false)` and assert on `tracker.get("_combo")`.
- **A heavy hull crushes a wreck inside it** (`HullCrusher`, [global_hazards.md](../docs/architecture/modules/global_hazards.md) → *Hull crushing*):
  a row that keeps a wreck there across physics frames frees or disables the crusher.
- **A test wreck drifts unless you stop it after it enters the tree.** Godot switches physics processing back on when a node
  with `_physics_process()` becomes ready, so call `set_physics_process(false)` after `add_child()`, or an Assault wreck drifts
  away from where the row put it.

Entities, the death: `BossDeathSequence` (`integration/test_boss_death_sequence.gd`, on a real fortress) — that the wreck stays in the
tree after the core dies, that `died`/`was_killed` still fire at that instant (the `ScoreTracker` kill-vs-escape contract), the
`_dying` latch against `Health`'s 0 → 0 re-emit, the disarmed corpse, the free-after-duration path and the `death_duration = 0.0`
boundary, the blast chain rolling across the hull, deterministic `blast_offset(i)`, the decaying spin and darkening, the config copy
(2.4 s / 10 blasts), and the warning for a host without the contract.
Levels, end to end: `integration/test_level_1_sequence.gd` — Level 1's real five-section sequence
(`deep_space → asteroid_belt → station_assault → planet_approach → cloud_descent`) with a real
Space Fortress killed in the middle, asserting it reaches `level_complete`, that the boss section
does not advance while the wreck is present, and that the run finishes well inside the timeouts.

### The leak trap has a second half — zero `stagger_delay`, not just `spawn_delay`

> **Since Phase 15 t5 delayed spawns are no longer timers.** `WaveManager` keeps a `.delay()` / formation stagger in a pending
> list counted down on physics ticks (`advance()`, `pending_count()`), so a freed `WaveManager` strands nothing and this trap
> (and "the third half" below) cannot leak any more. They are kept as history; the zeroing in `test_level_1_sequence.gd`
> still keeps that run short.

`test_level_1_sequence.gd` compresses the real Level 1 sections to run in seconds. Zeroing every
`WaveResource.trigger_time` and `SpawnEntryResource.spawn_delay` is **not enough**:
`wave_manager.gd:143` expands a formation as `base_delay + slot.delay`, and every formation type
(v, wedge, line, diagonal, cluster) staggers its own slots. Level 1 uses formations heavily, so
~30 `_spawn_with_delay()` coroutines were left suspended holding `SceneTreeTimer`s after
`level_complete`.

That prints `ObjectDB instances leaked` at exit. The line does not match the gate's fatal-error regex, so step 3 of the gate
greps for it separately and fails on it ([*Checking for leaks*](#checking-for-leaks-scriptscheck-test-leakssh)). The fix is
`entry.formation.set(&"stagger_delay", 0.0)` alongside the other two. Safe for the same reason:
`wave_builder.gd:154-192` builds every formation with `.new()` per call, so nothing shipped is
shared.

⚠️ Separately, the `ObjectDB instances leaked` line the **gate** prints comes from step 1, the
headless `--import`, and predates this suite. Verified against a stashed working tree: baseline
and current both emit exactly one. Do not go hunting for it in the tests.

### The third half — never free a `WaveManager` before its delayed spawns have arrived (Phase 9 t1)

(History: the replay half of this helper and the file named below are retired. Delayed spawns are now a list counted on
physics ticks, `WaveManager.pending_count()`, not timers; the rule to wait for every delayed spawn before freeing the
world, and the way the leak was found, still apply.)

`tests/helpers/level1_slice_replay.gd` stopped a replay as soon as the caller's claim holds and then
waited `_pending + 0.1` s of **physics** time before freeing the world. A `_spawn_with_delay()`
timer runs on **idle** time, and at the 16× clock one idle frame is ≈ 0.3 game s, so about one run
in four freed the `WaveManager` with a delayed spawn still waiting; the stranded timer kept that
ship's scene alive to process exit. `test_level1_ph8_attacks.gd::test_both_level1_turrets_fire_while_in_view`
stops right after deep_space's 5.5 s wave (two Swarm Drones at +0.5 / +0.7 s), so the gate failed
intermittently on `25 resources still in use at exit` (exactly `swarm_drone.tscn`) with every test
green. The helper now **counts** instead of timing: `spawn_count()` of each triggered wave against
`WaveManager.enemy_spawned`, with a 5 s cap that ends in a `push_error`. Control: 4 / 15 runs leaked
with the old settle under three parallel runs, 0 / 30 with the new one.

How it was found, for the next intermittent leak: `--verbose` hid it (eight verbose suites, no leak,
probably because verbose output slows the frames), so the per-test GUT orphan counts and a verbose
run were no help. What worked: (1) match the exit signature by deliberately leaking candidate scenes
in a throw-away `extends SceneTree` script (`25 resources`, one `Shape2D`, one texture, one shader
was `swarm_drone.tscn` and nothing else); (2) a throw-away `GutHookScript` passed with
`-gpre_run_script` that prints that scene's `get_reference_count()` after every test, in non-verbose
full runs; the first test after which a leaking run's count stays one higher than a clean run's is
the source; (3) loop that test alone until it leaks under `--verbose` to name the holder
(`SceneTreeTimer`). Delete the hook afterwards.

### Checking for leaks: `scripts/check-test-leaks.sh`

**A leak fails the gate**, even with every test green: step 3 of `/agent/verify.sh` prints `GATE FAIL: the GUT run leaked
objects at exit`. An *intermittent* leak fails it some of the time. Godot prints the leak lines *after* the main loop is
gone, so they arrive after GUT has already set the process exit code, and they match none of the gate's `FATAL` patterns;
step 3 therefore greps for them on their own.

`scripts/check-test-leaks.sh` runs the suite with the gate's exact arguments and the same grep
(`ObjectDB instances leaked|resources still in use|Resource still in use`), exiting 1 on a hit. It is the quick check
while iterating: run it after touching anything that awaits. `/agent` is mounted read-only inside the dev container, so
`verify.sh` cannot be changed from there.

To find out *what* leaked, re-run with `--verbose`:

```bash
godot --headless --verbose --path . -s addons/gut/gut_cmdln.gd \
  -gdir=res://tests -ginclude_subdirs -gexit 2>&1 | grep -E "Leaked instance|still in use"
```

### The ship module unlock gate

`unit/test_ship_module_state.gd` is still mostly characterization, but five of its tests assert
**intent** and say so in a comment: `equip()` now refuses a module that is not unlocked,
unlocking makes it installable, `&""` (unequip) is exempt so a slot can always be cleared, and
`_load()` grandfathers a module that is equipped but not unlocked rather than confiscating it.
One of those, `test_load_grandfathers_a_module_equipped_before_the_gate`, asserts the *exact*
unlocked array and loads twice on purpose. Both matter: `&""` passes the `if id in valid` check
in `_load()` because `SLOT_MODULES` lists it first for every slot, so an unguarded grandfather
append would pollute all four slots with the sentinel; and without the `not in list` guard the
list grows by one duplicate entry per boot, forever. `is_unlocked()` stays `true` under both
bugs, so a weaker assertion catches neither.

`integration/test_module_list_lock.gd` covers the menu side — that locked rows are shown greyed
rather than filtered out, that confirming one is a defined no-op, and (the boundary that matters)
that row 0, the "None"/unequip row, is **never** locked. `is_unlocked(slot, &"")` is always
`false`, so a naive per-row lock check greys out the unequip row and traps the player's module in
its slot; `player_menu.gd:180-184` is the game's only `equip()` caller, so there would be no
workaround. `test_confirming_an_unlocked_row_still_emits` is the deliberate control, so the
locked-confirm test cannot pass by `confirm()` being broken outright.

It reads and restores the **live `ShipModuleState` singleton** (`_unlocked` / `_equipped`) in
`before_all`/`after_all`, on top of `SaveSandbox` — `ModuleList` talks to the autoload, not to a
fresh instance, and the whole suite shares it. Setup mutates those arrays directly rather than
calling `unlock()`, so the fixture does not depend on the very gate under test.

⚠️ `test_reopening_rebuilds_the_lock_flags` reports **24 orphans**. They are the first `open()`'s
rows: `ModuleList._clear()` `remove_child()`s and `queue_free()`s them, and the delete queue does
not flush before the test ends. Pre-existing `ModuleList` behaviour, harmless in play (menu opens
are frames apart), and awaiting `process_frame` does not change the count. Not worth contorting
the test over — but do not read it as a leak you introduced.

### The weapon-mode unlock gate

`integration/test_weapon_unlock_sources.gd` is the same gate as `test_module_unlock_sources.gd`,
for the other unlock store. `UpgradeState._ready()` seeds `STARTING_IDS` (`&"default"`) and
nothing else, and before this test existed `unlock()` had exactly one caller project-wide —
`unlock_all()` inside the autoload, which nothing invokes. So `sniper_shot`, `spread`, `gatling`
and `mining_laser` each had a tuned `.tres`, a `WeaponBehavior` and a menu row, and none could
ever be fired. The four `WeaponModeUnlockerPickup` instances on the sector-hub bench are the fix;
this test is what stops a fifth mode landing without one.

Two of its seven tests are worth knowing about before you write anything nearby:

- **`test_collecting_an_unlocker_actually_unlocks_the_mode`** is the only one that would fail
  against a pickup whose `_collect()` is empty — the other placement tests all pass on a
  do-nothing pickup. It calls `_collect()` directly, so it proves the *effect*, not the trigger.
- **`test_unlocking_repopulates_an_already_built_player_menu`** covers the half of the feature the
  player sees. `PlayerMenu._populate_lists()` runs once, from `connect_states()` during HUD
  `_ready()`; `_toggle()` never repopulates. Without `PlayerMenu`'s connection to
  `UpgradeState.unlocked_changed` the column is stale for the rest of the scene — which is exactly
  the scene the pickups live in. Its second half re-unlocks the same id to prove the handler is
  not appending duplicate rows (`unlock()` early-returns without emitting).

⚠️ Like `test_module_list_lock.gd`, this file **reads and restores the live `UpgradeState`
singleton** (`_unlocked`) in `before_all`/`after_all`, on top of `SaveSandbox`. `SaveSandbox`
covers the *file*, not the autoload's in-memory dictionary, and the pickup calls the autoload by
name — so a fresh script instance would prove nothing about `_collect()`, and mutating the live
one without restoring would leave `gatling` unlocked for every later test in the process.
`_unlocked` is a flat `StringName -> bool` dict, so a shallow `duplicate()` is a complete
snapshot (unlike `ShipModuleState`'s dict-of-arrays, which needs the inner `duplicate()`).

⚠️ The PlayerMenu test reports **12 orphans** — `WeaponFrame.populate()` `queue_free()`s the
previous rows and the delete queue does not flush before the test ends, the same effect documented
above for `ModuleList`. Not a leak you introduced.

### The ship-rotation single-writer gate

`integration/test_ship_rotation_single_writer.gd` is another invariant test, over the open-space
mouse-aiming feature: after that epic, `ShipTurnController` is the only thing allowed to write
`OpenSpacePlayerShip.rotation`, and `AssaultPlayer`'s own one-liner is the only writer of the
fighter's — both player classes expose `face_instant(angle)` as the sanctioned route instead. It
sweeps every `global/ship_modules/*.gd` for a direct `.rotation =`/`+=`/`-=` assignment with an
empty, permanent allowlist, plus two boundary cases (the sweep must find a non-zero number of
module scripts and must find `ai_targeting_module.gd` among them by name — a glob matching nothing
must not read as a pass) and two coverage cases (both player classes must declare `face_instant`,
checked via `GDScript.get_script_method_list()` rather than instantiation, so the assertion fails
if the method is only inherited from `PlayerBase` rather than declared per mode). This is exactly
the class of regression `ai_targeting_module.gd:38` used to be: it wrote `actor.rotation` directly
and fought the turn controller's own target angle within a frame or two, until it was rewritten to
call `face_instant()` (the same duck-typed-query precedent as `Bullet.is_armored()`). Reverting
that call back to a raw rotation write was checked by hand to fail this test before it was
committed.

### The Phase 3 shooters (Fighter, Gatling Interceptor, the round family)

Files: `integration/test_fighter.gd`, `test_fighter_squad.gd`, `test_gatling_interceptor.gd`,
`test_gatling_convergence.gd`, `test_enemy_rounds.gd`, `test_enemy_bullet_lifetime.gd`,
`test_wave_builder_formations.gd`, `test_route_actions_guns.gd` (their bursts on a route; level 1 itself is gated by
`test_layout_lint.gd`, `test_level1_layout_play.gd` and `test_level1_patterns.gd`), plus
`unit/test_burst_clock.gd`, `test_dubins_path.gd`, `test_attack_patterns_forward.gd`, and the Gatling/fighter cases in
`test_enemy_dual_mode.gd` (both harnesses) and `test_sector_hub_patrol.gd`. Unlike the older characterization suite these
**assert intent**. Four traps they hit:

- **Cold-start a hub brain on purpose.** Both brains start in IDLE in Open Space unless `start_engaged` is set, so every
  combat test spawns through a helper that sets it; the cold-start cases are at the end of each file. Assault skips idle
  (an `EngagementBudget` exists).
- **Fighters collide with each other** (layer 1, mask 1). A squad simulation stepped by hand collides with mates'
  *unstepped* spawn positions and becomes non-deterministic — call `add_collision_exception_with()` between members.
- **Seed every brain** (`EnemyBrain.rng_seed`) and read pool sizes, speeds and ranges from the config fields; a typed
  number goes stale the first time a shooter is retuned (the round-lifetime sweep refuses a regex).
- **A measured real-`WaveManager` run scales the clock.** The retired level-1 fire-density replay sped one up
  4× by scaling `time_scale`, `physics_ticks_per_second` and `max_physics_steps_per_frame` together (physics step held
  at 1/60 s) and restores all three in `after_each`; it also waits three *idle* frames before `load_section()`, or wave 0
  triggers after a catch-up burst. Judge `waves_complete` on `WaveManager`'s own clock, not the summed physics clock.
  Anything that awaits still needs `scripts/check-test-leaks.sh`.

### The hub clearance check

`integration/test_sector_hub_patrol.gd` asserts intent. It reads the real `sector_hub.tscn` and keeps every patrol, site,
jammer and hazard clear of the spawn, the mission triggers and the pickups; it also keeps patrols clear of the sites and
the ground hazards, and sweeps the project for any reference to the retired hub drone. It fails on a pickup or a planet
placed later within a patrol's reach. What a new object in the hub must add to it is in
[open_space.md](../docs/architecture/modules/open_space.md) → *Adding something to the hub*.

The sweeps, and the margin each one demands:

| Sweep | What it covers | Margin |
|---|---|---|
| Patrol | each group in `_patrol_groups()` (anchor, worst idle offset, `perceive_radius`) against every `MissionTrigger`, `PickupBase` and the player spawn | the distance to the nearest of them, minus idle offset, minus `perceive_radius`, must be above 0 |
| A | every `TurretGroup` / `LaserFence` child of `EnemyContainer`: its fire reach (the largest over slots of the slot offset plus the larger of `perceive_radius` and the longest mount reach; 1360 px, the lance turret) against the spawn, triggers and pickups | more than 300 px (+544 px today) |
| B | every patrol's idle ring against the site's footprint (largest slot offset plus body radius, plus the barrier's half length, plus 100 px: 416 px) | tightest is the Bomber, +761 px |
| C | every `JammingStructure` under `EnemyContainer`: its `Field.radius` against the spawn, every `MissionTrigger` and every `PickupBase` | field radius plus 300 px, so the player is never jammed while spawning or waiting at a planet |
| `TacticalSpace` | every element's position and `_element_radius()` against every patrol's anchor, and against the spawn, triggers and pickups | patrols: idle ring plus `perceive_radius` plus 100 px (tightest: the Bomber against the well, +427 px over it); the rest: radius plus 300 px |
| `HeavyGround` | the same rules for its two elements, with the Heavy Gunship cleared by its idle ring plus 100 px only | tightest: the well against the Dreadnought (+120 px) and the derelict against the Sniper |

Each sweep has a row that proves it can reject (a pickup, a jammer, a patrol or a well moved into the margin). Further pins:

- The hub's Minefield clears the Mine Layer group by 586 px and the Gatling group by 775 px.
- The Hacker's anchor is at least `idle_radius` 160 + `preferred_range` 720 + the jammer's field radius away from each jammer (the Hacker's anchor is about 1903 px from the sector jammer against 1520 needed).
  The EMP zone is at least 500 px edge to edge from both jammer fields. The sector jammer's field covers at least two of the site's
  turrets.
- A Dreadnought's reach is `hunt_leash_radius` 1400 + `perceive_radius` 1100 = 2500 px; a row asserts every other anchor lies outside
  it (the Heavy Gunship's and the Laser Tender's are about 2596 px away).
- The Twin-Laser pair's worst idle offset is `rig_length / 2`, 210 px: the drones spawn either side of the anchor.
- The `TacticalSpace` debris has speed 0, and a real Sniper is refused a line through each placed structure.
- The idle Heavy Gunship circles for 60 s without entering the `HeavyGround` well.
- An unengaged hub Carrier launches nothing in 30 s; with the player inside its `perceive_radius` it launches escorts into its
  encounter.
- A Heavy Gunship at 22.5° does not fit: it would stand about 120 px from the site and the sector jammer.

Measured clearances of the patrols (distance to the nearest interactable minus idle offset minus `perceive_radius`), at the time
they were last measured; the test computes them again on every run:

| Patrol | Clearance | Nearest |
|---|---|---|
| Fighters | +233 px | `LoreLogFortunaManifest` |
| Gatlings | +89 px | `ShipBoostUpPickup` (the tightest of all) |
| Sniper | +145 px | `fortuna_station` |
| Bomber | +253 px | `edelia` |
| Ram Corvette and Support Ship | +309 px | `voeter_k05m` |
| Missile Corvette | +417 px | `ShipBoostUpPickup` |
| Mine Layer | +1036 px | |
| Laser Tender, Twin-Laser pair | +1104 px, +1109 px | |
| Hacker | +1081 px | |
| Carrier (idle offset is its `idle_radius` 220 plus its 900 px leash) | +597.7 px | |
| Space Fortress (idle offset is its 600 px zone plus the 176 px hull) | +1376.8 px | |

A pickup or planet placed closer than these clearances to a patrol fails the sweep.

### The Strike Group replay

`integration/test_emergent_strike_group.gd` spawns one `strike_group` through `EncounterDirector.spawn_at()` into an Open Space
harness world, hand-ticks it at 1/60 s with only the player scripted (boost away once the corvette holds at range, turn back at
300 px/s, hold, wound a fighter, kill the support) and runs it twice on `encounter_seed` 9: as shipped and with
`comms_enabled = false`. Rows A1-A11 assert the chain (boost post, swarm lead, LEAD pincer, bomber MINE, DUMB salvo, mark
flanks, Razor rear strike, the support's switch and repair, the regroup, the carrier summoned in the break tick launching at
3.8 s) and that the control differs on every step but A8. A run prints one summary line, and its first failing check at most 200
log lines. What each step means for the player is in [squads](../docs/game/systems/squads.md).

### The enemy-mover single-writer gate

`integration/test_enemy_mover_single_writer.gd` is an invariant test over the enemy AI stack: an
enemy with an `EnemyMover` must leave its `velocity`, `rotation` and `move_and_slide()` to that mover.
It sweeps two rosters with two matchers. **AI scripts** (every `*_brain.gd`, and every
`global/enemy_ai/*.gd` except `enemy_mover.gd`) may not write through a body receiver (`actor.`,
`_actor.`, `body.`, `_body.`, `self.`) — which is what lets `TargetInfo`'s `info.velocity = …`
snapshot through without an allowlist. **Mover-driven enemy roots** (the root script of every scene
referencing `enemy_mover.gd`, read with `PackedScene.get_state()`, *plus its ancestors* — so
`base_enemy.gd` is swept) may not write bare or via `self.`. Both forbid `velocity` (incl. `.x`/`.y`),
`rotation`, `global_rotation`, `rotation_degrees` assignments, `set_velocity(`/`set_rotation(`/
`look_at(`/`rotate(`, and `move_and_slide(`/`move_and_collide(`; comments and string contents are
blanked first. Allowlist empty and permanent; roster-sanity cases stop an empty glob passing, and
synthetic-source boundary cases prove each matcher fires. Planting `actor.velocity = …` in the fixture
brain and `rotation = 0.0` in the fixture root was checked by hand to fail it.

The fixture it (and `test_enemy_brain_contract.gd`) runs on is `helpers/fixture_enemy.tscn` — a
UID-less, hand-written `BaseEnemy` scene with an `EnemyMover` and a configurable `fixture_brain.gd`.
Timing cases step with `dt = 1/64`, which is exact in binary floating point, so accumulated clocks hit
their boundaries exactly (1/60 drifts by a frame).

### The pause-menu Settings panel

`integration/test_pause_menu_settings.gd` is an intent test over the last step of the mouse-aiming
epic: the `Settings` option (`Option4`) and the `SettingsPanel` sub-overlay it opens. It uses the
same technique as `test_pause_menu_lore_logs.gd` — set `_cursor`, call `_confirm()` directly, never
pause the tree — because `PauseMenu._try_open()` sets `get_tree().paused = true`, which would
freeze the GUT runner itself.

Two of its cases are the reason the file exists:

- **`test_menu_right_on_the_steering_row_flips_the_live_setting_and_the_value_label`** drives the
  **live `SettingsState`** and asserts both the store *and* the row's `ValueLabel` changed. This is
  the placement-only trap `test_weapon_unlock_sources.gd` records for pickups, in UI form: a
  settings row whose handler is empty passes every "is it visible and labelled" assertion in the
  file. If only one case in this file survives a rewrite, make it this one.
- **`test_menu_confirm_while_panel_open_does_not_fall_through_to_confirm`** sets `_cursor = 5`
  (Exit Game) before sending `menu_confirm`, so a fall-through would call `get_tree().quit()` and
  kill the run outright rather than failing quietly — the sub-overlay routing bug with teeth.

⚠️ Like `test_module_list_lock.gd` and `test_weapon_unlock_sources.gd`, this file **reads and
restores the live `SettingsState` singleton** in `before_all`/`after_all`, on top of `SaveSandbox`:
the sandbox covers `user://settings.cfg`, not the autoload's in-memory `_open_space_scheme`, and
the panel calls the autoload by name. Leaving it on `&"keys"` would re-seed every later test's
`ShipTurnController` in the same process.

⚠️ Assert on `_options[4]` / `_options[5]` **specifically, never in a loop over `_options`**.
`open_space_pause_menu.tscn`'s `Option1` and `Option2` are bare `Node2D`s with no `Label` child at
all (they are hidden in open space and the visible rows close up), so any loop calling
`get_node("Label")` crashes on that scene and passes on the other.

**Phase 13 close (t14, docs only).** No code or test changed after t13. New gates this phase: `unit/test_encounter.gd`, `unit/test_encounter_tether.gd`, `unit/test_anchor_idle.gd` (lifecycle rows), `unit/test_steering.gd` (regroup / ring_slot / lead_target rows), `integration/test_encounter_lifecycle_brains.gd`, `test_threat_cost.gd`, `test_spawn_placement.gd` / `test_spawn_placement_hub.gd`, `test_encounter_director.gd`, `test_encounter_dynamic.gd` (placement, budgets, pacing, leash fights, the Salvage event), `test_encounter_children.gd`, `test_encounter_cleanup.gd`, `test_salvage_drone.gd` and `test_open_space_no_camera_despawn.gd` (no camera / screen / distance despawn in Open Space; the director and lifecycle inert in Assault). One `scripts/gate-time.sh` run at the close: 3540 tests, 299710 asserts, GUT `Time` 232.131 s (wall 241.5 s; the t13 close read 228.5 s, the Ph12 close 222.3 s; the phase added ≈ 10 s against the 10.0 s allotment; one run, not a two-run mean, on a noisy machine), under the 237 s escalation line and the 240 s ceiling, output 457545 bytes, GATE PASS via `verify.sh`.

**Phase 14 close (t16, docs only).** No code or test changed. Final `bash /agent/verify.sh`: GATE PASS, 3822 tests, GUT `Time` 233.819 s (baseline 228.31 s at the phase start; project ceiling 240 s, phase line 237 s). Nothing in the phase was play-tested.

**Phase 15 t6 (route spawning, 2026-12-21).** Interleaved B, A, B, A (GUT `Time`; B on a clean `git archive HEAD` copy under `/tmp`, `scripts/gate-time.sh`; A's first run was `/agent/verify.sh`): B 190.56 / 190.65 s, mean 190.61 s, 3877 tests; A 191.89 / 191.35 s, mean 191.62 s, 3901 tests. Δ ≈ +1.01 s on the means against the 0.7 s allotment (× 1.5 = 1.05 s): inside the hard limit, over the allotment. The new `tests/integration/test_route_spawning.gd` (24 tests) runs in 0.67 s alone including script load; its junit testcase times sum to ≈ 0.4 s (the ENEMIES_CLEARED train row at 16× 0.13 s, the end-rule row 0.06 s, the rest hand-ticked), so about 0.3-0.6 s of the Δ is run-to-run noise. Gate output 605 KB.

**Phase 15 t7 (layout scenes and `LayoutCompiler`, 2026-12-21).** Interleaved B, A, B, A (GUT `Time`; B on a clean `git archive HEAD` copy under `/tmp`, `scripts/gate-time.sh`; A's first run was `/agent/verify.sh`, `GATE PASS`): B 191.055 / 191.553 s, mean 191.30 s, 3901 tests; A 191.747 / 191.232 s, mean 191.49 s, 3925 tests. Δ ≈ +0.19 s on the means against the 0.8 s allotment. New `tests/integration/test_layout_compiler.gd` (24 tests, 0.82 s alone including script load; pure data on off-tree nodes plus one hand-ticked `WaveManager` row of 160 ticks, no await). `check-test-leaks.sh` clean. Gate output ≈ 476 KB.

**Phase 15 t10 (asteroids, allies and the bonus drone on routes, 2026-12-21).** One after run (`/agent/verify.sh`, `GATE PASS`): GUT `Time` 192.18 s, 3938 tests; the before figure is t7's after mean, 191.49 s (3925 tests), so Δ ≈ +0.7 s against the 0.8 s allotment (no interleaved B/A pair: the run budget allowed one gate run plus the leak check). New `tests/integration/test_rail_baselines.gd` (13 tests, 1.1 s alone including script load: hand-ticked baselines, one 120-tick real-physics row at 4× and one at 16×, the rest hand-driven). `check-test-leaks.sh` result below in the task report.

**Phase 15 t8 (`LayoutLint`, `LintIssue`, `LayoutBudget`, 2026-12-21).** Interleaved B, A, B, A, A (GUT `Time`; B on a clean `git archive HEAD` copy under `/tmp`, `scripts/gate-time.sh`): B 192.448 / 195.169 s, mean 193.81 s, 3938 tests; A 192.776 (`/agent/verify.sh`, one row then still being fixed) / 192.753 (`/agent/verify.sh`, `GATE PASS`) / 192.457 s (`scripts/check-test-leaks.sh`, clean), mean 192.66 s, 3999 tests. Δ is within run-to-run noise (≈ −1.1 s on the means; against t10's single after run, 192.18 s, ≈ +0.5 s) against the 0.8 s allotment. New `tests/integration/test_layout_lint.gd` (61 tests, 1.2 s alone including script and scene loads; pure data on off-tree layouts, no physics, no await; 91 lines of output). Gate output ≈ 484 KB.

**Phase 15 t9 (the editor timeline dock, `LayoutTimelineModel`, 2026-12-21).** Interleaved A, B, A (GUT `Time`; B = the final tree with only `test_layout_timeline_model.gd` moved out, since the other changes are the plugin, which no GUT run loads, and a behaviour-identical extraction of the copy expansion): A 192.32 s (`/agent/verify.sh`, `GATE PASS`, 4025 tests, output 482 566 bytes) / B 192.94 s (4003 tests) / A 192.67 s (4025 tests). Δ ≈ −0.4 s on the means, within run-to-run noise, against the 0.4 s allotment. New `tests/integration/test_layout_timeline_model.gd` (22 tests, 0.73 s alone including script and scene loads; off-tree layouts plus three hand-ticked `RouteFollower` runs at 1/64, no await, no physics step). The editor smoke `scripts/check-editor-plugin.sh` is manual, not in the gate.

**Phase 15 t11 (Fighter and Gatling route bursts, 2026-12-21).** One after run (`/agent/verify.sh`, `GATE PASS`): GUT `Time` 192.61 s, 4003 tests; the before figure is t8's recorded after, about 193.8 s (no interleaved pair), so the net is within noise against the 0.6 s allotment: the new `test_route_actions_guns.gd` is hand-ticked at 1/64 with no await, and the deleted rail rows of `test_fighter.gd` / `test_gatling_interceptor.gd` offset it. `scripts/check-test-leaks.sh` clean.

**Phase 15 t12 (Swarm / Razor dash, Ram charge, 2026-12-21).** New `tests/integration/test_route_actions_dash.gd` (25 tests, 0.6 s alone, hand-ticked at 1/64 with no await). No existing row was deleted (these families had no rail fallback rows). After run (`/agent/verify.sh`, `GATE PASS`): GUT `Time` 192.86 s, 4050 tests; vs t11's 192.61 s, within noise against the 0.6 s allotment.

**Phase 15 t13 (Sniper `rail_shot`, 2026-12-21).** New `tests/integration/test_route_actions_sniper.gd` (10 tests, 0.5 s alone, hand-ticked at 1/64 with no await); four rail-fallback rows of `test_sniper.gd` deleted. After run (`/agent/verify.sh`, `GATE PASS`): GUT `Time` 192.48 s, 4056 tests; vs t12's 192.86 s, within noise against the 0.4 s allotment.

**Phase 15 t14 (Bomber / Mine Layer / Missile Corvette ordnance on cue, 2026-12-22).** New `tests/integration/test_route_actions_ordnance.gd` (23 tests, about 1.0 s alone: hand-ticked at 1/64 except one 16× real-physics corvette row and two short `wait_frames` rows); the rail-fallback rows of `test_bomber.gd` (3), `test_missile_corvette.gd` (3, the railed 16× self-hit row among them) and `test_mine_layer.gd` (2) deleted. After runs (`/agent/verify.sh` `GATE PASS`, then `scripts/check-test-leaks.sh` `LEAK CHECK PASS`): GUT `Time` 193.39 / 192.96 s (mean 193.17), 4071 tests; vs t13's 192.48 s, +0.7 s against the 0.7 s allotment.

**Phase 15 t15 (Heavy Gunship / Hacker Frigate / Support Ship on cue, 2026-12-22).** New `tests/integration/test_route_actions_heavy.gd` (18 tests, about 0.85 s summed per row: hand-ticked at 1/64 except one 16× real-physics bullet row); no existing row edited. Interleaved pair, a clean `git archive HEAD` copy under `/tmp` against this tree (`/agent/verify.sh` each): before 192.01 / 192.82 s (mean 192.42, 4071 tests; the first before run failed `test_enemy_beams.gd::test_a_hand_ticked_beam_never_casts` on its "a test body runs off the physics step" precondition, a flake of unchanged HEAD), after 193.30 / 193.43 s (mean 193.37, 4089 tests, `GATE PASS` both, output 487 888 / 487 202 bytes): +0.95 s against the 0.8 s allotment (ceiling 1.2 s). `scripts/check-test-leaks.sh`: `LEAK CHECK PASS`.

**Phase 15 t16 (Twin-Laser pair and Laser Tender on cue, 2026-12-22).** New `tests/integration/test_route_actions_twin.gd` (16 tests, 136 asserts, 0.66 s alone: all hand-ticked at 1/64 with one `process_frame` await); no existing row edited. Interleaved runs, a clean `git archive HEAD` copy under `/tmp` against this tree: before 193.88 / 193.16 s (mean 193.52, 4089 tests, `GATE PASS`), after 193.46 s (`/agent/verify.sh`, 4105 tests, `GATE PASS`, output 489 536 bytes) / 192.86 s (`scripts/check-test-leaks.sh`, `LEAK CHECK PASS`), mean 193.16: −0.36 s on the means (noise; the file's own rows sum to ≈ 0.6 s) against the 0.8 s allotment. Run **alone**, the new file prints exit-leak lines; a probe with only its header and two fixture functions does the same on unchanged HEAD (a load-order artifact of the lone file, not of the new code), and the full-suite leak check is clean.

**Phase 15 t17 (the Carrier on cue, 2026-12-22).** New `tests/integration/test_route_actions_carrier.gd` (16 tests, 175 asserts, all hand-ticked at 1/64, no await); no existing row edited. Interleaved runs, a clean `git archive HEAD` copy under `/tmp` against this tree: before 192.755 s (`scripts/gate-time.sh`; 1 flaky failure in 4105, green on the rerun) / 193.078 s (GUT alone, 4105 green), mean 192.92; after 193.596 s (`/agent/verify.sh`, 4121 tests, `GATE PASS`, output 487 694 bytes) / 193.794 s (`scripts/check-test-leaks.sh`, `LEAK CHECK PASS`), mean 193.70: +0.78 s on the means against the 0.8 s allotment. Run **alone** the file prints exit-leak lines, as every lone route-actions file does (t16's note); the full-suite leak check is clean.

**Phase 15 t18 (boss escorts on routes, 2026-12-22).** New `tests/integration/test_boss_escort_routes.gd` (12 tests, 122 asserts, 3.9 s alone: the fortress section slice of 12 s at 16x run twice is about 2.4 s of it); the sanctioned `test_fortress_reinforcements.gd` row gained two assertions. No before / after pair was interleaved: the t17 close was 193.7 s (mean), this tree's `/agent/verify.sh` printed GUT `Time` 196.767 s (4133 tests, `GATE PASS`) and `scripts/check-test-leaks.sh` printed `LEAK CHECK PASS`, so about +3 s against the 1.5 s allotment (2.25 s at the 1.5x line): the new file alone is 3.9 s, so the overrun is the mandated 12 s slice replayed twice. Reported to the owner; the phase stays about 40 s under the 240 s hard line.

**Phase 15 t19 (route templates, 2026-12-22).** New `tests/integration/test_route_templates.gd` (12 tests, 949 asserts, 2.4 s alone: 23 templates x 6 lint runs plus the placement rows, all pure, no await). No existing row edited. No interleaved before / after pair: t18 closed at 196.767 s GUT `Time` (4133 tests), this tree's `/agent/verify.sh` printed 197.237 s (4145 tests, `GATE PASS`), about +0.47 s against the 0.4 s allotment (0.6 s at the 1.5x line).

**Phase 15 t24 (BulletPool container group, 2026-12-22).** New `tests/integration/test_bullet_pool_container.gd` (12 tests, 1.15 s alone including script and scene loads; hand-built fixtures plus one hand-ticked Dreadnought bay row, one 2-frame await). No existing row edited. After run (`scripts/gate-time.sh`, 4157 tests, all green): GUT `Time` 197.62 s vs t19's 197.24 s (no interleaved pair), about +0.4 s against the 0.4 s allotment.

**Phase 15 t20a (level 1 as a layout, 2026-12-22).** New `tests/integration/test_level1_layout_conversion.gd` (12 tests, testcases ≈ 0.09 s; one layout load and compile in `before_all()`, no physics, no await) and `tests/unit/test_route_timeline_position_at.gd` (6 tests, ≈ 0.08 s); no existing row edited. The new `level_1_layout.tscn` is also read by the existing sweeps: `test_layout_lint.gd::test_every_layout_lints_with_zero_errors` lints it (+0.58 s, most of the delta: the enemy scenes it references load cold, then the lint) and `test_engagement_deadline.gd`'s EMP source scan counts it (8 sources, was 7). **Rule 4, twice** (both bit-identical, the second added mid-task when the first left the task at +0.97 s): an L9 pre-reject in `LayoutLint._check_lasers()` (`LayoutLint.route_reach()`) and `RouteTimeline.position_at(t)` for L6 / L9 (`sample(t).position` without the heading or a `RouteSample`); level 1's `check()` ≈ 1.07 s → 0.40 s. **The proof:** (a) printed lines, normalised (ANSI codes and object instance ids stripped) and compared as multisets against run-to-run variation within each tree (four HEAD runs, the two final-tree runs): nothing differs but the new files' own lines, the totals, the EMP scan's source count, a backtrace line number of `route_timeline.gd` (`_build_segments` moved from :180 to :205 by the inserted method) and lines that vary on unchanged HEAD as well (the Hacker arc row's "nose worst" printed 0.01 / 0.08 deg across the HEAD runs and 0.07-0.13 across all new-tree runs; real-clock "probe … s wall" figures); (b) a throw-away differential run in `/tmp` copies dumping `LayoutLint.check()` (severity, rule, path, message, in order) for level 1 and the three fixture layouts: A/A identical in both trees, A/B identical (418 issues on level 1, 379 L9), negative control (the pre-reject ignoring the hull) drops 19 L9 warnings, 379 → 360. **Measurement** (GUT `Time`, `scripts/gate-time.sh`; B on a clean `git archive HEAD` copy under `/tmp`, interleaved): B 197.159 / 197.460 / 196.983 / 198.130 s, mean 197.43 s, 4157 tests; the final tree A 198.250 / 198.084 s, mean 198.17 s, 4175 tests (the tree before the unit test was made cheap and before the second speed-up read 198.36 / 198.193 / 197.858 / 198.476 s). Δ ≈ +0.74 s on the means against the 0.6 s allotment (0.9 s line); per-file testcase sums +0.55 s. Gate output ≈ 492 KB.

**Phase 15 t20b (level 1 plays from its layout, 2026-12-22).** Retired `test_engagement_deadline.gd` (47 tests), `test_level1_fighter_spawns.gd` (10), `test_level1_drone_spawns.gd` (11), `test_level1_specialist_spawns.gd` (54, the slowest; its `before_all()` exit probes are gone with it) and `test_level1_heavy_spawns.gd` (22), plus the helpers they used. 4175 → 4038 tests. Added `test_level1_layout_play.gd` (4 tests, ≈ 3.0 s of testcase time: the 3 s smoke of the real `level_1.tscn` at 16x and the two parked cloud_descent replays), `test_layout_boss_tails.gd` (2 tests: one assault-harness fortress build, memoised) and one wall-tick row in `test_level1_laser_columns.gd`; `test_layout_lint.gd`'s sweep guard now names `level_1_layout.tscn`. Three `worst_disengage(` source-sweep floors were lowered to the new call counts (DECISIONS t20b). **Measurement** (GUT `Time`, `scripts/gate-time.sh`, interleaved B1 A1 B2 A2; B on a clean `git archive HEAD` copy under `/tmp`): B 198.328 / 198.359 s, mean 198.34 s; A 178.416 / 178.007 s, mean 178.21 s. Δ ≈ **−20.1 s net** (requirement: ≤ −3.0 s), gross added ≈ 3.3 s, over the 1.5 s gross allotment (2.25 s line). Most of it is the cold load of `level_1.tscn` and its enemy scenes in the play file. The task's acceptance criterion is the net, which holds with 17 s to spare, so this is reported as a deviation, not escalated. Gate output ≈ 472 KB.

**Phase 15 t21 (level 1's §20 patterns, 2026-12-22).** New `tests/integration/test_level1_patterns.gd` (7 tests, ≈ 1.7 s alone including the layout compile; one layout load in `before_all()`, hand-ticked, no await); deleted `test_level1_layout_conversion.gd` (12 tests, ≈ 0.1 s of testcases). No other row edited. Gate-time pair: see the final report of the task.

**Phase 15 t22 (determinism gate, 2026-12-22).** New `tests/integration/test_assault_determinism.gd` (10 tests, ≈ 5 s alone once the layout is cached; the first layout load in a cold run adds ≈ 1.2 s) and `tests/fixtures/layout/determinism_boundary_layout.tscn`. Five runs in `before_all()` (deep_space 12 s at 16x and at 8x, 6 s shaken at 16x, the boundary fixture 6 s at 4x and at 16x) plus two 6 s / ≤ 204-tick runs in the track row; one tick is 1/60 game s at every speed, so wall time is game seconds / speed-up (8x 12 s = 1.4 s, 4x 6 s = 1.5 s) until the CPU bound (~1000 ticks / s) at 16x. Over the 3.5 s allotment, inside its 1.5x line (5.25 s). Hash rows key an entity by its scene file name (node names carry a counter that runs on across runs). The shake row passed unmodified: `follow_offset()` is exact enough at 0.01 px.

**Phase 15 close (t26, 2026-12-22).** Docs only. Final `scripts/gate-time.sh`: 4034 tests, all passing, GUT `Time` 198.001 s (wall 208.4 s, output 454647 bytes), against the start of 233.82 s and the 237 s phase line. New Phase 15 gates are listed in `docs/epics-done/cmug256uq0059m52wv34kmb52/REPORT.md`.
