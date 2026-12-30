## Invariant test: every assault enemy's contact HitBox deals the damage its `*_config.tres` says.
##
## NOT characterization. Config-driven enemy stats are a rule of `docs/standards/gdscript.md` (section 6):
## tuning lives in a `*_config.tres`, and a ramming enemy re-applies `collision_damage` in `_ready()`. A `.tres`
## field the runtime never reads is a silent lie in the balance data, not a quirk to pin. So a failure here is a bug to fix.
##
## ── Why this file exists ─────────────────────────────────────────────────────────────────────
##
## The base `ContactHitBox` node authored on every `BaseEnemy` subclass's scene defaults to
## `damage = 20` and knows nothing about `config`, which is only read at runtime. So every enemy
## that wants its configured `collision_damage` has to re-apply it in `_ready()` afterwards. Most
## do (`bomber.gd`, `fighter.gd`, `ram_corvette.gd`, `space_fortress.gd`) or author a
## different default directly on their own scene's node (`razor_drone.tscn`,
## `swarm_drone.tscn`, `ally_fighter.tscn` — 30/30/25 — with the script still re-applying where
## a config can override it).
##
## The `Gunship` did not, so `gunship_config.tres`'s `collision_damage = 30` was dead and the
## heaviest ship in the roster rammed for 20. Nothing could see it: the field parses, the enemy
## works, and no test read the HitBox. This file closes that hole for the whole roster at once, so
## the next enemy that forgets the re-apply fails the gate instead of shipping.
##
## ── Reading the table ────────────────────────────────────────────────────────────────────────
##
## The enemy with no `collision_damage` line in its `.tres` (`gatling_interceptor_config.tres`) inherits `ShipConfig`'s default of 20
## (`ship_config.gd:8`), which happens to equal the base helper's hardcoded 20. It is listed
## anyway: the assertion is still meaningful, and if that default ever moves the mismatch
## surfaces here rather than in playtesting.
##
## `bonus_drone` is the one deliberate exception — `bonus_drone.tscn` authors no `ContactHitBox`
## node at all, which is the correct realisation of its `collision_damage = 0`. `no_hitbox` marks
## that, and the test asserts BOTH halves (no HitBox *and* a config that agrees), so flipping the
## `.tres` to a non-zero value without touching the scene fails.
##
## ── Completeness guard (Enemy rework phase 2, t1) ────────────────────────────────────────────
##
## `ROSTER` is hand-maintained, so a new `BaseEnemy` scene under `assault/scenes/enemies/` would
## silently escape this sweep. `test_every_baseenemy_scene_is_in_the_roster` closes that gap with
## the same directory-sweep shape `test_enemy_hurtbox_geometry.gd`'s guard uses, scoped to
## `BaseEnemy`-rooted scenes only (`allies/` is out of scope here — `AllyFighter` is not a
## `BaseEnemy`, unlike that file's roster, which needs it for a different reason).
##
## ── Harness notes ────────────────────────────────────────────────────────────────────────────
##
## 1. **Each enemy is parented to a throwaway container `Node2D`, not to the test directly.**
##    `ExplosionEffect` parents its particles to `actor.get_parent()` and `BulletPool` reparents
##    bullets into the same place (`bullet_pool.gd:47`), so the enemy needs a parent it can
##    scribble on. Same rule as `test_boss_death_sequence.gd`.
## 2. **`_ready()` must actually run** — `health`/`hurt_box` are `@onready` and the whole config
##    application happens there — so every enemy is added to the tree, never just instantiated.
## 3. **Only DIRECT children are searched for the HitBox.** Bullets carry their own HitBox, but
##    they live under the enemy's `BulletPool`, and a modular boss's parts live under `Modules`.
##    Every entity in this roster authors its `ContactHitBox` as a direct scene child (named
##    exactly that, next to `HurtBox`/`Health`/`HitFlashAnimationPlayer`), so "direct child" is
##    unambiguous.
extends GutTest

