# Issue: The Sensitivity to a Verilog-A Model Parameter Whose Default Reads an Instance Parameter Is Wrong, Without a Word

## Status

Resolved on 2026-12-17 on branch `ver_55`, on top of commit
`eb6233224`, in `src/spicelib/analysis/cktsens.c` and
`src/osdi/osdiparam.c`.

- With a library that hands out the value an instance works with, which
  OpenVAF-Reloaded does from its commit `d6a432af` on, the analysis
  asks the instance and steps from that value: -1 for every instance
  of the deck below. `tests/osdi/sens-kept.cmd` holds it.
- With a library that does not, the analysis cannot know the value. It
  finds out which instances do not work with the value that their
  model answers, leaves the parameter of those out of its plot, and
  says so in one warning for an analysis: no wrong number, and no
  number. `tests/osdi/sens-kept-leftout.cmd` holds it. Such a library
  has to be compiled again for the sensitivity.
- The same is found out, and said, where the library hands out a value
  that the instance does not work with: a module that takes another
  number in the place of a parameter which no card gives. Every
  parameter of a Verilog-A model is tried, each alone. Both came out of
  the review of the first form of this cure, the same day; the same
  test holds them.

What is not cured is under "What Stays Open": a module that replaces a
parameter which is not given in its evaluation, from a voltage, and
not in the code that sets the instance up, still has a wrong number
without a message.

Found on 2026-12-16 on branch `ver_55`, on the build of `48f5216ee`,
while issue `0099` was looked into, and written down the same day.
Measured with the module `pdep` of `tests/osdi/pdep.va` in
`tests/osdi/pdep_compact.osdi`, which OpenVAF-Reloaded `e0a8ad69`
compiled, with Sparse and with KLU, and again on 2026-12-17 on the
build of `eb6233224`: the same table, with that library and with one
that `d6a432af` compiled of the same source. So the defect showed with
every library that works such a default out for each instance, which
that compiler is said to do from its commit `5962000d` on (issue
`0099`). That the analysis asks the model for the value of a model
parameter is old, and upstream's. How it was with a library of a
compiler before `5962000d` was not measured: none was at hand.

## Summary

A Verilog-A module may have a model parameter whose default reads an
instance parameter:

```
(* type="instance" *) parameter real w = 1;
parameter real p = 2*w;
```

An instance with `w` = 4 works with `p` = 8. The model data of the
module has a `p` of its own, which is 2 where no card gives `p`: twice
the default of `w`, whatever `w` a card gives (issue `0099`, "Limits").
The sensitivity analysis takes the 2 of the model for the value of `p`,
and prints the effect of a step from what the instance works with to
2.000002, divided by 0.000002.

The deck is that of the test of `0099`,
`tests/osdi/instparam-default.cir`. Each instance has a source of 1 V
at its terminal a, where the module draws `p` siemens: the current of
the source `va<k>` is -`p` ampere, and its sensitivity to `p` is -1.

```
set num_threads = 1
osdi pdep_compact.osdi
source instparam-default.cir
sens i(va1)
print n1:p n1_w
```

and so on for the other five, with `option sparse` or `option klu`
behind the `source`, as commands of `ngspice -p -n` in the
environment that `tests/osdi/README` gives for a run by hand
(`ngspice_vpath` and `NGSPICE_OSDI_DIR` name `tests/osdi`):

| instance | `w` from | `p` in the module | `@model[p]` | `n<k>:p` of `sens i(va<k>)` | right |
| --- | --- | --- | --- | --- | --- |
| n1 | the model card, 4 | 8 | 2 | 2.999999e+06 | -1 |
| n2 | its own line, 4 | 8 | 2 | 2.999999e+06 | -1 |
| n3 | no card | 2 | 2 | -1 | -1 |
| n4 | the model card, 4 | 8 | 2 | 2.999999e+06 | -1 |
| n5 | its own line, 3, beside the 4 of the card | 6 | 2 | 1.999999e+06 | -1 |
| n6 | the model card, 4, and `p=5` on it | 5 | 5 | -1 | -1 |

Sparse and KLU have the same numbers. The small-signal form has them
too: with `ac 1` on the source, `sens i(va4) ac lin 1 1k 1k` has
2.999999e+06 for `n4:p`, and `sens i(va3) ac lin 1 1k 1k` has -1 for
`n3:p`.

