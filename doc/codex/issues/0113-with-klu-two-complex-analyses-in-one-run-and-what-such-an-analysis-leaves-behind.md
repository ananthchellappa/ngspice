# Issue: With KLU, the Second Analysis of a Run That Solves a Complex Matrix Ends ngspice, and Such an Analysis Leaves the Card Behind It Without an Operating Point

## Status

Two defects that `0112` met and left under "Also Met, Not Changed".
Both are old: `0112` saw them on the build before its change, the
build of its commit has them, and so has an ngspice-45.2 of upstream,
where it has the analysis.

| | defect | state on branch `ver_55`, 2026-12-13 |
| --- | --- | --- |
| 1 | With `option klu`, the second card of one run that solves a complex matrix ends ngspice with a signal, and so does a single `.ac`, `.noise` or `.sp` card on a circuit with a source that depends on `hertz` | Fixed: the cards run and have the values of Sparse |
| 2 | With `option klu`, the card behind a `.noise` card, and behind an `.ac`, a `.noise` or an `.sp` card that ends inside its sweep with an error or is stopped there by an interrupt, does not find its operating point | Fixed: the card has the values that it has alone |

Upstream 45.2, on the decks of the summary, with `-n` and a home
directory of its own:

1. Two `.ac` cards, an `.ac` and an `.sp` card, two `.sp` cards, and an
   `.sp` card beside the source that depends on `hertz`: segmentation
   fault, exit status 139, with KLU. An `.ac` card beside that source:
   a signal as well, "Aborted", 134, in one run and 139 in another.
   With Sparse each of them runs. A noise
   analysis is refused with KLU there ("Error: Noise simulation is not
   (yet) supported with 'option KLU'.", "doAnalyses: operation not
   supported"), so a deck with a `.noise` card does not come to the
   defect, and upstream has no stability analysis.
2. An `.ac` card on the circuit whose complex matrix is singular, and a
   `.sens` card behind it: with KLU the lines of this build before the
   change, "Warning: singular matrix:  check node a", "Warning:
   singular matrix:  check node v2#branch" five times, "Error: The
   operating point could not be simulated successfully.", "doAnalyses:
   SENS:  Timestep too small; ...", and no plot of the sensitivity
   analysis; with Sparse "doAnalyses: matrix is singular" and that
   plot. Two `.sp` cards on that circuit with two RF ports: with KLU
   "doAnalyses: SP:  Timestep too small; ...", as on this build before
   the change. The half with the noise analysis cannot happen there.

## Summary

### 1. Two cards that solve a complex matrix

```
* probe
vcc vcc 0 dc 5
vin in 0 dc 0.7 ac 1 distof1 1m
rb in bx 1k
vprb bx b dc 0
rc vcc c 1k
cl c 0 10p
q1 c b 0 qmod
.model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
<cards>
.end
```

through `ngspice -p -n` with `set num_threads = 1`, `source`,
`option klu` and `run`:

| cards | before the change | now |
| --- | --- | --- |
| `.ac dec 1 1k 100k` and `.noise v(c) vin dec 1 1k 100k` | segmentation fault, exit status 139 | the plots of both |
| `.disto dec 1 1k 100k` and that `.noise` card | 139 | the plots of both |
| `.disto dec 1 1k 100k` and `.stb vprb dec 1 1k 100k` | 139, or "Aborted", 134: it differs from one run and one stage to the next | the plots of both |
| two `.ac` cards, two `.noise` cards, two `.stb` cards | 139 | the plots of both |
| `.ac` and `.stb`, `.noise` and `.stb` | 139 | the plots of both |
| `.ac dec 1 1k 100k` alone, beside `bh c 0 i=1e-12*hertz*v(b)` | 139 | the plot |
| that `.noise` card alone, beside that source | 139 | the plots |
| with two RF ports: `.sp dec 1 1k 100k` behind an `.ac` or a `.disto` card, two `.sp` cards, `.sp` and `.stb`, an `.sp` card beside that source | 139 | the plots |
| `.op`, `.ac`, `.tran`, `.tf`, `.disto`, `.noise` and `.stb` | 139 | ten plots |
| `.stb vprb dec 1 1k 100k` alone | runs | the same |

With `option sparse` each of them runs. Two commands in the place of
two cards, `ac ...` and then `noise ...`, run as well: every command
sets the circuit up anew.

### 2. The card behind

| deck, `option klu`, `run` | before the change | now |
| --- | --- | --- |
| the stage above with `.noise v(c) vin dec 1 1k 100k` and `.sens v(c)` | the two noise plots, then "Warning: singular matrix:  check node vcc#branch" six times, "Error: The operating point could not be simulated successfully.", "doAnalyses: SENS:  Timestep too small; ...", "run simulation(s) aborted"; no plot of the sensitivity analysis; exit status 0 | the three plots; the sensitivities are those of `sens v(c)` alone |
| the stage with two RF ports, that `.noise` card and `.sp dec 1 1k 100k` | the same lines, with "doAnalyses: SP:  Timestep too small; ..."; no plot of the S-parameter analysis | the three plots, with the values of Sparse |
| the circuit below with `.ac lin 3 1k 3k` and `.sens v(c)` | the plot of the ac analysis, without a row; then "Warning: singular matrix:  check node a", "Warning: singular matrix:  check node v2#branch" five times, "Error: The operating point could not be simulated successfully.", "doAnalyses: SENS:  Timestep too small; frequency = 1000: trouble with dm-instance d1", "run simulation(s) aborted"; no plot of the sensitivity analysis | "doAnalyses: matrix is singular", "run simulation(s) aborted", and the plot of the sensitivity analysis with the values of `sens v(c)` alone |
| that circuit with `.ac lin 3 1k 3k` and `.op`, or `.tf v(c) v2` | the same lines, with "doAnalyses: OP:  Timestep too small; trouble with dm-instance d1", or "TF:"; no plot of the transfer function | "doAnalyses: matrix is singular", and the card behind has its plot |
| that circuit with two RF ports and two `.sp` cards | the same lines, with "doAnalyses: SP:  Timestep too small; frequency = 2000: trouble with dm-instance d1"; one plot | "doAnalyses: matrix is singular"; two plots, as with Sparse |
| the stage without the probe, with `.ac dec 2 1k 100k` and `.op`, and `stop after 2` ahead of `run` | the ac analysis is stopped inside its sweep; then "Warning: singular matrix:  check node vcc#branch" six times, "Error: The operating point could not be simulated successfully.", "doAnalyses: OP:  Timestep too small; trouble with qmod-instance q1", "run simulation(s) aborted", `$sim_status` 1 and a plot of the operating point without a row; `resume` begins the run anew and ends the same way | the operating point, "doAnalyses: pause requested", "run simulation interrupted", `$sim_status` 0; `resume` takes the ac analysis to its end, with the rows of one that was not stopped: as Sparse |
| that stage with `.noise v(c) vin dec 2 1k 100k` and `.sens v(c)`, and `stop after 2` | the same lines, with "doAnalyses: SENS:  Timestep too small; frequency = 3162.28: trouble with qmod-instance q1"; no plot of the sensitivity analysis | the plot of the sensitivity analysis, with the values of `sens v(c)` alone; "doAnalyses: pause requested" |
| a stage with two RF ports and two `.sp` cards, and `stop after 2` | "doAnalyses: SP:  Timestep too small; frequency = 6324.56: trouble with qmod-instance q1", "run simulation(s) aborted"; in another session "AC operating point failed" and a segmentation fault, 139 | both cards are stopped inside their sweep; "doAnalyses: pause requested" |

```
* singular in ac
i1 0 a dc 1m ac 1
r1 a 0 1k
r2 a 0 1k ac=-1k
v2 d 0 dc 1
rd d c 1k
d1 c 0 dm
.model dm d(is=1e-14)
```

The node `a` has 2 mS to ground at dc and 0 in the ac matrix, so the
operating point is found and the first complex matrix is singular.
With Sparse the cards behind have their plots, before the change and
now.

## Impact

1. A user whose init file selects KLU cannot have two of these
   analyses in one deck, which is how a deck is usually written: an
   `.ac` and a `.noise` card, an `.ac` and an `.sp` card. ngspice
   ends with a signal, and a session loses its circuits and plots. A
   circuit with a source that depends on `hertz` has no ac, noise or
   S-parameter analysis at all with KLU.
2. Behind a noise analysis the next card of the deck fails with
   messages that name a singular matrix and a time step, on a circuit
   that is neither, and the exit status is 0. The same behind an ac
   or an S-parameter analysis that was ended by an error of its own.
   And behind one of the three that the user stopped with an
   interrupt: the other cards of the run fail, the run is aborted and
   not interrupted, and `resume` begins it anew.

## Root Cause

### 1.

`0112` has the mechanism under Root Cause 1, and it was confirmed
here. The factors that KLU keeps are real or complex, and
`klu_z_refactor()` (`SMPcLUfac()`, `src/maths/KLU/klusmp.c:540`) can
factor a complex matrix anew only into complex ones. `NIspPreload()`,
`NIacFactor()`, which `NIacIter()` calls, and `NIdIter()` make new
complex factors (`SMPcReorder()`) where `NIACSHOULDREORDER` is set and
take the flag away (`src/maths/ni/niaciter.c:45` and `:141`,
`niditer.c:47`).
`NIreinit()` sets it once per set-up of the circuit
(`src/maths/ni/nireinit.c:51`), and `CKTdoJob()` sets the circuit up
once for all the cards of a run
(`src/spicelib/analysis/cktdojob.c:209-212`). So the first analysis of
a run that solves a complex matrix uses the flag up, and the next one
comes to its complex matrix with the flag gone, behind the real factors
of its own operating point.

The cards of a run are taken in the order of `analInfo[]`
(`src/spicelib/analysis/analysis.c:37-62`), not in that of the deck,
and several cards of one kind last card first: ac, dc, op, tran, pz,
tf, disto, noise, sens, pss, sp, stb. A deck can therefore reach these
orders of two analyses that solve a complex matrix:

| the second one | stands behind |
| --- | --- |
| ac | another ac |
| disto | ac, disto |
| noise | ac, disto, noise |
| sp | ac, disto, noise, sp |
| stb | ac, disto, noise, sp, stb |

The real analyses between them do not matter: each begins its
operating point with a factorization of its own.

The places that bind the devices to the complex values, before the
change (`DEVbindCSCComplex` over `src/spicelib/analysis` and
`src/frontend`; the front end has none):

| place | flag set there | what was done |
| --- | --- | --- |
| `ACan()`, ahead of its loop (`acan.c:224-239`) | no | the line |
| `ACan()`, behind the operating point of a frequency for `hertz` (`acan.c:294-304`) | no | the line |
| `NOISEan()`, ahead of its loop (`noisean.c:354-367`) | no | the line |
| `NOISEan()`, behind the operating point of a frequency (`noisean.c:425-435`) | no | the line |
| `SPan()`, ahead of its loop (`span.c:648-661`) | no | the line |
| `SPan()`, at every frequency (`span.c:722-732`) | no | the line, behind the operating point of a frequency for `hertz` only |
| `STBan()`, ahead of its first frequency (`stban.c:842`) | no | the line |
| `STBan()`, behind the operating point of a frequency (`stban.c:877-882`) | yes | nothing |
| `DISTOan()` (`distoan.c:273`) | yes, since `0112` | nothing |
| the ac sensitivity analysis, at every frequency (`cktsens.c:516-537`) | by `NIreinit()`: every frequency sets the circuit up anew (`:488-494`) | nothing |
| the sensitivity analysis, one device into its perturbation matrix (`cktsens.c:666`) | that matrix is not factored | nothing |
| the dc sensitivity analysis (`cktsens.c:435-447`) | it calls `SMPcReorder()` itself | nothing |
| the pole-zero analysis (`cktpzset.c:116`) | refused with KLU (`pzan.c:29-33`) | nothing |
| `noisesp.c` | not compiled (`#ifdef RFSPICE_`) | nothing |

The periodic steady state analysis (`dcpss.c`) solves no complex
matrix.

Where a source depends on `hertz`, `ACan()`, `NOISEan()` and `SPan()`
bind the devices to the real values, find the operating point again
and bind them back at every frequency. The first frequency still has
the flag of the set-up; the second one comes behind real factors
without it. That is the single card that ended ngspice.
`tests/regression/stb/stb-keepop-klu.cir` notes it: "with this solver
the ac analysis itself does not get through a circuit whose sources
depend on hertz". The note was reworded with this change; nothing
else in that test is touched.

### 2.

`NOISEan()` binds the devices to the complex values ahead of its loop
and bound them back only ahead of an operating point of its own
(`noisean.c:190-198`, and `:383-391` for `hertz`), not where it ends.
`ACan()` and `SPan()` bind them back behind their label `endsweep:`,
and a step of the loop that failed returned ahead of it (`acan.c:312`,
`:332`, `:342`, `:383`; `span.c:740`, `:750`, `:773`, `:786`, `:810`,
`:820`, `:841`, `:905`, `:919`, `:964`). The next card of the run
starts its operating point on the circuit as it was left, and with the
devices bound to the complex values it loads into those and factors
the real ones, which are all 0: the third part of Root Cause 1 of
`0112`.

The third way out is an interrupt. Where `IFpauseTest()` says that
the user, or a `stop` condition, asks for a pause, the three return
`E_PAUSE` from inside the loop (`acan.c:246`, `noisean.c:376`,
`span.c:672`), and `CKTdoJob()` does not end the run there: it keeps
the error and goes on with the other cards
(`src/spicelib/analysis/cktdojob.c:288-289`).

What stands behind in a run, by the order above: behind an ac analysis
every other analysis; behind a noise analysis sens, pss, sp and stb;
behind an S-parameter analysis another one and stb. The stability
analysis binds the devices to the real values itself, ahead of its
operating point (`stban.c:802-805`).

## Acceptance Criteria

1. With `option klu`, a run with any two cards of `.ac`, `.disto`,
   `.noise`, `.sp` and `.stb` that a deck can have in one run, two of
   one kind too, runs and has the values of Sparse in every vector of
   every plot of these analyses.
2. So does a run with a card of each of them and an `.op`, a `.tran`
   and a `.tf` card.
3. So does an `.ac`, a `.noise` and an `.sp` card on a circuit with a
   source that depends on `hertz`.
4. A `.sens` card behind a `.noise` card in the same run, and behind
   an `.ac` card that ends at its first frequency, has the values that
   `sens` has alone, with KLU and with Sparse.
5. The second of two `.sp` cards that end at their first frequency
   ends there as well, not at its operating point.
6. The card behind an `.ac`, a `.noise` or an `.sp` card that
   `stop after 2` stops inside its sweep runs, with KLU as with Sparse:
   the run ends with "doAnalyses: pause requested" and `$sim_status`
   0, and `resume` takes a stopped ac analysis to its end with the
   rows of one that was not stopped.
7. Nothing changes with Sparse, and nothing under `src/maths`.
8. No reference output of the suite moves.

## Resolution

### 1. Fixed: each analysis asks for factors of its own

`ACan()`, `NOISEan()`, `SPan()` and `STBan()` set
`NIACSHOULDREORDER` where they bind the devices to the complex values
ahead of their loop, as `DISTOan()` does since `0112`: the first
solution makes complex factors of its own wherever the analysis stands
in a run. `ACan()`, `NOISEan()` and `SPan()` set it again behind the
operating point that they find at a frequency for `hertz`, as
`STBan()` did there already. The lines are inside `#ifdef KLU` and
`if (ckt->CKTmatrix->CKTkluMODE)`.

Measured, KLU against Sparse, the 21 decks of the two tests and 614
vectors: the largest difference is 2.4e-12 of the value (the current
of the probe in a plot of the distortion analysis; 2.0e-12 in an ac
plot, 9.3e-13 in an S-parameter plot, 3.5e-13 in the loop gain,
8.0e-14 in the noise, 3.7e-13 in an operating point and 4.6e-14 in a
transfer function). The tests ask for 1e-9.

Decided against:

- The flag only where the devices are bound anew, inside
  `if (!...KLUmatrixIsComplex)`. That condition is about the pointers
  of the devices and the flag is about the factors, and the two do not
  need not change together. `DISTOan()` has the line outside the
  condition too (`distoan.c:284`). No deck was found on which the
  place of the line decides. Measured with the line where it is, and
  before the returns for an interrupt were changed (Resolution 2): a
  transistor stage with an `.ac` and a `.noise` card, `stop after 2`,
  `run`, `resume`. The ac analysis is interrupted, the noise analysis
  behind it finds its operating point and is interrupted too, and
  `resume` ends both. The rows of the ac analysis are those of a run
  that was not interrupted, with either solver, and so are those of
  the noise analysis with KLU (the difference is 0). The build before
  the change cannot be asked: it does not get through the two cards
  without an interrupt. No test holds this pair;
  `klu-complex-pause.cmd` holds a resumed ac analysis behind an `.op`
  card.
- Setting the flag where real factors are made, so that no analysis
  has to: `NIiter()` is under `src/maths`, and `CKTop()` is not the
  only caller of it.
- A change of `SMPcLUfac()`, so that the kind of the factors is looked
  at where they are used: under `src/maths` (`0112`).
- A line in the ac sensitivity analysis: every frequency sets the
  circuit up anew there.

Tests, in `tests/regression/pipe`:

- `klu-complex-cards.cmd`: 14 decks, each built line by line and run
  with Sparse and with KLU. Every pair of `.ac`, `.disto`, `.noise` and
  `.stb` cards, two of one kind too (10 decks); an `.ac` and a
  `.noise` card beside the source that depends on `hertz`; and two
  decks with `.op`, `.tran`, `.tf`, `.ac`, `.disto` and `.noise` cards,
  one with a `.sens` and one with a `.stb` card behind them. The stage
  has a loop from the collector to the base with the probe in it, so
  that the loop gain is not 0 and has a phase margin.
- `klu-complex-sp.cmd`, in the suite of a build with the S-parameter
  analysis (`if SP_WANTED`): the stage with two RF ports and 7 decks,
  an `.sp` card behind an `.ac`, a `.disto`, a `.noise` and an `.sp`
  card, ahead of a `.stb` card, beside the source that depends on
  `hertz`, and with a card of every other analysis.
- Both use two helpers. `klu-complex-run.sp` selects the solver, runs
  the cards and keeps the plots that the run left.
  `klu-complex-compare.sp` asks that each run left as many plots as
  the cards make, of the same kinds, and compares every vector of
  every plot of an ac, a distortion, a noise, an S-parameter and a
  stability analysis row by row (1e-9 of the value), and those of an
  operating point and a transfer function. A margin that the loop does
  not have is no number with either solver, and the vector passes
  where both have none; the phase margin has to be a number. The
  rows of a transient and of a sensitivity analysis are counted and
  not compared: the two solvers differ there in an analysis of its
  own, by 1.5e-08 of the value in the transient of the stage and by
  6.0e-05 in the sensitivity to `q1:ikr` on it (4.3e-06 on the deck
  of `0112`; it is the size of the perturbation that decides).

On the build before the change the driver reports the exit status 139
for both tests. Each deck alone, in copies of the tests: 139 for every
one but `.ac` with `.disto` and two `.disto` cards, which `0112`
repaired, and "ERROR: noise-sp, klu: the run left 2 plots ( noise3
noise4 ), expected 3" for the `.noise` and the `.sp` card, which is
defect 2. With the line ahead of the loop taken out of one of the four
functions, the deck with two cards of that kind ends with 139; with
the line behind the operating point of a frequency taken out of one of
the three, the deck with the source that depends on `hertz` does.

