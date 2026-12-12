# Issue: A Statement Under `@(initial_step("ac"))` Runs in an Operating-Point Analysis

## Status

Open. Seen on 2026-12-11 by the check of the change that tells a module
without hidden state `INITIAL_STEP` (`4f17332b0`). Not from that change: a
module with hidden state did the same before it. The session that works on
the compiler named the place in the standard.

## Summary

A Verilog-A module compiled with hidden state (`-s`) that has a statement
under `@(initial_step("ac"))` runs that statement once in an `op`
analysis. The Verilog-AMS standard (2023, 5.10.2, Table 5-1) gives
`initial_step("ac")` the value 1 at the operating point of an AC analysis
and 0 in every other column, the DCOP analysis included:

```
                      DCOP | Sweep    | TRAN     | AC       | NOISE
                      OP   | d1 d2 dN | OP p1 pN | OP p1 pN | OP p1 pN
initial_step          1    | 1  0  0  | 1  0  0  | 1  0  0  | 1  0  0
initial_step("ac")    0    | 0  0  0  | 0  0  0  | 1  0  0  | 0  0  0
initial_step("tran")  0    | 0  0  0  | 1  0  0  | 0  0  0  | 0  0  0
initial_step("dc")    1    | 1  0  0  | 0  0  0  | 0  0  0  | 0  0  0
```

Seen with a module whose statement prints a line: `op` on a circuit with
one instance printed the line once, for a module with a kept variable on
the build before `4f17332b0` and on the one after it, and for a module
without one on the build after it.

## Impact

- A module that sets something up for a small-signal analysis under
  `@(initial_step("ac"))` does so in a plain operating point as well. What
  it assigns there to a variable that keeps its value is kept.
- A `$strobe` there prints in `op`.
- By reading, in an AC analysis the statement runs in the linearization
  load that follows the operating point and not in the loads that solve
  it, where the table has it. What it assigns there cannot change the
  operating point. This was not counted in a run.
- By reading, a statement under `@(initial_step("dc"))` runs in the
  operating point of an AC analysis, where the table has 0: that solve is
  told `ANALYSIS_DC`. Not counted in a run either.

## Root Cause

By reading; not looked at in a debugger.

- `DCop()` ends with a load in the mode of the small-signal linearization,
  `MODEDCOP | MODEINITSMSIG` (`src/spicelib/analysis/dcop.c:87`), for the
  small-signal values that `show` prints. `ACan()` sets the same mode for
  its own linearization (`src/spicelib/analysis/acan.c:148`).
- `osdi_sim_info()` (`src/osdi/osdiload.c`) tells a module `ANALYSIS_AC`
  from the mode of the load, so it tells it in both, and it tells
  `INITIAL_STEP` in every load that is not a transient step.
- The module therefore sees `INITIAL_STEP` with `ANALYSIS_AC` in the last
  load of an operating-point analysis. Nothing in the mode of the load
  says which analysis asked for the linearization.
- The same holds the other way round: the loads that solve the operating
  point of an AC analysis have the mode of a DC operating point
  (`MODEDCOP`), and are told `ANALYSIS_DC | ANALYSIS_STATIC` and not
  `ANALYSIS_AC`. The flags follow the mode of each load, not the analysis
  that runs.

## Acceptance Criteria

1. Every cell of the four rows above is measured first, in each of the
   five analyses, with a module that prints.
2. In an `op` analysis, in a DC sweep and in the operating point of a
   transient a statement under `@(initial_step("ac"))` does not run.
3. In an AC analysis it runs at the operating point, as the table has it,
   and the other rows have their cells.
4. The small-signal values that `show` prints after `op` are unchanged.
5. A committed test in `tests/osdi` holds the cells for a module with a
   kept variable and for one without.
6. If the cells cannot be had without changing what `analysis()` returns
   in general, that is said before anything is changed.

## Resolution

None yet.
