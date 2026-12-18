# Issue: A `resume` That Fails Leaves `$sim_status` at 0

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`f40443ad1`: `com_resume()` in `src/frontend/runcoms2.c`, one line of
`sim_refused()` in `src/frontend/runcoms.c`, and the number of the
capability `pipe-server` in `src/include/ngspice/features.h`, which is
2 with this change.

The defect is older than the fork. The variable `sim_status` came into
upstream in 2016 (`4a3f02e97`, "add variable 'sim_status' to indicate if
a simulation has been aborted") and was written in the code of `tran`
and `run` only; `com_resume()` of upstream's tag `ngspice-45` does not
name it (read). Upstream ngspice 45.2 (`/usr/bin/ngspice`), measured
with the batch deck of the Summary without its two `endreply` lines, a
command that it does not have: `STATUS-BEHIND-RESUME=0`, `Note:
Simulation executed from .control section`, status 0. The count of the
commands that failed (`endreply`) is the fork's, of `ver_54`, and was
put into the code of `tran` and `run` as well and not into `resume`.
Nothing was sent upstream.

## Summary

A transient that `stop` has stopped goes on with `resume`. The command
that began the run says how it ended: `$sim_status` is 1 behind a
`tran` or a `run` that was aborted or not started and 0 otherwise, the
command is counted for `endreply` when the analysis did not complete,
and a batch run whose deck has no analysis card reads the variable at
its end and ends with status 1 when it is not 0. `resume` did none of
it. Behind a resumed part that ended with `simulation aborted` the
variable was still the 0 of the `tran` that had been stopped.

**The deck**, built-in devices only (`tests/regression/exitstatus/
resume-aborts.cir`): a pulse through 1 kOhm onto 10 pF and a diode with
1 kOhm behind it. The run is stopped behind 30 ns, `altermod dm n = 0`
gives the diode an emission coefficient with which no time step
converges, and the part that `resume` starts ends at once.

```
.control
set num_threads=1
stop when time > 30n
tran 1n 100n
echo "STATUS-BEHIND-TRAN=$sim_status"
endreply TRAN
altermod dm n = 0
resume
echo "STATUS-BEHIND-RESUME=$sim_status"
endreply RESUME
.endc
```

On the build of `f40443ad1` (sha256 `ef172526...`), as a batch run:

```
STATUS-BEHIND-TRAN=0
TRAN status=fail errors=1
STATUS-BEHIND-RESUME=0
RESUME status=ok errors=0
Note: Simulation executed from .control section
```

with `doAnalyses: TRAN:  Timestep too small; time = 3.01e-08, timestep =
1.25e-21: cause unrecorded.` and `simulation aborted` on the standard
error, and status 0. The same deck with `tran 1n 100n` in the place of
`resume`, which aborts in its operating point: `tran simulation(s)
aborted`, `$sim_status` 1, counted, and status 1 with `Error: incomplete
or empty netlist ... no simulations run!`.

Each way in which `resume` ends, measured on that build with the pipe
server (`ngspice -n --pipe-server`) and in batch runs, beside what
`tran` or `run` leaves in the same situation:

| `resume` ends | it left | `tran`, `run` leave |
| --- | --- | --- |
| the part is aborted | `$sim_status` as it was, not counted | 1, counted |
| the part is stopped again (`stop`) | as it was, not counted | 0, counted |
| the run reaches its end | as it was, not counted | 0, not counted |
| no run is in progress: `Note: run starting`, and the `run` of the deck | what that `run` leaves | the same |
| the file of the run cannot be opened (`run <file>` that was stopped) | as it was, not counted | as it was, counted |
| `Error: circuit not parsed.` | as it was, not counted | as it was, counted |
| `Error: there aren't any circuits loaded.` | as it was, not counted | as it was, counted |
| a line with a word too many, `resume now` or `step 1 2`, which the command reader does not run (`Error: resume: too many args, 1: the command takes at most 0.`) | as it was, counted | 1, counted (`run one two`; issue `0124`) |

"As it was" is the 0 of the `tran` that was stopped, unless something
wrote the variable in between: behind a line of an analysis that the
command reader does not run (`run one two`, issue `0124`), which leaves
1, a `resume` that ran to the end of the run still read 1.

`step` is `resume` for a number of time points and was the same: a
`step 5` that went on with a run was not counted and one that aborted
left 0, while a `step 5` that started the run was counted when it
stopped, by the `run` in it.

## Impact

A program that runs a long transient in parts writes a batch deck
with a loop: `stop after <rows>`, the `tran` line, and while the run has
the rows of its target, the next `stop after` and `resume`. Behind the
loop stands the guard that every analysis gets,

```
if $sim_status ne 0
  echo RUN-FAILED
  quit 1
end
```

and it reads no status between the parts. Such a deck took a run of
which a part had aborted for one that had reached its end: the guard
read the 0 of the `tran`, the commands behind it ran, and the deck ended
with its `quit 0`. A program on the pipe server got `status=ok` from
`endreply` behind a `resume` that had aborted.

Nothing wrong was computed: the rows of the run are the same.

## Root Cause

`com_resume()` in `src/frontend/runcoms2.c`. It calls `if_run(...,
"resume", ...)`, which returns 0 for a run that reached its end, 1 for
one that was stopped and 2 for one that was aborted, and used that
number for two things only: the message (`simulation interrupted`,
`simulation aborted`) and `ci_inprogress` of the circuit. It never
wrote `sim_status` and never called `cp_cmd_failed()`, also not where
it returns before the run (no circuit, a circuit that is not parsed,
`fopen()` of the file of the run).

`dosim()` in `src/frontend/runcoms.c`, the code of `tran`, `run` and
the other analyses, sets `sim_status` to 0 before `if_run()`, to 1 for
its returns 2 and 3 (not started), and calls `cp_cmd_failed()` for 1, 2
and 3 and where it returns before the run. The two functions were
written apart, and each thing that was added to the one, the variable in
2016 and the count in `ver_54`, was not added to the other.

A line that has more words than its command takes never reaches the
function of the command: `refuse()` in `src/frontend/control.c` counts
it and calls `sim_refused()` in `src/frontend/runcoms.c`, which writes
1 where the command is one of a list (issue `0124`). The list had the
analyses and `run`, and not `resume` and `step`.

## Acceptance Criteria

1. Behind a `resume` whose part is aborted `$sim_status` is 1, the
   command is counted by `endreply`, and a batch run whose control
   section ends there, with no analysis card in the deck, ends with
   status 1, as behind a `tran` that is aborted.
2. A `resume` that is stopped again is counted and leaves 0; one that
   reaches the end is not counted and leaves 0.
3. A `resume` that does not begin (the file of the run, a circuit that
   is not parsed, no circuit) is counted and leaves `$sim_status` as it
   is.
4. A `resume` with no run in progress is as it was: also one behind a
   transient that has reached its end, which in a batch run of a deck
   without an analysis card prints `Note: run starting`, adds no row
   and leaves `$sim_status` at 0. The loop of such a program gives it
   whenever the run ends on a target.
5. A deck whose parts all end well has the same standard output, the
   same standard error, the same `$sim_status` and the same exit status
   as before.
6. What a run prints is as it was, and so are the lines of the run log.
7. Each of 1 to 3 is held by a test that fails on the build of
   `f40443ad1`, and 4 and 5 by tests that pass on both.
8. A line of `resume` or of `step` that has a word too many, and is not
   run, leaves `$sim_status` at 1, as such a line of `run` does. A test
   holds it.
9. A program can ask an executable whether it has this change. A test
   holds the number.

## Resolution

`com_resume()` says how it ended as `dosim()` does:

- `sim_status` is set to 0 before `if_run()` and to 1 when it returns 2;
- `cp_cmd_failed()` is called when it returns 1 or 2, and at each of
  the returns before the run (five lines; two of them are in the
  branch of the Windows builds, which was not compiled here).

Nothing else of the function is changed: the messages, `ci_inprogress`,
the file of the run. `step` calls this function and has the same. With
no run in progress the function calls `com_run()` as before, and
`dosim()` says everything for it. A part that an interrupt (SIGINT)
stops comes back from `if_run()` with the same 1 as one that `stop`
stops and is counted with it; that was read and not run, no test of the
tree sends a signal.

Where `resume` does not begin it leaves `sim_status` alone, because
`tran` and `run` do so there (the table above; `run <file>` with a file
that cannot be opened and an analysis without a circuit return before
the variable is written). That is the rule of the brief of this change,
"as `tran` and `run` in the same situation", and not a judgement that
it is the best value: see "Not Changed".

`sim_refused()` has `com_resume` and `com_step` in its list: a line of
either that has a word too many is not run and leaves 1, where it left
the variable as it was. The run that was stopped is still stopped behind
such a line, and the 0 of the `tran` said nothing of it. In a batch run
whose control section ends behind such a line the status is 1 now, as
behind `run one two`.

`CAPABILITY_PIPE_SERVER` in `features.h` is 2. It is the line
`capability.pipe-server` of `ngspice --features` and the variable
`server_version` of a run, and `doc/claude/specs/pipe-server.md`,
section 5, says that the number goes up when what `endreply` counts
changes: `resume` and `step` are counted where they were not. A program
that reads `$sim_status` behind a `resume`, or the line of `endreply`
behind one, asks for 2 or more. With 1 the executable has the pipe
server and `endreply`, and a `resume` that says nothing. Nothing else of
`ngspice --features` changes: 303 lines, one of them different.

Measured on the build with the change of `com_resume()` (sha256
`a711f9e5...`) against the staged build of `f40443ad1` (sha256
`ef172526...`), each line the only difference of its run but for the
lines of the run log that name the executable, the host and the times.
The last four rows, and every test below, on the build that also has the
line of `sim_refused()` and the number (sha256 `a40bbbfb...`):

| run | before | now |
| --- | --- | --- |
| the deck above, `ngspice -b -n` | `STATUS-BEHIND-RESUME=0`, `RESUME status=ok errors=0`, `Note: Simulation executed from .control section`, status 0 | `STATUS-BEHIND-RESUME=1`, `RESUME status=fail errors=1`, `Error: incomplete or empty netlist` and its two lines on the standard error, status 1 |
| the deck above, read by `source` in `ngspice -n -p` | `STATUS-BEHIND-RESUME=0`, `RESUME status=ok errors=0` | `STATUS-BEHIND-RESUME=1`, `RESUME status=fail errors=1` |
| the deck above, read by `source` in `ngspice -n --pipe-server` | the same two lines | the same two lines |
| two `resume` that `stop when time > 30n` stops again | `status=ok errors=0` twice, 0 | `status=fail errors=1` twice, 0 |
| `resume` behind a line of an analysis that is not run (`run one two`), stopped again, and then to the end | `sim_status 1` behind both | `sim_status 0` behind both |
| `resume` with no circuit | `status=ok errors=0` | `status=fail errors=1`; the variable is not made |
| `resume` behind `run <file>`, the directory of the file renamed | `status=ok errors=0`, 0 | `status=fail errors=1`, 0; the run is still stopped and goes on when the file can be opened. With `run one two` in front of it, which leaves 1: 1 on both builds |
| `resume` of a circuit that is not parsed (batch run) | `status=ok errors=0` | `status=fail errors=1`; the variable is not made |
| `resume` with no run in progress, with a `.tran` card and without | the lines of `run` | the same lines |
| `step 5` that goes on with a run | `status=ok errors=0`, 0 | `status=fail errors=1`, 0 |
| `step 5` whose part is aborted | `status=ok errors=0`, 0 | `status=fail errors=1`, 1 |
| `tran` that is aborted, pipe server and batch run | 1, counted, status 1 | the same |
| `resume now` behind a `tran` that was stopped, `ngspice -n -p` | `Error: resume: too many args, 1: the command takes at most 0.`, `status=fail errors=1`, 0 | the same line, `status=fail errors=1`, 1 |
| `step 1 2` behind a `resume` that was stopped again, pipe server | `status=fail errors=1`, the value before it | `status=fail errors=1`, 1 |
| a batch run whose control section ends behind `resume now`, or `step 1 2`, with the `tran` stopped | 0, `Note: Simulation executed from .control section`, status 0 | 1, `no simulations run!`, status 1, as behind `run one two` on both builds |
| `ngspice --features`; `$server_version` | `capability.pipe-server=1`; 1 | `capability.pipe-server=2`; 2 |

With `.options klu` on the decks of the tests `resume-aborts.cir`,
`resume-loop.cir`, `resume-loop-aborts.cir` and `resume-ended.cir`: the
same lines.

By hand, once on 2026-12-18, with a Verilog-A module (`col_res` of
`tests/osdi/coltemp_up.osdi`, an instance with `r=0`, `tran 1n 100n
infotimes=[10n 25n 80n]` stopped behind 30 ns, `alter nc r = 1k`,
`resume`): `Error: nc: module col_res: does not join a and n now, and
did in the setup.`, `doAnalyses: operation not supported`, `simulation
aborted`; before `$sim_status` 0 and `status=ok errors=0`, now 1 and
`status=fail errors=1`. The plot of `infotimes`
keeps its two rows and the variable `infotimes_plot` stays set, as
before.

### A deck whose parts all end well

`tests/regression/exitstatus/resume-loop.cir` is the deck of such a
program, in the shape in which it is written:

```
set cktgt = 40
let ckdone = 0
stop after $cktgt
tran 1n 100n
while ckdone = 0
  if length(v(a)) >= $cktgt
    echo "CHECKPOINT rows=$cktgt"
    let const.cknext = $cktgt + 40
    set cktgt = "$&const.cknext"
    stop after $cktgt
    resume
  else
    let ckdone = 1
  end
end
write resume-loop.raw
if $sim_status ne 0
  echo RUN-FAILED
  quit 1
end
```

and behind the guard a line with `$sim_status` and the rows, an `op`, a
last line and `quit 0`. The run has 137 rows and four parts, stopped
after 40, 80 and 120 rows. On both builds: status 0, `LOOP-ENDED
sim_status=0 rows=137 last=1E-07`, `RUN-COMPLETE sim_status=0`, the same
12 lines on the standard error (`cmp`), and the same 55 lines on the
standard output but for four lines of the run log at the start (`Run:
exe`, `Run: host`, `Run: start`, `Run: cmd`) and its last one, `Run: end
run`, with the times and the memory of the process. The file of the 137
rows that the deck writes, in letters (`set filetype=ascii`, by hand),
is the same on both, line for line. The same again on the build
`a40bbbfb...`, with the file as the deck writes it (`cmp`).

Each `resume` of that loop that is stopped by the next `stop after` is
now counted by `endreply`, as the `tran` in front of it always was. The
deck has no `endreply`, and nothing else reads the count.

### A `resume` behind a transient that has reached its end

When the run ends with the rows of its target, the loop raises the
target, sets the stop and gives `resume` on a transient that is over;
it leaves in its next round. That `resume` finds no run in progress and
is `run`, by `com_run()`, which this change does not touch.

Measured with a deck of the main session (`tran 0.1n 100n`, 1032 rows;
`resume`; `stop after 5000`; `resume`; `quit 0`) and with
`tests/regression/exitstatus/resume-ended.cir`, which is that deck with
`tran 1n 100n`, `endreply` behind each command and no `quit`: on both
builds `Note: run starting` twice on the standard error and nothing
else, `$sim_status` 0 behind each of the three commands, the rows of
the transient unchanged, `status=ok errors=0` three times, `Note:
Simulation executed from .control section`, status 0; the standard
output is the same but for the lines of the run log named above. The
deck of the main session again on the build `a40bbbfb...`: the same.

In the pipe server the same three commands answer otherwise, before and
now: a `run` of a deck without an analysis card is `Warning: No job
(tran, ac, op etc.) defined:`, `run simulation not started`,
`$sim_status` 1 and `status=fail errors=1` there, where a batch run goes
on without a word. `tests/regression/pipeserver/serve-resume.srv` has it
(`NOTHING`). Nothing of it is changed.

By hand, the loop above with targets on which the run ends (57, 97 and
137 of 137 rows), on both builds the same: the third stop is met and no
`doAnalyses: pause requested` follows it, `CHECKPOINT rows=137`, `Note:
run starting`, `LOOP-ENDED sim_status=0 rows=137`. The guard does not
fire. The `op` behind it does not run: see "Not Changed".

### A part that aborts

`tests/regression/exitstatus/resume-loop-aborts.cir` is the deck above
with `altermod dm n = 0` before the third `resume`. The part aborts with
the 80 rows of the stop before it, which are fewer than its target of
120: the loop is left by its `else`, the rows are written, and the guard
reads the 1 that the `resume` left: `RUN-FAILED sim_status=1 rows=80`,
status 1. On the build of `f40443ad1` the guard passed (`LOOP-ENDED
sim_status=0 rows=80`), the `op` behind it was looked for, and the deck
ended with `quit 0`. The loop reads no status and needs none: a part
that aborts never has the rows of its target.

`$sim_status` is the 1 of a part that aborted only until the next
analysis or the next `resume` writes it, and a `resume` behind a run
that was aborted is `run`, as behind one that has ended. By hand, with a
loop of another shape, which goes on while the last time of the plot is
before the end of the run and so gives `resume` again behind a part
that aborted (a bound of eight rounds): `sim_status 1` behind the part
that aborted, where it was 0, then six times `Note: run starting`, each
leaving 0, and behind the loop a guard that passes, status 0, on both
builds. The last time of the plot stays at 36.05 ns through those
rounds, so without its bound that loop would not end. A loop of that
kind has to leave at the first `resume` that leaves another value than
0.

### Tests

| test | what it holds | on the build of `f40443ad1` |
| --- | --- | --- |
| `tests/regression/exitstatus/resume-aborts.cir` | criterion 1 in a batch run: the two values of the variable, the two lines of `endreply`, the messages, status 1 | FAIL: `expected exit status 1, got 0`; no line `STATUS-BEHIND-RESUME=1`, `RESUME status=fail errors=1`, `no simulations run!` |
| `tests/regression/exitstatus/resume-loop.cir` | criterion 5: status 0, the lines of the three stops, the line behind the guard, the last line, the rows in the file, the whole standard error | PASS, which is what it is for |
| `tests/regression/exitstatus/resume-loop-aborts.cir` | the guard behind that loop with a part that aborts: `RUN-FAILED sim_status=1 rows=80`, status 1 | FAIL: `expected exit status 1, got 0`; no line `RUN-FAILED sim_status=1 rows=80` |
| `tests/regression/exitstatus/resume-ended.cir` | criterion 4: a `resume` behind a transient that has ended, with and without a stop set: 0, the same rows, not counted, the whole standard error, status 0 from the end of the batch run | PASS, which is what it is for |
| `tests/regression/exitstatus/resume-refused.cir` | criterion 3: the three ways, each counted, the variable left alone, which for the file is the 1 that a line of `run` that is not run has left in front of it and for the other two a variable that is not there; and a `resume` that goes on when the file can be opened again and leaves 0 | FAIL: no line `RESUME-NO-FILE status=fail errors=1`, `STATUS-BEHIND-FILE=0`, `RESUME-NOT-PARSED status=fail errors=1`, `RESUME-NO-CIRCUIT status=fail errors=1` |
| `tests/regression/pipeserver/serve-resume.srv` | what the pipe server answers: no circuit, a line of `resume` that is not run, stopped again behind a line that left 1, a line of `step` that is not run, `step`, to the end, aborted, no run in progress, a `step` that is aborted | FAIL: eleven lines differ, `NOCIRCUIT`, `AGAIN`, `STEP`, `ABORTED` and `STEPABORTED` with `status=ok errors=0`, `sim_status 0` behind the line of `resume` that is not run, `sim_status 1` behind the three parts that were stopped or ran to the end, and `sim_status 0` behind the two that aborted |
| `tests/regression/opserver/capability-variables.cir` | criterion 9: `server_version` is 2 | FAIL: `opsrvchk server_version is 1` |
| `tests/regression/features/agree-build.cli` | criterion 9: `capability.pipe-server=2` of `ngspice --features`, and the variable has the number of the line | FAIL: no line `capability.pipe-server=2` |

The failures are those of the test driver run by hand on the staged
build of `f40443ad1` (sha256 `ef172526...`); the last two are those of
the build `a711f9e5...`, which has the same number.

Criterion 8 is the two lines `RESUMEWORDS` and `STEPWORDS` of
`serve-resume.srv`. On the build `a711f9e5...` that test failed with
two lines, `sim_status 0` behind each of them. On the staged build the
second of them reads 1 for another reason, the 1 that the `resume` in
front of it did not write over.

The file of the run in `resume-refused.cir`: with a `com_resume()` that
writes its 0 before it opens the file (a switch read from the
environment, in the build tree for one run and taken out again; the
build is `a711f9e5...` again behind it) the test fails with `no line
STATUS-BEHIND-NO-FILE=1`.

`tests/regression/exitstatus` has 61 tests (56), `tests/regression/
pipeserver` 13 (12). Run on the build `a711f9e5...`, each directory by
`make -k check`: those two, `tests/regression/opserver` (9),
`tests/regression/pipe` (108 and the known failure of
`resource-keyword-case.cmd`), `tests/regression/infotimes` (25), `misc`
(58), `runlog` (23), `temper` (16), `features` (33), `tests/lint` (2)
and `tests/osdi` (144): no other failure. Run again on the build
`a40bbbfb...`: `exitstatus`, `pipeserver`, `opserver`, `features`,
`runlog`, `pipe` and `tests/lint`, with the same numbers.

## Not Changed

- **A `resume` or an analysis that does not begin leaves `$sim_status`
  as it is.** `run <file>` with a file that cannot be opened, `tran`
  without a circuit or with one that is not parsed, and now `resume` in
  the same three places: counted, and the variable is what the analysis
  before left, or is not there. A guard on the variable does not see
  them. A line of an analysis or of `run` with too many words has been
  1 since issue `0124`, and one of `resume` or `step` is 1 with this
  change.
- **A `resume` behind a run that was aborted starts the run of the
  deck**, and writes the variable anew ("A part that aborts").
- **A run that ends on a `stop after` leaves the request to stop
  standing**, and the next analysis is given up. By hand, on both
  builds the same: `stop after 137`, `tran 1n 100n` (137 rows, the stop
  of the last row is met and the run ends there, `$sim_status` 0), then
  `op`: `doAnalyses: operating point given up on an interrupt`, `op
  simulation(s) aborted`, `$sim_status` 1; a second `op` runs. With a
  stop that the run does not reach the first `op` runs. In the loop
  with the targets 57, 97 and 137 it is the `op` behind the guard that
  is given up. `tests/regression/pipe/interp-stop-after.cmd`, part 6,
  has the same for a transient behind such a run. A deck of that
  program whose run ends on a target loses the first analysis behind
  its loop to it. Issue `0130` is the cure: no analysis but the one
  that the request was made for takes it.
- **The files of `doc/claude/feedback/xschem_opserver`** are the record
  of an exchange of November 2026 and name `server_version` 1 as it
  was then (`repro/expected_ver54.txt`).
- **The count of a `step` that the run does not use up stays** and
  stops the next analysis: `step 50` seven rows before the end of a
  run, then `tran 1n 100n`: `Note: Stopped after 50 steps.`, `tran
  simulation interrupted`, 43 rows. Before and now, by hand. Issue
  `0130` is the cure: what is left of the count ends with the run that
  the `step` went on with.
- **`set noparse` and `source` of a deck end ngspice with a
  segmentation fault**, in the pipe server, with `-p` and in a batch
  run, and upstream 45.2 in a batch run as well (status 139). It was
  met when a circuit that is not parsed was looked for; the test has
  one from a deck with a card that cannot be read.
- `resume` does not evaluate the `.measure` lines of a deck at the end
  of the run, as `run` does (read in `dosim()`, not run).
- `destroy` of the plot of a run that is stopped, and `resume` (issue
  `0127`, resolved since: the run goes on in a new plot), and the
  rawfile of a run that was stopped and resumed, whose header is not
  brought up to date.
