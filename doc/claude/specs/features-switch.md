# Spec: `ngspice --features`, what this executable has

## Status

Implemented on `ver_55`. This file describes the switch as built. It is
written from the code; where it and the code could disagree the code decides
and the difference is a defect of this file.

Built and tested on Linux only, in a tree configured with XSPICE, KLU, OSDI,
CIDER, OpenMP and PSS and without the predictor. The branches for an
executable without XSPICE, without KLU or with the predictor have been
through the compiler's syntax check and through no test. Section 9 names
what is not covered.

Files:

| file | part |
| --- | --- |
| `src/frontend/features.c` | every line that is printed; the table of what was compiled in; the table of units and rules |
| `src/include/ngspice/features.h` | the format number, the numbers of the capabilities, the table of build features |
| `src/main.c` | the switch: the word is looked for before the options are read; the line of `-h` |
| `src/spicelib/analysis/cktsopt.c` | `CKTgetOpt()`, which reads an option back from a task and a circuit, and `CKToptWords()`, the words of `method` and `accuracy` |
| `src/frontend/runlog.c` | the `features` item of the run log, from the same table |
| `src/frontend/cpitf.c` | the variables `probe_version`, `server_version`, `savedeck_version`, from the same numbers |
| `src/include/ngspice/cpdefs.h`, `src/frontend/commands.c` | the bounds on the words of a command line that the two `limit` lines print: `LOTS`, and the entry of `tran` in the command table |
| `tests/regression/features/`, `tests/bin/check_cli.sh` | the tests and their driver |

## 1. What it is

A program that starts ngspice, such as a schematic editor that shows each
simulator option with its default, has to know what the executable it found
can do. Until now it ran small decks and read what was printed. The switch
answers at once and without a deck:

    ngspice --features

prints one fact on a line of the standard output, `key=value`, and returns 0.
303 lines in the build named above, in 10 to 15 ms (section 8).

## 2. What the run does and does not do

- It prints to the standard output and writes nothing to the standard error.
  When the lines cannot be written whole (a full disk, a standard output
  that is closed) or the options cannot be read, it says so in one line on
  the standard error and returns 1, so that a cut file is not taken for
  the facts. Measured with `> /dev/full` and with `>&-`.
- It reads no deck, no `spinit` and no `.spiceinit`, loads no code model and
  no OSDI library, opens no display, and needs no terminal, no `HOME` and no
  other variable of the environment.
- It prints no line of the run log, with `-b` on the command line too.
- No other word of the command line has an effect. `main()` looks for the
  word `--features` before it reads the options, so `-b`, `-h`, `-v`, `-o
  file`, `-c file` and a deck that does not exist change nothing, in front
  of the word or behind it. The search ends at a word `--`, behind which
  getopt takes every word for a file name.
- The word is taken where it stands, also where getopt would read it as the
  argument of an option: `ngspice -r --features` prints the facts and writes
  no rawfile of that name.
- The word has to be written in full. `--feat` is not the switch.

An ngspice without the switch says `unrecognized option '--features'` on the
standard error and goes on as if the word were not there: it reads its
standard input. A program that asks gives `/dev/null` as the standard input
and takes a first line that is not `format=<n>` for "no switch".

## 3. The grammar

- The first line is `format=1`.
- Every line is `key=value`. The key holds letters, digits and `.`, `_`,
  `-`. The value is what follows the first `=`, to the end of the line. It
  may be empty and may hold `=` and blanks. It never ends in a blank.
- Plain ASCII. A character of a description that is not printable ASCII
  would be printed as a blank; the tables have none today.
- No key stands twice.
- The order is fixed: `format`, `version`, `build.date`, the features, the
  capabilities, the limits, the options in the order of the option table
  and the lines of one option in the order of section 4, the analyses, the
  devices. A reader should go by the key and not by the place.

## 4. The keys

