# Issue: A Message That a Verilog-A Module Issues in Its Set-Up Prints Twice for Each Analysis

## Status

Resolved on 2026-12-22 on branch `ver_55`, on top of commit
`2d1a91010`: the loader in `src/osdi` (`osdisetup.c`, `osdicallbacks.c`,
`osdidefs.h`) and nothing outside it. `src/osdi/osdi.h` is as it was.
Tests: the seven `tests/osdi/setup-once-*.cmd`, with the modules
`setupmsg.va` and `setupkeep.va` and their libraries
`setupmsg_compact.osdi` and `setupkeep_hs.osdi`.

What is built and what is not:

- **Built.** Where a circuit is set up, the loader keeps back what a
  module says in the first of the two calls of its set-up code and
  prints what it says in the second. A message of the set-up of a
  module is printed once for an analysis, where it was printed twice.
  A module that keeps variables from one point to the next (hidden
  state) is called a third time where an analysis starts, and again
  where a DC sweep starts, to put its variables back: what it says
  there is kept back as well, and such a module has one line for an
  operating point where it had three. A set-up of a module that ends
  with an error has all that the module said in it printed, ahead of
  the error, as before.
- **Not built.** What a module said in a set-up of its own that was in
  order is not printed in that analysis where the set-up of the circuit
  is then given up for another module or device, or where the
  temperature update of a device ahead of the module fails. The build
  before printed it. "Changed with it" in the Resolution has the two
  cases with their numbers.

Found by the main session of this work and measured by it on the build
of `2d1a91010` and on the build before it, with a module that has four
`$strobe` in its analog block, three of them with arguments that are
known at the set-up. The loader has made the two calls since its first
version (`acfaf023b`, 2022), which the upstream tags `ngspice-39` to
`ngspice-41` have; upstream ngspice was not run.

## Summary

The compiler (OpenVAF-Reloaded) puts a display task whose arguments do
not depend on the solution into the code that sets the instance up,
`setup_instance`, and not into `eval`: a text without arguments, one
with a parameter, one with `%m`, one with `$temperature`, the tasks of
an `analog initial` block. What the value of a model parameter calls,
an analog function with a task in it, it puts into `setup_model`. The
warning of a parameter check of a compact model is such a task.

ngspice calls that code twice where an analysis begins, and both calls
printed. `setupmsg.va` of `tests/osdi` has a module with twelve
messages in the set-up of its instance (`SA`, `SK`, `SP`, `SM`, `ST`,
`SD`, `SW`, `SG`, `SI`, `SN`, `SE`, `SX`: `$strobe`, `$display`,
`$write`, `$debug`, `$info`, `$warning`, `$error` and a text that
cannot be formatted), one in the set-up of its model (`MF`) and one in
every evaluation (`SV`, with the voltage across the module).
`setup-once.cir` has three instances of two models. On the staged build
of `2d1a91010` (sha256 `b87ae626...`), lines of each message of the
set-up of one instance, and of `SV`:

    analysis                                   set-up   SV
    op                                              2    1
    tran 1n 3n, 59 rows                             2   59
    ac, noise, pz, tf                               2    1
    a deck with an .op and a .tran card, one run    2   60
    dc temp 20 40 10, 3 rows                        6    3
    option temp = 50, op                            2    1
    tran with a schedule of the temperature         4   62
    (one update), 62 rows

The deck with the two cards has one instance and is run in batch mode;
the noise analysis has an ac value on its source. The line of the
evaluation is right: one for each accepted point (issue 0136). The
lines of the set-up are one too many in each row of the table: the
operating point has 38 lines twice, 12 of each of the three instances
and one of each of the two models.

A module that keeps a variable from one timepoint to the next, compiled
with `-s`, has that code called a third time where an analysis starts,
and again where a DC sweep starts and where the inner one of two sweeps
starts over. `setupkeep.va` has such a module, with one message in the
set-up of its model (`MF`), five in the set-up of its instance (`HF`,
`HK`, `HP`, `HT`, `HN`) and one in every evaluation (`HV`), and
`setup-once-keep.cir` has one instance of it. On the same build, lines
of each message of the set-up, and of `HV`:

    analysis                                   set-up   HV
    op                                              3    1
    tran 1n 3n, 66 rows                             3   66
    dc v1 0 1 0.5                                   4    3
    dc v1 0 1 0.5 temp 20 30 10                     8    6
    run of the deck, an .op and a .tran card        4   67
    dc temp 20 40 10                                8    3

