# Issue: The Lines `txl` and `cpl` Give an Output of 0 in a Later `.tran` Card

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`8c86b0ca0`: `TXLaccept()` in `src/spicelib/devices/txl/txlacct.c` and
its entry in `txlinit.c`; the new `CPLaccept()` in
`src/spicelib/devices/cpl/cplload.c` with its entry in `cplinit.c` and
its declaration in `cplext.h`; one line of `TRAsetup()` in
`src/spicelib/devices/tra/trasetup.c`.

Found by the sweep of issue 0126, where the two are points 3 and 6 of
"Not Changed":

| | defect | state |
| --- | --- | --- |
| 1 | The line `txl` (letter `y`) gives another output, 0 in the deck of the summary, in the second and every later `.tran` card of a deck | fixed |
| 2 | The coupled lines `cpl` (letter `p`) the same | fixed |
| 3 | The lossless line `tra` (letter `t`) reads past its table at the first point of a transient analysis that follows a new setup of a circuit which has run a transient before (a second `tran` line, a `tran` line behind `run`), and so does `@t1[delays]` behind such a setup | fixed |

Upstream ngspice 45.2 has 1 and 2 (`/usr/bin/ngspice`, measured on
2026-12-18 with the decks of the summary: 0 in the second and third
plot, 0.805791 V and 0.803924 V in the first). Point 3 was not
measured there.

Nothing was sent upstream.

## Summary

```
i1 0 in pulse(0 20m 1n 0.1n 0.1n 3n 10n)
r1 in 0 50
y1 in 0 out 0 ymod len=0.2
.model ymod txl r=12.45 l=8.972e-9 g=0 c=0.468e-12 length=16
r2 out 0 200
.tran 0.1n 20n
.tran 0.1n 20n
.tran 0.1n 20n
.control
run
tran 0.1n 20n
tran 0.1n 20n
.endc
```

`run` makes the plots `tran1`, `tran2` and `tran3` of the three cards,
the lines make `tran4` and `tran5`. The largest value of `v(out)`, and
the same for the coupled lines `p1 in a 0 out b 0 pline` with `.model
pline cpl r=1 0 1 l=1e-9 0.2e-9 1e-9 g=0 0 0 c=1e-12 -0.2e-12 1e-12
length=0.3` and 50 Ohm at `a` and `b`:

| | rows | card 1 | card 2 | card 3 | line | line |
| --- | --- | --- | --- | --- | --- | --- |
| `txl`, build of `8c86b0ca0` | 1744 each | 0.805677 | 0 | 0 | 0.805677 | 0.805677 |
| `txl`, with the fix | 1744 each | 0.805677 | 0.805677 | 0.805677 | 0.805677 | 0.805677 |
| `cpl`, build of `8c86b0ca0` | 2419 each | 0.804166 | 0 | 0 | 0.804166 | 0.804166 |
| `cpl`, with the fix | 2419 each | 0.804166 | 0.804166 | 0.804166 | 0.804166 | 0.804166 |

No message. With the fix the second and the third plot are the first,
bit for bit, in time and in the voltages at every end of the lines.

The 0 is the quiet end of the first run. The twelve decks of
`examples/TransmissionLines` that have such lines, each with its
transient written as three cards, on the build of `8c86b0ca0`: the
second and third plot have other rows than the first in all twelve,
with values up to 24.7 V where the first has 5.2 V
(`cpl4_txl_2_line.sp`), 11.5 V for 5.2 V (`txl3_1_line.sp`), 7.1 V for
5.1 V (`cpl2_2_line.sp`).

The lossless line, with the same source and resistors and `t1 in 0 out
0 z0=50 td=2n`: the plots are equal, 239 rows each and 0.801905 V, on
both builds. Under valgrind 3.26 two `tran` lines give one `Invalid
read of size 8` and one line gives none:

```
Invalid read of size 8
   at TRAaccept
   by CKTaccept
   by DCtran
   by CKTdoJob
   by if_run
```

## Impact

A wrong waveform without a message in every card but the first, for
whoever writes more than one `.tran` card into a deck with a `txl` or a
`cpl` line and runs it by `run` or by `ngspice -b`. A `tran` command
line was right, with or without cards before it, so a program that
sends `tran` lines to a process it keeps did not meet it.