There is no message. The other vectors of the same plots are right:
the sensitivity to `w` (`n<k>_w`) is -2, and 0 for n6, whose `p` is
given. The circuit is as it was behind the analyses: an `op` has 8, 8,
2, 8, 6 and 5 again, and `@model[p]` is 2, and 5 for the model of n6.

## Impact

- A sensitivity that is wrong in sign and by six orders of magnitude,
  in a plot whose other numbers are right, for every instance that
  works with another value of such a parameter than its model answers:
  every instance whose instance parameter is not the default, where no
  card gives the model parameter.
- A model parameter that a card gives, and an instance that has the
  default of the instance parameter, are right.
- Which models have such a parameter was not looked up. A default of a
  model parameter that reads the width or the length of the instance is
  of this kind.

## Root Cause

In what the analysis takes for the value of a model parameter. With
this library it has nothing else to take.

- The analysis takes one instance at a time, alone with its model
  (`sgen_next()`, `src/spicelib/analysis/cktsgen.c`), and for a model
  parameter asks the model: `sens_getp()`
  (`src/spicelib/analysis/cktsens.c`) calls `OSDImAsk()`
  (`src/osdi/osdiparam.c`), which is
  `access(NULL, model, id, ACCESS_FLAG_READ)`. For `p` that is the `p`
  of the model, 2.
- It loads the instance as it is, with the 8 that `setup_instance`
  worked out. Then it gives the model the value plus a millionth of it,
  2.000002, through `OSDImParam()`,
  `access(NULL, model, id, ACCESS_FLAG_SET)`, which makes `p` a given
  parameter of the model, has the module set up again, and loads once
  more. `setup_instance` copies a given `p` of the model into the
  instance (issue `0099`, "Root Cause"), so that load is one with
  2.000002.
- The difference of the two loads is taken for the effect of 0.000002:
  (8 - 2.000002) / 0.000002 is 2.999999e+06, and
  (6 - 2.000002) / 0.000002 is 1.999999e+06 for n5. Where the instance
  works with the 2 of the model, n3, and where the card gives `p`, n6,
  the step is 0.000002 and 0.000005 and the number is right.
- Behind the second load the analysis puts back what the two calls
  changed in the model and in the instance (`struct kept`), so `p` is
  no longer given and the circuit is as it was.
- The library does not hand out the `p` of an instance: `access()`
  returns the `p` of the model for that parameter, and `NULL` with
  `ACCESS_FLAG_INSTANCE` (issue `0099`, `tests/osdi/README`). So
  ngspice cannot ask what the instance works with.

Not measured when this was written: a module in which a second model
parameter reads the first (`next = 3 * fixed`, `fixed = 2 * w`), a
`.sens` card in a batch run, more than one thread, and the shared
library. All but the last were measured with the cure: see
"Resolution".

## Acceptance Criteria

1. The sensitivity to a model parameter whose default reads an instance
   parameter is the derivative at the value that the instance works
   with: -1 for `n<k>:p` of every instance of the deck above, in the
   operating-point form and in the small-signal form, with KLU and with
   Sparse. Where ngspice cannot know that value, it says so, and the
   plot has no wrong number in the place.
2. The numbers that are right now are the same: `n3:p` and `n6:p`, and
   the sensitivities to `w`.
3. The circuit behind the analysis is as it was before it.

## Resolution

### What a library says

The session that works on the compiler changed what `access()` answers,
in its commit `d6a432af`; its statements, as far as this change rests on
them, each measured here with a few lines of C that call a library as
the loader does (`tests/osdi/README` has the table):

- `access(inst, model, id, ACCESS_FLAG_INSTANCE)`, without
  `ACCESS_FLAG_SET`, for a parameter of the model that the module keeps
  in each instance, returns a pointer to the value that this instance
  works with: 8 for `p` of an instance with `w` = 4, where the model
  answers 2. Before `d6a432af` it returned `NULL`.
- For a parameter that the module keeps in the model alone it returns
  `NULL`, as before. The descriptor has no mark for the one or the
  other, and `OSDI_VERSION` and the size of the descriptor are what
  they were: the call is the only way to know, and a `NULL` does not
  say whether the library is an old one.
- The pointer is for reading. It holds from `setup_instance` to the
  next change of a parameter of the model or the instance, and shows 0
  before the first `setup_instance`.
