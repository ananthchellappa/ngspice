* "option interp" and a binary rawfile: the rows of the grid and no others
*
* With "option interp" a transient is written on the grid of its print
* step. A computed timepoint that lies before the next point of the grid
* is kept for the interpolation and no row is written for it.
*
* The writer of a rawfile that is filled while the analysis runs
* ('ngspice -b -r <file>', 'run <file>'; src/frontend/outitf.c) collects
* the numbers of a row of a binary file in a buffer and writes the buffer
* when the row is complete. The writer for the option wrote the buffer for
* every computed timepoint, also for one without a row: the last row was
* in the file once more for each of them. The header announced the rows of
* the grid, the file held a row for every computed timepoint, and 'load'
* refused it. An ASCII file has no buffer and was not affected.
*
* Three transients are run with the option into a plot, which another
* routine writes, and into a binary rawfile:
*   a low pass, with everything saved;
*   the same with a saved value of a device that the circuit does not
*   have, which is a column of zeros in the file;
*   the low pass with a start time above 0, where the first timepoints
*   handed to the writer have no row.
* Of each file the size is taken: behind the line "Binary:" it holds 8
* bytes for each number of each row that the header announces. Then the
* file is read back with 'load' and has to hold what the plot holds.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
set filetype = binary
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f ib_plain.raw ib_unknown.raw ib_start.raw

* --- seeded, so that a run that leaves no plot or no file fails below
* --- instead of passing: the points of the plots, and of each file the
* --- points and the variables of its header, the bytes behind the header
* --- and the lines "Binary:"
let n_grid = -1
let n_file = -1
let announced = -1
let nvars = -1
let body = -1
let nbinary = -1

* ======================================================================
* 1. the low pass of interp-save-unknown.cir, 6 points on the grid
* ======================================================================
source interp-save-unknown.cir
option interp
run
let const.n_grid = length(tran1.time)
let const.grid_time = tran1.time
let const.grid_out = tran1.v(out)

* --- the circuit does what this file is written for
if const.n_grid ne 6
  echo "ERROR: 1: with the option the plot of the transient has $&const.n_grid points, expected the 6 of the grid"
  let const.fail_count = const.fail_count + 1
end

set plotbefore = $curplot
run ib_plain.raw
set hdr = "`sed '/^Binary:/q' ib_plain.raw | wc -c`"
set all = "`wc -c < ib_plain.raw`"
set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' ib_plain.raw`"
set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Binary:/q' ib_plain.raw`"
let const.body = $all - $hdr
let const.announced = $npt
let const.nvars = $nvr
if const.announced ne const.n_grid or const.nvars ne 4
  echo "ERROR: 1: the header of the rawfile announces $&const.announced points of $&const.nvars variables, expected $&const.n_grid as the plot and 4"
  let const.fail_count = const.fail_count + 1
end
if const.body ne 8 * const.nvars * const.announced
  let rows = const.body / (8 * const.nvars)
  echo "ERROR: 1: the rawfile holds $&const.body bytes behind 'Binary:', that is $&rows rows of $&const.nvars numbers, and its header announces $&const.announced rows"
  let const.fail_count = const.fail_count + 1
end