## Impact

Every message that a module issues from its set-up came twice for each
analysis: each `$warning` of a parameter that a compact model has
clipped, each `$info` of what a model has selected, twice for every
instance of the circuit. A log had twice the lines that the module
has, and a reader could take the second for a second cause. No result
of a simulation was wrong.

## Root Cause

`CKTsetup()` calls `OSDIsetup()` (`src/osdi/osdisetup.c`) for each
module, which calls `setup_model` for each model and `setup_instance`
for each instance: it needs what the instance says of its pairs of
nodes to make the nodes and the matrix. Every caller of `CKTsetup()`
calls `CKTtemp()` behind it (`cktdojob.c`, twice, `cktsens.c`,
`spiceif.c`), which comes to `OSDItemp()` and `setup_again()` in the
same file: OSDI has one entry for the set-up and for a temperature
update, so the same two functions are called again, and what they
leave in the model and the instance is what the analysis works with.

A module hands a text to `osdi_log()` (`src/osdi/osdicallbacks.c`) with
the handle of the call. A text that comes through the handle of an
evaluation is held by its instance until the point is accepted (issue
0136). The handle of a set-up has no instance to hold anything, and
`osdi_log()` printed its text at once: in the first call and in the
second.

A module with hidden state is called once more. `OSDIanalysisStart()`,
which `CKTdoJob()` calls for each job that begins, and
`OSDIsweepStart()`, which `DCtrCurv()` calls where a sweep starts and
where the inner one of two starts over, call
`osdi_reset_hidden_state()`, which is `setup_again()` with
`INIT_HIDDEN_STATE`: the same two functions a third time, to put the
variables of the instances back to their first values. That call
printed as well, with the parameters and the temperature of the update
ahead of it.

## Acceptance Criteria

- Where a circuit is set up, each message that a module issues from
  `setup_model` or `setup_instance` is printed once, for the two calls
  of that set-up: for an analysis command, for the run of a deck, for
  the set-up that a sweep or a schedule of the temperature makes once
  more, for each frequency of an ac sensitivity analysis. That holds
  for every level that goes through `osdi_log()`: `$strobe`,
  `$display`, `$write`, `$debug`, `$info`, `$warning`, `$error`, and a
  text that could not be formatted.
- The same for a module with hidden state: the call that puts its
  variables back where an analysis starts, where a DC sweep starts and
  where the inner one of two sweeps starts over prints nothing.
- The line that is printed is that of the second call, the temperature
  update.
- Nothing but text is kept back. What the first call hands back, the
  flags of `$fatal` and `$finish` and the list of errors, is acted on
  as before, and so is what it leaves in the model and the instance.
  The exit status of a batch run and `$sim_status` are what they were.
