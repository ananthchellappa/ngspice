# Issue: A Resume in a Deck With More Than One Analysis Card Ends ngspice or Gives a Transient With Wrong Values

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`af695e2f1`: `CKTdoJob()` in `src/spicelib/analysis/cktdojob.c`, and
nothing else of the code. Comments that described the old order were
corrected in `acan.c`, `noisean.c` and `span.c` of
`src/spicelib/analysis` and in `outitf.c` and `runcoms2.c` of
`src/frontend`.

The fault is older than the fork, and upstream ngspice 45.2 has it
(run by the session that asked for this issue: status 134 or 139 for
three decks, a transient with wrong values and no message for a
fourth).

**What a stop and a `resume` do in a deck with more than one analysis
card is not what upstream does any more**, also where upstream works:

- a stop holds the run at the analysis that is stopped. The cards
  behind it are not begun in the stopped part, where upstream does
  them at once;
- `resume` and `step` go on with the stopped analysis, leave the cards
  in front of it alone and then begin the cards behind it, where
  upstream calls every card again and does one that had ended once
  more, in a new plot.

A deck with one analysis card prints and writes what it did, byte for
byte. Nothing was sent upstream.

## Summary

Six decks. A, B, C and E have an RC stage behind a pulse (`v1 in 0 dc
0 ac 1 pulse(0 1 1n 1n 1n 5n 20n)`, `r1 in out 1k`, `c1 out 0 1p`).
Each was run on the staged build of `af695e2f1` (sha256
`b7cbe488...`), A to E as batch runs and F in a pipe server.

**A. A `.dc` card in front of the `.tran` card**, stopped in the
transient: `.dc v1 0 1 0.5`, `.tran 0.1n 20n`, `stop after 65`, `run`,
`resume`. The `resume` prints `No. of Data Rows : 68` and ngspice ends
with a segmentation fault, status 139 (upstream: `free(): invalid
pointer`, status 134).

**B. An `.ac` card that is stopped, with a `.tran` card behind it**:
`.ac dec 100 1e6 1e9`, `.tran 0.1n 20n`, `stop after 250`, `run`,
`resume`. The `run` stops the ac analysis after 250 of its 301 rows
and does the transient to its end in the same part. The `resume`
brings the ac analysis to its end (`No. of Data Rows : 301`), and
ngspice ends, status 139 (upstream 139).

**C. A circuit with event-driven code models and an `.op` card in
front of the `.tran` card**: the RC stage with an `adc_bridge`, a
`d_inverter` and a `dac_bridge` behind it, `stop after 65`, `run`,
`resume`: status 139 (upstream 139). The same with an `.ac` card that
is stopped and the `.tran` card behind it.

**D. A diode stage with an `.op` card in front of the `.tran` card**:
`v1 in 0 dc 0 pulse(0 2 1n 1n 1n 5n 20n)`, `r1 in a 1k`, `d1 a out
dmod`, `c1 out 0 1p`, `r2 out 0 10k`, `.model dmod d(is=1e-14 cjo=2p
tt=1n)`, `stop after 65`, `run`, `resume`. Status 0 and no message,
and the transient is another one: 225 rows and a peak of 1.5791 V at
`out`, where the same deck run whole has 220 rows and 1.27533 V. The
two differ by up to 0.735692 V. With the `.tran` card alone the run in
parts is the whole run. Upstream has the same numbers (run by the
session that asked).

**E. Two analyses that one stop stops**: `.dc v1 0 1 0.05` (21 rows)
and `.tran 0.1n 20n` with `stop after 5`, which the fifth row of each
meets. The `run` stops the sweep after 5 rows and, in the same part,
the transient after 5. The `resume` brings the sweep to its 21 rows
and aborts the transient: `doAnalyses: TRAN:  Timestep too small; time
= 1, timestep = -2: cause unrecorded.`, `simulation aborted`,
`sim_status` 1.

**F. A transient with a schedule of the temperature that is stopped,
with a card behind it**: a divider whose upper resistor has `tc1 =
10m`, `.tran 10u 2m param=temp param_vec=[1m 127]`, `.tf v(m) v1`,
`stop after 150` (which is behind the step to 127 degrees), `run`,
`resume`. Status 0 and no message. The `.tf` card runs in the stopped
part, at the 127 degrees of the schedule: 0.3333333, where the same
deck run whole has 0.5, the value of the circuit's own 27 degrees. And
the transient that goes on reads 27 degrees in every row behind the
stop, where the whole run has 127. Found in the work on this issue.