* --- and what it holds. A file that is not loaded leaves the current plot
* --- the one it was.
load ib_plain.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 1: the binary rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne const.n_grid or length(v(out)) ne const.n_grid
    echo "ERROR: 1: the rawfile has $&const.n_file points, expected $&const.n_grid as the plot"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid_time))
    let voff = vecmax(abs(v(out) - const.grid_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: 1: the rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

* ======================================================================
* 2. the same with a saved value of r9, which the circuit does not have
* ======================================================================
let const.n_grid = -1
let const.n_file = -1
let const.announced = -1
let const.nvars = -1
let const.body = -1

save v(out) @r9[resistance]
set plotbefore = $curplot
run
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 2: the transient with the unknown name left no plot"
  let const.fail_count = const.fail_count + 1
else
  let const.n_grid = length(time)
  let const.grid_time = time
  let const.grid_out = v(out)
end
if const.n_grid ne 6
  echo "ERROR: 2: with the option the plot of the transient with the unknown name has $&const.n_grid points, expected the 6 of the grid"
  let const.fail_count = const.fail_count + 1
end

set plotbefore = $curplot
run ib_unknown.raw
set hdr = "`sed '/^Binary:/q' ib_unknown.raw | wc -c`"
set all = "`wc -c < ib_unknown.raw`"
set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' ib_unknown.raw`"
set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Binary:/q' ib_unknown.raw`"
let const.body = $all - $hdr
let const.announced = $npt
let const.nvars = $nvr
if const.announced ne const.n_grid or const.nvars ne 3
  echo "ERROR: 2: the header of the rawfile announces $&const.announced points of $&const.nvars variables, expected $&const.n_grid as the plot and 3"
  let const.fail_count = const.fail_count + 1
end
if const.body ne 8 * const.nvars * const.announced
  let rows = const.body / (8 * const.nvars)
  echo "ERROR: 2: the rawfile holds $&const.body bytes behind 'Binary:', that is $&rows rows of $&const.nvars numbers, and its header announces $&const.announced rows"
  let const.fail_count = const.fail_count + 1
end

load ib_unknown.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 2: the binary rawfile of the transient with the unknown name was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne const.n_grid or length(v(out)) ne const.n_grid
    echo "ERROR: 2: the rawfile has $&const.n_file points, expected $&const.n_grid as the plot"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid_time))
    let voff = vecmax(abs(v(out) - const.grid_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: 2: the rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end

* the column of the unknown name: a 0 in every row
  let nz = -1
  let zmax = 1
  let nz = length(v(@r9[resistance]))
  let zmax = vecmax(abs(v(@r9[resistance])))
  if nz ne const.n_grid or zmax ne 0
    echo "ERROR: 2: the column of the unknown name has $&nz values in the rawfile, the largest $&zmax, expected $&const.n_grid values that are 0 (-1 values: the file has no such column)"
    let const.fail_count = const.fail_count + 1
  end
end

* ======================================================================
* 3. the low pass of interp-tstart.cir: a start time of 5 ns, the grid has
*    15 points from 6 ns to 20 ns and one more if the point of 5 ns is there
* ======================================================================
let const.n_grid = -1
let const.n_file = -1
let const.announced = -1
let const.nvars = -1
let const.body = -1

source interp-tstart.cir
option interp
set plotbefore = $curplot
run
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 3: the transient with the start time left no plot"
  let const.fail_count = const.fail_count + 1
else
  let const.n_grid = length(time)
  let const.grid_time = time
  let const.grid_out = v(out)
end
if const.n_grid ne 15 and const.n_grid ne 16
  echo "ERROR: 3: with the option the plot of the transient with the start time has $&const.n_grid points, expected the 15 or 16 of the grid"
  let const.fail_count = const.fail_count + 1
end

set plotbefore = $curplot
run ib_start.raw
set hdr = "`sed '/^Binary:/q' ib_start.raw | wc -c`"
set all = "`wc -c < ib_start.raw`"
set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' ib_start.raw`"
set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Binary:/q' ib_start.raw`"
set nbi = "`grep -c '^Binary:' ib_start.raw`"
let const.body = $all - $hdr
let const.announced = $npt
let const.nvars = $nvr
let const.nbinary = $nbi
if const.announced ne const.n_grid or const.nvars ne 4
  echo "ERROR: 3: the header of the rawfile announces $&const.announced points of $&const.nvars variables, expected $&const.n_grid as the plot and 4"
  let const.fail_count = const.fail_count + 1
end
if const.nbinary ne 1
  echo "ERROR: 3: the rawfile has the line 'Binary:' $&const.nbinary times, expected once"
  let const.fail_count = const.fail_count + 1
end
if const.body ne 8 * const.nvars * const.announced
  let rows = const.body / (8 * const.nvars)
  echo "ERROR: 3: the rawfile holds $&const.body bytes behind 'Binary:', that is $&rows rows of $&const.nvars numbers, and its header announces $&const.announced rows"
  let const.fail_count = const.fail_count + 1
end

load ib_start.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 3: the binary rawfile of the transient with the start time was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne const.n_grid or length(v(out)) ne const.n_grid
    echo "ERROR: 3: the rawfile has $&const.n_file points, expected $&const.n_grid as the plot"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid_time))
    let voff = vecmax(abs(v(out) - const.grid_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: 3: the rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

shell rm -f ib_plain.raw ib_unknown.raw ib_start.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the binary rawfile of a transient with the option interp failed"
  quit 1
else
  echo "INFO: the binary rawfile of a transient with the option interp holds the rows its header announces, and they are the rows of the plot"
  quit 0
end
