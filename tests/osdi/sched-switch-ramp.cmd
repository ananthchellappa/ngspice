* tests/osdi: a schedule of the temperature ramps across the point at which a module switches a tie
*
* With param_step the temperature of a transient follows the straight
* line between the pairs of its schedule as a stair,
*   tran 10u 2m param=temp param_vec=[0.4m 27 0.9m 127 1.4m 27] param_step=0.1m
* (doc/claude/specs/tran-temperature.md): it is updated at the time of
* each pair and every 0.1 ms behind it, to the value of the line there.
* The values of that stair are 27, 47, 67, 87, 107 and 127 degrees on the
* way up, with 87 from the update at 0.7 ms on, and 107, 87, 67, 47 and
* 27 on the way down, with 67 from the update at 1.2 ms on. tie_hot of
* tieres.va and col_temp of coltemp.va join two of their nodes up to
* 350 K, which is 76.85 degrees: the update at 0.7 ms takes the two ties
* away and the one at 1.2 ms brings them back. No pair of the schedule
* stands at either time: the ties are switched at updates that the step
* puts between the pairs.
*
* sched-switch.cir, see sched-switch-step.cmd: up to 350 K b is at 3 V,
* d at 1.5 V and vc has -2 mA, above it b is at 1.2 V, d at 1 V and vc
* has -2.4 mA. t reads the temperature. The row at the time of an update
* still has the values of the temperature before it.
*
* With KLU and with Sparse:
* A. That run. It ends at 2 ms, rows stand at 0.7 and at 1.2 ms, t goes
*    up to 127 degrees and ends at 27, it is above 76.85 degrees in the
*    rows behind 0.7 ms up to and at 1.2 ms and in no other row, and
*    every row has the values of the temperature that t reads in it.
* E. A ramp that the final time cuts short,
*      tran 10u 1m param=temp param_vec=[0.4m 27 1.4m 127] param_step=0.1m
*    which rises by 10 degrees every 0.1 ms: 67 degrees from 0.8 ms on
*    and 77 from 0.9 ms on. Its pairs are at 27 and at 127 degrees, and
*    the one at 127 lies behind the final time: no pair that the run
*    comes to is above 350 K, and the update at 0.9 ms, between the two,
*    is the one that takes the ties away. The run ends at 1 ms, a row
*    stands at 0.9 ms, t is 77 degrees in the rows behind it and below
*    76.85 in the others, and every row has the values of the
*    temperature that t reads in it. The update at 1 ms, to 87 degrees,
*    is made at the last timepoint, and no row has it.
*
* Nothing is printed about a module and no analysis ends early, see
* sched-switch-ramp.absent.
*
* The test fails on a ngspice that leaves the circuit as it was set up
* when an update of the stair changes what a module joins: the run has
* no row behind 0.7 ms. It also fails on one that follows a ramp in one
* direction only, and on one that asks the modules ahead at the
* temperatures of the pairs alone: in A the pairs lie on both sides of
* 350 K, and in E they do not, so that run ends at 0.9 ms with the error
* of the module.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
let c = 1
let tiny = 1e-12

foreach solver klu sparse

* --- A. up and down, with the pairs on both sides of 350 K
  destroy all
  source sched-switch.cir
  option $solver
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0.4m 27 0.9m 127 1.4m 27] param_step=0.1m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the transient with the ramp left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 2m) < 1e-12)
    print all
    echo "ERROR: A, $solver: the transient with the ramp ended at $&const.c s, not at 2 ms: the module is not followed across the update at which the line passes 350 K"
    quit 1
  end
  let const.c = 1
  let const.c = vecmin(abs(time - 0.7m)) + vecmin(abs(time - 1.2m))
  if not (const.c < 1e-15)
    print all
    echo "ERROR: A, $solver: no rows stand at 0.7 ms and at 1.2 ms, the updates that switch the ties (off by $&const.c s together)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(vecmax(v(t)) - 127) + abs(v(t)[length(v(t)) - 1] - 27) + abs(v(t)[0] - 27)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: expected t to start at 27 degrees, to go up to 127 and to end at 27 (off by $&const.c together)"
    quit 1
  end
  let cold = v(t) lt 76.85
  let hot = v(t) gt 76.85
  let want = (time gt (0.7m + const.tiny)) and (time lt (1.2m + const.tiny))
  let const.c = 1
  let const.c = vecmax(abs(hot - want)) + vecmax(abs(cold + hot - 1))
  if not (const.c < 0.5)
    print all
    echo "ERROR: A, $solver: expected t above 76.85 degrees in the rows behind 0.7 ms up to and at 1.2 ms, and below it in the others"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(b) - 3) * cold) + vecmax(abs(v(d) - 1.5) * cold) + vecmax(abs(i(vc) + 2m) * cold)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: in the rows below 76.85 degrees: expected v(b) = 3, v(d) = 1.5 and i(vc) = -2 mA (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(b) - 1.2) * hot) + vecmax(abs(v(d) - 1) * hot) + vecmax(abs(i(vc) + 2.4m) * hot)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: in the rows above 76.85 degrees: expected v(b) = 1.2, v(d) = 1 and i(vc) = -2.4 mA (off by $&const.c together)"
    quit 1
  end

* --- E. a ramp that the final time cuts short, with no pair above 350 K before it
  set before = "$curplot"
  tran 10u 1m param=temp param_vec=[0.4m 27 1.4m 127] param_step=0.1m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, $solver: the transient with the ramp that the final time cuts short left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 1m) < 1e-12)
    print all
    echo "ERROR: E, $solver: the transient with the ramp that the final time cuts short ended at $&const.c s, not at 1 ms: the module is not followed across the update at 0.9 ms, which lies between two pairs"
    quit 1
  end
  let const.c = 1
  let const.c = vecmin(abs(time - 0.9m))
  if not (const.c < 1e-15)
    print all
    echo "ERROR: E, $solver: no row stands at 0.9 ms, the update that switches the ties (the next one is $&const.c s from it)"
    quit 1
  end
  let cold = v(t) lt 76.85
  let hot = v(t) gt 76.85
  let want = time gt (0.9m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(hot - want)) + vecmax(abs(cold + hot - 1)) + abs(vecmax(hot) - 1)
  if not (const.c < 0.5)
    print all
    echo "ERROR: E, $solver: expected t above 76.85 degrees in the rows behind 0.9 ms, and below it in the others"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(t)[0] - 27) + abs(vecmax(v(t)) - 77) + abs(v(t)[length(v(t)) - 1] - 77)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, $solver: expected t to start at 27 degrees and to end at 77, its highest value: the update at 1 ms, the final time, has no row (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(b) - 3) * cold) + vecmax(abs(v(d) - 1.5) * cold) + vecmax(abs(i(vc) + 2m) * cold)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, $solver: in the rows below 76.85 degrees: expected v(b) = 3, v(d) = 1.5 and i(vc) = -2 mA (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(b) - 1.2) * hot) + vecmax(abs(v(d) - 1) * hot) + vecmax(abs(i(vc) + 2.4m) * hot)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, $solver: in the rows above 76.85 degrees: expected v(b) = 1.2, v(d) = 1 and i(vc) = -2.4 mA (off by $&const.c together)"
    quit 1
  end
  remcirc

end

echo "INFO: a schedule of the temperature that ramps across the point at which a module switches a tie is followed, up and down, with KLU and with Sparse"
quit 0