- A set-up that a call of the module ends with an error has what the
  module said in it printed once: what the call that ended it said and
  what the calls of the models and the instances of that module ahead
  of it said, in the order in which it came, each text with the prefix
  and on the stream of its level, ahead of the lines with which the
  loader names the error ("Parameter r is out of bounds!", "Error in
  instance (or model for instance) n1", "Error in model mb"). That is
  what the build of `2d1a91010` printed there, line for line.
- The line of an evaluation is printed as before: once for each
  accepted point.
- A call that tells the module something new prints as before: each
  point of a sweep of the temperature and the temperature that the
  sweep puts back, an update of a schedule of the temperature,
  `altermod` behind a transient, the call that tells a run which goes
  on what `alter` has given an instance. The calls that look ahead are
  quiet as before.
- The sensitivity analysis that comes to `OSDIsetup()` for another
  matrix, with an instance that is set up, prints what the model says
  there as before.
- Each text is freed once. A text that could not be formatted is the
  format string of the module and is never freed.
- The same with KLU and with Sparse, with one thread and with three,
  in a second analysis of a session and behind `reset`. The loader has
  no new state that outlives the function that makes the calls.
- The tests of `tests/osdi` pass.

## Resolution

**What a module says in a set-up is kept back in a list of that
set-up.** `OsdiNgspiceHandle` (`osdidefs.h`) has `keeps`, which names a
list (`OsdiSaidList`) of texts, each with its level and the name of the
model or the instance that said it (`OsdiSaid`), and is NULL in a
handle that keeps nothing back. `OSDIsetup()` has the list as a
variable and hands it to `setup_module()`, which is the set-up as it
was and puts the list into the handle of each `setup_model` and
`setup_instance` call. `osdi_log()` (`osdicallbacks.c`) puts a text
that comes through such a handle into the list, whatever its level,
and prints nothing. The list is that of one call of `OSDIsetup()`, on
the one thread that sets a circuit up, and nothing of it outlives that
call. The handles of an evaluation and of a temperature update keep
nothing back: for them `osdi_log()` has one more test and does what it
did.

**How the set-up ends decides.** `osdi_setup_said()`
(`osdicallbacks.c`) takes a list and either hands each text to
`osdi_log()` with the level and the name it came with, which prints it
as a text of that level is printed and frees it, or frees it; a text
with `LOG_FMT_ERR` is not freed in either case. `OSDIsetup()` calls it
where `setup_module()` returns: it drops the list where the set-up is
in order, since the temperature update behind it says all of it again,
and prints it where the set-up is given up. `handle_init_info()`
(`osdisetup.c`), which reads the flags and the errors of a call, is
handed the handle and prints the list itself where the call has
`$fatal`, `$finish` or an error in its list, before it says anything of
the error; `OSDIsetup()` finds the list empty then. So a set-up that a
call of the module ends prints what the calls of that set-up said,
those that were in order too, in the order in which it was said, and
one that is in order prints nothing there and everything in the
temperature update behind it.

**A module with hidden state.** `setup_again()` has a list of its own
where it is called with `INIT_HIDDEN_STATE`, which
`osdi_reset_hidden_state()` alone does, and its two handles keep back
what the module says. That call comes behind a temperature update with
the same parameters and the same temperature, which has printed it:
the update of the set-up, the one of a point of a sweep of the
temperature, or the one that tells a run which goes on what `alter`
has given an instance. What a call that is in order kept back is
dropped behind it, and a call that ends with an error has it printed
by `handle_init_info()`.

**The sensitivity analysis.** It comes to `OSDIsetup()` for each
parameter, with the lists cut down to one instance that is set up
(`is_setup`), for another matrix: `instance_new_matrix()` and no
`setup_instance`, but `setup_model` is called. `model_is_setup()` sees
that the first instance of the model is set up, and the handle of that
call has no list: what the model says there is printed as it comes,
as before.

**Measured**, the first table of the Summary on the changed build
(sha256 `403eb92d...`), lines of each message of the set-up of one
instance, before and after; the lines of `SV` are the same in each
row:

    analysis                                   before  after
    op                                              2      1
    tran 1n 3n, 59 rows                             2      1
    ac, noise, pz, tf                               2      1
    a deck with an .op and a .tran card, one run    2      1
    dc temp 20 40 10                                6      5
    option temp = 50, op                            2      1
    tran with a schedule of the temperature         4      3
    tran that 'stop after 5' stops                  2      1
    alter n1 m = 2, in the stopped run              0      0
    resume                                          1      1
    altermod behind a transient                     1      1
    sens v(a)                                      19     18
    sens v(a) ac dec 1 1k 10k, 2 frequencies       35     32

The sweep of the temperature: where it begins (27 degrees C, once
where it was twice), at each of its three points, and for the 27
degrees that it puts back. The schedule: where the transient begins,
at its update, and for the temperature that the transient puts back.
The ac sensitivity analysis sets the circuit up once more for each
frequency, so it has three such pairs of calls. In each of these runs
every line that is not a line of the module is the same in both
builds.

The second table, the module with hidden state; the lines of `HV` are
the same in each row:

    analysis                                   before  after
    op                                              3      1
    tran 1n 3n, 66 rows                             3      1
    dc v1 0 1 0.5                                   4      1
    dc v1 0 1 0.5 temp 20 30 10                     8      4
    run of the deck, an .op and a .tran card        4      1
    dc temp 20 40 10                                8      5
    dc v1 0 1 0.5 r1 100 200 100                    6      2

The 4 are where the analysis begins, the two points of the sweep of
the temperature and the 27 degrees put back; the 5 as for the module
without hidden state. The three lines that went from `dc temp 20 40
10` all stand ahead of its first point: the first call of the set-up,
the call that puts the variables back where the analysis starts, and
the one where the sweep starts, which comes behind the temperature
update of the first point and said the 20 degrees a second time. The
last row has two lines: `DCtrCurv()` makes a temperature update of
the circuit where a sweep of a resistor begins, which prints as it
did.

A circuit that is set up once more for a job (`setup_once_more()` of
`cktdojob.c`, for a sweep or a schedule of the temperature that
switches a pair of nodes of a module) has the two calls a second time,
and each of the two set-ups now prints once. Measured with `col_temp`
of `coltemp.va` and two `$strobe` in it (a probe, not in the tree),
one instance, lines of each message before and after:

    dc temp 27 127 50, crosses the 350 K of the module    8      6
    dc temp 27 47 10, does not                            6      5
    tran 1n 4n with a schedule that crosses               6      4
    tran 1n 4n with a schedule that does not              5      4

The 6 are the set-up of the job, the one once more, the three points
and the 27 degrees put back. The last row has one line more than the
module without pairs of the table above, see "Not Changed".

A set-up that the module ends prints what the build of `2d1a91010`
printed, line for line. `setup-once.cir` with `altermod ma bad = 1` and
an `op`: the line of each model, the twelve lines each of n3 and n2,
which are set up ahead of n1, the fourteen of n1 and "Error in instance
(or model for instance) n1"; the same with `altermod mb bad = 1`, where
n3 ends the set-up behind the line of its model, and with `altermod ma
r = -5`, where "Parameter r is out of bounds!" and "Error in model ma"
stand behind the lines of mb, n3 and n2 and "OSDI ma: MF twice of -5".
A batch run of a deck whose instance ends its set-up with `$fatal` has
the line of its model ahead of the lines of the instance and the exit
status 1 on both builds, and the deck with the two cards 0.

**Changed with it**, beside the lines that are one too many:

- **The lines stand behind the line of the solver.** They were printed
  by the set-up and by the temperature update, ahead of and behind
  "Using SPARSE 1.3 as Direct Linear Solver"; the ones that are left
  are behind it.
- **A module with hidden state says nothing where its variables are
  put back.** So it says its messages once for a run of a deck with
  several analysis cards, as a module without hidden state does, and
  not once more for each card (4 lines for an `.op` and a `.tran` card
  on the build of `2d1a91010`, 1 now), and nothing where the inner one
  of two sweeps starts over. None of those lines had anything in it
  that the temperature update ahead of it had not said.
- **What a module said in a set-up that was in order is not printed
  where the set-up of the circuit is then given up for another
  reason.** The list is that of one module, and it is dropped where
  the set-up of that module returns in order; the temperature update
  that would say it again does not come. Two cases, measured. A second
  module behind it ends its set-up with an error: an instance of
  `setupkeep` beside an instance of `setupmsg` with `bad = 1`, the
  library of `setupkeep` loaded first, printed the six lines of
  `setupkeep` ahead of the lines of the failing instance on the build
  of `2d1a91010`, and prints the lines of the failing module alone now.
  The temperature update of a device ahead of the module fails: an
  instance of `setupmsg` beside a MOS1 transistor whose model has
  `nsub=1e9` ("Nsub < Ni") printed its 13 lines on that build and
  prints none now. In both the analysis is refused with its own error,
  `$sim_status` is 1 on both builds, and the next analysis that is set
  up prints the messages. A cure would have to hold the texts of a
  circuit from one device's set-up to the temperature update of the
  circuit, in state that outlives a call.
- **A set-up that the loader gives up for a reason of its own**, a
  node or a matrix element that cannot be made, has what the module
  said in it printed behind the loader's own line and not ahead of it.
  Read, not run ("Not Tested").

**Tests**, `tests/osdi`, each failing on the staged build of
`2d1a91010` and passing on the changed build; `setup-once.cir` has the
instances n1, n2 and n3 of the models ma and mb:

- `setup-once-op.cmd`: an `op`. `setup-once-op.once` has the 38 lines
  of the set-up and the three of the evaluation, each a whole line
  that has to be there once. Before: "FAILED: 2 lines printed match,
  not one: ^OSDI ma: MF twice of 1000$" and the 37 others.
- `setup-once-tran.cmd`: `tran 1n 3n`, counted in what the run has
  printed: each message of the set-up once for each instance and
  model, `SV` once for each of the 59 rows, and no other line of the
  module. Before: "SA of n1 has printed 2 lines in a transient with 59
  rows, expected 1".
- `setup-once-again.cmd`: an `op`, a `tran` behind it and an `op`
  behind `reset`, with KLU and with Sparse, with `num_threads` at 1
  and at 3 and `osdi_threads_from` at 1: twelve analyses, each message
  once in each. Before: "1 threads, klu, first analysis: SA of n1 has
  printed 2 lines for 1 rows, expected 1". The process has three
  threads behind the analyses with `num_threads` at 3.
- `setup-once-error.cmd`: `setup-once-bad.cir`, one instance, and five
  `op`: `$strobe` and `$fatal` in the set-up of the instance (`bad=1`),
  `$warning` and `$finish` there (`bad=2`), `$strobe` and `$fatal` in
  the set-up of the model (`mbad=1`), neither, and r out of its bounds.
  The four that end leave no plot and `$sim_status` at 1, print each
  message of that set-up once, the line of the model whose call was in
  order among them, in the order in which the module said them, and
  the loader's lines behind them; the one that runs prints each
  message once. Before: "3 neither: SA of n1 has printed 2 lines,
  expected 1": the four parts that end with an error pass on that
  build, which prints every call as it comes. They are what holds the
  print at an error, see the builds with a switch below.
- `setup-once-temp.cmd`: the sweep, the second temperature, the
  schedule and the stopped run of the table above: 5, 1, 3, 1, 0 and 1
  lines of each message, and `setup-once-temp.once` the line of `ST`
  for each temperature that the run has once. Before: "part 0: SA of
  n1 has printed 6 lines, expected 5".
- `setup-once-sens.cmd`: `sens v(a)`: 20 lines of `MF` of ma, 39 of
  mb, 18 of each message of the set-up of each instance, one of `SV`
  for each instance, and the sensitivity to v1 at 5/6. Before: "SA of
  n1 has printed 19 lines in a sensitivity analysis, expected 18". The
  numbers are those of the calls that the analysis makes for the four
  parameters of each instance that it moves; four of the lines of ma
  and eight of those of mb are from the set-up for another matrix.
- `setup-once-keep.cmd`: the module with hidden state, the first five
  rows of the second table: 1, 1, 1, 4 and 1 lines of each message,
  `HV` once for each row. `setup-once-keep.expect` has a line of `HV`
  with the variable at 2, which shows the hidden state, and
  `setup-once-keep.once` the line of `HT` for each of the two
  temperatures of the sweep. Before: "part 0: HF of n1 has printed 3
  lines, expected 1".

Builds of this change with a switch, which were made on the way and
are not in the tree, each run with the seven tests:

    the switch                                   fails
    what the call of a model that is in order    setup-once-error.cmd: "0 fatal: MF
    said is dropped where that call returns      of mb has printed 0 lines,
                                                 expected 1"
    the list is printed last to first            setup-once-error.cmd: "0: SA stands
                                                 on line 112 of the run and the
                                                 message that the module said
                                                 ahead of it on line 113"
    the handle of the model keeps back also      setup-once-sens.cmd: "MF of ma has
    where the sensitivity analysis comes for     printed 16 lines in a sensitivity
    another matrix                               analysis, expected 20"
    the call that puts the variables of a        setup-once-keep.cmd: "part 0: HF of
    module back prints                           n1 has printed 2 lines, expected 1"

The other six tests pass in each, and all seven with the switch left
alone. The form of this change that was reviewed first dropped what a
call in order had said and printed where the variables are put back:
`setup-once-error.cmd` and `setup-once-keep.cmd` fail on it with the
first and the last of these lines. A build of that form which dropped
what the first call says in every case failed `setup-once-error.cmd`
as it was then with "0 fatal: SA of n1 has printed 0 lines, expected
1" and passed the four other tests of then; that build was not made
again.

`tests/osdi` has 171 tests in a build with XSPICE, the 164 of before
and these seven, and all pass; `log-messages.cmd`, `fatal-setup.cmd`,
the `display-accept-*.cmd` and the `filetask-*.cmd` are unchanged and
no committed library was compiled again. `tests/lint` passes.

The two libraries were built with OpenVAF-Reloaded at `8741acdc`, with
the command lines that `tests/osdi/README` has for them, each twice in
two directories with the same bytes.

Under valgrind (`--leak-check=full --show-leak-kinds=all`) a run of
both modules has no invalid read, write or free, and no block at its
end, lost or reachable, with a frame of one of the two libraries in
its stack, which a text has, as the module allocates it: an `op`,
four set-ups that end with an error behind calls that were in order,
a transient, a sensitivity analysis, a sweep of the temperature,
`reset` and `remcirc`, and, of the module with hidden state, an `op`,
a transient, a sweep inside a sweep of the temperature, a run of two
cards and `remcirc`. Its loss is 7 bytes in 2 blocks of 2 and 5
bytes, which a run of the module without hidden state has on the
build of `2d1a91010` as well and which are ngspice's own.

## Not Changed

- **A module with pairs of nodes that it can join is told the
  temperature of the circuit again ahead of a transient with a
  schedule that switches nothing** (`OSDItempAhead()`: the calls that
  look ahead have left it at the last temperature of the schedule).
  That call prints as it did: 4 lines of each message for such a
  transient, where a module without pairs has 3.
- **A temperature update of the circuit that tells a module nothing
  new** prints as it did: the loader cannot tell it from one that
  does. `DCtrCurv()` makes one where a sweep of a resistor begins, see
  the last row of the second table.
- **A sensitivity analysis** tells a module again for every parameter
  that it moves, several times, and each of those calls prints as
  before, as does the `setup_model` call of `OSDIsetup()` for another
  matrix: 18 lines of each message of an instance for `sens v(a)` of
  `setup-once.cir`.
- **A deck with several analysis cards** is set up once for its run,
  and a module without hidden state says its messages once for the
  run, not once for each card, as before. A module with hidden state
  now does the same, see "Changed with it".
- **The file tasks.** `osdi_fopen()`, `osdi_fclose()` and
  `osdi_fwrite()` are as they were. Through the handle of a set-up,
  which has no instance to hold anything, they open, close and write
  when they are called, in every call; a text for the standard output
  alone goes through `osdi_log()` and is kept back as any other. No
  compiler puts a file task into a set-up ("Not Tested").

## Not Tested

- **A file task in a set-up.** With the compiler of record (`8741acdc`)
  no module can be made that calls `osdi_fopen()`, `osdi_fclose()` or
  `osdi_fwrite()` from `setup_model` or `setup_instance`: `$fopen`,
  `$fclose` and `$fstrobe` are refused in an analog function that the
  value of a parameter calls ("'$fopen' is not allowed in constants")
  and in an `analog initial` block ("'$fopen' is not allowed in analog
  initial block"), and with fixed arguments in the analog block they
  are handed over in every evaluation (1 line for an `op`, 59 for 59
  rows). So nothing was changed there, and what the three do with a
  handle that keeps back is read, not run.
- **A set-up that the loader gives up for a reason of its own.** The
  returns of `setup_module()` that are no error of the module are
  those of a node, a branch or a matrix element that cannot be made
  and of memory that is not there, and no deck brings one about. That
  `OSDIsetup()` prints the list there is read, not run.
- **A call that puts the variables of a module back and ends with an
  error.** The set-up ahead of it has made the same call and would
  have ended there. That the list is printed in that case is read,
  not run.
- **A message that a module says only where its variables get their
  first values.** The loader hands `INIT_HIDDEN_STATE` to
  `setup_instance` in the first call of a set-up and in the call that
  puts the variables back, and not in a temperature update, and both
  of those are kept back now. With the compiler of record every
  message is said with the flag and without it: the function that the
  first value of a variable calls (`HF` of `setupkeep.va`), and, in a
  probe that is not in the tree, the tasks of an `analog initial`
  block that gives two kept variables a value and prints them, were
  printed by all three calls on the build of `2d1a91010` and are
  printed once now. A compiler that had a task run only with the flag
  would have its text printed in no call of a set-up that is in
  order; no test can hold that with this compiler.
- **What an ac sensitivity analysis prints** is measured above and
  held by no test; `setup-once-sens.cmd` holds the DC one.
- **A circuit that is set up once more for a job** is measured above
  and held by no test: the modules of the tests have no pair of nodes
  that the temperature switches, and the probe had no message in the
  set-up of its model.
- **The two cases of "Changed with it" in which a message is not
  printed** are measured and held by no test: nothing is to be held
  there but a loss.
- **The shared library.** `tests/shared` is not entered in this build
  tree. The change has no static state and none in the instance: a
  list lives from the call of `OSDIsetup()`, or of the function that
  puts the variables back, to its return.
- **Windows and Cygwin.** No text is freed there, as before, so what
  is kept back and dropped stays allocated like every other text. Not
  built here.
- **That valgrind would report a text that is kept back and not
  freed** was not shown by a build that leaks one; `README` of
  `tests/osdi` has that for a text of an evaluation.
