# Spec: the pipe server, `endreply`, and a load that fails without loss

## Status

Implemented on `ver_54`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

It answers the requests of the xschem OP Analyzer, a window that keeps one
ngspice running and solves one device again at every change of a size or a
bias (`/home/analog/ngreq_opserver`, 2026-11-29). The other parts of that
work have files of their own: `saved-deck.md`, `alter-rebin.md`, `opvmax.md`.

Files:

| file | part |
| --- | --- |
| `src/main.c` | the flag `--pipe-server`, `app_serve_lines()`, the X11 call of `-p` |
| `src/frontend/control.c` | the count of failed commands, `cp_cmd_failed()`, `cp_cmd_abandoned()`, `com_endreply()` |
| `src/frontend/error.c` | `controlled_exit()`: a fatal error of a command is not one of the process |
| `src/frontend/signal_handler.c` | `ft_sigintr_cleanup()` for the server, `ft_server_watch()` |
| `src/frontend/inp.c` | the guard of a load (`load_guard`, `inp_dodeck_failed()`, `inp_load_recover()`), `inp_reset()`, the option line of a sourced file |
| `src/frontend/runcoms2.c` | `com_rset()`, `com_resume()` |
| `src/frontend/runcoms.c` | `sim_refused()`: the commands whose line, when it is not run, leaves `sim_status` at 1 |
| `src/frontend/inpcom.c` | `circbyline_names_file()`; `endreply` keeps its case |
| `src/frontend/cpitf.c` (`ft_cpinit`) | `server_version`, `safereset_version` |
| `tests/bin/check_server.sh`, `tests/regression/pipeserver/` | the tests of the process |
| `tests/regression/opserver/` | the tests of the commands, in batch mode |

## 1. `ngspice --pipe-server [deck]`

Commands on the standard input, answers on the standard output. A deck named
on the command line is loaded first, as with `-p`.

- One command line per line of the input, taken as it is. No prompt, no echo
  of the command, no line editing, no history file read or written.
- No banner, no news. Graphics are never set up, so the process is the same
  with and without `DISPLAY`. `plot` has no window; `hardcopy`, `gnuplot`
  and `write` work as in batch mode.
- `spinit` is read, and `.spiceinit` as with `-b` (the directory of the
  deck, `SPICE_USERINIT_DIR`, the working directory, `HOME`); `-n` leaves
  `.spiceinit` out.
- The variable `interactive` is not set and `cp_interactive` is false, as
  for the commands of a `.control` section in a batch run. So no command
  asks for a missing argument, `quit` never asks, and a numparam error is an
  error of the load, not a question.
- The standard output is line buffered: a line is on the pipe when it is
  printed. The standard error is unbuffered, as always.
- The end of the input ends the process with status 0, as `quit` does.
- `SIGINT` stops an analysis that runs (an operating point as well, see
  `opvmax.md`) and returns to the command loop. The lines that are already
  in the pipe are read next. A command that an interrupt has ended counts
  as failed. An interrupt that arrives between two commands, while the
  server waits for a line, does nothing: the analysis it was meant for has
  ended.

`-p` is not changed, but for one fault. Its contract is "treat the pipe as a
terminal": front ends wait for its prompt. Without a controlling terminal it
counts as a background process and called the X11 input routine, which ended
in a segmentation fault when there was no display. The call is now made only
when X11 is the input device.

The name is not `--serve`: `getopt_long` takes that for `--server` on every
ngspice that does not know it.

### 1.1 Nothing but `quit` and the end of the input ends it

- `controlled_exit()` with a status other than 0 does not exit while the
  server serves (`ft_trap_fatal`): it prints `ERROR: fatal error in ngspice,
  the command is given up` and jumps to the command loop, where an interrupt
  lands. So a deck whose `.include` file is missing, a `.lib` that is not
  found, a numparam error, is a failed command.
- Not while an analysis runs (`ft_setflag`): the circuit would be left in
  the middle of a solution. A fatal error inside an analysis ends the
  process as before.
- `source` of a file that is not there returns; outside the server it ends
  a batch run.
- Three interrupts during one command that does not react to them end the
  process, as before.

### 1.2 The owner

The server ends when its input ends, but it does not read its input while an
analysis runs. So once a second (`SIGALRM`, `setitimer`) it looks at the
other end of its standard output with `poll()`. When that is a pipe, a
socket or a terminal and the reader is gone, it writes one line to the
standard error and ends at once with status 1, whatever it is doing.

A standard output that is a file never reports a reader. A writer that has
closed the standard input is no sign either: `printf ... | ngspice
--pipe-server` has commands still to run.

Where `poll`, `setitimer` or `sigaction` are missing (`configure` tests for
them) there is no watch.

## 2. `endreply <token>`

One line on the standard output, flushed:

```
<token> status=ok errors=0
<token> status=fail errors=<n>
```

