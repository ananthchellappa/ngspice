* A transient with a schedule of the temperature is stopped and resumed
*
* A transient analysis can be given a schedule of the temperature,
*   tran 10u 2m param=temp param_vec=[0.3m 50 1m 85]
* (tests/regression/temper/tran-temp-step.cir,
* doc/claude/specs/tran-temperature.md). A run that is stopped keeps the
* temperature it has, and 'resume' goes on with the schedule: the devices
* and what reads temper are at the temperature of the run, never one at
* that of the run and the other at that of the circuit. A stop does not
* change what the simulator computes, so the rows of the resumed run are
* those of a run that was not stopped.
*
* tran-temp-resume.cir has a pulse of 2 V into two RC stages of 1 kOhm
* and 100 nF. The resistance of both is 1 kOhm (1 + 5m (T - 27)): at out
* through a .param expression of temper, which makes the resistor a
* behavioural source, and at o2 through tc1 of the device. t has
* v = temper. The pulse rises at 0.1 and 1.1 ms and falls at 0.5 and
* 1.5 ms, so both nodes move throughout and what they have at 2 ms
* depends on the temperature of the last half millisecond.
*
* For Sparse and for KLU:
*   ref   the run that is not stopped. A stop on a time makes that time a
*         breakpoint of the simulator, so this run has the stops of the
*         other one behind 0.2, 0.6 and 1.4 ms with a second condition
*         that is never met: the breakpoints and no stop.
*   stop  the same run, stopped four times:
*         'stop when time > 0.2m', before the first change at 0.3 ms: t
*         has the 27 degrees of the circuit there, and the run goes on
*         with them;
*         'stop when time > 0.6m', behind that change and before the one
*         at 1 ms: 50 degrees;
*         'stop when time = 1m', the time of the second change: the row
*         of the stop still has 50 degrees, and the change is made, so
*         the device r2 has 85 degrees when its temperature is read;
*         'stop when time > 1.4m', behind it: 85 degrees.
*         'resume' takes it on each time, and at its end it has the rows
*         of ref: as many, at the same times, with out, o2 and t within
*         1 nV; and out and o2, which have the same resistance by two
*         ways, are within 1 nV of each other in every row.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fails = 0

* --- what the checks read, with values that fail
let nref = -1
let nrow = -2
let tlast = -1
let tval = -1000
let dval = -1000
let err = 1

foreach solver sparse klu
  source tran-temp-resume.cir
  option $solver

* --- ref
  stop when time > 0.2m when v(out) > 100
  stop when time > 0.6m when v(out) > 100
  stop when time > 1.4m when v(out) > 100
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[0.3m 50 1m 85]
  set pref = "$curplot"
  set same = 0
  strcmp same "$curplot" "$before"
  delete all
  if $same eq 0
    echo "ERROR: ref $solver: the run with the schedule left no plot"
    let const.fails = const.fails + 1
  else
    let const.nref = -1
    let const.nref = length(time)
    let const.tlast = -1
    let const.tlast = time[length(time) - 1]
    let const.tval = -1000
    let const.tval = v(t)[length(time) - 1]
    if not (abs(const.tlast - 2m) < 1e-12 and abs(const.tval - 85) < 1e-9)
      echo "ERROR: ref $solver: the run that is not stopped ends at $&const.tlast s with t at $&const.tval, expected 2 ms and 85 degrees"
      let const.fails = const.fails + 1
    else
      echo "ref $solver: the run that is not stopped ends at 2 ms with 85 degrees, $&const.nref rows"
    end

