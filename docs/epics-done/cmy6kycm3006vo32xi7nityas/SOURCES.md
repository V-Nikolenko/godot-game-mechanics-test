# Claude Code harness and code standards — sources

From [2-research.md](../../plans/cmy6kycm3006vo32xi7nityas/2-research.md) of this epic. No new web search was made while building.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [Claude Code: memory](https://code.claude.com/docs/en/memory) | `CLAUDE.md` holds what every session needs, under 200 lines; procedures become skills; rules for one area become rules with `paths`; `@imports` save nothing; the file is guidance, not enforcement | The 200-line limit and its test; `.claude/rules/` with `paths`; no `@import` |
| [Claude Code: context window](https://code.claude.com/docs/en/context-window) | `CLAUDE.md` is read again after a long session is compacted; a rule with `paths` comes back only when a matching file is touched again | The dangerous traps stay in `CLAUDE.md`; a rule only reminds and points |
| [Gloaguen et al., *Evaluating AGENTS.md*](https://arxiv.org/abs/2602.11988) (read in part) | Agents follow such files, but repository overviews did not help them; file length had no significant effect in the study, whose files averaged 641 words | The new file carries no module table or overview beyond a few lines. A shorter file is expected to save cost, not to raise success |
| [Godot 4.6: scene organization](https://docs.godotengine.org/en/4.6/tutorials/best_practices/scene_organization.html) | No outside dependencies in a scene, or the parent passes them in; signals named in the past tense | [Coding standards](../../standards/gdscript.md), sections 2, 5 and 11 |
| [Godot 4.6: autoloads versus regular nodes](https://docs.godotengine.org/en/4.6/tutorials/best_practices/autoloads_versus_regular_nodes.html) | An autoload only for a system that manages its own data and is needed everywhere | Coding standards, sections 4 and 11 |
| [Godot 4.6: static typing](https://docs.godotengine.org/en/4.6/tutorials/scripting/gdscript/static_typing.html) and [style guide](https://docs.godotengine.org/en/4.6/tutorials/scripting/gdscript/gdscript_styleguide.html) | Typed code fails earlier; lines under 100 characters | Coding standards, sections 8 and 9 |
| [Godot 4.6: upgrading to 4.6](https://docs.godotengine.org/en/4.6/tutorials/migrating/upgrading_to_godot_4.6.html) | What differs from the 4.5 the idea names, such as node ids added on saving a scene | Coding standards, section 1 |
| [claudeissues.com 33581](https://claudeissues.com/issue/33581-bug-path-scoped-rules-with-multiple-paths-in-frontmatter-silently-fail-to-load) (seen only in search results) | Reports of scoped rules that never load, without an error | The test on rule frontmatter and patterns; the closing check of every rule. Not reproduced here |

## Findings from this project, with no outside source

| Finding | Where it shows up |
|---|---|
| A rule loads on the Read and Write tools and on `cat` of one file, and not on `sed -i` or a command over several files (Claude Code 2.1.353) | Every fact also has a home that can be found without the rule |
| A rule whose frontmatter is not closed loads in every session, with no message | `test_docs_integrity.gd`; seen again at closing with a made-up broken rule |
| The `InstructionsLoaded` hook runs in a session that is not logged in | The closing check of what loads at the start |

**Judgement calls, with no citable source:** the limits of 12,000 characters, of 40 lines and 4,000 characters for a rule, and the five new
coding rules. No source with a proven size limit for a script was found; the 500-line signal comes from this project's own numbers.