`n` is the number of commands since the last `endreply` that did not do
their work; the count then starts again. It works in every mode. The token
is one word and keeps its case, also in a deck or a command file.

What counts, one for each command:

- a command that is not known, not implemented, or has too few or too many
  arguments; a redirection that cannot be opened;
- `alter` and `altermod` that changed nothing (no such device, no such
  parameter, no value, a size that no model bin covers);
- `alterparam` that changed nothing;
- `reset` that failed; `source`, `circbyline` (its last line) and `loaddeck`
  that built no circuit; `savedeck` that wrote no file;
- an analysis that did not complete: not started, aborted, interrupted, or
  no circuit;
- `resume`, and `step`, that left the run short of its end or did not
  begin: stopped again, aborted, no circuit, a circuit that is not parsed,
  the file of the run cannot be opened (since issue `0129`; before it
  neither was counted, whatever the end, unless no run was in progress and
  the `run` that they then start was);
- `print`, `let` and any other command whose expression has no value (the
  count is in `ft_evaluate()`);
- a command that an interrupt or a fatal error has ended.

A command inside a sourced file or a `.control` section counts for itself;
the `source` counts only when it failed itself.

It does not count warnings, and it does not see an error message of a
command that is not in the list above.

`sim_status` is as it was: 1 after an analysis that was aborted or not
started, 0 otherwise. `endreply` counts an interrupted analysis too.
Since issue `0129` `resume` and `step` write it as the command that began
the run does: 0 while the run goes on and behind a part that was stopped
again or reached the end, 1 behind a part that was aborted. Before, it
stayed what the `tran` that was stopped had left, 0. Where one of the two
does not begin it is left as it is, as by `tran` without a circuit. It is
the value of the last command that wrote it: a `resume` with no run in
progress, behind a run that was aborted or one that reached its end, is
`run`, as it always was, and writes it anew. For a deck without an
analysis card that is `run simulation not started`, 1 and counted here,
and 0 and not counted in a batch run, which says nothing there.
Since issue `0124` it is also 1 behind a line of an analysis command, or
of `run`, that has too many words and is not run: the line was counted
here before, and `sim_status` stayed what the analysis before had left.
The message of such a line begins with `Error:` and names the command,
the number of words and the bound. Since issue `0129` such a line of
`resume` or of `step` leaves 1 as well: the run that was stopped is
still stopped behind it.

What a run has not used does not reach the next analysis (issue
`0130`). A stop that the last row of a run meets is said, and the run
ends there, a dc sweep excepted, which is stopped behind its last row.
The request to stop that was made for that row is for the analysis of
the row, and no other analysis takes it; what is left of the count of a
`step` ends with the run that the `step` went on with or started, also
where that run is given up for an analysis of another circuit. Before,
the analysis behind such a run took the request and was given up
(`operating point given up on an interrupt`, `sim_status` 1, counted),
or was stopped behind the rows that were left of the count (counted).
The numbers of section 5 did not go up for it: nothing that `endreply`
counts means something else. A program cannot ask an executable for
this change.

A `resume` or `step` that brings the run of a deck with `.measure` lines
to its end prints those lines (issue `0134`), as the command that began
the run does at the end of a run that is not stopped: the block stands
on the standard output behind `No. of Data Rows` and in front of the
line of `endreply`, which does not count a measure that fails. A deck
without `.measure` lines prints what it printed, and no number of
section 5 went up.

In a deck with more than one analysis card a stop holds the run at the
analysis that is stopped (issue `0135`): the cards behind it are not
begun in that part, so at the stop the plot in use is that of the
stopped analysis and no plot of a later card is there yet. `resume` and
`step` go on with the stopped analysis, leave the cards in front of it
alone and then begin the cards behind it; the count of a `step` runs on
from one analysis into the next. A deck with one analysis card, and a
`resume` with no run in progress, are as they were, and no number of
section 5 went up: a program cannot ask an executable for this change.

## 3. A load that fails changes nothing

`inp_spsource()` builds a circuit from a deck. Under the guard
(`load_guard`) a deck with an error leaves the circuit that was the current
one in place, with its models, saves and parameters; what was built of the
new one is freed (`inp_dodeck_failed()`), or given up when a jump has left
the load (`inp_load_recover()`).

The guard is on

- for `reset` and `loaddeck`, in every mode;
- for every deck the pipe server loads: `source`, `circbyline`, the deck of
  the command line.

Outside the server `source` is as it was: a deck with an error on a card
leaves a circuit with no ckt as the current one, and `run` says `circuit not
parsed`.

In every mode a load that fails now pops the control stack; it used to
leave one level behind each time.

### 3.1 `reset`

`reset` builds the new circuit beside the old one and removes the old one
when the new one is complete. When the stored deck has an error (a length
that no bin covers after `alterparam`) it prints

```
Error: reset failed, the circuit is as it was before the reset.
```

