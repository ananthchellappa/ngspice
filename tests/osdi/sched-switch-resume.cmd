* tests/osdi: a transient whose schedule of the temperature switches a tie is stopped and resumed
*
* A transient with a schedule of the temperature that is stopped keeps
* the temperature it has, and 'resume' goes on with the schedule
* (doc/claude/specs/tran-temperature.md, and
* tests/regression/pipe/tran-temp-resume.cmd for built-in devices). A
* stop does not change what the simulator computes: the rows of the run
* that was stopped and resumed are those of the run that was not. That
* holds where the schedule changes what a module joins too. An analysis
* that is resumed tells every module again what it was given
* (collapse-temp.cmd), and the module then says what it joins at the
* temperature of the run, which is not the one that the circuit was set
* up at: the schedule has announced it, and it is no change by hand.
*
* sched-switch-rc.cir: tie_hot of tieres.va with 3 V at a and 1 kOhm and
* 100 nF at b. Up to 350 K b is at 3 V; above, it goes to 1.2 V with a
* time constant of 90 us, so its rows depend on the rows before them.
* The schedule takes the wire away at 0.5 ms and brings it back at
* 1.2 ms:
*   tran 10u 2m param=temp param_vec=[0.5m 127 1.2m 27]
*
* With KLU and with Sparse:
*   ref   the run that is not stopped. A stop on a time makes that time a
*         breakpoint of the simulator, so this run has the stops of the
*         other one behind 0.2, 0.8 and 1.5 ms with a second condition
*         that is never met: the breakpoints and no stop. It ends at
*         2 ms, with 27 degrees and b at 3 V, and has been at 127 degrees
*         with b below 1.3 V on its way.
*   stop  the same run, stopped four times:
*         'stop when time > 0.2m', before the first change: 27 degrees
*         and 3 V;
*         'stop when time = 0.5m', the time of the first change: the row
*         of the stop still has 27 degrees and 3 V;
*         'stop when time > 0.8m', behind that change and before the
*         second: 127 degrees, and b on its way down, between 1.2 and
*         1.5 V;
*         'stop when time > 1.5m', behind the second: 27 degrees and 3 V.
*         'resume' takes it on each time, and at its end it has the rows
*         of ref: as many, at the same times, with b and t within 1 nV.
*
* And with sched-switch.cir, which has col_temp of coltemp.va beside
* tie_hot, both at 3 V with 1 kOhm behind them and nothing that keeps a
* voltage: d, behind col_temp, is at 1.5 V up to 350 K and at 1 V above.
* What col_temp loads between its inner net and its terminal is what it
* was told last, so a resume that tells it another temperature than the
* run has shows in the next row. The schedule takes the ties away at
* 0.3 ms and brings them back at 0.7 ms:
*   tran 10u 1m param=temp param_vec=[0.3m 127 0.7m 27]
*   col ref   the run that is not stopped, with the breakpoint of the
*             stop behind 0.5 ms: it ends at 1 ms with 27 degrees, and
*             d is at 1 V in the rows that have 127 degrees and at 1.5 V
*             in the others.
*   col stop  the same run, stopped behind 0.5 ms, between the two
*             changes, with 127 degrees, b at 1.2 V and d at 1 V, and
*             resumed: at its end it has the rows of col ref, as many,
*             at the same times, with b, d and t within 1 nV.
*
* Nothing is printed about a module and no analysis ends early, see
* sched-switch-resume.absent.
*
* The test fails on a ngspice that leaves the circuit as it was set up
* when a schedule changes what a module joins: ref has no row behind
* 0.5 ms. It also fails on one that follows the module in a run that is
* not stopped and takes the temperature of the schedule for a change by
* hand when the run is resumed, on one that resumes with the wire as
* the setup had it and not as the run left it, and on one whose rows
* behind a resume are other rows. The part with col_temp fails on one
* that asks the modules again at a resume what they join at the
* temperatures of the schedule, and leaves them at the last of these:
* d is at 0 V behind the resume.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
let c = 1
* what the checks read, with values that fail
let nref = -1
let nrow = -2
let tlast = -1
let tval = -1000
let bval = -1000
let dval = -1000

