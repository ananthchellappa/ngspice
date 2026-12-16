* tests/osdi: 'option temp' in a stopped transient across the point at which a module switches a tie
*
* In a transient without a schedule that is stopped, 'option temp' is a
* step of the temperature at the time of the stop
* (doc/claude/specs/tran-temperature.md,
* tests/regression/features/tran-temp-option.cli). Nothing has said that
* step ahead of the run, as a schedule on the analysis does
* (sched-switch-step.cmd): the circuit is set up for the temperature it
* started at. Where the step changes what a module joins, the circuit
* cannot follow, as with a temperature that 'alter' gives one instance
* (collapse-temp.cmd). The transient is not resumed. It ends where it
* was stopped, with one error, which names the instance, the module, the
* two nodes and both temperatures, and which says how such a change is
* followed: by a schedule on the line of the analysis, named there by
* the word of that line for its pairs. Nothing else is said of the end:
* the step control is not left to give up on a circuit that no step can
* solve.
*
* tie-source-hot.cir is tie_hot of tieres.va, 3 V at b up to 350 K and
* 1.2 V above, and collapse-temp.cir is col_temp of coltemp.va, 1.5 V at
* b up to 350 K and 1 V above. tieres_cur.osdi is the library of this
* fork's compiler and coltemp_up.osdi that of OpenVAF-Reloaded v24.0.2mob,
* see README.
*
* With KLU and with Sparse, each a transient that is stopped behind 1 ms:
* A. tie_hot, set up at 27 degrees with the wire, and 'option temp' has
*    the temperature of the hot end, at which the module has no wire. The
*    plot ends where the run was stopped, with b at 3 V. A transient that
*    is run anew is set up at the temperature of the option: 1.2 V.
* B. tie_hot, set up at the hot end, and the option has 27 degrees: the
*    plot ends where the run was stopped, with b at 1.2 V.
* C. col_temp, set up at 27 degrees, and the option has the hot end: the
*    plot ends where the run was stopped, with b at 1.5 V.
* D. tie_hot, set up at 27 degrees, and the option has 50 degrees, which
*    switches nothing: the run goes on to 2 ms with b at 3 V, and no
*    error.
* E. As A, stopped by 'stop after' with a number of rows that no other
*    transient of the test has, 37 with KLU and 41 with Sparse, and with
*    a hot end of its own, 147 and 157 degrees. The plot of the
*    transient that is not gone on with is ended: it has the rows that
*    it was stopped with, and ngspice says their number, which it does
*    where a plot is ended and not where a run is stopped.
*
* The hot end is 127 degrees with KLU and 137 with Sparse, so that the
* lines of the two rounds are other lines: sched-switch-hand.once holds
* that each error is there once, and the line with the number of rows of
* E, sched-switch-hand.expect that the text of the error names the
* schedule and that ngspice says of the analysis that it was not gone on
* with, and sched-switch-hand.absent that no analysis ends in the step
* control, that no other error is printed, and that D has none.
*
* The test fails on a ngspice that goes on in a circuit that is not what
* the module is; on one that leaves the end to the step control, which
* reports a time step that is too small behind the error of the module;
* on one whose error does not say that a schedule is the way to have
* the change followed; on one that says the error twice; on one that
* takes every 'option temp' in a stopped run of such a circuit for a
* switch; and on one that leaves the plot of the transient open when it
* refuses the step.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
let c = 1
set hot = 127
* E: its hot end, and the rows after which it is stopped
set hote = 147
set rows = 37

foreach solver klu sparse

* --- A. tie_hot: set up with the wire, and the option has a temperature without it
  destroy all
  source tie-source-hot.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: expected v(b) = 3 where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  option temp=$hot
  delete all
  resume
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (const.c > 1m and const.c < 1.5m)
    print all
    echo "ERROR: A, tie_hot, $solver: the plot ends at $&const.c s and not where the transient was stopped, behind 1 ms: it has gone on in a circuit that is not what the module is, or has lost its rows"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: expected v(b) = 3 in the last row of the transient that was not gone on with (off by $&const.c)"
    quit 1
  end
  set before = "$curplot"
  tran 10u 1m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, tie_hot, $solver: the transient that is run anew left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 1m) + abs(v(b)[length(v(b)) - 1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: expected a transient that is run anew to end at 1 ms with v(b) = 1.2, at $hot degrees (off by $&const.c together)"
    quit 1
  end
  remcirc

* --- B. tie_hot: set up without the wire, and the option has a temperature with it
  destroy all
  source tie-source-hot.cir
  option $solver
  option temp=$hot
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, tie_hot, $solver: expected v(b) = 1.2 where the transient is stopped, at $hot degrees (off by $&const.c)"
    quit 1
  end
  option temp=27
  delete all
  resume
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (const.c > 1m and const.c < 1.5m)
    print all
    echo "ERROR: B, tie_hot, $solver: the plot ends at $&const.c s and not where the transient was stopped, behind 1 ms: it has gone on in a circuit that is not what the module is, or has lost its rows"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, tie_hot, $solver: expected v(b) = 1.2 in the last row of the transient that was not gone on with (off by $&const.c)"
    quit 1
  end
  remcirc

* --- C. col_temp: an inner net at its terminal, and the option has a temperature at which it is not
  destroy all
  source collapse-temp.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, col_temp, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, col_temp, $solver: expected v(b) = 1.5 where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  option temp=$hot
  delete all
  resume
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (const.c > 1m and const.c < 1.5m)
    print all
    echo "ERROR: C, col_temp, $solver: the plot ends at $&const.c s and not where the transient was stopped, behind 1 ms: it has gone on in a circuit that is not what the module is, or has lost its rows"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, col_temp, $solver: expected v(b) = 1.5 in the last row of the transient that was not gone on with (off by $&const.c)"
    quit 1
  end
  remcirc

* --- D. tie_hot: the option has a temperature that switches nothing
  destroy all
  source tie-source-hot.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  option temp=50
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m) + vecmax(abs(v(b) - 3))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, tie_hot, $solver: expected the transient to go on to 2 ms at 50 degrees, with v(b) = 3 in every row (off by $&const.c together)"
    quit 1
  end
  remcirc

* --- E. tie_hot: the plot of the transient that is not gone on with is ended
  destroy all
  source tie-source-hot.cir
  option $solver
  stop after $rows
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = -1
  let const.c = length(time)
  if not (abs(const.c - $rows) < 0.5)
    print all
    echo "ERROR: E, tie_hot, $solver: the transient is stopped with $&const.c rows, expected $rows"
    quit 1
  end
  option temp=$hote
  delete all
  resume
  let const.c = -1
  let const.c = length(time)
  if not (abs(const.c - $rows) < 0.5)
    print all
    echo "ERROR: E, tie_hot, $solver: the plot of the transient that was not gone on with has $&const.c rows, expected the $rows that it was stopped with"
    quit 1
  end
  remcirc

* the hot ends and the rows of the second round
  set hot = 137
  set hote = 157
  set rows = 41
end

echo "INFO: 'option temp' in a stopped transient that switches a tie ends the transient where it was stopped, with one error that names the instance"
quit 0