### 2. Fixed: the devices are bound back on every way out

`NOISEan()` binds the devices to the real values behind its loop, at a
new label `bindreal:`; what follows there works on what the devices
have stored. A step of its loop that fails goes to the label with its
error, which is returned behind those lines. `ACan()` and `SPan()`
have the same label in front of the lines that were there, behind what
`endsweep:` does for an analysis that came to its end, and every step
of their loops that fails goes to it in the place of returning: there
is no way out of the three loops with an error that leaves the devices
bound to the complex values. An error is returned as it was, and what
is freed ahead of it is freed as it was. Nothing changes for Sparse.

The return for an interrupt (`E_PAUSE`) goes to the label as well, in
the three. It is neither the end of the analysis nor an error of it,
and `resume` continues it from there; but `CKTdoJob()` does the other
cards of the run first, so the devices have to be bound back at that
return too. The analysis that is resumed binds them again ahead of its
loop and asks for factors of its own, as it does at its start
(Resolution 1). The first form of this change left the return as it
was and wrote it up; the independent check of the change counted it as
the way out that was missing, and it was repaired before the commit.
With Sparse the return is what it was.

One thing comes with it. Behind a `.sens` card nothing runs in the same
run, with either solver (`0096`, open), and an analysis that is resumed
stands behind the cards that were done after its stop. An `.ac` or a
`.noise` card with a `.sens` card, `stop after 2`, `run`, `resume`:
with Sparse ngspice ends with a signal, 134 or 139, on this build and
on upstream 45.2. With KLU the run was aborted at the sensitivity analysis and
`resume` began it anew; now the run is interrupted as it should be,
the sensitivity analysis has its plot, and `resume` ends ngspice as
with Sparse (139 behind the ac analysis; behind the noise analysis
"Error (ReFactor Complex): KLUnumeric object is NULL. A problem
occurred" twice, the plots, and 139 at the next command). It is the
defect of `0096`, reached by one more way.

Tests:

- `klu-complex-left-real.cmd`. With each solver, a `.noise` card and a
  `.sens` card on the stage, and an `.ac` card and a `.sens` card on
  the circuit whose complex matrix is singular. What `run` writes goes
  into a file, `kcl_msg.txt`, and is read back: "doAnalyses: matrix is
  singular" and "run simulation(s) aborted" once behind the ac
  analysis, and not behind the noise analysis. The last plot is that
  of the sensitivity analysis, and seven, or six, sensitivities in it
  are compared with those of `sens v(c)` on the same circuit (1e-12 of
  the value; KLU is not compared with Sparse).
- The last part of `klu-complex-sp.cmd`: two `.sp` cards on that
  circuit with two RF ports. Only a `.stb` card stands behind an `.sp`
  card in a run, and the stability analysis binds the devices to the
  real values itself, so the second `.sp` card is the witness: the
  file `kcs_msg.txt` has "doAnalyses: matrix is singular" once.

- `klu-complex-pause.cmd`. With each solver, the stage with an `.ac`
  and an `.op` card, and with a `.noise` and a `.sens` card;
  `stop after 2` and `run`. `$sim_status` is 0, the file
  `kcp_msg.txt` has "doAnalyses: pause requested" once and no "run
  simulation(s) aborted", the run left two plots, and the card behind
  has the value that a command of its own gives (the voltage of the
  collector within 1e-6, the sensitivity to `vin` within 1e-9). The ac
  analysis is then resumed: its plot has the 5 rows and the values of
  a sweep that was not stopped, and with KLU those of Sparse (1e-9).
  The noise analysis is not resumed (see above, and "Also Met").
- `klu-complex-pause-sp.cmd` (`if SP_WANTED`): two `.sp` cards on a
  stage with two RF ports, `stop after 2` and `run`. Both are stopped
  inside their sweep, the run left two plots, `kcq_msg.txt` has the
  same lines, and S21 of the first row with KLU is that of Sparse
  (1e-9). Not resumed (see "Also Met").

On the build with the returns for an interrupt as they were, and the
rest of the change in place: "ERROR: ac, klu: sim_status is 1 behind a
run that was stopped, expected 0"; with the noise arm alone "ERROR:
noise, klu: sim_status is 1 behind a run that was stopped, expected
0"; and for the S-parameter test "ERROR: klu: sim_status is 1 behind
a run that was stopped, expected 0". Each arm does one of the three
analyses only.

`klu-complex-left-real.cmd` also counts the plots that the run left,
three behind the noise analysis and two behind the ac analysis that
failed, so that the arm cannot pass on a deck whose card ahead was not
done; with the `.noise` card taken out of a copy of the test: "ERROR:
end, sparse: the run left 1 plots, expected 3: the card ahead of the
sensitivity analysis and that analysis".

On the build before the change: "ERROR: end, klu, behind: the
sensitivity analysis left no plot, the last one is noise4", and with
the other circuit alone "ERROR: error, klu, behind: the sensitivity
analysis left no plot, the last one is ac3"; the last part of the
S-parameter test alone: "ERROR: klu: 0 lines 'doAnalyses: matrix is
singular' behind two sp cards on a circuit whose complex matrix is
singular, expected 1". The same three lines with the lines of
`NOISEan()` behind the label taken out, with `return(error)` behind
`NIacIter()` in `ACan()`, and with `return (error)` behind
`NIspPreload()` in `SPan()`.

No deck was found that fails at another step of the three loops; those
ways out are changed by reading. The two that are inside
`#ifdef WANT_SENSE2` are not compiled in this build; `acan.c` and
`span.c` were compiled once with that macro, and once each of the four
files without `KLU`, with the warning flags of the build: no warning.

### 3. One more exit of the distortion loop in its test

`tests/regression/pipe/disto-klu.cmd` held one of the exits of the
loop of `DISTOan()`, the tone that is not there. Its third part now
runs a second deck as well, `disto-klu-singular.cir`: the circuit
whose complex matrix is singular with a `.disto lin 3 1k 3k` and a
`.sens v(c)` card. The distortion analysis ends at its first solution,
"doAnalyses: matrix is singular" with both solvers, and the
sensitivities behind it are those of `sens v(c)` alone. With
`return(error)` behind the first `NIdIter()` of `distoan.c`: "ERROR:
singular, klu: the sensitivity analysis behind a distortion analysis
that ended early left no plot". Nothing in `distoan.c` is changed.

## Also Met, Not Changed

- **`resume` behind two stopped `.sp` cards ends ngspice**, with
  either solver. A stage with two RF ports, `.sp dec 2 1k 100k` and
  `.sp dec 2 2k 200k`, `stop after 2`, `run`, `resume`: one of the two
  is taken to its end ("No. of Data Rows : 5"), then a segmentation
  fault, exit status 139. With Sparse on this build, on the build of
  `7aaef441a` and on upstream 45.2; with KLU on this build (before the
  change the run did not come that far). One stopped `.sp` card is
  resumed without trouble. Not looked into; the test of the
  S-parameter analysis does not resume.
  Changed later by issue `0135`: the stop holds the run at the first
  of the two cards, the `resume` takes it to its end and begins the
  second, and ngspice ends with status 0, with either solver.
- **The integrated noise of a noise analysis that was stopped and
  resumed is not that of one that was not.** The stage with
  `.noise v(c) vin dec 2 1k 100k`, `run`, then `stop after 2`, `run`,
  `resume`: `onoise_total` is 2.347130e-05 against 2.432646e-05 and
  `inoise_total` 1.311937e-06 against 1.359732e-06, 3.5 % less, with
  both solvers and on upstream 45.2 with Sparse. On the stage of the
  tests (the loop, 100 nF) it is 1.259051e-06 against 1.598884e-06,
  21 % less. The rows of the spectrum were not compared.
- **With KLU and `option noopac`, an ac analysis fails.** A linear
  circuit (a source, two resistors, two capacitors, an inductor, a
  controlled source) with `.option noopac` and `.ac dec 2 1k 1meg`:
  "Error (Factor Complex): KLUnumeric object is NULL. A problem
  occurred", "Error (Factor Complex): KLUsymbolic object is NULL. A
  problem occurred", "doAnalyses: impossible error - can't occur",
  "run simulation(s) aborted". With Sparse it has its 7 rows. On this
  build and on upstream 45.2. Not looked into.
- **An ac analysis behind an operating point that the transient
  fallback found has other values.** Met with KLU, where the
  fallback was needed, on a transistor stage with two code models:

  ```
  vcc vcc 0 dc 5
  vin in 0 dc 0.7 ac 1
  rb in b 1k
  rc vcc c 1k
  cl c 0 10p
  q1 c b 0 qmod
  .model qmod npn(is=1e-15 bf=100 vaf=20 cje=1p cjc=0.5p tf=0.1n)
  a1 c g1 gblk
  .model gblk gain(gain=2.0)
  rg1 g1 0 1k
  a2 %vd(g1 0) %vd(s1 0) sblk
  .model sblk s_xfer(num_coeff=[1] den_coeff=[1e-6 1] gain=1)
  rs1 s1 0 1k
  .ac dec 2 2k 2meg
  ```

  The operating point is not found directly with either solver
  ("Warning: Dynamic gmin stepping failed", "Warning: True gmin
  stepping failed"). With Sparse source stepping finds it; with KLU
  "Warning: source stepping failed", "Note: Transient op finished
  successfully". The ac analysis behind it: the voltage of the base at
  the first frequency is 2.224691e-02 with KLU and 8.455701e-01 with
  Sparse, and `@q1[gpi]` reads 2.872202e-02 against 1.826340e-04,
  while `@q1[gm]` is 2.165861e-02 with both. An `op` by a command
  behind the run has 6.952762e-01 V at the base and 1.826340e-04 for
  `@q1[gpi]` with both solvers. Upstream 45.2 with KLU: 1.429572e-02
  and 5.114856e-02. By reading only, not confirmed by a change: what
  the last step of the transient left in the device, the conductance
  with the capacitance of the junction in it, is what the ac analysis
  loads. If so it is not a matter of the solver, and a circuit whose
  operating point needs the fallback has a wrong ac, noise and
  S-parameter analysis with Sparse too. A wrong result without a
  message; not looked into further here. Confirmed and repaired
  since, with either solver: `0115`.
- **`reset` drops the solver that a command chose.** `option klu`,
  `op` ("Using KLU as Direct Linear Solver"), `reset`, `op`: "Using
  SPARSE 1.3 as Direct Linear Solver". On upstream 45.2 too. A solver
  that the deck or an init file names was not tried.
- **A noise analysis does not read what its solution returns.**
  `NOISEan()` calls `NIacIter()` and drops the result
  (`noisean.c:459`). On the circuit whose complex matrix is singular,
  `.noise v(a) i1 lin 3 1k 3k`: with Sparse ngspice ends with
  "spsolve.c:412: spSolveTransposed: Assertion `IS_VALID(Matrix) &&
  IS_FACTORED(Matrix)' failed", exit status 134, on this build and on
  upstream 45.2; with KLU it prints "Error (ReFactor Complex):
  KLUnumeric object is NULL. A problem occurred" twice and leaves two
  plots, exit status 0. Before the change and after it. So no deck
  ends a noise analysis inside its loop with an error. A repair would
  change what Sparse does, which this issue does not.
- **An analysis behind a `.sens` card in the same run**, issue `0096`,
  open. The stage with `.sens v(c)` and `.stb vprb dec 1 1k 100k`:
  with Sparse "Warning: singular matrix:  check nodes vcc and
  vcc#branch", "malloc(): unsorted double linked list corrupted",
  exit status 134; with KLU it runs. With `.sens v(c)` and
  `.sens v(b)`: 134 with both. With `.sens v(c) ac dec 1 1k 100k` and
  that `.stb` card: 134 with Sparse, and it runs with KLU. With
  `.sens v(c) ac dec 1 1k 100k` and `.sens v(c)`: 134 with both. And
  an analysis that is resumed stands behind the sensitivity analysis
  of its run: `.ac dec 2 1k 100k` and `.sens v(c)`, `stop after 2`,
  `run`, `resume` ends with a signal with Sparse (134 in one session,
  139 in another), before the change and after it, and with KLU now
  (Resolution 2). Changed later by issue `0135`: the sensitivity
  analysis begins when the resumed ac analysis has ended, status 0
  with either solver, and the noise arm of the test resumes. For
  this reason, when this issue was written,
  no deck of the tests has a `.sens` card with an `.sp` or a `.stb`
  card, and the noise arm of `klu-complex-pause.cmd` does not resume.
- The ac sensitivity analysis leaves the devices bound to the complex
  values where it ends too (`cktsens.c:516-537`; nothing binds them
  back). No deck was found that this breaks: of the cards that stand
  behind it in a run, the stability analysis binds the devices itself
  and runs with KLU, and an S-parameter analysis needs RF ports, which
  a sensitivity analysis does not get through (`0108`). A periodic
  steady state analysis behind it was not tried.
- A sensitivity analysis of a circuit with an RF port ends ngspice
  (`0108`, "Also Met"), so the deck of the S-parameter test with a card
  of every analysis has no `.sens` card.
- With the probe in the base lead of the stage, as in the deck of the
  summary, the stability analysis says "the loop gain is zero at every
  frequency: is the probe in a feedback loop?" and the margins are no
  numbers, with both solvers. The stage of the tests has a loop.
- A transient of the stage differs between the two solvers by up to
  1.5e-08 of the value (the current of the input source), with the
  same number of rows, in a transient by a command of its own and
  before the change too.
- `option rshunt` in an ac analysis with KLU, the devices of CIDER,
  the pole-zero analysis and the values of a device behind a
  distortion analysis (`0112`, "Also Met"): not looked at again.
