# Issue: A Run Continued by `bg_resume` Uses Every Processor

## Status

Open. Found by the shared-library check of 2026-12-10.

## Summary

The number of OpenMP threads that `set num_threads=N` asks for reaches only
the thread that set the circuit up. In `libngspice` a `bg_` command that
runs something does so in a new thread, and `bg_resume` continues a run
without a new setup, so its thread has OpenMP's default: one thread for each
processor.

Seen on 2026-12-10 in the library runs of that check, on a machine with 20
processors and with `num_threads` no higher than the 8 that `spinit` sets:
resumed runs used up to 20 threads, a small Verilog-A deck then advanced at
about 18 time points a second, and one such run lasted about 600 s until its
wrapper ended it. Not rerun: the tree has no shared-library build.

The mechanism is established by reading the source and by a C program of
thirty lines, run on 2026-12-11 (gcc with `-fopenmp`, 20 processors). After
`omp_set_num_threads(1)` in the first thread a parallel region there has a
team of 1, and a parallel region in a thread made afterwards with
`pthread_create()` has a team of 20. With `OMP_NUM_THREADS=1` in the
environment the second team has 1 thread as well.

## Impact

- A host that halts a run and resumes it loses the thread count it set, with
  no message. On a small circuit a team of that size costs far more than it
  saves; on a machine that is shared it takes every processor.
- Not only OSDI models. The loads of BSIM3, BSIM3v32, BSIM4, BSIM4v5, BSIM4v6,
  BSIM4v7, BSIMSOI and HiSIM2 have parallel loops as well.
- The `ngspice` binary runs every command in one thread and is not affected.
  Commands that start an analysis (`bg_run`, `bg_tran`) are not affected
  either: they set the circuit up again, in their own thread.

## Root Cause

`CKTsetup()` is the only place in the tree that sets the count
(`src/spicelib/analysis/cktsetup.c:315-319`):

```c
if (!cp_getvar("num_threads", CP_NUM, &nthreads, 0))
    nthreads = 2;

omp_set_num_threads(nthreads);
```

With GNU libgomp, which a gcc build links, the call sets the count for the
thread that makes it; a thread that the program creates later starts from
the default again.

- `runc()` creates a thread for every `bg_` command other than `bg_halt`,
  `bg_pstop` and `bg_ctrl` (`src/sharedspice.c:652-656`, `:689-696`).
- `resume` reaches `if_run()` (`src/frontend/spiceif.c:427-428`), which calls
  `doAnalyses(ckt, 0, ...)`. `CKTdoJob()` runs `CKTunsetup()`, `CKTsetup()`
  and `CKTtemp()` only under `if (reset)`
  (`src/spicelib/analysis/cktdojob.c:139-177`).
- So the thread of a resumed run never calls `omp_set_num_threads()`, and the
  parallel region of a load, `src/osdi/osdiload.c:519` for an OSDI model,
  takes the default.

## Acceptance Criteria

1. A run continued by `bg_resume` uses the number of threads that
   `num_threads` gives, or 2 if it is unset, as the run that was halted did.
2. The same holds for any command that continues an analysis in another
   thread than the one that set the circuit up.
3. Checked in the library with `num_threads=1`: the process has no more
   threads after `bg_resume` than it had before `bg_halt`.

## Resolution

None yet. Until then a caller sets `OMP_NUM_THREADS` in the environment of
its process, which is the default that a new thread starts from.
