# Spec: `.option accuracy`, a preset of the transient analysis

## Status

Implemented on `ver_55`. This file describes the feature as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Added afterwards, for a program that drives ngspice (section 6): the
variable `curaccuracy`, which reads the preset that is in force, and the
line `option.accuracy.rule` of `ngspice --features`, which says what the
largest time step is. Nothing has changed in how the option is set or
applied, in the `Note:` line or in the run log.

Files:

| file | part |
| --- | --- |
| `src/spicelib/analysis/cktsopt.c` | the option, its three words, the mark that a method was given, `CKTaccuracyWord()` |
| `src/spicelib/analysis/cktntask.c` | the default, and the copy into the task of an analysis started by command |
| `src/spicelib/analysis/cktdojob.c` | RELTOL and the method of the preset, put on the circuit for the transient job and taken off after it; the `Note:` line |
| `src/spicelib/analysis/traninit.c` | the largest time step |
| `src/include/ngspice/optdefs.h`, `tskdefs.h`, `cktdefs.h` | `OPT_ACCURACY`; `TSKaccuracy`, `TSKmethodGiven`; `CKTaccuracy`, the `ACCURACY_` values |
| `src/frontend/com_option.c` | the line of the `option` listing |
| `src/frontend/options.c` | the variable `curaccuracy`: `cp_enqvar()` answers it, `cp_usrset()` refuses to write it |
| `src/frontend/variable.c` | `cp_vprint()`: the listing of `set` leaves out a name that is not defined |
| `src/include/ngspice/sharedspice.h` | the variable, for a caller of the shared library |
| `src/frontend/features.c`, `src/include/ngspice/features.h` | `option.accuracy.rule` and `capability.accuracy` of `ngspice --features` |
| `tests/regression/pipe/accuracy-*.cmd`, `tests/regression/pipeserver/serve-accuracy.srv`, `tests/regression/exitstatus/accuracy-bad-word.cir`, `tests/regression/features/agree-build.cli`, `other-options.cli` | the tests |

## 1. What it is

One word that stands for a set of the numerical options of the transient
analysis, after the parameter `errpreset` of Spectre's transient analysis:

```
.options accuracy=conservative
```

The words are `conservative`, `moderate` and `liberal`, in small or capital
letters. `moderate` is the default and is the simulator without the option:
a deck with `accuracy=moderate` and the same deck without the option give
the same rows with the same values. There is no second name `errpreset`.

It is an option of the simulator like `reltol`, so it is given on an option
card, with the `option` command, with `set`, or by an `option` line of a
command file that is read before the deck.

## 2. The table

r is RELTOL as it is set (1e-3 when it is not), T is tstop - tstart of the
`.tran` card or the `tran` command.

| | conservative | moderate | liberal |
| --- | --- | --- | --- |
| RELTOL | 0.1 r | r | 10 r, but not above 1e-2 and not below r |
| method | gear, unless a method is given | as set | as set |
| largest time step, no tmax on the card | tstep or T/100, the smaller | tstep or T/50, the smaller | T/50 |
| the same with `set nostepsizelimit` | T/100 | T/50 | T/50 |
| largest time step, tmax on the card | tmax | tmax | tmax |

With the defaults that is RELTOL 1e-4 and gear for conservative, and RELTOL
1e-2 for liberal. "Not below r" is for an r above 1e-2: `reltol=5e-2` with
liberal stays 5e-2. Gear is the gear of `method=gear`, with the order that
MAXORD allows.

No preset changes ABSTOL, VNTOL, CHGTOL, TRTOL, MAXORD, XMU, the ITL
options, GMIN, PIVTOL, PIVREL or BYPASS. A circuit with a code model has
its TRTOL brought to 1 (or to `xtrtol`) with every preset, as without one.

## 3. Only the transient