- No library of `tests/osdi` that was there before answers so: 174
  parameters of models in 53 files, `NULL` for each.

`src/osdi/osdi.h` is not changed; `ACCESS_FLAG_INSTANCE` was in it.

### The cure

`sens_getp()` (`src/spicelib/analysis/cktsens.c`) asks the model for
the value of a model parameter, as before, and then, for a Verilog-A
module, the instance: `sens_inst_value()` calls the `DEVask` of the
device, `OSDIask()` (`src/osdi/osdiparam.c`), with the number of the
model parameter. `OSDIask()` makes the call above for such a number and
answers the value of the instance, or `E_BADPARM` where the library
has `NULL`. The value of the instance is then the one that the analysis
steps from: its first load is the instance as it is, with 8, and its
second one the instance with 8.000008, which the model is given.

Why there. The value belongs to one instance, and the analysis has one
instance alone with its model when it asks; `sens_getp()` is where it
asks, for the three passes over the parameters alike. `OSDImAsk()`
still answers the number of the model: it is what `@model[p]` and
`showmod` read, and what the analysis itself asks to see that a model
is as it was (`ask_all()`, `set_again()`). `OSDIask()` was never called with the number of a model
parameter: the table of an instance does not have them, so no command
reaches it (`@n1[p]` is "no such parameter", as before). `cktsgen.c`
is not changed.

Behind the second load the analysis sets the model to the value it
stepped from, 8, and puts back the bits that its two calls changed
(`struct kept`): the model has 2 again, not given, the module sets the
instance up, and the instance has its 8 from `w` again. That was so
before the change and is not touched.

### Where the instance does not work with the value

With `NULL` the analysis has the number of the model. That is the
value of the instance for a parameter that the module keeps in the
model, and it is not for `p` in a library of a compiler from `5962000d`
to before `d6a432af`: the wrong numbers of the table. And a value that
a library does hand out need not be what the instance works with: a
module may take another number in the place of a parameter which no
card gives, `if ($param_given(p)) x = p; else x = 3 * w;`. The second
load of the analysis gives the parameter, so with either kind of
library the step is then one from that other number to the moved
value.

The analysis finds out by trying what its second load does, with the
value unchanged (`given_differs()`): it gives the model the value that
it has for the parameter, which is the one of the instance where the
library hands that out and the one that the model answers otherwise,
has the module set the instance up, and holds what the instance holds
then against what it held. Nothing is loaded. An instance that is
another one does not work with that value, and what it works with is
not known. The model and the instance are put back as behind a
perturbation. The trial is made for every parameter of a Verilog-A
model that the analysis moves, and for each alone, as the second load
gives the model each alone (`sens_value_holds()`).

This is not the comparison of two loads that this file named before.
A parameter of this kind is one that the setup code of the instance
works out, so the instance differs behind that code already, and the
comparison needs no load, no matrix and no solution. It was tried on
every real parameter of every model in the 53 libraries, with the
parameters of the instance at their defaults: all 134 leave the
instance as it was. What it does not see is under "What Stays Open".

The first form of this cure made no trial where the library hands out
a value, and tried the parameters of an instance all at once, each
alone only where that made the instance another one. Its review found
a wrong number without a message behind each of the two, with modules
that are in `tests/osdi/pkept.va` now, and both were dropped:

- `pk_both` has `p = 2 * w` and works with `3 * w` where no card gives
  `p`. The library hands out 8 for an instance with `w` = 4, and the
  instance works with 12. The step from 8 to a given 8.000008 switched
  the module from 12 to `p`: 9.999984e+06 for `nk1:p` (7.0e+07 on the
  build of `eb6233224`, which stepped from the 2 of the model).
- `pk_pair` works with `b1` where a card gives `b1`, with `5 * a1`
  where a card gives `a1` and not `b1`, and with 3 where no card gives
  either; the model answers 1 for `a1` and 3 for `b1`. With both given
  so, the instance is what it is with neither, and the trial of all at
  once passed the two. With `a1` alone given, as in the second load,
  the instance is another one: -1.60001e+07 for `np1:a1`, as on the
  build of `eb6233224`, where -9 is the number of an instance that
  works with 3 (`np2`, whose card gives `b1 = 3`).

