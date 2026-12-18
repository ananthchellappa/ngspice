* the second plot of a transient with a list of times under a schedule of the temperature, with Verilog-A instances
*
* A transient with a list of times, infotimes=[...], keeps the values of
* the circuit and of its devices at each time that it reaches as one row
* of the plot 'Infotimes Snapshot' (doc/claude/specs/tran-infotimes.md,
* sections 4.9 and 5.15). The line can have a schedule of the temperature
* beside the list, param=temp param_vec=[...]
* (doc/claude/specs/tran-temperature.md). A row then has the values of
* the temperature that is in force at its time point; an update of the
* schedule is made behind its time point, so the row at the time of an
* update has the values from before it.
*
* With KLU and with Sparse:
*
* T. infotimes-temp.cir: output variables that follow the temperature.
*    gt and tk of iv_meter (infovals_compact.osdi) read $temperature:
*    1 mS and 300 at 27 degrees, 1 % more and one more for each kelvin
*    above; tk is an integer. fv of pk_chain (pkept_compact.osdi) follows
*    it through a parameter of the instance that is an expression of
*    temper: 0.02 at 27 degrees and 1 % more for each degree.
*    A step to 77 degrees at 40 ns, and rows at 10, 25, 40, 50 and 80 ns:
*    the rows up to and at 40 ns have 27 degrees, 1 mS, 300 and 0.02, the
*    two behind it 77 degrees, 1.5 mS, 350 and 0.03.
*    A ramp from 27 degrees at 0 to 127 at 100 ns that is updated every
*    10 ns, and rows at 5, 10, 25, 40, 50 and 80 ns: the temperatures of
*    the rows are 27, 27, 47, 57, 67 and 97 degrees, those of the last
*    update before each, and gt, tk and fv are what the temperature of
*    their row makes them.
*    In both, each row has the numbers of the row of the run at that time,
*    bit for bit.
*    The deck has a resistor with a temperature coefficient beside the
*    modules, rt, 1 mA at 27 degrees: its current is 1 mA in the row at
*    the time of an update and the current of the new temperature in the
*    rows behind it. That current is what tells a row that is taken
*    behind the update: the simulator works it out when it is asked,
*    where an output variable of a module is written by the evaluation
*    and stays as it is until the next step.
*
* S. sched-switch.cir: a module that joins two of its nodes up to 350 K,
*    tie_hot of tieres_cur.osdi with a wire between two terminals and
*    col_temp of coltemp_up.osdi with a net inside the module at a
*    terminal. The schedule is known before the run, and the circuit is
*    set up for both sides before the first row.
*    Up, a step from 27 to 127 degrees at 1 ms with rows at 0.5, 1 and
*    1.5 ms: the plot has the nodes that such a run has, the net n of
*    col_temp, the current of the wire of each module and the current of
*    the source of tie_hot; its first two rows have the values of 27
*    degrees and the third those of 127; each row has the numbers of the
*    row of the run. The modules have no output variable, so the plot has
*    no value of them.
*    Down, set up at 127 degrees with a step to 27, and the two modules
*    named in infodevices: the values of 127 degrees, then those of 27;
*    no value of a device, and no warning for the names.
*
* Nothing is printed about a module and no analysis ends early, see
* infotimes-temp.absent.
*
* It fails on a ngspice that takes the row of the second plot behind the
* update of the temperature, on one that asks a device for its values at
* the first row alone, and on one whose second plot leaves out the nodes
* that a module has inside.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi infovals_compact.osdi
osdi pkept_compact.osdi
osdi tieres_cur.osdi
osdi coltemp_up.osdi

* defined with values that fail
let rows = -1
let rowsn = -1
let nvals = -1
let off = 1
let hits = -1
let it = vector(6)
let ia = vector(6)
let ib = vector(6)
let ic = vector(6)
let id = vector(6)
let ie = vector(6)
let ig = vector(6)
let ih = vector(6)

foreach solver klu sparse

* --- T. an output variable that follows the temperature
  source infotimes-temp.cir
  option $solver
  save all @n1[fv] @n1[nv] @n2[gt] @n2[tk] @rt[i]

