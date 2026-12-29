class_name BaseEnemy
extends CharacterBody2D

signal died

## Share of a dying ship's velocity its wreck drifts with.
const WRECK_INHERIT := 0.25
## A plain ship smokes at or below this share of its max health, and only if that max is at least the second number
## (a smaller ship dies in one or two hits). See `_maybe_start_smoke()`.
const SMOKE_HEALTH_RATIO := 0.35
const SMOKE_MIN_MAX_HEALTH := 40

@onready var health: Health = $Health
@onready var hurt_box: HurtBox = $HurtBox
@onready var hit_flash_player: AnimationPlayer = $HitFlashAnimationPlayer
@onready var contact_hit_box: HitBox = get_node_or_null("ContactHitBox") as HitBox

## The direction the *art's nose* points in texture space, before any node rotation is applied.
## Default is nose-down, the Assault convention (the route follower's facing rule and `EnemyMover` read
## this). A ported enemy whose art points up sets `-PI / 2` instead — `atan2(dir.x, -dir.y)` equals
## `dir.angle() + PI / 2`, so its on-screen facing is unchanged from before it declared this.
@export var sprite_forward_angle: float = PI / 2

## Read by ScoreTracker via the enemy's ShipConfig — overridable per-enemy if needed.
var score_value: int = 0
## True ONLY when this enemy died from damage (so ScoreTracker can tell
## kill apart from off-screen escape on tree_exited).
var was_killed: bool = false
## True for bonus medal targets — they award points but do NOT count toward
## the wave-clear bonus.
var counts_toward_wave_clear: bool = true
## False for enemies ScoreTracker should not penalise on escape (e.g. bonus drones — see their
## config's `counts_as_escape`). Independent of `counts_toward_wave_clear`.
var counts_as_escape: bool = true

var _hit_effect: HitEffect
var _explosion_effect: ExplosionEffect

## Resolved in `_ready()`: the scene-authored `DefenseProfile` child if there is one, otherwise a
## default one (all `accepts_*` true, mask 1121) created on the fly.
var defense_profile: DefenseProfile

## Resolved in `_ready()` the same way: the scene-authored `ContactProfile` child, otherwise a default
## COLLISION one (the hitbox untouched, i.e. exactly the pre-profile behaviour). It owns what touching
## this enemy does — see `global/components/contact_profile.gd`. `suspend_ai()` arms it.
var contact_profile: ContactProfile

## The AI stack (docs/plans/cmug33ldn00d3m52wfe1j6fct/3-plan.md), resolved by type in `_ready()`: the
## first `EnemyBrain` / `EnemyMover` child, or null. With no brain, `_physics_process` is inert —
## every legacy enemy either has none or overrides `_physics_process` itself.
var _brain: EnemyBrain
var _mover: EnemyMover
var _ai_suspended: bool = false
## Set by a `RouteFollower` (Phase 15 t3): this ship flies an authored route; the follower is its only motion writer.
var _route_driven: bool = false

## The EMP window (Phase 9 §2.6): seconds left of the longest EMP, counted down with the `<= EMP_CLOCK_EPSILON` rule in
## `_physics_process`, and the blue-white overlay shown exactly while it runs (built on the first EMP).
const EMP_CLOCK_EPSILON := 1e-6
var _emp_left: float = 0.0
var _emp_static: EmpStatic

## The previous health seen by `_on_health_changed()`; -1 until the first call. Lets the hit feedback
## tell a hit (health went down) from a repair (it went up).
var _last_health: int = -1
## A capital ship has made its one wreck roll (`_maybe_leave_wreck()`).
var _capital_wreck_rolled: bool = false
## The death branch of `_on_health_changed()` has run: `Health` re-emits on every later hit, and a ship dies (and is paid for) once.
var _death_run: bool = false
## The nearly-dead look (Phase 19 t18): null until the ship first needs it.
var _smoke: LowHealthSmoke

## The difficulty this enemy is spawned at (Phase 16, epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.3): -1 takes
## the level from the game (`EnemyDifficulty.current()`). Set it before `add_child()`: it is read once, at the first
## `_enter_tree()`. A route ship (a child answering `finish_route`) ignores it and stays Normal.
var difficulty_override: int = -1

