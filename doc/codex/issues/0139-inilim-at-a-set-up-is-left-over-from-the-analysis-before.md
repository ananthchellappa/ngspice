# Issue: `$simparam("iniLim")` at the Set-Up of a Verilog-A Module Is Left Over from the Analysis Before

## Status

Resolved on 2026-12-23 on branch `ver_55`, on top of commit
`b30c679c8`: one line of `get_simparams()` in `src/osdi/osdiload.c`,
with the comment at it and the one at its declaration in
`src/osdi/osdidefs.h`. `src/osdi/osdi.h` is as it was. Tests:
`tests/osdi/inilim-setup.cmd` and `tests/osdi/inilim-temp.cmd`, with the
modules `inilim.va` and `inilimkeep.va`, their libraries
`inilim_compact.osdi` and `inilimkeep_hs.osdi`, and the deck
`inilim.cir`.

Reported by the session that maintains the compiler (OpenVAF-Reloaded)
from a probe of its own on the build of `482190f43`; the numbers under
Summary are that session's account. They were measured again for this
cure, on the build before it and with the modules of the tests, and are
the same: Resolution, "Measured". That session's probe was not run
here.

## Summary

A module can ask for `$simparam("iniLim")` where its set-up code runs:
in the first value of a variable (`real x = $simparam("iniLim", -1.0);`)
and, in a library built with `-s` by a compiler at `eac387dd` or later,
in an `analog initial` block. The value that ngspice gives there depends
on the analysis that ran before in the same session.

In one run of `op`, `dc`, `op`, `dc`, `tran`, `tran` the probe read at
the set-up, for the six analyses in turn:

- 0, 1, 1, 1, 0, 0 for a module that keeps a variable from one point to
  the next (hidden state), and
- 0, 0, 1, 0, 1, 0 for a module that keeps nothing.

The set-up that follows a DC sweep is given 1 once, whatever the module
keeps. A module with hidden state is set up again where a DC sweep
starts, and that set-up is given 1 as well.

VACASK, by the same probe, gives 0 at the set-up.

## Impact

