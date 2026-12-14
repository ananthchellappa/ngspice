# Issue: With KLU, `option rshunt` Has No Effect in an Analysis That Solves a Complex Matrix

## Status

One defect that `0112` met and left under "Also Met, Not Changed". It
is old: the build of the commit before this one has it, and so has an
ngspice-45.2 of upstream.

| | defect | state on branch `ver_55`, 2026-12-13 |
| --- | --- | --- |
| 1 | With `option klu`, the resistors of `option rshunt` are missing in an ac, a distortion, a noise, an S-parameter, a stability and an ac sensitivity analysis: each has the values of the deck without the option | Fixed: the six analyses have the resistors and the values of Sparse |

Upstream 45.2, on the stage of the summary, with `-n` and a home
directory of its own:

- `ac lin 1 1k 1k` with KLU: v(c) is 4.696102e-02 + j 7.691036e-01,
  the value of the deck without the option; with Sparse it is
  7.314682e-02 + j 7.468573e-01. The numbers are those of this branch
  before the change.
- `sp lin 1 1k 1k` on the stage with two ports, with KLU: S_1_1 is
  3.933806e-01 - j 4.02154e-01, the value without the option; with
  Sparse 4.444991e-01 - j 3.32874e-01. The same.
- The operating point and the transfer function have the resistors
  with KLU there, as here.
- The other four cannot be asked there: a noise analysis is refused
  with KLU, a distortion analysis ends with "doAnalyses: matrix is
  singular" (`0112`), an ac sensitivity analysis ends upstream with a
  segmentation fault with KLU (exit status 139, on a source, a
  resistor and a capacitor), and upstream has no stability analysis.

## Summary

```
* stage
vcc vcc 0 dc 5
vin in 0 dc 0.7 ac 1 distof1 1m
lb in b 1
lc vcc c 1
cl c 0 100n
rf c fb 5k
cf fb fp 1u
vprb fp b dc 0
q1 c b 0 qmod
.model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
.options rshunt=1e4
.end
```

The base is at the source behind a choke and the collector at the
supply behind one, so the resistors of the option do not move the
bias: the collector current is 6.889471e-04 A with the option and
without it. What the option changes in an analysis over the
frequencies is in the complex matrix alone. At dc the resistors show
at the node `fb`, which stands between `rf` and `cf`.

Through `ngspice -p -n` with `set num_threads = 1`, each analysis by
its command on a circuit that is built anew, the first row of the
sweep `dec 1 1k 100k` (1 kHz):

| analysis | without the option | with it, Sparse | with it, KLU, before the change | with it, KLU, now |
| --- | --- | --- | --- | --- |
| `ac`, v(c) | 4.696102e-02 + j 7.691036e-01 | 7.314682e-02 + j 7.468573e-01 | 4.696102e-02 + j 7.691036e-01 | 7.314682e-02 + j 7.468573e-01 |
| `noise v(c) vin`, onoise_total | 1.626175e-06 | 1.305025e-06 | 1.626175e-06 | 1.305025e-06 |
| `disto`, v(c), third harmonic | -1.09236e-13 - j 4.00519e-13 | -8.69968e-13 - j 6.94020e-13 | -1.09236e-13 - j 4.00519e-13 | -8.69968e-13 - j 6.94020e-13 |
| `stb vprb`, the loop gain | -1.66267e+01 + j 1.965272e+01 | -9.57930e+00 + j 9.546158e+00 | -1.66267e+01 + j 1.965272e+01 | -9.57930e+00 + j 9.546158e+00 |
| `stb vprb`, the phase margin | 92.3793 deg at 20230.4 Hz | 93.6293 deg at 11791.7 Hz | 92.3793 deg at 20230.4 Hz | 93.6293 deg at 11791.7 Hz |
| `sens v(c) ac`, `rf` | 5.077134e-05 + j 1.152023e-05 | 9.479308e-06 + j 1.181886e-05 | 5.077134e-05 + j 1.152023e-05 | 9.479308e-06 + j 1.181886e-05 |
| `sp`, S_1_1 (the stage with two ports, below) | 3.933806e-01 - j 4.02154e-01 | 4.444991e-01 - j 3.32874e-01 | 3.933806e-01 - j 4.02154e-01 | 4.444991e-01 - j 3.32874e-01 |
| `op`, v(fb) | 5.000000e+00 | 3.333333e+00 | 3.333333e+00 | 3.333333e+00 |
| `dc vcc 4 5 1`, v(fb) at 4 V | 4.000000e+00 | 2.666667e+00 | 2.666667e+00 | 2.666667e+00 |
| `tran 1u 20u`, v(fb) at its end | 5.000000e+00 | 3.333333e+00 | 3.333333e+00 | 3.333333e+00 |
| `tf v(fb) vcc` | 1.000000e+00 | 6.666667e-01 | 6.666667e-01 | 6.666667e-01 |
| `sens v(fb)`, `rf` | 0.000000e+00 | -2.22222e-04 | -2.22222e-04 | -2.22222e-04 |

