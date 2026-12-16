* tests/osdi: a schedule of the temperature closes a tie between two charged nodes, and their charge is kept
*
* A change of the temperature during a transient analysis recomputes
* nothing of the history of the run: the charges of the last timepoint
* stay as they are (doc/claude/specs/tran-temperature.md, and
* tests/regression/temper/tran-temp-charge.cir for a capacitor). Where the
* change makes a module join two nodes that are at different voltages,
* the wire that comes between them moves charge from the one to the
* other, in the step behind the change, and takes none away.
*
* sched-switch-charge.cir: tie_hot of tieres.va between a, with 1 nF, and
* b, with 3 nF. With 'uic' a starts at 2 V and b at 0 V, 2 nC together,
* and a source puts 10 uA into a. The module passes current from a to b
* and to nowhere else, so at every timepoint, whatever the temperature,
* the two nodes hold what they started with and what the source has
* brought:
*     q = 1 nF v(a) + 3 nF v(b) = 2 nC + 10 uA * time
* Above 350 K the module is 9 kOhm and 1 mA from a to b, and a settles
* (1 mA - 7.5 uA) * 9 kOhm = 8.9325 V below b, with the time constant
* 9 kOhm * 0.75 nF = 6.75 us (the 7.5 uA are what b takes to rise as a
* does, by 10 uA / 4 nF). Up to 350 K it is a wire, and the two are at
* one voltage, their charge on 4 nF:
*     v(a) = v(b) = q / 4 nF = 0.5 V + 2500 V/s * time
* That is 0.75 V at 100 us and 1 V at 200 us. A circuit that began anew
* at the change, from its initial conditions, would have 0.5 V there.
*
* With KLU and with Sparse:
* R. At 127 degrees throughout, without a schedule: q is that of the
*    formula in every row, and at 200 us, 30 time constants on, a is
*    8.9325 V below b.
* A. Set up at 127 degrees, and the schedule steps to 27 at 100 us, 15
*    time constants on. The run ends at 200 us and a row stands at
*    100 us, in which a is still 8.9325 V below b (within 0.1 mV). q is
*    that of the formula in every row: before the change, in the step in
*    which the wire closes and behind it. In every row behind the change
*    a and b are at one voltage, which with that charge is the one of
*    the second formula. And the current of the wire: behind the closing
*    the two nodes rise alike, by 2500 V/s, the 3 nF at b take 7.5 uA
*    and the module passes 1 mA from a to b, so the wire has 7.5 uA -
*    1 mA = -0.9925 mA, counted from a to b. The first row behind the
*    change is the step in which the wire closes, which moves the charge
*    with a current of the order of 1 A. Every row behind that one has
*    the -0.9925 mA within 1 nA: the two steps behind a change of the
*    temperature are of order 1, so the trapezoidal rule, which is the
*    default and the method of R and A, does not carry the current of
*    the closing on from row to row with its sign turned
*    (tests/regression/temper/tran-temp-current.cir for a capacitor).
* G. The run of A with 'option method=gear': q is that of the formula in
*    every row, and the wire has the -0.9925 mA in every row behind the
*    first one behind the change.
* The charge is held to 1e-6 nC and the voltages behind the change to
* 1 uV.
*
* Nothing is printed about a module and no analysis ends early, see
* sched-switch-charge.absent.
*
* The test fails on a ngspice that leaves the circuit as it was set up
* when the schedule brings the tie on: the run has no row behind 100 us.
* It also fails on one that closes the wire and loses or makes charge in
* doing so: one that sets one node to the voltage of the other, one that
* starts the two anew from their initial conditions, and one whose wire
* leaves a voltage between the two. Parts A and G fail on one whose wire
* does not have the current that the two nodes exchange, and on one that
* raises the order right behind the step of the closing: with the
* trapezoidal rule the current of the wire then turns its sign from row
* to row to the last row (part A is off by 0.9 A on such a build), and
* with Gear the second row behind the change is off.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
let c = 1
let tiny = 1e-12

foreach solver klu sparse

* --- R. at 127 degrees throughout
  destroy all
  source sched-switch-charge.cir
  option $solver
  option temp=127
  set before = "$curplot"
  tran 1u 200u uic
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: R, $solver: the transient at 127 degrees left no plot"
    quit 1
  end
