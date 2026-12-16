* tests/osdi: a schedule of the temperature that switches no tie leaves the circuit as it is
*
* Where a schedule of the temperature on a transient analysis
* (doc/claude/specs/tran-temperature.md) changes what a module joins,
* the circuit is set up with a branch for the pair of nodes, which is an
* unknown more, and a net inside the module that the setup would make
* one node with a terminal stays a node of its own
* (sched-switch-step.cmd). A schedule that stays on one side of the
* temperature at which the modules switch has nothing to follow: the
* circuit has the unknowns of a run without a schedule, and no branch is
* added.
*
* sched-switch.cir, see sched-switch-step.cmd: tie_hot of tieres.va and
* col_temp of coltemp.va, which switch at 350 K, 76.85 degrees. The
* number of unknowns is read from 'rusage equations', as
* idtref-conv-floor.cmd reads its counters: the report is written to a
* file and read back. It is the number of the setup that the transient
* before it ran in. The vectors of a plot are the other way to see a
* branch: nc#n is the net inside col_temp, which is a vector where it is
* a node of its own, and nh#tie:a:b#branch is the current of a wire of
* tie_hot, as in sweep-switch.cmd.
*
* With KLU and with Sparse:
* P. A transient at 27 degrees without a schedule: the number of
*    unknowns of the circuit as it is, with the wire of tie_hot a branch
*    of the setup and n no node of its own.
* C. Set up at 27 degrees, with schedules that stay below 350 K: steps
*    to 40 and to 60 degrees, and a ramp from 30 to 70 degrees in steps
*    of 0.1 ms. Each ends at 2 ms with the temperature of its last pair
*    and with b at 3 V and d at 1.5 V in every row; the circuit has the
*    unknowns of P, and n is no vector of the plot. And one whose step
*    across 350 K the run does not come to: 40 degrees at 0.5 ms, and
*    127 degrees 0.5 fs behind the final time. The same holds for it,
*    with 40 degrees at 2 ms. That time is as near to the final one as
*    two times that the simulator takes for one timepoint, so a run that
*    made the update at its last timepoint would make it in a circuit
*    that has no branch for it.
* Q. A transient at 127 degrees without a schedule ('option temp'):
*    the number of its unknowns, with n a node of its own and no wire.
* H. Set up at 127 degrees, with a schedule that stays above 350 K, steps
*    to 100 and to 110 degrees: b at 1.2 V and d at 1 V in every row,
*    the unknowns of Q, and the current of a wire is no vector of the
*    plot.
* S. That the two ways see a branch: set up at 27 degrees with a step to
*    127 at 1 ms, the circuit has more unknowns than in P, and n is a
*    vector of the plot.
*
* The test fails on a ngspice that sets every circuit with a schedule up
* with a branch for each pair that a module could switch, or does so for
* a schedule that comes near the temperature of the switch, or for a
* part of the schedule behind the final time. It also fails on one that
* makes an update just behind the final time at its last timepoint,
* which nothing has asked the modules about: the error of the module
* ends that run, see sched-switch-none.absent. Part S fails
* on one that does not follow a schedule across the switch at all, which
* is what this test cannot tell from one that adds nothing: P, C, Q and
* H pass on it.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
let c = 1
let ran = 0
* the numbers of unknowns, with values that fail
let nplain = -1
let nhot = -2
let nrun = -3
* the temperature that a schedule ends at
let last = -1000
set line = ""
set found = -1
set num = "none"

foreach solver klu sparse

* --- P. at 27 degrees, without a schedule
  destroy all
  source sched-switch.cir
  option $solver
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: P, $solver: the transient at 27 degrees left no plot"
    quit 1
  end
  set line = ""
  set found = -1
  set num = "none"
  rusage equations > sched-switch-none.tmp
  fopen fh sched-switch-none.tmp r
  fread line $fh len
  fclose $fh
  strstr found "$line" "Circuit Equations = "
  if $found <> 0
    echo "ERROR: P, $solver: 'rusage equations' did not report the unknowns of the circuit, its line is [$line]"
    quit 1
  end
  strslice num "$line" 20 12
  let const.nplain = -1
  let const.nplain = $num
  if not (const.nplain > 0.5)
    echo "ERROR: P, $solver: 'rusage equations' reports $&const.nplain unknowns for the circuit at 27 degrees"
    quit 1
  end

