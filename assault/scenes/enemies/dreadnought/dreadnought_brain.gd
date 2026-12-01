## The Dreadnought's brain (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6; Phase 12 t6 built this shell, task plan
## docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md). t7 adds the movement (the hunt on long arcs, jets, listing, crippled), t8 the weapons and the per-part gate's
## own-ordnance separation, t9 the wake, t10 the ram, t11 the bays; each fills the hooks below without changing their names.
##
## What the shell does: ticks the Dreadnought's `BossReinforcements` (held while not engaged), hears BOTH phase tracks through `on_boss_phase(track, phase_id)`
## (`&"hull"`: hunting -> critical; `&"engines"`: twin_engines -> listing -> crippled), keeps the per-part attack gate (`attack_gate_for()`: the cap counts
## committed WEAPON parts, a broadside side once; 2, or 3 once `critical` or `crippled` has been entered), silences every attached mount when an EMP window
## starts (`on_emp_started()`) and when the Dreadnought dies (`silence()`), and refuses tows.
##
## TWO KINDS OF PHASE, NEVER MIXED: the boss phase tracks (two `BossPhaseDriver`s on the root) and this brain's own movement `Phase` below (append-only).
## `phase` is a FIELD, not the `phase()` the epic plan's API lists: GDScript cannot declare both, and the every-phase tow sweep writes `brain.phase = ...`.
##
## Requests only (single-writer gate): this brain never writes the body's velocity or rotation.
class_name DreadnoughtBrain
extends EnemyBrain

## Append-only. IDLE / NOTICING / RETURNING: the Open Space hub idle; ENTER: the Assault entry; HUNT ... HOLD: engaged (t7, t10).
enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }

const TRACK_HULL := &"hull"
const TRACK_ENGINES := &"engines"

## Written by the root before `bind()` (the private copy).
var config: DreadnoughtConfig = DreadnoughtConfig.new()
var phase: Phase = Phase.IDLE
## Open Space: skip the hub idle and hunt at once (the fixture's default; t7 reads it).
var start_engaged: bool = false
## Open Space: the centre of the hunting zone (t7, t14). INF = where it spawned.
var patrol_anchor: Vector2 = Vector2.INF
## True in Assault (an arena exists), resolved by the root.
var assault: bool = false

var _host: Node2D
var _hull: ModularHull
var _reinforcements: BossReinforcements
## Track -> the last phase id it entered (the root forwards every entry while alive).
var _boss_phases: Dictionary = {TRACK_HULL: &"", TRACK_ENGINES: &""}
var _critical_reached: bool = false
var _crippled_reached: bool = false


## Hands the brain its host, its parts and its bays (called by the root in `_ready()`).
func bind(host: Node2D, hull: ModularHull, reinforcements: BossReinforcements) -> void:
	_host = host
	_hull = hull
	_reinforcements = reinforcements


func tick(delta: float) -> void:
	if _reinforcements != null:
		_reinforcements.tick(delta, is_engaged())


## HUNT ... HOLD: the weapons (t8), the wake (t9) and the bays (t11) run only then.
func is_engaged() -> bool:
	return phase >= Phase.HUNT


## A phase track entered [param phase_id] (`Dreadnought._on_phase_entered`, never once dying). t7-t11 add their consequences here.
func on_boss_phase(track: StringName, phase_id: StringName) -> void:
	_boss_phases[track] = phase_id
	if track == TRACK_HULL and phase_id == &"critical":
		_critical_reached = true
	elif track == TRACK_ENGINES and phase_id == &"crippled":
		_crippled_reached = true


## The last phase [param track] (`&"hull"` / `&"engines"`) entered, as this brain heard it (`&""` before the first).
func boss_phase(track: StringName) -> StringName:
	return _boss_phases.get(track, &"")


## How many WEAPON parts may be committed at once: `critical_max_concurrent_attacks` once `critical` OR `crippled` has been entered (either track; a later
## entry on the other track never lowers it), else `max_concurrent_attacks`. Read from the config, so the fixture's quiet 0 closes the gate.
func attack_cap() -> int:
	return config.critical_max_concurrent_attacks if _critical_reached or _crippled_reached else config.max_concurrent_attacks


## Every WEAPON mount's `telegraph_gate`, bound per part by the root (`attack_gate_for.bind(part_id)`; `TurretMount` calls it with no argument). True when
## [param part_id] is already committed (a broadside side's second and third mount ride on its first) or fewer than `attack_cap()` parts are. t8 adds the
## own-ordnance separation (fan rockets and torpedoes never in flight together).
func attack_gate_for(part_id: StringName) -> bool:
	if _part_committed(part_id):
		return true
	return committed_parts() < attack_cap()


## How many WEAPON parts have a mount in TELEGRAPH or FIRE right now.
func committed_parts() -> int:
	var n := 0
	if _hull == null:
		return n
	for part in _hull.modules():
		if part.role == EnemyModule.Role.WEAPON and _part_committed(part.module_id):
			n += 1
	return n


## True while the side jets burn (t7).
func jets_active() -> bool:
	return false


## The nose direction in world space (local +y; the Carrier convention).
func heading() -> Vector2:
	return Vector2.DOWN.rotated(actor.rotation) if actor != null else Vector2.DOWN


## An EMP window started: nothing this brain ticks may hang committed through it (the brain is not ticked for the window).
func on_emp_started() -> void:
	_scan_mounts()
	if _reinforcements != null:
		_reinforcements.tick(0.0, false)


## The Dreadnought's death started (after `suspend_ai()`; the root has powered every mount down).
func silence() -> void:
	_scan_mounts()


## A boss is never towed.
func accepts_tow() -> bool:
	return false


## §25 `movement` (t7 fills it): phase-driven fields only.
func movement_snapshot() -> Array:
	return []


## §25 `attacks` (t8 fills it).
func attacks_snapshot() -> Array:
	return []


## §25 `arena` (t9 fills it: the wake).
func arena_snapshot() -> Array:
	return []


func reinforcements() -> BossReinforcements:
	return _reinforcements


func _part_committed(part_id: StringName) -> bool:
	var part := _hull.module(part_id) if _hull != null else null
	if part == null:
		return false
	for mount in part.mounts():
		if not is_instance_valid(mount):
			continue
		var p := mount.phase()
		if p == TurretMount.Phase.TELEGRAPH or p == TurretMount.Phase.FIRE:
			return true
	return false


func _scan_mounts() -> void:
	if _hull == null:
		return
	for part in _hull.modules():
		for mount in part.mounts():
			if is_instance_valid(mount):
				mount.scan(0.0)