Issue `0134` met A, B, C and E and left them ("Not Changed" 6 and 7
there).

## Impact

A user who stops a run to look at it, and a program that keeps one
ngspice running and sends `resume` or `step` (the checkpoint commands
and the pipe server of this branch are built on them), lost the
process on decks A, B and C: a pipe server answers no `endreply`
behind such a `resume`, its standard output ends. Decks D and F are
worse: no message and no status says that the values behind the
`resume` are not those of the deck. D needs a nonlinear circuit and an
analysis card in front of the stopped one; in a linear circuit the
operating point that is done again is the one that was there. F needs
a schedule of the temperature and a card behind the transient.

Every deck in which an analysis that is stopped has a card behind it
did that card in the stopped part, and again at the `resume` if it
could be done again: a noise analysis twice, in two more plots.

## Root Cause

**One root (read, and run: A to F).** `CKTdoJob()` goes through the
kinds of analysis in the order of `analInfo[]` and calls every job of
the task. Two things in that loop:

1. It did not leave at a stop. An analysis that returns `E_PAUSE` was
   noted, and the loop went on with the next job: the cards behind a
   stopped analysis were done in the stopped part (run: in B the
   transient has its 220 rows at the stop).
2. At a `resume` (`reset` 0) it called every job of the task with
   `restart` 0, the stopped one and those that had ended alike.

The jobs of a task share one circuit: its time, its state vectors and
right-hand sides, the event data of the XSPICE layer, the matrix and
what the devices are bound to. An analysis function that is called
with `restart` 0 decides from what it finds there whether it goes on,
and none of them can tell a run of its own that has ended from one
that was stopped:

- **A** (read; run: the row count, the frames, valgrind). `DCtrCurv()`
  goes on where `job->TRCVnestState >= 0`. The field is written only
  where a sweep is stopped, and a new job has 0 there, so every sweep
  that is called with `restart` 0 goes on, with the descriptor of its
  output in a `static` of the function, which the end of the sweep
  has given back. In deck A the three rows of the sweep are written
  again, into memory that the transient's descriptor has been given
  since (`No. of Data Rows : 68`: the 65 rows of the transient and 3),
  and the end of the sweep frees it. `DCtran()` then goes on with it.
  Frames of a copy of the build linked with symbols: `beginPlot()` <-
  `OUTpBeginPlot()` <- `DCtran()` <- `CKTdoJob()` <- `if_run()` <-
  `com_resume()`. valgrind on the staged build: 8 invalid reads and 2
  invalid writes, in a block of 192 bytes that was freed.
- **B** (read; run: the frames, valgrind). `DCtran()` begins where
  `restart` is set or `ckt->CKTtime` is 0, and goes on otherwise. The
  time is the circuit's: the transient that had ended in the stopped
  part left it at 20 ns. So the transient "goes on" and hands the
  output writer the plot of its job, which is NULL since it ended;
  the branch of `beginPlot()` for a run that goes on follows it. The
  same frames as A; valgrind: 1 invalid read.
- **C** (read; run: the frames, valgrind). `DCop()` cannot go on: it
  is done again, on the circuit as the stopped transient left it and
  with the event data of that transient (`EVTsetup()` is called only
  where `reset` is set). Frames: `cm_adc_bridge()` <-
  `EVTload_with_event()` <- `EVTiter()` <- `EVTop()` <- `DCop()` <-
  `CKTdoJob()`; valgrind: one invalid write of 4 bytes at address 0.
  Which pointer of the code model is NULL there was not looked for.
- **D** (read; run: the numbers). The operating point that is done
  again leaves its solution in the state vectors and right-hand sides
  that the stopped transient goes on from.
- **E** (read; run). The sweep that goes on writes its sweep value
  into `ckt->CKTtime`, as every sweep does, 1 at its end. The
  transient that the same stop had stopped goes on from a "time" of
  1 s.