For the S-parameter analysis `vin` has no `ac`, and the stage has
these five lines more:

```
vp1 p1 0 dc 0 portnum 1 z0 50
cp1 p1 b 1u
ro c o 10k
cp2 o p2 1u
vp2 p2 0 dc 0 portnum 2 z0 50
```

Before the change, every vector of the six analyses over the
frequencies was, with KLU and the option, within 2.9e-12 of what
Sparse has without the option (6.6e-11 in the ac sensitivity
analysis), and up to 36 times its value away from what Sparse has
with it. No message said so.

## Impact

1. A user whose init file selects KLU, and who gives `option rshunt`
   so that a node without a dc path has one, gets it at the operating
   point and loses it over the frequencies: the ac analysis, the
   noise, the distortion, the S-parameters, the loop gain and the
   margins are those of another circuit than the one whose operating
   point was found. Nothing is printed, and the exit status is 0.
2. The two solvers disagree on one deck, by as much as the resistors
   matter in it.
3. Where the resistors of the option are all that holds a node, the
   analysis fails with KLU. A divider and, at a node of its own, a
   current source (`i1 0 x dc 1m ac 1m`), `.options rshunt=1e4`,
   `ac lin 1 1k 1k`: v(x) is 10 V with Sparse, and with KLU the
   analysis ended with "doAnalyses: matrix is singular" and "ac
   simulation(s) aborted", on the build before the change and
   upstream 45.2. The operating point had the 10 V with either
   solver. Now the ac analysis has them with KLU too.

## Root Cause

The resistors of the option are no device. `CKTsetup()` makes an
element on the diagonal for every voltage node and keeps the pointers
in `ckt->enh->rshunt_data.diag[]` (`cktsetup.c:357-386` before the
change), `CKTload()` adds the conductance through them for the real
matrix (`cktload.c:107-114`), and `CKTacLoad()` adds it through the
same pointers for the complex one (`acan.c:466-471`).

With Sparse an element is one pair of numbers, and both loads reach
it. KLU keeps the real values and the complex values in two arrays
(`KLUmatrixAx`, `KLUmatrixAxComplex`), and what loads the matrix does
so through pointers that are bound to one of them. The devices are
bound to the complex values where an analysis goes to its sweep
(`DEVbindCSCComplex`) and back where it leaves it
(`DEVbindCSCComplexToReal`). The pointers of the option were bound to
the real values once, in `CKTsetup()` (`matched->CSC`,
`cktsetup.c:430`), and nothing bound them anew. So `CKTacLoad()` put
the conductance into `KLUmatrixAx`, while `SMPcClear()`, the devices
and the factorization worked on `KLUmatrixAxComplex`
(`src/maths/KLU/klusmp.c:478-480`, `:540`). The next real load clears
`KLUmatrixAx`, so nothing was left behind there either: the resistors
were simply not in the circuit.

Every analysis that solves a complex matrix was looked at:

