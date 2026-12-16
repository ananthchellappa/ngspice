# Issue: A Negative Noise Power of a Verilog-A Model Is Used as a Positive One Without a Word

## Status

One defect, written down on 2026-12-16. It is not of this branch: the
line is upstream ngspice's, commit `a1210a257` of 2024-03-26 ("use only
magnitudes in ac noise analysis even if openvaf compiled models deliver
negative noise contributions"), and it was put there on purpose.

| | defect | state on branch `ver_55`, 2026-12-16 |
| --- | --- | --- |
| 1 | A noise source of a Verilog-A module whose power is negative counts as a positive power of the same size, and nothing says so | fixed by a warning; the magnitude is still what is used |

## Summary

`tests/osdi/negnoise.va` has a resistor with a white noise source
"extra" whose power is the parameter `pw`:

```
vin in 0 dc 0 ac 1
r1 in out 1k
.model mneg negnoise r=1k
n1 out 0 mneg pw=-2e-23
```

```
noise v(out) vin dec 1 1k 100k 1
print noise1.onoise_n1_extra
alter n1 pw = 2e-23
noise v(out) vin dec 1 1k 100k 1
print noise3.onoise_n1_extra
```

Both analyses have 2.236068e-09 V per root Hz for the source at every
point, which is sqrt(2e-23) * 500 Ohm, and the same output noise,
3.645276e-09. The build of `3141716e7` prints nothing about the power
that the module handed back.

## Impact

The power of a noise source that is not correlated with another is not
negative. A module that hands back a negative one has an error in its
equations or in its parameters: a difference of two terms, a fitted
coefficient with the wrong sign, a parameter outside the range the
model was made for. The noise analysis then has more noise than the
equations of the module say, where they say less, and the user is not
told that the result is not what the model says. The same holds for the
noise figure of an S-parameter analysis.

## Root Cause

`OSDInoise()` in `src/osdi/osdinoise.c`, in the arm `N_CALC` / `N_DENS`.
`descr->load_noise(inst, model, data->freq, noise_dens)` fills
`noise_dens[]` with one power for each noise source of the instance,
and the first statement of the loop over the sources is

```
noise_dens[i] = fabs(noise_dens[i]);
```

The sign of `noise_dens[i]` is dropped there, before anything has
looked at it. Everything behind that line works on the magnitude: the
gain to the output, the vector of the source, the sum of the instance,
the integration over the frequency, and the noise matrix of the
S-parameter analysis. No path reports that the module said something
else.

## Acceptance Criteria

- A noise source whose power comes back negative from `load_noise()`
  is named in one line, on the stream of the loader's other warnings:
  the source by its name in the descriptor, the first instance and the
  frequency at which the power was negative, and that the magnitude is
  used.
- One line for a source of a model (one `.model` card) in an analysis:
  not one for each frequency, not one for each instance. A second
  analysis has its line again: a second command, an analysis behind
  `reset`, the second `.noise` card of one run.
- The noise of an S-parameter analysis (`sp ... 1`) has the same line,
  once for each such analysis.
- A source whose power is never negative has no line. A deck without
  such a source prints what it printed.
- No number of the analysis changes.

## Resolution

A warning, and nothing else: the magnitude is still what the analysis
uses, in every one of its outputs. That was left as it is because the
line is upstream's and deliberate, and models in use may hand back such
powers and rely on what ngspice makes of them; a result that changed
without a change of the deck would be the greater harm. What was
missing is that the user is told.

`negative_power()` in `src/osdi/osdinoise.c` is called for a power
below 0 ahead of the `fabs()` and prints, with `fprintf(stderr, ...)`
as the loader's other warnings of an analysis do (`osdiaccept.c`,
`osdievent.c`):

```
Warning: n1: the noise source "extra" (model mneg) has a negative power, -2e-23, at 1000 Hz. Its magnitude is used, here and wherever an instance of that model has it negative in this analysis.
```

What has been named is kept with the circuit: `noise_neg_told` in the
loader's own data of an instance (`OsdiExtraInstData`,
`src/osdi/osdidefs.h`), one flag for each noise source, allocated when
the first negative power is seen. The first instance of a model keeps
the flags for all the instances of that model. They are freed

- when a noise analysis starts, in `N_OPEN` of the spectra: the
  analyses of one run share one setup of the circuit, and each has its
  lines;
- with the setup and with the instance, in `free_setup_data()` of
  `src/osdi/osdisetup.c`, which `OSDIunsetup()` and `OSDIdelete()`
  call: a new command sets the circuit up anew, and `reset`, `remcirc`,
  `quit` and `ngSpice_Reset()` of the shared library delete the
  instances.

There is no static variable. How the memory of an instance is
allocated and handed out is not changed: the struct has one pointer
more, which starts as 0 with the rest of it.

What was found out on the way:

- Threads. `OSDInoise()` is never called from two threads. The
  analyses call the devices one after the other on the thread that
  runs the analysis: `CKTnoise()` in `src/spicelib/analysis/cktnoise.c`
  and `CKTspnoise()` in `span.c` are plain loops over the device types,
  and the only OpenMP regions of the tree are in the loads of BSIM3,
  BSIM4, BSIMSOI and HiSIM2, in `OSDIload()` and in `cmaths`. The two
  buffers of `osdinoise.c`, which all modules share, rest on the same.
- Where an analysis starts and ends. `NOISEan()` calls `CKTnoise()`
  with `N_DENS` / `N_OPEN` once, where it starts; a resumed analysis
  does not come there again, and names no source twice. `N_CLOSE` is
  no place to clear anything: an analysis that ends with an error does
  not reach it, and `OSDInoise()` returns from it at the first
  instance.