## `scene`: the enemy to instantiate. `config_path`: its `.tres`, or "" when it has none.
## `no_hitbox`: this enemy is expected to carry no contact HitBox at all.
## `expected`: used only when `config_path` is "" — the damage the base helper hardcodes.
const ROSTER: Array[Dictionary] = [
	{
		"name": "bomber",
		"scene": "res://assault/scenes/enemies/bomber/bomber.tscn",
		"config": "res://assault/scenes/enemies/bomber/bomber_config.tres",
	},
	{
		"name": "missile_corvette",
		"scene": "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn",
		"config": "res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres",
	},
	{
		"name": "support_ship",
		"scene": "res://assault/scenes/enemies/support_ship/support_ship.tscn",
		"config": "res://assault/scenes/enemies/support_ship/support_ship_config.tres",
	},
	{
		"name": "mine_layer",
		"scene": "res://assault/scenes/enemies/mine_layer/mine_layer.tscn",
		"config": "res://assault/scenes/enemies/mine_layer/mine_layer_config.tres",
	},
	{
		"name": "defense_turret",
		"scene": "res://assault/scenes/enemies/defense_turret/defense_turret.tscn",
		"config": "res://assault/scenes/enemies/defense_turret/defense_turret_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "power_source",
		"scene": "res://assault/scenes/enemies/power_source/power_source.tscn",
		"config": "res://assault/scenes/enemies/power_source/power_source_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "shield_generator",
		"scene": "res://assault/scenes/enemies/shield_generator/shield_generator.tscn",
		"config": "res://assault/scenes/enemies/shield_generator/shield_generator_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "laser_emitter",
		"scene": "res://assault/scenes/enemies/laser_emitter/laser_emitter.tscn",
		"config": "res://assault/scenes/enemies/laser_emitter/laser_emitter_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "heavy_emplacement",
		"scene": "res://assault/scenes/enemies/heavy_emplacement/heavy_emplacement.tscn",
		"config": "res://assault/scenes/enemies/heavy_emplacement/heavy_emplacement_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "twin_laser_drone",
		"scene": "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn",
		"config": "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone_config.tres",
	},
	{
		"name": "laser_tender",
		"scene": "res://assault/scenes/enemies/laser_tender/laser_tender.tscn",
		"config": "res://assault/scenes/enemies/laser_tender/laser_tender_config.tres",
	},
	{
		"name": "hacker_frigate",
		"scene": "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn",
		"config": "res://assault/scenes/enemies/hacker_frigate/hacker_frigate_config.tres",
	},
	{
		"name": "hacker_disruptor",
		"scene": "res://assault/scenes/enemies/hacker_disruptor/hacker_disruptor.tscn",
		"config": "res://assault/scenes/enemies/hacker_disruptor/hacker_disruptor_config.tres",
	},
	{
		"name": "jamming_structure",
		"scene": "res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn",
		"config": "res://assault/scenes/enemies/jamming_structure/jamming_structure_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "sector_jammer",
		"scene": "res://assault/scenes/enemies/sector_jammer/sector_jammer.tscn",
		"config": "res://assault/scenes/enemies/sector_jammer/sector_jammer_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "pulsed_jammer",
		"scene": "res://assault/scenes/enemies/pulsed_jammer/pulsed_jammer.tscn",
		"config": "res://assault/scenes/enemies/pulsed_jammer/pulsed_jammer_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "bonus_drone",
		"scene": "res://assault/scenes/enemies/bonus_drone/bonus_drone.tscn",
		"config": "res://assault/scenes/enemies/bonus_drone/bonus_drone_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "salvage_drone",
		"scene": "res://assault/scenes/enemies/salvage_drone/salvage_drone.tscn",
		"config": "res://assault/scenes/enemies/salvage_drone/salvage_drone_config.tres",
		"no_hitbox": true,
	},
	{
		"name": "razor_drone",
		"scene": "res://assault/scenes/enemies/razor_drone/razor_drone.tscn",
		"config": "res://assault/scenes/enemies/razor_drone/razor_drone_config.tres",
	},
	{
		"name": "heavy_gunship",
		"scene": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn",
		"config": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres",
	},
	{
		"name": "carrier",
		"scene": "res://assault/scenes/enemies/carrier/carrier.tscn",
		"config": "res://assault/scenes/enemies/carrier/carrier_config.tres",
	},
	{
		"name": "space_fortress",
		"scene": "res://assault/scenes/enemies/space_fortress/space_fortress.tscn",
		"config": "res://assault/scenes/enemies/space_fortress/space_fortress_config.tres",
	},
	{
		"name": "dreadnought",
		"scene": "res://assault/scenes/enemies/dreadnought/dreadnought.tscn",
		"config": "res://assault/scenes/enemies/dreadnought/dreadnought_config.tres",
	},
	{
		"name": "gatling_interceptor",
		"scene": "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn",
		"config": "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres",
	},
	{
		"name": "fighter",
		"scene": "res://assault/scenes/enemies/fighter/fighter.tscn",
		"config": "res://assault/scenes/enemies/fighter/fighter_config.tres",
	},
	{
		"name": "ram_corvette",
		"scene": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
		"config": "res://assault/scenes/enemies/ram_corvette/ram_corvette_config.tres",
	},
	{
		"name": "swarm_drone",
		"scene": "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn",
		"config": "res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres",
	},
	{
		"name": "sniper",
		"scene": "res://assault/scenes/enemies/sniper/sniper.tscn",
		"config": "res://assault/scenes/enemies/sniper/sniper_config.tres",
	},
]

