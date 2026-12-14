# Issue: A Distortion Analysis With KLU Is "Singular", and an S-Parameter Analysis With Fewer Than Two Ports Ends ngspice

## Status

Two defects that were met on 2026-12-13 beside other work. Both are
old: the build of the commit before this one has them, and so has an
ngspice-45.2 of upstream.

| | defect | state on branch `ver_55`, 2026-12-13 |
| --- | --- | --- |
| 1 | With `option klu`, a distortion analysis ends with "doAnalyses: matrix is singular" on every circuit | Fixed: the analysis runs and has the values of Sparse |
| 2 | An S-parameter analysis of a circuit with no RF port, or with one, ends ngspice with the exit status 1 | Fixed: the analysis ends with an error, and ngspice goes on |

Upstream 45.2, on the decks of the summary:

1. `disto lin 1 1k 1k` ends ngspice with "Error: malloc: can't allocate
   -17179869152 bytes." and the exit status 1, with KLU and with
   Sparse. That is another defect, a sweep whose start and stop are one
   frequency, which this branch no longer has
   (`tests/regression/pipe/disto-one-frequency.cmd`). With a sweep over
   a range, `disto lin 3 1k 3k`, upstream has the defect of this issue:
   "doAnalyses: matrix is singular" and "disto simulation(s) aborted"
   with KLU, and two plots with Sparse.
2. The same two messages and the exit status 1, with no port and with
   one.

## Summary

### 1. `disto` with KLU

```
disto under klu
vin a0 0 dc 1 ac 1 distof1 1
vp a0 a1 dc 0
r1 a1 a 1k
r2 a 0 1k
c2 a 0 1n
.end
```

| `disto lin 1 1k 1k` | before the change | now |
| --- | --- | --- |
| `option klu` | "doAnalyses: matrix is singular", "disto simulation(s) aborted", no plot | two plots, `disto1` and `disto2`, one row each |
| `option sparse` | two plots, one row each | the same |

The circuit does not matter: a diode behind a resistor and a
transistor stage ended the same way, with the harmonics
(`disto dec 1 1k 100k`) and with the mixing products of two tones
(`disto dec 1 1k 100k 0.9`).

### 2. `sp` with fewer than two ports

```
one port
vin a 0 dc 0 ac 1 portnum 1 z0 50
r1 a 0 1k
.end
```

`sp lin 1 1k 1k`, then any command:

| | before the change | now |
| --- | --- | --- |
| one port | "Error: Only one RF Port is found, we need at least two!", "ERROR: fatal error in ngspice, exit(1)"; the process is gone with the exit status 1 | the first message, "doAnalyses: not found", "sp simulation(s) aborted"; no plot; the next command runs |
| no port (the source without `portnum`) | "Error: No RF Port is present, cannot run sp analysis", then the same | the first message, then the same |

With KLU and with Sparse alike: the analysis looks at the ports before
it does anything else.

## Impact

1. A user whose init file selects KLU has no distortion analysis at
   all. Nothing in the message says that the solver is the reason, and
   the circuit is not singular: the same deck runs behind
   `option sparse`.
2. A session loses its circuits and plots, and a program that keeps
   one ngspice running loses the process, for a deck that lacks a
   port: an error of the deck, of the kind that every other analysis
   reports and survives. In the pipe server the process ended as
   well, since a fatal error inside an analysis is not given up
   (`controlled_exit()`, `src/frontend/error.c`); it now answers
   "status=fail errors=1" and takes the next command.

## Root Cause

### 1.

KLU keeps two sets of values for the matrix of a circuit, real ones
(`KLUmatrixAx`) and complex ones (`KLUmatrixAxComplex`), and a device
loads through pointers that are bound to one of the two.
`CKTsetup()` binds them to the real ones
(`src/spicelib/analysis/cktsetup.c:411-413`, `DEVbindCSC`). An analysis
that solves a complex matrix has to bind them to the complex ones
(`DEVbindCSCComplex`) and back: `ACan()` does
(`src/spicelib/analysis/acan.c:224-239` and `:393-403`), and so do
`NOISEan()`, `SPan()` and the stability analysis.