What it costs, in calls of the setup code of one instance
(`setup_model` and `setup_instance`), once in an analysis and not once
for each frequency: one call for an instance, ahead of the trial of
the first of its model parameters, and two for each model parameter,
one with the value given and one with the model put back. For
comparison, the analysis itself makes four such calls and two loads
for each parameter at each frequency. No load is added for any
parameter.

Measured on five decks, with KLU and one thread: the time of one
`sens i(va1)` on the build of `eb6233224` and on this one, the median
of 18 analyses of each, six runs of three with the two builds in turn,
on a machine under a load of 12 to 13.

| deck | before | after |
| --- | --- | --- |
| 300 instances of `pk_plain`, one model parameter each, in a library of `d6a432af` | 0.037 s | 0.037 s |
| 300 of `pdep` at the default `w`, in the older library | 0.103 s | 0.107 s |
| 300 of `pdep` with `w=4`, in the older library: 300 parameters are left out | 0.104 s | 0.097 s |
| 300 of `pdep` with `w=4`, in a library of `d6a432af`: 300 parameters whose value is handed out | 0.101 s | 0.107 s |
| 100 instances of a module with 40 plain model parameters, written for this measurement and not kept | 0.038 s | 0.045 s |

The first four are within the scatter of the 18 (0.028 to 0.047 s for
the first, 0.080 to 0.157 s for the fourth on the build before). The
last one, 4000 model parameters, takes 17 % longer by the medians and
24 % by the least of the 18, 0.031 s and 0.038 s: the trial is about
1.6 microseconds for a parameter there. These modules are small, and
the setup code of a large model is not. Two large models were measured
with libraries of OpenVAF-Reloaded that were on the machine and are
not in the tree, each with a model card that gives nothing, the
sensitivity of the drain current, `sens i(vd)`, KLU and one thread:

- PSP 103 (a library of OSDI 0.4), ten transistors of one model, 797
  values each: the 7970 values are the same before and after, to the
  last printed digit, and none is left out. 0.43 s before and 0.49 s
  after, the least of three alternating runs under a load of 17.
- BSIM-BULK 106 (a library compiled on 2026-12-17), one transistor:
  956 values before and 955 after, and the 955 are the same. `n1:cf`
  is left out with the warning, where it was 0 before: the module has
  `if (!$param_given(CF)) CF_i = ...`, a fringe capacitance of its own
  where no card gives CF.

What the trial costs on BSIM6, BSIMCMG, BSIMIMG, HiSIM2, HiSIMHV and
HiSIMSOTB, which the session that works on the compiler names beside
BSIM-BULK as models with a parameter that is kept for each instance,
was not measured. By the count above it is two calls of the setup code
more beside four calls and two evaluations, for each model parameter
of each Verilog-A instance, in an analysis at DC, and a smaller share
of an analysis at several frequencies.

The decision. A parameter whose value in the instance is not known is
left out of the analysis and of its plot, as one that the words of the
command do not name, and one line says so for an analysis, whichever
of the kinds above its parameters are of:

```
Warning: sens: no sensitivity is worked out for 4 model parameter(s) of Verilog-A modules; they are left out of the result (the first of them is n5:p). The module sets its instance up differently once such a parameter is given, so a step of its value is no derivative. A parameter that the model card gives is worked out.
```

The first is the first in the order in which the analysis takes the
instances. The other way would have been the derivative at the value of
the model, with both loads given, and a warning: that is -1 on this
deck and a wrong number in a module that is not linear in the
parameter, so it was not taken.

### The table again

The deck and the commands of "Summary", on 2026-12-17, with Sparse and
with KLU, which agree in every cell:

| instance | `p` in the module | before, either library | after, library of `d6a432af` | after, library of `e0a8ad69` |
| --- | --- | --- | --- | --- |
| n1 | 8 | 2.999999e+06 | -1 | left out |
| n2 | 8 | 2.999999e+06 | -1 | left out |
| n3 | 2 | -1 | -1 | -1 |
| n4 | 8 | 2.999999e+06 | -1 | left out |
| n5 | 6 | 1.999999e+06 | -1 | left out |
| n6 | 5 | -1 | -1 | -1 |

"Before" is the build of `eb6233224`: the library of `d6a432af` has the
numbers of the older one there, since ngspice did not ask the instance.
The sensitivities to `w` are -2, and 0 for n6, in every column. The
small-signal form, `sens i(va<k>) ac lin 2 1k 2k` with `ac 1` on the
source, has the same in every cell at both frequencies.