- **F** (read; run: the numbers). A transient with a schedule that is
  stopped keeps the temperature of the schedule, and the circuit gets
  its own back where the transient ends. The card behind it, done in
  the stopped part, ran at the temperature of the schedule. It also
  left its own name in `ckt->CKTcurJob`. Two places ask that name at
  a `resume` whether the analysis that goes on is a transient: the
  head of `CKTdoJob()`, which then keeps the temperature of the
  schedule in place of that of the task, and `if_run()`
  (`src/frontend/spiceif.c`), which then gives the task of an analysis
  command what `option temp` has set. Both were answered for the card
  behind, so the transient went on at the temperature of the task.

The frames are of the first run of the batch that resolved this issue;
valgrind and every other run named here are of the second.

So the fault is not in one analysis. An analysis that had ended cannot
be called again as one that goes on (A, B, E), and it cannot be done
again from its start while another one is stopped (C, D): the first
takes state of another job for its own, the second writes over the
state that the stopped job needs. And a card cannot be begun while
the one in front of it is stopped (F): it runs in the state of an
analysis that has not given the circuit back.

## Acceptance Criteria

1. Decks A, B and C end with status 0. The `resume` reaches the end,
   and each analysis of the deck has the rows and the values of the
   same deck run whole: with `stop after`, which asks for no point of
   its own, bit for bit.
2. Deck D: the run in parts is the whole run, in its rows, its peak and
   every value.
3. Deck E: the first `resume` ends the sweep and stops the transient
   after 5 rows, the second ends the transient, and both analyses are
   those of the whole run. Deck F: the transient in parts has the
   temperatures of the whole run, and the card behind it its value.
4. A pipe server that is sent a deck with a `.dc` and a `.tran` card,
   `stop after`, `run`, `resume` answers every `endreply` and lives.
5. A deck with one analysis card prints and writes what it did, byte
   for byte: its standard output, its standard error, its status and
   its rawfile, in a batch run, on the standard input of `ngspice -p`
   and in a pipe server; with a stop, `step`, `resume`, a `resume`
   with no run in progress and an analysis command while the run is
   stopped.
6. A `resume` with no run in progress is `run`, in a deck with one
   card and in a deck with several, byte for byte as before.
7. An analysis command that is stopped goes on at a `resume` and
   begins no card of the deck.
8. The three tests of the tree that held the old order hold the new
   one, and the two of them that were written for a fault of KLU still
   fail when that fault is put back. Met in part: they fail where the
   devices are bound back on no way out of the sweep, and pass where
   they are not bound back at the stop alone, which is the fault as it
   was. "Not Changed" 8 says why nothing reaches that any more.
9. Each of 1 to 4 is held by a test that fails on the staged build of
   `af695e2f1`.
10. A card that the `resume` begins behind the stopped one gets what
    a card of a run gets where it begins, and each of the five calls
    that set something up for it (`sweep_setup()`, the refusal of a
    schedule of the temperature in a circuit with a numerical device,
    `sched_setup()`, `EVTsetup()`, `OSDIanalysisStart()`) is held by
    a test that fails without it.

## Resolution

**The run of a task is a sequence, and a stop holds it** (`CKTdoJob()`).

- The loop over the jobs is left where a job returns `E_PAUSE`. The
  jobs behind it are not begun in the stopped part.
- Where the run goes on (`reset` 0), the job that the stop holds is the
  one that the circuit names, `ckt->CKTcurJob`: the loop is left at
  the stop, so no later job has written the name. The jobs that come
  in front of it in the order of the loop are passed over: they have
  ended. The held job is called as before, with `restart` 0. Every job
  behind it is begun, with all that a job of a run gets and `restart`
  1.
- Where the circuit names no job of the task, every job is called
  with `restart` 0, as before.

No analysis function is changed, and none has to tell any more whether
a run of its own was stopped: it is called to go on only if it was.
And while a run is stopped the circuit names the stopped job, for the
two places of deck F as well: they are not changed, and are asked for
the right job now.

Why a job of a run that has ENDED is never taken for a stopped one
(read; run: the rows of the table on `resume` with no run in
progress): the name is looked at only where `reset` is 0, and that is
the `resume` of a run in progress. `com_resume()` calls `com_run()`
where the circuit has no run in progress (`ci_inprogress`), which is
so behind a run or an analysis command that reached its end or was
aborted, and `CKTdoJob()` with `reset` set clears the name before
anything else. An analysis command makes a task of its own with its
one job; where it is stopped, that task is the one that goes on and
the circuit names its job, so the cards of the deck, which are jobs
of another task, are not looked at.