## The resolved difficulty (an `EnemyDifficulty.Level`); -1 until the first `_enter_tree()`. See `difficulty_level()`.
var _difficulty_level: int = -1
## The shared `.tres` `privatise_config()` last duplicated: the shipped values a difficulty is applied from. Read, never written.
## Null when the config in force was never a saved resource (an unsaved substitute); its own values then serve as shipped.
var _shipped_config: Resource
## The private copy `privatise_config()` made (or the unsaved config it found), to tell a later substitution from our own copy.
var _own_config: Resource

## Give this enemy a config resource of its own, at construction and again on tree entry.
##
## Both hooks are needed, and they close different windows:
##
## - `_init()` runs before `instantiate()` returns, so `config` is private for every write made
##   BEFORE the enemy enters the tree. `wave_manager.gd:177-181` applies spawn overrides in exactly
##   that gap, deliberately and with a comment saying so, so an `_enter_tree()`-only copy would
##   leave this project's own spawn-customisation idiom writing to the shared resource.
## - `_enter_tree()` catches a `config` that a `.tscn` override or `initial_props` substituted in
##   AFTER the constructor, and still runs before any CHILD's `_ready()` — which a boss with behaviour
##   children depends on (the Space Fortress's `DeathSequence` reads its host's `config` in its own `_ready()`).
##
## `ShipConfig.privatise()` is idempotent, so calling it twice costs one `duplicate()`.
## Pinned by `tests/integration/test_config_instance_isolation.gd`.
##
## The difficulty seam (Phase 16) rides the same two hooks: `privatise_config()` remembers the shared `.tres` as the shipped values,
## and the FIRST `_enter_tree()` resolves the level and, off Normal, tunes the private copy from the shipped values
## (`EnemyDifficulty.apply()`) and calls `_on_difficulty_applied()`, before any child's `_ready()` and the root's own (which copy
## config values onto patterns and brain vars). Once per enemy: a re-parent changes nothing. At Normal nothing is read or written.
## Pinned by `tests/integration/test_difficulty_seam.gd` and `test_difficulty_identity.gd`.
func _init() -> void:
	privatise_config()


func _enter_tree() -> void:
	privatise_config()
	if _difficulty_level < 0:
		_apply_difficulty()


## `ShipConfig.privatise(self)` plus the shipped capture the difficulty seam needs: whenever `config` still holds a saved resource (a
## shared `.tres` about to be duplicated) it becomes the shipped one. That is what follows a `.tscn` that reassigns `config` after
## `_init()` (the Hacker Disruptor, the Heavy Emplacement and the Sector / Pulsed Jammers): `_init()` captures the script default,
## then `_enter_tree()` sees the scene's variant `.tres` and captures it instead. Idempotent.
##
## **A test that writes config fields on one of those variant scenes before `add_child()` calls this, never
## `ShipConfig.privatise(enemy)`**: a copy made behind the seam's back is an unsaved config it did not make, so its current
## (written) values would serve as shipped and be scaled at a non-Normal difficulty instead of surviving.
func privatise_config() -> void:
	var cfg: Variant = get("config")
	if cfg is Resource:
		if not (cfg as Resource).resource_path.is_empty():
			_shipped_config = cfg
		elif cfg != _own_config:
			_shipped_config = null
	ShipConfig.privatise(self)
	var now: Variant = get("config")
	_own_config = now as Resource if now is Resource else null


## The difficulty this enemy was spawned at (an `EnemyDifficulty.Level`); NORMAL until it is resolved at the first `_enter_tree()`.
func difficulty_level() -> int:
	return EnemyDifficulty.Level.NORMAL if _difficulty_level < 0 else _difficulty_level


## Virtual (Phase 16): called once by the seam right after a non-Normal difficulty was applied to `config`, inside the root's
## `_enter_tree()`, before any child's `_ready()`. A family whose scene `BulletPool`s are sized from a tuned field grows them here:
## `pool.pool_size = maxi(pool.pool_size, <its static difficulty_pool_sizes(config)>)`. `@onready` vars are still null, so reach
## nodes with `get_node()`. Never called at NORMAL.
func _on_difficulty_applied(_level: int) -> void:
	pass