The same deck gives a module another value at its set-up when an
analysis is put in front of it. What the module makes of it stays for
the whole analysis: for a `$simparam` in an `analog initial` block of a
library built with `-s`, the evaluations read what the set-up was given
(the compiler session's account). No model known to this work reads
`iniLim` at its set-up, and
the flag has no meaning there (no iteration runs), so the damage is to
repeatability, not to a known result.

## Root Cause

`get_simparams()` in `src/osdi/osdiload.c` makes the value from the
mode of the circuit, `ckt->CKTmode & MODEINITJCT`, for an evaluation
and for a set-up alike. A set-up of a job runs before the analysis sets
the mode (`CKTsetup()` and `CKTtemp()` in `cktdojob.c`), so it reads
what the analysis before left there. `DCtrCurv()` sets `MODEINITJCT`
where a sweep variable has passed its stop value and leaves the loop
with it. `DCop()` ends with `MODEINITSMSIG`, and `DCtran()` leaves
`MODETRAN | MODEINITPRED`, which it sets behind every time point:
neither has `MODEINITJCT`, and the set-up of the job behind either
read 0 in the probe. The set-up again inside a sweep (`setup_again()`
in `src/osdi/osdisetup.c`) reads the mode of the point it stands at.

The line is upstream's: it came with commit `778b73039` (2024-11-30),
which the upstream tags from `ngspice-44` on hold.

## Acceptance Criteria

- Every call of the set-up code of a module (`setup_model`,
  `setup_instance`: where a circuit is set up, where a module with
  hidden state is set up again, where a temperature changes) is given
  `iniLim` 0, whatever analysis ran before.
- An evaluation is given what it was given before: 1 while
  `MODEINITJCT` is set, 0 otherwise.
- No other simulator parameter changes.
- A test in `tests/osdi` runs several analyses in one session, a DC
  sweep among them, and fails on the build before the cure.

## Resolution

### What is changed

- `src/osdi/osdiload.c`, `get_simparams()`: the value of `iniLim` is
  `(in_job && (ckt->CKTmode & MODEINITJCT)) ? 1 : 0`, where it was
  `(ckt->CKTmode & MODEINITJCT) ? 1 : 0`. `in_job` is the argument that
  the function had already, for the two analysis strings of
  `$simparam$str`: false in the two callers that set a module up,
  `setup_module()` and `setup_again()` in `osdisetup.c`, and true in
  the two that make what an evaluation and an accept are told,
  `osdi_sim_info()` in `osdiload.c` and `accept_info()` in
  `osdiaccept.c`.
- Those two callers are every call of `setup_model` and
  `setup_instance`: the set-up of a circuit (`OSDIsetup()`), the
  temperature update behind it and every later one (`OSDItemp()`), the
  look ahead of a sweep of the temperature (`OSDItempSweep()`), the
  telling at a `resume` (`OSDIresume()`), and the call that puts the
  variables of a module with hidden state back where an analysis and
  where a DC sweep starts (`osdi_reset_hidden_state()`). All of them are
  given 0.
- Nothing else is changed. `gmin`, `gdev`, `sourceScaleFactor` and the
  other numbers are read from the circuit as it stands, in a set-up as
  in an evaluation, and the strings are as they were. No parameter is
  added.
- The comment at the line, and the one at the declaration of
  `get_simparams()` in `src/osdi/osdidefs.h`, say what a set-up is
  given and why.

The value is made anew in every call from the argument and the mode;
nothing is kept between two calls, so there is nothing that a `reset`,
a second circuit or the shared library's `ngSpice_Reset` could leave
behind.

### Measured

`tests/osdi/inilim.cir`: `n1` is `inilim`, which keeps nothing and has
`real x = $simparam("iniLim", -1.0);`; `n2` is `inilimkeep`, built with
`-s`, which has `analog initial x = $simparam("iniLim", -1.0);` and
keeps `x` (a timer assigns 3 to it at 2 ns of a transient). Each is
(2 + x) mS behind 1 kOhm, so `v(in)/v(a) - 3` and `v(in)/v(b) - 3` are
the `x` of the two. One session of `ngspice -p`, `set num_threads = 1`,
the value at the first row of each analysis:

                              before the cure     with the cure
                              n1        n2        n1        n2
    op                        0         0         0         0
    dc v1 1 2 0.5             0         1         0         0
    op                        1         1         0         0
    dc v1 1 2 0.5             0         1         0         0
    tran 0.5n 4n              1         0         0         0
    tran 0.5n 4n              0         0         0         0
    dc v1 1 2 0.5             0         1         0         0
    reset, run (.dc card)     0         1         0         0

The first six rows are the sequence of the report: 0, 0, 1, 0, 1, 0 for
the module that keeps nothing and 0, 1, 1, 1, 0, 0 for the one with
hidden state, as reported. The numbers are the same with Sparse and
with KLU (`option klu`). "Before" is the build of `482190f43` (sha256
`5e25645e...`), which the unchanged source at `b30c679c8` builds again
byte for byte; "with the cure" is the build of the changed source
(sha256 `b66d019c...`).

Why the two modules differ before the cure. The first value of a
variable is computed in every call of the set-up, the last of which,
for an analysis that begins, is the temperature update behind the
set-up of the circuit: both stand ahead of the mode of the analysis and
read what the analysis before has left, `MODEINITJCT` behind a sweep.
The variable that `n2` keeps is written by the call that puts it back,
which comes later: where the analysis starts, behind `TRANinit()` for a
transient, which has set the mode to that of the job (0 here), and
where a sweep starts, in the mode `MODEINITJCT` of its first point. A
transient leaves `MODETRAN | MODEINITPRED` (`DCtran()` sets it behind
every time point), which is why the set-up behind one read 0.

A sweep of the temperature, the value at each row
(`tests/osdi/inilim-temp.cmd`):

                                     before the cure     with the cure
                                     n1        n2        n1        n2
    dc temp 10 30 10                 1 0 0     1 1 1     0 0 0     0 0 0
    dc v1 1 2 0.5 temp 20 30 10      1 (6)     1 (6)     0 (6)     0 (6)

`DCtrCurv()` sets the first temperature in the mode `MODEINITJCT`, and
the next temperature of an outer sweep in that mode as well, since the
inner sweep has just passed its last point; a temperature of a sweep
that is not nested is set behind a solved point, in the mode
`MODEINITPRED`. The temperature updates leave the variable that `n2`
keeps as the start of the sweep wrote it. With the temperature as the
inner sweep (`dc temp 10 30 10 v1 1 2 1`, six rows, run by hand and
not part of a test) `n1` read 1 0 0 1 0 0 before the cure, the first
temperature each time the inner sweep starts over, and `n2` 1 in every
row; with the cure both read 0 in every row.

A batch run (`ngspice -b`) of a deck with the cards `.op` and
`.dc v1 1 2 0.5`, the libraries loaded by an init file: the sweep runs
first, and before the cure `n2` has 1 in it (0.25, 0.375 and 0.5 V at
`b`, a quarter of the source) and 1 in the operating point behind it;
with the cure it has 0 in both (a third of the source). `n1` has 0 in
both on both builds: one set-up serves the cards of a run.

What an evaluation is given. Both modules print with `$debug`, in every
evaluation, what the same call gives there. In the sixteen analyses of
`inilim-setup.cmd` (the eight above, with Sparse and with KLU) the two
instances have 1372 such lines, and the sequence of analysis, instance
and value is the same on both builds, line for line: 1 in the first
evaluation of each analysis and 0 in every other one (1 and 3 in an
op, 1 and 6 in a sweep of three points, 1 and 152 in a transient of 76
rows, 153 for `n2`, which is evaluated once more at the time of its
timer).

None of these analyses is a sweep around a sweep, which has more than
one such evaluation: `DCtrCurv()` sets `MODEINITJCT` where the inner
sweep has passed its last point, so the first evaluation of the inner
sweep is given 1 each time that sweep starts over. Run by hand, with
the two modules and a second source in the deck: in
`dc v1 1 2 1 v2 2 3 1` (four rows) each instance has 10 evaluations and
is given 1 in the first and in the sixth; in
`dc v1 1 2 0.5 temp 20 30 10` and in `dc temp 10 30 10 v1 1 2 1` (six
rows each) it has 14 and is given 1 in the first and in the eighth. The
sequence is the same on both builds, line for line. No test holds it:
`inilim-temp.cmd` has the second of these sweeps and holds the set-up
alone.

The tests:

- `inilim-setup.cmd` holds, for each of the sixteen analyses, that `x`
  of both modules is 0 at the first row, that `x` of `n1` is 0 at the
  last row and `x` of `n2` 0 there, or 3 in a transient (it keeps the 3
  of its timer, and the next analysis starts with 0 again), and that of
  the lines of `$debug` of each module the first has the call at 1 and
  every other one at 0. On the build before the cure it fails with
  "sparse, analysis 1 (dc): n2, which keeps x, has x = 1 at the first
  row, expected 0".
- `inilim-temp.cmd` holds 0 at every row of the two sweeps. On the build
  before the cure it fails with "0: n1, which keeps nothing, has x off 0
  by up to 1 in the 3 rows".
- That the other checks of the first test can fail was tried with two
  changed copies of the modules, compiled in a scratch folder and not
  part of the tree: with `0.0 * $simparam("iniLim", -1.0)` in the `$debug` of
  `inilim` the test fails with "the first evaluation of n1 was not given
  1 for iniLim", and without the statement of the timer in `inilimkeep`
  with "n2 has x = 0 at the last row, expected 3".
- `make -k check` in `tests/osdi` on the build with the cure: 180 PASS,
  0 FAIL (178 before, and the two new tests). `tests/lint`: 2 PASS.
- The whole suite (`make -k check`) on the build with the cure: 962
  PASS and 1 FAIL, `resource-keyword-case.cmd`, which is known and older
  (960 PASS and that FAIL before, and the two new tests).

### What else was looked at

- The numbers of `$simparam` are in one array of the process,
  `sim_param_vals`, which every call of `get_simparams()` writes and
  whose address every `OsdiSimParas` has. A set-up now writes 0 for
  `iniLim` where an evaluation in the same mode writes 1, so a set-up
  between the call that makes what an evaluation is told and that
  evaluation would change what the evaluation reads. There is none:
  `OSDIload()`, the evaluation for an event (`occur()` in
  `osdievent.c`) and `OSDIsensLoad()` each call `osdi_sim_info()` and
  then evaluate, `accept_info()` is made ahead of the accepts, and no
  call of the set-up code lies inside any of them (read in the code;
  the 1372 lines above say the same for the analyses of the test). The
  threads of a load read the array and do not write it.
- A `reset` builds the circuit anew, and the mode of a new circuit is 0:
  the set-up behind a `reset` was given 0 before the cure as well, for
  the module that keeps nothing. The test has the case for the module
  with hidden state, whose sweep read 1 there.

## Not Changed

- `gmin` and `sourceScaleFactor` at a set-up are what the circuit holds
  at that moment (`CKTgmin`, `CKTdiagGmin`, `CKTsrcFact`), as before.
  Whether an analysis can leave one of them at another value than the
  options give, as it leaves the mode, was not looked into.
- The mode itself is left as the analyses leave it: `DCtrCurv()` still
  ends with `MODEINITJCT`.

## Not Tested

- More than three threads. The tests run with `num_threads` at 1;
  `inilim-setup.cmd` with 3 threads, run once by hand on the build with
  the cure, passes with the same 34 result lines. The value is made
  once for a load, by the thread that calls `OSDIload()`, ahead of the
  threads of the load.
- The shared library: this tree has no build with `--with-ngshared`.
- No test holds a set-up in front of an ac, tf, noise or sensitivity
  analysis, behind `option temp` or `altermod`, or at a `resume` of a
  stopped sweep or transient. The reviewer of this cure ran each of
  them once by hand on both builds, with Sparse and with KLU: every
  set-up was given 0 with the cure, and the evaluations were given the
  same on both builds (5885 lines). Not run at all: pz, the temperature
  schedule of a transient, and `alter` at a stop. All go through the
  same two callers.
- The mode that an analysis leaves was read in the code (`dcop.c`,
  `dctran.c`, `dctrcurv.c`); no run printed it. What the runs show is
  what a set-up read behind each analysis.
- The probe of the compiler session, and VACASK.
- No run under valgrind: the cure allocates nothing.
