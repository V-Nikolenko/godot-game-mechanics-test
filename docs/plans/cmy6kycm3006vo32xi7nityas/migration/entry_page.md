# Migration record: the entry page (t13)

Source: `CLAUDE.md` at commit `1142efbe`, lines 1-45 and 530-611. `git diff 1142efbe -- CLAUDE.md` was empty when the file
was replaced, so no other text needed a row. `stays` means the new `CLAUDE.md` says it.

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 1 | # CLAUDE.md | stays | CLAUDE.md |
| 3-5 | A space action game | stays | CLAUDE.md |
| 5-6 | — connected by a boot/cutscene | already there | PROJECT.md → Game loop |
| 8 | **Full knowledge base:** | stays | CLAUDE.md |
| 10 | **What the game contains:** | stays | CLAUDE.md |
| 12-20 | ## Modules | already there | PROJECT.md → Module map |
| 21 | \| Tests \| `tests/` | wrong | The suite covers every mode, not only the autoloads and `global/` (`tests/integration/test_enemy_dual_mode.gd`, `test_level1_layout_play.gd`). The table of `PROJECT.md` → *Module map* says so now |
| 23-28 | ## Code graph | stays | CLAUDE.md |
| 30-33 | bash | stays | CLAUDE.md |
| 34-37 | tools/codegraph/q outline | already there | codegraph/README.md → Code graph |
| 38-42 | It rebuilds itself when code changed | stays | CLAUDE.md |
| 44 | ## Key conventions | already there | standards/gdscript.md → How game code is written |
| 530-536 | - **`agent/auto-dev` is the working branch | stays | CLAUDE.md |
| 537-538 | - **In an AI-Kanban run, do not push. | wrong | In an AI-Kanban run the board commits and also pushes `agent/auto-dev` after its gate; the owner does not push. The agent still does neither |
| 539-540 | In an interactive session, commit | stays | CLAUDE.md |
| 541-545 | - Write a real commit subject | stays | CLAUDE.md |
| 547-555 | ## Where things live | stays | CLAUDE.md |
| 556 | - Spawning enemies via | stays | CLAUDE.md |
| 557 | - Game loop / mode transitions | already there | PROJECT.md → Game loop |
| 558-559 | - Writing a game document | stays | CLAUDE.md |
| 560 | - A broken link in a living document | already there | tests/README.md → The documentation check |
| 561-562 | - **What a shared component actually does | stays | CLAUDE.md |
| 564-567 | ## MANDATORY — generating game art | stays | CLAUDE.md |
| 568-571 | orthographic and NEVER isometric | already there | pixel-art-generation/SKILL.md → Enforce the view with PARAMETERS; pixel-art-generation/SKILL.md → Saving images; pixel-art-generation/SKILL.md → MANDATORY: look at the sprite |
| 573-574 | `infiltration/` is the one genuinely | stays | CLAUDE.md |
| 576-579 | **Use PixelLab freely.** | already there | pixel-art-generation/SKILL.md → Budget: use it |
| 581-585 | ## MANDATORY — match the process | stays | CLAUDE.md |
| 587-593 | - **Preparation** | already there | feature-workflow/SKILL.md → Step 2 — Route |
| 595-596 | Implementation of a large item | already there | feature-workflow/SKILL.md → Independent review |
| 598-601 | **Running the heavyweight pipeline | stays | CLAUDE.md |
| 603-607 | ## MANDATORY — keep the docs current | stays | CLAUDE.md |
| 608-611 | the affected module doc | already there | game-documentation/SKILL.md → After a structural change |
