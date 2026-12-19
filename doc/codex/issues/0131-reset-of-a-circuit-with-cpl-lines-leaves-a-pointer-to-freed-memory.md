# Issue: `reset` of a Circuit With `cpl` Lines Leaves a Pointer to Freed Memory

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`b5fa40d63`: the new `CPLforget()` in
`src/spicelib/devices/cpl/cplsetup.c`, its call in `mem_delete()`
(`cplhash.c`) and its declaration in `cpldefs.h`.

Found by the review of issue 0128, where it is point 11 of "Not
Changed".

| | defect | state |
| --- | --- | --- |
| 1 | Behind `reset`, and behind `remcirc` and a new deck, the setup of the next circuit with `cpl` lines (letter `p`) reads the tree of node names of the circuit that was deleted, which is freed, and hangs its own nodes on it. A loop of `reset` and `tran` on such a circuit ended ngspice, at the third `reset` in most runs (status 134 or 139) | fixed |
| 2 | The list of the nodes of the lines (`node_tab`) kept the address of a freed block behind every setup that ended, on every path | fixed |
| 3 | Two circuits with `cpl` lines in one process: an unsetup or a delete of the one frees the blocks of the other | not changed, see "Not Changed", 1 and 2 |
| 4 | The error text of a line whose delay is below the maximum step is freed twice | not changed, see "Not Changed", 3 |

Upstream ngspice 45.2 has 1: 24 invalid reads and 8 invalid writes for
the deck of the summary (`/usr/bin/ngspice`, measured by the main
session before this work began; not run again here). The loop of
`reset` and `tran` that ended this branch did not end it: eight rounds
on the standard input of `ngspice -p`, status 0, 3 runs of 3. Its
`reset` removes the old circuit before it builds the new one
(`com_remcirc(NULL); inp_source_recent();` in `com_rset()` of the
branch `pre-master-47`), and that of this branch builds the new one
first (`inp_reset()`). Both are read; what the record of a circuit is
handed upstream was not traced. 3 and 4 were not run there.

Nothing was sent upstream.

## Summary

```
i1 0 in pulse(0 20m 1n 0.1n 0.1n 3n 10n)
r1 in 0 50
ra a 0 50
rb b 0 50
p1 in a 0 out b 0 pline
.model pline cpl r=1 0 1 l=1e-9 0.2e-9 1e-9 g=0 0 0 c=1e-12 -0.2e-12 1e-12 length=0.3
r2 out 0 200
.control
tran 0.1n 5n
reset
tran 0.1n 5n
.endc
```

The second `tran` line has the rows of the first (615 rows, a peak of
0.804166 V at `out`), on every build and in every run made. What is
wrong is in the memory, and it ends the process when the two lines
`reset` and `tran 0.1n 5n` are given again:

- **valgrind** 3.26 (`-q --error-limit=no`), the build of `b5fa40d63`:
  24 `Invalid read` and 8 `Invalid write`, all in the setup and the
  loads of the second line, all in blocks that `reset` has freed. With
  the fix: none.
- **a plain run of a loop**, `reset` and `tran 0.1n 5n` again and
  again with nothing in between, which is what a program that keeps
  one ngspice running sends: the build of `b5fa40d63` ends at the
  third `reset`, status 134, with `free(): double free detected in
  tcache 2` (the commands on the standard input of `ngspice -p`, 3
  runs of 3) or `free(): invalid pointer` (`ngspice --pipe-server`
  with the deck by `circbyline`, 3 of 3; a `.control` section in a
  batch run, 3 of 3). The rounds before it have the rows of the first
  run. With the fix: status 0 and every round, 8, 5 and 5, 3 runs of 3
  each. Where the run ends moves with what the process has allocated
  before, see "Root Cause" and "Tests".
- **a plain run**, the same deck with 16 vectors of 35 zeros made
  between `reset` and the second line (`let z0 = vector(35)*0` ...,
  in the plot `const`): behind the line one of them is no longer zeros.
  Number 32 of `z9` (counted from 0) holds an address, in each of
  seven runs; the two tests that count the vectors find 15 of 16 in
  ten runs of ten. With the fix all 16 are zeros. The vectors take the
  blocks that the loop above stumbles over, so these runs do not end.

