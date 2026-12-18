# Issue: A Resume Behind the Destroy of a Stopped Run's Plot Writes Into Freed Memory

## Status

Resolved on 2026-12-18 on branch `ver_55`, on top of commit
`79050f64a`: the branch of `beginPlot()` for a run that goes on, the new
`run_plot_sound()` and `run_plot_listed()`, `plotAddRealValue()`,
`plotAddComplexValue()`, `OUTattributes()` and `info_sound()` in
`src/frontend/outitf.c`; the number that each plot and each vector gets
once, `pl_serial` (`src/include/ngspice/plot.h`, `plot_alloc()` in
`src/frontend/vectors.c`) and `v_serial` (`src/include/ngspice/dvec.h`,
`dvec_alloc()` in `src/frontend/dvec.c`); the new `gr_iplot_forget()`
and `vec_listed()` in `src/frontend/plotting/graf.c`; the new
`EVTresume_plot()` in `src/xspice/evt/evtsetup.c`.

The fault is as old as `resume`: upstream ngspice 45.2 has it.

Nothing was sent upstream.

## Summary

A run is stopped (`stop after`, `stop when`, `step`), the user destroys
the plot of that run and gives `resume`:

```
stop when time > 30n
tran 1n 100n
destroy all
resume
```

The run went on and wrote its rows into the vectors of the plot that
was gone. Whether ngspice then ended with a segmentation fault depended
on what the freed memory held: by hand 6 or 7 runs of 10 ended with
status 139, the others with 0 and a list of plots without the run.
Under valgrind the deck above has 21 invalid reads and writes on the
build of `79050f64a`; the first is `Invalid read of size 4`, 60 bytes
inside a block of 160 bytes that `destroy` freed. A run that lived
through it printed `Error: time: no such node` for every row behind the
resume, because the stop was asked in the plot that was gone. The same
with `destroy tran1`, for an ac analysis, a dc sweep and a noise
analysis, and with the variable `interp`.

Three faults of the same kind, with the plot left in place:

- `unlet a` during the stop: the run wrote the next rows of `a` into
  the vector that was freed (valgrind: 7 errors).
- `setscale a` and `unlet time`: the same for the scale.
- `let a = mag(a)` in a stopped ac analysis makes the vector real, and
  the run wrote complex values where there was no room for them: a
  segmentation fault at the `resume`, every time.

## Impact

A session that destroys plots to save memory while a run is stopped,
by hand or in the loop of a program, lost the session at the next
`resume`, or went on with rows that were in no plot and with memory
that was written after it was freed. The pipe server ended with it: a
command that fails does not end that process, a segmentation fault
does.

Nothing wrong was computed: the simulator's own state is not in the
plot.

## Root Cause

A run that is stopped stays described by its `runDesc`
(`src/frontend/outitf.h`), which the job of the analysis keeps
(`TRANplot` of a transient). It holds the plot, `runPlot`, and for each
vector of the run the vector itself, `data[i].vec`. A run that goes on
has its description linked again by `OUTpBeginPlot()` with the two
numbers 666 (`DCtran()`, `DCpss()`, `ACan()`, `DCtrCurv()`, `NOISEan()`,
`NOISEsp()`, `SPan()`), and that branch of `beginPlot()` only asked
again whether the run writes into a file. It did not look whether the
plot and the vectors were still there, and the commands that are run
during a stop can free them: `destroy` (`killplot()` in
`src/frontend/postcoms.c`), `unlet` and `remzerovec` (which take the
mark `VF_PERMANENT` off a vector, and `vec_gc()` frees it in front of
the next command).

Who holds a pointer into the plot of a stopped run, and what the
`resume` follows:

| holder | what it holds | followed by `resume` |
| --- | --- | --- |
| the description of the run, `runDesc` | `runPlot`, `data[i].vec` | yes, with every row: `OUTpData()` and the writers of `option interp` add the row through `plotAddRealValue()` and `plotAddComplexValue()` (`AddRealValueToVector()`), and hand the plot to `gr_iplot()` and to `ft_bpcheck()`, where `satisfied()` looks the names of a `stop when` up in it (`vec_fromplot()`, the plot's table of names) |
| an iplot, `struct dbcomm` (`src/frontend/breakp.c`, `plotting/graf.c`) | the vectors that it shows, `db_nodename2`, kept by `gr_iplot()` with the first row | yes, with every row: `setflag()` writes the flags of the vector, `iplot()` reads it, and `new_event()`, which an event node of XSPICE calls, adds to it. Only for an iplot without a window, though: `destroy` closes the window of a plot (`DelPlotWindows()`), and that ends the iplot (`DestroyGraph()` marks it dead). An iplot has no window before row 20 of its run (`IPOINTMIN`) |
| the window of an iplot, `GRAPH` (`plotting/graphdb.c`) | the vectors that it draws, `plotdata`: the vectors themselves and not copies until the run has ended (`gr_end_iplot()`) | yes, when the window is drawn again because its axes grow (`gr_redraw()`, called by `iplot()`). For a vector that `unlet` removed; `destroy` closes the window |
| a stop (`stop after`, `stop when`) | names and numbers, no pointer | it is asked in the plot that the run hands over |
| the plot in use, `plot_cur` | the plot | no: `destroy` moves it. The data callback of the shared library reads it (`sh_ExecutePerLoop()`) |
| the shared library, `sh_vecinit()` | reads `runPlot` and its vectors at the end of `beginPlot()`, also for a run that goes on | yes |
| the second plot of a transient with infotimes | its own handle | cured with that feature (`info_sound()`, `OUTinfoBegin()`) |
| the job of the event nodes of XSPICE | the name of the plot, no pointer | no |
| `quit`, `remcirc` behind a `step` that was used up | `DCtran_step_quit()` ends the run with `OUTendPlot()` | no: for a transient `OUTendPlot()` prints the count of the run, ends the iplots and frees the description; it does not read the plot |

## Acceptance Criteria

1. A `resume` behind `destroy all` or `destroy <the plot of the run>`
   goes on. The rows behind the stop are the first rows of a new plot
   of the run, which is in the list of plots and is the plot in use.
   `$sim_status` is 0, `endreply` counts nothing, the exit status is as
   for any `resume`.
2. The stops count the rows of the run: `stop after 80` behind a
   destroy at row 40 is met when the new plot has 40 rows; `step 10` is
   ten more; `stop when` is asked for the newest row.
3. The same for an ac analysis, a dc sweep and a noise analysis, with
   the variable `interp`, on the pipe server, and with the second plot
   of infotimes beside the plot of the run (that plot alone destroyed,
   the plot of the run alone, both).
4. A vector of the plot that was removed, or made real in an ac
   analysis, gets no more rows and the run goes on in its plot. With
   the scale removed the run goes on in a new plot.
5. No invalid read or write under valgrind for any of them.
6. A stop and a `resume` with nothing destroyed, `destroy` of another
   plot, `destroy` behind a run that has ended, a new analysis behind a
   destroy and `quit` behind a destroy are as they were: the same
   standard output, standard error, rawfile and exit status.
7. Each of 1 to 4 is held by a test that fails on the build of
   `79050f64a` without valgrind, with one exception that is named: a
   plain `unlet a` during the stop (4) shows the same lines there
   wherever the run lives, and only valgrind tells the two apart (see
   Tests).
8. The run tells its plot and its vectors from others that are in the
   same memory later. A plot that `load` or `setplot new` makes behind
   the destroy is not the plot of the run: the run goes on in a new
   plot, says that its plot is no longer in the list, and the plot that
   was loaded keeps its rows. A vector that `let` makes behind an
   `unlet`, by the name of one that the run had, is not a vector of the
   run and gets no row.
9. An iplot goes on across such a `resume`: in the new plot it is set
   up again, and for a vector that was removed it does nothing more.

## Resolution

**A run that goes on looks whether its plot is still what it made**
(`run_plot_sound()`, called from the branch of `beginPlot()` for a run
that goes on; not for a run into a file, which has no plot in memory).
The plot has to be in the list of plots. Each vector that the run kept
has to be in it still, with the mark `VF_PERMANENT`; in a plot of
complex values it has to be complex. The addresses that the run kept
are compared with those of the plots of the list and of the vectors
that the plot has now, and are not followed.

**An address does not say that a plot is the plot of the run.** The
memory of a plot that is destroyed is given to the next plot that is
made, and that of a vector to the next vector. Measured on a build that
asked for the address of the plot, and for the address and the name of
a vector: `write`, `destroy all`, `load`, `resume` let the run take the
loaded plot for its own (no line, the 97 times behind the stop added to
the scale of the loaded plot, the 97 rows of every other vector in no
plot, status 0); `destroy all`, `setplot new`, `resume` made the new
plot and said that the plot of the run "has lost its scale"; and
`unlet a in`, `let a = 5`, `resume` added the 97 rows of the run to the
new vector `a` of the user, which was in the memory of the old one
(the same deck with `unlet a` alone left it at its one value). So each
plot that `plot_alloc()` makes and each vector that `dvec_alloc()`
makes gets a number that is given once (`pl_serial`, `v_serial`; a plot
that is read from a file has 0), the run keeps the numbers of what it
makes (`plotSerial`, `vecSerial`; `plotInit()`, `info_plot()`), and a
plot or a vector is the run's if it is at the address and has the
number (`run_plot_listed()`, `run_plot_sound()`). The second plot of
infotimes is told the same way (`info_sound()`).

- **The plot is in the list and has the scale of the run:** the run
  goes on in it, as before. A vector that is not there any more is
  forgotten (`data[i].vec` is `NULL`, and `plotAddRealValue()` and
  `plotAddComplexValue()` add nothing to such a vector): it has no
  further row and is left as the user has it. What is seen is what the
  runs that lived through it showed before: behind `unlet a` the plot
  has the scale and the other vectors with all their rows.
- **The plot is gone, or has lost the scale:** the rows behind the stop
  are the first rows of a new plot (`plotInit()`), as they are for the
  second plot of a transient with infotimes
  (`doc/claude/specs/tran-infotimes.md`, section 5.6). The new plot has
  the type and the title of the run and every vector of the run, it is
  the plot in use, as the plot of a run that begins is, and it gets the
  name that such a plot gets: `tran1` behind `destroy all`, the name of
  the destroyed plot behind `destroy tran3`. An ac or noise plot keeps
  its logarithmic scale (`OUTattributes()` keeps the grid of the scale
  with the run for that). One line on the standard output says so:

  ```
  Note: the plot of this run is no longer in the list of plots: the run goes on in a new plot, tran1, which begins with row 41 of the run
  Note: the plot of this run has lost its scale: the run goes on in a new plot, tran5, which begins with row 41 of the run
  ```

  The rows before the stop went with the plot that was destroyed. A
  plot that lost only its scale stays in the list with the rows that
  it has.

**The stops.** The count of the rows is that of the run and goes on
(`pointCount`): `stop after N` is met by row N of the run, `step n`
does n more points, and `No. of Data Rows` at the end is the number of
rows of the run, not of the new plot (137 for a new plot of 97 rows).
`stop when` reads the newest value of the vectors that it names in the
plot that the run writes, as it always did, so in the new plot: a
condition that is still true stops the run again one row later, as it
does without a destroy.

**The variable `interp`.** The rows that the stop had kept back are the
first rows of the new plot.

**The iplots** (`gr_iplot_forget()`). A vector that an iplot had kept
and that is in no plot any more is forgotten, the window of the iplot
does not draw it again, and the event node that it was made for no
longer calls back. Where the run goes on in a new
plot the iplot looks its names up again with the first row of that
plot, and draws it in a window of its own when it has 20 rows. An iplot
whose window `destroy` has closed is ended, as before.

**The event nodes of XSPICE** (`EVTresume_plot()`). Their values are
not rows of a plot: they belong to the job of the run, which `setplot`
finds by the name of the plot. The job of the run takes the name of the
new plot and keeps its data in use. That needs a function of its own:
making a plot the plot in use looks for a job of that name
(`plot_setcur()`, `EVTswitch_plot()`), and behind `destroy all` the new
plot has the name that an earlier run's plot had, whose job is still
there. The earlier job gives the name up.
`tests/xspice/digital/resume-destroyed-event.cir`.

**No refusal.** The brief of this work allowed a `resume` to be refused
(`$sim_status` 1) where going on could not be made safe. No such case
was found: a run into a file has no plot in memory; the shared library
is handed the new plot by `sh_vecinit()` (read, not run: this tree does
not build the library).

### Before and now

Valgrind (`-q --error-limit=no --num-callers=14`), a batch run of each
deck, on a copy of the executable that was linked with its symbols:
the number of invalid reads and writes on the build of `79050f64a` and
now. The two rows "in a window" are `ngspice -p` with a display of its
own (Xvfb).

| deck | before | now |
| --- | --- | --- |
| stop when, tran, `destroy all`, resume | 21 | 0 |
| the same with `destroy tran1` | 21 | 0 |
| stop, `destroy all`, `delete all`, a new tran | 0 | 0 |
| stop, `destroy all`, quit | 0 | 0 |
| `resume-destroyed.cir` | 21 | 0 |
| `resume-destroyed-interp.cir` | 28 | 0 |
| `resume-destroyed-infotimes.cir` | 14 | 0 |
| `resume-destroyed-rawfile.cir` | 0 | 0 |
| `resume-changed.cir` | 8, status 139 | 0 |
| `resume-destroyed-ac.cir` | 41 | 0 |
| `serve-resume-destroyed.srv` (pipe server) | 14 | 0 |
| `resume-destroyed-event.cir` (event nodes) | 14 | 0 |
| `resume-destroyed-iplot.cmd` (`ngspice -p`, no window) | 19, status 139 | 0 |
| ac analysis, `destroy all`, resume | 13 | 0 |
| dc sweep, `destroy all`, resume | 14 | 0 |
| noise analysis, `destroy all`, resume | 14 | 0 |
| `unlet a` during the stop | 7 | 0 |
| `setscale a`, `unlet time` during the stop | 7 | 0 |
| `iplot a db`, stop after 10, `destroy all`, resume, in a window | 19, status 139 | 0 |
| `iplot a in` in a window, stop after 40, `unlet a`, resume | 56 | 0 |
| a temperature set during the stop, `destroy all`, resume | 14 | 0 |

The column "now" was measured again on the build with the numbers of
the plots and the vectors, for every row but the two in a window, which
were measured on the build before these numbers and not again.

### What is as it was

Measured against the build of `79050f64a`, the standard output without
the lines of the run log, the standard error, the exit status and the
files that the decks write, byte for byte:

- a stop and a `resume` with nothing destroyed:
  `resume-loop.cir`, `resume-ended.cir`, `resume-loop-aborts.cir`,
  `stop-ended-loop.cir`; a deck with `stop when`, `alter`, `step` and
  `resume`; a deck with numbers as node names and saved values of
  devices, an ac analysis, a dc sweep and a noise analysis, each
  stopped and resumed; a `resume` while another plot is the plot in
  use; an iplot of a node and of an event node in a window;
- `destroy` of the plot of another run during the stop (the control of
  `resume-destroyed.cir`), and of the second plot of infotimes alone
  (the control of `resume-destroyed-infotimes.cir`);
- `destroy` of the plot of a run that has ended, `destroy all` with no
  run stopped, a new analysis and `quit` behind the destroy of a
  stopped run's plot, `reset` behind it;
- `remzerovec` during a stop, which removes a vector that has no row
  (the control of `resume-changed.cir`);
- a run into a file with `destroy all` during its stop.

`tests/regression/infotimes` and the tests of issues `0129` and `0130`
pass unchanged.

### Tests

- `tests/regression/exitstatus/resume-destroyed.cir`: the control
  (another plot destroyed), `destroy <the plot>`, `destroy all`, and
  the stops behind the new plot; a plot that `load` makes behind the
  destroy, and one that `setplot new` makes (criterion 8).
- `resume-destroyed-ac.cir`: an ac analysis, a dc sweep and a noise
  analysis with the plot of the run destroyed: the rows, the
  logarithmic scale of the new ac and noise plots, and the scale in
  front of the columns of `print` in the new dc plot.
- `resume-destroyed-interp.cir`: the same with the variable `interp`.
- `resume-destroyed-infotimes.cir`: with the second plot of infotimes;
  that plot alone, the plot of the run alone, both.
- `resume-destroyed-rawfile.cir`: a run into a file, the control.
- `resume-changed.cir`: `remzerovec` (the control), `unlet`, a vector
  of an ac analysis made real, the scale removed, and a vector that
  `let` makes by the name of one that `unlet` removed (criterion 8).
- `tests/regression/pipeserver/serve-resume-destroyed.srv`: the answers
  of `endreply`, the plots and the rows on the pipe server.
- `tests/xspice/digital/resume-destroyed-event.cir`: the values of the
  event nodes behind a `resume` into a new plot.
- `tests/regression/pipe/resume-destroyed-iplot.cmd`: an iplot of an
  event node across the `resume`, with the plot of the run destroyed
  and with the vector of the iplot removed (criterion 9). The iplot is
  given with `-d 1000000`, so no window is opened, with a display or
  without one.

They assert on what the run leaves and not on a crash, and fail on the
build of `79050f64a`, but for the control among them
(`resume-destroyed-rawfile.cir` passes there, as it should).

What each line of the change is held by, tried with a switch in
`src/frontend/outitf.c` that was taken out again:

| switched off | the test that fails | with |
| --- | --- | --- |
| the number of the plot is not asked (`run_plot_listed()`) | `resume-destroyed.cir` | the two lines "is no longer in the list of plots" of its parts E and F are not there |
| the number of a vector is not asked (`run_plot_sound()`) | `resume-changed.cir` | the line `E-ROWS ... a=1 value=5` of its part E is not there (`a=98` on the build that asked for the name) |
| the new plot does not get the grid of the scale | `resume-destroyed-ac.cir` | the two lines of `display` with `grid = xlog` are not there |
| the new plot does not say that it has a scale (`pl_ndims`) | `resume-destroyed-ac.cir` | the header and the two rows of `print a` are not there |
| the iplots are not told of the new plot (`gr_iplot_forget(TRUE)`) | `resume-destroyed-iplot.cmd` | part A: the least value of `db` is 0, expected 3 |
| the iplots are not told of a vector that is gone (`gr_iplot_forget(FALSE)`) | `resume-destroyed-iplot.cmd` | part B: the scale of the removed vector has 34 values, expected the 2 of the stop |
| the numbers are not asked for the second plot of infotimes (`info_sound()`) | none | |

Held by no test of `make check`:

- **A plain `unlet a` during the stop.** Part B of `resume-changed.cir`
  shows the same lines on the build of `79050f64a` wherever the run
  lives: the rows of `a` went into memory that was freed, which is seen
  under valgrind only (7 reports there, none now). Part E of the same
  deck, run alone, fails there (`a` has 98 values in one run of three,
  the other two end with a segmentation fault), but for the vector that
  was made in that memory, not for the rows that went into it.
- **The numbers in `info_sound()`.** No deck was found in which the
  second plot of infotimes is taken for another one by its address
  (tried: the plot written, destroyed and loaded, with ten vectors and
  with six): the vectors would have to come back at the same addresses
  in the same order with the same number of rows. The check is the one
  of the plot of the run, by the same function.
- **What `gr_iplot_forget()` does to a window**: the link of a vector
  that is gone is taken out of the list that the window draws from. A
  window is needed to see it; the two rows "in a window" of the table
  above are the evidence, by hand.

## Not Changed

- **A `resume` into a new plot that fails before its first row leaves
  that plot without rows.** The plot is made when the run goes on, not
  with its first row: stop, `destroy all`, a temperature at which the
  next step fails, `resume` leaves `tran1` with vectors of no length
  and `$sim_status` 1, where the list had no such plot before.
- **`quit` behind a `step` that was used up and a transient whose
  operating point failed** still ends with a segmentation fault (issue
  `0130`, Not Changed): status 139 before and now. It is the
  description of the run that is ended twice there, not the plot.
- **The plot of a stopped run that is given up for another circuit and
  destroyed before `quit`** (issue `0130`, Not Changed) was read as a
  hazard and is none: measured, status 0 and no report of valgrind,
  before and now. `OUTendPlot()` does not read the plot of a transient.
- **`removecirc` can take the wrong plot out of the list.** With two
  plots of another circuit in front of the plots of the circuit that is
  removed, it leaves one of those and takes out one of the other
  circuit. Measured: a circuit with two plots is removed while a
  circuit that was loaded behind it has a stopped run with infotimes;
  the plot of that run leaves the list and the first plot of the
  removed circuit stays in it. Not cured here. A `resume`
  of that run wrote on in the plot that no list had; now it goes on in
  a new plot that is in the list, and the rows before the stop stay in
  the plot that was taken out.
- **`setplot` to an earlier plot during a stop, and `resume`, in a
  circuit with event nodes** lets the run go on with the event data of
  the earlier run, before and now (10 values and 18 became 12 and 6).
  Found here; nothing is destroyed in it.
- **An iplot knows the vector that it shows by its address**
  (`vec_listed()` in `gr_iplot_forget()`), not by its number: a vector
  that is made between the `unlet` and the `resume` in the memory of
  the one that the iplot had kept, in any plot of the list, is taken
  for it, and the iplot marks it and, for an event node, adds values
  to it. It is a vector that exists, so nothing is written into freed
  memory. Read, not run; a cure needs the number in `struct dbcomm`.
- **An iplot of an event node that is deleted** (`delete all`) leaves
  its callback at the node (`EVTnew_value_call()`), and the next run
  calls it with the entry that was freed: `iplot db`, `tran`, `delete
  all`, `tran` ends with a segmentation fault, on the build of
  `79050f64a` as now. By reading, an iplot that stays gets one more
  callback with each run. Found here, nothing of it is in a stop or a
  destroy; `resume-destroyed-iplot.cmd` reads its circuit anew for its
  second part for that reason.
- **A run that begins in a plot which has the name of an earlier run's
  plot** (`tran`, `destroy all`, `tran`) reads the values of its event
  nodes from the earlier run: at a stop after 30 rows the node `db` has
  the 18 values of the whole first run, on the build of `79050f64a` as
  now. It is what `EVTresume_plot()` cures for a run that goes on;
  `EVTsetup_plot()`, for a run that begins, is as it was.
- **The numbers of the plots and the vectors are counted without a
  lock.** In the shared library two threads can make vectors at once
  and a number can then be given twice. The address is asked as well,
  so two vectors that both exist are still told apart.
- **A vector that the window of an iplot shows and that `unlet`
  removes** is still in the list of that window until the `resume`:
  the window system can ask for the window to be drawn again while the
  run is stopped, and that reads the vector. Read, not run. The cure
  belongs to the command that removes the vector.
- **An iplot where there is no display** (the pipe server, a batch
  run) reads values that were never set when it is drawn: 41 reports of
  valgrind for one node, with a destroy and without, before and now.
- **The shared library.** By reading, `sh_vecinit()` is handed the new
  plot. A plot that has lost a vector, or got one by `let`, during a
  stop has fewer or more vectors than the run, and `sh_vecinit()` and
  `sh_ExecutePerLoop()` count by the number of the run: as before, not
  run.
- **tclspice** (not built here). With the variable `interp` a row is
  handed to `blt_relink()` with the vector of the run: for a vector
  that the run has forgotten that is no vector now, and was a freed
  one before. Read, not run.
- **The periodic steady state and the S-parameter analysis** go on
  through the same branch (`DCpss()`, `SPan()`); not run here.
- `ngspice --features` and the variables of `ft_cpinit()` are as they
  were: a program cannot ask an executable whether it has this change.