The preset acts on the transient analysis, its operating point at time zero
included, and on nothing else. An `op`, `dc`, `ac`, `tf` or `noise` analysis
runs with RELTOL and the method as they are set, also when it is a card of
the same deck as the `.tran` card and one `run` starts them all. The
analyses of a deck run in a fixed order with the transient in the middle (ac,
dc, op, tran, then tf, noise and the rest), so this holds for those before
it and for those behind it.

How: only the word is kept in the task (`TSKaccuracy`). `CKTdoJob()` copies
the options from the task to the circuit as before, and around the call of
the transient job, and of no other, it writes the RELTOL and the method of
the preset into the circuit and afterwards the values of the task again
(`accuracy_put_on()`, `accuracy_take_off()`). The largest step is worked out
by `TRANinit()`, which belongs to the transient job already, from
`CKTaccuracy`. Nothing is resolved when the option is read and nothing is
kept in a static variable, so the preset is one of the circuit and goes with
it.

The periodic steady state analysis (`pss`) is a job of its own and is not
changed.

## 4. Precedence

An option that is given holds, the preset fills in only what is not:

- `method=trap` or `method=gear`, given by any route, is kept by every
  preset (`TSKmethodGiven`). There is no way to take a given method back
  except to load the circuit again.
- a tmax on the `.tran` card or the `tran` command is the largest step.
- RELTOL is the exception: the preset scales the value that is set.

The order does not matter: `accuracy` before or after `method` or `reltol`,
on one card or on two, on a card with `{}` (those take another path, through
`INPdoOpts()`), on a card and with the `option` command. The preset is
worked out when a transient starts, from the options as they are then.

When `accuracy` is given more than once, the one given last holds: the later
of two cards, a card of the deck over an `option` line of a command file
read before it, the `option` command over the deck. One case is the other
way round, and it is so for every option, not only for this one: of two
`accuracy` on **one** card without `{}`, or in **one** `option` command, the
first holds (`.options reltol=1e-2 reltol=1e-4` gives 1e-2 as well). On one
card with `{}` the last holds.

`reset` builds the circuit from the deck again: the preset of the deck is
back, one given with the `option` command is gone.

## 5. What is shown

A transient with a preset other than moderate prints one line on the
standard output when it starts, with the values it runs with:

```
Note: accuracy=conservative: reltol=0.0001 method=gear maxstep=2
```

Nothing is printed for moderate, and nothing when a transient that was
stopped goes on with `resume`.

`option` without arguments has one more line, `accuracy = <word>`, behind
`epsmin`. It is the word as it is set now. The lines around it (RELTOL, the
method) show what the analysis that ran last was given, as before; after a
transient with a preset they show the values as set, not those of the
preset.

A word that is none of the three:

```
Error: option accuracy: 'fast' is none of conservative, moderate, liberal; the option is left as it was
```

and then what a bad `method=` does. On an option card and with the `option`
command a second line follows (`setAnalysisParm(options) ci_curOpt:
parameter value out of range or the wrong type`), the option keeps the value
it had, the other options of the card are taken and the run goes on; in
batch mode the exit status is 0. On a card with `{}` the deck is refused
(`Warning:  can't set option accuracy`, `Error: circuit not parsed.`).

## 6. Reading the word that is in force

The variable `curaccuracy` is the preset that is in force for the current
circuit, in small letters: `conservative`, `moderate` or `liberal`. It is
the word that `option` without arguments lists as `accuracy = <word>`,
the one that the next transient takes.

It is there for a program that drives ngspice and sets another preset for
one analysis. Such a program keeps the word and puts it back:

```
set kept = $curaccuracy
option accuracy=liberal
tran 1 200
option accuracy=$kept
```

A transient behind these lines has the rows and the values that it has
without them.