| key | value |
| --- | --- |
| `format` | the number of this grammar and of the meaning of the keys, see section 7 |
| `version` | the number that `ngspice -v` reports for this fork: `55` for `ngspice-55` |
| `build.date` | the date of the build, as the banner has it behind `Creation Date:`; empty in a build that has none |
| `feature.<name>` | `1` when it is compiled in, `0` when not. The names, always all seven, in this order: `klu`, `osdi`, `xspice`, `cider`, `openmp`, `predictor`, `pss` |
| `capability.<name>` | a number, for something the fork adds; it goes up when what a program relies on changes. The names: `pipe-server`, `savedeck`, `probe`, `casemode`, `accuracy`, `runlog`, `features`, `stb`, `safereset`, `opvmax`, `rebin`, `defas`, `tran-temp`, `tran-infotimes`, `tran-infodevices` |
| `limit.<name>` | a bound that a program which writes for this executable has to keep: a number, or `none` where there is no bound. The names: `command-words`, `tran-words` (section 4.5) |
| `option.<name>.type` | `real`, `integer`, `flag` or `word` |
| `option.<name>.words` | for the type `word` only: the words the option takes, with commas between them |
| `option.<name>.default` | the default of this executable, as it is typed in `.options`; empty when the option has none |
| `option.<name>.unit` | the unit of the value, only where the option has one |
| `option.<name>.description` | the one line of the option table |
| `option.<name>.rule` | one line of plain words, only where what runs is not what is set, or where the word of the option changes something of the run that is no option of its own |
| `analysis.<name>` | `1`, for each analysis of this executable; the name is the command that starts it |
| `device.<name>` | the description of a built-in device family; the name as the device table spells it |

### 4.1 Features

`feature.klu`, `feature.osdi`, `feature.xspice`, `feature.cider` and
`feature.openmp` are what the run log names on its first line (`features KLU
OSDI XSPICE CIDER OpenMP`) and are printed from the same table,
`build_features[]`. `feature.predictor` is the macro `PREDICTOR`
(`--enable-predictor`), without which the option `newtrunc` is ignored.
`feature.pss` is the periodic steady state analysis (`--enable-pss`).

### 4.2 Capabilities

| name | what it stands for | the number is also |
| --- | --- | --- |
| `pipe-server` | `ngspice --pipe-server` and the command `endreply`; from 2 on `resume` and `step` say how they ended: `endreply` counts one that left the run short of its end or did not begin, and both write `$sim_status` (`doc/claude/specs/pipe-server.md`, section 2; `doc/codex/issues/0129`) | the variable `server_version` |
| `savedeck` | the commands `savedeck` and `loaddeck` | the variable `savedeck_version` |
| `probe` | `.probe I(...)` of a terminal of any instance | the variable `probe_version` |
| `casemode` | the variable `casemode`: fold, preserve, distinguish | |
| `accuracy` | `.options accuracy=conservative\|moderate\|liberal`; from 2 on also the variable `curaccuracy`, the preset that is in force (`doc/claude/specs/accuracy.md`, section 6) | |
| `runlog` | the run log, the lines `Run: ` | |
| `features` | this switch; the number is the format number | |
| `stb` | the loop-gain analysis `stb` | the variable `stb_version` |
| `safereset` | a `reset` that fails leaves the circuit as it was | the variable `safereset_version` |
| `opvmax` | `.options opvmax`, and an interrupt that ends an operating point | the variable `opvmax_version` |
| `rebin` | `alter` of `w` or `l` of a MOS device finds the model bin | the variable `rebin_version` |
| `defas` | `.options defas` sets the default source area of the MOS devices; an executable without the line stores it as the default drain area (issue `0106`) | |
| `tran-temp` | a schedule of the temperature on a transient analysis, `param=temp param_vec=[...]` on the `.tran` card and the `tran` command, and `option temp` in a transient that is stopped (`doc/claude/specs/tran-temperature.md`); an executable without the line refuses the card, with or without `uic` (`Undefined parameter [temp]`), and the `tran` command (`unknown parameter on .tran`); only a `tran` command that has the words behind `uic` it runs, at one temperature and without a message | |
| `tran-infotimes` | a list of times on a transient analysis, `infotimes=[...]` on the `.tran` card and the `tran` command, at each of which the run has a time point and keeps the values of the circuit and of its devices as a row of a second plot, `Infotimes Snapshot`: in memory, where the variable `infotimes_plot` names it, and in the rawfile, directly behind the plot of the transient (`doc/claude/specs/tran-infotimes.md`, section 5); an executable without the line makes no such plot: it refuses the word (`unknown parameter on .tran`), or takes it and keeps no values | |
| `tran-infodevices` | the word `infodevices=[name ...]` beside such a list, which names the devices whose values the second plot has, by their names or by patterns with `*` and `?`; the plot keeps its scale and every node, and a list of `*` is the plot without the word (`doc/claude/specs/tran-infotimes.md`, section 5.12). With it came a warning for a plot that is estimated above 256 MB and a line of the run log, `Run: infotimes ...` (sections 5.9 and 5.13 there); an executable without the line refuses a line that has the word | |