`DISTOan()` (`src/spicelib/analysis/distoan.c`) had no line for KLU.
It finds the operating point, a real matrix, and then at every
frequency calls `CKTacLoad()` and `NIdIter()` (`:272` and `:291`
before the change). `CKTacLoad()` empties the complex values
(`SMPcClear()`, `src/maths/KLU/klusmp.c:471-484`) and calls the
devices, which loaded the real ones: a real part into its element, an
imaginary part into the element behind it. `NIdIter()`
(`src/maths/ni/niditer.c:44-52`) then factored the complex values,
which were all 0 (`SMPcReorder()`, `klusmp.c:709-759`). With
`set ngdebug` the build before the change says so:

```
Warning (Factor Complex): KLU Matrix is SINGULAR
  Numerical Rank: 0
  Singular Node: 5
doAnalyses: matrix is singular
```

A second thing has to be right for the analysis to run in every
place, and it was met when the first was repaired. The factors that
KLU keeps (`KLUmatrixNumeric`) are real or complex, and a matrix can be
factored anew into the factors of the one before
(`klu_refactor()`, `klu_z_refactor()`) only where both are of one kind.
`NIacFactor()` and `NIdIter()` make new complex factors when
`NIACSHOULDREORDER` is set, and otherwise factor anew into what is
there (`SMPcLUfac()`, `klusmp.c:540`). `NIreinit()` sets the flag once
per set-up of the circuit (`src/maths/ni/nireinit.c:51`), and the first
complex factorization takes it away. `CKTdoJob()` sets the circuit up
once for all the analyses of a run
(`src/spicelib/analysis/cktdojob.c:209-212`) and runs them in the order
of `analInfo[]` (`src/spicelib/analysis/analysis.c:37-62`): an ac
analysis stands ahead of a distortion analysis. So a deck with an
`.ac` card and a `.disto` card comes to the complex matrix of the
distortion analysis with the flag gone and with the real factors of
its operating point, and `klu_z_refactor()` writes complex factors
into the room of real ones (the factors are allocated with
`sizeof (Entry)` for a value, `src/maths/KLU/klu_factor.c:463` and
`:481`, and `Entry` is a double or a complex number,
`klu_version.h`). With the pointers bound and nothing more,
`run` on such a deck ended with a segmentation fault (exit status 139)
where it had said "matrix is singular" before. The stability analysis
sets the flag for this reason where it finds an operating point anew
inside its sweep (`src/spicelib/analysis/stban.c:877-882`, "the
operating point has left real factors behind: the complex ones are
made anew, not refreshed"). Ahead of its first frequency it does not
(`:842`), and the ac, noise and S-parameter analyses do not at all:
see "Also Met, Not Changed".

A third thing follows from the one set-up for all the analyses of a
run: the devices have to be bound back to the real values on every
way out of the loop over the frequencies, not only at its end. Every
step of the loop can fail, and one of them fails on an error of the
deck: a `.disto` card with the ratio of two tones
(`.disto dec 1 1k 100k 0.9`) on a circuit whose sources have a
`distof1` and no `distof2` ends at the first frequency with
"doAnalyses: No source with f2 distortion input" (`E_NOF2SRC`). The
next card of the run starts with its operating point on the circuit as
it was left. With the devices still bound to the complex values, that
operating point loads into them and factors the real ones. Tried, with
the devices bound back at the end of the loop only: a `.sens` card
behind such a `.disto` card ends with six lines "Warning: singular
matrix:  check node vcc#branch", "Error: The operating point could not
be simulated successfully." and "doAnalyses: SENS:  Timestep too
small", and leaves no plot. The build before the change, which bound
nothing, runs it behind its "matrix is singular". An analysis command
of its own is not met by this: it sets the circuit up anew.

### 2.

`SPan()` (`src/spicelib/analysis/span.c:387-397` before the change)
printed its message and called `controlled_exit(EXIT_BAD)` where the
circuit has no port and where it has one. Nothing is allocated or
switched by then but the `Ndata` of an analysis with the noise option:
the checks stand ahead of the operating point, of the plot and of the
lines for KLU.

## Acceptance Criteria

1. With `option klu` a distortion analysis runs and has the values of
   Sparse in every vector of every plot: on the deck of the summary, on
   a circuit with a diode and on one with a transistor, the harmonics
   and the mixing products, and behind an `.ac` card in the same run.
2. An operating point and an ac analysis behind a distortion analysis
   in the same session have the values that they have without it, with
   KLU and with Sparse.
3. A distortion analysis that ends inside its loop over the
   frequencies leaves the circuit as usable as one that comes to its
   end: a sensitivity analysis behind it in the same run has the
   values that it has without it, with KLU and with Sparse.
4. An `sp` on a circuit with no RF port or with one ends with its
   message and with the error that the front end reports. It leaves no
   plot, and ngspice runs the next command. With KLU and with Sparse.
5. An operating point and an ac analysis behind the refused `sp` have
   the values that they have without it.
6. The exit status of a batch run is what it is for any analysis that
   fails (`0069`): the rule is not changed.
7. No reference output of the suite moves.

## Resolution

### 1. Fixed: the analysis runs with KLU

`DISTOan()` has, in front of its loop over the frequencies, the lines
that `ACan()` has there: with KLU the devices are bound to the complex
values. And it sets `NIACSHOULDREORDER`, as the stability analysis
does, so that its first solution makes complex factors of its own
wherever the analysis stands in a run. Behind the loop, at the label
`endsweep:`, the devices are bound to the real values again; what
follows there works on the stored solutions. A step of the loop that
fails goes to that label in the place of returning, and the error is
returned behind the lines that bind the devices back: there is no way
out of the loop that leaves them bound to the complex values. Nothing
changes for Sparse: the lines for KLU are inside `#ifdef KLU` and
`if (ckt->CKTmatrix->CKTkluMODE)`, and an error of the loop is
returned as it was.

Measured, KLU against Sparse, every vector of every plot of the four
runs of the test: the largest difference is 1.8e-14 of the value, and
a vector that is 0 with Sparse (every vector of the linear circuit,
the nodes of the sources) is 0 with KLU. The test asks for 1e-9.

Decided against:

- Refusing the analysis with KLU, as the pole-zero analysis is
  (`pzan.c:29-33`). The repair is what the ac analysis has, and the
  one line of the stability analysis; nothing under `src/maths` is
  touched.
- Leaving the devices bound to the complex values where the loop is
  left with an error, as `ACan()` does. The next analysis command
  sets the circuit up anew (`cktdojob.c:209-212`), and behind a
  distortion analysis that ends inside the loop an operating point
  and an ac analysis by commands of their own have the values that
  they have without it. The next card of the same run has no set-up
  of its own: see the third part of Root Cause 1.
- A function around the analysis that binds the devices back behind
  whatever it returns. No line of the loop would change, but the
  analysis would be two functions, and the label behind the loop with
  the lines for KLU is there already, as in `ACan()`.
- A change of `NIdIter()` or of `SMPcLUfac()`, so that the kind of
  the factors is looked at where they are used. That would repair
  every analysis at once; it is under `src/maths`.
- The same line in `ACan()`, `NOISEan()` and `SPan()`: another defect,
  with tests of its own. See "Also Met, Not Changed".

Test: `tests/regression/pipe/disto-klu.cmd`, with four decks. Every
analysis is run with Sparse and with KLU on a circuit that is read
anew, the plots are kept by name, and every vector of every plot is
compared row by row (1e-9 of the value):

- `disto-klu-linear.cir`, the deck of the summary,
  `disto lin 1 1k 1k`;
- `disto-klu-diode.cir`, `disto dec 1 1k 100k`: the harmonics;
- `disto-klu-bjt.cir`, `disto dec 1 1k 100k 0.9`: the three mixing
  products of two tones;
- `disto-klu-run.cir`, the transistor stage with an `.ac` and a
  `.disto` card, `run`: the ac analysis and the two harmonics.

And, with each solver, an operating point and an ac analysis behind
`disto dec 1 1k 100k` on the transistor stage against the same two in
a session without it (1e-12 of the value; the difference is 0).

And, with each solver, a fifth deck, `disto-klu-nof2.cir`: the
transistor stage with a `distof1` only, a `.disto dec 1 1k 100k 0.9`
card and a `.sens v(c)` card, by `run`. The distortion analysis ends
at its first frequency; what the command writes goes into a file,
`dkl_msg.txt`, which is read back and has the line "No source with f2
distortion input" once. The run leaves one plot, that of the
sensitivity analysis, and seven sensitivities in it (to the two
resistors, the two sources, the transistor's `bf` and `is` and its
`m`) are compared with those of `sens v(c)` on the same deck, without
a distortion analysis ahead (1e-12 of the value; the difference is 0).
KLU is not compared with Sparse there. The two solvers differ in a
sensitivity analysis of its own, with or without a distortion
analysis ahead: over the 175 vectors of the plot of this deck by
4.3e-06 of the value at most (`q1:ikr`), by 3.7e-07 for `q1:bf`,
3.2e-07 for `q1:vaf` and 1.3e-07 for `q1:is`, and by less than 1e-12
for the resistors, the sources and `q1_m`.

On the build before the change: "ERROR: linear, klu: the distortion
analysis left no plot", behind "doAnalyses: matrix is singular". With
the decks in another order, in copies of the test: "ERROR: diode, klu:
...", "ERROR: bjt, klu: ...", and for the second part with KLU first
"ERROR: klu: the distortion analysis ahead of the operating point left
no plot". With the line for `NIACSHOULDREORDER` taken out, the test
ends with a segmentation fault at the run of the two cards with KLU.
With the resistors left bound to the real values: "ERROR: diode,
disto5 and disto7: a with KLU is not within 1e-9 of what it is with
Sparse in every row". With the devices bound back only where the loop
comes to its end: "ERROR: klu: the sensitivity analysis behind a
distortion analysis that ended early left no plot".

### 2. Fixed: the analysis returns an error

`SPan()` frees the `Ndata` and returns `E_NOTFOUND` behind each of the
two messages, in the place of `controlled_exit()`. The front end
prints "doAnalyses: not found" and "sp simulation(s) aborted", sets
`$sim_status` to 1 and goes on. It is the code that the noise and the
transfer function analysis return for a source that is not in the
circuit (`noisean.c:121`, `tfanal.c:126`). The messages are as they
were.

Decided against:

- A text of its own in `errMsg`: it would say a second time what the
  message in front of it says.
- `E_UNSUPP`, "operation not supported", and `E_PARMVAL`, "parameter
  value out of range or the wrong type": the first is the code of what
  a solver does not do, and no parameter of the command is wrong.
- Moving the two checks ahead of the allocation of the `Ndata`: more
  lines moved, for the same effect.

A batch run, measured: a deck with one port, an `.sp` card and a
`.print sp` card ends with "doAnalyses: not found", "run simulation(s)
aborted", "Error: .print: no sp analysis found." and the exit status
1, with and without `-r`; before the change it was the exit status 1
of the fatal error. A deck with a `.noise` card whose source is not in
the circuit ends the same way, with the same status. An `sp` in a
control section leaves `$sim_status` at 1, and the exit status of such
a deck is what `0069` describes for any analysis in a control section.
Measured on a deck with one port whose control section has
`sp lin 3 1k 3k`, an `echo` and an `op`: before the change the fatal
error and the exit status 1 at the `sp`; now the `echo` prints
`$sim_status` as 1, the `op` runs, and the exit status is 0.

Test: `tests/regression/pipe/sp-too-few-ports.cmd`, in the suite of a
build with the S-parameter analysis (`if SP_WANTED` in the
`Makefile.am`, as `tests/regression/misc` has it for
`meas-sp-window.cir`; `configure.ac:1237-1247`: the analysis is there
unless a build is configured with `--disable-sp`). Two decks,
`sp-too-few-ports-none.cir` and `sp-too-few-ports-one.cir`, each with
Sparse and with KLU. The command writes into a file
(`sp lin 1 1k 1k >& spp_msg.txt`), which is read back: one line "sp
simulation(s) aborted" and one line that begins with "doAnalyses:".
The analysis leaves no plot. `$sim_status` is 1 behind it and 0 behind
the operating point that follows (added with `0113`: a script that
guards on it depends on that; with the line that sets it to 1 for an
aborted analysis taken out of `src/frontend/runcoms.c`, "ERROR:
sparse, none: sim_status is 0 behind the refused sp, expected 1"). An
operating point and an ac analysis
behind it are compared with the same two in a session without it
(1e-12 of the value; the difference is 0).

On the build before the change the driver reports the exit status 1,
and the log ends with "Error: No RF Port is present, cannot run sp
analysis" and "ERROR: fatal error in ngspice, exit(1)"; with the decks
or the solvers in another order, in copies of the test, the same at
the first `sp`, with the message of that deck. With `return (OK)` put
into the branch for one port: "ERROR: sparse, one: 0 lines 'sp
simulation(s) aborted' behind the refused sp, expected 1".

## Also Met, Not Changed

- **With KLU, the second analysis of one run that solves a complex
  matrix ends ngspice.** A deck with an `.ac` and a `.noise` card and
  `option klu`, by `run`: segmentation fault, exit status 139, on the
  build before this change and on this one. The cause is the one of
  the second half of Root Cause 1: the ac analysis takes
  `NIACSHOULDREORDER` away, the noise analysis comes to its complex
  matrix behind the real factors of its own operating point, and
  `klu_z_refactor()` is called with them. (Under valgrind the first
  message is "Invalid read of size 4", behind the rows of the ac
  analysis; the executable has no symbols, so the place has no name
  there.) `ACan()`
  (`acan.c:227-238`), `NOISEan()` (`noisean.c:355-366`) and `SPan()`
  (`span.c:649-660`) bind the devices and do not set the flag. Tried
  and taken out again: with the one line
  `ckt->CKTniState |= NIACSHOULDREORDER ;` in that block of
  `NOISEan()`, the deck runs and its noise is within 1.5e-14 of what
  Sparse has, and so does a deck with five cards (`.op`, `.ac`,
  `.tran`, `.disto`, `.noise`). The distortion analysis itself is safe
  behind another analysis, and it leaves the devices bound to the real
  values however it ends. An analysis behind it in the same run that
  solves a complex matrix has this defect, as it has it behind an ac
  analysis: a deck with a `.disto` and a `.noise` card and KLU ended
  ngspice before this change in a way that depends on the deck (seen:
  the signal SIGABRT, exit status 134, when ngspice was left behind a
  noise analysis that had printed its rows; a segmentation fault; a
  noise analysis that prints " Reference value : ..." without end),
  and now ends with a segmentation fault in the noise analysis. A
  `.stb` card behind a `.disto` card ends ngspice as well, before the
  change (segmentation fault) and now (SIGABRT): the stability
  analysis does not set the flag ahead of its first frequency
  (`stban.c:842`), and the same deck without the `.disto` card runs.
  Where the `.disto` card
  is one that ends early, ngspice prints " Reference value :
  -8.45570e-10" without end in the noise analysis, before and after
  this change. Two commands, `ac` and then `noise`
  or `disto` and then `noise`, are not met, and have the noise of
  Sparse: every command sets the circuit up anew. Upstream 45.2
  refuses a noise analysis with KLU; a second ac-like analysis of
  another kind was not run there. Repaired since: each of these
  analyses asks for complex factors of its own where it binds the
  devices, and the cards run with the values of Sparse, see `0113`.
- **With KLU, a noise analysis leaves the devices bound to the complex
  values, and the card behind it in the same run fails.** `NOISEan()`
  binds them ahead of its loop (`noisean.c:355-366`) and binds them
  back only ahead of an operating point of its own (`:190-198`, and
  `:383-391` for a variable `hertz`), not where it ends. A transistor
  stage with a `.noise` and a `.sens` card and `option klu`, by `run`:
  the two plots of the noise analysis, then "Warning: singular
  matrix:  check node vcc#branch", "Error: The operating point could
  not be simulated successfully." and "doAnalyses: SENS:  Timestep too
  small", on the build before this change and on this one; with Sparse
  the sensitivities are there. It is what the third part of Root
  Cause 1 describes, at the regular end of another analysis. Repaired
  since: the noise analysis binds the devices back where it ends, see
  `0113`.
- **With KLU, an ac or an S-parameter analysis that ends inside its
  loop over the frequencies leaves them bound as well.** `ACan()` and
  `SPan()` bind the devices back behind their label `endsweep:`
  (`acan.c:393-403`, `span.c:978-986`), and a step of the loop that
  fails returns ahead of it (`acan.c:312`, `:342`, `:383`;
  `span.c:786`, `:810`, `:820`, `:919`, `:964`). Read in the source,
  not run: no deck was made that fails there. Repaired since: a step
  that fails goes through the lines that bind the devices back, and a
  deck that fails there is in the tests, see `0113`.
- **With KLU, `option rshunt` has no effect in an ac analysis.** The
  resistors of the option are loaded through pointers of their own
  (`rshunt_data.diag[]`), which `CKTsetup()` binds to the real values
  (`cktsetup.c:430`) and which nothing binds to the complex ones;
  `CKTacLoad()` adds the conductance through them (`acan.c:443-448`).
  Measured, 1 nF from a source to a node, 1 nF and a diode from there
  to ground, `.options rshunt=1e6`, `ac lin 1 1k 1k`: v(a) is
  4.968536e-01 + j 3.953841e-02 with Sparse and 5.000000e-01 +
  j 5.517202e-08 with KLU, which is the value without the resistors.
  Upstream 45.2 has the same two values. Every analysis that calls
  `CKTacLoad()` shares it, the distortion analysis now too. Repaired
  since: `CKTacLoad()` loads the resistors into the complex values,
  and the six analyses that call it have those of Sparse, see `0114`.
- `DISTOan()` frees the lists of the solutions it stores for every
  frequency and not the solutions (`FREE(job->r1H1stor)` and the
  lines like it, at its end), with either solver, and it leaves
  `ckt->CKTrhsOld` and `ckt->CKTirhsOld` pointing at the last of them
  (`distoan.c:584`, `:605` and the lines like them). A value of a
  device that is computed from the solution is wrong behind the
  analysis, with either solver, and with Sparse before this change
  too: on the transistor stage `@rc[i]` is 5.608091e-04 behind `op`,
  2.682630e-10 behind `disto dec 1 1k 100k`, and 5.608091e-04 again
  behind the next `op`. Whether those pointers are the reason was not
  traced.
- The message of `SPan()` is written with `fprintf(stderr, ...)`, to
  the standard error of the process, while the two lines behind it go
  to `cp_err`: a redirection (`sp ... >& file`) takes the two lines
  and not the message.
- `sp lin 2 1g 2g` has one row, at 1 GHz: with fewer than three points
  a linear sweep has a step of 0 (`span.c:431`). `ACan()` has the same
  condition (`acan.c:104`).
- The other calls of `controlled_exit()` in `src/spicelib/analysis`,
  none of them the answer to a deck that lacks something, none
  changed: `cktop.c:273` and `cktsetup.c:253`, `:288`, `:294` end the
  process only behind `set strict_errorhandling`, which asks for it;
  `cktsetup.c:498`, `cktdltn.c:37` and `cktsens.c:616` say "Internal
  Error ... please report this issue"; `cktsens.c:415` is in a branch
  that `restart = 1` (`:240`) never lets run; `cktpzstr.c:507` is a
  state of the pole-zero search that its own moves do not lead to.
  Outside the analyses, `vsrcpar.c:321` ends ngspice at a source with
  `jack` in a build without sound file support.
