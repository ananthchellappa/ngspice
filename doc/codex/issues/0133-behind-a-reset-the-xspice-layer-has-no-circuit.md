# Issue: Behind a `reset` the XSPICE Layer Has No Circuit

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`19ab6195e`: `inp_remove_circ()` and the guard of a load
(`load_guard`, `load_guard_restore()`) in `src/frontend/inp.c`, and
`EVTdiscard()` in `src/xspice/evt/evtprint.c`.

| | defect | state |
| --- | --- | --- |
| 1 | `ngspice -b -r <file> <deck>` with a `reset` in the control section of the deck ends with a segmentation fault, status 139, and no rawfile. Any deck, also one without an XSPICE instance | fixed |
| 2 | Behind a `reset`, `edisplay`, `eprint` and `eprvcd` answer `Error: no circuit loaded.`, and an `esave` is lost: the next run keeps the events of every node | fixed |
| 3 | Behind a `reset` that fails, and behind a deck that a pipe server refuses while a circuit is loaded, the same as 1 and 2, with the circuit that stays loaded | fixed |
| 4 | Behind a `reset` that fails or a deck that is refused, `.options autopartial` of the circuit that stays is off: its next run is another run (0.24 off in the circuit of the test, in volts) | fixed |
| 5 | A run with event-driven code models that is stopped, a `reset` that fails, `resume`: a segmentation fault in the code model, status 139 | fixed |
| 6 | `remcirc` as the last command of the control section of a `-b -r` run: a segmentation fault, status 139, where the run has to say that no circuit is loaded | fixed |
| 7 | Two circuits loaded, `remcirc` of one of them: the layer has no circuit, `edisplay` answers `Error: no circuit loaded.` | not changed, see "Not Changed", 1 |
| 8 | Behind `setcirc` the layer still has the circuit that was built or run last | not changed, see "Not Changed", 2 |

1 to 5 are this branch's own: its `reset` builds the new circuit before
it frees the old one (`inp_reset()`, since commit `d45a63824`), and the
promise that a `reset` that fails leaves the circuit is this branch's
(`tests/regression/opserver/reset-keeps-circuit.cir`,
`doc/claude/specs/pipe-server.md`). The build of branch `ver_54` has 1
(run by the main session: status 139).

