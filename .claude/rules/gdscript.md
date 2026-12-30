---
paths:
  - "assault/**/*.gd"
  - "open_space/**/*.gd"
  - "infiltration/**/*.gd"
  - "global/**/*.gd"
  - "boot/**/*.gd"
  - "cutscenes/**/*.gd"
  - "dialog/**/*.gd"
  - "tests/**/*.gd"
  - "addons/assault_layout/**/*.gd"
---

# Writing GDScript

Read [the coding standards](../../docs/standards/gdscript.md) before you write code.

- Type every variable, parameter and return: [types](../../docs/standards/gdscript.md#9-types).
- Declare a signal with exactly the arguments it is emitted with: [signals](../../docs/standards/gdscript.md#5-signals).
- Never write to what `load()` or `preload()` returns: [data](../../docs/standards/gdscript.md#6-data-in-resources).
- Nothing prints per frame or per hit unless `OS.is_stdout_verbose()`: [performance](../../docs/standards/gdscript.md#10-performance).
- Enemy, level and encounter clocks count `delta`, and their randomness comes from the owner's seeded `rng`:
  [time and randomness](../../docs/standards/gdscript.md#7-state-time-and-randomness).
- In `global/`, ask by method (`has_method()`), not by class: [coupling](../../docs/standards/gdscript.md#11-coupling-and-ownership).
- Before you change a signature, run `tools/codegraph/q callers <Class.method>`: [code graph](../../tools/codegraph/README.md).
