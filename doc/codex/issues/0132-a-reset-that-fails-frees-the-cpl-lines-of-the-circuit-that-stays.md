# Issue: A `reset` That Fails Frees the `cpl` Lines of the Circuit That Stays

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`fba1949a9`: `CPLDelete()` in `src/spicelib/devices/cpl/cpldelete.c`,
with the new `mem_held()` of `cplhash.c`, declared in `cplhash.h`.

It is point 2 of "Not Changed" in issue 0131
(`0131-reset-of-a-circuit-with-cpl-lines-leaves-a-pointer-to-freed-memory.md`),
where it was measured and left.

| | defect | state |
| --- | --- | --- |
| 1 | A `reset` that fails on a deck with `cpl` lines (letter `p`) frees the blocks of the lines of the circuit that stays. ngspice answers `Error: reset failed, the circuit is as it was before the reset.`, and the next analysis ends it, status 134 | fixed |
| 2 | The same for a second deck with `cpl` lines that is sent and removed without a run while the first is set up | fixed |
| 3 | The same for a second deck with `cpl` lines that cannot be built while the first is set up: one that is sent to a pipe server, which gives back every deck that it could not build, and a stored deck that `loaddeck` could not build, in every mode | fixed |
| 4 | A run that is stopped, a `reset` that fails, `resume`: the run goes on in the freed blocks, status 139 | fixed |
| 5 | Two circuits with `cpl` lines that were both set up: an unsetup or a delete of the one frees the blocks of the other | not changed: issue 0131, "Not Changed", 1; see "Not Changed", 1 |
| 6 | A deck whose `cpl` model lacks `r`, `l`, `g`, `c` or `length`: the analysis is refused, and the next one ends ngspice, status 139 | not changed, see "Not Changed", 2 |
| 7 | A line without a conductor, `p1 0 0 pline`, is taken: its setup ends ngspice in a process that has set up no line before, and goes through behind one | not changed, see "Not Changed", 3 |

Upstream ngspice 45.2 has 2: `source a`, `tran`, `source b`,
`remcirc`, `tran` on the standard input of `/usr/bin/ngspice -n -p`
ends with `double free or corruption (!prev)`, status 134, 3 runs of 3
(run). It cannot have 1: its `reset` removes the old circuit before it
builds the new one (read for issue 0131, not again here), and the
promise that a
`reset` that fails leaves the circuit is this branch's own
(`tests/regression/opserver/reset-keeps-circuit.cir`,
`doc/claude/specs/pipe-server.md`); so it cannot have 4 either. It
does not have 3 where it was run: `source a`, `tran`, `source` of a
deck with the lines and a transistor without a bin, `setcirc 1`,
`tran` has 615 rows both times and status 0 (1 run); it has no pipe
server and no `loaddeck`. 5, 6 and 7 were not run there.

Nothing was sent upstream.

## Summary

The deck of `tests/regression/opserver/reset-keeps-circuit.cir`, a
transistor with four model bins in a subcircuit, with the two coupled
lines of issue 0131 beside it:

```
.option scale=1u
.param pl=0.5 pw=1
.subckt dut d g s b
.param l=1 w=1
mn d g s b card l={l} w={w}
.model card.4 nmos level=54 version=4.5 lmin=1e-6 lmax=2.02e-5 wmin=3e-6 wmax=1.01e-3
.model card.3 nmos level=54 version=4.5 lmin=1e-6 lmax=2.02e-5 wmin=4.2e-7 wmax=3e-6
.model card.2 nmos level=54 version=4.5 lmin=1.5e-7 lmax=1e-6 wmin=3e-6 wmax=1.01e-3
.model card.1 nmos level=54 version=4.5 lmin=1.5e-7 lmax=1e-6 wmin=4.2e-7 wmax=3e-6
.ends dut
vd d 0 0.9
vg g 0 0.9
x1 d g 0 0 dut l={pl} w={pw}
i1 0 in pulse(0 20m 1n 0.1n 0.1n 3n 10n)
r1 in 0 50
ra a 0 50
rb b 0 50
p1 in a 0 out b 0 pline
.model pline cpl r=1 0 1 l=1e-9 0.2e-9 1e-9 g=0 0 0 c=1e-12 -0.2e-12 1e-12 length=0.3
r2 out 0 200
```

and the commands

```
tran 0.1n 5n
alterparam pl=30
reset
tran 0.1n 5n
```

No bin covers a length of 30, so the `reset` fails. On the build of
`fba1949a9` (run), the first `tran` line has 615 rows and a peak of
0.804166 V at `out`, and the `reset` prints, with the line `Circuit:`
of the new circuit in between,

