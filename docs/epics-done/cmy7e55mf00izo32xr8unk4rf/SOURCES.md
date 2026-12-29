# Combat and level systems: one page per shared rule, and the module documents reduced to code — sources

From [2-research.md](../../plans/cmy7e55mf00izo32xr8unk4rf/2-research.md) of this epic. No new web search was made while building.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [Every Page is Page One](https://everypageispageone.com/the-book/) | A page works alone, has one purpose, says where it belongs and links richly | The sixteen system pages, each with a purpose line and *Interactions* |
| [Nielsen Norman Group: information scent](https://www.nngroup.com/articles/information-scent/) | People follow a link whose words promise the answer | Plain, sentence-case headings; class names only in *Implementation* |
| [Diátaxis, Reference](https://diataxis.fr/reference/) | Reference text describes only; rules, instructions and reasons live elsewhere | Rules of play on system pages, code on module pages, no copy between them |
| [Diátaxis, how to work](https://diataxis.fr/how-to-use-diataxis/) | Improve in small finished steps | One subject per task; each takes the old text away in the same change |
| [Write the Docs, principles](https://www.writethedocs.org/guide/writing/docs-principles/) and [Google, documentation best practices](https://google.github.io/styleguide/docguide/best_practices.html) | Accept some repetition, never parallel sources; wrong text is worse than missing text; delete what is only old | The borders between pages; `migration/` records with a reason for every dropped sentence |
| [Claude, skill authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices) | A contents list on top of a long page; references one link deep | A line `**On this page:**` on pages over 100 lines, checked by the gate |
| [Anthropic, effective context engineering](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents) | File names and sizes are signals an agent uses to pick what to load | Flat names `assault_levels.md`, `global_combat.md` and so on |
| [Game Developer: learning the ways of the game development wiki](https://www.gamedeveloper.com/design/learning-the-ways-of-the-game-development-wiki) | Small design pages with a checked index; open points kept visible | The index check in `test_docs_integrity.gd`; *Undecided* lines and `docs/discrepancies.md` |
| One-page-design talk (GDC 2010) | Could not be read, only its download page | Not used |

No source was found that measured finding facts after a split of large project documents.

## Findings from this project, with no outside source

| Finding | Where it shows up |
|---|---|
| The code, the scenes and the `.tres` files decide what a rule says; about 15 points where the game may be wrong are rows in `docs/discrepancies.md` | Every page; *Undecided* lines |
| The Mining Laser's first-solid-body rule was measured in the engine with a throwaway script (plan review) | `projectiles.md` → *The Mining Laser*; the first row of *Waiting for the weapon rework* |
| `check_move.py` compares every sentence of the old files (commit `01e09660`) with all living documents | `migration/*.md`, 1,718 rows |
| A fresh reader without `git`, search or the code graph finds facts by headings and links | The two lookup rounds in `REPORT.md` |

**Judgement calls, with no citable source:** the number of pages (16), the length limit for a page and the form of the records.