## `ShipConfig.collision_damage` default, and the `damage` every `BaseEnemy` subclass's scene
## authors on its `ContactHitBox` node. The two agreeing is what makes the config-less entries
## above assertable.
const SHIP_CONFIG_DEFAULT_DAMAGE: int = 20

## Top-level directories only, deliberately: `assault/scenes/enemies/` also holds loose scripts
## (`base_enemy.gd`, `enemy_path_mover.gd`), and a recursive walk would need to filter those out
## anyway. Mirrors `test_enemy_hurtbox_geometry.gd`'s `_ENEMY_DIRS`.
const _ENEMY_ROOT := "res://assault/scenes/enemies"


func _spawn(entry: Dictionary) -> BaseEnemy:
	var container := Node2D.new()
	add_child_autofree(container)
	var scene: PackedScene = load(entry["scene"]) as PackedScene
	assert_not_null(scene, "%s: scene failed to load" % entry["name"])
	var enemy := scene.instantiate() as BaseEnemy
	assert_not_null(enemy, "%s: root is not a BaseEnemy" % entry["name"])
	container.add_child(enemy)
	return enemy


## Direct children only — see harness note 3 in the file header.
func _contact_hitbox(enemy: BaseEnemy) -> HitBox:
	for child in enemy.get_children():
		var hb := child as HitBox
		if hb != null:
			return hb
	return null


func _expected_damage(entry: Dictionary) -> int:
	var path: String = entry["config"]
	if path.is_empty():
		return entry["expected"]
	var cfg := load(path) as ShipConfig
	assert_not_null(cfg, "%s: config failed to load as a ShipConfig" % entry["name"])
	return cfg.collision_damage


func test_every_enemy_contact_hitbox_matches_its_config() -> void:
	for entry in ROSTER:
		if entry.get("no_hitbox", false):
			continue
		var enemy := _spawn(entry)
		var hb := _contact_hitbox(enemy)
		assert_not_null(hb, "%s: has no contact HitBox as a direct child" % entry["name"])
		if hb == null:
			continue
		assert_eq(
			hb.damage,
			_expected_damage(entry),
			"%s: contact HitBox damage must equal its config's collision_damage" % entry["name"]
		)


## The exception, asserted from both sides so neither half can drift alone: the enemy adds no
## contact HitBox, AND its config asks for zero contact damage.
func test_bonus_drone_has_no_contact_hitbox_and_a_zero_damage_config() -> void:
	for entry in ROSTER:
		if not entry.get("no_hitbox", false):
			continue
		var enemy := _spawn(entry)
		assert_null(
			_contact_hitbox(enemy),
			"%s: is declared contact-harmless but carries a HitBox" % entry["name"]
		)
		assert_eq(
			_expected_damage(entry),
			0,
			"%s: adds no contact HitBox, so its config must ask for 0 collision damage" % entry["name"]
		)