```
Reset re-loads circuit * p3 deck binned: cpl, and a transistor whose bin goes away
CPL GC memory allocated 532 times, freed 372 times
CPL GC size of hash table to be freed: 160 entries.
CPL GC number of addresses freed: 160 entries.
```

on the standard output. On the standard error, from the `reset` and
from the second `tran` line:

```
could not find a valid modelname
Error: reset failed, the circuit is as it was before the reset.
double free or corruption (!prev)
```

and the status is 134. The three lines `CPL GC ...` are those of the
160 blocks of the circuit that stays: they are printed where its table
is freed, in the `reset`.

With the fix the `reset` prints no such line, and the second `tran`
line has the rows of the first: 615 rows, a peak of 0.804166 V at
`out`, the instants and the voltages at the four ends the same bit for
bit; the status is 0.

The second sequence, with "a" the deck of issue 0131 (the lines without
the transistor) and "b" the same with 100 Ohm for `r2`:

```
source a
tran 0.1n 5n
source b
remcirc
tran 0.1n 5n
```

The `remcirc` removes b, which was never run, and the second `tran`
line is for a: status 134 before, the rows of the first run now.

The third, in a pipe server, with "c" the deck b and, beside its lines,
a transistor of a length that no model bin covers:

```
circbyline ...        the lines of a
tran 0.1n 5n
circbyline ...        the lines of c
tran 0.1n 5n
```

The server cannot build c. It gives back what it has built of it,
answers `status=fail` and has a as its circuit again, and the second
`tran` line is for a: status 134 before, the rows of the first run
now. `loaddeck` of a stored deck that cannot be built (the deck of the
first sequence, saved by `savedeck`, with `pl=30` written into the
file) in the place of c: the same, in a pipe server and on the
standard input of `ngspice -p`.

## Impact

For whoever sends `alterparam` and `reset` to a circuit with `cpl`
lines in a process that goes on, where the new value can stop the build
of the circuit (a size that no model bin covers, an expression that
does not evaluate): a program that keeps one ngspice running
(`ngspice --pipe-server`), a deck with a loop over sizes, an
interactive session. And for whoever loads a second deck with `cpl`
lines and removes it again without a run. And for a program that
keeps one ngspice running and sends it a deck with `cpl` lines that
cannot be built, or whoever loads such a stored deck with `loaddeck`,
while a circuit with `cpl` lines is set up: the deck is refused, and
the circuit that was loaded before it is the current one again (for a
server `tests/regression/pipeserver/serve-fatal.srv` and
`serve-fatal-binmodel.srv` hold that; for `loaddeck` it was run here).

The answer of the `reset` says that the circuit is as it was, and it
is not: the 160 blocks of its lines are freed. The next analysis takes
the lines apart before it sets them up again (`CKTunsetup()` in
`CKTdoJob()`) and frees 30 of those blocks one by one, a second time.

- **The process ends**, status 134, in the analysis behind the
  `reset`, or behind the `remcirc`: in each of the 14 plain runs of the
  two sequences that were made on the build of `fba1949a9` (on the
  standard input of `ngspice -p`, with Sparse and with `.options klu`;
  in a pipe server; in a batch run of a deck with a `.control`
  section), with `double free or corruption (!prev)`. One of the 14
  went through the driver of the batch test, which shows `Aborted` and
  not the number. And in each of the 4 plain runs of the third
  sequence: the deck that cannot be built sent to a pipe server by
  `circbyline`, twice (once through the driver of the test; the other
  run ended with `free(): invalid pointer`), and `loaddeck` of the
  stored deck that cannot be built, in a pipe server and on the
  standard input of `ngspice -p`.
- **A run that is stopped goes on in the freed blocks.** `stop after
  250`, the `tran` line (stopped), `alterparam pl=30`, `reset` (fails),
  `resume`: a segmentation fault in the `resume`, status 139, in each
  of the 3 plain runs made (2 on the standard input of `ngspice -p`,
  one of them with `stop when time > 2n`; 1 in a pipe server). valgrind
  on that sequence: 237 `Invalid read` and 79 `Invalid write`, in
  `CPLload()` and what it calls (`copy_cp()`, `right_consts()`), of
  blocks that `mem_delete` called by `CPLDelete` has freed, and no
  `Invalid free`: there the run reads and writes what is no longer
  its own to its end. With the fix: the 614 rows and the peak that
  the run has where nothing comes between the stop and the `resume`,
  and no report.