The variable `accuracy` does not serve for this. It is the word as a card
or a command wrote it, kept with the circuit. A deck without the option
has no such variable, though its preset is moderate. A word that was
refused stays in it: after `option accuracy=fast` it reads `fast` and the
preset is what it was. And a name typed in capital letters is a second
variable: after `option ACCURACY=Liberal` the preset is liberal,
`$ACCURACY` reads `Liberal` and `$accuracy` what it read before.

| | `$curaccuracy` |
| --- | --- |
| a deck without the option | `moderate` |
| a card, with or without `{}`, the `option` command, `set accuracy=` | the word, in small letters; of several the one that holds (section 4) |
| a word that is refused, typed or on a card | the word that was in force before it |
| `reset` | the word of the deck |
| an `option` line of a command file that is read before the deck | that word, for a deck without a card of its own |
| more than one circuit | the word of the current circuit; it changes with `setcirc` |
| no circuit is loaded | not defined: `$?curaccuracy` is 0 and `echo $curaccuracy` says `Error: curaccuracy: no such variable.` |

It is the preset as it is set, the one that a transient takes when it
starts. What a preset does that is given while a transient is stopped is
in section 9.

How: `cp_enqvar()` (`options.c`) answers the name at every read with
`CKTaccuracyWord()` of `TSKaccuracy` of the default task of the current
circuit, which is where `option` without arguments takes its line from.
Nothing is kept anywhere else, so there is nothing that a `reset`, another
circuit or, in the shared library, `ngSpice_Reset` could leave behind.
Batch mode, `ngspice -p`, `--pipe-server` and the shared library replace
a variable in a command in the same place, so the variable is the same in
all of them. For a caller of the shared library it is described in
`sharedspice.h`, behind `curcasemode`.

It cannot be written. `set curaccuracy=liberal` and `option
curaccuracy=liberal` say `Error: curaccuracy is a read-only variable.`,
`unset curaccuracy` says `Error: curaccuracy is read-only.`, and nothing
changes; the option is written under its own name. Nothing else answers
for the name either: a card `.options curaccuracy=liberal` is no option
and is passed over, and the `Option:` line of a raw file that is loaded
gives the name no value, with a circuit and without. The name is taken in
small and in capital letters, as `curplot` and `curcasemode` are, and
`set` without arguments does not list it, as it does not list
`curcasemode`; where such a card or raw file has brought the name, the
listing has it with the word of the preset (`+ curaccuracy moderate` for
a card, `* curaccuracy moderate` for a raw file). While no circuit is
loaded only a raw file can have brought the name, and the variable is not
defined: the listing leaves the name out then and says nothing about it
(`cp_vprint()`, `variable.c`, which lists from the environment of a plot
or of a circuit only a name that can be read).

An executable has the variable when `ngspice --features` prints
`capability.accuracy=2` or more (`doc/claude/specs/features-switch.md`).
With `capability.accuracy=1` it has the option and not the variable:
there `$?curaccuracy` is 0 with a circuit too.

`ngspice --features` also has the line `option.accuracy.rule`, which says
in one sentence what the rows "largest time step" of the table of
section 2 say. The largest time step is no option of its own, so the
sentence stands under the option whose word changes it:

```
option.accuracy.rule=with no tmax on the .tran card the largest time step of a transient is tstep or (tstop-tstart)/50, the smaller, without the option, which is accuracy=moderate; tstep or (tstop-tstart)/100, the smaller, under accuracy=conservative; (tstop-tstart)/50 under accuracy=liberal; tstep does not count when the variable nostepsizelimit is set; a tmax on the card holds
```

## 7. Spectre, and what has no counterpart here

Source: the description of the `tran` analysis in the "Spectre Circuit
Simulator Reference" (release 23.1) and the chapter on the analyses of the
Spectre user guide. There `errpreset` sets five things:

| errpreset | reltol | relref | method | maxstep | lteratio |
| --- | --- | --- | --- | --- | --- |
| liberal | 10 times the value given, 0.01 at most | sigglobal | trapgear2 | T/50 | 3.5 |
| moderate | the value given | sigglobal | traponly | T/50 | 3.5 |
| conservative | 0.1 times the value given | alllocal | gear2only | T/100 | 10 |