func _apply_difficulty() -> void:
	_difficulty_level = _resolve_difficulty()
	if _difficulty_level == EnemyDifficulty.Level.NORMAL:
		return
	var cfg: Variant = get("config")
	if cfg is ShipConfig:
		var shipped: Resource = _shipped_config if _shipped_config != null else (cfg as Resource).duplicate()
		EnemyDifficulty.apply(cfg, shipped, _difficulty_level)
		_on_difficulty_applied(_difficulty_level)


## A route ship first (always Normal: its route actions read the private config while the layout lint reads the shipped `.tres`),
## then `difficulty_override`, then the game's level. The follower is found by duck typing (`finish_route`), never by its class
## name: naming it here would close a script cycle that leaks at exit (the Phase 15 rule).
func _resolve_difficulty() -> int:
	for child in get_children():
		if child.has_method(&"finish_route"):
			return EnemyDifficulty.Level.NORMAL
	if difficulty_override >= 0:
		if difficulty_override < EnemyDifficulty.NAMES.size():
			return difficulty_override
		push_error("BaseEnemy: difficulty_override %d on %s is not an EnemyDifficulty.Level; Normal" % [difficulty_override, name])
		return EnemyDifficulty.Level.NORMAL
	return EnemyDifficulty.current()


func _ready() -> void:
	hurt_box.received_damage.connect(_on_received_damage)
	health.amount_changed.connect(_on_health_changed)
	defense_profile = _resolve_defense_profile()
	defense_profile.apply_to(hurt_box)
	contact_profile = _resolve_contact_profile()
	contact_profile.setup(self, contact_hit_box, health)
	_rotate_sprite()
	_resolve_ai()

	_hit_effect = HitEffect.new()
	add_child(_hit_effect)

	_explosion_effect = ExplosionEffect.new()
	add_child(_explosion_effect)

	# Propagate scoring fields from the subclass `config` property if it exists.
	# Subclasses (Fighter, RamCorvette, etc.) declare `@export var config:
	# SomeConfig` — Godot exposes that via get(), so we don't need to know the
	# concrete type here.
	var cfg: Variant = get("config")
	if cfg is ShipConfig:
		score_value = cfg.score_value
		counts_toward_wave_clear = cfg.counts_toward_wave_clear
		counts_as_escape = cfg.counts_as_escape
		if _mover != null:
			_mover.hazard_avoidance = cfg.hazard_avoidance
			_mover.hazard_margin = cfg.hazard_margin
			_mover.hazard_resistance = cfg.hazard_resistance


## The one AI tick: the brain decides, then the mover applies it — once per physics frame, on one
## clock. Inert without a brain or once `suspend_ai()` has run. A subclass that defines its own
## `_physics_process` (the gunship) replaces this entirely —
## GDScript does not chain virtual callbacks — so it keeps its legacy behaviour untouched.
## Deliberately never calls `set_physics_process(false)`: that would switch those overrides off too.
##
## An EMP window (`apply_emp`) is counted here FIRST, ahead of the no-brain return, so an enemy that answers EMP without a
## brain (a structure's `answers_emp()` override) still comes out of it. While it runs the brain is not ticked and the
## mover still steps (hazard drift and the corridor keep working; nothing requests a velocity). The brain ticks again on
## the tick the window ends.
##
## Past the EMP and rail branches, a brain with an encounter tether asks `EnemyBrain.idle_tier_skip()` (Phase 14 t14, the idle cost
## tier), which may skip the think of a calm, far IDLE member: the mover then repeats its last request and steps. A brain with no
## tether (Assault, scene-placed enemies) is ticked with `delta` itself and never asks, so the hot path pays one null check.
func _physics_process(delta: float) -> void:
	if _ai_suspended:
		return
	if _emp_left > 0.0:
		step_emp(delta)
		if _emp_left > 0.0:
			if _brain != null and _mover != null:
				_mover.step(delta)
			return
	if _brain == null:
		return
	if _brain.tether == null:
		_brain.tick(delta)  # no encounter (Assault, scene-placed, most tests): today's line, no tier bookkeeping on the hot path
	elif _brain.idle_tier_skip(delta):
		# The idle cost tier (Phase 14 t14): a calm, far IDLE member skips this think; the mover repeats its last request and still
		# steps, so drift, avoidance and the constraint run every tick. The next think gets the skipped time.
		if _mover != null:
			_mover.repeat_last_request()
			_mover.step(delta)
		return
	else:
		_brain.tick(_brain.think_delta)
	if _mover != null:
		_mover.step(delta)