* the charge of a and b together, in nC, and what the formula has for it
  let q = 1 * v(a) + 3 * v(b)
  let want = 2 + 1e4 * time
  let const.c = 1
  let const.c = vecmax(abs(q - want))
  if not (const.c < 1e-6)
    print all
    echo "ERROR: R, $solver: at 127 degrees throughout the charge of a and b is not 2 nC + 10 uA * time in every row (off by $&const.c nC)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 200u) + abs(v(a)[length(v(a)) - 1] - v(b)[length(v(b)) - 1] + 8.9325)
  if not (const.c < 1e-6)
    print all
    echo "ERROR: R, $solver: at 127 degrees throughout: expected a 8.9325 V below b at 200 us (off by $&const.c)"
    quit 1
  end

* --- A. set up at 127 degrees, and the wire closes at 100 us
  set before = "$curplot"
  tran 1u 200u uic param=temp param_vec=[100u 27]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: the transient with a step to 27 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 200u) < 1e-12)
    print all
    echo "ERROR: A, $solver: the transient with a step to 27 degrees at 100 us ended at $&const.c s, not at 200 us: the module is not followed across the change"
    quit 1
  end
  let const.c = 1
  let const.c = vecmin(abs(time - 100u))
  if not (const.c < 1e-15)
    print all
    echo "ERROR: A, $solver: no row stands at 100 us, the time of the change (the next one is $&const.c s from it)"
    quit 1
  end
  let m0 = time lt (100u + const.tiny)
  let m1 = time gt (100u + const.tiny)
  let at = (time gt (100u - const.tiny)) and (time lt (100u + const.tiny))
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m0) + vecmax(abs(v(t) - 27) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: expected t at 127 degrees up to and at 100 us and at 27 behind it (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - v(b) + 8.9325) * at) + abs(vecmax(at) - 1)
  if not (const.c < 1e-4)
    print all
    echo "ERROR: A, $solver: expected a 8.9325 V below b in the row at 100 us, before the wire closes (off by $&const.c)"
    quit 1
  end
  let q = 1 * v(a) + 3 * v(b)
  let want = 2 + 1e4 * time
  let const.c = 1
  let const.c = vecmax(abs(q - want))
  if not (const.c < 1e-6)
    print all
    echo "ERROR: A, $solver: the charge of a and b is not 2 nC + 10 uA * time in every row, across the step in which the wire closes (off by $&const.c nC)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(a) - v(b)) * m1) + vecmax(abs(v(a) - want / 4) * m1) + abs(vecmax(m1) - 1)
  if not (const.c < 1e-6)
    print all
    echo "ERROR: A, $solver: behind 100 us: expected a and b at one voltage, their charge on 4 nF, 0.5 V + 2500 V/s * time (off by $&const.c together)"
    quit 1
  end
* the rows behind the first one behind the change
  let idx = vector(length(time))
  let m2 = idx gt (mean(m0) * length(m0) + 0.5)
  let const.c = 1
  let const.c = vecmax(abs(i(nh#tie:a:b) + 0.9925m) * m2) + abs(vecmax(m2) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: behind the step in which the wire closes: expected -0.9925 mA in the wire in every row, the 7.5 uA that b takes less the 1 mA that the module passes (off by $&const.c A)"
    quit 1
  end

* --- G. the same run with Gear: the current of the wire behind the closing
  option method=gear
  set before = "$curplot"
  tran 1u 200u uic param=temp param_vec=[100u 27]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, $solver: the transient with Gear and a step to 27 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (abs(const.c - 200u) < 1e-12)
    print all
    echo "ERROR: G, $solver: the transient with Gear and a step to 27 degrees at 100 us ended at $&const.c s, not at 200 us"
    quit 1
  end
  let q = 1 * v(a) + 3 * v(b)
  let want = 2 + 1e4 * time
  let const.c = 1
  let const.c = vecmax(abs(q - want))
  if not (const.c < 1e-6)
    print all
    echo "ERROR: G, $solver: with Gear the charge of a and b is not 2 nC + 10 uA * time in every row (off by $&const.c nC)"
    quit 1
  end
  let m0 = time lt (100u + const.tiny)
  let idx = vector(length(time))
  let m2 = idx gt (mean(m0) * length(m0) + 0.5)
  let const.c = 1
  let const.c = vecmax(abs(i(nh#tie:a:b) + 0.9925m) * m2) + abs(vecmax(m2) - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: G, $solver: with Gear, behind the step in which the wire closes: expected -0.9925 mA in the wire in every row, the 7.5 uA that b takes less the 1 mA that the module passes (off by $&const.c A)"
    quit 1
  end
  remcirc

end

echo "INFO: a tie that a schedule of the temperature closes between two charged nodes keeps their charge, with KLU and with Sparse"
quit 0