foreach solver klu sparse

  destroy all
  source sched-switch-rc.cir
  option $solver

* --- ref
  stop when time > 0.2m when v(b) > 100
  stop when time > 0.8m when v(b) > 100
  stop when time > 1.5m when v(b) > 100
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0.5m 127 1.2m 27]
  set same = 0
  strcmp same "$curplot" "$before"
  delete all
  if $same eq 0
    echo "ERROR: ref, $solver: the run with the schedule left no plot"
    quit 1
  end
  set pref = "$curplot"
  let const.nref = -1
  let const.nref = length(time)
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  if not (abs(const.tlast - 2m) < 1e-12)
    print all
    echo "ERROR: ref, $solver: the run that is not stopped ended at $&const.tlast s, not at 2 ms: the module is not followed across the change"
    quit 1
  end
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.bval = -1000
  let const.bval = v(b)[length(v(b)) - 1]
  let const.c = 1
  let const.c = abs(const.tval - 27) + abs(const.bval - 3) + abs(vecmax(v(t)) - 127)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: ref, $solver: expected 27 degrees and v(b) = 3 at 2 ms, behind 127 degrees on the way (off by $&const.c together)"
    quit 1
  end
  let const.bval = -1000
  let const.bval = vecmin(v(b))
  if not (const.bval > 1.19 and const.bval < 1.3)
    print all
    echo "ERROR: ref, $solver: expected b to come down to between 1.2 and 1.3 V while the wire is away, its lowest value is $&const.bval"
    quit 1
  end

* --- stop
  stop when time > 0.2m
  stop when time = 0.5m
  stop when time > 0.8m
  stop when time > 1.5m
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0.5m 127 1.2m 27]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: stop, $solver: the run with the schedule and the stops left no plot"
    quit 1
  end
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.bval = -1000
  let const.bval = v(b)[length(v(b)) - 1]
  if not (const.tlast > 0.2m and const.tlast < 0.22m and abs(const.tval - 27) < 1e-9 and abs(const.bval - 3) < 1e-9)
    print all
    echo "ERROR: stop, $solver: the run stopped at $&const.tlast s with t at $&const.tval and b at $&const.bval, expected a row just behind 0.2 ms, 27 degrees and 3 V"
    quit 1
  end
  delete all
  stop when time = 0.5m
  stop when time > 0.8m
  stop when time > 1.5m
  resume
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.bval = -1000
  let const.bval = v(b)[length(v(b)) - 1]
  if not (abs(const.tlast - 0.5m) < 1e-15 and abs(const.tval - 27) < 1e-9 and abs(const.bval - 3) < 1e-9)
    print all
    echo "ERROR: stop, $solver: the resumed run stopped at $&const.tlast s with t at $&const.tval and b at $&const.bval, expected the row at 0.5 ms with the 27 degrees and the 3 V before the change"
    quit 1
  end
  delete all
  stop when time > 0.8m
  stop when time > 1.5m
  resume
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.bval = -1000
  let const.bval = v(b)[length(v(b)) - 1]
  if not (const.tlast > 0.8m and const.tlast < 0.82m and abs(const.tval - 127) < 1e-9 and const.bval > 1.2 and const.bval < 1.5)
    print all
    echo "ERROR: stop, $solver: the run that was resumed at the first change stopped at $&const.tlast s with t at $&const.tval and b at $&const.bval, expected a row just behind 0.8 ms, 127 degrees and b between 1.2 and 1.5 V, without the wire"
    quit 1
  end
  delete all
  stop when time > 1.5m
  resume
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.bval = -1000
  let const.bval = v(b)[length(v(b)) - 1]
  if not (const.tlast > 1.5m and const.tlast < 1.52m and abs(const.tval - 27) < 1e-9 and abs(const.bval - 3) < 1e-9)
    print all
    echo "ERROR: stop, $solver: the run that was resumed without the wire stopped at $&const.tlast s with t at $&const.tval and b at $&const.bval, expected a row just behind 1.5 ms, 27 degrees and 3 V, with the wire back"
    quit 1
  end
  delete all
  resume
  let const.nrow = -2
  let const.nrow = length(time)
  let const.c = 1
  if abs(const.nrow - const.nref) < 0.5
    let const.c = vecmax(abs(time - {$pref}.time)) * 1e6 + vecmax(abs(v(b) - {$pref}.v(b))) + vecmax(abs(v(t) - {$pref}.v(t)))
  end
  if not (const.c < 1e-9)
    print all
    echo "ERROR: stop, $solver: the run that was stopped four times has $&const.nrow rows and the run that was not stopped $&const.nref, or the two differ by $&const.c in the times, b and t together"
    quit 1
  end
  remcirc