- Read, not measured: the blocks that are freed twice have 8 and 16
  bytes. Where another part of the program has been handed one of them
  between the `reset` and the analysis, the analysis frees it under
  its new owner. The message, and whether the process ends there, are
  the business of the C library (glibc 2.43 here).

The rows that a run printed before the process ended were right.

## Root Cause

The lines keep what they allocate in one table per process
(`memory_table`, `cplhash.c`): every block is entered when it is made
and `mem_delete()` frees all that are left, and the table.
`CPLsetup()` begins with `mem_init()`, which makes a new table. So the
table is that of the circuit that was set up last (issue 0131 has the
whole of it).

`CPLDelete()`, which the simulator calls for each instance of a circuit
that is destroyed, did not look at its instance:

```c
int
CPLDelete(GENinstance *gen_inst)
{
    NG_IGNORE(gen_inst);

    mem_delete();
    return OK;
}
```

An instance that no setup has seen has no block. Its delete freed the
table all the same, and the table was that of another circuit.

`reset` of this branch builds the new circuit beside the one that is
loaded (`inp_reset()`, `src/frontend/inp.c`). When the build fails,
`inp_dodeck_failed()` gives back what was built: `if_cktfree()`,
`CKTdestroy()`, `CPLDelete()` for the line of the new circuit,
`mem_delete()`. The circuit that stays is set up, by the analysis
before, and is left with pointers to 160 freed blocks. The next
analysis begins with `CKTunsetup()`, and `CPLunsetup()` frees the
vectors of each instance one by one (`VECTOR_FREE`, `MATRIX_FREE`,
`CPLTFREE`).

`remcirc` of a deck that was never run does the same through
`com_remcirc()`, `if_cktfree()`. A deck that cannot be built is given
back by the same `inp_dodeck_failed()` wherever its load is under the
guard of `inp_spsource()`: for `reset` and for `loaddeck` in every
mode (`load_guard_wanted`), and in a pipe server for every deck, sent
by `source` or by `circbyline` (`guarded = load_guard_wanted ||
ft_pipeserver`). A run that is stopped has no unsetup
in front of it when it goes on: `resume` loads the lines from the freed
blocks (`CPLload()`).

Proven by a run of the sequence of the summary under valgrind 3.26
(`-q --error-limit=no --num-callers=16`) on a copy of the build of
`fba1949a9` that was linked with its symbols: 16 `Invalid read`, 8
`Invalid write`, 24 `Invalid free`, all in `CPLunsetup()` called by
`CKTunsetup()` called by `CKTdoJob()`, all of blocks with this
history (the first report):

```
Invalid free() / delete / delete[] / realloc()
   at free
   by CPLunsetup
   by CKTunsetup
   by CKTdoJob
   by if_run
   by dosim
 Address ... is 0 bytes inside a block of size 16 free'd
   at free
   by my_key_free
   by nghash_empty
   by nghash_free
   by mem_delete
   by CPLDelete
   by CKTdestroy
   by if_cktfree
   by inp_dodeck_failed
   by inp_dodeck
   by inp_spsource
   by inp_reset
   by com_rset
 Block was alloc'd at
   at calloc
   by tmalloc
   by CPLsetup
   by CKTsetup
   by CKTdoJob
   by if_run
   by dosim
```

The block was made by the setup of the first `tran` line, for the
circuit that stays; it was freed by the delete of the line of the
circuit that `reset` began; and it is freed again by the unsetup of the
second `tran` line. For the second sequence the same three, with
`com_remcirc` in the place of `inp_dodeck_failed` ... `com_rset` (run).
For the third, a deck sent to a pipe server by `circbyline`
(`serve-deck-cpl-fails.srv` on that copy), the same counts and the
same three, with `create_circbyline` in the place of `inp_reset`,
`com_rset`, and with `com_loaddeck` there for the stored deck (both
run).

A report is counted once per place in the code: the 30 frees of an
unsetup of this instance stand at 24 places.

## Acceptance Criteria

1. `tran`, `alterparam` to a size without a bin, `reset`, `tran` on a
   circuit with `cpl` lines: the `reset` answers that it failed, the
   second `tran` line has the rows of the first, bit for bit, and the
   process lives; in a batch run, on the standard input of
   `ngspice -p` and in a pipe server (status 0, the line of `endreply`
   behind every command), with Sparse and with `.options klu`. A second
   `reset` that fails the same way, and a `reset` that goes through
   behind it, the same.
2. The same for a second deck with `cpl` lines that is sent and
   removed without a run, and for one that cannot be built: sent to a
   pipe server, or loaded by `loaddeck`.
3. A run that is stopped goes on behind a `reset` that fails, with the
   rows that it has without the `reset`.