* a step
  unset infotimes_plot
  set before = "$curplot"
  tran 1n 100n param=temp param_vec=[40n 77] infotimes=[10n 25n 40n 50n 80n]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: T, $solver: the transient with a step of the temperature left no plot"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: T, $solver: the transient with a step of the temperature leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  let const.rows = -1
  let const.rows = length(time) + 10 * length(@n1[fv]) + 100 * length(@n2[gt]) + 1000 * length(@n2[tk])
  if not (const.rows eq 5555)
    echo "ERROR: T, $solver: the scale, fv of n1, gt and tk of n2 of the second plot have $&const.rows rows, counted once, ten fold, a hundred fold and a thousand fold; expected 5555, five each"
    quit 1
  end
  let const.off = 1
  let const.off = abs(v(t)[0] - 27) + abs(v(t)[1] - 27) + abs(v(t)[2] - 27) + abs(v(t)[3] - 77) + abs(v(t)[4] - 77) + abs(@n2[gt][0] - 1m) + abs(@n2[gt][1] - 1m) + abs(@n2[gt][2] - 1m) + abs(@n2[gt][3] - 1.5m) + abs(@n2[gt][4] - 1.5m) + abs(@n2[tk][0] - 300) + abs(@n2[tk][1] - 300) + abs(@n2[tk][2] - 300) + abs(@n2[tk][3] - 350) + abs(@n2[tk][4] - 350) + abs(@n1[fv][0] - 0.02) + abs(@n1[fv][1] - 0.02) + abs(@n1[fv][2] - 0.02) + abs(@n1[fv][3] - 0.03) + abs(@n1[fv][4] - 0.03) + abs(@n1[nv][2] - 0.06) + abs(@n1[nv][3] - 0.09) + abs(@rt[i][0] - 1m) + abs(@rt[i][1] - 1m) + abs(@rt[i][2] - 1m) + abs(@rt[i][3] - 1m / 1.5) + abs(@rt[i][4] - 1m / 1.5)
  if not (const.off < 1e-9)
    print time v(t) @n2[gt] @n2[tk] @n1[fv] @n1[nv] @rt[i]
    echo "ERROR: T, $solver: a step to 77 degrees at 40 ns: the rows at 10, 25 and 40 ns are expected with 27 degrees, gt = 1 mS, tk = 300, fv = 0.02 and 1 mA in rt, those at 50 and 80 ns with 77 degrees, 1.5 mS, 350, 0.03 and two thirds of 1 mA, nv three times fv (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(a)
  let const.ib = v(t)
  let const.ic = @n1[fv]
  let const.id = @n1[nv]
  let const.ie = @n2[gt]
  let const.ig = @n2[tk]
  let const.ih = @rt[i]
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2 3 4
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(a) eq const.ia[$k]) * (v(t) eq const.ib[$k]) * (@n1[fv] eq const.ic[$k]) * (@n1[nv] eq const.id[$k]) * (@n2[gt] eq const.ie[$k]) * (@n2[tk] eq const.ig[$k]) * (@rt[i] eq const.ih[$k]))
  end
  if not (const.hits eq 5)
    echo "ERROR: T, $solver: a step: $&const.hits of the 5 rows of the second plot have the numbers of a row of the run for a, t, fv, nv, gt, tk and the current of rt, expected 5"
    quit 1
  end