The lossless line: a read of one number 528 bytes into a block of 120
bytes, at the start of a transient analysis that follows a new setup
of a circuit which has run a transient before (a second `tran` line, a
`tran` line behind `run`; 528 is for the run of the summary, which
leaves 22 rows), and at the start of the transient by which `optran`
finds the operating point of an `op` behind a `tran` line.
What is read there decides whether a row is added to the table. In the
runs made here it did not, and the rows were right. Read, not run: a
number below `-CKTminBreak` at that place makes `TRAaccept()` write
three numbers to row 23 of a table that it has just made 10 rows long.
`@t1[delays]` read behind an `op` that follows a transient gave 22
numbers of a table of 15.

## Root Cause

**Why a second card has no setup and a `tran` line has one** is in
issue 0126: `CKTdoJob()` runs the setup once and then every card of the
deck, and a `tran` line is a task of its own with its own setup.
Several `.tran` cards run in the reverse order of the deck (measured:
of `.tran 0.1n 40n` and `.tran 0.1n 20n` the plot `tran1` is the one
of 20 ns).

**`txl`.** The line keeps what stood at its two ends as a list of
points, from the start of the analysis to the point it has come to
(`vi_head`, `vi_tail` of the two `TXLine` structures of an instance,
times in ps), and reads the far end from it one delay back. The list
is begun in `TXLload()`, at the first load that is not a DC load, from
the operating point:

```c
/* dc setup */
if (here->TXLdcGiven == 0 && !cond1) {
```

and the mark `TXLdcGiven` is put back by `TXLunsetup()` only; a setup
makes new structures without a list. A second card finds the mark set
and the list of the first card, whose last point stands at the end of
that run. The load then takes the time of that last point for the one
it stands at,

```c
if (time < tx->vi_tail->time) {
    time = tx->vi_tail->time;
```

adds no point while the analysis is before that time, and
`get_pvs_vi_txl()` reads the delayed values from the old points.

Proven by runs on a copy of the build of `8c86b0ca0` that was linked
with its symbols:

- gdb, the deck of the summary, at the first load of each analysis
  (the lines of a script of breakpoints, which prints -1 for the time
  where there is no list):

  ```
  first TXLload of the analysis: TXLdcGiven 0 txline 0x555555eb7760 vi_head (nil) vi_tail->time -1 ps (-1: no list)
  first TXLload of the analysis: TXLdcGiven 1 txline 0x555555eb7760 vi_head 0x555555ebab30 vi_tail->time 19989 ps (-1: no list)
  first TXLload of the analysis: TXLdcGiven 1 txline 0x555555eb7760 vi_head 0x555555ebab30 vi_tail->time 19989 ps (-1: no list)
  first TXLload of the analysis: TXLdcGiven 0 txline 0x555555eb9d20 vi_head (nil) vi_tail->time -1 ps (-1: no list)
  first TXLload of the analysis: TXLdcGiven 0 txline 0x555555ec0770 vi_head (nil) vi_tail->time -1 ps (-1: no list)
  ```

  One `TXLsetup()` for the three cards; `TXLunsetup()` and
  `TXLsetup()` before each line.
- A deck with `.tran 0.1n 40n` and `.tran 0.1n 20n`: the card of 20 ns
  runs first, and the one of 40 ns is 0 exactly up to 20 ns and alive
  from there (largest value from 0 to 20 ns: 0; from 20 to 30 ns:
  0.805401 V at 21.1175 ns). The line is dead up to the time that the
  list of the run before ends at.

**`cpl`.** The same code with other names: the list of `CPLine`, the
block `/* dc setup */` of `CPLload()` under `CPLdcGiven`, which
`CPLunsetup()` alone puts back. gdb: `CPLdcGiven 1 ... vi_tail->time
19992 ps` at the first load of the second and third card, `CPLdcGiven
0`, no list and new structures at each line. The deck of 40 ns and
20 ns: 0 up to 20 ns, then 0.804166 V at 21.3719 ns.

**`tra`.** The line keeps a table of delayed values, three numbers a
row, with the number of the last row in `TRAsizeDelay` and the room in
`TRAallocDelay`. `TRAsetup()` makes a new table of 5 rows at each
setup,