* --- C. set up at 27 degrees, schedules that stay below 350 K
  foreach sched steps ramp late
    set before = "$curplot"
    let const.last = -1000
    set same = 1
    strcmp same "$sched" "steps"
    if $same eq 0
      let const.last = 60
      tran 10u 2m param=temp param_vec=[0.5m 40 1m 60]
    end
    set same = 1
    strcmp same "$sched" "ramp"
    if $same eq 0
      let const.last = 70
      tran 10u 2m param=temp param_vec=[0.5m 30 1.5m 70] param_step=0.1m
    end
    set same = 1
    strcmp same "$sched" "late"
    if $same eq 0
      let const.last = 40
      tran 10u 2m param=temp param_vec=[0.5m 40 2.0000000000005m 127]
    end
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: C, $solver: the transient with the $sched below 350 K left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(time[length(time) - 1] - 2m) + vecmax(abs(v(b) - 3)) + vecmax(abs(v(d) - 1.5))
    if not (const.c < 1e-9)
      print all
      echo "ERROR: C, $solver, $sched: expected a run to 2 ms with v(b) = 3 and v(d) = 1.5 in every row (off by $&const.c together)"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(t)[length(v(t)) - 1] - const.last)
    if not (const.c < 1e-9)
      print all
      echo "ERROR: C, $solver, $sched: expected the $&const.last degrees of the last pair at 2 ms (off by $&const.c)"
      quit 1
    end
    set line = ""
    set found = -1
    set num = "none"
    rusage equations > sched-switch-none.tmp
    fopen fh sched-switch-none.tmp r
    fread line $fh len
    fclose $fh
    strstr found "$line" "Circuit Equations = "
    if $found <> 0
      echo "ERROR: C, $solver, $sched: 'rusage equations' did not report the unknowns of the circuit, its line is [$line]"
      quit 1
    end
    strslice num "$line" 20 12
    let const.nrun = -3
    let const.nrun = $num
    if not (abs(const.nrun - const.nplain) < 0.5)
      echo "ERROR: C, $solver, $sched: the circuit has $&const.nrun unknowns and has $&const.nplain without a schedule: a schedule that switches nothing has changed it"
      quit 1
    end
    let const.ran = 0
    let const.ran = length(nc#n)
    if not (const.ran < 0.5)
      print all
      echo "ERROR: C, $solver, $sched: the net n of col_temp is a node of its own, in a run that does not take it from its terminal"
      quit 1
    end
  end

* --- Q. at 127 degrees, without a schedule
  option temp=127
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: Q, $solver: the transient at 127 degrees left no plot"
    quit 1
  end
  set line = ""
  set found = -1
  set num = "none"
  rusage equations > sched-switch-none.tmp
  fopen fh sched-switch-none.tmp r
  fread line $fh len
  fclose $fh
  strstr found "$line" "Circuit Equations = "
  if $found <> 0
    echo "ERROR: Q, $solver: 'rusage equations' did not report the unknowns of the circuit, its line is [$line]"
    quit 1
  end
  strslice num "$line" 20 12
  let const.nhot = -2
  let const.nhot = $num
  if not (const.nhot > 0.5)
    echo "ERROR: Q, $solver: 'rusage equations' reports $&const.nhot unknowns for the circuit at 127 degrees"
    quit 1
  end

* --- H. set up at 127 degrees, a schedule that stays above 350 K
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0.5m 100 1m 110]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the transient with steps to 100 and 110 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m) + vecmax(abs(v(b) - 1.2)) + vecmax(abs(v(d) - 1)) + abs(v(t)[length(v(t)) - 1] - 110)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: H, $solver: expected a run to 2 ms that ends at 110 degrees, with v(b) = 1.2 and v(d) = 1 in every row (off by $&const.c together)"
    quit 1
  end
  set line = ""
  set found = -1
  set num = "none"
  rusage equations > sched-switch-none.tmp
  fopen fh sched-switch-none.tmp r
  fread line $fh len
  fclose $fh
  strstr found "$line" "Circuit Equations = "
  if $found <> 0
    echo "ERROR: H, $solver: 'rusage equations' did not report the unknowns of the circuit, its line is [$line]"
    quit 1
  end
  strslice num "$line" 20 12
  let const.nrun = -3
  let const.nrun = $num
  if not (abs(const.nrun - const.nhot) < 0.5)
    echo "ERROR: H, $solver: the circuit has $&const.nrun unknowns and has $&const.nhot without a schedule: a schedule that switches nothing has changed it"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(nh#tie:a:b#branch)
  if not (const.ran < 0.5)
    print all
    echo "ERROR: H, $solver: tie_hot has a branch for its wire, in a run that never has the wire"
    quit 1
  end

* --- S. a schedule that does switch is seen by both
  option temp=27
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[1m 127]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: S, $solver: the transient with a step to 127 degrees left no plot"
    quit 1
  end
  set line = ""
  set found = -1
  set num = "none"
  rusage equations > sched-switch-none.tmp
  fopen fh sched-switch-none.tmp r
  fread line $fh len
  fclose $fh
  strstr found "$line" "Circuit Equations = "
  if $found <> 0
    echo "ERROR: S, $solver: 'rusage equations' did not report the unknowns of the circuit, its line is [$line]"
    quit 1
  end
  strslice num "$line" 20 12
  let const.nrun = -3
  let const.nrun = $num
  if not (const.nrun > const.nplain + 0.5)
    echo "ERROR: S, $solver: with a step to 127 degrees the circuit has $&const.nrun unknowns and has $&const.nplain without a schedule: no branch was made for a pair that the schedule switches"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(nc#n)
  if not (const.ran > 0.5)
    print all
    echo "ERROR: S, $solver: with a step to 127 degrees the net n of col_temp is no node of its own"
    quit 1
  end
  remcirc

end

echo "INFO: a schedule of the temperature that switches no tie leaves the unknowns of the circuit as they are, below and above the switch, with KLU and with Sparse"
quit 0
