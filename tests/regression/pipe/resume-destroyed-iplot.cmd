* An iplot across a resume behind a stop: it gives up the vector of a plot that is gone, and of a vector that was removed
*
* An iplot keeps the vectors that it shows, from the first row of the
* run on (gr_iplot() in src/frontend/plotting/graf.c). For an event node
* of XSPICE that is a vector which the iplot itself has put into the
* plot of the run, with a scale of its own, <node>_steps: the node calls
* back with each new value, and the value is added to that vector
* (new_event()).
*
* While a run is stopped its plot can be destroyed, and a vector of it
* removed. A run that goes on tells the iplots (gr_iplot_forget(), from
* beginPlot() in src/frontend/outitf.c; doc/codex/issues/0127): without
* that the iplot went on with the vector that it had kept, which was
* freed, and the event node added its values to it.
*
*   A. The plot of the run is destroyed during the stop, and the run goes
*      on in a new plot. The iplot begins anew there, as it does for a
*      run that begins: the new plot has the vector of the node db, and
*      the values that the node took behind the stop are in it.
*   B. The plot stays and 'unlet db' removes the vector of the iplot.
*      The node no longer calls back: the scale of that vector, which
*      was not removed, has the values that it had at the stop and no
*      more.
*
* The iplot is 'iplot -d 1000000 db+3'. With -d the window of an iplot
* is not opened before the run has that many rows, so no window is
* opened here, with a display or without one. With +3 the vector that
* the iplot puts into the plot has the values of the node, 0 and 1,
* moved up by 3: that tells it from the values that a question for db
* gets from the event data where the plot has no such vector.
*
* It fails in A on a ngspice whose iplot is not told: the new plot has
* no vector of the node, and db is 0 and 1 there. With A cut out it
* fails in B: the scale goes on growing, through the vector that was
* freed. Either may end with a segmentation fault instead.
*
* Every check is fail-fast with 'quit 1'. Each number that a check reads
* is seeded with a value that fails, and each check passes on a
* comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let const.s = -1
let const.lo = -1
let const.hi = -1
let const.n0 = -1
let const.n1 = -1
let const.t0 = -1

* tests/bin/spinit, which the pipe suite uses, loads no code models, so
* the two that are needed are loaded here from the build tree. The tests
* run with the build directory tests/regression/pipe as working
* directory, so the .cm files sit three levels up. Not to find one is a
* failure: the test is run in a build with XSPICE only (Makefile.am), so
* the files exist.
set cmdir = "../../../src/xspice/icm"
set silent_fileio
let have_cm = 0
fopen fh "$cmdir/analog/analog.cm"
if $fh >= 0
  fclose $fh
  let have_cm = have_cm + 1
end
fopen fh "$cmdir/digital/digital.cm"
if $fh >= 0
  fclose $fh
  let have_cm = have_cm + 1
end
unset silent_fileio
if have_cm < 2
  echo "ERROR: there is no analog.cm or no digital.cm under $cmdir"
  quit 1
end
codemodel $cmdir/analog/analog.cm
codemodel $cmdir/digital/digital.cm

source resume-destroyed-iplot.cir

* --- A: the plot of the run destroyed during the stop
iplot -d 1000000 db+3
stop after 30
tran 1n 100n
let const.lo = vecmin(tran1.db)
let const.n0 = length(tran1.db_steps)
if not (const.lo > 2.5)
  echo "ERROR: A: at the stop the plot of the run has no vector of the node db from the iplot (the least value of db is $&const.lo, expected 3 or 4)"
  quit 1
end
if not (const.n0 > 0)
  echo "ERROR: A: at the stop the vector of the node db has no scale db_steps ($&const.n0 values)"
  quit 1
end
destroy all
resume
let const.s = $sim_status
if not (const.s < 1)
  echo "ERROR: A: the resume behind 'destroy all' left sim_status $&const.s, expected 0"
  quit 1
end
let const.t0 = tran1.time[0]
if not (const.t0 > 0)
  echo "ERROR: A: the run did not go on in a new plot tran1 (its first time is $&const.t0, expected one behind the stop)"
  quit 1
end
let const.lo = -1
let const.lo = vecmin(tran1.db)
let const.hi = vecmax(tran1.db)
if not (const.lo > 2.5)
  echo "ERROR: A: the new plot has no vector of the node db from the iplot: the least value of db is $&const.lo, expected 3 (the iplot was not told that the plot of the run is gone)"
  quit 1
end
if not (const.hi > 3.5)
  echo "ERROR: A: the vector of the node db in the new plot never has the 1 of the node, moved up by 3 (its greatest value is $&const.hi)"
  quit 1
end
let const.n1 = length(tran1.db_steps)
if not (const.n1 > const.n0)
  echo "ERROR: A: the vector of the node db in the new plot has $&const.n1 values, expected more than the $&const.n0 of the stop: the node took new values behind it"
  quit 1
end
echo "A: the iplot has the node db in the new plot, $&const.n1 values from $&const.lo to $&const.hi"

* --- B: the vector of the iplot removed during the stop, the plot in place
* The circuit is read anew: this run has an iplot, and event nodes, that
* no run before it has used. The plot of part A stays, so the plot of
* this run is tran2.
source resume-destroyed-iplot.cir
let const.s = -1
let const.lo = -1
let const.n0 = -1
let const.n1 = -1
let const.t0 = -1
iplot -d 1000000 db+3
stop after 30
tran 1n 100n
let const.lo = vecmin(tran2.db)
let const.n0 = length(tran2.db_steps)
if not (const.lo > 2.5)
  echo "ERROR: B: at the stop the plot of the run has no vector of the node db from the iplot (the least value of db is $&const.lo, expected 3 or 4)"
  quit 1
end
if not (const.n0 > 0)
  echo "ERROR: B: at the stop the vector of the node db has no scale db_steps ($&const.n0 values)"
  quit 1
end
unlet db
resume
let const.s = $sim_status
if not (const.s < 1)
  echo "ERROR: B: the resume behind 'unlet db' left sim_status $&const.s, expected 0"
  quit 1
end
let const.n1 = length(tran2.db_steps)
if not (const.n1 > 0)
  echo "ERROR: B: the plot of the run has lost the vector db_steps"
  quit 1
end
if not (const.n1 < const.n0 + 1)
  echo "ERROR: B: the scale of the vector that 'unlet db' removed has $&const.n1 values, expected the $&const.n0 of the stop: the node went on calling back, with the vector that was freed"
  quit 1
end
let const.t0 = length(tran2.time)
if not (const.t0 > 100)
  echo "ERROR: B: the run did not go on in its plot (the scale has $&const.t0 rows, expected the 142 of the run)"
  quit 1
end
echo "B: the node db no longer calls back, its scale has the $&const.n1 values of the stop"

echo "resume-destroyed-iplot: the checks passed"
quit 0