## Impact

For whoever runs `reset`, or `remcirc` and a new deck, on a circuit
with `cpl` lines in a process that goes on: a deck with a loop over
`alterparam` and `reset`, an interactive session, a program that keeps
one ngspice running (`ngspice --pipe-server`).

The setup of the next circuit reads blocks that were freed, and writes
8 bytes into one of them. In a plain run that block may have been
handed out again by then, to whatever asked for 265 to 280 bytes
first; what stood at its byte 256 or 264 is then replaced by the
address of a node name of the lines, and where the block has been
handed out with other content at those bytes, the setup follows that
content as a pointer. Measured:

- **The process ends.** The record that the front end keeps of a
  circuit (`struct circ`, 272 bytes) is such a block, and `reset`
  allocates the record of the new circuit before it frees the old
  circuit. In the runs that were traced, the record that the second
  `reset` makes is handed the block that was the root of the tree,
  which the first `reset` has freed. The next run writes the address
  of a node into it, at the place of its list of `.temper` expressions
  (`devtlist`, byte 256), and the `reset` behind that run, which frees
  that list, ends ngspice: the third `reset` of a loop of `reset` and
  `tran`, status 134. In other surroundings the run behind the second
  `reset` took the statistics of the circuit for a block of the tree
  and ended with a segmentation fault, status 139 (traced as well), or
  the loop went through eight rounds and ngspice ended at `quit`,
  status 134 (not traced). In each of the 52 plain runs of such a loop
  that were made on the build of `b5fa40d63` the process ended before
  its time; "Tests" has the list.
- **A vector of the user** is written, where vectors of 35 numbers are
  made between the `reset` and the run: they take the blocks first.

Not measured, read: any other block of that size, of the front end or
of a device.

The rows that a run printed were right in every run made: a run had
the rows of the first one, or the process ended.

## Root Cause

The lines keep what they allocate in one table per process
(`memory_table`, `cplhash.c`): every block is entered when it is made
(`memsaved()`) and `mem_delete()` frees all that are left, and the
table. Two functions call it: `CPLunsetup()`, and `CPLDelete()`, which
the simulator calls for each instance of a circuit that is destroyed.

Among the blocks is a tree of the names of the nodes of the lines, one
block of 280 bytes per name, whose root is a static of `cplsetup.c`:

```c
static NDnamePt ndn_btree;
static NODE* node_tab;
```

`insert_node()` looks each node of a line up in it and adds what is
not there (`insert_ND(name, &ndn_btree)`). Only `CPLunsetup()` put the
root back,

```c
	mem_delete();
	ndn_btree = NULL;
	return OK;
```

and `CPLDelete()` did not:

```c
    mem_delete();
    return OK;
```

`reset` builds the new circuit and then removes the old one, which is
set up: `com_remcirc()`, `if_cktfree()`, `CKTdestroy()`, and no
`CKTunsetup()` in front of it. So behind `reset` the root points at a
freed block, and the setup of the next circuit walks the freed tree
(`strcmp((*ndn)->id, name)`, `(*ndn)->left`, `(*ndn)->right`) and
writes where it ends (`p = *ndn = TMALLOC(NDname, 1)`).

`node_tab`, the head of a list of the node structures, was put back by
nobody. Nothing follows the list: `insert_node()` stores the head in
the `next` of each new node and makes that node the head. The address
of a freed block was kept and copied, not used.

Proven by runs on a copy of the build of `b5fa40d63` that was linked
with its symbols (the deck of the summary):

- gdb, the four pointers of the device at each call (the statics are
  read by their place behind the global `pool_vi`):

  ```
  CPLsetup entered:     ndn_btree (nil) node_tab (nil) memory_table (nil) pool_vi (nil)
  CPLDelete entered:    ndn_btree 0x555555eb91a0 node_tab 0x555555eb9c80 memory_table 0x555555eb1580 pool_vi 0x555555eced80
  behind CKTdestroy:    ndn_btree 0x555555eb91a0 node_tab 0x555555eb9c80 memory_table (nil) pool_vi (nil)
  CPLsetup entered:     ndn_btree 0x555555eb91a0 node_tab 0x555555eb9c80 memory_table (nil) pool_vi (nil)
  ```

  With the fix the third and the fourth line have `(nil)` four times.