An earlier release (7.2) has `gear2` and T/10 for liberal.

Taken over: the factor of RELTOL and its bound of 1e-2, T/50 and T/100, gear
for conservative, moderate as the default, an option that is given holds,
the values of the run are printed. Not taken over, because ngspice has
nothing that corresponds:

- **relref.** It chooses what the relative tolerance is relative to: the
  largest value any signal has had (sigglobal), or the largest this signal
  has had (alllocal). The Newton test of ngspice (`NIconvTest()`, and the
  test of each device) compares every unknown with its own value at this
  point and nothing else. That is stricter on small signals than either,
  and there is no option for it.
- **traponly, gear2only, trapgear2.** ngspice has `trap` and `gear`, and
  both drop to order 1, backward Euler, at the first point behind every
  breakpoint (`dctran.c`). There is no method that stays at order 2 and none
  that changes between the trapezoidal rule and gear by itself. So moderate
  and liberal leave the method as it is set, and conservative has `gear`.
- **the signals of the truncation check.** Spectre checks more signals the
  stricter the preset is. ngspice checks the charge of every capacitor and
  the flux of every inductor against a tolerance of the current
  (`CKTterr()`), in the same way with every preset. The check of node
  voltages against a prediction (`newtrunc`) is there only in a build with
  `--enable-predictor`.
- **lteratio is not TRTOL.** Both multiply the tolerance of the truncation
  check, but the quantities checked are not the same, and the default of
  TRTOL is 7 (1 with a code model), not 3.5. A preset leaves TRTOL alone.
  Conservative in Spectre tightens the Newton test by 10 and the truncation
  check by 3.5 (lteratio 10 on a tenth of reltol, where moderate has 3.5 on
  the whole); here both follow RELTOL and are tightened by 10.
- **maxstep.** Spectre has no limit from the step of the output. ngspice
  limits the step to tstep when tstep is below T/50; moderate keeps that,
  liberal drops it. Spectre takes the smaller of a given maxstep and the
  value of the table; here a tmax that is given is taken as it is written.
- `errpreset` is a parameter of each `tran` statement there, and the
  periodic and envelope analyses have tables of their own. Here it is an
  option of the circuit for its transient analyses.

So the same word does not give the same time points as in Spectre.

## 8. Measured

Three decks of `tests/general`, the `tran` command with the values of the
deck's card, the preset given with the `option` command, one thread, Sparse.
The time is the transient analysis time of `rusage`, the smallest of three
runs; these are milliseconds on a loaded machine and say little. The counts
are the same in every run.

| deck | preset | accepted | rejected | iterations | time |
| --- | --- | --- | --- | --- | --- |
| `schmitt.cir`, `tran 10ns 1000ns` | conservative | 210 | 51 | 621 | 1.22 ms |
| | moderate | 138 | 11 | 482 | 0.75 ms |
| | liberal | 76 | 1 | 456 | 0.62 ms |
| `mosmem.cir`, `tran 20ns 2us` | conservative | 167 | 10 | 358 | 1.04 ms |
| | moderate | 150 | 9 | 325 | 0.92 ms |
| | liberal | 94 | 3 | 198 | 0.57 ms |
| `fourbitadder.cir`, `tran 1ns 6ns` | conservative | 110 | 0 | 229 | 18.05 ms |
| | moderate | 59 | 0 | 124 | 9.28 ms |
| | liberal | 59 | 0 | 118 | 8.93 ms |

In the third deck tstep is above T/50, so moderate and liberal have the same
largest step and it bounds every step: the looser RELTOL saves iterations
only.

## 9. Limits