Each number stands once, in `features.h`. The seven variables are set from
the same macros, so a variable and its line cannot differ. A line can be
added without a new format number: `defas` was, for a program that has to
know whether it can leave `defas` to the executable, `tran-temp`, for
one that has to know whether it can write a schedule on the card, and
`tran-infotimes`, for one that has to know whether the word on the card
gives it the plot, and `tran-infodevices`, for one that has to know
whether it can name the devices of that plot.

A number goes up when what a program relies on changes. `accuracy` is 2:
it was 1 for the option alone, and went up with the variable
`curaccuracy`, for a program that sets another preset for one transient
and has to put back the one that was in force. Such a program reads the
variable where the number is 2 or more. With 1 the executable has the
option and no way to read what is in force. No variable of a deck carries
this number: in a run, `$?curaccuracy` is 1 with a circuit loaded only
where the variable is there. `pipe-server` is 2: it was 1 for the server
and `endreply`, and went up when `resume` and `step` began to say how
they ended, for a program that runs a transient in parts and reads
`$sim_status`, or the line of `endreply`, behind a `resume`. Such a
program relies on either where the number is 2 or more. With 1 a
`resume` whose part was aborted leaves the 0 of the `tran` that was
stopped and is not counted. The variable `server_version` carries the
same number in a run.

### 4.3 Options

An option has lines when `.options` takes it: the entries of the option
table (`OPTtbl`, `cktsopt.c`) that can be set, 59 in the build named above,
47 in one without XSPICE and KLU. `itl3`, `itl5`, `acct`, `list` and the
other entries that are only known by name, and the statistics (`totiter`,
`time`), have none. `itl6` and `srcsteps` are two names of one option and
each has its lines.

The lines of one option, in this order: `type`, `words` (type `word`),
`default`, `unit` (if any), `description`, `rule` (if any).

**type.** `real` and `integer` are numbers. A `flag` is set by its name
alone (`.options noopiter`); its default is `0` for off and `1` for on. A
`word` takes one of the words of its `words` line.

**words.** `method`: `trap,trapezoidal,gear`. The code takes every word that
begins with `trap`, and `gear`; the two spellings in use are listed.
`accuracy`: `conservative,moderate,liberal`. The lists are in
`CKToptWords()`, next to the code that reads the words.

**default.** Not a table: `features.c` makes a task with `CKTnewTask()` and
a circuit with `CKTinit()`, as they are when no option has been given, and
reads each option back with `CKTgetOpt()`, from the field that `CKTsetOpt()`
writes. A default that is changed where it is set changes here. Numbers are
written with `%.15g`: `0.001`, `1e-12`, `1e-06`, `27`. `temp` and `tnom` are
in degrees Celsius, as they are typed, and are kept in kelvin.

The value is empty for an option that has no default:

| option | why |
| --- | --- |
| `cshunt` | no capacitors are added unless it is given; the task holds -1 for "not given" |
| `rshunt` (XSPICE) | no shunt resistance unless it is given |
| `maxopalter`, `maxevtiter` (XSPICE) | worked out for each circuit from the number of its event outputs (`EVTinit`) |

`minbreak` and `opvmax` have the default `0`, which stands for "worked out
by the transient analysis" and "no limit"; typing `0` gives just that.

**unit.** `A`, `V`, `C`, `S`, `F`, `Ohm`, `s`, `m`, `m^2`, `degC`. In this
build: `abstol` A; `vntol`, `opvmax`, `absdv`, `lteabstol` V; `chgtol` C;
`gmin`, `gshunt` S; `cshunt` F; `rshunt` Ohm; `ramptime`, `minbreak` s;
`defl`, `defw` m; `defad`, `defas` m^2; `temp`, `tnom` degC. An option
without the line has no unit.

**rule.** Where the value that an analysis runs with is not the value that
is set, and where the word of an option changes something of the run that
is no option of its own. The second kind has one line: the largest time
step of a transient is set by tmax on the `.tran` card and by no option,
and what it is without a tmax depends on the preset, so its rule stands
under `accuracy`. That line does not say that `accuracy` runs as another
word than the one that is set; it says what the word does to the step.

