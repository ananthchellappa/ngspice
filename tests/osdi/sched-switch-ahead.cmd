* tests/osdi: asking the modules ahead of a transient with a schedule of the temperature leaves them at the temperature of the circuit
*
* Ahead of a transient analysis with a schedule of the temperature,
*   tran 10u 2m param=temp param_vec=[1m 50]
* (doc/claude/specs/tran-temperature.md), every module that can join two
* of its nodes is asked what it joins at each temperature of the
* schedule, as ahead of a sweep of the temperature (sweep-switch.cmd).
* Asking is a call of the module's setup code at that temperature. Where
* the answer is a pair that the schedule switches, the circuit is set up
* once more and the module is told the temperature of the circuit in
* that setup (sched-switch-step.cmd). Where it is not, nothing follows
* the question but the run, whose first update of the temperature is
* the first pair of the schedule. Up to that pair the circuit has its
* own temperature, so the module has to be told that one again when it
* has been asked.
*
* With KLU and with Sparse:
* T. sweep-switch-table.cir at 27 degrees. sw_ttab of swtable.va has a
*    table whose samples its setup code writes, of the temperature: with
*    0.5 V across it the current is 0.5 * T / 100 K, in A, 1.50075 A at
*    27 degrees and 1.61575 A at 50. sw_itab beside it has 1 A at any
*    temperature. Both have a pair, which they switch at 340 K. The
*    schedule steps to 50 degrees at 1 ms, which switches nothing. The
*    run ends at 2 ms and a row stands at 1 ms. Up to and at that row
*    the current of sw_ttab is that of 27 degrees, from the operating
*    point on, and behind it that of 50. An operating point behind the
*    run has that of 27 degrees.
* J. sched-switch-cards.cir: tie_hot of tieres.va and col_temp of
*    coltemp.va at 127 degrees, and two .tran cards in one run, each
*    with a schedule that steps down to 27 degrees at 0.5 ms. The
*    transient that runs first has the circuit set up for the pairs that
*    its schedule switches. The one that runs second asks, finds nothing
*    new, and runs in that setup. Each of the two plots ends at 1 ms and
*    has a row at 0.5 ms; up to and at it t has 127 degrees, b 1.2 V, d
*    1 V and vc -2.4 mA, from the operating point on, and behind it t
*    has 27 degrees, b 3 V, d 1.5 V and vc -2 mA.
* K. sched-switch-sweep.cir: the same circuit with a .dc card that
*    sweeps the temperature from 127 to 27 degrees and one such .tran
*    card. The sweep runs first and has the circuit set up for the
*    pairs. The transient has the rows of J, and the sweep 1.2 V and
*    3 V at b and 1 V and 1.5 V at d.
*
* Nothing is printed about a module and no analysis ends early, see
* sched-switch-ahead.absent.
*
* The test fails on a ngspice that leaves a module at the temperature it
* was asked about last: part T has the current of 50 degrees from the
* operating point on, and in J and K col_temp, which has been told 27
* degrees in a circuit whose branch is open as at 127, has d at 0 V up
* to 0.5 ms.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
osdi swtable_cur.osdi
let c = 1
let ran = 0
let tiny = 1e-12
set last = ""

foreach solver klu sparse