4. No report of valgrind for any of these sequences.
5. One circuit, no `reset` that fails, no second deck: the standard
   output, the standard error, the status and every rawfile are, byte
   for byte, those of the build before, the lines `CPL GC ...` with
   their numbers and their count included; no reference of a test is
   changed.
6. No block is left that was freed before on a path of one circuit,
   that of a line without a conductor included.
7. No new static or global.
8. The memory handling of the device is as it was: one table, one
   pool and one tree per process. Two circuits that were both set up
   are not cured here.

## Resolution

```c
int
CPLDelete(GENinstance *gen_inst)
{
    CPLinstance *here = (CPLinstance *) gen_inst;

    if (here->CPLposNodes || here->CPLibr1Given || mem_held() == 0)
        mem_delete();
    return OK;
}
```

**What tells whether an instance has blocks in the table** are two
fields that were there: `CPLposNodes` for a line with conductors, and
`CPLibr1Given` for a line without one.

- The memory of an instance is zero when it is made (`tmalloc()` in
  `CKTcrtElt()`, `src/spicelib/devices/cktcrte.c`).
- `CPLsetup()` sets `CPLposNodes` first of all that it does for an
  instance (`here->CPLposNodes = TMALLOC(int, noL)`), and enters the
  block in the table. For a line with conductors it is not NULL from
  there on.
- A line without a conductor (`p1 0 0 pline`, `noL` 0) has no such
  block: `tmalloc()` returns NULL for 0 bytes, for this vector and for
  every vector and matrix behind it. Its first blocks are the two
  structures that `ReadCpL()` makes, which is the last that the setup
  does for an instance. In front of that call `CPLsetup()` sets
  `CPLibr1Given` to 1, for every line; for a line without a conductor
  nothing returns in between, the loops over its conductors are
  empty.
- `CPLunsetup()` frees `CPLposNodes` and puts it back to NULL
  (`CPLTFREE(here->CPLposNodes)`; `tfree()` writes 0), and puts
  `CPLibr1Given` back to 0.
- Nothing else writes them: `cplbindCSC.c` and `cplload.c` read
  `CPLposNodes`, and `CPLibr1Given` is read and written in
  `cplsetup.c` alone; no parameter of the instance sets it. The
  sensitivity analysis copies the memory of an instance and puts back
  what a parameter and a load have changed (`keep()`,
  `keep_put_back()` in `cktsens.c`), with no setup and no unsetup in
  between (read).

So the two cannot say "has blocks" for an instance that no setup has
seen, and cannot say "has none" for one that a setup has seen and no
unsetup has taken apart. Behind a delete that has freed the table, the
other instances of that circuit still have them; their deletes
find no table, as before. The pointer is compared with NULL and never
followed.
(A build with libgc, where `tfree()` is empty, keeps the pointer behind
an unsetup: there the delete calls `mem_delete()` as before the change.
Read; not built.)

**Why the second field.** The form of the cure that was reviewed first
looked at `CPLposNodes` and at the table alone (`if (here->CPLposNodes
|| mem_held() == 0)`), on the ground that a line without a conductor
ends ngspice in its setup (`A mode frequency is not positive.
Abort!`, status 1). It does that only in a process that has set up no
line before, and only where a fatal error ends the process:

- Behind a deck with lines that was set up and removed, the setup of a
  line without a conductor goes through. `eval_frequency()` takes the
  least mode frequency from `D[0]`, a static that `diag()` writes for
  each conductor, so not at all for such a line, and that the line
  before has left positive. Run: the deck a, `op`, `remcirc`, the deck
  with `p1 0 0 pline`, `op`, `remcirc` in a pipe server; the second
  `op` is answered `status=ok` (a `tran 0.1n 5n` in its place has 71
  rows).
- `snload` sets a circuit up outside an analysis, where a pipe server
  gives the command up and lives (`ERROR: fatal error in ngspice, the
  command is given up`). Run: `snload` of the deck with
  `p1 0 0 pline` in a new server, `remcirc`.
- In the shared library `controlled_exit()` is `shared_exit()`, which
  does not end the process, and `ngSpice_Reset` removes the circuit
  behind it (read; no tree is configured for the shared library).

In each the line has two blocks in the table and no `CPLposNodes`. In
the two that were run, the `remcirc` printed

```
CPL GC memory allocated 36 times, freed 2 times
CPL GC size of hash table to be freed: 2 entries.
CPL GC number of addresses freed: 2 entries.
```