| analysis | how it loads its complex matrix | the resistors with Sparse | with KLU, before | with KLU, now | KLU against Sparse, now |
| --- | --- | --- | --- | --- | --- |
| ac | `ACan()`, `NIacIter()`, `NIacFactor()`, `CKTacLoad()` | yes | no | yes | 1.0e-13 |
| noise | `NOISEan()`, `NIacIter()` (`noisean.c:463`) | yes | no | yes | 2.2e-14 |
| distortion | `DISTOan()`: `CKTacLoad()` itself, and again through `NIdIter()`, for every frequency of a product | yes | no | yes | 6.7e-13 |
| S-parameter | `SPan()`, `NIspPreload()`, `CKTacLoad()` | yes | no | yes | 1.6e-13 |
| stability | `STBan()`, `NIacFactor()`, `CKTacLoad()` | yes | no | yes | 2.9e-14 (the loop gain), 1.7e-14 (the phase margin) |
| ac sensitivity | `cktsens.c:539`, `NIacIter()`, behind a set-up of the circuit at every frequency | yes | no | yes | 4.0e-13 |
| pole-zero | `CKTpzLoad()` (`cktpzld.c`), which has no lines for the option | no | refused (`pzan.c:29-33`) | refused | |
| operating point, dc sweep, transfer function, dc sensitivity | `CKTload()`; the dc sensitivity analysis copies the real values into the complex ones (`cktsens.c:435-447`) | yes | yes | yes | 1.1e-15 (0 in the transfer function and the dc sensitivity) |
| transient | `CKTload()` | yes | yes | yes | 3.9e-09, see below |

`noisesp.c` is not compiled (`#ifdef RFSPICE_`), and the periodic
steady state analysis solves no complex matrix (`0113`).

The last column is the largest difference of a vector over its rows,
as a part of the value, on the decks of the tests (170 vectors). The
difference in the transient is not of this change: the two solvers
differ there by what the iterations of a time point leave, 4.8e-09 of
the value for `tran 1u 20u` alone on the stage (the current of
`vprb`, 7e-05 A), on the build before the change as on this one, and
4.4e-10 at the base without the option.

## Acceptance Criteria

1. With `option klu` and `option rshunt`, an ac, a distortion, a
   noise, an S-parameter, a stability and an ac sensitivity analysis
   have the values of Sparse in every vector that is compared, on a
   deck in which the option moves a value of every plot by more than
   1e-3 of it.
2. So has an ac analysis on a circuit with a source that depends on
   `hertz`, where the analysis goes from the complex values to the
   real ones and back at every frequency.
3. The analyses of the real matrix keep the resistors with KLU: a dc
   sweep, an operating point, a transient, a transfer function and a
   dc sensitivity analysis behind an `.ac` card in the same run, a
   noise analysis behind those again, and the command `op` behind the
   command `ac` in one session.
4. Nothing changes with Sparse, and nothing under `src/maths`.
5. No reference output of the suite moves.

## Resolution

### Fixed: a pointer to each kind of value

The table that `SMPconvertCOOtoCSC()` fills has, for every element,
the place of its real value and of its complex value (`BindElement`:
`CSC`, `CSC_Complex`). `CKTsetup()` now keeps both for the elements
of the option: `rshunt_data.diag[]` as before, bound to the real
values, and a second list, `rshunt_data.diag_complex[]`
(`src/include/ngspice/enh.h`), bound to the complex ones. `CKTload()`
is not changed. `CKTacLoad()` adds the conductance through the second
list where the matrix is one of KLU and is complex
(`KLUmatrixIsComplex`), which every analysis has set by then, where
it binds the devices. The list is freed at the next set-up and, like
the first one, with the circuit where the option is enabled
(`CKTdestroy()`).