- valgrind, the first of the 32 reports:

  ```
  Invalid read of size 1
     at strcmp
     by insert_node
     by CPLsetup
     by CKTsetup
     by CKTdoJob
   Address ... is 0 bytes inside a block of size 280 free'd
     at free
     by my_key_free
     by nghash_empty
     by nghash_free
     by mem_delete
     by CPLDelete
     by CKTdestroy
     by if_cktfree
     by com_remcirc
     by inp_reset
     by com_rset
   Block was alloc'd at
     at calloc
     by tmalloc
     by insert_node
     by CPLsetup
  ```

  (`insert_ND()` and `ReadCpL()` are inlined.)

**Why valgrind and a plain run see different things.** valgrind leaves
a freed block as it was and does not hand it out again soon. There the
names are found in the freed tree, and the lines go on with the node
structures of the circuit that was deleted: the 32 reports are reads
and writes of those (blocks of 192 bytes) and of the names, in
`CPLsetup()` and `CPLload()`, and the table of the second circuit has
152 entries for 160. In a plain run the C library (glibc 2.43 here)
writes its own data over the first 16 bytes of a freed block, where
the name stands: no name is found, the walk goes down the freed tree
by what it reads there, and the first new name is written into the
`left` or `right` of a freed block. The table has 160 entries, as that
of a new circuit (run; that the 16 bytes are the cause is read).
With 16 vectors of 35 numbers made in between, one of them lies where
the root lay; a vector of zeros reads as an empty name with no
branches, and the address is written into its number 32, byte 256.

**How a loop of `reset` and `tran` ends the process.** `inp_reset()`
builds the new circuit, and with it the record of the front end
(`struct circ`), before it removes the old one. The record has 272
bytes and a block of the tree 280, one class of sizes for the C
library, and what the setup writes, `left` at byte 256 or `right` at
byte 264 of a block of the tree, is `devtlist` or `FTEstats` of a
record (a small program compiled against the headers of the tree
prints the four places). gdb on the copy with symbols of the build of
`b5fa40d63`, the loop on the standard input of `ngspice -p`, stopped at
each `CPLDelete()` and each `com_remcirc()` (the lines of the script,
shortened):

```
CPLDelete 1 (first reset):  root of the tree 0x555555f0eee0, id 'in'
com_remcirc (second reset): the struct circ that goes is at 0x555555f23770, its devtlist 0x0
com_remcirc (third reset):  the struct circ that goes is at 0x555555f0eee0, its devtlist 0x555555f23770
CPLDelete 3 (third reset):  root of the tree 0x555555f0eee0, its left 0x555555f23770 with id 'in'
SIGABRT: free <- rem_tlist <- com_remcirc <- inp_reset <- com_rset
```

The record of the circuit that the second `reset` built lies in the
block that was the root of the first tree, where the static still
points. The setup of its run reads the record as a name, finds the
place for `in` empty at byte 256, and writes the address of the new
node there: the list of `.temper` expressions of that circuit now
begins with a node of the lines (which lies where the record of the
circuit before lay). The third `reset` frees that list, and
`rem_tlist()` frees what it reads in the node as pointers.

A record begins with the address of the name of its circuit, and the
setup compares those bytes with the name of a node to choose `left` or
`right`. In the run above the address ends in 0x40, below every
letter, and the setup went left. The batch run of
`tests/regression/misc/reset-cpl-loop.cir` under gdb went the other
way, at the setup of the run behind the second `reset`:

```
CPLsetup: the circuit that is set up has its struct circ at 0x555555ed0a00; root of the tree 0x555555ed0a00
          root: first 8 bytes 0x555555ebd1d0, left 0x0, right 0x555555eb2bd0 (FTEstats of the circuit)
          the block at 0x555555eb2bd0: first 8 bytes 0xb, at byte 256 0x400000007
SIGSEGV: strcmp <- insert_node <- CPLsetup <- CKTsetup <- CKTdoJob
```

There the address ends in 0xd0, above every letter: the setup went
right, took the statistics of the circuit (`FTEstats`) for a block of
the tree, and followed what stands at their byte 256 as a pointer.
(The same deck on the staged binary, run plainly from the same folder,
ended in the third `reset`: the surroundings differ, the path of the
executable among them.)

Which block the record is handed, and where the name of the circuit
lies, follows from everything the process has allocated before: the
path of the executable and of the deck, the text of the deck, the
commands between the runs. So the loop did not end at the same place
in every surrounding (the list is under "Tests"). The run that ended
at `quit` was not traced.

## Acceptance Criteria

1. `tran`, `reset`, `tran` on a circuit with `cpl` lines: no report of
   valgrind. The same for `remcirc` and a new deck with `cpl` lines,
   in a batch run and in a pipe server, with Sparse and with
   `option klu`.
2. A loop of `reset` and `tran` with nothing in between: the process
   lives through every round, in a pipe server (status 0, the line of
   `endreply` behind every command) and in a batch run, and every run
   has the rows of the first.
3. 16 vectors of 35 zeros that are made between the `reset` (or the
   new deck) and the `tran` line are zeros behind the line.
4. The plot behind `reset` has the rows of the plot before it, bit for
   bit.
5. One circuit, no `reset`, no second deck: the standard output, the
   standard error, the status and every rawfile are, byte for byte,
   those of the build before, the lines `CPL GC ...` with their numbers
   included; no reference of a test is changed.
6. No static of the device points at a freed block behind an unsetup
   or behind the delete of an instance.
7. No new static or global.

## Resolution

`mem_delete()` is the one place where all blocks that the lines still
hold are freed, on both paths. It put one pointer back already
(`pool_vi`, the pool of the points of the lines) and now puts back
all:

```c
    /* no static of the device is left pointing at a block that is gone */
    pool_vi = NULL;
    CPLforget();
```

`CPLforget()` stands in `cplsetup.c`, because the pointers are statics
of that file. It sets `ndn_btree` and `node_tab` to NULL, and with
them the work space of `coupled()` (see the table). The line
`ndn_btree = NULL` of `CPLunsetup()` is gone: `mem_delete()` in front
of it does it. Where `mem_delete()` returns at once, because there is
no table, the tree is NULL already: a node is added to the tree only
in a setup, behind `mem_init()`, and the table goes only in
`mem_delete()`, together with the tree.

No new static or global, nothing kept from one call to the next.
`ngSpice_Reset` of the shared library removes every circuit
(`com_remcirc()`), so it comes through `CPLDelete()` and leaves the
statics as they are at the start of the process (read; no tree is
configured for the shared library).

### Every static and global of the device

"table": the block is entered in `memory_table` and freed by
`mem_delete()`, at an unsetup (`CPLunsetup()`) and at the delete of an
instance (`CPLDelete()`). The device has no `DEVdestroy`;
`CPLmDelete()` frees the four arrays of the model, which are not in
the table.