## Hands the enemy over to something else (a route — `RouteFollower` calls this): the brain gets
## `on_suspended()` once, the mover halts (it zeroes velocity, so the mover stays velocity's only
## writer), and the tick above never runs again. A live EMP window ends on this call. Idempotent. Timer-driven fire (`AttackController`
## on `_process`) is not touched, so a rail-driven ship keeps shooting as it always has; a
## `driven_by_brain` controller stops with its brain.
func suspend_ai() -> void:
	if _ai_suspended:
		return
	_ai_suspended = true
	# The tick above returns at once from now on, so a live EMP window would never count down: end it here.
	_clear_emp()
	# A rail drives this enemy from now on, so it hurts on contact the way a rail enemy always has:
	# a no-op for COLLISION (every legacy enemy), and it arms RAMMING / EXPLOSIVE.
	if contact_profile != null:
		contact_profile.set_armed(true)
	if _brain != null:
		_brain.on_suspended()
	if _mover != null:
		_mover.halt()


func is_ai_suspended() -> bool:
	return _ai_suspended


## A `RouteFollower` drives this ship (Phase 15 t3). Duck-typed: the follower calls it on any actor that has it.
func set_route_driven(on: bool) -> void:
	_route_driven = on


func is_route_driven() -> bool:
	return _route_driven


## The routing question every EMP source asks (`EmpPulse` `TARGET_ENEMIES`, the player's EMP Blast): does an EMP do
## anything to this enemy? Default: `is_ai_driven() or is_route_driven()` (a brain and a mover, not on a rail; or a ship on an
## authored route, Phase 15 t3, whose `RouteFollower` holds the route and counts the window). A subclass with its own tangible EMP
## answer (a jammer) overrides it; every other structure, legacy enemy and railed ship answers false.
func answers_emp() -> bool:
	return is_ai_driven() or is_route_driven()


## An EMP hit (Phase 9 §2.6): nothing unless `answers_emp()`. The longest window wins. On a start the mover halts (a
## committed dash or charge ends; the ship stops dead), the brain hears `on_emp_started()` once and the `EmpStatic`
## overlay shows; for the window the brain is not ticked (no fire, no decision, the Assault budget frozen). The hurtbox,
## body and health are never touched: an EMP'd enemy can be shot. A suspended brain (a route-driven ship, Phase 15 t3) is never
## told and its halted mover is left alone; the overlay and the window are set as for any other ship. **Every override of this
## method keeps that guard** (`Carrier.apply_emp()`).
func apply_emp(seconds: float, _source: Node) -> void:
	if seconds <= 0.0 or not answers_emp():
		return
	var starting := _emp_left <= 0.0
	_emp_left = maxf(_emp_left, seconds)
	if not starting:
		return
	_show_emp_static(true)
	if _ai_suspended:
		return
	if _mover != null:
		_mover.halt()
	if _brain != null:
		_brain.on_emp_started()


## True while an EMP window runs.
func is_emp_disrupted() -> bool:
	return _emp_left > 0.0


## Seconds left of the running EMP window (0 outside one). Read-only: already set when `apply_emp` calls `brain.on_emp_started()`, so a brain can commit a
## move for exactly the window (the Carrier's crossing, Phase 10 t6).
func emp_seconds_left() -> float:
	return _emp_left


## One tick of the EMP window (`x -= delta`, over at `x <= EMP_CLOCK_EPSILON`, the Phase 9 clock rule). Public since Phase 15
## t3: a route-driven ship's own `_physics_process` is off, so its `RouteFollower` counts the window on its tick.
func step_emp(delta: float) -> void:
	_emp_left -= delta
	if _emp_left <= EMP_CLOCK_EPSILON:
		_clear_emp()
	elif _emp_static != null:
		_emp_static.step(delta)


## Ends a window now: clock and overlay.
func _clear_emp() -> void:
	_emp_left = 0.0
	_show_emp_static(false)


func _show_emp_static(on: bool) -> void:
	if _emp_static == null:
		if not on:
			return
		_emp_static = EmpStatic.new(_emp_static_radius())
		add_child(_emp_static)
	_emp_static.visible = on
	if on:
		_emp_static.restart()