* a ramp
  unset infotimes_plot
  set before = "$curplot"
  tran 1n 100n param=temp param_vec=[0 27 100n 127] param_step=10n infotimes=[5n 10n 25n 40n 50n 80n]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: T, $solver: the transient with a ramp of the temperature left no plot"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: T, $solver: the transient with a ramp of the temperature leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  let const.rows = -1
  let const.rows = length(time) + 10 * length(@n1[fv]) + 100 * length(@n2[gt]) + 1000 * length(@n2[tk])
  if not (const.rows eq 6666)
    echo "ERROR: T, $solver: a ramp: the scale, fv of n1, gt and tk of n2 of the second plot have $&const.rows rows, counted once, ten fold, a hundred fold and a thousand fold; expected 6666, six each"
    quit 1
  end
  let const.off = 1
  let const.off = abs(v(t)[0] - 27) + abs(v(t)[1] - 27) + abs(v(t)[2] - 47) + abs(v(t)[3] - 57) + abs(v(t)[4] - 67) + abs(v(t)[5] - 97) + vecmax(abs(@n2[gt] - 1m * (1 + 0.01 * (v(t) - 27)))) + vecmax(abs(@n2[tk] - 273 - v(t))) + vecmax(abs(@n1[fv] - 0.02 * (1 + 0.01 * (v(t) - 27)))) + vecmax(abs(@n1[nv] - 3 * @n1[fv])) + vecmax(abs(@rt[i] - 1m / (1 + 0.01 * (v(t) - 27))))
  if not (const.off < 1e-9)
    print time v(t) @n2[gt] @n2[tk] @n1[fv] @n1[nv] @rt[i]
    echo "ERROR: T, $solver: a ramp to 127 degrees at 100 ns that is updated every 10 ns: the rows at 5, 10, 25, 40, 50 and 80 ns are expected with 27, 27, 47, 57, 67 and 97 degrees, gt with 1 mS and fv with 0.02 and 1 % more for each degree above 27, tk with 273 more than the degrees, nv three times fv, rt with 1 mA over 1 and 1 % more for each degree (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(a)
  let const.ib = v(t)
  let const.ic = @n1[fv]
  let const.id = @n1[nv]
  let const.ie = @n2[gt]
  let const.ig = @n2[tk]
  let const.ih = @rt[i]
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2 3 4 5
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(a) eq const.ia[$k]) * (v(t) eq const.ib[$k]) * (@n1[fv] eq const.ic[$k]) * (@n1[nv] eq const.id[$k]) * (@n2[gt] eq const.ie[$k]) * (@n2[tk] eq const.ig[$k]) * (@rt[i] eq const.ih[$k]))
  end
  if not (const.hits eq 6)
    echo "ERROR: T, $solver: a ramp: $&const.hits of the 6 rows of the second plot have the numbers of a row of the run for a, t, fv, nv, gt, tk and the current of rt, expected 6"
    quit 1
  end

* --- S. two modules that switch a tie at 350 K
  source sched-switch.cir
  option $solver