* --- T. a module whose values are made of the temperature, and a schedule that switches nothing
  destroy all
  source sweep-switch-table.cir
  option $solver
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[1m 50]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: T, $solver: the transient with a step to 50 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 2m) < 1e-12)
    print all
    echo "ERROR: T, $solver: the transient with a step to 50 degrees at 1 ms ended at $&const.c s, not at 2 ms"
    quit 1
  end
  let const.c = 1
  let const.c = vecmin(abs(time - 1m))
  if not (const.c < 1e-15)
    print all
    echo "ERROR: T, $solver: no row stands at 1 ms, the time of the change (the next one is $&const.c s from it)"
    quit 1
  end
  let m0 = time lt (1m + const.tiny)
  let m1 = time gt (1m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(i(vt) - 1.50075) * m0) + vecmax(abs(i(vi) - 1) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: T, $solver: up to and at 1 ms, before the first pair of the schedule: expected 1.50075 A through sw_ttab, the table of the 27 degrees of the circuit, and 1 A through sw_itab (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(i(vt) - 1.61575) * m1) + vecmax(abs(i(vi) - 1) * m1) + abs(vecmax(m1) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: T, $solver: behind 1 ms: expected 1.61575 A through sw_ttab, the table of 50 degrees, and 1 A through sw_itab (off by $&const.c together)"
    quit 1
  end
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: T, $solver: the operating point behind the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt) - 1.50075) + abs(i(vi) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: T, $solver: the operating point behind the transient: expected 1.50075 A through sw_ttab, at the 27 degrees of the circuit, and 1 A through sw_itab (off by $&const.c together)"
    quit 1
  end
  remcirc

* --- J. two transients with one schedule in one run: the plot of the one that ran last, then the other
  destroy all
  source sched-switch-cards.cir
  option $solver
  set before = "$curplot"
  run
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: J, $solver: the run of the two cards left no plot"
    quit 1
  end
  foreach back 0 1
    if $back eq 1
      set last = "$curplot"
      setplot previous
      set same = 0
      strcmp same "$curplot" "$last"
      if $same eq 0
        echo "ERROR: J, $solver: the run of the two cards left one plot, not two"
        quit 1
      end
    end
    let const.c = 1
    let const.c = time[length(time) - 1]
    if not (abs(const.c - 1m) < 1e-12)
      print all
      echo "ERROR: J, $solver, $curplot: the transient ended at $&const.c s, not at 1 ms"
      quit 1
    end
    let const.c = 1
    let const.c = vecmin(abs(time - 0.5m))
    if not (const.c < 1e-15)
      print all
      echo "ERROR: J, $solver, $curplot: no row stands at 0.5 ms, the time of the change (the next one is $&const.c s from it)"
      quit 1
    end
    let m0 = time lt (0.5m + const.tiny)
    let m1 = time gt (0.5m + const.tiny)
    let const.c = 1
    let const.c = vecmax(abs(v(t) - 127) * m0) + vecmax(abs(v(b) - 1.2) * m0) + vecmax(abs(v(d) - 1) * m0) + vecmax(abs(i(vc) + 2.4m) * m0)
    if not (const.c < 1e-9)
      print all
      echo "ERROR: J, $solver, $curplot: up to and at 0.5 ms, before the first pair of the schedule: expected 127 degrees, v(b) = 1.2, v(d) = 1 and i(vc) = -2.4 mA (off by $&const.c together)"
      quit 1
    end
    let const.c = 1
    let const.c = vecmax(abs(v(t) - 27) * m1) + vecmax(abs(v(b) - 3) * m1) + vecmax(abs(v(d) - 1.5) * m1) + vecmax(abs(i(vc) + 2m) * m1) + abs(vecmax(m1) - 1)
    if not (const.c < 1e-9)
      print all
      echo "ERROR: J, $solver, $curplot: behind 0.5 ms: expected 27 degrees, v(b) = 3, v(d) = 1.5 and i(vc) = -2 mA (off by $&const.c together)"
      quit 1
    end
  end
  remcirc

* --- K. a sweep of the temperature and a transient with a schedule in one run: the transient, then the sweep
  destroy all
  source sched-switch-sweep.cir
  option $solver
  set before = "$curplot"
  run
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: K, $solver: the run of the sweep and the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 1m) < 1e-12)
    print all
    echo "ERROR: K, $solver: the transient behind the sweep ended at $&const.c s, not at 1 ms"
    quit 1
  end
  let m0 = time lt (0.5m + const.tiny)
  let m1 = time gt (0.5m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m0) + vecmax(abs(v(b) - 1.2) * m0) + vecmax(abs(v(d) - 1) * m0) + vecmax(abs(i(vc) + 2.4m) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: K, $solver: the transient behind the sweep, up to and at 0.5 ms, before the first pair of the schedule: expected 127 degrees, v(b) = 1.2, v(d) = 1 and i(vc) = -2.4 mA (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27) * m1) + vecmax(abs(v(b) - 3) * m1) + vecmax(abs(v(d) - 1.5) * m1) + vecmax(abs(i(vc) + 2m) * m1) + abs(vecmax(m1) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: K, $solver: the transient behind the sweep, behind 0.5 ms: expected 27 degrees, v(b) = 3, v(d) = 1.5 and i(vc) = -2 mA (off by $&const.c together)"
    quit 1
  end
  set last = "$curplot"
  setplot previous
  set same = 0
  strcmp same "$curplot" "$last"
  if $same eq 0
    echo "ERROR: K, $solver: the run of the sweep and the transient left one plot, not two"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: K, $solver: the sweep from 127 to 27 degrees has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 1.2) + abs(v(b)[1] - 3) + abs(v(d)[0] - 1) + abs(v(d)[1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: K, $solver: the sweep: expected v(b) = 1.2 and v(d) = 1 at 127 degrees, 3 and 1.5 at 27 (off by $&const.c together)"
    quit 1
  end
  remcirc

end

echo "INFO: a transient with a schedule of the temperature has every module at the temperature of the circuit up to the first pair of the schedule, also where asking ahead finds nothing to switch, with KLU and with Sparse"
quit 0