* --- col ref
  destroy all
  source sched-switch.cir
  option $solver
  stop when time > 0.5m when v(b) > 100
  set before = "$curplot"
  tran 10u 1m param=temp param_vec=[0.3m 127 0.7m 27]
  set same = 0
  strcmp same "$curplot" "$before"
  delete all
  if $same eq 0
    echo "ERROR: col ref, $solver: the run with the schedule left no plot"
    quit 1
  end
  set pref = "$curplot"
  let const.nref = -1
  let const.nref = length(time)
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  if not (abs(const.tlast - 1m) < 1e-12 and abs(const.tval - 27) < 1e-9)
    print all
    echo "ERROR: col ref, $solver: the run that is not stopped ended at $&const.tlast s with t at $&const.tval, expected 1 ms and 27 degrees"
    quit 1
  end
  let hot = v(t) gt 76.85
  let const.c = 1
  let const.c = vecmax(abs(v(d) - 1) * hot) + vecmax(abs(v(d) - 1.5) * (1 - hot)) + abs(vecmax(hot) - 1) + abs(vecmax(v(t)) - 127)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: col ref, $solver: expected v(d) = 1 in the rows with 127 degrees and 1.5 in the others (off by $&const.c together)"
    quit 1
  end

* --- col stop
  stop when time > 0.5m
  set before = "$curplot"
  tran 10u 1m param=temp param_vec=[0.3m 127 0.7m 27]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: col stop, $solver: the run with the schedule and the stop left no plot"
    quit 1
  end
  let const.tlast = -1
  let const.tlast = time[length(time) - 1]
  let const.tval = -1000
  let const.tval = v(t)[length(v(t)) - 1]
  let const.bval = -1000
  let const.bval = v(b)[length(v(b)) - 1]
  let const.dval = -1000
  let const.dval = v(d)[length(v(d)) - 1]
  if not (const.tlast > 0.5m and const.tlast < 0.52m and abs(const.tval - 127) < 1e-9 and abs(const.bval - 1.2) < 1e-9 and abs(const.dval - 1) < 1e-9)
    print all
    echo "ERROR: col stop, $solver: the run stopped at $&const.tlast s with t at $&const.tval, b at $&const.bval and d at $&const.dval, expected a row just behind 0.5 ms, 127 degrees, 1.2 V and 1 V"
    quit 1
  end
  delete all
  resume
  let const.nrow = -2
  let const.nrow = length(time)
  let const.c = 1
  if abs(const.nrow - const.nref) < 0.5
    let const.c = vecmax(abs(time - {$pref}.time)) * 1e6 + vecmax(abs(v(b) - {$pref}.v(b))) + vecmax(abs(v(d) - {$pref}.v(d))) + vecmax(abs(v(t) - {$pref}.v(t)))
  end
  if not (const.c < 1e-9)
    print all
    echo "ERROR: col stop, $solver: the run that was stopped between the two changes has $&const.nrow rows and the run that was not stopped $&const.nref, or the two differ by $&const.c in the times, b, d and t together"
    quit 1
  end
  remcirc

end

echo "INFO: a transient whose schedule of the temperature switches a tie has, stopped and resumed before, at, between and behind the changes, the rows of the run that was not stopped, with KLU and with Sparse"
quit 0