- A device that takes a value from RELTOL when the circuit is set up, not
  while it is solved, has RELTOL as it is set: the set-up is made once for
  all the jobs of a run. These are the lossy line (`ltraset.c`), the
  numerical devices of CIDER (`numdset.c` and its like), and the breakdown
  voltage fit of the diode and of VDMOS (`diotemp.c`, `vdmostemp.c`).
- The first of two `accuracy` on one card holds (section 4).
- A given method cannot be withdrawn (section 4).
- A word typed at the `option` command is not put into small letters.
  `accuracy` takes it in either case; `option method=Gear` is refused, as
  before.
- That moderate prints no `Note:` line is not tested: the drivers of the
  three directories of these tests cannot say that a line is absent (the
  one that can, `check_osdi.sh`, serves `tests/osdi`).
- A preset given while a transient is stopped acts on `resume` when the
  transient was started by `run`, without a `Note:` line, which is printed
  at a start only. It does not act when the transient was started by the
  `tran` command, as for any option.
- liberal lets the time step grow to (tstop-tstart)/50 where tstep held it
  before. A waveform then has fewer points, and what is read between two
  of them is interpolated. The delay line of `tests/osdi/absdelay.cir`
  (`tran 5p 16n`, an edge of 1 V that the module delays by 1 ns) has 95
  points with liberal where it has 3228 without, with Sparse and with KLU,
  and `meas tran ... find v(out) at=2.9n` reads 0.0176 V where it reads 0
  without. A tmax on the card holds the step as before.
- The bad word on a card with `{}` is not tested.
- `curaccuracy` is not tested in the shared library: `tests/shared` has no
  test of it. That it is there is read from the code: `ngSpice_Command`
  gives its command to `cp_evloop()`, which also runs the lines that
  `ngspice -p` reads.

## 10. Tests

All on one circuit, `tests/regression/pipe/accuracy-rc.inc`: two RC sections
and a diode, in seconds, so that T/50 and T/100 of a transient of 200 s are
4 and 2 and a tmax on the card is the same number without rounding. "Equal"
is the same number of rows and the same bits of time and of v(out) in every
row. Each test first shows that the decks it compares with differ from one
another, so an equality cannot hold by accident.

- `pipe/accuracy-preset.cmd`: conservative equals `reltol=1e-4 method=gear`
  with the tmax written out, liberal equals `reltol=1e-2` with tmax T/50,
  moderate equals no option; for tstep above and below the bound, with a
  tstart, by `run` and by the `tran` command.
- `pipe/accuracy-precedence.cmd`: section 4, by every route of an option;
  the bad word typed and on a card; a later `moderate`; `reset`.
- `pipe/accuracy-tran-only.cmd`: section 3, a deck with `.ac`, `.dc`,
  `.tran`, `.tf` and `.noise` by `run`, and the same analyses as commands.
- `pipe/accuracy-xspice.cmd`: a circuit with a code model; TRTOL is brought
  to 1 with each preset.
- `pipe/accuracy-read.cmd`: section 6. The variable `curaccuracy` in
  every row of its table, by a read that is compared with the word; that
  it is not written and that a card and a raw file do not answer for it;
  the listing of `set` where a raw file has brought the name, read back
  from a file: one line with the word of the preset with a circuit, no
  line and no `no such variable` without one;
  and what it is for, once for a deck with a card and once for a deck
  without: the word is kept, one transient runs under liberal, the option
  is put back, and the transient behind that equals the transient of the
  same deck without those lines. The transient under liberal is held to
  differ from it first.
- `features/agree-build.cli`: `capability.accuracy` is 2, and in a batch
  run of a deck without the option `curaccuracy` is the default that
  `ngspice --features` names. `features/other-options.cli`: the line
  `option.accuracy.rule`.
- `pipeserver/serve-accuracy.srv`: the `Note:` line with its values, the
  line of the listing, and RELTOL and the method of the listing after a
  transient with a preset.
- `exitstatus/accuracy-bad-word.cir`: the message of a bad word on a card,
  and exit status 0.
