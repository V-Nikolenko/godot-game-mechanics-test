## Invariant test: every shipped enemy type declares its `ShipConfig.threat_cost` (the encounter
## director's difficulty weight). Combat ships must be > 0; the non-combatants (bonus drone,
## salvage drone) must be 0. Values are pinned in `EXPECTED` so a retune is a visible diff.
extends GutTest

const _ENEMY_ROOT := "res://assault/scenes/enemies"
const NON_COMBATANT: Array[String] = ["bonus_drone", "salvage_drone"]

const EXPECTED: Dictionary = {
	"swarm_drone": 1, "razor_drone": 2, "fighter": 2, "laser_emitter": 2,
	"shield_generator": 2, "power_source": 1, "gatling_interceptor": 3,
	"support_ship": 3, "twin_laser_drone": 3, "defense_turret": 3,
	"jamming_structure": 3, "pulsed_jammer": 3, "sniper": 4, "bomber": 4,
	"ram_corvette": 4, "laser_tender": 4, "missile_corvette": 5, "mine_layer": 5,
	"sector_jammer": 5, "hacker_frigate": 6, "heavy_emplacement": 6,
	"hacker_disruptor": 7, "heavy_gunship": 10, "carrier": 16,
	"space_fortress": 30, "dreadnought": 30,
	"bonus_drone": 0,
}


## Returns one message per problem for `name` carrying `cost`.
func check_cost(name: String, cost: int) -> Array[String]:
	var problems: Array[String] = []
	if NON_COMBATANT.has(name):
		if cost != 0:
			problems.append("%s is a non-combatant and must cost 0, has %d" % [name, cost])
	elif cost <= 0:
		problems.append("%s is a combat ship and must cost > 0, has %d" % [name, cost])
	return problems


func _baseenemy_dirs() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(_ENEMY_ROOT)
	assert_not_null(dir, "cannot open %s" % _ENEMY_ROOT)
	if dir == null:
		return out
	for sub in dir.get_directories():
		var scene_path := "%s/%s/%s.tscn" % [_ENEMY_ROOT, sub, sub]
		if not ResourceLoader.exists(scene_path):
			continue
		var probe: Node = (load(scene_path) as PackedScene).instantiate()
		var is_enemy: bool = probe is BaseEnemy
		probe.free()
		if is_enemy:
			out.append(sub)
	return out


func _cost_of(sub: String) -> int:
	var cfg := load("%s/%s/%s_config.tres" % [_ENEMY_ROOT, sub, sub]) as ShipConfig
	return cfg.threat_cost if cfg != null else -1


func test_every_baseenemy_scene_declares_a_cost() -> void:
	for sub in _baseenemy_dirs():
		for problem in check_cost(sub, _cost_of(sub)):
			fail_test(problem)
		assert_true(EXPECTED.has(sub) or NON_COMBATANT.has(sub), "%s missing from EXPECTED" % sub)


func test_values_equal_the_table() -> void:
	for sub in EXPECTED:
		assert_eq(_cost_of(sub), EXPECTED[sub], "%s threat_cost" % sub)


func test_checker_reports_a_zero_cost_combat_entry() -> void:
	assert_eq(check_cost("fighter", 0).size(), 1)
	assert_eq(check_cost("fighter", 2).size(), 0)
	assert_eq(check_cost("bonus_drone", 0).size(), 0)
	assert_eq(check_cost("bonus_drone", 1).size(), 1)
