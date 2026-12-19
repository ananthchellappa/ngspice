# Issue: A Resume That Brings a Run to Its End Prints No .measure Line

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`a666ae255`: `com_resume()` and the new `resume_measure()` in
`src/frontend/runcoms2.c`, `beginPlot()` and the new `OUTmeasPlot()` in
`src/frontend/outitf.c` (declared in `outitf.h`), and `do_measure()` in
`src/frontend/measure.c`.

Two faults stood between a deck that is run in parts and the final
values of its measures. Both are older than the fork, and upstream
ngspice 45.2 has both (run, see "Summary"):

- **the `resume` that reaches the end evaluates no `.measure` line**;
- **a `.measure` line of the kind `param` has a value only the first
  time the lines are evaluated**, which in a run in parts is at the
  stop.

The second is cured as long as no other deck has been loaded behind
the deck of the line ("Not Changed" 10). And in some decks with more
than one analysis card a `resume` ends ngspice, as it did before ("Not
Changed" 7).

Nothing was sent upstream.

## Summary

A deck with `.measure` lines, an RC circuit behind a pulse
(`tests/regression/misc/meas-resume.cir`):

```
.tran 0.1n 20n
.meas tran vmax max v(out)
.meas tran tfall when v(out)=0.5 fall=1
.meas tran vavg avg v(out) from=0 to=20n
```

`run`, not stopped, has 220 rows and prints behind them

```
  Measurements for Transient Analysis

vmax                =  9.95756e-01 at=  7.00000e-09
tfall               =   8.23303e-09
vavg                =  3.00000e-01 from=  0.00000e+00 to=  2.00000e-08
```

**A. In parts.** `stop after 65`, `run`, `resume`. On the build of
`a666ae255` (sha256 `fab06cda...`), as a batch run: the `run` that is
stopped prints the block for its 65 rows,

```
vmax                =  9.72970e-01 at=  5.15000e-09
vavg                =  5.19831e-01 from=  0.00000e+00 to=  5.15000e-09
```

(the output has not fallen yet: ` .meas tran tfall when v(out)=0.5
fall=1 failed!` on the standard error and no line for it), and the
`resume` that brings the run to its 220 rows prints `No. of Data Rows :
220` and nothing else. The same with two stops and two `resume`, with
`step` in place of `resume`, with a `tran` line in place of `run`, in a
pipe server and on the standard input of `ngspice -p`. The final values
were never printed.

**What a `.measure` line makes.** Not a vector and not a variable:
`print vmax`, `echo $vmax` and `echo $&vmax` behind the run all answer
that there is none. The result is a parameter of the deck, in the
dictionary of numparam (`nupa_add_param()`). `listing param` shows it,
and a later `.measure` line of the kind `param` reads it. Behind the
`resume` of A, `listing param` had the values of the 65 rows: `vmax =
0.97297`, `vavg = 0.519831`.

**B. A `param` line.** With `.meas tran vtwo param='2*vmax'` in the
deck (`tests/regression/misc/meas-param-again.cir`): the first time the
lines are evaluated, `vtwo = 1.99151e+00`. Every later time, the second
`run` of the deck for one,

```
vtwo                =   failed
```

and on the standard error

```
Error in netlist line no. 25, new internal line no. 28:

insertnumber: fails.
  s = ".meas tran vtwo param=    1.991512321305861e+00   " u="  1.991512321305861e+00  " id=0
```

In a run in parts the one evaluation that works is the one at the
stop: `vtwo` is twice the `vmax` of the part, and a block behind the
`resume` could only say `failed`. A batch deck with a control section
that holds `run` and no `quit` is run once more at its end, and has the
`failed` there.

**C. A deck with an earlier analysis card.** `.ac` and `.tran` in one
deck (`tests/regression/misc/meas-resume-cards.cir`): `run` does the ac
analysis and then the transient, and prints the `.meas tran` lines,
those of the analysis that comes last. Where the transient is stopped
and resumed, the ac analysis is done once more at the `resume`, in a
new plot, `ac3`, which is the plot in use behind it; the transient goes
on in `tran2`. So behind such a `resume` the plot in use is not the one
the measures belong to, and the last analysis that named itself to the
front end is the ac analysis.

Changed later by issue 0135: the ac analysis is not done again at the `resume`, and the plot in use behind it is that of the transient, `tran2`.

Upstream 45.2 (`/usr/bin/ngspice`), batch runs: A with `stop when time
> 10n`, `run`, `delete all`, `resume`: no block behind the `resume`. B:
`vtwo = failed` and `insertnumber: fails.` in the second evaluation. C
with an `.op` card: no block, plot in use `op3`.

The decks of the first measurement (`stop when time > 10n`, `run`,
`resume`) show less than they seem to: such a stop stays met on every
row behind 10 ns, so the `resume` behind it adds one row and is stopped
again (`simulation interrupted`, 122 rows, 10.03 ns). No `resume` of
those decks reaches the end, before or now. `delete all` in front of
the `resume`, a stop `when time = 10n`, or `stop after <rows>` lets it.

## Impact

A user who runs a long transient in parts to look at it on the way, or
a program that does so to write checkpoints, never saw the measures of
the run: only those of the first part, which are the values of an
unfinished run and for a measure that is not yet met a failure. The
parameters of the measures, and with them every `param` line, kept the
values of that part. Nothing wrong was computed: the rows are those of
the run.

A deck with a `param` line that is run twice in one session, in a loop
of `alter` and `run` or by the second run of a batch deck, had `failed`
and four lines of error text for that line from the second run on.

## Root Cause

**The resume (read, and run: A).** The `.measure` lines are evaluated
in one place, the block "execute the .measure statements" at the end of
`dosim()` in `src/frontend/runcoms.c`, which every analysis command and
`run` go through. It runs for a run that has reached its end and for
one that was stopped (`err` 1 is set to 0 in front of it), which is why
a stopped run prints the measures of its rows. `com_resume()`
(`src/frontend/runcoms2.c`) does not go through `dosim()`: it calls
`if_run(..., "resume", ...)` itself and returns behind it. `dosim()`
has a branch for the word `resume`, and no caller gives it that word.
Where no run is in progress `com_resume()` calls `com_run()`, and that
`run` prints its measures as ever.

**Which analysis and which plot (read, and run: C).** `dosim()`
evaluates the lines of the analysis that `ft_curckt->ci_last_an` names,
on the plot in use. Both are right at the end of a `run`: the output
writer sets `ci_last_an` where an analysis begins its plot
(`beginPlot()`, `src/frontend/outitf.c`), and makes that plot the one
in use. Neither holds behind a `resume`:

- `CKTdoJob()` goes through all analyses of the run again. One that had
  reached its end is done again from its start and begins a new plot;
  the one that was stopped goes on through the other branch of
  `beginPlot()`, the one for a run that is resumed, which set neither
  the name nor the plot in use. With an `.ac` or `.op` card in front of
  the `.tran` card the name was that of the earlier analysis and the
  plot in use its new plot;
- commands are run while the run is stopped, and `setplot`, `load` or
  `linearize` among them change the plot in use.

**The `param` line (read, and run: B).** A `.measure` line whose text
has the word `param` is left out when numparam evaluates the deck
(`src/frontend/subckt.c`), because it reads results that do not exist
yet, and keeps the marker that stands for its expression
(`numparm__________<number>`). The second pass of `do_measure()`
(`src/frontend/measure.c`) calls `nupa_eval()` for it, and
`insertnumber()` (`src/frontend/numparam/xpressn.c`) writes the number
over the marker, in the line of the card. The next call finds no marker
in that line and fails. The line was evaluated once and was spent.

## Acceptance Criteria

1. A `resume` that brings a run to its end prints the `.measure` lines
   as `run` prints them at the end of a run that is not stopped: the
   same lines in the same form, once. With stops that ask for no time
   point of their own (`stop after`) the values are those of the full
   run of the deck to the last digit.
2. So for `step` that reaches the end, for a run that a `tran` line
   began, with one stop and with two.
3. A `resume` that is stopped again prints no measure.
4. A run that is stopped prints the measures of its rows as it did (a
   `param` line that is evaluated again has its value there now: "Not
   Changed" 1).
5. The parameters that the measures make have the final values behind
   that `resume`, a `param` line among them.
6. The lines are those of the analysis that comes last in the run, and
   they are evaluated on its plot: with another plot in use, and with
   an earlier analysis card in the deck.
7. The plot in use behind the `resume` is what it was.
8. A deck without `.measure` lines prints what it printed, byte for
   byte, in a batch run, on the standard input of `ngspice -p` and in a
   pipe server.
9. No block is printed twice for one end of a run.
10. Each of 1, 2, 5 and 6 is held by a test that fails on the build of
    `a666ae255`.

## Resolution

**The resume.** `com_resume()` calls the new `resume_measure()` where
`if_run()` has returned 0, the run at its end. It evaluates the lines
of the analysis `ci_last_an` with `do_measure()`, as `dosim()` does. A
part that is stopped again or aborted evaluates nothing, and neither
does a `resume` with no run in progress: the `run` that it starts does.
`step` is `com_resume()` with a count and has the same.

**The analysis and the plot.** The branch of `beginPlot()` for a run
that goes on names its analysis in `ci_last_an`, as the other branch
does for one that begins: the analysis that goes on comes behind those
that were done again in front of it. And the output writer keeps the
plot of the analysis that has begun or gone on last, by the number that
a plot is given once (`pl_serial`, `lastanserial`; 0 where the rows go
into a file). `OUTmeasPlot()` gives that plot if it is still in the
list of plots. `resume_measure()` puts it in use for the lines where it
is not, and puts back the plot that was in use. A loop-gain analysis
takes no `.measure` lines and is left out of both, as it was left out
of the name.

The block at the end of `dosim()` is not touched: what `run` and the
analysis commands print, stopped or not, is what it was, but for a
`param` line from its second evaluation on (next paragraph).

**The `param` line.** `do_measure()` keeps a copy of the line in front
of `nupa_eval()` and puts the text back behind it, so the marker is
there for the next evaluation. A number is as long as its marker and is
written in its place, so the text is copied back into the line that
numparam still points at; only where numparam has made a longer line is
that one given up for the copy. numparam takes the marker at the next
evaluation as long as no other deck has been loaded since: "Not
Changed" 10.

Run on the build with the change:

| case | behind the `resume` that reaches the end |
| --- | --- |
| A, `stop after 65` | the three lines of the full run; the run in parts has its 220 rows, bit for bit |
| two stops, 65 and 130 rows | nothing behind the first `resume`, the three lines behind the second |
| `setplot const` while stopped | the three lines; the plot in use is still `const` |
| `step 1000` behind the stop | the three lines |
| a `tran` line in place of `run` | the three lines |
| `.ac` and `.tran` cards (C) | the three lines; the plot in use is `ac3`. Changed later by issue 0135: the plot in use is `tran2`, that of the transient; no `ac3` is made |
| `.op` and `.tran` cards, in a circuit without event-driven instances as C is ("Not Changed" 7) | the lines of the full run; the plot in use is `op3`. Changed later by issue 0135: the plot in use is that of the transient, no `op3` is made, and the row holds with event-driven instances too |
| `.tran` and `.stb` cards | the lines of the full run, evaluated on the plot of the transient; the plot in use is `stb3`. Changed later by issue 0135: the loop-gain analysis is begun by the `resume` and not at the stop, and the plot in use is `stb2` |
| `.tran` and `.noise` cards | the heading and no line, as at the end of the full run: the noise analysis is the last one and has no `.measure` line |
| an `.ac` card alone, stopped after 10 of 41 rows, and a `.dc` card alone, stopped after 5 of 21 | the lines of the full sweep |
| `.tran ... infotimes=[5n 12n]` | the lines of the full run; the plot of the transient stays in use |
| B, `param` | `vtwo = 1.99151e+00` in the first and in the second `run`; `1.94594e+00` at the stop and `1.99151e+00` behind the `resume` |
| `listing param` behind the `resume` | `vmax = 0.995756`, `vavg = 0.3` and the `param` line with twice the final value, where it had those of the part |
| `reset`, `option klu`, in parts again | the lines of the full run, `param` line included |
| a pipe server; `ngspice -p` on its standard input | the block stands behind `No. of Data Rows : 220` and in front of the line of `endreply`; a measure that fails there is on the standard error and is not counted, as behind `tran` |
| the same two without `.measure` lines; a batch deck without them with stops, `step`, `snsave`, `setplot`, `destroy all` and `resume` | standard output and standard error as on the build before, byte for byte |
| `resume` with no run in progress; `stop after 220`, the last row | one block, of the `run` that is started or that ends: as before |
| `ngspice -b -r <file> <deck>`, the stop and the `resume` in the control section | the standard output as before; on the standard error the four lines `No .measure possible in batch mode (-b) with -r rawfile set!` ... once more, as behind every `run` of that mode |
| `.options autostop` | see "Not Changed" |

Tests, each with a reference written by hand from the lines that the
build of `a666ae255` prints for the full run and for the run that is
stopped:

- `tests/regression/misc/meas-resume.cir`: full, one stop, two stops,
  another plot in use, `step`, a `tran` line. On the build before, the
  three lines are missing behind each `resume` or `step` that reaches
  the end, five times, and nothing else differs.
- `tests/regression/misc/meas-resume-cards.cir`: C. On the build
  before, the three lines are missing.
- `tests/regression/misc/meas-param-again.cir`: B. On the build before,
  `vtwo = failed` in the second `run` and at the stop, and no block
  behind the `resume`.

The directories `misc` (67), `exitstatus` (74), `infotimes` (25),
`opserver` (10), `pipeserver` (23), `pipe` (109 and the known failure
of `resource-keyword-case.cmd`), `stb` (59), `case` (130), `temper`
(16), `runlog` (23), `features` (33) of `tests/regression`,
`tests/xspice/digital` (11), `tests/osdi` (145) and `tests/lint` (2)
pass with no reference changed. No test in the tree had `.measure`
lines and a `resume`.

By reading, for the shared library: the one new variable,
`lastanserial`, is written by every `beginPlot()` and read only behind
a `resume` whose analysis has just gone through it, so a value from
before `ngSpice_Reset()` is never read.

## Not Changed

1. **A run that is stopped prints the measures of the rows it has**, as
   upstream does: values of an unfinished run, and a failure for a
   measure that is not met yet. Decks may read them. The block behind
   the `resume` follows it; of two blocks the later one is that of the
   run. One line of such a block is not what it was: a `param` line
   that is evaluated for the second time or later, in a run that is
   stopped or in one that is not, has its value, where it printed
   `failed` and upstream does (Resolution, "The `param` line"). The
   block behind the `resume` needs it: the evaluation at the stop is
   the one that spent the line, and a line that is put back for the
   `resume` is there for the next `run` as well.
2. **A stop by time gives the run a time point.** `stop when time =
   5n` puts a row at 5 ns. The measures behind the `resume` are those
   of the rows of that run, 226 for 220 with two such stops, and can
   differ in the last digit from a run without the stops (`vmax =
   9.95755e-01` for `9.95756e-01`). `stop after` does not.
3. **`stop when time > 10n` stays met**, so the `resume` behind it is
   stopped again one row later until the stop is deleted (run; upstream
   the same).
4. **A run whose rows go into a file** (`run <file>`) has no plot, and
   the `resume` that reaches its end evaluates nothing, as before.
   `run` itself evaluates the lines on the plot in use, which is not a
   plot of the run, and they fail (` .meas tran vmax max v(out)
   failed!`). Run.
5. **A transient that goes on does not look at `autostop`.** `DCtran()`
   reads the variable where the analysis begins, and a run that is
   resumed goes to its end: 220 rows where the full run ends itself
   after 102. The block behind the `resume` has the same values, the
   measures being met by then. `check_autostop()` evaluates on the plot
   in use at every time point, whatever plot that is. Run; upstream the
   same; `src/spicelib`, not touched.
6. **`resume` goes through every analysis of the run again**
   (`CKTdoJob()`): those in front of the stopped one are done again,
   each in a new plot. Those behind it were done in the part that was
   stopped, which goes on with the next analysis behind a stop, and
   are called again behind the `resume`. A noise analysis is done
   again then (run: `.tran` and `.noise` cards; upstream the same). A
   transient is not. One that had reached its end ends ngspice: 7.
   One that the same stop had stopped as well is aborted: `.dc v1 0 1
   0.05` and `.tran 0.1n 20n` with `stop after 5`, which is met in
   both; behind the `resume` the sweep has its 21 rows and the
   transient ends with `Timestep too small; time = 1, timestep = -2`,
   status 0. Run on the build before and on this one.
   Changed later by issue 0135: a stop holds the run at the analysis that is stopped; `resume` leaves the analyses in front of it alone and begins those behind it, a noise analysis behind a transient once, and the deck with the sweep and the transient reaches its end.
7. **Decks in which the `resume` ends ngspice** with a segmentation
   fault, status 139. All three are older than this issue, and none is
   cured here.
   Changed later by issue 0135: the three are cured there; the `resume` reaches the end with status 0.
   - **A `.dc` card in front of the `.tran` card**, stopped in the
     transient (upstream 45.2: status 134). `DCtrCurv()` takes the
     sweep, which had reached its end, for one that was stopped. Run
     on the build before and on this one, with and without `.measure`
     lines.
   - **An `.ac` card that is stopped, with a `.tran` card behind it**:
     `.ac dec 100 1e6 1e9`, `.tran 0.1n 20n`, `stop after 250`, `run`,
     `resume`. The `run` stops the ac analysis after 250 of its 301
     rows, does the transient to its end and prints its measures. The
     `resume` brings the ac analysis to its end (`No. of Data Rows :
     301`), and ngspice ends where the transient is called again. Run
     on the build before and on this one, with and without `.measure`
     lines; upstream 45.2: status 139. Read: `DCtran()` finds a time
     that is not 0, takes its branch for a run that goes on and hands
     the output writer the plot of its job, which is NULL since the
     transient ended; `beginPlot()` follows it, in front of the lines
     that this issue added.
   - **A circuit with event-driven code models and an `.op` or `.ac`
     card in front of the `.tran` card**: an RC stage with an
     `adc_bridge`, a `d_inverter` and a `dac_bridge` behind it, `stop
     after 65`, `run`, `resume`. The transient is stopped, and the
     `resume` ends ngspice. Run on the build before and on this one:
     with the `.op` card with and without `.measure` lines (upstream
     45.2: status 139), with the `.ac` card with them. Without the
     `resume` the status is 0. With the `.tran` card alone the
     `resume` reaches the end and prints the block of the full run on
     this build (233 rows, `amax = 9.95755e-01`). So the rows of the
     table for an `.ac` or `.op` card in front of the `.tran` card
     hold for a circuit without event-driven instances. Where it
     fails was not looked for.
8. **The plot of the stopped run destroyed** (issue `0127`): the run
   goes on in a new plot that begins with the row behind the stop, and
   the measures behind the `resume` are those of the rows of that plot
   (`vavg = 2.18674e-01` for `3.00000e-01`). Run.
9. **A `.measure` line of the kind `expr`** is evaluated with the deck
   unless its text has the word `param` (read, `subckt.c`); not looked
   at further.
10. **A `param` line once another deck has been loaded.** numparam
    counts the markers of the deck that it has read last (`dynsubst`,
    one number per process, set in `numparam/spicenum.c`), and
    `insertnumber()` takes a marker only if its number is not above
    that count. Behind `source` of a second deck that has fewer
    expressions in braces or quotes than the number of the line's
    marker, a deck without any for one, the line fails at every
    evaluation in its own circuit (`setcirc`), behind the `resume`
    too: `vtwo = failed`, and on the standard error

    ```
    insertnumber: fails.
      s = ".meas tran vtwo param=  numparm__________00000001 " u="  1.945939450057020e+00  " id=1
    ```

    The marker is there and is refused. The build before printed
    `failed` there as well, with the marker spent (`id=0`), and no
    block behind the `resume`. With a second deck that has one such
    expression the line has its value on this build. Run, both;
    numparam is not touched.
