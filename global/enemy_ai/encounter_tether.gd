## The numbers an encounter hands one of its members: how it pursues, searches and gives up
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.3). Plain fields, written by the encounter director before the
## member's first tick and copied into the member's `AnchorIdle` by `EnemyBrain.new_anchor_idle()`; a brain never
## writes one. Every default is "off", so a member with `EnemyBrain.tether == null` - or with this tether left as it
## is - behaves exactly as an `AnchorIdle` always did (tests/unit/test_anchor_idle.gd, the differential row).
##
## Open Space only: Assault never builds an `AnchorIdle` (it has the engagement budget), so a tether is inert there.
class_name EncounterTether
extends RefCounted

## Actor -> `AnchorIdle.anchor` distance beyond which the member is LEASHED and flies home. 0 = no leash.
var leash_radius: float = 0.0
## Seconds a COMBAT member keeps pursuing after the target passes `lose_radius` (the FAR stretch). 0 = no grace.
var track_grace: float = 0.0
## Seconds spent at the last known position before going home. 0 = no search.
var search_seconds: float = 0.0
## `notice_time` multiplier for a NOTICING entered from SEARCHING or by damage (REENGAGE). The director sets 0.5.
var reengage_notice_factor: float = 1.0
## The member starts inbound: `AnchorIdle.engage_inbound()` is called as the idle is built.
var engage_on_spawn: bool = false
## This member's slot on the regroup ring round its anchor (`Steering.ring_slot`). One member = the anchor itself.
var slot_index: int = 0
var slot_count: int = 1
## A disc where the member never tracks or searches (the director sets the hub origin, radius 1000).
var no_search_center: Vector2 = Vector2.ZERO
var no_search_radius: float = 0.0
## The idle cost tier (Phase 14 t14, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.14): while IDLE, calm and far from the player,
## the member's brain thinks once every `EnemyBrain.IDLE_THINK_TICKS` ticks (`EnemyBrain.idle_tier_skip()`). Off = every tick, as before.
var idle_tier: bool = false