## The second kind of harmless enemy, asserted from both sides: the Support Ship KEEPS its `ContactHitBox` (so the
## geometry gates hold) but its `ContactProfile` is NONE and the config asks for 0 — a `NONE` profile, not the Bonus
## Drone's missing-hitbox exception above.
func test_support_ship_is_harmless_through_a_none_profile_not_a_missing_hitbox() -> void:
	for entry in ROSTER:
		if entry["name"] != "support_ship":
			continue
		var enemy := _spawn(entry)
		assert_not_null(_contact_hitbox(enemy), "support_ship: keeps a contact HitBox")
		assert_eq(enemy.contact_profile.mode, ContactProfile.Mode.NONE, "support_ship: the profile is NONE")
		assert_eq(_expected_damage(entry), 0, "support_ship: and its config asks for 0")
		assert_eq(_contact_hitbox(enemy).damage, 0, "support_ship: so the box carries 0")
		return
	fail_test("support_ship is not in the roster")


## The specific regression this file was written for. Kept as its own named test so a failure
## reads as "the gunship stopped using its config" rather than as one line of a roster sweep. The Heavy Gunship (Phase 10 t4) is the
## legacy Gunship rewritten in place and keeps its 30.
func test_heavy_gunship_rams_for_its_configured_collision_damage() -> void:
	var entry: Dictionary = {}
	for e in ROSTER:
		if e["name"] == "heavy_gunship":
			entry = e
	var cfg := load(entry["config"]) as HeavyGunshipConfig
	assert_eq(cfg.collision_damage, 30, "heavy_gunship_config.tres is the source of truth for this test")
	assert_ne(
		cfg.collision_damage,
		SHIP_CONFIG_DEFAULT_DAMAGE,
		"the config must differ from the base helper's hardcoded value or this test is vacuous"
	)
	var gunship := _spawn(entry)
	var hb := _contact_hitbox(gunship)
	assert_not_null(hb, "heavy_gunship: has no contact HitBox as a direct child")
	if hb != null:
		assert_eq(hb.damage, cfg.collision_damage)


## The Carrier (Phase 10 t6): its ARMOR touch deals the 15 its config declares, never the scene's default.
func test_carrier_touches_for_its_configured_collision_damage() -> void:
	var entry: Dictionary = {}
	for e in ROSTER:
		if e["name"] == "carrier":
			entry = e
	var cfg := load(entry["config"]) as CarrierConfig
	assert_eq(cfg.collision_damage, 15, "carrier_config.tres is the source of truth for this test")
	var carrier := _spawn(entry)
	var hb := _contact_hitbox(carrier)
	assert_not_null(hb, "carrier: has no contact HitBox as a direct child")
	if hb != null:
		assert_eq(hb.damage, cfg.collision_damage)
	assert_eq(carrier.contact_profile.mode, ContactProfile.Mode.ARMOR, "carrier: the touch is an armoured shove")


# ── Completeness guard ────────────────────────────────────────────────────────

## Every `<dir>/<dir>.tscn` under `assault/scenes/enemies` whose root is a `BaseEnemy` must be in
## `ROSTER`, or its contact-damage config could drift dead and nothing here would notice — the
## exact hole the gunship fell through before this file existed. `DirAccess` precedent:
## `test_suite_integrity.gd:51`, `test_enemy_hurtbox_geometry.gd:317-336`.
func test_every_baseenemy_scene_is_in_the_roster() -> void:
	var rostered: Array[String] = []
	for entry in ROSTER:
		rostered.append(entry["scene"])
	var dir := DirAccess.open(_ENEMY_ROOT)
	assert_not_null(dir, "cannot open %s" % _ENEMY_ROOT)
	if dir == null:
		return
	for sub in dir.get_directories():
		var scene_path := "%s/%s/%s.tscn" % [_ENEMY_ROOT, sub, sub]
		if not ResourceLoader.exists(scene_path):
			continue
		var scene: PackedScene = load(scene_path) as PackedScene
		var probe: Node = scene.instantiate()
		var is_base_enemy: bool = probe is BaseEnemy
		probe.free()
		if not is_base_enemy:
			continue
		assert_true(
			rostered.has(scene_path),
			(
				"%s has a BaseEnemy root but is not in this file's ROSTER, so its contact-damage "
				+ "config could drift dead unnoticed. Add it."
			) % scene_path
		)
