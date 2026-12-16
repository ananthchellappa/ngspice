* tests/osdi: a pair of nodes that a parameter switches is not followed by a schedule of the temperature, and the run ends with one error
*
* Ahead of a transient with a schedule of the temperature
* (doc/claude/specs/tran-temperature.md) the modules are asked what they
* join at each temperature of the schedule, with the parameters that
* their instances have then (sched-switch-step.cmd). A pair that a
* parameter switches is not found so: where the parameter is an
* expression of temper, the expression is evaluated at each update of
* the run and not when the modules are asked, and what 'alter' gives an
* instance in a run that is stopped nothing has said at all. The circuit
* is then another one than the module, as in a sweep of the temperature
* with such an expression, and the run ends there: with the error of
* collapse-temp.cmd, once, with its plot as it was, and not in the step
* control behind loads that are refused. That error does not say that a
* schedule on the line of the analysis is followed. It says so where
* 'option temp' in a stopped run is the cause (sched-switch-hand.cmd);
* here a schedule is not the answer.
*
* sched-switch-param.cir: nj and nk are col_res of coltemp.va, with 3 V
* at a and 1 kOhm behind each. With r = 0 the inner net n is at a, 1.5 V
* at d and at e; with 1 kOhm n is a node of its own and d is at 1 V. The
* r of nj is an expression of temper, 0 up to 76 degrees and 1 kOhm
* above, and the r of nk is 0. r1 is 1 kOhm at 27 degrees and 1 % more
* with each degree, under 1 mA: the current that it reports is the
* voltage at x in the last solution over the resistance that the device
* has now, so it shows the temperature that the devices were told last.
* coltemp_up.osdi is the library of OpenVAF-Reloaded v24.0.2mob, see
* README.
*
* With KLU and with Sparse:
* A. Two operating points, at 27 degrees and at the hot end: 1.5 V and
*    1 V at d. Each analysis command sets the circuit up at its
*    temperature, with the r of that temperature.
* B. A sweep of the temperature from 27 degrees to the hot end. It ends
*    at its second point with the error, and its plot has the one point
*    of 27 degrees, 1.5 V at d.
* C. A transient with a schedule that steps to the hot end at 0.5 ms. It
*    ends at 0.5 ms with the error: the plot has its rows up to and at
*    0.5 ms, all with 27 degrees and 1.5 V at d. Behind it the devices
*    are at the 27 degrees of the circuit again: r1 reports 1 mA.
* H. A transient with a schedule that steps to 50 degrees at 0.2 ms,
*    which switches nothing, stopped behind 0.25 ms. 'alter' gives nk
*    1 kOhm, and the resume is refused: the plot ends where the run was
*    stopped, with 50 degrees, 1.5 V at e and 1.23 V at x. The transient
*    has ended, so the devices are at the 27 degrees of the circuit
*    again: r1 reports 1.23 mA, that voltage over 1 kOhm, and not the
*    1 mA of its resistance at 50 degrees.
*
* The hot end is 117 degrees in B and 127 in C with KLU, and 137 and 147
* with Sparse; H has 50 degrees with KLU and 60 with Sparse, 1.33 V at x.
* So each error is a line of its own: sched-switch-param.once holds that
* each is there once, sched-switch-param.absent that no line of an error
* names a schedule and that no transient ends in the step control, and
* sched-switch-param.expect what ngspice says of the analyses that
* ended.
*
* The test fails on a ngspice whose error names the schedule in a sweep,
* in a transient that has a schedule, or where a parameter is the cause;
* on one that does not ask, behind an update of a schedule, whether the
* circuit is still what its modules are, and leaves the end to the step
* control; and on one that leaves the devices at the temperature of the
* run when a resume is refused.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi coltemp_up.osdi
let c = 1
let ran = 0
let tlast = -1
let tval = -1000
* the hot end of the sweep, its step from 27 degrees, the hot end of the
* schedule, and the temperature of the schedule that switches nothing
set hotb = 117
set stepb = 90
set hotc = 127
set warm = 50

foreach solver klu sparse