```c
here->TRAdelays = TMALLOC(double, 15);
here->TRAallocDelay = 4;
```

and left `TRAsizeDelay` at what the run before had counted. The count
is set to 2 by `TRAload()` at the first load of a transient
(`MODEINITTRAN`), and `TRAaccept()` comes before that load, at the
first accept of the analysis:

```c
if(ckt->CKTtime - *(here->TRAdelays+3*here->TRAsizeDelay) >
```

gdb, three cards and two lines:

```
TRAsetup entered: TRAdelays (nil) TRAsizeDelay 0 TRAallocDelay 0
first TRAaccept of the analysis: CKTtime 0 CKTmode 0x1001 ... a table of 5 rows (120 bytes); TRAsizeDelay 0: row 0 is read, at byte 0
first TRAaccept of the analysis: ... a table of 35 rows (840 bytes); TRAsizeDelay 22: row 22 is read, at byte 528
first TRAaccept of the analysis: ... a table of 35 rows (840 bytes); TRAsizeDelay 22: row 22 is read, at byte 528
TRAsetup entered: TRAdelays 0x555555eba960 TRAsizeDelay 22 TRAallocDelay 34
first TRAaccept of the analysis: ... a table of 5 rows (120 bytes); TRAsizeDelay 22: row 22 is read, at byte 528
TRAsetup entered: TRAdelays 0x555555ecb650 TRAsizeDelay 22 TRAallocDelay 34
first TRAaccept of the analysis: ... a table of 5 rows (120 bytes); TRAsizeDelay 22: row 22 is read, at byte 528
```

A later card reads row 22 too, of the table of 35 rows that the first
card has grown: inside the block, and the row of the end of the run
before. Its time is later than 0, the condition is false, and the load
then starts the table anew: the rows of a later card were right, and
are. A line reads row 22 of the new table of 5 rows. valgrind on the
same copy names the frame, `TRAaccept` called by `CKTaccept` called by
`DCtran`.

`TRAask()` hands out `TRAsizeDelay` numbers for the parameter `delays`:
behind `op` after a `tran` line, 22 numbers of the new table of 15,
the last seven from the memory behind it (`1.194157e-320 0 1e-12 2e-12
4e-12 8e-12 1.6e-11` in one run).

## Acceptance Criteria

1. Three equal `.tran` cards on a `txl` line and on `cpl` lines, each
   between resistors on a pulse: the three plots have as many rows, at
   the same instants and with the same voltages at every end, bit for
   bit, with a value that is not 0, and so has a `tran` line with the
   same values behind them. With Sparse and with `option klu`.
2. The same behind a second `run`, behind `reset`, and behind `alter`
   of the resistor at the far end, where the first plot has the peak of
   the new resistor.
3. A `tran` line, `op`, `dc` and, for `txl`, `ac` behind the cards
   give what they gave.
4. A deck with ONE `.tran` card and every `tran` line give, byte for
   byte, what the build before gave: the standard output, the standard
   error, the status and the rawfile.
5. The first card of a deck with several has the rows it had.
6. A lossless line with two or more `tran` lines: no invalid read
   under valgrind, the rows as they were.
7. What a line has kept of the run before is used again, not left
   behind with every card.

## Resolution

**`txl` and `cpl`.** Each line has an accept function now, and it does
one thing: at the first accepted point of a transient analysis, a line
whose list has gone past its first point gives the list to the pool
that the load takes its points from, and is as the setup left it, with
no list and the mark at 0. The first load of the analysis then begins
the list from the operating point of this analysis, as it does behind
a setup.

```c
if (!((ckt->CKTmode & MODEINITTRAN) && ckt->CKTbreak &&
        ckt->CKTtime == 0.0))
    return(OK);
...
    if (!tx->vi_tail || tx->vi_tail->time <= 0)
        continue;
    ... the list to pool_vi_txl ...
    tx->vi_head = tx->vi_tail = NULL;
    tx2->vi_head = tx2->vi_tail = NULL;
    tx->ext = 0;
    tx->ratio = 0.0;
    here->TXLdcGiven = 0;
```

The condition is the one of `VSRCaccept()` and `ISRCaccept()` (issue
0126, which says why it has three parts): the first accept of a
transient analysis, on the breakpoint at time 0 of the table that the
analysis has made. `step` and `resume` do not come there.