The new lines of `acan.c` and `cktsetup.c` are inside `#ifdef KLU`,
and those of `CKTacLoad()` inside `if (ckt->CKTmatrix->CKTkluMODE &&
...)`: the lines that Sparse runs are the ones it ran. Nothing under
`src/maths` is touched. The new member of the structure is in every
build and not inside `#ifdef KLU`: `src/xspice/enh/enh.c` is the one
file of 24 that includes `enh.h` without `config.h` ahead of it, and
a member that depends on `KLU` gives that file a structure of another
size than the others have. It does not use the structure today. The
member is the last one of the last member of `Enh_Ckt_Data`, so no
other member moves.

The header is included by 24 files; the build after the change took
19 seconds at `make -j1`. `acan.c`, `cktsetup.c` and `cktdest.c`
compile without a warning with the flags of the build, and so they do
against a `config.h` without `#define KLU` and against one without
`#define XSPICE`. Under valgrind, one session has no invalid access
and loses what the build before the change loses (1,562 bytes in 20
blocks): the stage with the option and KLU, with an operating point,
an ac, a noise, an ac sensitivity, a distortion, a stability and a
transient analysis, `altermod` of a parameter that makes a node,
`reset`, a second circuit with the option that goes from Sparse to
KLU and back by command, `remcirc` of both, and a circuit without the
option.

### A snapshot of the build before

`snload` takes the whole of `ckt->enh` out of the file that `snsave`
wrote (`src/frontend/spiceif.c:1770`), with the size that the file
has. The structure has grown by the new member, from 88 to 96 bytes,
so the block of a snapshot of the build before this change ends where
the new member begins: the loader prints "expected 96, but got 88 for
ckt->enh" and goes on. The test of the loader for another build
("snapshot saved with different version of spice") looks at the size
of the circuit structure, which has not changed.

A first form of this change freed the new list in `CKTdestroy()`
whatever the option, and read it past that block. A deck without the
option and without KLU was enough: a pulse source, 1 kOhm and 10 nF,
`stop when time > 100u`, `tran 1u 300u`, `snsave` with the build
before the change; then `snload`, `resume`, `print length(time)` and
`quit 0` with the changed one. The transient was resumed to its end
(225 rows), and `quit` ended with "free(): invalid pointer" and the
exit status 134.

Now both lists are freed where the option is enabled, as the first
one has always been, and nothing else reads the new member of a
circuit without the option. The same snapshot gives the 225 rows and
the exit status 0, and nothing invalid under valgrind. A snapshot of
this build, loaded by the build before, does the same there, with
"expected 88, but got 96".

This has no test in the suite: a snapshot is a file of one build, and
the suite has no second build to write one. A snapshot of a deck that
has the option is of no use to any build, see "Also Met, Not
Changed".

Decided against:

- Binding the pointers of the option where the devices are bound.
  That is 18 places in six files (`acan.c`, `noisean.c`, `span.c`,
  `distoan.c`, `stban.c`, `cktsens.c`), and every analysis to come. A
  place that is missed is silent in either direction: no resistors
  over the frequencies, or, worse, the resistors of the operating
  point in values that its solution does not read. `0113` repaired
  places where the devices were not bound back, and names one that is
  still there (the end of the ac sensitivity analysis). With a
  pointer to each kind the real load cannot go wrong.
- Finding the complex value from the real one in `CKTacLoad()`: the
  two arrays of KLU run side by side, so the pointer could be
  computed and no list would be needed. It would put the layout of
  the arrays into the analysis; the table is there to give the place.
- Loading through the second list wherever the matrix is one of KLU,
  whatever `KLUmatrixIsComplex` says. With the condition the
  resistors go where the devices have gone: an analysis that does not
  bind the devices gets the "matrix is singular" that the distortion
  analysis got before `0112`, and not the solution of a matrix that
  has the resistors alone.
- A guard for a pointer of the option that is not found in the table
  (`cktsetup.c:425-428` before the change, where the pointer is set
  to `NULL` and `CKTload()` would write through it). No deck comes
  there: see "Also Met, Not Changed".

Tests, in `tests/regression/pipe`:

- `rshunt-klu.cmd`: the stage of the summary and eight decks, each
  built line by line and run three times: without the option and with
  it, both with Sparse, and with it with KLU. An `.ac`, a `.disto`, a
  `.noise`, a `.stb` and a `.sens v(c) ac` card; an `.ac` card beside
  a source that depends on `hertz`; the cards `.ac`, `.dc`, `.op`,
  `.tran`, `.tf`, `.noise` and `.sens v(fb)` in one deck, which `run`
  does in that order; and the commands `ac` and `op`, one behind the
  other.
- `rshunt-klu-sp.cmd`, in the suite of a build with the S-parameter
  analysis (`if SP_WANTED`): the stage with two ports and an `.sp`
  card. The ports stand behind capacitors: a port has its impedance
  at dc too, and one in the path of the bias lets the resistors move
  the transistor (measured with the source as the first port: the
  collector current is 6.815249e-04 A without the option and
  4.587266e-04 A with it).
- Both use two helpers. `rshunt-klu-run.sp` selects the solver, does
  the analyses and keeps the plots that they left.
  `rshunt-klu-compare.sp` asks that each of the three runs left as
  many plots as the cards make, of the same kinds, and then two
  things of every plot. One vector of it has, in every row, a value
  with the option that is more than 1e-3 of itself away from the
  value without it, both with Sparse: a deck in which the resistors
  do not matter fails. And every vector that is compared has as many
  rows with KLU as with Sparse and is within 1e-9 of it in every row
  (1e-6 in the transient). Compared are the frequency, the nodes and
  the branches of an ac, a distortion and an S-parameter plot, and
  the twelve parameters of the last; the spectra and the totals of
  the noise; the loop gain, the phase margin and its frequency; six
  vectors of the ac sensitivity analysis and two of the dc one; the
  nodes and the branches of the operating point, the dc sweep and the
  transient; the transfer function and the input impedance. The
  least that the option moves the chosen vector is 9.9e-03 of the
  value (the noise spectrum at 1 kHz), 1.3e-02 for the phase margin,
  4.6e-02 for the collector in an ac plot and 5.2e-02 for S_1_1.

On the build before the change: "ERROR: ac, ac2 and ac3: with 'option
rshunt', b with KLU is not within 1e-9 of what it is with Sparse in
every row", and for the S-parameter test "ERROR: sp, sp2 and sp3:
with 'option rshunt', b with KLU is not within 1e-9 ...". Each deck
alone, in copies of the test: the same line for `disto` (`b`, the
plots `disto3` and `disto5`), `noise` (`inoise_spectrum`), `stb`
(`loopgain`), `sens` (`rf`), `hertz`, `all` and `session` (`b` of
their ac plot).

With `CKTacLoad()` never taking the second list, and with the second
list bound to the real values in `CKTsetup()`: the two lines of the
build before the change, in both cases. With the first list bound to
the complex values, so that the real load misses: the six decks of
the analyses over the frequencies pass, since the bias does not move,
and the seventh fails at its second plot, "ERROR: all, dc21 and dc23:
with 'option rshunt', fb with KLU is not within 1e-9 of what it is
with Sparse in every row"; the S-parameter test, which has no plot of
the real matrix, passes.

## Also Met, Not Changed

- **A pole-zero analysis has no resistors of the option, with
  Sparse.** `CKTpzLoad()` has no lines for them. Measured, 1 V behind
  1 kOhm at a capacitor of 1 uF, `.options rshunt=1e3`,
  `pz in 0 a 0 vol pz`: the pole is at -1.00000e+03 with the option
  and without it, while the operating point (0.5 V at the capacitor)
  and the ac analysis are those of the circuit with the resistor,
  whose pole is at -2000. With KLU the analysis is refused. Not
  changed: this issue is about what KLU lacks of Sparse.
