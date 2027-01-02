# Issue: A Redirection That Fails Leaves a Batch Run at Status 0

## Status

Resolved on 2027-01-02 on branch `ver_55`, on top of commit `2658b9060`.
Decided by the repo owner on 2027-01-01, in the words "report failure with
meaningful error message", after the xschem session raised it as an open
point of issue 0145.

This is an exception to the decision of issue 0069, "the exit status is not
going to change". 0069 is about an analysis that did not run, for which
`$sim_status` is the answer. Here there is nothing a deck can read: the
command is not run at all.

## Summary

    * the folder results does not exist
    v1 in 0 dc 1
    r1 in out 1k
    r2 out 0 1k
    .control
    op
    print v(out) > results/out.txt
    .endc
    .end

`ngspice -b` printed `results/out.txt: No such file or directory`, did not
run the `print`, and ended with status 0. (Before issue 0145 the line was
`No such file or directory` without the name.)

## Impact

A program that starts a batch run and reads its exit status, a script or
xschem, takes the run for a success although a result file is missing. The
one sign is a line on the standard error that names neither the command
nor what follows from it.

## Root Cause

`docommand()` in `src/frontend/control.c` does not run a command whose
redirection `cp_redirect()` (`src/frontend/streams.c`) could not set up. It
counts the line as an error for `endreply` and returns. Nothing else keeps
it, and the end of a batch run in `main()` reads `$sim_status` only.

## Acceptance Criteria

1. A batch run in which a redirection failed ends with status 1: at the
   end of the deck, with the analysis run from `.control` or from the dot
   cards, and at a `quit` or `quit 0`.
2. The deck goes on behind the line, as before.
3. `quit N` with N not 0 ends with N.
4. Each such command has one line on the standard error that names the
   command, the file, the reason, and that the command is not run. The
   run has one line at its end with the count and the status.
5. A redirection that is opened, and a command that fails without a
   redirection, leave the status as it was.
6. A run that is no batch run (`-p`, `--pipe-server`, the prompt) keeps
   its status. `endreply` counts the command as before.

## Resolution

- `cp_redirect()` says every failure through `redirect_error()`, one line:
  `Error: print: cannot write results/out.txt: No such file or directory;
  the command is not run.` The same form for a file that cannot be read,
  a redirection without a file name, a second redirection of one kind,
  `<<`, and a file that `noclobber` keeps. Every one of these was a command
  that is not run, and every one fails the batch run.
- `docommand()` counts such commands, and `cp_end_status()` in `control.c`
  turns the status 0 of a batch run into 1 where the count is not 0, with
  the line `Error: 2 commands were not run because their redirection
  failed: the batch run ends with status 1.` `sp_shutdown()` in `main.c`
  and `com_quit()` call it.
- `quit 0` is 1 as well: a deck cannot learn that a redirection failed, so
  its 0 was not written in view of it.

Tests: `tests/regression/exitstatus/redirect-lost.cir`,
`redirect-lost-quit.cir`, `redirect-lost-quit-zero.cir`,
`redirect-lost-quit-three.cir`, `redirect-lost-dotcard.cir`,
`redirect-refused.cir` and `redirect-kept.cir` (the negative control);
`tests/regression/features/redirect-lost-pipe.cli` (`ngspice -p`);
`tests/regression/pipeserver/serve-redirect-lost.srv`.

Each of the six decks that assert status 1 or the new lines failed on the
build of `2658b9060`; the negative control and the server test passed on
it. Whole suite on the new build, 2027-01-02: 992 PASS and the one known
FAIL (`resource-keyword-case.cmd`).

## Left as it was

- A command that fails for another reason does not fail a batch run
  (`tests/regression/exitstatus/control-refused-command.cir`).
- The commands behind a `;` on the line of a failed redirection are not
  run either, as before.
- `libngspice` has no exit status of its own.