`TXLaccept()` was in the tree and in no table since 2003 (commit
`a8aa5e2c4`, "Added compilation of TXLfindBr and TXLaccept but non
included into device"): a body that worked out a slope from `CKTrhs`
and ended ngspice on a step of less than 1 ps. No line called it. The
body is replaced and the function is the `.DEVaccept` of the device.
`CPLaccept()` was a comment in `cplext.h`; it stands in `cplload.c`
because `free_vi()`, which gives a point to the pool, is static there.

No new field, no new static or global: `pool_vi_txl` and `pool_vi`
were there. The fix keeps nothing from one call to the next.

**Why only a list that has gone past its first point.** A first form
put every line back at that accept. It changed two decks with ONE
`.tran` card, measured against the build of `8c86b0ca0`:

- `.op` and one `.tran` card with the operating point by `optran`
  alone (`optran 0 0 0 0.1n 20n 0`) and a source that is not 0 at time
  0 (`pulse(5m 20m ...)`): the card had the rows of a `tran` line, and
  was 0.206822 V (`txl`) and 0.136493 V (`cpl`) off it with the first
  form. The transient of `optran` for the `.op` card begins the list,
  at time 0, and the `.tran` card behind it has always gone on from
  that one.
- an `.ac` card and one `.tran` card on a `txl` line whose source has
  a DC value that is not its value at time 0: see "Not Changed", 1.

A list that stands at time 0 is not that of a transient analysis
before this one, so it is left. With that the two decks have the
output they had, byte for byte, and the first transient analysis
behind a setup is not touched at all.

**`tra`.** `TRAsetup()` sets `TRAsizeDelay` to 0 where it makes the
table. The first accept then reads row 0 of the new table, and
`TRAask()` hands out no number until a transient has run. The place is
the setup and not the first point of the analysis, because the count
belongs to the table: it is wrong from the moment the table is
replaced, also for the `ask` that comes before any analysis.

### What holds each part

A build with a switch that takes one part out (read from the
environment, and out of the tree again: the three files compared equal
to their kept copies, the binary has the same sha256 as before the
switch) was run against the four tests:

| taken out | tests that fail |
| --- | --- |
| the mark is put back (`TXLdcGiven`, `CPLdcGiven`) | `tran-cards-txl.cir`, `tran-cards-cpl.cir`: a segmentation fault in the second card |
| the list goes to the pool | `tran-cards-cpl.cir` (`CPL GC size of hash table to be freed: 138 entries` for 130); no test for `txl`, where valgrind has it: `definitely lost: 1,254 bytes in 27 blocks`, `indirectly lost: 392 bytes in 7 blocks` for 1,198 in 26 and 0 |
| `ext` and `ratio` are put back | none: the load writes both before it reads them |
| a list at time 0 is left | `tran-cards-lines-optran.cir` (`0.206822 V at the two ends of the txl line together and by 0.136493 V at those of the cpl line`) |
| the count of `tra` | `tran-lines-tra.cir` (`the parameter 'delays' of the line has 22 numbers`) |

### Memory

valgrind 3.26, `--leak-check=full`, on copies of the two builds that
were linked with their symbols; `es1` is the deck of the summary with
`txl`, `es2` with `cpl`, `es3` with the lossless line, `es4` the
lossless line with two `tran` lines, `es5` with one.

| deck | `Invalid read`, before and after | definitely lost, before and after |
| --- | --- | --- |
| `es1` | 0, 0 | 1,198 bytes in 26 blocks, the same |
| `es2` | 0, 0 | 161 bytes in 16 blocks, the same |
| `es3` | 1, 0 | 2,520 bytes in 3 blocks, the same |
| `es4` | 1, 0 | 1,680 bytes in 2 blocks, the same |
| `es5` | 0, 0 | 840 bytes in 1 block, the same |

"Still reachable" is the same but for 2 bytes (678,687 and 678,685 for
`es1`, 1,210,725 and 1,210,723 for `es2`): the points of the card
before are used again by the next one, and no card adds to what is
kept. On the executables as they are built (stripped), with
`valgrind -q --error-limit=no --num-callers=14`: 0, 0, 1, 1, 0 on the
build of `8c86b0ca0` and an empty log for all five on the new one.

What is lost was lost before and is not from the lists: for `es1`
1,088 bytes in 2 blocks that `TXLsetup()` has made, and strings of the
parser; for the lossless line 840 bytes with each setup, see "Not
Changed", 6.

### One card, and every `tran` line

The build of `8c86b0ca0` (staged, sha256 `3a8b070c...`) against the
new one (sha256 `1918e0bd...`): the standard output without the lines
`Run:` and the accounting of a batch run (times, memory), the standard
error, the status and every rawfile without its date, byte for byte.
All the same:

- the three decks of the summary with one card, in batch into a
  rawfile, with Sparse and with KLU;
- the three with three equal `tran` lines, an `op` and a `tran 0.05n
  30n`, four rawfiles each, with Sparse and with KLU;
- the twelve decks of `examples/TransmissionLines` with `txl` or `cpl`
  lines, which run `tran` lines (`cpl_ibm1a.sp` runs three), and the
  four decks of `tests/transmission` with them, which have one card.
  No example and no test has a lossless line;
- the first card of the decks with three: the first plot of the
  rawfile is the same on both builds (H2), and with the fix the second
  and third plot have the data of the first.

### A later card in a circuit that is not linear

The twelve examples with their transient as three cards, on the new
build: in nine the second and third plot are the first, bit for bit;
in `cpl_ibm3.sp` they stand at the same instants and are 2.5e-29 V
off. In `cpl_ibm1.sp` and `cpl_ibm1a.sp`, six coupled lines between
ECL drivers of bipolar transistors, they have 393 and 392 rows for 391
and are at most 10.4 mV and 13 mV off the first (369 and 371 rows and
2.45 V on the build of `8c86b0ca0`). That is not the lines: the
operating point of a later card is found from where the card before
ended, and in this circuit it comes out 2 mV away at a collector
(`v(x6.4)`, row 0 of the plot, on both builds alike). The same drivers
with resistors of 0.4 Ohm for the lines: 380 rows for 379 and 7.6 mV,
on both builds. Issue 0126 has the same for a non-linear behavioural
source.

### Tests

In `tests/regression/misc`, with the driver `check.sh`. Each reference
`.out` is hidden by `tests/.gitignore`.

| test | what it holds | on the build of `8c86b0ca0` |
| --- | --- | --- |
| `tran-cards-txl.cir` | criteria 1, 2 and 3: three cards and a line in the parts `cards`, `again`, `reset`, `alter` and `klu`; then the rows and the peak of a line, and `op`, `dc` and `ac`, with the numbers of the build before | fails: the ten lines `INFO: <part>: tran2 has the rows of tran1, bit for bit` and `... tran3 ...` and `INFO: success` are not there; `ERROR: cards: tran2 has 1744 rows and a peak of 0 V at the far end, and tran1 has 1744 rows and 0.805677 V; ... differ by 0 s in where they stand and by 0.87329 V at the two ends together`, `ERROR: 10 checks failed`. The lines of `tran4`, of `tran1` against `cards`, of the peak behind `alter` and of `values` pass there: controls |
| `tran-cards-cpl.cir` | the same for `cpl`, without `ac` (the model loads nothing in an ac analysis: `matrix is singular` on both builds) | fails in the same ten lines and `INFO: success`; `2419 rows and a peak of 0 V ... by 1.27876 V at the four ends together` |
| `tran-cards-lines-optran.cir` | that only a list which has gone past its first point is put back: an `.op` card and a `.tran` card on both kinds of line, the operating point by `optran` alone, the card against a `tran` line to 1 nV | passes: a control. It fails without the part, see "What holds each part" |
| `tran-lines-tra.cir` | criterion 6 as far as a deck can: behind `op` after a `tran` line the parameter `delays` has no number; and, as controls, that three cards and two lines have equal rows and that the parameter has numbers behind the `tran` line | fails: `INFO: setup: behind 'op' the table of the line is empty` and `INFO: success` are not there; `ERROR: setup: behind 'op' the parameter 'delays' of the line has 22 numbers, and it had 22 behind the 'tran' line` |

The read of `TRAaccept()` itself changes no output: only valgrind
tells, and no test of `make check` runs under it. `tran-lines-tra.cir`
fails on the build before by the same stale count, read by `TRAask()`.
A run of it that passes prints on the standard error `Warning from
checkvalid: vector @t1[delays] is not available or has zero length.`
and `Error: RHS "length(@t1[delays])" invalid`: that is the assertion,
and the driver compares the standard output only.

The references of `tran-cards-cpl.cir` and
`tran-cards-lines-optran.cir` hold the lines `CPL GC size of hash
table to be freed` and `CPL GC number of addresses freed` that
`CPLunsetup()` and `CPLDelete()` print, with their numbers (28 lines
and 4 lines; the same numbers on both builds). They count the
allocations of the model and were not seen on another platform. The
parts `reset`, `klu` and `values` of `tran-cards-cpl.cir` also cross
the freed tree of "Not Changed", 11.

Run on the new build: `tests/regression/misc` 62 (58 and the four new
ones), `features` 33, `infotimes` 25, `temper` 16, `exitstatus` 70,
`pipeserver` 15, `runlog` 23, `opserver` 9, `tests/xspice/digital` 10,
`tests/lint` 2, all PASS; `tests/regression/pipe` 109 PASS and the one
FAIL that is known (`resource-keyword-case.cmd`). `tests/transmission`
is in no list of the suite and fails in all six on both builds (old
references); the output of each is the same on both but for the date.
The whole suite was not run here.

## Not Changed

Each was measured on the build of `8c86b0ca0` and on the new one,
unless it says "read".

1. **An `.ac` card in front of a `.tran` card on a `txl` line.**
   `TXLload()` is the ac load of the device too (`.DEVacLoad =
   TXLload`), and the ac load begins the list, at the operating point
   of the ac analysis. A `.tran` card behind an `.ac` card goes on
   from that list. With `i1 0 in dc 5m ac 1 pulse(0 20m 1n 0.1n 0.1n
   3n 10n)`, whose DC value is not its value at time 0, the card is
   0.17018 V off a `tran` line, on both builds, with `uic` as well.
   With a second `.tran` card in that deck, on the new build the
   second card has the rows of the `tran` line and is 0.17018 V off
   the first (on the build before: 0.873279 V). So here a later card
   does not start from where the first started: it starts right and
   the first does not. Curing the first card changes a deck with one
   `.tran` card, which was not to change. `cpl` has no ac load.
2. **The operating point by `optran`.** `OPtran()` steps a time of its
   own with `CKTtime` at 0, and a line that begins its list there
   holds what it found at the start for the whole of it. With `optran
   0 0 0 0.1n 20n 0` and `pulse(5m 20m ...)`: one card, and an `.op`
   card with one `.tran` card, are as they were and have the rows of a
   `tran` line (`txl`, `cpl`); of two cards the second is 0.170035 V
   (`txl`) and 0.303636 V (`cpl`) off the first on the new build
   (0.655152 V and 0.914446 V before); with a lossless line the card
   behind an `.op` card is 0.275 V off a `tran` line on both builds.
   `optran.c` is shared by every analysis.
   What is left of the two cards is not kept by the lines. With a
   ramp time (`optran 0 0 0 0.1n 20n 5n`) the second card is the
   first, bit for bit, on the new build (`txl` 1745 rows, `cpl` 2420;
   0.655152 V and 0.914446 V off before). Read: with a ramp time
   `OPtran()` begins from zero (`CKTrhsOld` and `CKTstate0` are set
   to 0 under `opramptime > 0`); without one it begins from the
   solution that the card before has left, and a line begins its list
   from what stands there.
   Run, and not left: a `tran` line and then an `op` that `optran`
   finds, with a lossless line (`tran 0.1n 20n`, `optran 0 0 0 0.1n
   20n 0`, `op`, `tran 0.1n 20n`). `CKTdoJob()` sets `CKTtime` to 0
   for every command line, so `OPtran()` is entered at time 0 (gdb:
   `OPtran entered: CKTtime 0 CKTmode 0x210`), and its first accept
   reads the table behind a new setup as that of a `tran` line does.
   valgrind: one `Invalid read of size 8` on the build of `8c86b0ca0`,
   in `TRAaccept` called by `CKTaccept` called by `OPtran`, and none
   on the new build. What the deck prints is the same on both: 0 V at
   the far end behind `op`, 239 rows and 0.801429 V for each `tran`
   line.
3. **A stop and `resume` in the middle of a `tran` line**, against a
   line that has the breakpoint of the stop and is not stopped: bit
   for bit for the lossless line (242 rows); 1746 rows for 1747
   (`txl`) and 2421 for 2422 (`cpl`), on both builds.
4. **`run` of two cards with a `stop`, and `resume`**: both cards are
   stopped, `resume` finishes the first plot and leaves the second
   (issue 0126, "Also seen"). The second plot now has the pulse up to
   the stop (peak 0.805677 V and 0.804166 V for 0).
5. **A later card with another stop time or step** has, on the new
   build, the rows of a `tran` line with the values of that card, bit
   for bit (`txl` 3484 and 1745 rows, `cpl` 4835 and 2420; 0.87329 V
   and 1.21926 V off before). `uic` with `.ic v(in)=0.4 v(out)=0.3`:
   the three cards have the rows of the line, with a peak of
   0.726321 V (`txl`) and 0.724639 V (`cpl`); before, the second and
   third card had a peak of 0.175207 V and 0.259193 V. The models do
   not read `uic` themselves. An `.op` and a `.dc` card in front of a
   `.tran` card: the card has the rows of a line on both builds.
6. **The table of a lossless line is not freed** where `TRAsetup()`
   makes a new one, and the device has no function that deletes it:
   840 bytes with each setup that a transient has followed, on both
   builds.
7. **The structures of a `txl` line are not freed** where its setup
   makes new ones (`ReadTxL()`), with the list that hangs on them:
   read, and still reachable in valgrind's count, on both builds.
8. **`.pss` behind `.tran`, and the code models `square`, `triangle`
   and `pwlts`**: points 4 and 5 of issue 0126, left by decision.
   `DCpss()` does not set `CKTbreak`, so the accept functions of this
   issue do nothing at its start.
9. The comment at `CKTbreak` in `src/include/ngspice/cktdefs.h` still
   says "only used in isrcacct.c". Four files read it now
   (`isrcacct.c`, `vsrcacct.c`, `txlacct.c`, `cplload.c`). The header
   was not touched: every file of the tree includes it, and this
   change compiles fifteen files.
10. The shared library was not built: no tree is configured for it.
    The fix keeps no state, so `ngSpice_Reset` has nothing to put
    back.
11. **`reset` of a circuit with `cpl` lines: the next setup walks
    freed memory.** Older than this change, the same on both builds,
    and not cured here: a defect of its own. `reset` destroys the
    circuit without an unsetup. `CPLDelete()` then frees, through
    `mem_delete()`, every block that the lines have made, among them
    the tree of node names whose root is the static `ndn_btree` of
    `cplsetup.c`, and only `CPLunsetup()` puts that pointer back to
    NULL. The setup of the circuit that is read next looks its nodes
    up in the freed tree (`insert_node()`) and hangs its own on it.
    `tran-cards-cpl.cir` crosses this in its parts `reset`, `klu` and
    `values`.
    valgrind (`-q --error-limit=no`), with a deck of one `cpl`
    instance and `tran`, `reset`, `tran`, and with the test: 32
    reports each, on the build of `8c86b0ca0` and on the new one
    alike (8 `Invalid read of size 1`, 16 `Invalid read of size 8`, 8
    `Invalid write of size 8`); the first is `strcmp` called by
    `insert_node` called by `CPLsetup`, in a block that `mem_delete`
    called by `CPLDelete` called by `CKTdestroy` has freed. valgrind
    leaves a freed block as it was: there the names are found, and
    the lines go on with the node structures of the circuit that was
    destroyed, which `CPLsetup()` and `CPLload()` read and write (the
    table of the second circuit has 152 entries for 160). In a plain
    run it has 160 both times, so the names are not found and new
    nodes are made. Read, not run: glibc keeps data of its own at the
    head of a freed block, where the name stands, and what a plain
    run reads and writes is the freed tree alone.
    What a plain run prints is the same on both builds and was the
    same in every run made (0.804166 V behind `reset`), and the test
    passes; those three parts rest on freed memory being left as it
    was. The three other tests of this issue have no report under
    valgrind on the new build.
    Resolved later, by issue 0131.