* up
  unset infotimes_plot
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[1m 127] infotimes=[0.5m 1m 1.5m]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: S, $solver: the transient with a step up across 350 K left no plot"
    quit 1
  end
  let const.off = 1
  let const.off = time[length(time) - 1]
  if not (abs(const.off - 2m) < 1e-12)
    echo "ERROR: S, $solver: the transient with a step up across 350 K ended at $&const.off s, not at 2 ms"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: S, $solver: the transient with a step up across 350 K leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  shell rm -f infotimes-temp.tmp
  display > infotimes-temp.tmp
  set c1 = "`grep -c '@n' infotimes-temp.tmp`"
  set c2 = "`grep -c -F 'nh#flow(a,b)' infotimes-temp.tmp`"
  let const.nvals = -1
  let const.nvals = $c1 + 10 * $c2
  let const.rowsn = -1
  let const.rowsn = length(time) + length(nc#n) + length(i(nh#tie:a:b)) + length(i(nc#tie:a:n))
  if not (const.nvals eq 10 and const.rowsn eq 12)
    display
    echo "ERROR: S, $solver: up: the second plot has $&const.nvals vectors, the values of nh and nc counted once and the current of the source of nh ten fold, expected 10: no value and that current; its scale, the net n of nc and the currents of the two wires have $&const.rowsn rows together, expected 12"
    quit 1
  end
  let const.off = 1
  let const.off = abs(v(t)[0] - 27) + abs(v(t)[1] - 27) + abs(v(t)[2] - 127) + abs(v(b)[0] - 3) + abs(v(b)[1] - 3) + abs(v(b)[2] - 1.2) + abs(v(d)[0] - 1.5) + abs(v(d)[1] - 1.5) + abs(v(d)[2] - 1) + abs(nc#n[0] - 3) + abs(nc#n[1] - 3) + abs(nc#n[2] - 2) + abs(i(nh#tie:a:b)[0] - 2m) + abs(i(nh#tie:a:b)[1] - 2m) + abs(i(nh#tie:a:b)[2]) + abs(i(nc#tie:a:n)[0] - 1.5m) + abs(i(nc#tie:a:n)[1] - 1.5m) + abs(i(nc#tie:a:n)[2])
  if not (const.off < 1e-9)
    print all
    echo "ERROR: S, $solver: up: the rows at 0.5 and 1 ms are expected with the values of 27 degrees, v(b) = 3, v(d) = 1.5, n of nc at 3 V, 2 mA and 1.5 mA in the wires, and the row at 1.5 ms with those of 127 degrees, 1.2 V, 1 V, 2 V and no current (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(b)
  let const.ib = v(d)
  let const.ic = nc#n
  let const.id = i(nh#tie:a:b)
  let const.ie = i(vc)
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(b) eq const.ia[$k]) * (v(d) eq const.ib[$k]) * (nc#n eq const.ic[$k]) * (i(nh#tie:a:b) eq const.id[$k]) * (i(vc) eq const.ie[$k]))
  end
  if not (const.hits eq 3)
    echo "ERROR: S, $solver: up: $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for b, d, the net n of nc, the wire of nh and the current of vc, expected 3"
    quit 1
  end

* down, with the two modules named
  option temp=127
  unset infotimes_plot
  set before = "$curplot"
  tran 10u 2m param=temp param_vec=[1m 27] infotimes=[0.5m 1m 1.5m] infodevices=[nh nc]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: S, $solver: the transient with a step down across 350 K left no plot"
    quit 1
  end
  let const.off = 1
  let const.off = time[length(time) - 1]
  if not (abs(const.off - 2m) < 1e-12)
    echo "ERROR: S, $solver: the transient with a step down across 350 K ended at $&const.off s, not at 2 ms"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: S, $solver: the transient with a step down across 350 K leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  shell rm -f infotimes-temp.tmp
  display > infotimes-temp.tmp
  set c1 = "`grep -c '@' infotimes-temp.tmp`"
  let const.nvals = -1
  let const.nvals = $c1
  let const.rowsn = -1
  let const.rowsn = length(time) + length(nc#n) + length(i(nh#tie:a:b)) + length(i(nc#tie:a:n))
  if not (const.nvals eq 0 and const.rowsn eq 12)
    display
    echo "ERROR: S, $solver: down, with infodevices=[nh nc]: the second plot has $&const.nvals values of devices, expected none; its scale, the net n of nc and the currents of the two wires have $&const.rowsn rows together, expected 12"
    quit 1
  end
  let const.off = 1
  let const.off = abs(v(t)[0] - 127) + abs(v(t)[1] - 127) + abs(v(t)[2] - 27) + abs(v(b)[0] - 1.2) + abs(v(b)[1] - 1.2) + abs(v(b)[2] - 3) + abs(v(d)[0] - 1) + abs(v(d)[1] - 1) + abs(v(d)[2] - 1.5) + abs(nc#n[0] - 2) + abs(nc#n[1] - 2) + abs(nc#n[2] - 3) + abs(i(nh#tie:a:b)[0]) + abs(i(nh#tie:a:b)[1]) + abs(i(nh#tie:a:b)[2] - 2m) + abs(i(nc#tie:a:n)[0]) + abs(i(nc#tie:a:n)[1]) + abs(i(nc#tie:a:n)[2] - 1.5m)
  if not (const.off < 1e-9)
    print all
    echo "ERROR: S, $solver: down: the rows at 0.5 and 1 ms are expected with the values of 127 degrees, v(b) = 1.2, v(d) = 1, n of nc at 2 V and no current in the wires, and the row at 1.5 ms with those of 27 degrees, 3 V, 1.5 V, 3 V, 2 mA and 1.5 mA (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(b)
  let const.ib = v(d)
  let const.ic = nc#n
  let const.id = i(nh#tie:a:b)
  let const.ie = i(vc)
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(b) eq const.ia[$k]) * (v(d) eq const.ib[$k]) * (nc#n eq const.ic[$k]) * (i(nh#tie:a:b) eq const.id[$k]) * (i(vc) eq const.ie[$k]))
  end
  if not (const.hits eq 3)
    echo "ERROR: S, $solver: down: $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for b, d, the net n of nc, the wire of nh and the current of vc, expected 3"
    quit 1
  end

end

shell rm -f infotimes-temp.tmp
echo "INFO: under a schedule of the temperature a row of the plot has the values of the temperature in force, also across a temperature at which a module joins two nodes"
quit 0