**What each job is given** (read), for a deck of three cards A, B and
C in the order of the loop, B stopped. The calls themselves are not
changed, only for which job each is made:

| | `run`, before | `run`, now | `resume`, before | `resume`, now |
| --- | --- | --- | --- | --- |
| A | begun: all calls of a job that begins | the same | called again, `restart` 0: `OSDIresume()`, `accuracy_put_on(.., 0)`, the analysis; `tran_temp_take_off()` behind a transient | nothing |
| B | begun, stopped | the same | goes on: `OSDIresume()`, `accuracy_put_on(.., 0)`, the analysis with `restart` 0; `tran_temp_take_off()` behind a transient that ends | the same |
| C | begun in the stopped part: all calls | nothing | called again, as A | begun: all calls of a job that begins, and `OSDIresume()` in front of them |

"All calls of a job that begins" are `sweep_setup()` for a dc sweep,
the refusal of a schedule of the temperature in a circuit with a
numerical device and `sched_setup()` for a transient with such a
schedule, `EVTsetup()`, `OSDIanalysisStart()`, `accuracy_put_on(..,
1)`, the analysis with `restart` 1 and `tran_temp_take_off()` behind a
transient.

`OSDIresume()` is asked for every job of a run that goes on, also for
one that begins behind the stop. It tells a Verilog-A module what
`alter` has given its instances while the run was stopped, and it
refuses (`operation not supported`) where an instance then joins two
nodes otherwise than the circuit was set up for. A job that begins
behind the stop has the setup of the stopped part, as it had when it
ran in that part, so it is refused as the stopped one is. Without the
call it began in a circuit that its setup does not fit (run: an
operating point behind a refused ac analysis went through `gmin` and
source stepping and ended with `Timestep too small`; test
`resume-cards-off-setup.cmd`).

**Before / now**, run on the staged build of `af695e2f1` and on the
build with the change (sha256 `c505d28f...`). `status` is the exit
status; "differ 0" says that the largest difference between the run in
parts and the same deck run whole is 0.