| file | static or global | what it points to | freed by | put back |
| --- | --- | --- | --- | --- |
| `cplsetup.c` | `ndn_btree` | the tree of node names (`insert_ND()`), table | `mem_delete()` | before: by `CPLunsetup()` only, the defect. Now: `CPLforget()`, both paths |
| `cplsetup.c` | `node_tab` | the list of node structures (`NEW_node()`), table | `mem_delete()` | before: never. Now: `CPLforget()` |
| `cplsetup.c` | `SiSv_1`, `Sip`, `Si_1p`, `Sv_1p` (16 x 16), `W` (16) | series made by `new_memory()` at the head of each `coupled()`, one call per instance and setup, table | `mem_delete()` | before: never; never read before the next `coupled()` has made them anew. Now: `CPLforget()` |
| `cplsetup.c` | `IWI`, `IWV` (16 x 16, `Poly[16]` each), `SIV` (16 x 16, `Poly`) | series made by `matrix_p_mult()` and `generate_out()` in each `coupled()`, table | `mem_delete()` | as the line above |
| `cplsetup.c` | `row` | the list of `ordering()`, table | each element by `diag()` itself, at its end | by `diag()`: NULL at its start and at its end |
| `cplsetup.c` | `ZY`, `Sv`, `D`, `Y5`, `Y5_1`, `Sv_1`, `R_m`, `G_m`, `L_m`, `C_m`, `length`, `TAU`, `A`, `frequency`, `Si`, `Si_1`, `At`, `Scaling_F`, `Scaling_F2`, `dim` | numbers | | |
| `cplsetup.c` | `message` | a string constant | | |
| `cplload.c` | `pool_vi` (global) | the pool of points (`new_vi()`), table | `mem_delete()` | by `mem_delete()`, as before |
| `cplload.c` | `ratio` | numbers | | |
| `cplhash.c` | `memory_table` (global) | the table | `mem_delete()` | by `mem_delete()`; `mem_init()` writes a new table over it at every setup, see "Not Changed", 1 |
| `cplhash.c` | `gc_is_on` (global), `mem_in`, `mem_out`, `mem_freed` | numbers | | set to 0 by `mem_delete()` |
| `cpl.c`, `cplinit.c` | `CPLpTable`, `CPLmPTable`, `CPLnames`, the five sizes, `CPLinfo` | constants | | |

Not statics of the device, and read only:

- `errMsg`, a global of the simulator, is set by `ReadCpL()` to a
  block of the table: "Not Changed", 3.
- The fields `cplines` and `cplines2` of an instance, and with KLU its
  fourteen `...Binding` vectors, are in the table and keep their
  addresses from an unsetup to the next setup, which writes them. No
  function of the device reads them in between (`CPLask()` reads the
  names, the dimension and the length). At a delete the instance goes
  with them.

### Tests

| test | what it holds | on the build of `b5fa40d63` |
| --- | --- | --- |
| `tests/regression/pipeserver/serve-reset-cpl-loop.srv` (driver `check_server.sh`) | criterion 2: the deck by `circbyline`, `tran 0.1n 5n`, then five rounds of `reset`, `endreply`, `tran 0.1n 5n`, `endreply`, with nothing in between. Behind each round a line with `$sim_status`, the rows, the peak, and how far the instants and the voltage at the far end are off the first run (0) | fails in every run made. Through the driver from a scratch folder, 6 runs: `FAILED status: expected 0, got 134` (`free(): invalid pointer`) five times and `got 139` once, at the third `reset`; the answers of the two rounds before it are those of the reference. By `make check` in the build directory with the staged binary named on the command line of make, 3 runs: `got 139`, in the `tran` behind the second `reset` |
| `tests/regression/misc/reset-cpl-loop.cir` (driver `check.sh`) | criterion 2 in a batch run: a `tran` line, then eight rounds of `reset` and the line with nothing in between; the plot of each round has the rows of the first, bit for bit | fails in every run made, by the lines `INFO` that are missing: the driver does not look at the status, and what a process has printed and not yet written out goes with it. Through the driver from a scratch folder, 3 runs: the lines from round 2 on are missing (`free(): invalid pointer` twice, a segmentation fault once); with unbuffered output the run ends in the third `reset`, status 134, 3 of 3. By `make check` in the build directory with the staged binary, 3 runs: the lines of rounds 7 and 8 and `INFO: success` are missing, with a segmentation fault. The comment lines of the deck move the place: with two earlier wordings of them the run ended in the third `reset`, and at `quit` behind the eighth round |
| `tests/regression/misc/reset-cpl.cir` (driver `check.sh`) | criteria 3 and 4: a `tran` line, then five rounds of `reset`, 16 vectors of 35 zeros, and the line, the last round behind `option klu`. In each round the 16 vectors are zeros behind the line, and the plot has the rows of the first one, bit for bit (for KLU as many rows and the peak to 1 uV) | fails, ten runs of ten: in each round `ERROR: ...: 15 of the 16 vectors of zeros that were made in front of the run are zeros behind it`, then `ERROR: 5 checks failed`. The five lines on the rows pass there: controls |
| `tests/regression/pipeserver/serve-reset-cpl.srv` (driver `check_server.sh`) | the same in a pipe server: the deck by `circbyline`, `tran`, `reset`, vectors, `tran`; then `remcirc`, a new deck with 100 Ohm at the far end, vectors, `tran`. The line of `endreply` behind each, `$sim_status`, the rows, the peak, and the count of vectors that are zeros | fails, ten runs of ten: `vectors that are zeros 15 of 16` behind `reset` and behind the new deck. Everything else passes there: the status lines, 2419 rows, the peaks 0.804166 V and 0.669575 V |