### What the issue had not measured

With `tests/osdi/pkept.va`, compiled by `d6a432af`, whose currents are
not linear in the parameters, so that a number says at which value the
derivative was taken:

| case | before | after |
| --- | --- | --- |
| `fixed = 2 * w`, `next = 3 * fixed`, `w=4` on the card; the current at a is -`fixed`^2: `nc1:fixed` | 3.0e+07 | -16, which is -2 times the 8 of the instance (-4 at the 2 of the model) |
| the current at b is -`next`^2: `nc1:next` and `nc1:fixed` | 9.0e+07 and 2.7e+08 | -48 and -144: `next` follows a `fixed` that is moved |
| the same two in `sens ... ac`, and from a `.sens` card, by `run` and in a batch run (`ngspice -b -r`) | the same | -48 and -144 |
| an integer, `ni = 2 * nf`, and `g = 0.5 * ni`, `nf=3`; the current is -`g`^2 * `ni`: `ni1:g` | 4.8e+07 | -36. An integer is no parameter of the analysis: the plot has no `ni1:ni` |
| two threads (`set num_threads = 2`, `set osdi_threads_from = 1`) | the same | the numbers of one thread; the process has two threads behind the analysis |
| `alter nc1 w = 2`, then `altermod kc fixed = 3`, then `reset`, a `sens` behind each | not run | -8; -6 and 0 for `w`; -16 |
| a plain model parameter beside these, `q` of `pk_plain`, and a `fixed` that the card gives | -24, and -90 | the same |
| `pk_both`, `p = 2 * w` and `3 * w` in its place where no card gives `p`, `w=4`: the library hands out 8 and the instance works with 12; the current is -144 A: `nk1:p` | 7.0e+07 | left out, with the warning; -72 for `nk1_w`, and -14 for `nk2:p`, whose card gives `p = 7` |
| `pk_pair`, another instance with `a1` alone given and the same with `a1` and `b1` given: `np1:a1` | -1.60001e+07 | left out, with the warning; -6 for `np1:b1`, and -9 and -6 for `np2:a1` and `np2:b1`, whose card gives `b1 = 3` |

The shared library was not run: this tree has no build of it. The
change keeps nothing between two analyses: which instance was set up
for its trials is a variable of `sens_sens()`.

### The circuit behind the analysis

An operating point behind the analyses has 8, 8, 2, 8, 6 and 5 for `p`
in the six instances, by the currents and by the output variable, and
`@model[p]` is 2, and 5 for the model of n6, with either library. A
second `sens i(va1)` has the numbers of the first to the last digit.
Both tests hold that, and the second one the currents and the answers
of the models of `pk_given`, `pk_both` and `pk_pair` behind their
analyses. Under valgrind a run through both paths, at DC and at two
frequencies, with KLU and with Sparse, has no invalid read or write,
and loses the same bytes as the build before, 336 in 27 blocks, in the
same four places; one through the decks of `pk_both` and `pk_pair`
beside the two others 472 in 35, on either build.

### What did not change

- `tests/osdi`: 139 tests pass, the 137 that were there and the two new
  ones. No other test there prints the new warning: with each
  parameter tried alone, no model parameter of the other modules of
  that directory is left out.
- `tests/regression/pipe`: 108 pass and the one that fails is the known
  `resource-keyword-case.cmd`; `tests/regression/sens`, `model` and
  `tests/lint` pass.
- Eight decks, each with KLU and with Sparse, at DC and in the
  small-signal form, printed to 15 digits by the build before and by
  this one: the same 16331 lines, but for the date in 1256 of them, and
  no warning. They are a bipolar transistor, a diode, a MOS
  level 1 and a BSIM4 transistor with resistors, and of Verilog-A the
  modules of `sens-divider.cir`, `sens-ac-bias.cir`,
  `collapse-open-sens.cir` and the plain parameters of `sens-kept.cir`.

### Tests

`tests/osdi/sens-kept.cmd`, with `pdep_inst.osdi` (`pdep.va`, the
source of `pdep_compact.osdi`) and `pkept_compact.osdi` (`pkept.va`),
both compiled by `d6a432af`; `tests/osdi/README` has the commands and
the checksums. On the build of `eb6233224` it fails with "A, klu, 1
thread(s): sens i(va1): n1:p is 3E+06 and the sensitivity to w of n1
is -2, expected -1 and -2", and with its part A cut out with "B, klu, 1
thread(s): sens i(vca1): expected -16, 0 and -32 for nc1:fixed,
nc1:next and nc1_w ... (off by 1.875E+06 of them together)".

