class_name RocketState
extends State

signal weapon_changed(icon: Texture2D)

@export var actor: CharacterBody2D
@export var movement_controller: MovementController
@export var homing_count: int = 3  # upgradeable up to 8

const _EMPTY_ICON: Texture2D = preload("res://assault/assets/gui/weaponselector/icon_empty_slot.png")

@onready var cooldown_timer: Timer = $CooldownTimer
@onready var warhead_scene: PackedScene = preload("res://assault/scenes/projectiles/missiles/warhead/warhead_missile.tscn")
@onready var homing_scene:  PackedScene = preload("res://assault/scenes/projectiles/missiles/homing/homing_missile.tscn")

## The active Sub weapon of `LoadoutState` (a `SubWeaponResource.ALL_IDS` entry), or `&""` for none.
var _active_id: StringName = &""

func _ready() -> void:
	movement_controller.action_single_press.connect(_on_action)
	_active_id = LoadoutState.get_active_id(LoadoutState.Kind.SUB)
	LoadoutState.active_changed.connect(_on_active_changed)

## The HUD icon of the active sub-weapon; the empty slot's picture for none.
func get_current_icon() -> Texture2D:
	var sub: SubWeaponResource = SubWeaponResource.load_id(_active_id)
	return _EMPTY_ICON if sub == null else sub.hud_icon

## Public: the active sub-weapon's id, `&""` for none.
func get_active_id() -> StringName:
	return _active_id

## Public: switch to sub-weapon [param id] (`&""` = none; an unknown id is refused). Emits weapon_changed.
func select_sub_weapon(id: StringName) -> void:
	if id == _active_id:
		return
	if id != &"" and not id in SubWeaponResource.ALL_IDS:
		push_warning("RocketState: unknown sub-weapon '%s'" % id)
		return
	_active_id = id
	weapon_changed.emit(get_current_icon())
	EventBus.player_rocket_changed.emit(get_current_icon())

func _on_active_changed(kind: int, id: StringName) -> void:
	if kind == LoadoutState.Kind.SUB:
		select_sub_weapon(id)

func _on_action(key_name: String) -> void:
	if key_name == "switch_weapon":
		LoadoutState.cycle(LoadoutState.Kind.SUB)
	## Nothing equipped is checked first: no launch, no cooldown and no jammed refusal.
	elif key_name == "special_weapon" and _active_id != &"" and cooldown_timer.is_stopped():
		## Jammed (Phase 9 ability lock): refused before anything is launched or the cooldown starts. Checked after the
		## cooldown, so a press during it is no refusal. Duck-typed: an actor without the lock is never locked.
		if actor.has_method(&"allow_ability_press") and not actor.allow_ability_press():
			return
		_launch()
		cooldown_timer.start()

func _launch() -> void:
	match _active_id:
		&"missile_barrage":
			_launch_warhead()
		&"homing_missile":
			_launch_homing()

func _launch_warhead() -> void:
	for offset in [Vector2(-16, 26), Vector2(0, 36), Vector2(16, 26)]:
		var rocket: WarheadMissile = warhead_scene.instantiate()
		rocket.global_position = actor.global_position + offset.rotated(actor.rotation)
		rocket.rotation = actor.rotation
		add_child(rocket)

func _launch_homing() -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	# Sort enemies by distance so closer ones get priority targets
	enemies.sort_custom(func(a: Node, b: Node) -> bool:
		return (a as Node2D).global_position.distance_to(actor.global_position) \
			 < (b as Node2D).global_position.distance_to(actor.global_position)
	)
	for i in homing_count:
		var rocket := homing_scene.instantiate() as homing_missile
		# Spread rockets sideways so they don't stack
		var spread: float = (i - (homing_count - 1) * 0.5) * 7.0
		rocket.global_position = actor.global_position + Vector2(spread, -15).rotated(actor.rotation)
		rocket.rotation = actor.rotation
		# Round-robin: if more rockets than enemies, revisit enemies from the start
		if enemies.size() > 0:
			rocket.locked_target = enemies[i % enemies.size()]
		add_child(rocket)

func _on_cooldown_timer_timeout() -> void:
	pass
