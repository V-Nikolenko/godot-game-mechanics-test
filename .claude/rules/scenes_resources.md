---
paths:
  - "**/*.tscn"
  - "**/*.tres"
---

# Scenes and resources

Read [the coding standards](../../docs/standards/gdscript.md#6-data-in-resources) before you edit a scene or a resource.

- Never run the Godot MCP `update_project_uids` tool: [why](../../tests/README.md#never-run-the-godot-mcp-update_project_uids-tool).
- Never type a `uid://` or copy one from another file:
  [how to mint one](../../tests/README.md#never-run-the-godot-mcp-update_project_uids-tool).
- No bulk re-save: the 4.6 editor adds node ids ([Godot version](../../docs/standards/gdscript.md#1-godot-version)), and a headless
  save [drops the comments](../../tests/README.md#never-run-the-godot-mcp-update_project_uids-tool).
- Where a `.tres` and the scene's node differ, the `.tres` wins: [data](../../docs/standards/gdscript.md#6-data-in-resources).
- A new physics layer bit needs a name and a constant: [data](../../docs/standards/gdscript.md#6-data-in-resources).
- A scene added, moved or deleted means the [game-documentation](../skills/game-documentation/SKILL.md) skill.