| option | rule | from |
| --- | --- | --- |
| `itl1`, `itl2`, `itl4` | a value below 100 runs as 100 | `NIiter()` raises the limit it is given, and every one of the three is given to it: `itl1` by the operating point, `itl2` by the DC sweep and by gmin and source stepping, `itl4` by the transient. So the defaults of `itl2` (50) and `itl4` (10) run as 100 |
| `trtol` (XSPICE) | a value above 1, the default too, runs as 1 in a circuit that holds a code model, or as the variable xtrtol says when that is set | `CKTdoJob()` |
| `maxord` | a value above 2 runs as 2: a transient has the orders 1 and 2 | `DCtran()` raises the order from 1 to 2 and nowhere further, for trap and for gear. `CKTsetOpt()` takes 1 to 6 |
| `reltol` | a transient under accuracy=liberal runs 10 times the value, up to 0.01, and under accuracy=conservative a tenth of it | `accuracy_put_on()`, `cktdojob.c` |
| `method` | a transient under accuracy=conservative runs gear unless a method is given | the same |
| `accuracy` | with no tmax on the .tran card the largest time step of a transient is tstep or (tstop-tstart)/50, the smaller, without the option, which is accuracy=moderate; tstep or (tstop-tstart)/100, the smaller, under accuracy=conservative; (tstop-tstart)/50 under accuracy=liberal; tstep does not count when the variable nostepsizelimit is set; a tmax on the card holds | `TRANinit()`, `traninit.c`; the table of section 2 of `doc/claude/specs/accuracy.md` |
| `minbreak` | 0 runs as a time that the transient analysis works out | `DCtran()` |
| `newtrunc` (no predictor) | runs as off: this executable was built without the predictor | `CKTsetOpt()` |

The step-size control of gmin stepping compares the iterations it needed
with a quarter and three quarters of `itl2` as it is set; only the limit
itself is raised.

The units and the rules are the one table that is new text
(`option_notes[]`, `features.c`), keyed by the number of the option.

### 4.4 Analyses and devices

`analysis.<name>`: the table of analyses in lower case and in its order,
without its entry for the options: `ac`, `dc`, `op`, `tran`, `pz`, `tf`,
`disto`, `noise`, `sens`, then `pss` and `sp` where they are compiled in
(`WITH_PSS`, `RFSPICE`), then `stb`. An analysis that is not compiled in
has no line; there is no `analysis.<name>=0`.

`device.<name>`: the device table as it is before any code model or OSDI
model is loaded, 57 families in the build named above. The name is spelled
as the table has it (`Resistor`, `BSIM4`, `hicum2`).

### 4.5 Limits

A command line is a command and the words behind it. The command reader
counts those words, as they are when the variables of the line have been
put in, and does not run a line that has more than its command takes
(`docommand()`, `control.c`): the line is an error,

    Error: ac: too many args, 1001: the command takes at most 1000.

and where the command starts an analysis `$sim_status` is 1 behind it, as
behind an analysis that failed, so that a batch run whose control section
ends there ends with status 1 (issue `0124`). Before that issue the line
was `ac: too many args.`, and `$sim_status` stayed what the analysis
before had left.

| line | what it says |
| --- | --- |
| `limit.command-words=1000` | the words that a command with a list of any length takes behind its name: the analyses but `tran`, `let`, `set`, `print`, `alter`, `save` and the others. It is `LOTS` of `cpdefs.h`. Many commands take fewer, and say how many in that error (`run` one, `strcmp` three); `echo` and `wrdata` take 10000 and have no line |
| `limit.tran-words=none` | the words that `tran` takes behind its name: `none`, no bound. The line of that command is as long as the schedule of the temperature on it has pairs (`doc/claude/specs/tran-temperature.md`), two words for a pair where blanks separate the values. Read from the entry of `tran` in the command table, so a bound that is put there is the number of this line |

An executable without the two lines takes 1000 words behind `tran` as
behind the others, and answers a longer line with `tran: too many args.`
and nothing more: no transient runs, a batch run still ends with status
0, and `$sim_status` is what the analysis before left. A program that
writes a schedule on the `tran` line keeps to 1000 words for such an
executable, 498 pairs where the line is written `tran <tstep> <tstop>
param=temp param_vec=[...]` with blanks between the values, or writes
the `.tran` card of a deck, which never had a bound (20000 pairs on one
card run).