after the messages of the load, counts for `endreply`, and the old circuit
is still loaded and can be solved. The stored deck keeps what `alterparam`
wrote, so a further `alterparam` and `reset` work, and a second `reset`
without one fails the same way.

Both circuits exist while the new one is built, so a reset needs the memory
of two for that time.

A circuit with no ckt, or one whose stored deck another circuit has taken,
is reset as before: removed, then built from the deck of the circuit that
was removed last.

`safereset_version` is 1.

## 4. Smaller changes

- `circbyline .include <file>` and `circbyline .lib <file> <section>` in a
  `.control` section or a command file keep the case of the line, as a
  `.include` card of a deck does. Typed at a prompt, or sent to the pipe
  server, the command was never folded.
- An `option` line in a sourced command file is kept for the circuits that
  are loaded later, as before, and is now also a command for the circuit
  that is loaded: `option temp = 85` in a sourced file used to change
  nothing. A `reset` reads the temperature of the deck again.
- `print @device[all]` with `set numdgt=16`, and `$&vector` with `set
  csnumprec=17`, needed no change. `print-all-precision.cir` keeps them.

## 5. The variables

Set in `ft_cpinit()`, for a program to test with `$?name` before it uses a
feature:

| variable | value | goes up when |
| --- | --- | --- |
| `server_version` | 2 | the line of `endreply`, or what it counts, changes |
| `safereset_version` | 1 | what a failed `reset` leaves changes |
| `savedeck_version` | 1 | see `saved-deck.md` |
| `rebin_version` | 1 | see `alter-rebin.md` |
| `opvmax_version` | 1 | see `opvmax.md` |

`server_version` is 2 since issue `0129`: `resume` and `step` are
counted where they were not, and write `sim_status`. It was 1 from
`ver_54` on. A program that reads the line of `endreply` or `sim_status`
behind a `resume` asks for 2 or more; one that needs the server and
`endreply` alone asks whether the variable is there. `ngspice
--features` has the same number as `capability.pipe-server`.

## 6. Limits

- A fatal error inside an analysis ends the server.
- What a load had built when a jump left it is not freed.
- The watch of the owner needs the standard output on a pipe, a socket or a
  terminal.
- The command loop has no way to send a command while an analysis runs; an
  interrupt is the only one.
- `tests/regression/pipeserver` has no test that sends a signal. The
  interrupt of an operating point was tried by hand (the ledger of the
  batch).
- Under hs and spe an `.option scale` or `.option wnflag` of a deck stays
  set as a variable of the session when its circuit is gone, and the next
  deck is read with it: after a deck with `.option scale=1u`, a deck with
  its sizes in metres finds no model bin. This is upstream's design (the
  options are read before the subcircuits are expanded); the owner
  accepted it on 2026-11-30. `unset scale wnflag` before the next deck
  gives it the defaults. With no compatibility mode both options go with
  their circuit. Decks:
  `doc/claude/batches/2026-11-30-ver54-followups/decks/sticky*.cir`.

## 7. Tests

`tests/regression/pipeserver` (driver `tests/bin/check_server.sh`: no
controlling terminal, no `DISPLAY`, an empty `HOME`; the standard output is
compared line for line):

| test | what it holds |
| --- | --- |
| `serve-basic.srv` | answers only: no prompt, echo, banner or file in `HOME` |
| `serve-eof.srv` | the end of the input ends with status 0 |
| `serve-errors.srv` | each kind of failed command is counted, a missing file of `source` does not end the server |
| `serve-circuit.srv` | a circuit by `circbyline`, `op`, `alter` |
| `serve-fatal.srv` | a missing `.include` and an unknown subcircuit: counted, and the circuit before is still solved |
| `serve-fatal-binmodel.srv` | under hsa, a subcircuit without parameters whose first card is a binned `.model` that is dropped: counted, and the circuit before is still solved; it used to end the server |
| `serve-watch.srv` | the reader gone, the input still open: ends within 5 s |
| `serve-savedeck.srv` | `savedeck` and `loaddeck` print nothing |
| `serve-resume.srv` | `resume` and `step`: the line of `endreply` and `sim_status` behind each way in which they end, and behind a line of either that is not run |
| `serve-stop-ended.srv` | the analysis behind a run that ended on the row of a stop, also the next one of the same `run`, and behind a `step` whose run ended, was aborted or was given up before the count was used up, also for another circuit: not given up and not stopped; a dc sweep, the rest of a count in the run that goes on, `step` itself, and an ac analysis with `keepopinfo` that the row of its operating point stops are as they were |
| `pipe-noterm.srv` | `ngspice -p` in the same surroundings |

`tests/regression/opserver` (driver `tests/bin/check.sh`):
`endreply-count.cir`, `reset-keeps-circuit.cir`,
`circbyline-include-case.cir`, `option-in-script.cir`,
`print-all-precision.cir`, `capability-variables.cir`.