## The body's circle radius (times its node scale) plus 8 px, or 24 px for a body that is not one circle.
func _emp_static_radius() -> float:
	var body := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body != null and body.shape is CircleShape2D:
		return (body.shape as CircleShape2D).radius * absf(body.scale.x) + 8.0
	return 24.0


## True when a brain and a mover drive this enemy right now: false for every legacy enemy (no brain)
## and for any enemy a rail has taken over.
func is_ai_driven() -> bool:
	return _brain != null and _mover != null and not _ai_suspended


## Offers this enemy a push from an ally (the Support Ship's escort). Returns true and nudges the
## enemy's own mover (the single writer of its motion) only when it is AI-driven, not mid-boost and
## its brain allows it (`EnemyBrain.accepts_tow()`: a committed or telegraphed attack is never moved
## by anyone but its own brain). The brain check also matters because `_physics_process` returns
## before `mover.step()` without a brain, so a nudge accepted there would never be applied.
func accept_tow(v: Vector2) -> bool:
	if not is_ai_driven() or _mover.is_boosting() or not _brain.accepts_tow():
		return false
	_mover.add_nudge(v)
	return true


## The mover's `max_speed`, or 0 without a mover (the escort sizes its tow from it).
func ai_mover_max_speed() -> float:
	return _mover.max_speed if _mover != null else 0.0


## Whether an ally may restore this enemy's health. `SpaceFortress` answers false.
func can_be_repaired() -> bool:
	return true


## Restores up to `amount` health and returns the HP actually restored (0 for a non-positive amount,
## a dead or dying enemy, one that refuses repair, or one already at full health). Never plays the
## hit flash or burst: `_on_health_changed()` only reacts to health going down.
func repair(amount: int) -> int:
	if amount <= 0 or health.current_health <= 0 or is_queued_for_deletion() or not can_be_repaired():
		return 0
	var before := health.current_health
	health.increase(amount)
	return health.current_health - before


func _resolve_ai() -> void:
	for child in get_children():
		if _brain == null and child is EnemyBrain:
			_brain = child
		elif _mover == null and child is EnemyMover:
			_mover = child


## Returns the scene-authored `DefenseProfile` child if there is one, so a scene that places one
## never gets a second, default-flagged profile alongside it.
func _resolve_defense_profile() -> DefenseProfile:
	for child in get_children():
		if child is DefenseProfile:
			return child
	var profile := DefenseProfile.new()
	add_child(profile)
	return profile


## Same shape as `_resolve_defense_profile()`: a scene-authored `ContactProfile` wins, otherwise a
## default (COLLISION) one is created, so every enemy has exactly one.
func _resolve_contact_profile() -> ContactProfile:
	for child in get_children():
		if child is ContactProfile:
			return child
	var profile := ContactProfile.new()
	add_child(profile)
	return profile


## Rotates a child `AnimatedSprite2D` 180° (the fighter). This is a child-sprite
## art correction, independent of `sprite_forward_angle`: that ship's animated art is drawn
## facing the opposite way from the body's own facing convention, and this rotation is what makes
## them agree on screen. It says nothing about the body's own rotation or facing.
func _rotate_sprite() -> void:
	var sprite := get_node_or_null("AnimatedSprite2D") as Node2D
	if sprite:
		sprite.rotation_degrees = 180.0

## Virtual damage hook: called whenever this enemy's `HurtBox` reports a hit. The default applies
## the damage to `health`. A subclass overrides this to change what a hit does — e.g. `RamCorvette`
## deflects every hit while a plate is alive, and the `SpaceFortress` and `Carrier` armoured hulls refuse every hit.
func _on_received_damage(damage: int) -> void:
	health.decrease(damage)