What is counted are words, not characters: a line of 498 pairs runs on
such an executable whatever its length. There is no bound on the
characters of a line: the readers of a line make their buffers as long
as the line. Measured 2026-12-17 with a `tran` line of 200000 pairs,
400003 words behind `tran` and 2.3 MB: it runs in
`ngspice --pipe-server` in 2.0 s and in the control section of a batch
run in 2.7 s, the transient of a million rows included; 20000 pairs
take 0.27 s and 0.45 s.

One place takes long, and did before: the prompt of `ngspice -p` in an
executable built with readline. There a line is read by that library
(`app_rl_readlines()`, `main.c`), which echoes it, and the time goes
with the square of the length: 2.5 s for a line of 19 kB, 16 s for
49 kB, and a line of 209 kB was not read in 300 s. It is the same for
every command and is not changed here (an `echo` line of 49 kB takes
16 s on the executable before this change too; where in the reading
the time goes was not looked for). A program that sends long lines
uses the pipe server or a deck.

No capability number goes up with the two lines. A schedule that was
right runs as it ran, and what a program has to know about the length of
the line has these lines of its own. With them came the rule that a
value of a schedule which is no number is an error (section 4.1 of
`tran-temperature.md`): an executable that has the line
`limit.tran-words` has that rule too.

## 5. The option listing and the switch

The command `option` without arguments lists what the circuit was last
run with. After an operating point on a deck that sets no option it shows
the defaults, and `tests/regression/features/agree-option.cli` holds every
value of it against the switch. Four lines differ in form:

| the listing | the switch | why |
| --- | --- | --- |
| `temp = 300.150000`, `tnom = 300.150000` | `option.temp.default=27` | the listing is in kelvin, `.options` in degrees Celsius |
| `Integration Method = TRAPEZOIDAL` | `option.method.default=trap` | the name in the code, the word that is typed |
| `cshunt = -1` | `option.cshunt.default=` | -1 stands for "not given" |
| `trtol = 7.000000`, `Default L: 0.000100` | `7`, `0.0001` | six decimals in the listing |

## 6. An example

The first lines, one option and the last line of the build named above:

```
format=1
version=55
build.date=Sun Dec 13 13:02:24 UTC 2026
feature.klu=1
feature.osdi=1
feature.xspice=1
feature.cider=1
feature.openmp=1
feature.predictor=0
feature.pss=1
capability.pipe-server=2
capability.savedeck=1
capability.probe=1
capability.casemode=1
capability.accuracy=2
capability.runlog=1
capability.features=1
capability.stb=1
capability.safereset=1
capability.opvmax=1
capability.rebin=1
capability.defas=1
capability.tran-temp=1
capability.tran-infotimes=1
capability.tran-infodevices=1
limit.command-words=1000
limit.tran-words=none
option.maxopalter.type=integer
option.maxopalter.default=
option.maxopalter.description=Maximum analog/event alternations in DCOP
 ...
option.method.type=word
option.method.words=trap,trapezoidal,gear
option.method.default=trap
option.method.description=Integration method
 ...
option.itl4.type=integer
option.itl4.default=10
option.itl4.description=Upper transient iteration limit
option.itl4.rule=a value below 100 runs as 100
 ...
analysis.ac=1
 ...
device.NUMOS=2D Numerical MOS Field Effect Transistor model
```

## 7. Stability

- A key can be added without a new format number. A reader passes over a
  key it does not know.
- A key that changes its meaning, or that goes away, raises the number of
  `format`, and `capability.features` with it.
- A value changes with the executable: that is what the switch is for.
- The order of section 3 is kept, but is no part of the promise.

## 8. Measured

Two series of ten runs in a row on the machine the switch was written on,
each run with an empty environment and the standard output to `/dev/null`,
at the lowest priority and with a load average of 13 to 14 on 20
processors: 12.6 ms to 15.2 ms and 10.3 ms to 11.5 ms from the start of
the process to its end; the longest of the twenty 15.2 ms. `time.cli`
asserts 10 seconds, which is a bound on a run that hangs and not on the
speed.

## 9. Limits

- The Windows build with its own window (`HAS_WINGUI`) has no standard
  output of this kind; what the switch does there has not been tried.