`tests/osdi/sens-kept-leftout.cmd`, with `pdep_compact.osdi`, the
library of `e0a8ad69` that the test of issue `0099` uses and that is
not changed, and with `pk_given`, `pk_both` and `pk_pair` of
`pkept.va`. On the build of `eb6233224` it fails with "A4, klu: sens
i(va1) n1:p left a plot, sens6, where no parameter is worked out", and
without that check with "sens-kept-leftout-dc.tmp: the analysis says 0
time(s) that parameters are left out". Its parts C and D are for the
two findings of the review. On the first form of the cure it fails
with "C, klu: sens i(vk1) nk1:p left a plot, sens8, with 9.99998E+06
for nk1:p, where no parameter is worked out", and with C cut out with
"D, klu: sens i(vp1) np1:a1 left a plot, sens8, with -1.60001E+07 for
np1:a1, where no parameter is worked out"; on the build of `eb6233224`
the two parts alone fail so too, with 7E+07 and -1.60001E+07.

## What Stays Open

- **A module that replaces a parameter in its evaluation.** The trial
  sees what the setup code of an instance works out. A module that
  takes another number in the place of a parameter which is not given,
  in its analog block and from a voltage, leaves the instance the same
  behind its setup code: the analysis works the parameter out from the
  number that it has and gives a wrong value, without a message.
  Measured with two modules of their own that are not kept, `w=4` and
  1 V: `if ($param_given(q)) qi = q; else qi = 3 * w * V(a);`, the
  current the square of `qi`, has 7.0e+07 for a plain `q`, before and
  after; the same with `p = 2 * w` in the place of `q`, whose value the
  library hands out, has 7.0e+07 before and 9.999984e+06 after, the
  step from the 8 of the instance to a given 8.000008 beside an
  instance that works with 12. The same replacements worked out in the
  setup code, `pk_given` and `pk_both` of `pkept.va`, are found and
  left out. To find the others the analysis would have to load the
  instance once more for each model parameter, with the value given
  and unchanged, and compare that with its first load: one more call
  of the setup code and one more evaluation for every model parameter
  of every Verilog-A instance at every frequency. Not built.
- **A built-in device** whose temperature routine takes another value
  for a parameter that is not given than the model answers is as it
  was. The trial is made for Verilog-A modules alone. Not looked into.
- **With a library that hands out nothing the sensitivity is not
  given** for an instance that works with another value than its
  model answers. The module has to be compiled again with
  OpenVAF-Reloaded `d6a432af` or later.
- **What the trial costs on a large model** was measured on two: on
  PSP 103 a DC analysis of ten transistors took 0.49 s where it took
  0.43 s, see "Where the instance does not work with the value". Every
  model parameter of every Verilog-A instance is tried, two calls of
  the setup code each, once in an analysis. The other large models
  named there were not measured.
- **A library of the original OpenVAF (OSDI 0.3)** was not measured:
  none was on the machine, where 189 libraries were looked at, 91 of
  OSDI 0.4 and 98 of OSDI 0.5. The analysis asks such a library the
  same way. If one had anything but NULL for a model parameter that is
  asked for the instance, the analysis would take what the pointer
  shows for the value and make the trial with it: a number that the
  instance does not work with leaves the parameter out with the
  warning.
- **A parameter that a module replaces where no card gives it has no
  sensitivity**, with any library: the analysis can move a parameter
  of a model only by giving it, and the instance is another one then.
  Where a card gives the parameter it is worked out, at the value of
  the card (`ng2`, `nk2` and `np2` of the test).
- **What a deck reads back** for such a parameter is the number of the
  model, as issue `0099` has it under "Limits": `@model[p]` and
  `showmod` are not changed.
- **An analysis that names nothing but such parameters**
  (`sens i(va1) n1:p` with the older library) leaves no plot, as one
  that names nothing but parameters of code models. The return of
  `sens_sens()` for an analysis without a parameter is upstream's and
  does not free the matrix and the four vectors of the analysis: 200
  bytes each and 11.5 kB for the matrix on this deck, by valgrind. Not
  changed.
- **The shared library** was not run.
