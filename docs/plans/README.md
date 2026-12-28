# Plans

One **directory** per epic, and one per large task that needed its own plan, written by the `feature-workflow` skill and named by
the epic's or task's id. Every stage writes its own file, so a run that is cut off resumes at the first stage without one:

```
docs/plans/<id>/
├── 1-context.md    ← modules involved, existing code to reuse, constraints
├── 2-research.md   ← how shipped games solve this: findings, tradeoffs, sources (epic preparation)
├── 3-plan.md       ← problem, design, build sequence, test plan, risks, out of scope
├── 4-review.md     ← independent subagent review (APPROVED / CHANGES_REQUESTED / REJECTED)
├── review.json     ← that review's verdict, as the board reads it (epic preparation)
└── tasks.json      ← the epic's tasks, as the board reads them (epic preparation)
```

A task built from an epic's approved plan writes no directory of its own. Where a run is inside a stage is kept in the progress
notes the board names, which are never committed.

Older directories hold other files too, such as `STATUS.md`, `5-progress.md` and one-off notes, and some are named by a slug
instead of an id.

Implementation starts only on an approved plan.

These files are committed deliberately: they are the audit trail for work done unattended. If a
morning report claims a plan was approved and there is no `4-review.md`, the review did not
happen.

A rejected plan is a legitimate outcome — it means hours of wrong implementation were avoided for
the cost of a few minutes of planning.
