* "option interp", steps longer than the print step, and a value of a device
*
* interp-longstep.cmd holds the node voltages of a transient whose computed
* steps pass several points of the grid. A saved value of a device, here
* the current of the resistor and of the capacitor (save @r1[i] @c1[i]),
* goes through another branch of the two writers of src/frontend/outitf.c,
* of the plot and of a rawfile that is filled while the analysis runs.
* That branch keeps the value of the computed timepoint before, too, and
* has to keep it for every row of a step and not for its first row only.
*
* The circuit is interp-longstep.cir, .tran 1n 100n 0 5n. What is held:
*   the current of the resistor is (v(in) - v(out)) / 1 kOhm at every
*   computed timepoint, and a linear interpolation keeps that, so it has
*   to hold in every row of the grid;
*   the current of the capacitor in a row of the grid is the value that
*   'interpolate' finds in the run without the option.
* A writer that forgets the older value behind the first row of a step
* writes the value of the newer timepoint into the other rows of the step.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fail_count = 0

* --- a file that an earlier run has left is not the file of this one
shell rm -f ild_grid.raw ild_bin.raw

* --- seeded, so that a run that leaves no plot or no file fails below
* --- instead of passing
let n_free = -1
let step_max = -1
let r_free = 1
let n_grid = -1
let n_file = -1

source interp-longstep.cir
save v(in) v(out) @r1[i] @c1[i]
run
let const.n_free = length(tran1.time)
let const.step_max = vecmax(tran1.time[1, const.n_free - 1] - tran1.time[0, const.n_free - 2])
let const.r_free = vecmax(abs(@r1[i] - (v(in) - v(out)) / 1e3))

* --- the circuit does what this file is written for: computed steps that
* --- pass more than one point of the grid, and a current of the resistor
* --- that is the voltage across it over 1 kOhm
if const.n_free < 2 or const.n_free > 50 or const.step_max < 2e-9 or const.r_free > 1e-15
  echo "ERROR: the transient without the option has $&const.n_free points, its longest step is $&const.step_max s and the current of r1 differs from (v(in) - v(out)) / 1k by $&const.r_free A, expected 50 points at most, a step of more than two print steps of 1e-9 s and 1e-15 A at most"
  let const.fail_count = const.fail_count + 1
end

option interp
run
setplot tran2
let const.n_grid = length(tran2.time)
if const.n_grid ne 101 or length(@r1[i]) ne 101 or length(@c1[i]) ne 101
  echo "ERROR: with the option the plot of the transient has $&const.n_grid points, expected the 101 of the grid for the time and for each current"
  let const.fail_count = const.fail_count + 1
else
  let roff = 1
  let coff = 1
  let roff = vecmax(abs(@r1[i] - (v(in) - v(out)) / 1e3))
  let coff = vecmax(abs(@c1[i] - interpolate(tran1.@c1[i])))
  if roff > 1e-15 or coff > 1e-15
    echo "ERROR: in the plot with the option the current of r1 differs from (v(in) - v(out)) / 1k by $&roff A and the current of c1 from the computed timepoints, interpolated linearly, by $&coff A, allowed 1e-15 A each"
    let const.fail_count = const.fail_count + 1
  end
end
let const.grid_r = tran2.@r1[i]
let const.grid_c = tran2.@c1[i]

set filetype = ascii
run ild_grid.raw
set filetype = binary
run ild_bin.raw

* --- what the two rawfiles hold. A file that is not loaded leaves the
* --- current plot the one it was. A rawfile names the current of a
* --- device i(@r1[i]).
foreach f ild_grid.raw ild_bin.raw
  let const.n_file = -1
  set plotbefore = $curplot
  load $f
  set same = 0
  strcmp same "$curplot" "$plotbefore"
  if $same eq 0
    echo "ERROR: the rawfile $f of the transient with the option was not loaded"
    let const.fail_count = const.fail_count + 1
  else
    let const.n_file = length(time)
    if const.n_file ne 101 or length(i(@r1[i])) ne 101 or length(i(@c1[i])) ne 101 or const.n_grid ne 101
      echo "ERROR: the rawfile $f has $&const.n_file points and the plot $&const.n_grid, expected 101"
      let const.fail_count = const.fail_count + 1
    else
      let roff = 1
      let coff = 1
      let rrel = 1
      let roff = vecmax(abs(i(@r1[i]) - const.grid_r))
      let coff = vecmax(abs(i(@c1[i]) - const.grid_c))
      let rrel = vecmax(abs(i(@r1[i]) - (v(in) - v(out)) / 1e3))
      if roff > 1e-17 or coff > 1e-17 or rrel > 1e-15
        echo "ERROR: the rawfile $f differs from the plot by $&roff A in the current of r1 and by $&coff A in the current of c1, allowed 1e-17 A each, and its current of r1 from (v(in) - v(out)) / 1k by $&rrel A, allowed 1e-15 A"
        let const.fail_count = const.fail_count + 1
      end
    end
  end
end

unset interp
shell rm -f ild_grid.raw ild_bin.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the device values of a transient with the option interp and steps longer than the print step failed"
  quit 1
else
  echo "INFO: with the option interp a saved value of a device has every row of a computed step that is longer than the print step, interpolated like a node voltage"
  quit 0
end
