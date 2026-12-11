# Issue: `ngSpice_running()` Says That Nothing Runs Right After a Background Command

## Status

Open. Found by the shared-library check of 2026-12-10.

## Summary

When `ngSpice_Command("bg_run")`, or another `bg_` command that starts a
thread, has returned, `ngSpice_running()` answers false until the new thread
has taken its first step. A caller that polls the function to wait for the end
of the run can take that first answer for the end. Its next command then runs
in the caller's thread while the background run starts in its own.

Seen once, on 2026-12-10, in a driver script of that check: two threads
worked on one matrix, and the run ended on an assertion in the factorisation
of the matrix. It was not rerun for this write-up; it is a race, and the tree
has no shared-library build. The window itself is established by reading the
source.

## Impact

- Two threads in a simulator that has no lock around its circuit. The one
  case seen ended on an assertion, which ends the host program; a wrong
  result without a message is as possible.
- The loop that falls into it is the natural one, `while (ngSpice_running())`
  with a sleep. `sharedspice.h` says of the function only that it "returns
  TRUE if ngspice is running in a second (background) thread".
- A thread starts quickly, so the loop is right nearly every time. A host can
  pass its own tests and fail rarely.

## Root Cause

Two flags in `src/sharedspice.c`, `fl_running` and `fl_exited` (`:471-472`),
start as FALSE and TRUE.

- `runc()` sets `fl_running = TRUE` and creates the thread (`:689-696`).
- `fl_exited` becomes FALSE only in a new thread: in the first lines of
  `_thread_run()` (`:511-514`), and in `_cthread_run()`, the thread that
  runs the control section (`:498`).
- `ngSpice_running()` returns `fl_running && !fl_exited` (`:800-803`), which
  is false between the two.

In the same interval a command that is not a `bg_` command takes the branch
at `:717-720`. `fl_running` and `fl_exited` are both set, so `_thread_stop()`
has nothing to wait for (`:556-579`): it clears `fl_running` and returns, and
`cp_evloop(buf)` runs the command in the caller's thread. A second `bg_`
command in the interval passes the test `fl_bg && fl_exited` at `:689` and
starts a second thread.

## Acceptance Criteria

1. From the return of a `bg_` command until its thread has ended,
   `ngSpice_running()` is true.
2. A command that arrives in that time is refused with the warning for a
   running simulation (`:722`), or waits. It never runs beside the background
   thread.
3. A test of the library sends `bg_run` and asks at once, many times over,
   and never gets false before the callback `BGThreadRunning` has reported
   the start.

## Resolution

None yet. A caller can avoid it today by waiting for the callback
`BGThreadRunning`, which `_thread_run()` calls once the thread runs
(`:516-517`), before it begins to poll.
