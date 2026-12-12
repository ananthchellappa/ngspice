* "unset interp" ends the interpolation of the transients that follow
*
* With "option interp" (or "set interp") a transient is written on the grid
* of its print step and not at the timepoints the simulator computed. The
* output routines (src/frontend/outitf.c) ask for the variable when a run
* begins. They kept the answer in a flag that was set and never cleared:
* once one transient had been interpolated every later one was, after
* "unset interp" and also for another circuit that never had the option.
*
* The circuit of interp-unset.cir has 21 points on the grid and about three
* times as many computed timepoints. It is run
*   1  without the option,
*   2  with it ("option interp"),
*   3  after "unset interp", into a plot,
*   4  after "unset interp", into a rawfile ('run <file>', which is what
*      'ngspice -b -r <file>' does), read back with 'load'.
* Then interp-unset-option.cir, the same circuit with ".options interp" on
* a card of the deck, is run (5), and after it interp-unset.cir once more
* (6): the option of one circuit is not the option of the next one.
*
* Runs 3, 4 and 6 have to have the number of points of run 1. On a
* simulator that keeps the flag they have the 21 points of the grid.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
set filetype = ascii
let fail_count = 0

* --- the numbers of points of the six runs, seeded so that a run that
* --- leaves no plot fails below instead of passing
let n1 = -1
let n2 = -1
let n3 = -1
let n4 = -1
let n5 = -1
let n6 = -1

source interp-unset.cir
run
let const.n1 = length(tran1.time)

option interp
run
let const.n2 = length(tran2.time)

unset interp
run
let const.n3 = length(tran3.time)

* a file that is not loaded leaves the current plot the one it was
set plotbefore = $curplot
run iu_after.raw
load iu_after.raw
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same ne 0
  let const.n4 = length(time)
end

* a run that fails leaves the current plot the one it was, too
set plotbefore = $curplot
source interp-unset-option.cir
run
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same ne 0
  let const.n5 = length(time)
end

set plotbefore = $curplot
source interp-unset.cir
run
set same = 0
strcmp same "$curplot" "$plotbefore"
if $same ne 0
  let const.n6 = length(time)
end

* --- the circuit does what this file is written for
if const.n1 < 42
  echo "ERROR: the transient without the option has $&const.n1 points, expected 42 or more, twice the 21 points of the grid: the runs with and without the option cannot be told apart"
  let const.fail_count = const.fail_count + 1
end

* --- with the option the transient is on the grid: when the option is
* --- typed, and when a deck that is loaded after "unset interp" has it
if const.n2 ne 21
  echo "ERROR: with 'option interp' the transient has $&const.n2 points, expected the 21 of the grid"
  let const.fail_count = const.fail_count + 1
end
if const.n5 ne 21
  echo "ERROR: the transient of a deck with '.options interp' has $&const.n5 points, expected the 21 of the grid (-1: no plot)"
  let const.fail_count = const.fail_count + 1
end

* --- without it the transient has the computed timepoints again
if const.n3 ne const.n1
  echo "ERROR: after 'unset interp' the plot of the transient has $&const.n3 points, expected $&const.n1 as without the option; with the option it had $&const.n2"
  let const.fail_count = const.fail_count + 1
end
if const.n4 ne const.n1
  echo "ERROR: after 'unset interp' the rawfile of the transient has $&const.n4 points, expected $&const.n1 as without the option (-1: the file was not loaded)"
  let const.fail_count = const.fail_count + 1
end
if const.n6 ne const.n1
  echo "ERROR: after a circuit with '.options interp' the transient of a circuit without the option has $&const.n6 points, expected $&const.n1 (-1: no plot)"
  let const.fail_count = const.fail_count + 1
end

shell rm -f iu_after.raw

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the option interp from one transient to the next failed"
  quit 1
else
  echo "INFO: a transient is interpolated if the option interp is set when it begins, and only then"
  quit 0
end