on the build before, and nothing on that form (binary `7e0221f6...`),
which kept the table and its blocks to the end of the process: under
valgrind 55,414 bytes in 6 blocks more were still reachable there, in
both sequences. Part 3 of `serve-cpl-setup-fails.srv` failed on that
form by these three lines. With the second field both sequences print
what the build before prints, the standard output and the standard
error byte for byte, and leave what it leaves.

**A table that holds no block** (`mem_held()`, the number of entries
of the table, 0 where there is none) is freed as before, whatever the
instance. It is the table of a setup that ended before it came to its
first instance: `CPLsetup()` returns at the first model without `r`,
`l`, `g`, `c` or `length`, behind `mem_init()`. Such a table is
nobody's, and freeing it frees no block. Without this half the cure
would have changed what a run of one circuit prints: a deck whose model
has no `r`, the line `tran` (refused), `quit` printed

```
CPL GC memory allocated 0 times, freed 0 times
CPL GC size of hash table to be freed: 0 entries.
CPL GC number of addresses freed: 0 entries.
```

before, and with `if (here->CPLposNodes)` alone it printed nothing and
left the table (run: the first form that was built was that one, and
`serve-cpl-setup-fails.srv` failed on it by these three lines).

So the delete of an instance does what it did, except in one case: the
instance has no block and the table holds blocks. Then the blocks are
of other instances, and stay. On a path of one circuit that case is an
instance that the setup did not come to, because it ended with an
error in front of it. The blocks of the table are then those of the
instances that the setup did come to; they are deleted in the same
`CKTdestroy()`, and the first of them frees the table there, so the
three lines are printed once, as before (read).

No new static or global: `mem_held()` reads `memory_table`. Nothing is
kept from one call to the next. `ngSpice_Reset` of the shared library
removes every circuit (`com_remcirc()`); a table that holds blocks
holds those of an instance that was set up and not taken apart, whose
delete frees it, so behind the last circuit there is no table and the
statics are as at the start of the process, as before (read; no tree
is configured for the shared library). That holds for a line without
a conductor whose setup the library has given up, too: the abort is in
`eval_frequency()`, which `ReadCpL()` comes to behind its first two
blocks, and `CPLibr1Given` is 1 by then, so the delete of that line
frees the table as it did before the change (read for the library; in
the executable `snload` in a pipe server comes to the same place, and
the `remcirc` behind it prints the three lines with 2, run).

Line ends: `cpldelete.c`, `cplhash.c` and `cplhash.h` have CRLF on
every line, the new lines too.

### Tests

| test | what it holds | on the build of `fba1949a9` (the staged binary, through the driver) |
| --- | --- | --- |
| `tests/regression/pipeserver/serve-reset-cpl-fails.srv` (driver `check_server.sh`) | criterion 1 in a pipe server: the deck of the summary by `circbyline`, `tran 0.1n 5n`; `alterparam pl=30`, `reset`, the line; `reset` again, the line; `alterparam pl=5`, `reset`, the line. Behind each line: the line of `endreply`, `$sim_status`, the rows, the peak, how far the instants and the voltage at the far end are off the first run (0), and the length of the channel that the circuit has (5E-07 behind a reset that failed, 5E-06 behind the one that went through) | fails: `FAILED status: expected 0, got 134`, and the standard output has `CPL GC ... 160 entries` in front of `BADRESET1 status=fail errors=1` and ends there (`double free or corruption (!prev)`) |
| `tests/regression/pipeserver/serve-remcirc-cpl-unrun.srv` | criterion 2: the deck a, `tran 0.1n 5n`; the deck b is sent and removed, the line; the same once more; then a is removed, b is sent and run alone (0.669575 V for 0.804166 V) | fails: `got 134`, and the standard output has `CPL GC ... 160 entries` in front of `REMOVED1 status=ok errors=0` and ends there |
| `tests/regression/pipeserver/serve-deck-cpl-fails.srv` | criterion 2, the deck that cannot be built: the deck a, `tran 0.1n 5n`; the deck b with a transistor of a length that no model bin covers is sent by `circbyline` (`status=fail`), the line; the same once more. The rows, the peak (0.804166 V, where b has 0.669575 V) and how far the run is off the first (0) | fails: `FAILED status: expected 0, got 134`, and the standard output has `CPL GC ... 160 entries` in front of `BADDECK1 status=fail errors=1` and ends there (`double free or corruption (!prev)`) |
| `tests/regression/opserver/reset-keeps-cpl.cir` (driver `check.sh`) | criterion 1 in a batch run: the four parts of `serve-reset-cpl-fails.srv`, the plots held against the first at the four ends | fails: the two lines `CPL GC ... 160 entries` stand in front of `BadLength status=fail errors=1`, and every line behind it is missing (`double free or corruption (!prev)`, `Aborted`). The driver does not look at the status |
| `tests/regression/pipeserver/serve-reset-cpl-fails-stopped.srv` | criterion 3: `stop after 250`; the line `tran` (stopped behind 250 rows) and `resume`; the line again (stopped), `alterparam pl=30`, `reset`, `resume`. The line of `endreply` behind each, `$sim_status`, the rows (614 behind each `resume`), the peak, and how far the second run is off the first (0) | fails: `FAILED status: expected 0, got 139` (`Segmentation fault` in the `resume`), and the standard output has `CPL GC ... 160 entries` in front of `BADRESET status=fail errors=1` and ends there |
| `tests/regression/pipeserver/serve-cpl-setup-fails.srv` | a control, a table that goes with its circuit as it always did (criterion 6). For the half of the cure on a table without a block: a deck whose model has no `r`, the line `tran` (refused, `$sim_status` 1), `remcirc` (the three lines `CPL GC ...` with 0), then the deck a and its line. For the second field, part 3: the deck a is removed, the deck with `p1 0 0 pline` is sent and set up by an `op` (`status=ok`), and removed (the three lines with 2) | passes, as on the new build. It failed on the first form that was built by the three lines with 0, and on the form that was reviewed first by the three lines with 2, see above |

