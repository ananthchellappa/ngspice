# Issue: A Statement Under `@(initial_step("ac"))` Runs in an Operating-Point Analysis

## Status

Fixed 2026-12-12 on branch `ver_55`, for a module that waits for
`INITIAL_STEP` and for the five analyses of the table; what is left as it
is stands under "Still open". The owner had decided that the lists follow
Table 5-1. The rule that gets there, which changes what `analysis()`
returns in such a module, was chosen on 2026-12-12 by the session that did
the work, on the owner's standing word to take its own recommendation and
to record it for an overrule. The session that works on the compiler read
the rule before it was committed and had no objection. Seen on
2026-12-11 by the check of the change that tells a module without hidden
state `INITIAL_STEP` (`4f17332b0`). Not from that change: a module with
hidden state did the same before it. The session that works on the
compiler named the place in the standard. See Resolution.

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

Both were counted on 2026-12-12 and are as read; the count found the same
in a noise analysis. The table is under Resolution.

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

### What was measured first

Every cell was counted on 2026-12-12 on the build of `b438ff513`, with a
scratch module that prints in every evaluation what `analysis()` returns
for each name, and a line under each form of `@(initial_step)` and
`@(final_step)`. It was compiled with `-s` by OpenVAF-Reloaded `8ea6a5ae`,
once without a kept variable and once with one; the two gave the same
counts. The numbers are evaluations of one instance in which the statement
ran. `solve` are the loads that solve an operating point, `lin` is the one
load in the mode of the small-signal linearization that follows them. The
sweep had three points, the transient 171 evaluations, of which the first
of the first timepoint is `p1`.

```
                        op          sweep      tran            ac          noise
                        solve lin   d1  later  OP  p1  later   solve lin   solve lin
evaluations             4     1     4   6      4   1   166     4     1     4     1
initial_step            4     1     4   0      4   0   0       4     1     4     1
initial_step("ac")      0     1     0   0      0   0   0       0     1     0     1
initial_step("noise")   0     0     0   0      0   0   0       0     0     0     1
initial_step("tran")    0     0     0   0      4   0   0       0     0     0     0
initial_step("dc")      4     1     4   0      0   0   0       4     1     4     1
```

Against Table 5-1, which has a row for `initial_step("noise")` as well (1
at the operating point of a noise analysis, 0 elsewhere), six cells
departed, not one:

1. `("ac")` ran in `op`, in its last load. This is the Summary.
2. `("ac")` ran in a noise analysis, in the load that linearizes its
   operating point.
3. `("dc")` ran in an AC analysis, in every load of its operating point.
4. `("dc")` ran in a noise analysis likewise.
5. `("ac")` did not run while the operating point of an AC analysis was
   solved, only in the load behind it.
6. `("noise")` did not run while that of a noise analysis was solved, only
   in the load behind it.

No statement under `@(final_step)`, with a list or without, and none under
a name that is no analysis (`initial_step("bogus")`) ran anywhere.

What `analysis()` returned in the same evaluations: in the loads that
solve the operating point of `op`, of an AC and of a noise analysis
`"dc"` and `"static"` were 1 and the rest 0; in the load behind them
`"ac"` was 1 as well, and in that of the noise analysis `"noise"` too. In
the operating point of a transient only `"tran"` was 1.

### Why the cells could not be had without `analysis()`

In every evaluation that was counted, a statement with a list ran where
the plain `@(initial_step)` ran and `analysis()` returned 1 for a name of
the list, and nowhere else. The first run of this item and its checker
read the reason in the compiler at `8ea6a5ae` (not read again for the
change): the compiled module runs such a statement if the evaluation is
told `INITIAL_STEP` and one of the flags `ANALYSIS_DC`, `ANALYSIS_AC`,
`ANALYSIS_NOISE`, `ANALYSIS_TRAN` of its list, and `analysis()` reads the
same flags. `OsdiSimInfo` has nothing else that names an analysis. So a
cell changes only if `analysis()` returns something else in that
evaluation. That was said before anything was changed (criterion 6): the
first run stopped there. Of the ways to go on, the one under "The change"
was taken, see Status. Not taken: the same rule for every module, which
would change what every compact model is told; the one cell of the
Summary alone, which leaves five; and leaving it.

### The change

For a module that waits for `INITIAL_STEP` (`osdi_waits_initial_step()`:
it has an `@(initial_step)` and is not a compact model), in a load that
is not a transient step, `osdi_sim_info()` (`src/osdi/osdiload.c`) tells
the analysis of the job that runs in place of the one of the mode of the
load: `ANALYSIS_DC` for the jobs `OP` and `DC`, `ANALYSIS_AC` for `AC`,
`ANALYSIS_NOISE` for `NOISE`, `ANALYSIS_TRAN` for `TRAN`. Any other job,
and a load without a job, keep the flags of the mode. `ANALYSIS_STATIC`,
`ANALYSIS_IC` and the `CALC_` flags are as they were, and so is all that a
compact model is told.