The two tests with vectors ran to their last line on the build before
in every run, and so never came to the end that the loop tests hold:
the vectors take the freed blocks before the record of a circuit can
(read). The references of the two tests with vectors were written
before the change. Those of the two loop tests were written by hand
before either test was run, from the numbers that were known for the
deck (615 rows, 0.804166 V, and the lines `CPL GC ...`), and the build
before agrees with them up to where it ends. All four hold the lines
`CPL GC ...` with their numbers (160 entries for every circuit that is
deleted; the server tests also `allocated 532 times, freed 372
times`). Each `.out` is hidden by `tests/.gitignore`.

**Can a test of `make check` fail for the fault without valgrind?**
Yes, in two ways, and each only as far as the C library hands a freed
block out again for the next request of its size. glibc does.

- **Through the end of the process**, the two loop tests: where the
  record of a circuit is handed a block of the tree, and the next
  setup writes into it or follows it. That happened in each of the 52
  plain runs of a loop of `reset` and `tran` that were made on the
  build before, but not at one place:
  - in the third `reset`, 21 runs: the commands on the standard input
    of `ngspice -p` (3), a pipe server by hand (3) and the server test
    through the driver from a scratch folder (6), and with unbuffered
    output a batch deck with five rounds (3), the batch test (3) and
    the batch test with an earlier wording of its comment lines (3);
  - in the `tran` behind the second `reset`, status 139, 3 runs: the
    server test by `make check`;
  - behind the sixth round or later, with a segmentation fault, 3
    runs: the batch test by `make check` (buffered: the lines of
    rounds 7 and 8 and `INFO: success` are missing);
  - at `quit` behind the eighth round, 6 runs: the batch test with a
    second earlier wording of its comment lines, from a scratch folder
    (3 with unbuffered output; 3 through the driver, where the lines
    of round 8 and `INFO: success` were missing);
  - 19 batch runs with buffered output ended early at a place that
    the lost output does not show (through the driver, by `make
    check`, by hand).

  The runs that ended at `quit` show how little is certain: there the
  loop itself lived, and the test failed by two lines that were not
  yet written out. A surrounding in which the build before lives
  through five or eight rounds and through `quit` is possible, and
  both loop tests pass there.
- **Through the vectors**, `reset-cpl.cir` and `serve-reset-cpl.srv`:
  ten runs of ten fail on the build before.

A library that does not hand a freed block out again leaves all four
passing on a build with the fault; none can fail on a build without
it. The reads of freed memory alone change no output: valgrind tells,
and no test of `make check` runs under it. Under valgrind no freed
block is handed out again: the build before then lives through every
round of all four tests and passes their checks on rows and vectors,
with its 32 reports. What tells there, in the two loop tests, is the
number of blocks of the later circuits in the lines `CPL GC ...`
(`152 entries` for 160, `allocated 524 times` for 532).

The part that sets `node_tab` and the work space to NULL is held by no
test: nothing reads those pointers before they are written again.

### valgrind, before and after

valgrind 3.26, `-q --error-limit=no --num-callers=16`, on the
executables as they are built: "before" the staged build of
`b5fa40d63`, "after" the build of this change. A report is counted
once per place in the code. `Invalid free`: none in any of these runs.