| deck | before | now |
| --- | --- | --- |
| A, `.dc` in front of the stopped `.tran` | status 139 | status 0; the transient has 220 rows, differ 0; the sweep is not done again: plots `dc1 tran1` of the whole run, `dc2 tran2` of the run in parts |
| B, `.ac` stopped, `.tran` behind | at the stop the transient has run, 220 rows; `resume`: 301 rows, then status 139 | at the stop the plot of the ac analysis alone, 250 rows; `resume`: 301 rows, differ 0, then the transient, 220 rows, differ 0; status 0 |
| C, event-driven, `.op` in front of the stopped `.tran` | status 139 | status 0; 233 rows, differ 0; the 10 values of the event node of the whole run |
| C with `.ac` stopped and `.tran` behind | status 139 | status 0; 301 and 233 rows, differ 0 |
| D, diode stage, `.op` in front of the stopped `.tran` | 225 rows, peak 1.5791 V, differ 0.735692 V; plot in use `op3` | 220 rows, peak 1.27533 V, differ 0; plot in use that of the transient |
| F, `.tran` with a schedule of the temperature stopped at 127 degrees, `.tf` behind | the `.tf` card at the stop: 0.3333333 for 0.5; behind the `resume` the transient reads 27 degrees, 100 off | the `.tf` card behind the `resume`: 0.5; the transient differs by 0 |
| E, `.dc` and `.tran`, `stop after 5` | `run` stops both; `resume`: the sweep ends, the transient is aborted, `sim_status` 1 | `run` stops the sweep after 5 rows; first `resume`: the sweep ends with 21 rows, the transient is begun and stopped after 5; second `resume`: 220 rows; differ 0 for both |
| `.ac` and `.tran` with `.meas tran` lines (issue `0134`, C), stopped in the transient | the lines of the full run; the ac analysis done again, plot in use `ac3` | the lines of the full run; plot in use that of the transient |
| `.ac` stopped, `.tran` behind, `.meas ac` and `.meas tran` lines | at the stop the block of the transient, which had run (`vmax = 9.95756e-01`); `state`: transient, 220 points; `resume`: status 139 | at the stop the block of the ac analysis for its 250 rows; `state`: ac, 250 points; behind the `resume` the block of the transient, once |
| `.tran` stopped, `.noise` behind, `.meas tran` line | at the stop the noise analysis has run (`noise1 noise2`) and no line is printed; `resume`: the transient ends and the noise analysis is done again (`noise3 noise4`) | at the stop `vmax = 9.72970e-01`, of the 65 rows; `resume`: the transient ends, then the noise analysis, once |
| `.tran` stopped, `.stb` behind, `.meas tran` line | the loop-gain analysis at the stop and again at the `resume` (`stb2`, `stb3`) | at the `resume`, once (`stb2`); the line of the full run, evaluated on the plot of the transient |
| at such a stop: `sim_status`, the line of `endreply`, the run in progress | 0, `status=fail errors=1`, in progress | the same |
| `step 2`, `step 2`, `step 3`, `resume`; `.dc` (3 rows) and `.tran` | the first `step` stops the sweep after 2 rows and does the transient; the second: status 139 | first `step`: the sweep has 2 rows; second: the sweep ends and the transient is stopped on its first row; third: the transient starts over ("Not Changed" 4) and has 3 rows; `resume`: 220 rows, `status=ok errors=0` |
| a second `run` while the run is stopped, then `resume` | the second `run` begins anew and is stopped; `resume`: status 139 | the same `run`; `resume`: 220 rows in its plot, the first plot keeps its 65 |
| `op`, then `resume`, then an `ac` line, then `resume`, while stopped; one card, and `.dc` and `.tran` | the analysis command ends the stopped run, `resume` is `run` (`Note: run starting`) | the same, byte for byte |
| `resume` with no run in progress: before any run, behind a run that ended, behind a command that ended; one card, and `.dc`, `.ac` and `.tran` | `run` | the same, byte for byte |
| a `tran` line that is stopped, in a deck with `.dc` and `.tran` cards, `resume` | goes on with the command's transient to its end; no card is begun | the same, byte for byte |
| `reset` while stopped, `resume`; `remcirc` while stopped, `resume` | `run`; `there aren't any circuits loaded` | the same, byte for byte |
| `alter r1 = 3k` while `.ac` is stopped, `.op` behind | the rest of the sweep has the new value; the operating point was done in the stopped part with the old one (0.5 V) and is done again | the rest of the sweep has the new value; the operating point is begun by the `resume`: 0.25 V |
| `.noise` stopped, `.sens` behind; `.ac` stopped, `.sens` behind; two `.sp` cards, the first stopped; with Sparse and with KLU | status 139 behind the `resume`, and 134 for the first deck with Sparse (an assertion of `spSolveTransposed()`) | status 0; the rows of the whole sweeps |
| one `.noise` card, stopped and resumed (issue `0113`) | the 5 rows of the whole run; the total noise is another: `onoise_total` 2.432646e-05 for 2.347130e-05 | the same, byte for byte: "Not Changed" 5 |
| a Verilog-A module whose `$stop` suspends the transient twice, a `.tf` card behind (`evact_hs.osdi` and the circuit of `tests/osdi/stop-tran.cmd`) | the `.tf` card in each of the three parts (`tf1 tf2 tf3`), and each start of it gives the modules the variables of the setup: the two counts of events at the end are 1 and 1, where the transient alone has 2 and 2 | the `.tf` card once, behind the `resume` that reaches the end; 2 and 2 |
| the same deck as a batch run with `-r` | the rawfile has the stopped transient and the transfer function | the stopped transient alone: "Not Changed" 2 |
| one card: `stop`, `step 5`, `resume`, `resume` with no run, `op`, `resume`; batch, `ngspice -p`, pipe server; a whole run of A, B and C without a stop; their rawfiles | | byte for byte what the staged build prints and writes |
| valgrind, invalid reads / writes / frees, A, B, C | 8 / 2 / 0, 1 / 0 / 0, 0 / 1 / 0, each status 139 | 0 / 0 / 0, each status 0 |

**Tests**, each with a reference written by hand: those of the first
three entries before the change, that of the Verilog-A test before
the call of `OSDIresume()` was put where it is, that of F behind the
change and before its first run:

- `tests/regression/exitstatus/resume-cards-dc.cir` (A),
  `resume-cards-ac.cir` (B), `resume-cards-op.cir` (D),
  `resume-cards-two.cir` (E). On the staged build the first two end
  on signal 11, the third has `rows=225 peak=1.5791` and
  `differ=0.735692`, the fourth `sim_status: 1` and the transient
  that was aborted.
