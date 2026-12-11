# Issue: A `bg_halt` During the Operating Point Ends the Run, and `bg_resume` Then Finds No Job

## Status

Open. Found by the shared-library check of 2026-12-10.

## Summary

`bg_halt` is how a host pauses a background run of `libngspice`, and
`bg_resume` continues it. If the halt arrives while a transient analysis is
still computing its operating point, the operating point gives up, the
analysis prints

```
Error: Finding the operating point for transient simulation failed
```

and is aborted. The run is then no longer in progress, so `bg_resume` starts
a `run` instead of continuing. Where the analysis was started by a command
(`bg_tran ...`) and the deck has no analysis card, there is no job to run:

```
Warning: No job (tran, ac, op etc.) defined:
```

With a `.tran` card in the deck the analysis starts over from time 0.

Seen on 2026-12-10 in a library run of that check: a script that halted
background transients lost two readings to a halt that fell into the
operating point. Not rerun: it depends on timing, and the tree has no
shared-library build. The path through the source below is established by
reading.

## Impact

- A pause is reported as a failure to converge, and the host cannot tell the
  two apart.
- Whether a halt pauses the run or ends it depends on when it arrives. A halt
  sent soon after the start of a run on a circuit with a long operating
  point is the case that ends it.
- After it nothing can be resumed. With an analysis card in the deck the run
  starts again from the beginning, with a note and no error.

## Root Cause

A halt and an interrupt are the same flag, and since `47d3a5a9a` (2026-11-29,
"op: an interrupt ends it, and .option opvmax rejects a runaway solution")
the operating point answers it by giving up.

- `_thread_stop()` sets `ft_intrpt` every 10 ms until the background thread
  has ended (`src/sharedspice.c:556-569`). `OUTstopnow()`, which is the
  simulator's `IFpauseTest`, answers 1 for it once
  (`src/frontend/outitf.c:1786-1794`).
- Past its operating point `DCtran()` asks at every time point and returns
  `E_PAUSE` (`src/spicelib/analysis/dctran.c:492-495`). `if_run()` returns 1
  for `E_PAUSE` and the run stays in progress.
- In the operating point `op_iter()` asks before every iteration
  (`src/spicelib/analysis/cktop.c:43-51`), and `op_search()` then returns
  `E_OPSTOPPED` (`:278-284`). Before that commit the operating point did not
  ask, and a halt took effect at the first time point.
- `DCtran()` takes any result of the operating point other than 0 for a
  failure: it prints the error (`dctran.c:246-250`), ends the plot and
  returns (`:270-273`). `if_run()` returns 2 for an error that is not
  `E_PAUSE` (`src/frontend/spiceif.c:419-425`), and `dosim()` prints "tran
  simulation(s) aborted" and clears `ci_inprogress`
  (`src/frontend/runcoms.c:363-366`).
- `com_resume()` finds the run not in progress, prints "Note: run starting"
  and calls `com_run()` (`src/frontend/runcoms2.c:87-91`). `if_run()` finds
  no job in the default task of the circuit and returns 3
  (`spiceif.c:378-387`). The warning is printed because the library is never
  in batch mode.

## Acceptance Criteria

1. A `bg_halt` at any moment of a background transient, also during its
   operating point, leaves a run that `bg_resume` continues to its end.
2. A halt prints no message of a failed operating point.
3. An interrupt during a plain `op` still ends it, which is what `47d3a5a9a`
   was made for.
4. A test of the library halts right after `bg_tran` on a deck whose
   operating point takes many iterations, resumes, and reads the end of the
   run.

## Resolution

None yet.