- The shared library has no command line and no switch. `features.c` is
  part of it, for the run log.
- `features_print()` is for `main()`, before anything is loaded: the circuit
  it makes with `CKTinit()` resets the global data of XSPICE, and is not
  taken down again.
- The device families that a code model or an OSDI file adds are not
  listed: the switch loads none.
- `.options` also takes words that are not in the option table and so
  have no lines here: `acct`, `noacct`, `noinit`, `norefvalue`, `list`,
  `node`, `opts`, `nopage`, `nomod`, which the front end acts on, and any
  other word, which becomes a variable of the front end.

## 10. Tests

`tests/regression/features/`, 19 tests of the switch, with
`tests/bin/check_cli.sh` (two more tests of that directory are about a
transient with a schedule and are there for the driver). The driver was
written for the run log; the statements and checks below were added for
this directory, and its header describes them.

| statement or check | what it does |
| --- | --- |
| `args2 <words>` | a second run, `ngspice -n <words>`, whose standard output is the stream `out2` |
| `@out:<key>@`, `@out2:<key>@` | in an expression, and in the two integers of `count`: the value of the line `<key>=<value>` of that stream |
| `as <stream>` | the stream is byte for byte the other stream |
| `first <ERE>`, `all <ERE>` | the first line matches; every line matches |
| `distinct <ERE>` | what the expression matches is the same on no two lines |
| `spinit <file>`, `spiceinit <file>` | the run has this file as its system init file, as the init file of its user (and no `-n`) |
| `env none` | the run has an empty environment |
| `seconds <n>` | the runs of the test have to end within so many seconds |
| `mustfail <text>` | the spec shows checks failing: the test passes when exactly the failures it names are reported |

| test | what it holds |
| --- | --- |
| `format` | the first line; every line by one expression that is the grammar of sections 3 and 4; plain ASCII; no key twice; nothing on the standard error; the order of the groups and of the lines of an option; the seven features, the fifteen capabilities and the two limits by name; the analyses; four devices |
| `twelve` | type, unit or its absence, default and description of `reltol`, `abstol`, `vntol`, `chgtol`, `trtol`, `gmin`, `method`, `maxord`, `itl1`, `itl4`, `gminsteps`, `srcsteps`; the words of `method` |
| `other-options` | `accuracy` with its words and `moderate`; the empty default of `cshunt` and `rshunt`; the rules of `itl1`, `itl2`, `itl4`, `trtol`, `maxord`, `reltol`, `method` and `accuracy`; no rule for the options that run as set; no line for `itl3`, `itl5`, `acct`; the options of KLU; at least 47 options |
| `agree-option` | section 5: every value of the option listing after an operating point against `option.<name>.default`, and the number of lines of the listing, so that a line that is added there has to be added to the test |
| `agree-build` | `version`, `build.date`; each feature against the line of `version -f`, the variable or the command that only an executable with it has; the words of the run log against the features; the seven variables against their capabilities; `capability.accuracy` is 2, and the variable `curaccuracy` of a deck without the option is `option.accuracy.default`; `capability.pipe-server` is 2 |
| `method-trap`, `method-trapezoidal`, `method-gear` | a deck with each word of `option.method.words` runs, and nothing is said on the standard error |
| `method-euler` | a word that is not among them is refused on the standard error |
| `reads-nothing` | with a `spinit` and a `.spiceinit` that print a line and end the run with status 3, and without `-n`: byte for byte the same output, status 0 |
| `reads-nothing-env` | with an empty environment: the same |
| `ignored` | `-b -h -c <no such file> --features -v <no such deck>`: the same, and no line of the run log |
| `init-spinit`, `init-spiceinit`, `env-none` | the statements of the driver do what they say: a batch run reads those init files and ends with 3; a run without environment has no `HOME` |
| `help` | `-h` names the switch |
| `time` | the answer within 10 seconds |
| `selftest-checks` | the checks `distinct`, `all`, `first` and `as` of the driver fail when they should |
| `limit-words` | section 4.5: `ac` with `limit.command-words` words is taken and with one more is refused, with that number in the error; `tran` with 1003 words runs, and `limit.tran-words` is `none` |

On the source before the switch 11 of the first 17 fail; the six that
pass are the three decks with a word of `method`, which ran before, and
the three that show a statement of the driver. `seconds` is the time
limit that every run of the driver has, with another number; no test
shows it ending a run.