- `tests/xspice/digital/resume-cards-event.cir` (C), where the driver
  loads the code models. On the staged build every line behind the
  stop is missing.
- `tests/regression/pipeserver/serve-resume-cards.srv`: a server with
  a `.dc` and a `.tran` card. On the staged build the status is 139
  and the lines from the `resume` on are missing. It also holds the
  `resume` with no run in progress.
- `tests/regression/temper/tran-temp-stop-card.cir` (F), with Sparse
  and with KLU. On the staged build the plot in use at the stop is
  that of the `.tf` card, and the temperatures of the run in parts
  are `off by 100`.
- `tests/osdi/resume-cards-off-setup.cmd`: an instance of a Verilog-A
  module that `alter` takes off its setup while an `.ac` card is
  stopped, an `.op` card behind it. The `resume` is refused once and
  no operating point is tried; with KLU and with Sparse. On the staged
  build the card behind has run in the stopped part.

**What a card gets where the `resume` begins it** is held call by
call. With the five calls of the table above left out together for a
job behind the held one, every test above passed (run, in the review
of this change). Three more tests, each with a reference or with
numbers written by hand, and each failing on a build that leaves its
one call out for such a job (run: a switch read from the environment,
in a build that was put back):

- `tests/xspice/digital/resume-cards-event-two.cir`: `EVTsetup()`. The
  circuit of deck C with two `.tran` cards, stopped in the one that is
  done first. The card that the `resume` begins has event data of its
  own: the 6 points of its event node and its three events, as in the
  whole run. Without the call it goes on in the event data of the card
  in front of it: 14 points. On the staged build the card behind has
  run at the stop, and the `resume` ends ngspice.
- `tests/osdi/resume-cards-setup.cmd`, with KLU and with Sparse, three
  decks. `OSDIanalysisStart()`: two `.tran` cards of a module that
  counts crossings in variables which it never puts back (`crossor`
  of `cross_hs.osdi`); the card that the `resume` begins ends with 3
  and 1, without the call with 9 and 3, the counts of the card in
  front of it and its own. `sweep_setup()` and `sched_setup()`: an
  `.ac` card that is stopped, and behind it `.dc temp 27 127 100` or
  a `.tran` card with `param=temp param_vec=[1m 127]`, across the 350
  K at which `tie_hot` of `tieres_cur.osdi` switches a wire; the card
  that begins has the values of both temperatures, and without its
  call the module ends it (`does not join a and b at 127 degrees C,
  and did in the setup, at 27`, `sim_status` 1). On the staged build
  the stopped run has left two plots.
- `tests/regression/exitstatus/resume-cards-refused-cider.cir`, of a
  build with CIDER: the refusal of a schedule of the temperature in a
  circuit with a numerical device. An `.ac` card that is stopped and
  such a `.tran` card behind it: the `resume` ends the ac analysis and
  refuses the transient with the one error that names the device,
  `sim_status` 1, no plot. Without the refusal the transient runs. On
  the staged build the card behind is refused at the stop, which is
  then no stop: `sim_status` 1 there, and the `resume` is `run`.

That such a card is called with `restart` 1 is held by
`resume-cards-two.cir`, and the question to `OSDIresume()` in front of
it by `resume-cards-off-setup.cmd` (run, in the review). Not held by
a test: the line `Note: accuracy=...` that `accuracy_put_on(.., 1)`
prints where a transient with a preset of the accuracy begins behind
a stopped card (read; no test of the tree has such a preset and a
`resume`).

**Three tests of the tree held the old order** and were changed by
hand:

- `tests/regression/misc/meas-resume-cards.cir` (issue `0134`): the
  line of the reference that named the plot in use behind the
  `resume`, `ac3`, names `tran2`, and the comment of the deck says
  why.
- `tests/regression/pipe/klu-complex-pause.cmd` and
  `klu-complex-pause-sp.cmd` (issue `0113`). They reached a fault of
  KLU, devices that an ac, noise or S-parameter analysis leaves bound
  to the complex values, through the card behind the stopped
  analysis, which ran in the stopped part. Now they ask that the
  stopped run has left the plot of the stopped analysis alone, resume
  it, and look at the card behind it there. With the block that binds
  the devices back on every way out of the sweep taken out of
  `ACan()`, of `NOISEan()` and of `SPan()` in turn (a switch in a
  build that was put back), each test fails with KLU: `sim_status is
  1 behind resume, expected 0`, in the ac arm behind six `singular
  matrix` warnings of the operating point behind it. With the block
  taken out only where the analysis returns from a stop, which is the
  fault that the tests were written for, they pass: see "Not Changed"
  8.

