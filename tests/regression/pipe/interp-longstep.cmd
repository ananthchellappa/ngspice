* "option interp" and computed steps that are longer than the print step
*
* With "option interp" a transient is written on the grid of its print
* step: a row for the start time, for every point of the grid and for the
* stop time. The values of a point of the grid are interpolated linearly
* between the two computed timepoints that enclose it.
*
* The simulator takes no step longer than the print step unless it is
* allowed to, by a maximum step on the .tran line (.tran 1n 100n 0 5n) or
* by "set nostepsizelimit". Then a computed step passes several points of
* the grid. The writers of the plot and of a rawfile that is filled while
* the analysis runs (src/frontend/outitf.c) wrote one row at a computed
* timepoint and no more, so the grid fell behind the simulation. The rows
* that were written held values of the wrong time, taken from the line
* through the last two computed timepoints far outside them, and at the
* stop time the rest of the grid was left out: 24 rows where 101 are due.
*
* Two transients, each without the option, which shows the computed
* timepoints, with it into a plot and with it into a rawfile:
*   interp-longstep.cir, 0 to 100 ns. The plot has to hold the 101 points
*   of the grid, and at each the value that 'interpolate' finds between
*   the computed timepoints of the run without the option. The file is
*   written in ASCII and in binary.
*   interp-longstep-start.cir, the same from 52 ns to 100.5 ns. The first
*   timepoint that is handed to the writers lies behind points of the
*   grid. No timepoint before them is handed over, so they cannot be
*   interpolated and get no row: the first row is the first point of the
*   grid behind that timepoint. The last computed step passes points of
*   the grid and ends at the stop time, which is no point of the grid:
*   these points have their rows, and the stop time has the last one.
* The rawfiles are read back with 'load' and have to hold what the plots
* hold.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f il_grid.raw il_bin.raw il_start.raw

* --- seeded, so that a run that leaves no plot or no file fails below
* --- instead of passing
let n_free = -1
let step_max = -1
let n_grid = -1
let nlines = -1
let announced = -1
let nvars = -1
let body = -1
let n_free2 = -1
let t_first = -1
let t_before_stop = 1
let n_grid2 = -1
let n_due2 = -2
let n_file = -1

* ======================================================================
* 1. interp-longstep.cir: .tran 1n 100n 0 5n
* ======================================================================
source interp-longstep.cir
run
let const.n_free = length(tran1.time)
let const.step_max = vecmax(tran1.time[1, const.n_free - 1] - tran1.time[0, const.n_free - 2])

* --- the circuit does what this file is written for: computed steps that
* --- pass more than one point of the grid
if const.n_free < 2 or const.n_free > 50 or const.step_max < 2e-9
  echo "ERROR: 1: the transient without the option has $&const.n_free points and its longest step is $&const.step_max s, expected 50 points at most and a step of more than two print steps of 1e-9 s"
  let const.fail_count = const.fail_count + 1
end

option interp
run
setplot tran2
let const.n_grid = length(tran2.time)
if const.n_grid ne 101
  echo "ERROR: 1: with the option the plot of the transient has $&const.n_grid points, expected the 101 of the grid, 0 to 100 ns"
  let const.fail_count = const.fail_count + 1
else
  let toff = 1
  let voff = 1
  let toff = vecmax(abs(tran2.time - 1e-9 * vector(101)))
  let voff = vecmax(abs(tran2.v(out) - interpolate(tran1.v(out))))
  if toff > 1e-18 or voff > 1e-12
    echo "ERROR: 1: the plot differs from the grid by $&toff s in a time, and from the computed timepoints, interpolated linearly, by $&voff V in v(out), allowed 1e-18 s and 1e-12 V"
    let const.fail_count = const.fail_count + 1
  end
end
let const.grid_time = tran2.time
let const.grid_out = tran2.v(out)

* --- the ASCII rawfile: a row is a line with the time and one line for
* --- each of the three other columns
set filetype = ascii
run il_grid.raw
set sg = "`awk 'f{n++} /^Values:/{f=1} END{print n+0}' il_grid.raw`"
let const.nlines = $sg
if const.nlines ne 4 * 101
  echo "ERROR: 1: the ASCII rawfile has $&const.nlines lines behind 'Values:', expected 4 for each of the 101 rows"
  let const.fail_count = const.fail_count + 1
end