| deck | `Invalid read`, `Invalid write` before | after |
| --- | --- | --- |
| the deck of the summary | 24, 8 | 0, 0 |
| `tests/regression/misc/tran-cards-cpl.cir` | 24, 8 | 0, 0 |
| `tran-cards-txl.cir`, `tran-cards-lines-optran.cir`, `tran-lines-tra.cir` | 0, 0 each | 0, 0 each |
| `reset-cpl.cir` | 24, 8 | 0, 0 |
| `serve-reset-cpl.srv` | 24, 8 | 0, 0 |
| `reset-cpl-loop.cir` | 24, 8 | 0, 0 |
| `serve-reset-cpl-loop.srv` | 24, 8 | 0, 0 |
| `examples/TransmissionLines/cpl2_2_line.sp`, its `tran` line, `reset`, the line again | 24, 8 | 0, 0 |
| `cpl_ibm1.sp` the same (six coupled lines between ECL drivers) | 26, 8 | 0, 0 |
| `cpl_ibm3.sp` the same (two instances with a node in common) | 26, 8 | 0, 0 |

Under valgrind the table of the second circuit has, before and after:
152 and 160 entries (the summary), 162 and 170 (`cpl2_2_line.sp`),
1705 and 1729 (`cpl_ibm1.sp`), 784 and 806 (`cpl_ibm3.sp`). The
second number is the one of a plain run on both builds.

### One circuit, no `reset`

The staged build of `b5fa40d63` against the new one, 22 runs: the
standard output without the lines `Run:` and the lines of times and
of memory, the standard error, the status, and every rawfile without
its date.

- the deck of the summary with one `.tran` card and with three, in
  batch into a rawfile, with Sparse and with `.options klu`; two
  instances in a row with two models, one card and three;
- the deck with two `tran` lines, an `op` and a `tran 0.05n 30n`, four
  rawfiles, with Sparse and with `option klu`;
- the eight decks `cpl*.sp` of `examples/TransmissionLines` and the six
  decks of `tests/transmission`, as they stand.

The status (0 in all), the standard error and the 20 rawfiles are the
same in all 22, and the standard output in 21. In `cpl_ibm1a.sp` one
empty line stands at another place: it belongs to a line of progress
(`Reference value : ...`), which the clock places; without the empty
lines the two outputs are the same.

### Run on the new build

`tests/regression/misc` 64 (62 and the two new ones), `pipeserver` 17
(15 and the two new ones), `exitstatus` 70, `opserver` 9, `features`
33, `infotimes` 25, `temper` 16, `tests/xspice/digital` 10,
`tests/osdi` 145, `tests/lint` 2, all PASS; `tests/regression/pipe`
109 PASS and the one FAIL that is known (`resource-keyword-case.cmd`).
`misc` and `pipeserver` were run again when the two loop tests had
been added, on the same executable; the others before that. The whole
suite was not run here.

## Not Changed

Each was run on the build of `b5fa40d63` and on the new one, with the
same result on both, unless it says "read". valgrind as above (with
`--num-callers=14`), on copies of the two builds linked with their
symbols, the commands on the standard input of `ngspice -p`; "a" is
the deck of the summary without its `.control` section, "b" the same
with 100 Ohm for `r2`, each run with `tran 0.1n 5n`.

Where a plain run ends the process, the status and the place are
given, which were the same in every run of a sequence. The text that
the C library prints in front of it is not: it changes with the
executable, the folder and the commands between the runs. For the
second and the fourth sequence of the table of 1, `free(): invalid
size`, `double free or corruption (out)`, `double free or corruption
(!prev)` and `free(): invalid pointer` were seen.