- **The ac sensitivity analysis does not look at the operating
  point.** On a transistor stage with resistors (the stage of
  `klu-complex-cards.cmd`), `sens v(c) ac lin 1 1k 1k` has the same
  numbers with the base source at 0.7 V and at 0 V (the sensitivity
  to `rc` is 5.367510e-05 - j 7.78976e-05 in both, that to `q1:bf` is
  0, and those to `rb` and `rf`, which are in series once the
  transistor is off, are equal), while `ac` has -3.48964e+00 +
  j 5.970797e-01 at the collector in the first case and 1.119034e-01
  - j 5.69092e-02 in the second. With either solver, on the build
  before the change, and upstream 45.2 has the same numbers with
  Sparse. Read in the source and not traced: the analysis takes the
  circuit down and sets it up again at every frequency
  (`cktsens.c:488-494`) and then loads it (`:512`), by which time the
  solution of the operating point is gone. The decks of the tests
  here do not depend on it: what they ask is that KLU has the numbers
  of Sparse, and that the option moves them.
- **`cktsetup.c:425-428`: a pointer of the option that is not found
  in the table of KLU is set to `NULL`, and the next load would write
  through it.** No deck was found that comes there, and none can as
  the code stands: the elements are made in `CKTsetup()` itself, by
  `SMPmakeElt()` for every voltage node but ground, and with KLU
  every call of it for a row and a column above 0 puts its pointer
  into the list that the table is made of
  (`src/maths/KLU/klusmp.c:428-438`, `:305`). The nodes at which no
  device makes an element (`0111`) get theirs here. Run with the
  option, with KLU and with Sparse: a node at which only a current
  source stands (`i1 0 x 1m`, `rshunt=1e4`) is at 10 V at the
  operating point, and the node that a refused `tf v(nope) v1` left
  is at 0 V, and an ac analysis runs on both decks, without a
  message. (Before the change the ac analysis of both was "matrix is
  singular" with KLU: Impact 3.) No guard was added.
- **A snapshot of a deck that has `option rshunt` cannot be
  resumed.** The pointers in `rshunt_data.diag[]` come out of the file
  with the rest of `ckt->enh` and point into the matrix of the process
  that wrote it. The deck of the section above with
  `.options rshunt=1e6`: `snsave`, and in a second process `snload`
  and `resume`, end with a segmentation fault (exit status 139), with
  Sparse and with KLU, on this build, on the build before the change
  and upstream 45.2.
- **An ac sensitivity analysis on a circuit with an RF port is a
  fatal error.** `vp1 p1 0 dc 0 ac 1 portnum 1 z0 50`, 1 kOhm, 1 uF
  and `.sens v(out) ac dec 1 1k 100k`: "Internal Error: node
  allocation in DEVsetup() during sensitivity analysis, this will
  cause serious troubles !, please report this issue !", "ERROR: fatal
  error in ngspice, exit(1)". Without `portnum 1 z0 50` on the source
  the analysis runs. On this build, on the build before the change
  and upstream 45.2. Not traced.
- A `.stb` card behind a `.sens v(c) ac` card in one run ends ngspice
  with Sparse ("malloc(): unsorted double linked list corrupted",
  exit status 134), on the stage of the summary without the option
  card, on this build and the build before the change; with KLU the
  run completes. It is the defect of `0096`, whatever stands behind a
  `.sens` card in one run. No deck of the tests has a card behind an
  ac sensitivity card.
- `SPan()` keeps the right-hand side that the devices have loaded and
  puts it back for every port: the copy of the imaginary part is
  written into the vector of the real part (`span.c:815-816`, both
  lines have `rhswoPorts`), and `irhswoPorts` is never filled. Read
  in the source, not run: no deck was made in which a device loads a
  right-hand side there.
- The two solvers differ in a transient by what the iterations leave
  (`0113`): 4.8e-09 of the value on the stage of this issue, with the
  option and without it, before the change and now. The test asks for
  1e-6 there.
- `0113` has it already: the ac sensitivity analysis leaves the
  devices bound to the complex values where it ends. With the option
  the pointers of `CKTload()` stay with the real values whatever the
  devices are bound to.
