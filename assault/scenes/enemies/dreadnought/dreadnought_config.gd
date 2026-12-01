## DreadnoughtConfig - tuning for the Dreadnought (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6, §2.16; Phase 12 t6, task plan
## docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md). Extends ShipConfig: `max_health` mirrors `core_health` (the armoured hull's bar, which only the core's
## death empties), `collision_damage` is the ARMOR touch, `score_value` the boss kill.
##
## Flat by design (test_config_instance_isolation.gd): every field is a plain number, so the shallow `ShipConfig.privatise()` copy is complete.
## Values are §2.16's unless marked [fortress] (the Space Fortress's, where §2.16 is silent). The phase rules themselves are `BossPhase` sub-resources on the
## scene's `PhaseDriver` / `EngineDriver`; `critical_core_ratio` must stay equal to the scene's `critical` ratio (pinned by test_dreadnought.gd).
## Movement (t7), weapons (t8), wake (t9), ram (t10) and bays (t11) append their own groups.
class_name DreadnoughtConfig
extends ShipConfig

@export_group("Parts")
## HP of each part (§2.16, judged against the fortress). The root `Health` is written to `core_health` (the death plumbing; hits never lower it).
@export var torpedo_tube_health: int = 200
@export var missile_rack_health: int = 220
## Each of the two broadside batteries.
@export var broadside_health: int = 260
@export var shield_generator_health: int = 160
@export var core_health: int = 900
## Each of the two engines.
@export var engine_health: int = 240

@export_group("Shield")
## The generator's bubble on the core and both engines (Ph11 sector shields): points, regen delay and time (s), reboot after a break (s) ...
@export var shield_capacity: int = 120
@export var shield_regen_delay: float = 3.0
@export var shield_regen_seconds: float = 4.0
@export var shield_reboot_seconds: float = 6.0
## ... and its radius over the part hurtbox's half-diagonal (px).
@export var shield_pad: float = 10.0

@export_group("Phases")
## `critical` is entered once the core is at or below this share of its health. Equal to the scene's `BossPhase.health_ratio`.
@export var critical_core_ratio: float = 0.35
## In `critical` the core light alternates COMMIT / OFF every this many seconds [fortress].
@export var core_blink_period: float = 0.25
## In `crippled` the emergency lights toggle every this many seconds (judgement: visibly faster than the core blink).
@export var emergency_strobe_period: float = 0.2

@export_group("Death")
## Seconds the wreck stays in the tree after the core dies [fortress] ...
@export var death_sequence_duration: float = 2.4
## ... with this many chained blasts (`BossDeathSequence`) [fortress].
@export var death_blast_count: int = 10

@export_group("EMP")
## Every EMP window on the Dreadnought is this share of the source's (Ph11 owner choice 6; every source, never while dying).
@export var emp_factor: float = 0.4

@export_group("Attacks")
## How many WEAPON parts may be committed (a mount in TELEGRAPH or FIRE) at once; a broadside side counts once (`DreadnoughtBrain.attack_gate_for`) ...
@export var max_concurrent_attacks: int = 2
## ... and once `critical` or `crippled` has been entered.
@export var critical_max_concurrent_attacks: int = 3

@export_group("Escorts")
## Live escort caps (Ph11 fortress caps) and the launch boost [fortress]. Read by `BossReinforcements` (bays arrive in t11).
@export var escort_cap_open_space: int = 6
@export var escort_cap_assault: int = 4
@export var escort_boost_speed: float = 300.0
@export var escort_boost_seconds: float = 0.4

@export_group("Ram")
## Seconds after `critical` before the first ram may line up (t10 reads it).
@export var ram_first_delay: float = 2.0