1. **Two circuits with `cpl` lines in one process.** The table, the
   pool and the tree are one per process, and `CPLsetup()` begins with
   `mem_init()`, which makes a new table and leaves the one that is
   there, with every block it holds. From then on the table holds the
   blocks of the circuit that was set up last, and `mem_delete()`
   frees those, whichever circuit calls it.

   | sequence | valgrind: `Invalid read`, `write`, `free` | plain run |
   | --- | --- | --- |
   | `source a`, `tran`, `source b`, `tran`, `tran` (a new deck while the first is loaded, and only the new one is run: what the tests of `tests/regression/pipeserver` do with `circbyline`) | 0, 0, 0 | status 0, the rows of each |
   | the same, then `setcirc 2`, `tran`, `setcirc 1`, `tran` (a second run of each) | 16, 8, 24 | status 134, in the run of b that follows the second run of a |
   | `source a`, `tran`, `source b`, `tran`, `remcirc`, `setcirc 1`, `tran` (the second removed, the first run) | 0, 0, 0 | status 0 |
   | `source a`, `tran`, `source b`, `tran`, `setcirc 2`, `remcirc`, `setcirc 1`, `tran` (the first removed, the second run) | 16, 8, 24 | status 134, in the run of b behind the `remcirc` |
   | `source a`, `tran`, `remcirc`, `source b`, `tran` (the first removed before the second is sent) | 24, 8, 0 before; 0, 0, 0 now | status 0: cured, and held by `serve-reset-cpl.srv` |

   The 24 invalid frees are those of `CPLunsetup()`, which frees the
   vectors of its instances one by one: they went with the table when
   the other circuit ended its setup or was deleted. In the first row
   nothing is freed too early, but the lines of b find the names of a
   in the tree and go on with its node structures and with points of
   its pool (120 entries at the unsetup of b for the 130 of a new
   circuit), and the first table is never freed.

   A cure needs a table, a pool and a tree for each circuit (kept
   behind the model or the instances) in place of the statics, so that
   an unsetup or a delete frees what belongs to its own circuit: the
   memory handling of the device made anew, which this change was not
   to do.
2. **A circuit that is deleted before it was ever set up, while
   another one is set up.** `CPLDelete()` calls `mem_delete()` for an
   instance that has no block, and the table is that of the other
   circuit. A `reset` that fails does this: it builds the new circuit
   beside the old one and deletes it again. The deck a with the
   transistor and the four bins of
   `tests/regression/opserver/reset-keeps-circuit.cir` added; `tran`,
   `alterparam pl=30`, `reset` (answers `Error: reset failed, the
   circuit is as it was before the reset.`), `tran`: valgrind 16, 8,
   24, and the frees of `CPLunsetup()` are of blocks that `mem_delete`
   called by `CPLDelete` called by `CKTdestroy` has freed, from
   `inp_dodeck_failed()` under `inp_reset()`; a plain run ends with
   status 134 in the second `tran`. The same for a deck with `cpl`
   lines that is sent and removed without a run while another is set
   up (`source a`, `tran`, `source b`, `remcirc`, `tran`): a plain run
   ends with status 134 in the second `tran`, and valgrind, here on
   the executables as they are built, has 16, 8, 24. A deck that is
   refused before a circuit is built (`unknown subckt`) deletes no
   instance: run, 0 reports, status 0, the rows of a.
   A cure needs `CPLDelete()` to leave the table alone for an instance
   that no setup has seen; for an instance that was set up before
   another circuit it needs the cure of 1.
   The part that concerns a circuit no setup has seen was resolved later, by issue 0132.
3. **The error text of a line whose delay is below the maximum
   step.** `ReadCpL()` makes the text `tau of coupled lines is larger
   than max time step` as a block of the table and sets the global
   `errMsg` of the simulator to it; `mem_delete()` frees the block and
   `errMsg` keeps the address. The delay is compared in ps with a step
   in seconds, so for the lines of the summary it takes a maximum step
   of more than 9 s that an analysis has left: that deck with `tran
   1e-13 5e-12 0 10` (which is aborted, `Timestep too small`), `op`,
   `quit`.
   valgrind: one `Invalid free`, in `com_quit` (`tfree(errMsg)`), of a
   block of 50 bytes that `mem_delete` called by `CPLDelete` has freed;
   a plain run ends with `free(): double free detected in tcache 2`,
   status 134.
   A cure needs the text not to be entered in the table, as the
   simulator frees what `errMsg` points to.
4. The shared library was not built: no tree is configured for it.