* --- A. the two operating points
  destroy all
  source sched-switch-param.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the operating point at 27 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(d) - 1.5) + abs(v(e) - 1.5) + abs(v(x) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: at 27 degrees: expected v(d) = v(e) = 1.5 and v(x) = 1 (off by $&const.c together)"
    quit 1
  end
  option temp=$hotc
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the operating point at $hotc degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(d) - 1) + abs(v(e) - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: at $hotc degrees: expected v(d) = 1, with the 1 kOhm that the expression of temper gives nj, and v(e) = 1.5 (off by $&const.c together)"
    quit 1
  end
  option temp=27

* --- B. a sweep of the temperature across the switch of the expression
  set before = "$curplot"
  dc temp 27 $hotb $stepb
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the sweep left no plot"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(v(d))
  let const.c = 1
  let const.c = abs(v(d)[0] - 1.5)
  if not (abs(const.ran - 1) < 0.5 and const.c < 1e-9)
    print all
    echo "ERROR: B, $solver: the sweep has $&const.ran points, expected the one of 27 degrees with v(d) = 1.5 (off by $&const.c): at $hotb degrees the circuit is not what the module is"
    quit 1
  end

* --- C. a schedule across the switch of the expression
  set before = "$curplot"
  tran 10u 1m param=temp param_vec=[0.5m $hotc]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: the transient with a step to $hotc degrees left no plot"
    quit 1
  end
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  if not (abs(const.tlast - 0.5m) < 1e-15)
    print all
    echo "ERROR: C, $solver: the plot ends at $&const.tlast s and not at 0.5 ms, where the schedule gives nj a resistance that the circuit was not set up for"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27)) + vecmax(abs(v(d) - 1.5)) + vecmax(abs(v(e) - 1.5)) + vecmax(abs(v(x) - 1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, $solver: expected 27 degrees, v(d) = v(e) = 1.5 and v(x) = 1 in every row up to and at 0.5 ms (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(@r1[i] - 1m)
  if not (const.c < 1e-9)
    echo "ERROR: C, $solver: behind the transient that ended in the error r1 reports a current that is off by $&const.c A from 1 mA, the 1 V of the last row over 1 kOhm: the devices are not at the 27 degrees of the circuit"
    quit 1
  end

* --- H. a parameter by hand in a run with a schedule that is stopped
  stop when time > 0.25m
  set before = "$curplot"
  tran 10u 1m param=temp param_vec=[0.2m $warm]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the transient with a step to $warm degrees left no plot"
    quit 1
  end
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.c = 1
  let const.c = abs(v(e)[length(v(e)) - 1] - 1.5) + abs(v(x)[length(v(x)) - 1] - (1 + 0.01 * ($warm - 27)))
  if not (const.tlast > 0.25m and const.tlast < 0.27m and abs(const.tval - $warm) < 1e-9 and const.c < 1e-9)
    print all
    echo "ERROR: H, $solver: the run stopped at $&const.tlast s with t at $&const.tval, expected a row just behind 0.25 ms with $warm degrees, v(e) = 1.5 and x at the voltage of r1 at $warm degrees (off by $&const.c together)"
    quit 1
  end
  alter nk r = 1k
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - const.tlast) + abs(v(e)[length(v(e)) - 1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: H, $solver: the plot does not end where the transient was stopped, at $&const.tlast s with v(e) = 1.5 (off by $&const.c together): it has gone on in a circuit that is not what the module is, or has lost its rows"
    quit 1
  end
  let const.c = 1
  let const.c = abs(@r1[i] - (1 + 0.01 * ($warm - 27)) * 1m)
  if not (const.c < 1e-9)
    echo "ERROR: H, $solver: behind the resume that was refused r1 reports a current that is off by $&const.c A from the voltage of the last row over 1 kOhm: the transient has ended and the devices are not at the 27 degrees of the circuit"
    quit 1
  end
  remcirc

* the temperatures of the second round
  set hotb = 137
  set stepb = 110
  set hotc = 147
  set warm = 60
end

echo "INFO: a pair of nodes that a parameter switches ends a sweep of the temperature and a transient with a schedule with one error, which names no schedule, and the devices are at the temperature of the circuit behind it"
quit 0
