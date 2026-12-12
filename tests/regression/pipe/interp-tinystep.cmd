* "option interp" and a print step that is too small to move the grid on
*
* With "option interp" a transient is written on the grid of its print
* step, and a computed step that is longer than the print step gives every
* point of the grid that it passes a row (interp-longstep.cmd). The points
* of the grid are found by adding the print step again and again. A print
* step that is below the resolution of the time, 1e-26 s at 1 ns, adds
* nothing: the next point of the grid is the same point, and a writer that
* goes on to the next point until it has reached the computed timepoint
* never ends. ngspice then neither answers nor ends.
*
* On a grid that is finer than the times a double can hold, every computed
* timepoint is a point of the grid. So each gets its row, with its own
* time and values: the plot and the rawfile of the transient with the
* option hold what the transient without it holds.
*
* An ngspice without that never returns from the second 'run' of this
* file.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f itiny_grid.raw

* --- seeded, so that a run that leaves no plot or no file fails below
* --- instead of passing
let n_free = -1
let moved = 1
let n_grid = -2
let n_file = -3

source interp-tinystep.cir
run
let const.n_free = length(tran1.time)

* --- the circuit does what this file is written for: the print step does
* --- not move a time of 1 ns, and the transient has rows to compare
let const.moved = (1e-9 + 1e-26) - 1e-9
if const.moved ne 0 or const.n_free < 5
  echo "ERROR: the print step moves a time of 1e-9 s by $&const.moved s and the transient without the option has $&const.n_free points, expected 0 s and 5 points or more"
  let const.fail_count = const.fail_count + 1
end
let const.free_time = tran1.time
let const.free_out = tran1.v(out)

option interp
run
setplot tran2
let const.n_grid = length(tran2.time)
if const.n_grid ne const.n_free
  echo "ERROR: with the option the plot of the transient has $&const.n_grid points, expected the $&const.n_free computed timepoints of the transient without it"
  let const.fail_count = const.fail_count + 1
else
  let toff = 1
  let voff = 1
  let toff = vecmax(abs(tran2.time - const.free_time))
  let voff = vecmax(abs(tran2.v(out) - const.free_out))
  if toff > 0 or voff > 1e-15
    echo "ERROR: the plot with the option differs from the one without it by $&toff s in a time and by $&voff V in v(out), allowed 0 s and 1e-15 V"
    let const.fail_count = const.fail_count + 1
  end
end

* --- the rawfile that is filled while the analysis runs
set filetype = ascii
run itiny_grid.raw
set plotbefore = $curplot
load itiny_grid.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same eq 0
  echo "ERROR: the rawfile of the transient with the option was not loaded"
  let const.fail_count = const.fail_count + 1
else
  let const.n_file = length(time)
  if const.n_file ne const.n_free or length(v(out)) ne const.n_free
    echo "ERROR: the rawfile has $&const.n_file points, expected the $&const.n_free computed timepoints"
    let const.fail_count = const.fail_count + 1
  else
    let toff = 1
    let voff = 1
    let toff = vecmax(abs(time - const.free_time))
    let voff = vecmax(abs(v(out) - const.free_out))
    if toff > 1e-22 or voff > 1e-14
      echo "ERROR: the rawfile differs from the transient without the option by $&toff s in a time and by $&voff V in v(out), allowed 1e-22 s and 1e-14 V"
      let const.fail_count = const.fail_count + 1
    end
  end
end

unset interp
shell rm -f itiny_grid.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of a transient with the option interp and a print step that cannot move the grid failed"
  quit 1
else
  echo "INFO: with the option interp and a print step below the resolution of the time every computed timepoint has its row"
  quit 0
end
