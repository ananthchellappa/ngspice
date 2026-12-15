* A lossy line lives through a temperature update during a transient
*
* A lossy line (LTRA) computes its currents from the voltages and currents
* of all the timepoints of the run so far, which each instance keeps. Its
* temperature function threw them away: the pointers to them were cleared
* there. That function runs at every change of the temperature during a
* transient analysis (a schedule on the analysis, 'option temp' in a run
* that is stopped; doc/claude/specs/tran-temperature.md) and for 'altermod'
* in a run that is stopped, and the next timepoint wrote to address 0:
* ngspice ended with a segmentation fault. The function leaves the history
* alone now.
*
* tran-temp-ltra.cir: a pulse of 1 V through 50 Ohm into a line of about
* 1 ns and 138 Ohm with 199 Ohm of series resistance, and 1 kOhm at its
* end, so the far end, node 2, rings. Nothing in the circuit depends on the
* temperature: a run in which the temperature changes has the values of
* the run in which it does not, and every difference is one of the line's
* history. t has v = temper.
*
* For Sparse and for KLU:
*   ref       the run without a change. A stop on a time makes that time a
*             breakpoint of the simulator, so this run has the stop of the
*             others with a second condition that is never met.
*   schedule  'param=temp param_vec=[8n 85]': the run goes to its end at
*             20 ns, t has 85 degrees there, and its rows are those of
*             ref: as many, at the same times, nodes 1 and 2 within 1 nV.
*   option    stopped behind 8 ns, 'option temp = 85', 'resume': it goes to
*             its end with 85 degrees. The step behind such a change is
*             cut, so the rows are not those of ref; node 2 at the end is
*             within 1 mV of it.
*   altermod  stopped behind 8 ns, 'altermod lline r=12.45', the value the
*             model has, 'resume': the rows of ref.
*
* It fails on a ngspice that ends in the segmentation fault (exit status
* 139). The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fails = 0

* --- what the checks read, with values that fail
let nref = -1
let nrow = -2
let tlast = -1
let tval = -1000
let vend = -1000
let vref = 1000
let err = 1

foreach solver sparse klu
  source tran-temp-ltra.cir
  option $solver

* --- ref
  stop when time > 8n when v(t) > 1000
  set before = "$curplot"
  tran 0.05n 20n
  set pref = "$curplot"
  set same = 0
  strcmp same "$curplot" "$before"
  delete all
  if $same eq 0
    echo "ERROR: ref $solver: the run without a change left no plot"
    let const.fails = const.fails + 1
  else
    let const.nref = -1
    let const.nref = length(time)
    let const.tlast = -1
    let const.tlast = time[length(time) - 1]
    let const.vref = 1000
    let const.vref = v(2)[length(time) - 1]
    let const.err = 0
    let const.err = vecmax(v(2)) - vecmin(v(2))
    if not (abs(const.tlast - 20n) < 1e-18 and const.err > 0.5)
      echo "ERROR: ref $solver: the run without a change ends at $&const.tlast s and node 2 moves by $&const.err V in it, expected 20 ns and more than 0.5 V"
      let const.fails = const.fails + 1
    else
      echo "ref $solver: the run without a change ends at 20 ns, $&const.nref rows"
    end

* --- schedule
    stop when time > 8n when v(t) > 1000
    set before = "$curplot"
    tran 0.05n 20n param=temp param_vec=[8n 85]
    set same = 0
    strcmp same "$curplot" "$before"
    delete all
    if $same eq 0
      echo "ERROR: schedule $solver: the run with the schedule left no plot"
      let const.fails = const.fails + 1
    else
      let const.nrow = -2
      let const.nrow = length(time)
      let const.tlast = -1
      let const.tlast = time[length(time) - 1]
      let const.tval = -1000
      let const.tval = v(t)[length(time) - 1]
      if not (abs(const.tlast - 20n) < 1e-18 and abs(const.tval - 85) < 1e-9)
        echo "ERROR: schedule $solver: the run ends at $&const.tlast s with t at $&const.tval, expected 20 ns and 85 degrees"
        let const.fails = const.fails + 1
      else
        echo "schedule $solver: the run goes to its end at 20 ns with 85 degrees"
      end
      let const.err = 1
      if abs(const.nrow - const.nref) < 0.5
        let const.err = vecmax(abs(time - {$pref}.time))*1e9 + vecmax(abs(v(1) - {$pref}.v(1))) + vecmax(abs(v(2) - {$pref}.v(2)))
      end
      if not (const.err < 1e-9)
        echo "ERROR: schedule $solver: the run has $&const.nrow rows and the run without a change $&const.nref, or the two differ by $&const.err in the times and nodes 1 and 2 together: the line has lost its history"
        let const.fails = const.fails + 1
      else
        echo "schedule $solver: the rows of the run without a change"
      end
    end

* --- option
    stop when time > 8n
    set before = "$curplot"
    tran 0.05n 20n
    set same = 0
    strcmp same "$curplot" "$before"
    delete all
    if $same eq 0
      echo "ERROR: option $solver: the run that is to be stopped left no plot"
      let const.fails = const.fails + 1
    else
      option temp = 85
      resume
      let const.tlast = -1
      let const.tlast = time[length(time) - 1]
      let const.tval = -1000
      let const.tval = v(t)[length(time) - 1]
      let const.vend = -1000
      let const.vend = v(2)[length(time) - 1]
      if not (abs(const.tlast - 20n) < 1e-18 and abs(const.tval - 85) < 1e-9 and abs(const.vend - const.vref) < 1e-3)
        echo "ERROR: option $solver: the resumed run ends at $&const.tlast s with t at $&const.tval and node 2 at $&const.vend V, expected 20 ns, 85 degrees and $&const.vref V within 1 mV"
        let const.fails = const.fails + 1
      else
        echo "option $solver: resumed at 85 degrees, the run goes to its end with node 2 as without a change"
      end
      option temp = 27
    end

* --- altermod
    stop when time > 8n
    set before = "$curplot"
    tran 0.05n 20n
    set same = 0
    strcmp same "$curplot" "$before"
    delete all
    if $same eq 0
      echo "ERROR: altermod $solver: the run that is to be stopped left no plot"
      let const.fails = const.fails + 1
    else
      altermod lline r=12.45
      resume
      let const.nrow = -2
      let const.nrow = length(time)
      let const.err = 1
      if abs(const.nrow - const.nref) < 0.5
        let const.err = vecmax(abs(time - {$pref}.time))*1e9 + vecmax(abs(v(1) - {$pref}.v(1))) + vecmax(abs(v(2) - {$pref}.v(2)))
      end
      if not (const.err < 1e-9)
        echo "ERROR: altermod $solver: the resumed run has $&const.nrow rows and the run without a change $&const.nref, or the two differ by $&const.err in the times and nodes 1 and 2 together: the line has lost its history"
        let const.fails = const.fails + 1
      else
        echo "altermod $solver: resumed behind altermod, the rows of the run without a change"
      end
    end
  end
  remcirc
  destroy all
end

if const.fails eq 0
  echo "tran-temp-ltra: all checks passed"
  quit 0
else
  echo "ERROR: tran-temp-ltra: $&const.fails checks failed"
  quit 1
end
