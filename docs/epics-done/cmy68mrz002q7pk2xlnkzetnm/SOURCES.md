# Documentation foundation — sources

Merged from [the epic's research](../../plans/cmy68mrz002q7pk2xlnkzetnm/2-research.md). The audit of the project's own documents, code and
skills is in [`1-context.md`](../../plans/cmy68mrz002q7pk2xlnkzetnm/1-context.md); it was the main input.

| Source (URL) | What it contributed | Where it shows up in the build |
|---|---|---|
| [Software Engineering at Google, ch. 10](https://abseil.io/resources/swe-book/html/ch10.html) | Keep important documents in source control, near the code; one canonical page per fact and one purpose per page; a landing page only routes | Element documents stay beside their scenes; one home per fact; the index holds one sentence, a status and a link |
| [Diátaxis, Reference](https://www.diataxis.fr/reference/) | Reference text describes only, in a standard pattern that mirrors the product | The fixed section order per template; design kept apart from implementation; history left to the dossiers |
| [One-Page Designs, Stone Librande, GDC 2010](https://gdcvault.com/play/1012785/One-Page) — **read only through search summaries** | The first page is what gets read | Every template opens with a two-sentence summary that stands alone |
| [Collaborating with Wiki, Game Developer](https://gamedeveloper.com/production/manager-in-a-strange-land-collaborating-with-wiki) | An easy-to-edit wiki did not stop documents going stale | What can be checked by machine is checked; the skill handles the rest |
| [PEP status thread, discuss.python.org](https://discuss.python.org/t/multiple-released-peps-have-status-accepted-not-final/20776) — search summary | Status labels lag behind the work | Only four labels, each testable against the code; the check compares a row's status with its document's |
| [Claude Code: memory](https://code.claude.com/docs/en/memory) | Keep `CLAUDE.md` short; `@imports` save no context | The rules live in `docs/standards/`; `CLAUDE.md` only gained pointers |
| [Claude Code: skills](https://code.claude.com/docs/en/skills) | A short `SKILL.md` with details in files read when needed; the description is cut at 1,536 characters | One workflow per ability in `game-documentation`; templates as separate files |

**Judgement calls, with no citable source**

- The four status labels and the tests for each. They come from the idea and from the cases the audit found.
- Two parts, *Design* and *Implementation*, in one file rather than two files per element.
- A hand-written index with a completeness check rather than a generated one: the sentences and statuses need a person, and a generator
  would add a build step.
- A GUT test rather than a shell script or an external link checker, because only the GUT suite is in the gate. The research prototype read
  the 75 living documents in 22 ms.
