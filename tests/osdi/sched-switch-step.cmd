* tests/osdi: a schedule of the temperature steps across the point at which a module switches a tie
*
* A transient analysis can be given a schedule of the temperature,
*   tran 10u 2m param=temp param_vec=[1m 127]
* (doc/claude/specs/tran-temperature.md). A module can join two of its
* nodes under a condition on $temperature: tie_hot of tieres.va has a
* wire between its terminals a and b up to 350 K, and col_temp of
* coltemp.va has its inner net n at its terminal a up to 350 K. The
* schedule is known before the run, as the temperatures of a sweep are
* (sweep-switch.cmd), so the run is one in which the module is followed:
* no error, the values of the old temperature up to and at the time of
* the change, and behind it the values of a transient that runs at the
* new temperature throughout.
*
* tieres_cur.osdi is the library of this fork's compiler and
* coltemp_up.osdi that of OpenVAF-Reloaded v24.0.2mob, see README.
* sched-switch.cir has both modules at 3 V, each with 1 kOhm behind it,
* and a source that reads the temperature:
*                     up to 350 K    above
*   v(b), tie_hot     3 V            1.2 V
*   i(vc), tie_hot    -2 mA          -2.4 mA
*   v(d), col_temp    1.5 V          1 V
*
* With KLU and with Sparse:
* R. The two runs without a schedule that the others are held against:
*    at 27 degrees and, with 'option temp', at 127. They have the values
*    of the table.
* A. Set up at 27 degrees, and the schedule steps to 127 at 1 ms. The run
*    ends at 2 ms and a row stands at 1 ms. Up to and at that row t has
*    27 and b, d and the current of vc have what the run at 27 degrees
*    has; behind it t has 127 and they have what the run at 127 degrees
*    has. The wire of tie_hot is a branch with a current, 2 mA up to the
*    change and none behind it, and the net n of col_temp is a node of
*    its own, at 3 V and then at 2 V, as in a sweep.
* B. Set up at 127 degrees, and the schedule steps to 27 at 1 ms: the
*    values of 127 degrees, then those of 27.
* Y. Set up at 27 degrees, with a schedule of one pair, 127 degrees at
*    time 0. That is the temperature of the operating point too: every
*    row has the values of 127 degrees.
* Z. The same with a second pair, 27 degrees at 1 ms: the values of 127
*    degrees up to and at 1 ms, from the operating point on, and those
*    of 27 behind it.
*
* Nothing is printed about a module and no analysis ends early, see
* sched-switch-step.absent.
*
* The test fails on a ngspice that leaves the circuit as it was set up
* when a schedule changes what a module joins: the module says so in an
* error at the change, the step control gives up there, and the run has
* no row behind the change. It also fails on one that follows the module
* in one direction only, on one that takes the temperature of the setup
* for that of the operating point where the first pair stands at time 0,
* and on one whose branch is a wire where the module has none.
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
let tiny = 1e-12
* what the two runs without a schedule have at their end, with values
* that fail
let vbc = -1
let vdc = -2
let icc = -3
let vbh = -4
let vdh = -5
let ich = -6

foreach solver klu sparse