Each reference was written by hand, from the lines that the build
before prints on the paths where it is right (the line `tran` twice on
one circuit: `allocated 532 times, freed 402 times`, `130 entries`; a
`reset` that goes through; the deck b alone; a run that is stopped and
goes on with no `reset` in between; a line without a conductor that is
set up and removed), and none was written again to fit a build: the
new build agreed with each at its first run. Four were written before
the source was changed. That of `serve-reset-cpl-fails-stopped.srv`
was written behind it, when the stopped run had been measured by hand;
it was shown to fail on the staged binary all the same. That of
`serve-deck-cpl-fails.srv` was written later still, from the same
lines, when the review had named the deck that cannot be built; it
fails on the staged binary and passed on the new build at its first
run. Part 3 of `serve-cpl-setup-fails.srv` was added to that test,
and its lines to the reference, before the second field was in the
condition; they are those that the staged binary prints. The test
passed on the staged binary and failed on the build of the form that
was reviewed first.

**What makes the tests fail, and the C library.** For the first four
of the table two things, and only the second depends on the C library:

- the lines `CPL GC ...` in the wrong place. The fault prints the 160
  blocks of the circuit that stays where the `reset` fails (or the
  second deck is removed, or cannot be built), and the references have
  no such line there
  and `130 entries` where the next run takes the lines apart. That is
  so whatever the C library does with a block that is freed twice;
- the end of the process, status 134, and the lines that are missing
  behind it: where the C library looks for a block that is freed
  twice. glibc does. Under valgrind, which only reports it, the build
  before runs each test to its last line, with 16, 8 and 24 reports,
  and its output differs from the reference by the lines `CPL GC ...`
  alone (run, the output put through the filter of the driver by
  hand); that of the new build under valgrind is the reference.

The fifth fails by the same lines `CPL GC ...`, and by a segmentation
fault in the `resume`, where the run goes on in blocks that were freed.
What stands in such a block by then is the business of the C library
as well (the fault was not traced): under valgrind, which leaves a
freed block as it was, the build before runs the test to its last line
(237 and 79 reports) and differs by the place of those lines alone
(run).

### valgrind, before and after

valgrind 3.26, `-q --error-limit=no --num-callers=16`, on copies of the
two builds that were linked with their symbols: "before" the build of
`fba1949a9`, "after" the build of this change as it is now, with both
fields in the condition (every row was run again on it). A report is
counted once per place in the code.

| run | `Invalid read`, `write`, `free` before | after |
| --- | --- | --- |
| the sequence of the summary, on the standard input of `ngspice -p` | 16, 8, 24 | 0, 0, 0 |
| the same with `.options klu` | 16, 8, 24 | 0, 0, 0 |
| `source a`, `tran`, `source b`, `remcirc`, `tran` | 16, 8, 24 | 0, 0, 0 |
| `reset-keeps-cpl.cir` | 16, 8, 24 | 0, 0, 0 |
| `serve-reset-cpl-fails.srv` | 16, 8, 24 | 0, 0, 0 |
| `serve-remcirc-cpl-unrun.srv` | 16, 8, 24 | 0, 0, 0 |
| `serve-deck-cpl-fails.srv` | 16, 8, 24 | 0, 0, 0 |
| `source a`, `tran`, `loaddeck` of the stored deck that cannot be built, `tran`, in a pipe server | 16, 8, 24 | 0, 0, 0 |
| `serve-reset-cpl-fails-stopped.srv` | 237, 79, 0 | 0, 0, 0 |
| `serve-cpl-setup-fails.srv` | 0, 0, 0 | 0, 0, 0 |
| the four tests of issue 0131: `reset-cpl.cir`, `reset-cpl-loop.cir`, `serve-reset-cpl.srv`, `serve-reset-cpl-loop.srv` | 0, 0, 0 each | 0, 0, 0 each |