Upstream ngspice 45.2 (`/usr/bin/ngspice`, run): it has neither 1 nor
2, its `reset` frees the old circuit first; `rcreset.cir` below with
`-b -n -r` ends with status 0 and a rawfile, and `edisplay` behind a
`reset` lists the event nodes with 0 events. It does not have 6: with
`remcirc` as the last command it prints `Error: there aren't any
circuits loaded.` and ends with status 1. It has 7, word for word.
Its `main()` does not call `EVTdiscard()` yet: that call came with
commit `82c91abea` of 2026-04-01 ("Discard all XSPICE event data when
using -b -r"), which is in this tree and in upstream's later line.
A build of upstream with that commit follows a null pointer in 6 as
this branch did (read, not run: there is no such build on the
machine).

Nothing was sent upstream.

## Summary

```
rc with a reset in the control section
v1 in 0 pulse(0 1 1n 0.1n 0.1n 3n 10n)
r1 in out 1k
c1 out 0 1p
.tran 0.1n 5n
.control
set num_threads=1
tran 0.1n 5n
reset
tran 0.1n 5n
echo "CONTROL-DONE"
.endc
.end
```

`ngspice -b -n -r x.raw rcreset.cir` on the build of `19ab6195e`:
status 139 and no rawfile. Without `-r` the same deck ends with status
0. With `quit` behind the `reset` and `-r` it ends with status 0 too:
the run of the cards behind the control section is not reached.

```
event nodes behind a reset
v1 in 0 pulse(0 1 1n 0.1n 0.1n 3n 10n)
r1 in 0 1k
a1 [in] [din] adc
a2 din dout inv
a3 [dout] [out] dac
r2 out 0 1k
.model adc adc_bridge(in_low=0.3 in_high=0.7)
.model inv d_inverter(rise_delay=0.1n fall_delay=0.1n)
.model dac dac_bridge(out_low=0 out_high=1)
.control
set num_threads=1
tran 0.1n 5n
edisplay
reset
edisplay
esave din
tran 0.1n 5n
edisplay
quit
.endc
.end
```

The first `edisplay` lists `din` and `dout` with 3 events each. The
second, behind the `reset`, printed `Error: no circuit loaded.` and no
node; `esave din` printed the same line and saved nothing, so the third
listed 3 events at `dout` where 1 is right, the value of the operating
point, which is always kept.

All of it was measured on the staged binary of `19ab6195e`
(sha256 `b2397356...`), on the new build and on upstream 45.2:

| sequence | build of `19ab6195e` | upstream 45.2 | new build |
| --- | --- | --- | --- |
| `rcreset.cir`, `-b -n -r` | status 139, no file | status 0, the file | status 0, the file (2601 bytes) |
| a deck with event nodes, `tran`, `reset`, no analysis behind it, `-r` | status 139 | status 0 | status 0 |
| `edisplay` behind a `reset` | `Error: no circuit loaded.` | the two nodes, 0 events | the two nodes, 0 events |
| `eprint`, `eprvcd` behind a `reset` | `Error: no circuit loaded.` | `ERROR - No node data: simulation not yet run?` | as upstream |
| `esave din` behind a `reset`, `tran`, `edisplay` | `din` 3, `dout` 3 | `din` 3, `dout` 1 | `din` 3, `dout` 1 |
| `tran`, `alterparam` to a length without a bin, `reset` (fails), `edisplay` | `Error: no circuit loaded.` | the nodes of a circuit that is not parsed, 0 events: its `reset` has removed the circuit | the nodes of the circuit that stays, 3 events each, in the plot `tran1`; `eprint` prints their values |
| the same, then the end of a `-b -r` run | status 139, no file | status 1, `Error: circuit not parsed.` | status 0, the file with the run of the circuit that stays |
| a pipe server: `tran`, a second deck that cannot be built, `edisplay` | no list, `Error: no circuit loaded.` | no pipe server | the nodes of the circuit that stays, 3 events each |
| `.options autopartial`, `tran`, a `reset` that fails, `tran` | the second run takes 815 iterations where the first took 493, and is 0.244214 off it (the largest differences of the time and of two node voltages, added) | not comparable | 493 and 493 iterations, off by 0 |
| `stop after 40`, `tran`, a `reset` that fails, `resume`, with event-driven code models | status 139 | not comparable | the 342 rows of the run that was stopped and resumed with nothing in between, off by 0 |
| `remcirc` as the last command, `-r` | status 139 | status 1, `Error: there aren't any circuits loaded.` | as upstream |
| two decks, `remcirc` of the current one, `edisplay` | `Error: no circuit loaded.` | the same | the same |
| the same, then the end of a `-b -r` run | status 139 | status 0, the file | status 0, the file |

## Impact

1. A schematic editor starts a simulation as `ngspice -b -r "$n.raw"
   "$N"`. A control section with a `reset` and no `quit` ended there
   with status 139 and no rawfile, on every deck. A deck that writes
   its results itself and is started with `-b` alone was not hit.
2. Whoever looks at event nodes behind a `reset`, or chooses with
   `esave` which of them the next run keeps: the answer was that no
   circuit is loaded, and the choice was lost without a word that names
   it.
3. A program that keeps one ngspice running and sends `alterparam` and
   `reset`, or decks, some of which cannot be built: behind such a
   `reset` or deck the circuit that stayed had lost its event nodes for
   the commands, its option `autopartial`, and the kind of its stopped
   run. The answer was `Error: reset failed, the circuit is as it was
   before the reset.`, and it was not: a run of a circuit with a code
   model that leaves its partial derivatives to the option had other
   values, and a `resume` ended the process.

## Root Cause

The XSPICE layer keeps what it needs of the circuit in use in one
global, `g_mif_info` (`src/xspice/mif/mif.c`): the circuit itself
(`ckt`), the kind of the analysis that is going on (`circuit.anal_type`),
the flags of the first call, the instance and the message of the code
model that is being called, the dynamic breakpoints, and the option
`autopartial` (`auto_partial.global`).

`CKTinit()` (`src/spicelib/devices/cktinit.c:126-134`) writes eight of
its members for the circuit that it makes: `circuit.init` and
`circuit.anal_init` TRUE, `circuit.anal_type` MIF_DC, `instance` NULL,
`ckt` the new circuit, `errmsg` NULL, `auto_partial.global` and
`auto_partial.local` FALSE. `CKTdestroy()`
(`src/spicelib/analysis/cktdest.c:137`) ends with
`g_mif_info.ckt = NULL;`, whichever circuit it frees.

Upstream's `reset` frees the old circuit and builds the new one after
it, so the global ends as `CKTinit()` wrote it. `inp_reset()` of this
branch builds the new circuit beside the old one, under the guard of a
load, and then:

- when the build went through, `inp_remove_circ()` frees the old
  circuit: `ckt` ends as NULL, with the new circuit loaded;
- when the build failed, `inp_dodeck_failed()` frees the new circuit:
  `ckt` ends as NULL, and the other seven members are those of the
  circuit that could not be built, with the old circuit loaded. The
  same for a deck that a pipe server refuses and for a stored deck that
  `loaddeck` cannot build.

Who reads what, before anything writes it again:

- `ckt`: `EVTdiscard()` (`evtprint.c`), which `main()` calls in front
  of the run of a `-b -r` batch (`src/main.c:1707`), without a test:
  the segmentation fault of 1, 3 and 6. `EVTdisplay()`, `EVTprint()`,
  `EVTprintvcd()`, `EVTsave()` and `get_index()` test it and print
  `Error: no circuit loaded.`: 2. `Evt_Parse_Node()` and
  `EVTfindvec()` (`evtplot.c`) test it and find no vector. An analysis
  writes it before a code model is called (`mifload.c:224`,
  `evtload.c:160`, `mifnoise.c:423`), which is why a `tran` behind the
  `reset` hid all of it.
- `circuit.anal_type`: `DCtran()` writes it where a run begins
  (`dctran.c:553`, `:681`) and not where one goes on behind a stop
  (`goto resume`, `:766`). `EVTload()` reads it (`evtload.c:128`,
  `:174`): with MIF_DC in place of MIF_TRAN it makes no new state for
  the instance, and the code model wrote through a null pointer: 5.
  `tf`, `pz` and `disto` do not write it either (read).
- `auto_partial.global`: `CKTsetOpt()` writes it when the options of a
  deck are applied, at the end of `inp_dodeck()`, which a build that
  fails does not reach. `MIFload()` reads it at every call of an analog
  code model (`mifload.c:460`): 4.
- `circuit.init`, `instance`, `auto_partial.local`: written by
  `MIFload()` and `EVTload()` for each instance in front of its call
  (`mifload.c:247-255`, `:450`, `evtload.c:161-167`); nothing reads
  them before (read).
- `circuit.anal_init`: `MIFload()` sets it in every call that is not a
  later iteration of a point (`mifload.c:179`), and the first call
  behind a `resume` is the first iteration of a point; an analysis that
  begins writes it (read).
- `errmsg`: read behind the call of a code model, to print it with
  `noisyxspice`; a message that was waiting is lost (read).

The proving runs, on a copy of the build linked with its symbols, under
gdb with a watchpoint on `g_mif_info.ckt`, deck `rcreset.cir` with
`-b -n -r`:

```
Old value = 0                    New value = <first circuit>
CKTinit <- if_inpdeck <- inp_dodeck <- inp_spsource <- main
Old value = <first circuit>      New value = <new circuit>
CKTinit <- if_inpdeck <- inp_dodeck <- inp_spsource <- inp_reset
Old value = <new circuit>        New value = 0
CKTdestroy <- if_cktfree <- com_remcirc <- inp_reset <- com_rset
Program received signal SIGSEGV, Segmentation fault.
EVTdiscard <- main
```

valgrind on the same run: one `Invalid read of size 8` at
`EVTdiscard <- main`, address 0x328. With a watchpoint on
`auto_partial.global`, a deck with `.options autopartial` and a `reset`
that fails: 0 to 1 in `CKTsetOpt <- if_option <- inp_dodeck` at the
load, 1 to 0 in `CKTinit <- if_inpdeck <- inp_dodeck <- inp_spsource
<- inp_reset`, and nothing behind it. The stopped run: one `Invalid
write of size 4` at `cm_adc_bridge <- EVTload_with_event <-
EVTcall_hybrids <- DCtran <- CKTdoJob <- if_run <- com_resume`,
address 0.

## Acceptance Criteria

1. `ngspice -b -r <file> <deck>` with a `reset` in the control section
   ends with status 0 and writes the file of the run of the cards, with
   Sparse and with KLU (`.options klu` in the deck: status 139 before,
   0 and the file now).
2. Behind a `reset` that goes through, the commands of the event nodes
   work on the new circuit, as upstream's do.
3. Behind a `reset` that fails, and behind a deck that is refused while
   a circuit is loaded, the XSPICE layer is as it was before: the
   commands of the event nodes work on the circuit that stays, with the
   events that it has; its next run is the run that it was; a run of it
   that was stopped goes on with the rows and the values that it has
   without the `reset`; and a `-b -r` run ends with the run of that
   circuit.
4. `EVTdiscard()` with no circuit does nothing.
5. A deck without a `reset` prints and writes what it printed and
   wrote, byte for byte; no reference of a test is changed.
6. No new command, option, variable or feature line; nothing of how a
   circuit is built or freed otherwise.
7. No report of valgrind for these sequences.

## Resolution

Three places: 39 lines added to `src/frontend/inp.c`, 4 of them in
place of old ones (three comment lines and the initialiser of the
guard), and 8 added to `src/xspice/evt/evtprint.c` in place of the one
line that `EVTdiscard()` was.

**A `reset` that goes through.** `inp_remove_circ()` is the function
that removes a circuit that is not the current one and leaves the
current one current ('setcirc' to the victim, 'remcirc', 'setcirc'
back). It now leaves the circuit of the XSPICE layer too:

```c
#ifdef XSPICE
    named = g_mif_info.ckt;
    gone = victim->ci_ckt;
#endif
    ...
    com_remcirc(NULL);

#ifdef XSPICE
    if (named != gone)
        g_mif_info.ckt = named;
#endif
```

The layer named the new circuit, which `CKTinit()` had given it;
`CKTdestroy()` of the old one took it away; it names it again. The
other members are those that `CKTinit()` and the options of the new
deck wrote, as behind upstream's `reset`.

**A load that fails.** The guard of a load keeps what the layer held
when the load began, and gives it back where it gives back the models,
the saves and the parameters of the circuit that stays:

```c
static struct load_guard_t {
    bool active;            /* a guarded load is going on */
    struct circ *prev;      /* the current circuit when it began */
#ifdef XSPICE
    Mif_Info_t mif;         /* what the XSPICE layer held when it began */
#endif
} load_guard = { .active = FALSE, .prev = NULL };
```

`inp_spsource()` copies `g_mif_info` into it where it sets
`load_guard.active`, and `load_guard_restore()` copies it back. That
function is called on each of the three ways out of a guarded load that
fails: from `inp_dodeck_failed()`, behind the free of the new circuit;
where the expansion of the subcircuits fails, in front of any
`CKTinit()`; and from `inp_load_recover()`, where a jump has left the
load and the new circuit is not freed. So a `reset` that fails, a deck
that a pipe server refuses and a stored deck that `loaddeck` cannot
build all leave the layer as it was. The whole structure is kept and
not the three members that were found to matter: "as it was" then needs
no list that a later member could be missing from. The copy is taken
anew at each guarded load and read only when that load fails, so it is
never read stale. The initialiser names its members, because a third
one without a value would be a new warning of `-Wextra`.

**No circuit.**

```c
void EVTdiscard(void)
{
    if (g_mif_info.ckt)
        set_all(g_mif_info.ckt, MIF_FALSE);
}
```

Behind a `remcirc` the layer rightly names no circuit, and `main()`
comes here all the same. The run that follows says `Error: there
aren't any circuits loaded.` and ends with status 1, as upstream 45.2
does.

**Why not in `CKTdestroy()`.** The form that was expected, and that
was built and tested first, was two lines there: NULL only where the
layer names the circuit that is freed. It cures 1 and 2 as well, and it
changes what a deck without a `reset` prints: two decks loaded,
`setcirc 2`, `remcirc`, `edisplay` listed the nodes of the circuit that
stays, where the build before and upstream 45.2 print `Error: no
circuit loaded.` (run on all three). That is criterion 5, so the line
went to the one place of this branch that frees a circuit beside the
current one. `src/spicelib/analysis/cktdest.c` is not changed.

**`inp.c` and `SIMULATOR`.** The objects of `src/frontend` are compiled
without `-DSIMULATOR`, and `SHARED_MODULE` is not defined in this
build, so a block under `#if defined(XSPICE) && (defined(SIMULATOR) ||
defined(SHARED_MODULE))` is not in the ngspice binary (`nm` of
`inp.o` and `runcoms2.o`: no `EVTunsetup`). The new blocks are under
`#ifdef XSPICE`, as the use of `g_mif_info` in
`src/frontend/spiceif.c` is, which `inp.c` already needs for
`if_inpdeck()` and `if_cktfree()`.

### Tests

Each reference was written by hand before the source was changed, from
the decks and from the parts of them that the build before runs
rightly, and each test was run on that build through its driver first
(the staged binary named in `TESTS_ENVIRONMENT`).

| test | on the build of `19ab6195e` |
| --- | --- |
| `tests/regression/exitstatus/reset-rawfile.cir` (`-r`, a `reset` that goes through) | FAILED: signal (139, SIGSEGV), status, files (no rawfile) |
| `tests/regression/exitstatus/reset-fails-rawfile.cir` (`-r`, a `reset` that fails) | FAILED: signal, status, files |
| `tests/regression/exitstatus/remcirc-rawfile.cir` (`-r`, `remcirc` last) | FAILED: signal, status, err, files |
| `tests/regression/exitstatus/reset-rawfile-plain.cir` (the deck without the `reset`) | PASS: the control |
| `tests/xspice/digital/reset-event-nodes.cir` | FAIL: no list behind the `reset`, 3 events at `dout` where 1 is right behind `esave din`, no list behind the `reset` that failed |
| `tests/regression/pipeserver/serve-reset-fails-event.srv` | FAILED status (139) and stdout: no list behind the refused deck, the run behind it 0.244214 off the first, no list behind the `reset` that failed, no answer to `resume` |

The rawfile tests assert the status, the standard error, the lines of
the control section and the plot and the values of the file: a divider
of two equal resistors swept over 0, 1 and 2 V, so 0.5 V and -0.5 mA
and -1 mA are known; and for the `reset` that fails the length 0.5 um
of the transistor of the circuit that stays.

`tests/xspice/digital` is the directory whose driver loads the code
models (`ngspice_scripts=.`, the `spinit` that configure writes there
with `codemodel .../digital.cm`), and it runs every deck with
`-r foobaz`. `tests/regression/pipeserver` uses `tests/bin/spinit`,
which loads none, so `serve-reset-fails-event.srv` loads `analog.cm`
and `digital.cm` from the build tree itself, three levels up, as
`tests/regression/pipe/resume-destroyed-iplot.cmd` does; its
`Makefile.am` names the test under `XSPICE_WANTED`.

The analog code model of that test is `multi_input_pwl`, with one
input that decides, in a loop with a divider. It assigns no partial
derivative, so `.options autopartial` is what gives the solver one,
and the run without the option is another run. The code models that
assign their own derivatives overwrite those of the option in the last
call that `MIFauto_partial()` makes (`mifload.c:900-908`): `mult` and
`sine` in such a loop have the same iterations and the same values
with the option and without it (run).

### valgrind, before and after

On copies of the two builds linked with their symbols (the objects of
the tree, the link line without `-s`, into a scratch folder):

| run | before: status; invalid reads, writes, frees | after |
| --- | --- | --- |
| `rcreset.cir`, `-b -n -r` | 139; 1, 0, 0 | 0; 0, 0, 0 |
| the deck with event nodes, `tran`, `reset`, `-r` | 139; 1, 0, 0 | 0; 0, 0, 0 |
| a `reset` that fails, `edisplay`, `eprint`, the end of the `-r` run | 139; 1, 0, 0 | 0; 0, 0, 0 |
| `stop after 40`, `tran`, a `reset` that fails, `resume` | 139; 0, 1, 0 | 0; 0, 0, 0 |

Under gdb with the two watchpoints, on the new copy: `rcreset.cir` has
one write more, `0 -> <new circuit>` in `inp_reset` behind the
`CKTdestroy`, and ends normally; the `reset` that fails has `1 -> 0`
in `CKTinit` for the option and `<new circuit> -> 0` in `CKTdestroy <-
if_cktfree <- inp_dodeck_failed`, and then `0 -> 1` and `0 -> <old
circuit>` in `load_guard_restore`.

### Decks without a `reset`

On the build before and on the new one, the standard output without
the `Run:` lines and the lines of times and memory, the standard
error, the status and every file written (a rawfile without its `Date`
line, a VCD file without its `$date` line) are the same bytes for: the
RC deck without the `reset` with `-b` and with `-b -r`;
`d_source.cir` and `d_state.cir` of `tests/xspice/digital` with `-r`;
`tests/regression/misc/tran-cards-cpl.cir`; two decks loaded and
`remcirc` of the one or of the other; and a deck in the shape that a
program writes, `foreach`, `alterparam`, `reset`, `op`, `write`,
`echo` and no `quit`, started with `-b` (three rawfiles).

### The shared library

Read, not run: no tree is configured `--with-ngshared`.
`ngSpice_Reset()` (`totalreset()`, `src/sharedspice.c`) removes every
circuit with `com_remcirc()`, so `g_mif_info.ckt` is NULL behind it,
before the change and after it; the other members are as the last
analysis or the last `CKTinit()` left them, among them an `instance`
that points at an instance that is freed and an `auto_partial.global`
that stays set, and the next `CKTinit()` writes them anew. None of the
three places is on that path. The copy in `load_guard` is static data
that `inp_load_reset()` does not clear: behind `ngSpice_Reset()` it
may hold the address of a circuit that is freed, and it is not read
before the next guarded load has written it.

### Run on the new build

Through the drivers, `make -k check` of each directory:
`tests/regression/exitstatus` 74 (70 and the four new ones),
`tests/xspice/digital` 11 (10 and the new one),
`tests/regression/pipeserver` 23 (22 and the new one), `opserver` 10,
`misc` 64, `infotimes` 25, `runlog` 23, `features` 33, `temper` 16,
`rng` 22, `stb` 59, `model` 14, `case` 130, `casedist` 44, `probe` 14,
`tests/xspice/analog` 4, `case` 21, `casedist` 18, `tests/osdi` 145,
`tests/lint` 2, all PASS; `tests/regression/pipe` 109 PASS and the one
FAIL that is known (`resource-keyword-case.cmd`). The whole suite was
not run here.

## Not Changed

Each was run on the build of `19ab6195e` and on the new one, with the
same result on both, unless it says "read".

1. **Two circuits loaded, `remcirc` of one of them.** `CKTdestroy()`
   takes the circuit of the layer away, whichever circuit it frees, so
   the layer names none although one is loaded, until an analysis calls
   a code model: `edisplay` answers `Error: no circuit loaded.`.
   Upstream 45.2 does the same (run). The end of a `-b -r` run there no
   longer faults: the event data is not switched off, and the run of
   the cards of the circuit that stays is made (status 0, the file).
   The cure is the two lines in `CKTdestroy()` named above, with what
   they change for a deck without a `reset`.
2. **`setcirc`.** Nothing tells the layer that another circuit is the
   current one: behind `setcirc` the commands of the event nodes work
   on the circuit that was built or run last, and the kind of the
   analysis and the option `autopartial` are those of that circuit
   (read). So a run with event-driven code models that is stopped, the
   load of a second deck that goes through, `setcirc` back to the
   first circuit and `resume` end ngspice with status 139: on the build
   before, on the new one and on upstream 45.2 (run on all three).
   There is no `reset` in that sequence. The cure would be the layer's
   data kept with each circuit, which is more than this issue.
3. **A deck that cannot be made into a circuit at all.** Where
   `if_inpdeck()` gives up behind `CKTinit()` (event nodes that fail
   their check, an error of `EVTinit()`), the circuit that it began is
   not freed and the layer names it; a deck without an error on a card
   then goes on as a circuit that is not parsed (read; upstream the
   same). Under the guard with an error on a card the layer is put
   back.
4. **`findvec_alle()`** (`src/frontend/vectors.c:322`) follows
   `g_mif_info.ckt` without a test. It is compiled only with
   `SIMULATOR`, which the objects of `src/frontend` do not have, so the
   ngspice binary has the variant that finds nothing: `print alle`
   behind a `reset` says that the vector is not available, on both
   builds and on upstream.
5. **The code models that assign their own derivatives** are not
   changed by `.options autopartial` at all, see "Tests"; that is as
   upstream has it (read).
6. **`safereset_version`** stays 1 and `ngspice --features` is
   unchanged: no line was added and none changed.
7. **`doc/claude/specs/pipe-server.md`** says nothing of event data
   behind a `reset`, and is not changed.
