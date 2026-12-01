## The Dreadnought test fixture (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6.1; Phase 12 t6, task plan docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md).
## Every Dreadnought suite spawns through it, so "quiet", the hand tick and the part kills mean the same thing in every file.
##
## `spawn(h, opts)` options (all optional):
##   pos      Vector2     spawn position (default (640, 360))
##   props    Dictionary  config field -> value, written on the private config copy before `add_child()`
##   quiet    bool        default true: silences the boss THROUGH FIELDS THE BRAIN READS (attack caps 0, escort caps 0, `ram_first_delay` 1e6). Mount cooldowns live
##                        in the mount scenes, so config cooldowns would silence nothing.
##   ram      bool        with `quiet`, leave `ram_first_delay` at its shipped value
##   engaged  bool        the brain's `start_engaged` (default true)
##   anchor   Vector2     the brain's `patrol_anchor`
##   seed     int         the brain's `rng_seed` (default 1201)
##   physics  bool        default false: the boss's own `_physics_process` is switched off (hand-driven rows; real-physics rows that meet the authored geometry).
##                        True leaves it running (rows that need the boss's own tick on real physics).
##   bare     bool        default false: every part's `MountSlots` is freed before `add_child()`, so no mount or pool is built (Ph12 t8, the plan's pre-approved
##                        gate-time lever, §2.6.1). ONLY for rows that assert nothing about weapons (the t7 movement rows); weapon, density, ram and bay rows
##                        never use it. A bare spawn also draws a different rng sequence (the mounts' 16 setup draws are gone).
## An unknown config key is refused BEFORE anything is instantiated: `push_error` and null (nothing leaks; a renamed field fails loudly).
##
## `hand_tick(d, dt)`: the fortress pattern. A hand-ticked `move_and_slide()` moves by the idle delta, so the position is rewritten from the velocity.
## `damage_part` / `kill_part` go through the part's real absorb path (`HurtBox.area_entered` with a `HitBox`), breaking a live bubble first.
## `ladder(d, steps)`: each step a part id (killed) or `[id, ratio]` (that part damaged down to `floori(ratio * max_health)`).
extends RefCounted

const SCENE: PackedScene = preload("res://assault/scenes/enemies/dreadnought/dreadnought.tscn")
const DEFAULT_POS := Vector2(640.0, 360.0)
const DEFAULT_SEED := 1201
## The quiet writes (`ram_first_delay` is added unless `opts.ram`).
const QUIET := {
	"max_concurrent_attacks": 0, "critical_max_concurrent_attacks": 0, "escort_cap_open_space": 0, "escort_cap_assault": 0,
}
const QUIET_RAM := {"ram_first_delay": 1e6}


static func spawn(h, opts: Dictionary = {}) -> Dreadnought:
	var writes := {}
	writes.merge(opts.get("props", {}), true)
	if opts.get("quiet", true):
		writes.merge(QUIET, true)
		if not opts.get("ram", false):
			writes.merge(QUIET_RAM, true)
	var probe := DreadnoughtConfig.new()
	for key in writes:
		if not (StringName(key) in probe):
			push_error("dreadnought_fixture: DreadnoughtConfig has no field '%s'" % key)
			return null
	var d := SCENE.instantiate() as Dreadnought
	if opts.get("bare", false):
		for part in d.get_node("Modules").get_children():
			var slots := part.get_node_or_null(^"MountSlots")
			if slots != null:
				part.remove_child(slots)
				slots.free()
	for key in writes:
		d.config.set(key, writes[key])
	var brain := d.get_node("Brain") as DreadnoughtBrain
	brain.rng_seed = int(opts.get("seed", DEFAULT_SEED))
	brain.start_engaged = bool(opts.get("engaged", true))
	if opts.has("anchor"):
		brain.patrol_anchor = opts["anchor"]
	d.global_position = opts.get("pos", DEFAULT_POS)
	h.root.add_child(d)
	if not opts.get("physics", false):
		d.set_physics_process(false)
	return d


## One hand-driven tick: the boss's own `_physics_process`, then the position written from the velocity.
static func hand_tick(d: Dreadnought, dt: float) -> void:
	d.set_physics_process(false)
	var before := d.global_position
	d._physics_process(dt)
	d.global_position = before + d.velocity * dt


## [param amount] damage on part [param id] through its real absorb path; a bubble that is up is broken first by one hit of its points (absorbed whole).
static func damage_part(d: Dreadnought, id: StringName, amount: int) -> void:
	var p := d.part(id)
	if p == null or p.is_destroyed():
		return
	var shield := _live_bubble(p)
	if shield != null:
		_deliver(d, p, shield.points())
	if amount > 0:
		_deliver(d, p, amount)


## Kills part [param id] (its bubble first, if up).
static func kill_part(d: Dreadnought, id: StringName) -> void:
	var p := d.part(id)
	if p == null or p.is_destroyed():
		return
	damage_part(d, id, p.health.current_health)


## Runs [param steps] in order: a part id is killed, `[id, ratio]` damages that part down to `floori(ratio * max_health)`.
static func ladder(d: Dreadnought, steps: Array) -> void:
	for step in steps:
		if step is Array:
			var p := d.part(step[0])
			if p != null:
				damage_part(d, step[0], p.health.current_health - floori(float(step[1]) * p.health.max_health))
		else:
			kill_part(d, step)


## The core HP at [param ratio] of its maximum, as `ladder()` leaves it (315 at 0.35 on the shipped 900).
static func core_ratio_hp(d: Dreadnought, ratio: float) -> int:
	return floori(ratio * d.part(Dreadnought.CORE).health.max_health)


static func _live_bubble(p: EnemyModule) -> EnemyShield:
	for child in p.get_children():
		var shield := child as EnemyShield
		if shield != null and not shield.is_queued_for_deletion() and shield.is_up() and shield.points() > 0:
			return shield
	return null


## One `HitBox` of [param damage] delivered through the part hurtbox's `area_entered` (the absorb path), then freed.
static func _deliver(d: Dreadnought, p: EnemyModule, damage: int) -> void:
	var hb := HitBox.new()
	hb.damage = damage
	d.get_parent().add_child(hb)
	hb.global_position = p.global_position
	p.hurt_box.area_entered.emit(hb)
	hb.free()