## Virtual death hook: called on every `health.amount_changed`. The default plays the hit-flash
## animation and hit burst when health went DOWN (a repair is silent), and on reaching 0 sets `was_killed`, emits `died`, plays the explosion
## and frees the enemy. A subclass overrides this to change what death does — e.g. `SpaceFortress`
## holds its wreck in the tree for `death_duration` seconds instead of freeing immediately.
## The death branch runs once (`_death_run`): a second lethal hit in the same frame returns at once. A subclass that does its
## own work at 0 HP ahead of `super` asks the latch first (`SalvageDrone`'s payout).
func _on_health_changed(current: int) -> void:
	if current == 0 and _death_run:
		return
	# Enemies start full and subclasses write health from config without a signal, so an unset
	# `_last_health` compares against max_health.
	var previous := health.max_health if _last_health < 0 else _last_health
	_last_health = current
	if current < previous:
		hit_flash_player.play("hit")
		_hit_effect.burst()
	_maybe_start_smoke(current)
	if current == 0:
		if OS.is_stdout_verbose():
			print("[Enemy] %s DESPAWNED (died) at position %.0f, %.0f" % [name, global_position.x, global_position.y])
		_death_run = true
		was_killed = true
		died.emit()
		# The smoke's own rule runs after this handler (it connected later), so stop it here, before the explosion.
		if _smoke != null:
			_smoke.deactivate()
		_explosion_effect.explode()
		_maybe_leave_wreck()
		queue_free()


## Creates the `LowHealthSmoke` the first time health falls to `SMOKE_HEALTH_RATIO`, so an unhurt ship costs nothing;
## from then on the component follows health itself (a repair stops it, a later hit restarts it). Not for a structure
## (no mover), a ship built from parts (`ModularHull`: its parts spark) or one under `SMOKE_MIN_MAX_HEALTH`.
func _maybe_start_smoke(current: int) -> void:
	if _smoke != null or _mover == null or current <= 0 or health.max_health < SMOKE_MIN_MAX_HEALTH:
		return
	if float(current) / float(health.max_health) > SMOKE_HEALTH_RATIO:
		return
	if get_children().any(func(child: Node) -> bool: return child is ModularHull):
		return
	_smoke = LowHealthSmoke.new()
	_smoke.threshold = SMOKE_HEALTH_RATIO
	var body := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body != null and body.shape != null:
		# A third of the body circle; a rectangle body counts as the circle inside it.
		var size := body.shape.get_rect().size * body.scale.abs()
		_smoke.emission_radius = minf(size.x, size.y) / 6.0
	add_child(_smoke)
	_smoke.setup(health)
	# `setup()` connects too late for the change that brought us here.
	_smoke.refresh()


## Maybe leaves a `Wreck` where this ship died (plan §2.9). Only a mover-driven enemy (one with a brain) does, and only
## when a `HazardContainer` exists AND `config.wreck_chance > 0`: the roll is drawn from the brain's seeded rng after
## those two checks, so a level without a container (every gate that builds its own world) draws nothing and its seeded
## runs are unchanged. The wreck inherits 25 % of the ship's velocity and is added through `spawn_into()`, which defers
## the attach: a real kill runs inside a bullet's `area_entered` flush, where adding a body is refused. Position,
## rotation and velocity are captured here. Never into the enemy container, never scored.
## A capital ship (`config.capital_wreck`) leaves its broken hull instead (Phase 19 plan §2.11), rolled at most once: its
## hull is several pieces, and `Health` re-emits on a second hit in the same frame. The two bosses call this at the end of
## their death sequence.
func _maybe_leave_wreck() -> void:
	if _brain == null or not is_inside_tree():
		return
	var cfg: Variant = get("config")
	if not cfg is ShipConfig or cfg.wreck_chance <= 0.0:
		return
	var container := Hazards.container(get_tree())
	if container == null:
		return
	var capital: StringName = cfg.capital_wreck
	if capital != &"":
		if _capital_wreck_rolled:
			return
		_capital_wreck_rolled = true
	if _brain.rng.randf() >= cfg.wreck_chance:
		return
	if capital != &"":
		WreckScenes.spawn_capital(capital, container, global_position, rotation, velocity * WRECK_INHERIT)
		return
	# The explosive roll follows a successful wreck roll, and is drawn only for ships that can leave one (plan §2.10).
	var explosive: bool = cfg.explosive_wreck_chance > 0.0 and _brain.rng.randf() < cfg.explosive_wreck_chance
	var scene := WreckScenes.scene_for(cfg.wreck_size, explosive)
	if scene == null:
		return
	var wreck := scene.instantiate() as Wreck
	wreck.drift_velocity = velocity * WRECK_INHERIT
	wreck.spawn_into(container, global_position, rotation)
