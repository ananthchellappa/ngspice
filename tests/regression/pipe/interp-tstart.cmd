* "option interp" and a start time above 0: the rawfile has one header
*
* With "option interp" a transient is written on the grid of its print
* step. A computed timepoint that lies before the next point of the grid
* is kept for the interpolation and no row is written for it. With a start
* time above 0 (.tran 1n 20n 5n) the first timepoints handed to the
* writer are of that kind: they lie between 5 ns and 6 ns, and the first
* row of the output is the one of 6 ns.
*
* The writer of a rawfile that is filled while the analysis runs
* ('ngspice -b -r <file>', 'run <file>'; src/frontend/outitf.c) writes the
* list of the variables and the line "Values:" when it is given the first
* point. It took "no row written so far" for "the first point", so the
* list and the line were written again for every timepoint before the
* first row, and 'load' refused the file as a bad rawfile.
*
* The transient is run without the option, which shows the computed
* timepoints; with it into a plot, which another routine writes and which
* has no header; and with it into an ASCII rawfile, which is read back
* with 'load' and has to hold what the plot holds.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
set filetype = ascii
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of points, the first computed time, and what
* --- the header of the file holds
let n_free = -1
let t_first = -1
let n_grid = -1
let n_file = -1
let sig = -1

source interp-tstart.cir
run
let const.n_free = length(tran1.time)
let const.t_first = tran1.time[0]

option interp
run
let const.n_grid = length(tran2.time)
let const.grid_time = tran2.time
let const.grid_out = tran2.v(out)

* --- the circuit does what this file is written for: a computed timepoint
* --- before the first point of the grid, and with the option a plot on
* --- the grid, which has 15 points from 6 ns to 20 ns and one more if the
* --- point of 5 ns is there
if const.t_first <= 5e-9 or const.t_first >= 6e-9 or const.n_free < 32
  echo "ERROR: the transient without the option has $&const.n_free points and begins at $&const.t_first s, expected 32 points or more and a begin between 5e-9 s and 6e-9 s: no timepoint lies before the first point of the grid"
  let const.fail_count = const.fail_count + 1
end
if const.n_grid ne 15 and const.n_grid ne 16
  echo "ERROR: with the option the plot of the transient has $&const.n_grid points, expected the 15 or 16 of the grid"
  let const.fail_count = const.fail_count + 1
end

* --- the rawfile: the lines of its header. The list of the variables has
* --- two voltages, v(in) and v(out), and is followed by "Values:".
set plotbefore = $curplot
run it_grid.raw
set sg = "`awk '/^Values:/{v++} /voltage/{n++} END{print v*1000+n}' it_grid.raw`"
let const.sig = $sg
let nvalues = floor(const.sig / 1000)
let nvolt = const.sig - 1000 * nvalues
if const.sig ne 1002
  echo "ERROR: the rawfile has the line 'Values:' $&nvalues times and $&nvolt lines that name a voltage, expected 1 and 2: the list of the variables is in the file more than once"
  let const.fail_count = const.fail_count + 1
end

* --- and its rows. A file that is not loaded leaves the current plot the
* --- one it was.
load it_grid.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: the rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne const.n_grid or length(v(out)) ne const.n_grid
    echo "ERROR: the rawfile has $&const.n_file points, expected $&const.n_grid as the plot"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid_time))
    let voff = vecmax(abs(v(out) - const.grid_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: the rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

shell rm -f it_grid.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the rawfile of a transient with the option interp and a start time failed"
  quit 1
else
  echo "INFO: the rawfile of a transient with the option interp and a start time has one header and the rows of the plot"
  quit 0
end
