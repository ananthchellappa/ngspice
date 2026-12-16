* tests/osdi: a schedule of the temperature that switches ties, with the instances on three threads
*
* sched-switch-step.cmd on a circuit with several instances of each
* module, evaluated by three threads. With osdi_threads_from = 1 the
* loader divides the evaluations of every module among the threads of
* num_threads from the first load of an analysis on (threads-all.cmd),
* where it would keep modules as cheap as these on the thread that
* called. What a module joins is said when it is told a temperature, and
* the branch of a pair that a schedule switches is opened and closed in
* the load: neither may depend on which thread evaluates an instance.
*
* sched-switch-three.cir: three instances of tie_hot of tieres.va, two of
* them between the same two nodes, and two of col_temp of coltemp.va:
*                              up to 350 K    above
*   v(b), nh1 and nh2          3 V            24/11 V
*   v(e), nh3                  3 V            1.2 V
*   v(d1), v(d2), nc1, nc2     1.5 V          1 V
* The two instances between a and b would be a loop of two wires up to
* 350 K; one of them carries the 1 mA that the 3 mA of rb leave when each
* module has passed its own 1 mA, and the other none (sweep-switch.cmd,
* part E).
*
* With KLU and with Sparse:
* A. Set up at 27 degrees, and the schedule steps to 127 at 1 ms: the run
*    ends at 2 ms, with the values of the first column and 27 degrees up
*    to and at 1 ms and those of the second and 127 degrees behind it.
*    The two wires between a and b have 1 mA together and one of them
*    none up to 1 ms, and none in either behind it.
* B. Set up at 127 degrees, and the schedule steps to 27 at 1 ms: the
*    second column, then the first.
*
* This is the one test of the schedule that sets num_threads above 1.
* It does not count the threads of its process: threads-all.cmd holds
* that the variable hands a module to them. In a build without OpenMP
* every instance is evaluated on one thread, and the test holds the
* values all the same.
*
* Nothing is printed about a module and no analysis ends early, see
* sched-switch-threads.absent.
*
* The test fails on a ngspice that leaves the circuit as it was set up
* when a schedule changes what a module joins, on one in which an
* instance is told the temperature or its branch is switched on one
* thread only, and on one that closes both wires between a and b, which
* is a matrix that cannot be solved.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 3
set osdi_threads_from = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
let c = 1
let tiny = 1e-12

foreach solver klu sparse

* --- A. set up at 27 degrees, a step to 127 at 1 ms
  destroy all
  source sched-switch-three.cir
  option $solver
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
    echo "ERROR: A, $solver: the transient with a step to 127 degrees at 1 ms ended at $&const.c s, not at 2 ms: the modules are not followed across the change"
    quit 1
  end
  let m0 = time lt (1m + const.tiny)
  let m1 = time gt (1m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27) * m0) + vecmax(abs(v(b) - 3) * m0) + vecmax(abs(v(e) - 3) * m0) + vecmax(abs(v(d1) - 1.5) * m0) + vecmax(abs(v(d2) - 1.5) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: up to and at 1 ms: expected 27 degrees, v(b) = v(e) = 3 and v(d1) = v(d2) = 1.5 (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m1) + vecmax(abs(v(b) - 24/11) * m1) + vecmax(abs(v(e) - 1.2) * m1) + vecmax(abs(v(d1) - 1) * m1) + vecmax(abs(v(d2) - 1) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, $solver: behind 1 ms: expected 127 degrees, v(b) = 24/11, v(e) = 1.2 and v(d1) = v(d2) = 1 (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(i(nh1#tie:a:b) + i(nh2#tie:a:b) - 1m) * m0) + 1k * vecmax(abs(i(nh1#tie:a:b) * i(nh2#tie:a:b)) * m0) + vecmax(abs(i(nh1#tie:a:b)) * m1) + vecmax(abs(i(nh2#tie:a:b)) * m1)
  if not (const.c < 1e-12)
    print all
    echo "ERROR: A, $solver: expected 1 mA in the wire of one of the two instances between a and b up to 1 ms and none in the other, and none in either behind it (off by $&const.c)"
    quit 1
  end
  remcirc

* --- B. set up at 127 degrees, a step to 27 at 1 ms
  destroy all
  source sched-switch-three.cir
  option $solver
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
    echo "ERROR: B, $solver: the transient with a step to 27 degrees at 1 ms ended at $&const.c s, not at 2 ms: the modules are not followed across the change"
    quit 1
  end
  let m0 = time lt (1m + const.tiny)
  let m1 = time gt (1m + const.tiny)
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 127) * m0) + vecmax(abs(v(b) - 24/11) * m0) + vecmax(abs(v(e) - 1.2) * m0) + vecmax(abs(v(d1) - 1) * m0) + vecmax(abs(v(d2) - 1) * m0)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, $solver: up to and at 1 ms: expected 127 degrees, v(b) = 24/11, v(e) = 1.2 and v(d1) = v(d2) = 1 (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(t) - 27) * m1) + vecmax(abs(v(b) - 3) * m1) + vecmax(abs(v(e) - 3) * m1) + vecmax(abs(v(d1) - 1.5) * m1) + vecmax(abs(v(d2) - 1.5) * m1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, $solver: behind 1 ms: expected 27 degrees, v(b) = v(e) = 3 and v(d1) = v(d2) = 1.5 (off by $&const.c together)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(i(nh1#tie:a:b)) * m0) + vecmax(abs(i(nh2#tie:a:b)) * m0) + vecmax(abs(i(nh1#tie:a:b) + i(nh2#tie:a:b) - 1m) * m1) + 1k * vecmax(abs(i(nh1#tie:a:b) * i(nh2#tie:a:b)) * m1)
  if not (const.c < 1e-12)
    print all
    echo "ERROR: B, $solver: expected no current in either wire between a and b up to 1 ms, and behind it 1 mA in the wire of one of the two instances and none in the other (off by $&const.c)"
    quit 1
  end
  remcirc

end

echo "INFO: a schedule of the temperature that switches the ties of several instances is followed with the instances on three threads, with KLU and with Sparse"
quit 0