The directories `exitstatus` (79), `infotimes` (25), `pipeserver`
(24), `pipe` (109 and the known failure of
`resource-keyword-case.cmd`), `misc` (67), `opserver` (10), `temper`
(17), `runlog` (23), `features` (33) and `stb` (59) of
`tests/regression`, `tests/xspice/digital` (13), `tests/osdi` (147)
and `tests/lint` (2) pass, with no test or reference changed but the
three above.

By reading, for the shared library: the change has no variable that
outlives a call of `CKTdoJob()`.

## Not Changed

1. **A stopped run answers as it did**: `sim_status` 0, the line of
   `endreply` `status=fail errors=1`, the run in progress. What a
   program sees at the stop is not the same where cards stand behind
   the stopped one: their plots are not there yet, the plot in use is
   that of the stopped analysis, and the `.measure` block is that of
   the stopped analysis for the rows it has, where it was that of the
   last card. Run.
2. **Nothing resumes a batch run.** A batch run whose transient a
   Verilog-A module suspends with `$stop` ends there, as before; the
   cards behind the transient are not run now, where they ran in the
   stopped part. Run, with `-r`: the rawfile has the plot of the
   transient alone, where it had that of the `.tf` card as well.
3. **An analysis command given while a run is stopped ends that
   run**: the `resume` behind it finds no run in progress and is
   `run`, all cards from their start in new plots. So for a second
   `run`. Run; byte for byte as before.
4. **A transient that is stopped on its first row starts over** when
   it goes on, in a new plot, and its first plot keeps that one row:
   `DCtran()` begins where the time is 0. A `step` whose count ends
   on the first row of the next card leaves such a plot. The count of
   a `step` runs on from one analysis to the next. Run, with one card
   as well: the same before and now.
5. **The total noise of a noise analysis that is stopped and resumed**
   is not that of the whole run (issue `0113`, open). Run: the same
   numbers before and now.
6. **`option temp` while an ac analysis is stopped** reaches neither
   that analysis nor the cards that the `resume` begins behind it:
   they run with the devices as the stopped part set them up. A new
   `run` takes it (run: a resistor with `tc1`, an `.op` card behind
   the `.ac` card: 1.0 V behind the `resume`, 2.0 V behind `run`).
   Before, the card behind had run in the stopped part and was done
   again at the `resume`, with 1.0 V as well. A transient that is
   stopped steps to the new temperature where it goes on, as before
   (`doc/claude/specs/tran-temperature.md`), and a `.tf` card behind
   it then runs at that temperature (run: 0.3333333 at 127 degrees;
   before, 0.5 in the stopped part and 0.3333333 once more at the
   `resume`).
7. **A run whose rows go into a file** (`run <file>`) and that is
   stopped and resumed: the `resume` opens the file to append, so no
   count of points can be written back into a header. The analysis
   that goes on keeps `No. Points: 0`, with one card as before (the
   file is the same, byte for byte), and now the analyses that the
   `resume` begins behind it keep it as well. Before, they were
   written in the stopped part with their count, in front of the rows
   that the `resume` then added to the stopped analysis. Run;
   `src/frontend`, not touched.
8. **Where an ac, noise or S-parameter analysis returns from a stop it
   binds the devices back to the real values**, as it did. In the new
   order nothing was found that reads them before the analysis goes
   on and binds them again: an analysis command while the run is
   stopped sets the circuit up anew, and the cards behind begin when
   the stopped analysis has ended, which binds them back as well.
   Run, with those lines taken out at the stop alone, KLU: an `op`
   and a `sens` line while the run is stopped, and the resumed decks
   of the two tests, are as with them. Run a second time, with the
   lines taken out at the stop of all three analyses: both tests
   pass, and 27 sequences behind a stopped ac, noise or S-parameter
   sweep with KLU (each analysis command, `alter`, `altermod`, `step`,
   `show`, `option temp`, `reset`, a second `run`, with `resume` or
   an `op` line behind them and `print all` at the end) print the
   same, line for line, with them and without. So the two tests do
   not fail on the fault that they were written for, lines missing
   at the stop alone; they fail where the lines are missing on every
   way out. The lines stay: they cost nothing and no later change
   has to know that they were missing.
