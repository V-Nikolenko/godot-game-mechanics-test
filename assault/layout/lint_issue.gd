@tool
class_name LintIssue
extends RefCounted
## One finding of `LayoutLint.check()` (Phase 15 t8, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.9). The gate fails on
## an ERROR; a WARNING is shown (editor dock, t9) and never fails anything.

## Append-only.
enum Severity { ERROR, WARNING }

var severity: Severity = Severity.ERROR
## The rule's name (`no_pop_in`, `clears_in_time` ...); see `LayoutLint.RULE_IDS` for its L-number.
var rule: StringName = &""
## The node the issue is about, relative to the layout root (empty = the layout itself).
var node_path: NodePath = NodePath("")
var message: String = ""


func _init(p_severity: Severity = Severity.ERROR, p_rule: StringName = &"", p_node_path: NodePath = NodePath(""),
		p_message: String = "") -> void:
	severity = p_severity
	rule = p_rule
	node_path = p_node_path
	message = p_message


func is_error() -> bool:
	return severity == Severity.ERROR


## One line: `ERROR L2 no_pop_in Opening/W1/Lead: ...`.
func _to_string() -> String:
	var id: String = LayoutLint.RULE_IDS.get(rule, "")
	return "%s %s%s %s: %s" % ["ERROR" if is_error() else "WARNING", (id + " ") if id != "" else "", rule, node_path, message]