What is lost at the end of a run of one circuit, `--leak-check=full`,
the commands on the standard input of `ngspice -p`, and of a pipe
server for the last two:

| path | definitely lost, indirectly lost, before | after |
| --- | --- | --- |
| `source a`, `tran`, `quit` | 161 bytes in 16 blocks, 0 | the same |
| `source a`, `tran`, `reset`, `tran`, `quit` | 346 bytes in 33 blocks, 0 | the same |
| `source a`, `tran`, `remcirc`, `source b`, `tran`, `quit` | 346 bytes in 33 blocks, 0 | the same |
| a deck whose model has no `r`: `source`, `tran` (refused), `quit` | 137 bytes in 15 blocks, 0 | the same |
| the deck a, `op`, `remcirc`, the deck with `p1 0 0 pline`, `op`, `remcirc`, `quit` | 271 bytes in 25 blocks, 0 | the same |
| `snload` of the deck with `p1 0 0 pline` (given up), `remcirc`, `quit` | 134 bytes in 10 blocks, 179 bytes in 9 blocks | the same |

"Possibly lost" is 0 in all twelve runs. "Still reachable" has as many
blocks after as before in each, and the bytes differ by the path of
the executable alone, which the program keeps: a copy at a path of the
same length has the same bytes (run for the first path and for the
last two: 684,915 bytes in 5,599 blocks, 319,810 in 4,704 and 310,597
in 4,332, before and after). On the form that was reviewed first the
last two paths had 55,414 bytes in 6 blocks more, the table that it
left and what the table held.

### One circuit

The staged build of `fba1949a9` against the new one: the standard
output without the lines `Run:` and the lines of times and of memory,
the standard error, the status, and every rawfile without its date.
The deck a,

- with one `.tran` card, and with three, in batch into a rawfile;
- with two `tran` lines, an `op` and a `tran 0.05n 30n`, four
  rawfiles;
- with a `tran` line and five rounds of `reset` and the line, six
  rawfiles;

each with Sparse and with KLU (`.options klu`, or `option klu` for the
`tran` lines): 8 runs. The status (0 in all), the standard output, the
standard error and the 24 rawfiles are the same in all 8.

Nine more sequences on the standard input of `ngspice -p`, the standard
output without the number in the prompt, the standard error and the
status: a deck that is loaded and never run; a second deck that is
loaded behind a run of the first, and `quit`; two decks loaded, the
second removed, the first run; the deck without `r` with `quit`, with
`reset`, and with `remcirc` and the deck a behind it; `alter` between
two runs; the deck without `r` sent and run behind a run of a, and
removed; all the same on both builds. The ninth is the second sequence
of the summary with b sent again and run: 134 before, 0 now.

Five sequences with a deck whose line has no conductor
(`p1 0 0 pline`), in a pipe server, the standard output and the
standard error byte for byte: `tran 0.1n 5n` in a new server (status
1 on both builds, see "Not Changed", 3); `snload` of the deck, which
is given up, and `remcirc`, with the deck in a file and with the deck
written by `echo`; and behind the deck a that was set up and removed,
`tran 0.1n 5n` and `remcirc` (`CPL GC ... 71 entries`), and `op` and
`remcirc` (`2 entries`). All the same on both builds; the last four
are those that differed on the form that was reviewed first.

### The other line devices

The sequence of the summary with each of the other lines in the place
of the `cpl` line (`ra`, `rb` and the line `p1` taken out), and with a
resistor as the control. Plain runs on the staged binary and on the new
one, and valgrind on the copies with symbols; the two builds agree in
every number:

| the line | status | rows and peak of the first run, and of the run behind the `reset` that failed | valgrind: `Invalid read`, `write`, `free` |
| --- | --- | --- | --- |
| `y1 in 0 out 0 ymod len=0.2`, `.model ymod txl r=12.45 l=8.972e-9 g=0 c=0.468e-12 length=16` | 0 | 447 rows, 0.805677 V, both | 0, 0, 0 |
| `t1 in 0 out 0 z0=50 td=2n` (the lossless line) | 0 | 71 rows, 0.801905 V, both | 0, 0, 0 |
| `o1 in 0 out 0 lline`, `.model lline ltra rel=1 r=12.45 g=0 l=8.972e-9 c=0.468e-12 len=0.2 steplimit compactrel=1.0e-3 compactabs=1.0e-14` | 0 | 446 rows, 0.80824 V, both | 0, 0, 0 |
| `r3 in out 100` (no line) | 0 | 71 rows, 0.571429 V, both | 0, 0, 0 |
| the `cpl` line, for comparison | 134 before, 0 now | 615 rows, 0.804166 V; before, the second run did not end | 16, 8, 24 before; 0, 0, 0 now |

None of the three has the fault. Read: `TXLdevDelete()` and
`LTRAdevDelete()` free what their own instance points to, which is
nothing for an instance that no setup has seen, and the lossless line
has no delete. (The first four rows were run on the form that was
reviewed first. Their decks have no `cpl` line, and the build as it is
now differs from that form in `CPLDelete()` alone; the row of the
`cpl` line was run again on it.)

### Run on the new build

On the build as it is now, with both fields in the condition, through
the drivers: `tests/regression/pipeserver` 22 (17 and the five new
ones), `tests/regression/opserver` 10 (9 and the new one), the four
`cpl` tests of `tests/regression/misc` (`reset-cpl.cir`,
`reset-cpl-loop.cir`, `tran-cards-cpl.cir`,
`tran-cards-lines-optran.cir`) and `tests/lint` 2, all PASS.

On the form that was reviewed first, which differs from it in the one
condition of `CPLDelete()`: `tests/regression/misc` 64, and the other
directories that hold tests of issues 0126 to 0131: `exitstatus` 70,
`features` 33, `infotimes` 25, `temper` 16, `tests/xspice/digital` 10,
`tests/osdi` 145, all PASS; `tests/regression/pipe` 109 PASS and the
one FAIL that is known (`resource-keyword-case.cmd`). The whole suite
was not run here.

`tests/transmission` is not among the directories of `make check`
(`DIST_SUBDIRS` only). Its six decks fail there on that form and on
the staged binary, with the same output but for the clock.

## Not Changed

Each was run on the build of `fba1949a9` and on the new one, with the
same result on both, unless it says "read".

1. **Two circuits with `cpl` lines that were both set up** (issue
   0131, "Not Changed", 1). The five sequences of its table, run again
   under valgrind and plainly: 0, 0, 0 and status 0 for the first, the
   third and the fifth; 16, 8, 24 and status 134 for the second and
   the fourth; on both builds, with the same standard output (but for
   the number in the prompt) and standard error. No row changed. A delete frees the table for any
   instance that was set up, also where the table is that of a circuit
   that was set up later: the cure of that is the one named there, a
   table for each circuit.
2. **A deck whose `cpl` model lacks `r`, `l`, `g`, `c` or `length`.**
   `CPLsetup()` returns with an error in front of the first instance
   of that model, and the circuit stays marked as set up
   (`CKTisSetup`). The analysis is refused (`Fatal error: model pline:
   lossy line series resistance not given`). A second line `tran`
   begins with the unsetup, and `CPLunsetup()` reads the vectors of an
   instance that no setup has seen: an invalid read at address 0, a
   segmentation fault, status 139 (the deck a without `r=1 0 1`,
   `tran 0.1n 5n` twice; the other four parameters were not run, the
   five checks have one form). `remcirc` or `quit` in the place of the
   second line are harmless; `remcirc` is held by
   `serve-cpl-setup-fails.srv`.
   A cure needs `CPLunsetup()` to pass over an instance that has no
   block (the same fields), or the setup of the circuit to be undone
   where a device refuses it.
3. **A line without a conductor**, `p1 0 0 pline`, is taken by the
   reader and by the setup. In a process that has set up no line
   before, its setup ends ngspice: `A mode frequency is not positive.
   Abort!`, status 1, on the standard input of `ngspice -p` and in a
   pipe server, where a fatal error inside an analysis ends the
   process too. Behind a deck with lines that was set up, it goes
   through, on the mode frequency that this deck has left in the
   static `D[0]`, and the analyses run: an `op`, and a `tran 0.1n 5n`
   with 71 rows. A cure refuses a
   line with fewer than one conductor before anything is allocated;
   part 3 of `serve-cpl-setup-fails.srv` rests on such a line being
   taken, and is written anew with that cure.
4. The error text of a line whose delay is below the maximum step
   (issue 0131, "Not Changed", 3): not touched, not run again.
5. The shared library was not built: no tree is configured for it.