9. **The heading of the `.measure` block** is that of the first
   `.measure` line of the deck, whatever analysis the lines that are
   printed belong to (`Measurements for AC Analysis` over a `.meas
   tran` line). Run; `src/frontend/measure.c`, not touched.
10. **The option `interp` is read where a plot begins.** `unset
    interp` while a transient is stopped did not reach the plot of
    the transient and does not; with an `.op` card in front of the
    `.tran` card the old order began a new plot at the `resume` and
    read it there, and the run went on without the option. Now the
    transient goes on as it began. The tests
    `tests/regression/pipe/interp-stop-kept.cmd` (its second part) and
    `interp-stop-after.cmd` (its fourth) pass on both builds, with
    other rows (run: 50 rows behind the `resume` before, the 101 of
    the whole run now). Their header comments, and those of the decks
    `tests/regression/pipe/interp-stop-op.cir` and
    `interp-stop-op-longstep.cir`, described the old order and were
    brought up to date with this issue: comment lines only, no
    command and no reference.
11. **A stop by time stays met** (`stop when time > 10n`): the
    `resume` behind it is stopped again one row later. Issue `0134`,
    "Not Changed" 3.
12. **`setcirc` to another circuit while a run is stopped**, and the
    plot of a stopped run destroyed (issues `0133`, `0127`): not
    looked at with more than one card. Their tests pass.
13. **Two analyses in parts are not the whole one bit for bit**, with
    one card as well and on the build before as on this one. "Differ
    0" above is what was measured: a transient, an ac analysis with
    Sparse, a `.dc` sweep of a linear circuit, a `.tf` card.
    - A `.dc` sweep that is itself stopped in a nonlinear circuit. The
      diode stage of deck D with `.dc v1 0 2 0.1` alone, `stop after
      10`, `run`, `resume`: 21 rows, and the largest difference from
      the whole sweep is 0.000432889 V, in the second row behind the
      stop (4.755773e-01 for 4.760102e-01 at 1.1 V); five rows on
      the two agree in the seven digits that are printed. That is
      inside the tolerances of the iteration. The same number with
      the sweep between an `.ac` and a `.tran` card, where the
      transient and a `.tf` card behind it differ by 0. Run, on both
      builds and on upstream 45.2 (4.328888e-04). Read: `DCtrCurv()`
      sets `firstTime` at every call, so the row behind a stop is
      taken for the first row of a sweep, and the row behind that
      one starts from other values than it does in the whole sweep.
    - An ac analysis that is stopped with KLU: a stage with a bipolar
      and a MOS transistor and a diode, `.ac dec 10 1e6 1e9`, `stop
      after 20`: 31 rows, largest difference 9.15321e-16. Run, on
      both builds; upstream 45.2 has 0 there. Read: where the sweep
      goes on, the first solution makes its factors anew
      (`NIACSHOULDREORDER` in `ACan()`), and the whole sweep keeps
      those of its first frequency.
    The decks of this issue that hold "differ 0" for a sweep
    (`resume-cards-two.cir`) have a linear circuit.
14. **A `$stop` of a Verilog-A module that is not in the statement of
    an event is not a stop of the run**, before and now: the analysis
    fails ("The operating point could not be simulated
    successfully", "Timestep too small"), `sim_status` is 1, no run
    is in progress, and a `resume` behind it is `run`. So the new
    order does not hold a run at a card that cannot go on. Run, with
    a resistor module that calls `$stop` while its voltage is above a
    limit (compiled with OpenVAF-Reloaded, commit `2e31f521`; not in
    the tree): `.op` with `.tran` behind, `.tran` with `.tf` behind,
    `.dc` with `.tf` behind, each with `run` and two `resume`: the
    output and the standard error are the same on both builds, line
    for line.
15. **`$finish` in the statement of an event ends the transient, and
    the cards behind it run**, in a batch run as well, before and
    now. Run, with `-r`: the rawfile has the transient and the `.tf`
    card behind it, and is the same on both builds but for the date.
    A module that is to end an analysis and let the deck go on calls
    `$finish`; one that calls `$stop` holds the run (2 above).