* --- stop
    stop when time > 0.2m
    stop when time > 0.6m
    stop when time = 1m
    stop when time > 1.4m
    set before = "$curplot"
    tran 10u 2m param=temp param_vec=[0.3m 50 1m 85]
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: stop $solver: the run with the schedule and the stops left no plot"
      let const.fails = const.fails + 1
    else
      let const.tlast = -1
      let const.tlast = time[length(time) - 1]
      let const.tval = -1000
      let const.tval = v(t)[length(time) - 1]
      if not (const.tlast > 0.2m and const.tlast < 0.22m and abs(const.tval - 27) < 1e-9)
        echo "ERROR: stop $solver: the run stopped at $&const.tlast s with t at $&const.tval, expected a row just behind 0.2 ms and the 27 degrees of the circuit"
        let const.fails = const.fails + 1
      else
        echo "stop $solver: stopped behind 0.2 ms, before the first change, with 27 degrees"
      end
      delete all
      stop when time > 0.6m
      stop when time = 1m
      stop when time > 1.4m
      resume
      let const.tlast = -1
      let const.tlast = time[length(time) - 1]
      let const.tval = -1000
      let const.tval = v(t)[length(time) - 1]
      if not (const.tlast > 0.6m and const.tlast < 0.62m and abs(const.tval - 50) < 1e-9)
        echo "ERROR: stop $solver: the resumed run stopped at $&const.tlast s with t at $&const.tval, expected a row just behind 0.6 ms and 50 degrees"
        let const.fails = const.fails + 1
      else
        echo "stop $solver: resumed, and stopped behind 0.6 ms with 50 degrees"
      end
      delete all
      stop when time = 1m
      stop when time > 1.4m
      resume
      let const.tlast = -1
      let const.tlast = time[length(time) - 1]
      let const.tval = -1000
      let const.tval = v(t)[length(time) - 1]
      let const.dval = -1000
      let const.dval = @r2[temp]
      if not (abs(const.tlast - 1m) < 1e-15 and abs(const.tval - 50) < 1e-9 and abs(const.dval - 85) < 1e-9)
        echo "ERROR: stop $solver: the resumed run stopped at $&const.tlast s with t at $&const.tval and the device r2 at $&const.dval degrees, expected the row at 1 ms with the 50 degrees before the change, and 85 degrees in the device: a run that is stopped at a change has made it"
        let const.fails = const.fails + 1
      else
        echo "stop $solver: resumed, and stopped at 1 ms: the row has 50 degrees and the device 85"
      end
      delete all
      stop when time > 1.4m
      resume
      let const.tlast = -1
      let const.tlast = time[length(time) - 1]
      let const.tval = -1000
      let const.tval = v(t)[length(time) - 1]
      if not (const.tlast > 1.4m and const.tlast < 1.42m and abs(const.tval - 85) < 1e-9)
        echo "ERROR: stop $solver: the resumed run stopped at $&const.tlast s with t at $&const.tval, expected a row just behind 1.4 ms and 85 degrees"
        let const.fails = const.fails + 1
      else
        echo "stop $solver: resumed, and stopped behind 1.4 ms with 85 degrees"
      end
      delete all
      resume
      let const.nrow = -2
      let const.nrow = length(time)
      let const.err = 1
      if abs(const.nrow - const.nref) < 0.5
        let const.err = vecmax(abs(time - {$pref}.time))*1e6 + vecmax(abs(v(out) - {$pref}.v(out))) + vecmax(abs(v(o2) - {$pref}.v(o2))) + vecmax(abs(v(t) - {$pref}.v(t)))
      end
      if not (const.err < 1e-9)
        echo "ERROR: stop $solver: the run that was stopped four times has $&const.nrow rows and the run that was not stopped $&const.nref, or the two differ by $&const.err in the times, out, o2 and t together"
        let const.fails = const.fails + 1
      else
        echo "stop $solver: resumed to its end, the rows of the run that was not stopped"
      end
      let const.err = 1
      let const.err = vecmax(abs(v(out) - v(o2)))
      if not (const.err < 1e-9)
        echo "ERROR: stop $solver: out and o2 differ by $&const.err V in the run that was resumed: the resistor that reads temper and the one with tc1 are not at one temperature"
        let const.fails = const.fails + 1
      else
        echo "stop $solver: out and o2 are at one temperature in every row"
      end
    end
  end
  remcirc
  destroy all
end

if const.fails eq 0
  echo "tran-temp-resume: all checks passed"
  quit 0
else
  echo "ERROR: tran-temp-resume: $&const.fails checks failed"
  quit 1
end
