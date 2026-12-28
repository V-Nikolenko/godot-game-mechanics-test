---
paths:
  - "tests/**"
---

# Writing tests

Read [House rules](../../tests/README.md#house-rules-learned-the-hard-way) before you write or change a test.

- Sandbox every save file a test can touch: [house rules](../../tests/README.md#house-rules-learned-the-hard-way).
- A handler takes exactly the arguments its signal emits: [house rules](../../tests/README.md#house-rules-learned-the-hard-way).
- Free nothing that still waits: the gate fails on leaks ([checking](../../tests/README.md#checking-for-leaks-scriptscheck-test-leakssh)).
- Prefer hand ticks to real physics frames: [house rules](../../tests/README.md#house-rules-learned-the-hard-way).
- A test that awaits or loops: report GUT time before and after ([gate time](../../tests/README.md#gate-time)).
- Most of the suite pins today's behaviour; never change code to make a pinned test read better:
  [characterization](../../tests/README.md#these-are-characterization-tests).
- Before hand-ticked rows of one enemy, read the `ENEMY.md` beside its scene: it lists that ship's test traps.