- `.noise` and `noise`. The command makes a `.noise` card of its words
  (`if_run()` in `src/frontend/spiceif.c`) and both end in the job
  whose function is `NOISEan()`. They differ in the setup: a command
  sets the circuit up anew, and the cards of one run share a setup.
  A batch run (`ngspice -b`) of a deck with a `.noise` card has the
  line once (by hand).
- The integrated noise. `INT_NOIZ` / `N_CALC` does not call
  `load_noise()` again: it writes out what the pass over the
  frequencies has integrated. The line cannot come twice from it.
- The S-parameter analysis with noise calls `OSDInoise()` with
  `N_DENS` / `N_OPEN` and then `N_CALC` at each frequency, through a
  routine of its own (`CKTspnoise()` in `span.c`), and the `fabs()`
  stands ahead of its branch: it has the same line, once for each
  analysis. `tests/osdi/noise-negative-sp.cmd` holds that, see below.

`tests/osdi/noise-negative.cmd` holds it, with the modules of
`tests/osdi/negnoise.va` (built with OpenVAF-Reloaded at `e0a8ad69`,
`tests/osdi/README`): a white and a flicker source of one instance with
negative, positive and zero powers, the spectra and the integrated
noise of the negative powers against those of the positive ones to
1e-12 and against the formula to 1e-9; two instances of one model, two
models, and the instance in the middle of three; a source that is
positive at the first point of the analysis and negative at a later
one; a second analysis, one behind `reset`, and two `.noise` cards of
one run; A, B and C of it with KLU and with Sparse. Its `.once` file
has 24 lines and its `.absent` file four.

`tests/osdi/noise-negative-sp.cmd` holds the same for the noise of an
S-parameter analysis (`sp ... 1`), with a deck of two ports and one
instance of `negnoise` between them: one line for the analysis with
the negative power; with the positive power no line, and `NF`, `Rn`,
`NFmin`, `SOpt` and the four entries of the noise matrix `Cy` of the
ports equal to those of the negative power to 1e-12; with a power of 0
no line, and `Cy_2_2` less by the magnitude of the power as the port
sees it, 2e-23 * 100 / 441, to 1e-9; a second analysis with its line;
that much with KLU and with Sparse; and three cards of one run, an
S-parameter analysis with noise, a noise analysis and a second
S-parameter analysis, each with its line. Its `.once` file has seven
lines and its `.absent` file one. `tests/osdi/Makefile.am` lists the
test under `SP_WANTED`: a build configured with `--disable-sp` has no
such analysis.

On the build of `3141716e7` the run of each test ends with status 0,
since the numbers are the same, and the driver fails the first with
its 24 lines missing and the second with its seven. Each of these
fails on the fixed build: flags that are not freed when an analysis
starts (the lines of the analysis that runs second of two cards are
missing, and in the second test those of the two S-parameter analyses,
which run behind the noise analysis of the three cards), flags that
each instance keeps for itself (two lines for the two instances of one
model), a wrong value in a formula of either test, the negative powers
left in the run that is to have positive ones (a second line at the
same frequency), a power left negative in the run that is to have
none, a positive power of another size in the S-parameter analysis
that is compared with the negative one, and a line of the `.absent`
file that is printed. Flags that are not freed with the setup pass the
tests; valgrind has them as 24 bytes in 8 blocks, definitely lost, in
a session of five `noise` commands and a `run` of two `.noise` cards,
seven analyses, with `reset` and `remcirc`, and nothing lost on the
fixed build.

The numbers against the build of `3141716e7`: the plots of sixteen
analyses (the decks of the test with negative and with positive
powers, KLU and Sparse, spectra and integrated noise) written as ASCII
raw files with 16 digits are the same files on both builds, and the
logs of the two runs differ in the warning lines alone.

`tests/osdi`: 129 PASS (127 before). `tests/lint`: 2 PASS. The whole
suite and the shared library were not run here; this tree does not
build the library.

## Not Changed

- The magnitude of a negative power is what counts, see above.
- A power that is not a number, or infinite. `fabs()` leaves a NaN a
  NaN and the new test, `< 0`, is false for it: no line. The spectra,
  the vector of the source and that of the instance are `nan` at that
  point and the integrated noise is `nan`, with no message, as before
  (by hand, `negnoise_v` with `pw = 1e400` and 0 V at its third
  terminal, the same output on both builds). An infinite power gives
  `inf` in the spectra and `nan` in the integrated noise, whatever its
  sign, as before. One of plus infinity has no line. One of minus
  infinity is below 0 and has the line, which names the power as
  `-inf`: the line is all that the two builds differ in (by hand,
  `negnoise_v` with `pw = 1e200` and with `pw = -1e200`, and 1e200 V
  at its third terminal). No test holds what an infinite power or one
  that is not a number gives. A parameter cannot be given a NaN by a
  deck: the card is refused.
- In a noise analysis the variable `hertz` of a B source is the
  frequency of the point before, and what the circuit had before the
  analysis at the first point: `NOISEan()` solves the operating point
  of a frequency ahead of setting `CKTomega`, where `ACan()` sets it
  first. Part C of the test rests on a B source of `hertz` and takes
  either order. Seen on the way and not looked into further.
- A white or a flicker source keeps its sign over the frequency, so no
  module of the test has a source that changes its sign by itself;
  part C has one whose power follows a voltage of the circuit.
