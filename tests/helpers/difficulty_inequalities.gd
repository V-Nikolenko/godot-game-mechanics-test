## The registry of fairness inequalities every difficulty must keep (Phase 16, epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.3 "Fairness inequalities").
##
## A field that appears in an existing config inequality (a dodge, fairness or design bound an earlier phase asserted on shipped
## values) is either untagged or gets a DIFFICULTY_FLOORS / DIFFICULTY_CEILINGS entry that keeps the inequality at all four levels.
## Every such kept inequality over a tagged field is registered here, also one that holds unfloored with a wide margin. t3 created
## the registry empty; t4-t8 append their rules; t13 spawns each rule's scene at every level in its mask and fails on any message.
##
## A rule is a Dictionary:
##   name:   String, the rule name its design section fixes (e.g. "ram_post_freeze")
##   scene:  String, the res:// path of the scene t13 builds (an enemy, or the scene that carries the weapon object)
##   levels: int, a difficulty mask (bit = EnemyDifficulty.bit(level); EnemyDifficulty.MASK_ALL = all four). A bound that binds only
##           on Assault route ships (always Normal) is registered with EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL) only.
##   check:  Callable to a STATIC method of this script (never a lambda) taking the built entity, or the built weapon object, and
##           returning "" when the inequality holds, else a message with the numbers. Inside rules(), a bare static method name is
##           such a Callable: `"check": _check_ram_post_freeze`.
##   reason: String, why the rule exists (the inequality, and the earlier test that states it).
##
## To add one: write `static func _check_<name>(entity: Object) -> String`, then append its Dictionary in rules().
##
## No class_name: test-only, preload it. Pinned by tests/integration/test_difficulty_seam.gd (empty list, evaluate()).
extends RefCounted


## Every registered rule. Empty until t4-t8 add theirs.
static func rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	return out


## Runs one rule's check on a built entity (or weapon object): "" when the inequality holds, else "<name>: <message>". A malformed
## rule (no valid check, a lambda or bound method instead of a static method, a non-String result, no entity) is a message too, so
## t13 fails on it instead of skipping it.
static func evaluate(rule: Dictionary, entity: Object) -> String:
	var rule_name := str(rule.get("name", "<unnamed rule>"))
	var check: Variant = rule.get("check")
	if not check is Callable or not (check as Callable).is_valid():
		return "%s: no valid check Callable" % rule_name
	var call := check as Callable
	if call.is_custom():
		return "%s: the check is a lambda; it must be a static method of difficulty_inequalities.gd" % rule_name
	if not call.get_object() is Script:
		return "%s: the check is bound to an instance; it must be a static method" % rule_name
	if entity == null:
		return "%s: no built entity to check" % rule_name
	var result: Variant = call.call(entity)
	if not result is String:
		return "%s: the check returned %s, not a String" % [rule_name, type_string(typeof(result))]
	if (result as String).is_empty():
		return ""
	return "%s: %s" % [rule_name, result]
