* "option interp" and a saved name that does not exist: the rows of the rawfile
*
* A rawfile that is filled while the analysis runs ('ngspice -b -r <file>',
* 'run <file>'; src/frontend/outitf.c) has a column for every saved name,
* also for a value of a device that the circuit does not have: the writer
* warns once and writes a 0 in every row.
*
* With "option interp" a transient is written on the grid of its print
* step, and no row is written for a computed timepoint that lies before
* the next point of the grid. The writer for the option wrote the 0 of
* the unknown name for these timepoints as well, behind the last row: in
* an ASCII file a line for each, so that 'load' found a strange line and
* refused the file; in a binary file a number behind the end of the buffer
* of the row for each, into memory that belongs to something else.
*
* Here the transient of interp-save-unknown.cir is run with the option
* into a plot, which another routine writes (the unknown name is a vector
* without a value there), and into an ASCII rawfile, which is read back
* with 'load'. The warning goes to the standard error, which this
* directory does not see: tests/regression/exitstatus/interp-save-unknown.cir
* counts it, in a batch run into a binary file.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
set filetype = ascii
let fail_count = 0

* --- seeded, so that a run that leaves no plot fails below instead of
* --- passing: the numbers of points, and the number of lines of values
* --- in the file
let n_free = -1
let n_grid = -1
let n_file = -1
let nlines = -1

source interp-save-unknown.cir
save v(out) @r9[resistance]
run
let const.n_free = length(tran1.time)

option interp
run
let const.n_grid = length(tran2.time)
let const.grid_time = tran2.time
let const.grid_out = tran2.v(out)

* --- the circuit does what this file is written for: 6 points on the grid
* --- and computed timepoints between them, for which no row is written
if const.n_grid ne 6 or const.n_free < 12
  echo "ERROR: the plot of the transient has $&const.n_grid points with the option and $&const.n_free without it, expected 6 and 12 or more"
  let const.fail_count = const.fail_count + 1
end

* --- the rawfile: a row is a line with the time and one line for each of
* --- the two other columns, and nothing else follows "Values:"
set plotbefore = $curplot
run isu_grid.raw
set sg = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' isu_grid.raw`"
let const.nlines = $sg
if const.nlines ne 3 * const.n_grid
  echo "ERROR: the rawfile has $&const.nlines lines behind 'Values:', expected 3 for each of the $&const.n_grid rows"
  let const.fail_count = const.fail_count + 1
end

* --- and what it holds. A file that is not loaded leaves the current plot
* --- the one it was.
load isu_grid.raw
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

* the column of the unknown name: a 0 in every row
  let nz = -1
  let zmax = 1
  let nz = length(v(@r9[resistance]))
  let zmax = vecmax(abs(v(@r9[resistance])))
  if nz ne const.n_grid or zmax ne 0
    echo "ERROR: the column of the unknown name has $&nz values in the rawfile, the largest $&zmax, expected $&const.n_grid values that are 0 (-1 values: the file has no such column)"
    let const.fail_count = const.fail_count + 1
  end
end

shell rm -f isu_grid.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the rawfile of a transient with the option interp and an unknown saved name failed"
  quit 1
else
  echo "INFO: with the option interp an unknown saved name is a column of zeros in the rows of the rawfile and nothing else"
  quit 0
end