The job is `ckt->CKTcurJob`. `CKTdoJob()` sets it before the `an_init`
and the `an_func` of every job and clears it before a setup
(`src/spicelib/analysis/cktdojob.c`). A build with a line printed at the
top of `osdi_sim_info()` showed it set in every load of an `op`, a DC
sweep, a transient with and without `uic`, an AC and a noise analysis,
and of `tf`, `pz` and `sens`, each time with the name of that analysis.
A load without a job was not seen; the code keeps the flags of the mode
there.

### What is measured now

The same module and decks on the build with the change:

```
                        op          sweep      tran            ac          noise
                        solve lin   d1  later  OP  p1  later   solve lin   solve lin
evaluations             4     1     4   6      4   1   166     4     1     4     1
initial_step            4     1     4   0      4   0   0       4     1     4     1
initial_step("ac")      0     0     0   0      0   0   0       4     1     0     0
initial_step("noise")   0     0     0   0      0   0   0       0     0     4     1
initial_step("tran")    0     0     0   0      4   0   0       0     0     0     0
initial_step("dc")      4     1     4   0      0   0   0       0     0     0     0
```

Every cell of the five rows is as Table 5-1 has it. `analysis()` in such
a module went with it:

- `op`: `"dc"` and `"static"` are 1 in all five loads; `"ac"` is no
  longer 1 in the last one.
- AC analysis: `"ac"` and `"static"` are 1 and `"dc"` is 0 in all five
  loads of the operating point.
- Noise analysis: `"noise"` and `"static"` are 1, `"dc"` and `"ac"` are 0
  in all five.
- DC sweep and transient: as before.

For `"dc"`, `"ac"`, `"noise"` and `"static"` that is what the standard's
table of `analysis()` (4.6.1, Table 4-22) has for the operating point of
an AC and of a noise analysis.

The two runs of this item read both tables in the edition 2.4.0 of 2014.
On 2026-12-12 the rows used here were read in the edition of 2023 as
well, in a text that the session that works on the compiler had
extracted: Table 5-1 has the same `initial_step` rows, and Table 4-22
the same values of `"static"`, `"dc"`, `"ac"` and `"noise"` in the
operating point of an AC and of a noise analysis.

A compact model is told what it was told. The same source compiled
without `-s` printed the same lines before and after the change, byte for
byte, in all of these analyses and in `tf`, `pz` and `sens`; so did a
compact model in one circuit with two modules that wait, whose lines
changed as above.

Criterion 4. `show all` and `print all` after `op` printed the same bytes
before and after the change for five decks of `tests/osdi`
(`initstep.cir`, `peak.cir`, `absdelay.cir`, `pz-lowpass.cir`,
`vecparam-model.cir`; the first two have modules that wait). None of the
models that were committed before this change has an output variable, so
`show` lists parameters for them. The model of the new test has five,
the gains of its outputs: after `op`, `show` has 2 for `gany` and `gdc`
and 1 for `gtran` and `gnoise` as before, and 1 for `gac`, which was 2.
That one value is the departure of the Summary. A module that waits
changes what `show` prints after `op` only where an output variable
depends on `analysis("ac")` or on a statement under
`@(initial_step("ac"))`.

Test: `tests/osdi/initstep-list.cmd`, with `isteplist.va` compiled with
`-s`: a module without a kept variable and its twin with one, each with
the five statements, which double the gain of an output of their own and
print a line. On the build without the change it fails in the six cells:

```
ERROR: op: @(initial_step("ac")) ran in the load that linearizes the operating point (gains off 1 by 2)
ERROR: ac: @(initial_step("ac")) did not run in the solve of the operating point (outputs off 0.8 V by 0.8)
ERROR: ac: @(initial_step("dc")) ran in the solve of the operating point (outputs off 0.4 V by 0.8)
ERROR: ac: the operating point was linearized with @(initial_step("dc")) (gains off 1 by 2)
ERROR: noise: @(initial_step("noise")) did not run in the solve of the operating point (outputs off 1 V by 1)
ERROR: noise: @(initial_step("dc")) ran in the solve of the operating point (outputs off 0.5 V by 1)
ERROR: noise: @(initial_step("ac")) ran in the load that linearizes the operating point (gains off 1 by 2)
ERROR: noise: @(initial_step("dc")) ran in the load that linearizes the operating point (gains off 1 by 2)
```

The record of what `analysis()` returns is `tests/osdi/analysis-values.cmd`.

## Still open

- `@(final_step)` never runs, with a list or without. Table 5-1 has a 1
  for it at the last point of an analysis. ngspice tells no evaluation
  `FINAL_STEP`, and the loader warns of such a module when it loads the
  file (`tests/osdi/finalstep-warn.cmd`).