* --- the binary rawfile: behind the line "Binary:" 8 bytes for each number
* --- of each row that the header announces
set filetype = binary
run il_bin.raw
set hdr = "`sed '/^Binary:/q' il_bin.raw | wc -c`"
set all = "`wc -c < il_bin.raw`"
set npt = "`sed -n -e 's/^No. Points: *//p' -e '/^Binary:/q' il_bin.raw`"
set nvr = "`sed -n -e 's/^No. Variables: *//p' -e '/^Binary:/q' il_bin.raw`"
let const.body = $all - $hdr
let const.announced = $npt
let const.nvars = $nvr
if const.announced ne 101 or const.nvars ne 4 or const.body ne 8 * 4 * 101
  echo "ERROR: 1: the header of the binary rawfile announces $&const.announced points of $&const.nvars variables and $&const.body bytes follow it, expected 101 points, 4 variables and 3232 bytes"
  let const.fail_count = const.fail_count + 1
end

* ======================================================================
* 2. interp-longstep-start.cir: .tran 1n 100.5n 52n 5n
* ======================================================================
unset interp
source interp-longstep-start.cir
run
let const.n_free2 = length(tran3.time)
let const.t_first = tran3.time[0]
let const.t_before_stop = tran3.time[const.n_free2 - 2]

* --- the circuit does what this file is written for: the first computed
* --- timepoint lies behind two points of the grid or more, 53 ns and
* --- 54 ns, and the last computed step passes 99 ns and 100 ns
if const.t_first <= 54e-9 or const.t_first >= 99e-9 or const.t_before_stop >= 99e-9
  echo "ERROR: 2: the transient without the option begins at $&const.t_first s and its last step begins at $&const.t_before_stop s, expected a begin behind 54e-9 s and a last step from before 99e-9 s"
  let const.fail_count = const.fail_count + 1
end

* --- the rows that are due: the points of the grid, 52 ns + k * 1 ns, from
* --- the first one that is not before the first computed timepoint to
* --- 100 ns, k = 48, and the stop time
let const.k_first = ceil((const.t_first - 52e-9) / 1e-9)
let const.n_due2 = 48 - const.k_first + 2

option interp
run
setplot tran4
let const.n_grid2 = length(tran4.time)
if const.n_grid2 ne const.n_due2
  echo "ERROR: 2: with the option the plot of the transient has $&const.n_grid2 points, expected $&const.n_due2: the grid from the first point behind $&const.t_first s to 100 ns, and the stop time"
  let const.fail_count = const.fail_count + 1
else
  let toff = 1
  let tend = 1
  let voff = 1
  let toff = vecmax(abs(tran4.time[0, const.n_due2 - 2] - 1e-9 * (52 + const.k_first + vector(const.n_due2 - 1))))
  let tend = abs(tran4.time[const.n_due2 - 1] - 100.5e-9)
  let voff = vecmax(abs(tran4.v(out) - interpolate(tran3.v(out))))
  if toff > 1e-18 or tend > 1e-18 or voff > 1e-12
    echo "ERROR: 2: the plot differs from the grid by $&toff s in a time, from the stop time by $&tend s in its last time, and from the computed timepoints, interpolated linearly, by $&voff V in v(out), allowed 1e-18 s and 1e-12 V"
    let const.fail_count = const.fail_count + 1
  end
end
let const.grid2_time = tran4.time
let const.grid2_out = tran4.v(out)

set filetype = ascii
run il_start.raw

* ======================================================================
* 3. what the three rawfiles hold. A file that is not loaded leaves the
*    current plot the one it was.
* ======================================================================
set plotbefore = $curplot
load il_grid.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 1: the ASCII rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne 101 or length(v(out)) ne 101 or const.n_grid ne 101
    echo "ERROR: 1: the ASCII rawfile has $&const.n_file points and the plot $&const.n_grid, expected 101"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid_time))
    let voff = vecmax(abs(v(out) - const.grid_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: 1: the ASCII rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

let const.n_file = -1
set plotbefore = $curplot
load il_bin.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 1: the binary rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne 101 or length(v(out)) ne 101 or const.n_grid ne 101
    echo "ERROR: 1: the binary rawfile has $&const.n_file points and the plot $&const.n_grid, expected 101"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid_time))
    let voff = vecmax(abs(v(out) - const.grid_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: 1: the binary rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

let const.n_file = -1
set plotbefore = $curplot
load il_start.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: 2: the rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne const.n_due2 or length(v(out)) ne const.n_due2 or const.n_grid2 ne const.n_due2
    echo "ERROR: 2: the rawfile has $&const.n_file points and the plot $&const.n_grid2, expected $&const.n_due2"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.grid2_time))
    let voff = vecmax(abs(v(out) - const.grid2_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: 2: the rawfile differs from the plot by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

shell rm -f il_grid.raw il_bin.raw il_start.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a transient with the option interp and steps longer than the print step failed"
  quit 1
else
  echo "INFO: with the option interp a computed step that is longer than the print step gives every point of the grid it passes a row, in the plot and in the rawfile"
  quit 0
end
