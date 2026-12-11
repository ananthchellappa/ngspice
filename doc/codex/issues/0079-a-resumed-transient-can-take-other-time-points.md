# Issue: A Transient That Is Stopped and Resumed Can Take Other Time Points

## Status

Open. Found by the shared-library check of 2026-12-10, which compared runs
that were stopped and resumed with runs that were not.

## Summary

A transient analysis that is paused and continued with `resume` can take
other time points than the same analysis run in one piece. Not every deck
does. The crossing detectors of `tests/osdi/cross-sine.cir` show it, in the
`ngspice` binary:

```
set num_threads=1
osdi cross_hs.osdi
source cross-sine.cir
tran 10n 2.1u 0 200n
stop after 40
tran 10n 2.1u 0 200n
resume
```

The first transient has 149 time points, the one that was stopped after 40
points and resumed has 133. Both end at 2.1 us and both count the same
events: 3 crossings upwards, 2 downwards, 5 of either kind. The times that
the detectors report for the last crossing differ by 6.4e-14 s (upwards) and
2.0e-16 s (downwards).

With `option minbreak=1e-15` given before the two analyses, both have 149
points, and the largest difference of the time and of `v(oup)` between them
is 0.

Run on 2026-12-11 with the binary built from `2d4b91852`. The check of
2026-12-10 saw the same 133 against 149 through the library, 132 against 170
points for a second deck, and ten other decks that were bit for bit the same
after a stop and a resume; those were not rerun.

## Impact

- A run that was paused by `stop` and continued by `resume` can differ from
  the run that was not paused: of the twelve decks that the check of
  2026-12-10 stopped and resumed, two differed and ten did not. In the deck
  above the crossing times agree to well inside the 1 ps that the detectors
  ask for, but the time grids differ, so a comparison point by point fails
  and a test that compares the two cannot be exact.
- For a pause by `bg_halt` in the library and for one by `$stop` in a
  Verilog-A module the runs of 2026-12-10 gave the same readings from one
  paused cycle to the next. None of them was compared with a run that was
  not paused, so they do not show that such a pause leaves the time points
  alone. By reading, a pause after time 0 is continued through the same
  branch of `DCtran()` as a run that `stop` paused (see the root cause), so
  the same difference is to be expected of them.
- One difference was seen for `bg_halt`, through another path: an RC deck
  that was halted at time 0 and resumed started the analysis over and gave
  300125 points where the run that was not halted gave 300128. This was
  seen in the library on 2026-12-10 and has not been rerun; where the three
  points go has not been looked for.
- After a resume the smallest distance between two breakpoints is larger by
  a factor of up to 5e5 than at the start. A breakpoint that the start of
  the run would have kept can be dropped in the resumed part.

## Root Cause

The smallest breakpoint distance, `CKTminBreak`, is computed by two formulas,
one where a transient starts and one where it is resumed.

- An unset `minbreak` is 0: `CKTnewTask()` leaves `TSKminBreak` at 0
  (`src/spicelib/analysis/cktntask.c:143`), and `CKTdoJob()` copies it into
  `CKTminBreak` on every call, also on a resume
  (`src/spicelib/analysis/cktdojob.c:69`).
- On a fresh start `DCtran()` replaces the 0
  (`src/spicelib/analysis/dctran.c:160-169`). In a build with XSPICE, which
  is the default, by `MAX(CKT_MINBREAK_FLOOR, 10.0 * ckt->CKTdelmin)`;
  `CKTdelmin` is `1e-11 * CKTmaxStep` (`traninit.c:36`), so this is 1e-10
  times the largest step. Without XSPICE by
  `MAX(CKT_MINBREAK_FLOOR, ckt->CKTmaxStep * 5e-5)`.
- On a resume it replaces the 0 by
  `MAX(CKT_MINBREAK_FLOOR, ckt->CKTmaxStep * 5e-5)` in every build
  (`dctran.c:343-344`).
- A pause after time 0 comes to that second place. `DCtran()` returns
  `E_PAUSE` for the request of a `$stop`, which it takes only after time 0,
  and for the pause test of the front end, which says yes for a `stop`
  condition and for a `bg_halt` alike (`dctran.c:486-495`). `resume` then
  calls the analysis without a restart (`src/frontend/spiceif.c:427-428`),
  and `DCtran()`, with the time past 0, takes the branch that is not the
  start (`dctran.c:120`, `:338`).
- The pause test of the front end has no condition on the time
  (`dctran.c:492`). A `bg_halt` that arrives at time 0 pauses there, and the
  resume takes the start branch again (`dctran.c:120`): that is the path of
  the RC deck under Impact, and the two formulas play no part in it.
- `CKT_MINBREAK_FLOOR` is 1e-15 (`src/include/ngspice/cktdefs.h:68`). For the
  deck above, with a largest step of 200 ns, the start has 1e-15 s (the
  floor; the formula gives 2e-17 s) and the resumed part has 1e-11 s.
- `DCtran()` drops a breakpoint that is no further ahead of the current time
  than `CKTminBreak` (`dctran.c:607-609`), and the independent sources place
  their breakpoints with it (`vsrcacct.c`, `isrcacct.c`).

With `option minbreak` given the value is not 0 and neither formula is used,
which is why the two runs are then the same. The two formulas are older than
this fork; `6fa5af6cc` (2026-11-02) added the floor to both. The periodic
steady state analysis has the same pair (`dcpss.c`).

## Acceptance Criteria

1. With `minbreak` unset, a transient that is stopped by `stop after N` and
   resumed has the time points of the uninterrupted run, bit for bit: 149 and
   149 for the commands above.
2. The same after `bg_halt` and `bg_resume` in the library and after `$stop`
   in a module, each compared with the run that was not paused.
3. A run that is halted at time 0 and resumed has the time points of the
   run that was not halted.
4. A committed test holds 1.

## Resolution

None yet. `option minbreak=<value>` before the run makes the stopped and the
uninterrupted run the same, as the run above shows.