- The analyses that the table has no column for keep the flags of the
  mode. Measured after the change: in a `pz` analysis a statement under
  `@(initial_step("ac"))` still runs once, in the load that linearizes
  the operating point, and `("dc")` runs in the four loads that solve it
  and in that one; in `tf` and `sens` `("dc")` runs in every load, and
  `("ac")` in none. In `sens ... ac` `("ac")` ran in none either when
  this was measured; since issue `0123` that analysis loads the
  devices in the small-signal mode at each frequency, and `("ac")`
  runs in those loads, beside `("dc")`, which runs there as before
  (`tests/osdi/sens-ac-bias.cmd`, part D). The checker of the change ran
  `sp` and `stb`: they are as `pz`, before and after. `pss` was not run.
  `disto` was not measured: the one command that was tried,
  `disto lin 1 1k 1k`, ends ngspice (see "Also met").
- The transient that looks for an operating point, measured by the
  checker of the change with `optran 0 0 0 100n 300n 0`. Its steps are in
  the mode of a transient, so they are told `ANALYSIS_TRAN` and no
  `INITIAL_STEP`, whichever analysis asked for the operating point, before
  and after the change. No load that solves the operating point is then
  told `INITIAL_STEP`: in a transient no `@(initial_step)` runs in any
  load, and in an `op`, an AC or a noise analysis the statements run only
  in the one load that linearizes the operating point. One evaluation
  there did change: an event that occurs at the first accepted point of
  that transient, a timer at time 0, is evaluated with `INITIAL_STEP`, and
  since the change with the analysis of the job. In an `op` the statement
  under `("tran")` ran in it before and the one under `("dc")` runs in it
  now; in an AC analysis it is `("ac")`.
- In the operating point of a transient `analysis("static")` and
  `analysis("ic")` are 0, and both are 1 in the first load of the first
  timepoint. Table 4-22 has 1 for both in that operating point. Measured,
  the same before and after the change.
- `analysis("nodeset")` was 0 in every evaluation that was counted. The
  loader never sets `ANALYSIS_NODESET`.
- A compact model ignores the list: compiled without `-s`, every
  statement of the scratch module ran in every evaluation of every
  analysis, those under `@(final_step)` and under a name that is no
  analysis included. Its `analysis()` follows the mode of the load, as
  before: `"dc"` is 1 while the operating point of an AC analysis is
  solved.
- A module that is compiled with `-s` and has no `@(initial_step)` is not
  told `INITIAL_STEP`, and keeps the flags of the mode with it. Measured
  with a scratch module that prints `analysis()` and has no event: the
  same lines before and after the change, `"dc"` 1 while the operating
  point of an AC analysis is solved and `"ac"` 1 in the last load of an
  `op`. The twin module of `tests/osdi/analysis-values.cmd` holds this
  for the five analyses of the table.
- What the test cannot see. A statement under `@(initial_step("dc"))`
  that runs in the first iteration of the operating point of a transient,
  an AC or a noise analysis and in no later one: that iteration has an
  input of 0 V in every analysis, `("dc")` prints two such lines where it
  has to run, and the driver can only ask for one line or for none. The
  values of `analysis()` themselves, which `initstep-list.cmd` does not
  print; `analysis-values.cmd` holds them, for the five analyses. And
  what was measured by hand on 2026-12-12 and is in no test: the
  analyses outside the table, a transient with `uic` (one evaluation at
  time 0, in which the plain form and `("tran")` run), a circuit that
  has a compact model beside the modules that wait, an `op` behind other
  analyses, and a batch run of one deck with `.ac`, `.dc`, `.op`, `.tran`
  and `.noise` into a rawfile, in which each analysis was told as its
  own job. The checker of the change also tried `reset` between two
  analyses, an analysis that fails and is run again (with
  `option opvmax = 0.3` an AC analysis fails after 68 loads, each told
  the job), and `snload` in a new process followed by `resume`: the flag
  follows the job each time.
- The counts of this issue are lines of `$strobe`, which ngspice prints
  in every evaluation, accepted or not (issue 0094).

## Also met

Outside the item, the same before and after the change.

- `disto lin 1 1k 1k` on a circuit of one source with `distof1` and two
  resistors, without any Verilog-A device, ended ngspice with
  `Error: malloc: can't allocate 18446744056529682464 bytes.` and exit
  status 1. `disto lin 3 1k 3k` and `disto dec 2 1k 10k` on the same
  circuit ran. Fixed in the commit behind this one's: with one frequency
  for start and stop the step of the sweep is zero, and the count of the
  points divided through it (`src/spicelib/analysis/distoan.c`); test
  `tests/regression/pipe/disto-one-frequency.cmd`. Left as it is:
  `disto lin 3 1k 3k` has five rows, 500 Hz apart.
- After `tran ... uic` the bit `MODEUIC` stays in `CKTmode` for the later
  analyses of the session (seen as modes such as 0x10210 in `tf`, `pz`,
  `sens` and `op` by the run that made the change). Not looked into.