* --- R. the runs at one temperature
  destroy all
  source sched-switch.cir
  option $solver
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: R, $solver: the transient at 27 degrees left no plot"
    quit 1
  end
  let const.vbc = -1
  let const.vbc = v(b)[length(v(b)) - 1]
  let const.vdc = -2
  let const.vdc = v(d)[length(v(d)) - 1]
  let const.icc = -3
  let const.icc = i(vc)[length(i(vc)) - 1]
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m) + abs(const.vbc - 3) + abs(const.vdc - 1.5) + abs(const.icc + 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: R, $solver: the transient at 27 degrees: expected v(b) = 3, v(d) = 1.5 and i(vc) = -2 mA at 2 ms (off by $&const.c together)"
    quit 1
  end
  option temp=127
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: R, $solver: the transient at 127 degrees left no plot"
    quit 1
  end
  let const.vbh = -4
  let const.vbh = v(b)[length(v(b)) - 1]
  let const.vdh = -5
  let const.vdh = v(d)[length(v(d)) - 1]
  let const.ich = -6
  let const.ich = i(vc)[length(i(vc)) - 1]
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m) + abs(const.vbh - 1.2) + abs(const.vdh - 1) + abs(const.ich + 2.4m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: R, $solver: the transient at 127 degrees: expected v(b) = 1.2, v(d) = 1 and i(vc) = -2.4 mA at 2 ms (off by $&const.c together)"
    quit 1
  end

* --- A. set up at 27 degrees, a step to 127 at 1 ms
  option temp=27
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[1m 127]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the transient with a step to 127 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 2m) < 1e-12)
    print all
    echo "ERROR: A, $solver: the transient with a step to 127 degrees at 1 ms ended at $&const.c s, not at 2 ms: the module is not followed across the change"
    quit 1
  end
  let const.c = 1
  let const.c = vecmin(abs(time - 1m))
  if not (const.c < 1e-15)
    print all
    echo "ERROR: A, $solver: no row stands at 1 ms, the time of the change (the next one is $&const.c s from it)"
    quit 1
  end
  let m0 = time lt (1m + const.tiny)
  let m1 = time gt (1m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27) * m0) + vecmax(abs(v(b) - const.vbc) * m0) + vecmax(abs(v(d) - const.vdc) * m0) + vecmax(abs(i(vc) - const.icc) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: up to and at 1 ms: expected 27 degrees and the v(b), v(d) and i(vc) of the transient at 27 degrees (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m1) + vecmax(abs(v(b) - const.vbh) * m1) + vecmax(abs(v(d) - const.vdh) * m1) + vecmax(abs(i(vc) - const.ich) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: behind 1 ms: expected 127 degrees and the v(b), v(d) and i(vc) of the transient at 127 degrees (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(i(nh#tie:a:b) - 2m) * m0) + vecmax(abs(i(nh#tie:a:b)) * m1)
  if not (const.c < 1e-12)
    print all
    echo "ERROR: A, tie_hot, $solver: expected 2 mA in the wire up to 1 ms and none behind it (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nc#n - 3) * m0) + vecmax(abs(nc#n - 2) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, col_temp, $solver: expected n at 3 V up to 1 ms and at 2 V behind it (off by $&const.c)"
    quit 1
  end

* --- B. set up at 127 degrees, a step to 27 at 1 ms
  option temp=127
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[1m 27]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the transient with a step to 27 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 2m) < 1e-12)
    print all
    echo "ERROR: B, $solver: the transient with a step to 27 degrees at 1 ms ended at $&const.c s, not at 2 ms: the module is not followed across the change"
    quit 1
  end
  let const.c = 1
  let const.c = vecmin(abs(time - 1m))
  if not (const.c < 1e-15)
    print all
    echo "ERROR: B, $solver: no row stands at 1 ms, the time of the change (the next one is $&const.c s from it)"
    quit 1
  end
  let m0 = time lt (1m + const.tiny)
  let m1 = time gt (1m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m0) + vecmax(abs(v(b) - const.vbh) * m0) + vecmax(abs(v(d) - const.vdh) * m0) + vecmax(abs(i(vc) - const.ich) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, $solver: up to and at 1 ms: expected 127 degrees and the v(b), v(d) and i(vc) of the transient at 127 degrees (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27) * m1) + vecmax(abs(v(b) - const.vbc) * m1) + vecmax(abs(v(d) - const.vdc) * m1) + vecmax(abs(i(vc) - const.icc) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, $solver: behind 1 ms: expected 27 degrees and the v(b), v(d) and i(vc) of the transient at 27 degrees (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(i(nh#tie:a:b)) * m0) + vecmax(abs(i(nh#tie:a:b) - 2m) * m1)
  if not (const.c < 1e-12)
    print all
    echo "ERROR: B, tie_hot, $solver: expected no current in the wire up to 1 ms and 2 mA behind it (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(nc#n - 2) * m0) + vecmax(abs(nc#n - 3) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, col_temp, $solver: expected n at 2 V up to 1 ms and at 3 V behind it (off by $&const.c)"
    quit 1
  end

* --- Y. set up at 27 degrees, one pair: 127 degrees at time 0
  option temp=27
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0 127]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: Y, $solver: the transient with 127 degrees at time 0 left no plot"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(time)
  if not (const.ran > 0.5)
    echo "ERROR: Y, $solver: the transient with 127 degrees at time 0 has no row: the module is not followed from the setup at 27 degrees to the operating point at 127"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 2m) < 1e-12)
    print all
    echo "ERROR: Y, $solver: the transient with 127 degrees at time 0 ended at $&const.c s, not at 2 ms"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127)) + vecmax(abs(v(b) - const.vbh)) + vecmax(abs(v(d) - const.vdh)) + vecmax(abs(i(vc) - const.ich))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: Y, $solver: expected 127 degrees and the v(b), v(d) and i(vc) of the transient at 127 degrees in every row (off by $&const.c together)"
    quit 1
  end

* --- Z. set up at 27 degrees: 127 degrees at time 0, 27 at 1 ms
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0 127 1m 27]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: Z, $solver: the transient with 127 degrees at time 0 and 27 at 1 ms left no plot"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(time)
  if not (const.ran > 0.5)
    echo "ERROR: Z, $solver: the transient with 127 degrees at time 0 and 27 at 1 ms has no row: the module is not followed from the setup at 27 degrees to the operating point at 127"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 2m) < 1e-12)
    print all
    echo "ERROR: Z, $solver: the transient with 127 degrees at time 0 and 27 at 1 ms ended at $&const.c s, not at 2 ms: the module is not followed across the changes"
    quit 1
  end
  let m0 = time lt (1m + const.tiny)
  let m1 = time gt (1m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m0) + vecmax(abs(v(b) - const.vbh) * m0) + vecmax(abs(v(d) - const.vdh) * m0) + vecmax(abs(i(vc) - const.ich) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: Z, $solver: up to and at 1 ms: expected 127 degrees and the v(b), v(d) and i(vc) of the transient at 127 degrees (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27) * m1) + vecmax(abs(v(b) - const.vbc) * m1) + vecmax(abs(v(d) - const.vdc) * m1) + vecmax(abs(i(vc) - const.icc) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: Z, $solver: behind 1 ms: expected 27 degrees and the v(b), v(d) and i(vc) of the transient at 27 degrees (off by $&const.c together)"
    quit 1
  end
  remcirc

end

echo "INFO: a schedule of the temperature that steps across the point at which a module switches a tie is followed, up, down and from time 0, with KLU and with Sparse"
quit 0
