* which values of Verilog-A instances the second plot of a transient with a list of times has
*
* A transient with a list of times, infotimes=[...], keeps the values of
* the circuit and of its devices at each time that it reaches as one row
* of the plot 'Infotimes Snapshot' (doc/claude/specs/tran-infotimes.md,
* sections 5.3 and 5.15). The values of a device are those that 'show'
* prints for it and that the device only gives, each one real or integer
* number. For an instance of a Verilog-A module these are its output
* variables of the types real and integer. An output variable that is a
* text is none. Its parameters can be set and are not in the plot,
* whatever their kind, and a parameter of the model is no value of an
* instance. The nets that a module has inside are nodes of the circuit,
* and are in the plot as in the plot of a run in which nothing is saved.
*
* infotimes-values.cir has six modules of three libraries that are
* committed. infovals_compact.osdi: iv_meter with two real output
* variables, vab, which follows the nodes, and gt; two integers, bin,
* which follows the nodes, and tk; a text, kind; and the net n inside.
* iv_inner with the output variable vbase and a net inside that is named
* base. pkept_compact.osdi: three instances of pk_chain, one of them in
* a subcircuit, with the output variables fv and nv; pk_int with iv and
* gv beside an integer parameter of the instance; pk_plain with
* parameters and no output variable. vecparam_hs.osdi: vecparam, the
* same with an array and an integer as parameters.
*
* With KLU and with Sparse, the transient with the list 3, 10 and 25 ns
* and every output variable that is a number saved:
*   - the plot of the list has three rows and 13 values of Verilog-A
*     instances: four of nm, one of nb and the two output variables of
*     n1, n2, ni and n.x1.nx. No parameter, no text, and nothing of np
*     and nsa;
*   - the net n of nm is a vector of the plot, and the net base of nb is
*     none, as in the plot of the run;
*   - 'show' behind the run prints the two output variables of n1, and
*     the text of nm;
*   - the output variables are what the parameters make them, another
*     number in each instance of the one module; vab of nm is the
*     voltage of g, bin is that voltage in steps of 0.25 V, 0, 1 and 2
*     in the three rows, and tk is 300; vbase of nb is half the voltage
*     of h;
*   - in each row the nodes a, e and g, the net n of nm and the 13
*     values have the number of the row of the run at that time, bit for
*     bit.
* With two threads, every module divided among them, the plot has the
* same numbers, bit for bit.
*
* The names of infodevices (section 5.12 there), on the last circuit:
*   - the name that the circuit gives the instance of the subcircuit,
*     n.x1.nx, and a pattern in capitals, N.X1.*, each give the plot its
*     two values and no other;
*   - np and nsa, which have no value in the plot, are named: the plot
*     has no value of a device, and no warning comes. Beside a name that
*     no device has the one warning names that one alone
*     (infotimes-values.once, infotimes-values.absent).
*
* It fails on a ngspice whose plot has no value of a Verilog-A instance
* or has its parameters too, on one that reads an integer as a real
* number, on one that asks a device for its values at the first row
* alone, and on one that does not look at an instance without a value
* when it holds the names against the circuit.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set noinit
set norefvalue
osdi infovals_compact.osdi
osdi pkept_compact.osdi
osdi vecparam_hs.osdi

* defined with values that fail
let rows = -1
let rowsn = -1
let nvals = -1
let nshow = -1
let ninner = -1
let off = 1
let hits = -1
let diff = 1
let it = vector(4)
let ia = vector(4)
let ie = vector(4)
let q1 = vector(4)
let q2 = vector(4)
let q3 = vector(4)
let q4 = vector(4)
let q5 = vector(4)
let q6 = vector(4)
let q7 = vector(4)
let q8 = vector(4)
let ig = vector(4)
let im = vector(4)
let m1 = vector(4)
let m2 = vector(4)
let m3 = vector(4)
let m4 = vector(4)
let m5 = vector(4)

foreach solver klu sparse

  source infotimes-values.cir
  option $solver
  save all @nm[vab] @nm[gt] @nm[bin] @nm[tk] @nb[vbase] @n1[fv] @n1[nv] @n2[fv] @n2[nv] @ni[iv] @ni[gv] @n.x1.nx[fv] @n.x1.nx[nv]
  unset infotimes_plot
  set before = "$curplot"
  tran 1n 100n infotimes=[3n 10n 25n]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the transient with the list left no plot"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: $solver: the transient with the list leaves no variable infotimes_plot"
    quit 1
  end

* what 'show' prints behind the run: the two output variables of n1, and
* the text of nm
  shell rm -f infotimes-values.tmp
  show n1 > infotimes-values.tmp
  set c1 = "`grep -c -E '^ +(fv|nv) ' infotimes-values.tmp`"
  shell rm -f infotimes-values.tmp
  show nm > infotimes-values.tmp
  set c2 = "`grep -c -E '^ +kind +meter' infotimes-values.tmp`"
  let const.nshow = -1
  let const.nshow = $c1 + 10 * $c2
  if not (const.nshow eq 12)
    echo "ERROR: $solver: 'show n1' behind the run has lines for fv and nv, and 'show nm' ten fold a line for the text kind: $&const.nshow together, expected 12, two and one"
    quit 1
  end

* the vectors of the plot
  setplot $infotimes_plot
  shell rm -f infotimes-values.tmp
  display > infotimes-values.tmp
  set c1 = "`grep -c '@n' infotimes-values.tmp`"
  let const.nvals = -1
  let const.nvals = $c1
  let const.rows = -1
  let const.rows = length(time)
  let const.rowsn = -1
  let const.rowsn = length(@nm[vab]) + length(@nm[gt]) + length(@nm[bin]) + length(@nm[tk]) + length(@nb[vbase]) + length(@n1[fv]) + length(@n1[nv]) + length(@n2[fv]) + length(@n2[nv]) + length(@ni[iv]) + length(@ni[gv]) + length(@n.x1.nx[fv]) + length(@n.x1.nx[nv])
  if not (const.rows eq 3 and const.nvals eq 13 and const.rowsn eq 39)
    display
    echo "ERROR: $solver: the second plot has $&const.rows rows and $&const.nvals values of Verilog-A instances, and the output variables of nm, nb, n1, n2, ni and n.x1.nx that are numbers have $&const.rowsn rows together; expected 3, 13 and 39: the output variables, no parameter, no text, and nothing of np and nsa"
    quit 1
  end

* the nets inside the modules: n of nm is a vector, base of nb is none
  set c1 = "`grep -c 'nm#n ' infotimes-values.tmp`"
  set c2 = "`grep -c 'nb#' infotimes-values.tmp`"
  let const.ninner = -1
  let const.ninner = $c1 + 10 * $c2 + 100 * length(nm#n)
  if not (const.ninner eq 301)
    display
    echo "ERROR: $solver: the second plot has the net n of nm once and a net of nb ten fold, with the rows of the first a hundred fold: $&const.ninner together, expected 301: n with three rows, and no net of nb"
    quit 1
  end

* the numbers of nm and nb: vab is the voltage of g, 0, 0.327 and 0.631 V,
* bin that voltage in steps of 0.25 V, gt 1 mS and tk 300 K; vbase is half
* the voltage of h
  let const.off = 1
  let const.off = vecmax(abs(@nm[vab] - v(g))) + abs(v(g)[0]) + abs(v(g)[1] - 0.327) / 1e6 + abs(v(g)[2] - 0.631) / 1e6 + vecmax(abs(@nm[bin] - floor(4 * @nm[vab]))) + abs(@nm[bin][0]) + abs(@nm[bin][1] - 1) + abs(@nm[bin][2] - 2) + vecmax(abs(@nm[gt] - 1m)) + vecmax(abs(@nm[tk] - 300)) + vecmax(abs(@nb[vbase] - v(h) / 2)) + abs(@nb[vbase][1] - 1 / 3) + vecmax(abs(nm#n - v(g) / 2))
  if not (const.off < 1e-9)
    print v(g) @nm[vab] @nm[bin] @nm[gt] @nm[tk] v(h) @nb[vbase] nm#n
    echo "ERROR: $solver: expected of nm in the rows at 3, 10 and 25 ns: vab the voltage of g, 0, 0.327 and 0.631 V within 1 mV, bin 0, 1 and 2, gt 1 mS, tk 300, its net n at half of g; of nb: vbase half the voltage of h, a third of a volt at 10 ns (off by $&const.off together, the three voltages counted a millionth)"
    quit 1
  end

* the numbers: fv = 2 * w and nv = 6 * w of each instance of pk_chain,
* iv = 2 * nf and gv = nf of ni
  let const.off = 1
  let const.off = vecmax(abs(@n1[fv] - 0.02)) + vecmax(abs(@n1[nv] - 0.06)) + vecmax(abs(@n2[fv] - 0.04)) + vecmax(abs(@n2[nv] - 0.12)) + vecmax(abs(@ni[iv] - 4)) + vecmax(abs(@ni[gv] - 2)) + vecmax(abs(@n.x1.nx[fv] - 0.06)) + vecmax(abs(@n.x1.nx[nv] - 0.18))
  if not (const.off < 1e-12)
    print @n1[fv] @n1[nv] @n2[fv] @n2[nv] @ni[iv] @ni[gv] @n.x1.nx[fv] @n.x1.nx[nv]
    echo "ERROR: $solver: the output variables are $&const.off away from 0.02 and 0.06 (n1), 0.04 and 0.12 (n2), 4 and 2 (ni), 0.06 and 0.18 (n.x1.nx) together, expected less than 1e-12"
    quit 1
  end

* each row against the row of the run at that time
  let const.it = time
  let const.ia = v(a)
  let const.ie = v(e)
  let const.q1 = @n1[fv]
  let const.q2 = @n1[nv]
  let const.q3 = @n2[fv]
  let const.q4 = @n2[nv]
  let const.q5 = @ni[iv]
  let const.q6 = @ni[gv]
  let const.q7 = @n.x1.nx[fv]
  let const.q8 = @n.x1.nx[nv]
  let const.ig = v(g)
  let const.im = nm#n
  let const.m1 = @nm[vab]
  let const.m2 = @nm[gt]
  let const.m3 = @nm[bin]
  let const.m4 = @nm[tk]
  let const.m5 = @nb[vbase]
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(a) eq const.ia[$k]) * (v(e) eq const.ie[$k]) * (v(g) eq const.ig[$k]) * (nm#n eq const.im[$k]) * (@nm[vab] eq const.m1[$k]) * (@nm[gt] eq const.m2[$k]) * (@nm[bin] eq const.m3[$k]) * (@nm[tk] eq const.m4[$k]) * (@nb[vbase] eq const.m5[$k]) * (@n1[fv] eq const.q1[$k]) * (@n1[nv] eq const.q2[$k]) * (@n2[fv] eq const.q3[$k]) * (@n2[nv] eq const.q4[$k]) * (@ni[iv] eq const.q5[$k]) * (@ni[gv] eq const.q6[$k]) * (@n.x1.nx[fv] eq const.q7[$k]) * (@n.x1.nx[nv] eq const.q8[$k]))
  end
  if not (const.hits eq 3)
    echo "ERROR: $solver: $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for a, e, g, the net n of nm and the 13 output variables, expected 3"
    quit 1
  end

* two threads, every module divided among them
  set num_threads = 2
  set osdi_threads_from = 1
  unset infotimes_plot
  tran 1n 100n infotimes=[3n 10n 25n]
  set num_threads = 1
  unset osdi_threads_from
  if $?infotimes_plot
    setplot $infotimes_plot
  else
    echo "ERROR: $solver: the transient on two threads leaves no variable infotimes_plot"
    quit 1
  end
  let const.rows = -1
  let const.rows = length(time)
  let const.diff = 1
  let const.diff = vecmax(abs(time - const.it)) + vecmax(abs(v(a) - const.ia)) + vecmax(abs(v(e) - const.ie)) + vecmax(abs(v(g) - const.ig)) + vecmax(abs(nm#n - const.im)) + vecmax(abs(@nm[vab] - const.m1)) + vecmax(abs(@nm[gt] - const.m2)) + vecmax(abs(@nm[bin] - const.m3)) + vecmax(abs(@nm[tk] - const.m4)) + vecmax(abs(@nb[vbase] - const.m5)) + vecmax(abs(@n1[fv] - const.q1)) + vecmax(abs(@n1[nv] - const.q2)) + vecmax(abs(@n2[fv] - const.q3)) + vecmax(abs(@n2[nv] - const.q4)) + vecmax(abs(@ni[iv] - const.q5)) + vecmax(abs(@ni[gv] - const.q6)) + vecmax(abs(@n.x1.nx[fv] - const.q7)) + vecmax(abs(@n.x1.nx[nv] - const.q8))
  if not (const.rows eq 3 and const.diff eq 0)
    echo "ERROR: $solver: on two threads the second plot has $&const.rows rows, and its time, a, e, g, the net n of nm and the 13 output variables are $&const.diff away from those of one thread together; expected 3 rows and no difference"
    quit 1
  end

end

* --- the names of infodevices, on the circuit of the last round
* the name that the circuit has for the instance in the subcircuit
unset infotimes_plot
tran 1n 100n infotimes=[3n 10n 25n] infodevices=[n.x1.nx]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: the transient with infodevices=[n.x1.nx] leaves no variable infotimes_plot"
  quit 1
end
shell rm -f infotimes-values.tmp
display > infotimes-values.tmp
set c1 = "`grep -c '@' infotimes-values.tmp`"
let const.nvals = -1
let const.nvals = $c1
let const.rowsn = -1
let const.rowsn = length(time) + length(@n.x1.nx[fv]) + length(@n.x1.nx[nv])
let const.diff = 1
let const.diff = vecmax(abs(@n.x1.nx[fv] - const.q7)) + vecmax(abs(@n.x1.nx[nv] - const.q8)) + vecmax(abs(v(a) - const.ia))
if not (const.nvals eq 2 and const.rowsn eq 9 and const.diff eq 0)
  display
  echo "ERROR: with infodevices=[n.x1.nx] the plot has $&const.nvals values of devices, the scale and the two output variables of n.x1.nx have $&const.rowsn rows together, and these and the node a are $&const.diff away from the plot without the word; expected 2, 9 and no difference"
  quit 1
end

* a pattern, in capitals
unset infotimes_plot
tran 1n 100n infotimes=[3n 10n 25n] infodevices=[N.X1.*]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: the transient with infodevices=[N.X1.*] leaves no variable infotimes_plot"
  quit 1
end
shell rm -f infotimes-values.tmp
display > infotimes-values.tmp
set c1 = "`grep -c '@' infotimes-values.tmp`"
let const.nvals = -1
let const.nvals = $c1
let const.rowsn = -1
let const.rowsn = length(time) + length(@n.x1.nx[fv]) + length(@n.x1.nx[nv])
let const.diff = 1
let const.diff = vecmax(abs(@n.x1.nx[fv] - const.q7)) + vecmax(abs(@n.x1.nx[nv] - const.q8))
if not (const.nvals eq 2 and const.rowsn eq 9 and const.diff eq 0)
  display
  echo "ERROR: with infodevices=[N.X1.*] the plot has $&const.nvals values of devices, the scale and the two output variables of n.x1.nx have $&const.rowsn rows together, and these are $&const.diff away from the plot without the word; expected 2, 9 and no difference"
  quit 1
end

* two instances that have no value in the plot: no value, and no warning
unset infotimes_plot
tran 1n 100n infotimes=[3n 10n 25n] infodevices=[np nsa]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: the transient with infodevices=[np nsa] leaves no variable infotimes_plot"
  quit 1
end
shell rm -f infotimes-values.tmp
display > infotimes-values.tmp
set c1 = "`grep -c '@' infotimes-values.tmp`"
let const.nvals = -1
let const.nvals = $c1
let const.rows = -1
let const.rows = length(time)
let const.diff = 1
let const.diff = vecmax(abs(v(a) - const.ia)) + vecmax(abs(v(e) - const.ie))
if not (const.nvals eq 0 and const.rows eq 3 and const.diff eq 0)
  display
  echo "ERROR: with infodevices=[np nsa] the plot has $&const.nvals values of devices and $&const.rows rows, and the nodes a and e are $&const.diff away from the plot without the word; expected none, 3 and no difference"
  quit 1
end

* one of them beside a name that no device has: the warning of the .once file
unset infotimes_plot
tran 1n 100n infotimes=[3n 10n 25n] infodevices=[np zz9]
if $?infotimes_plot
  setplot $infotimes_plot
else
  echo "ERROR: the transient with infodevices=[np zz9] leaves no variable infotimes_plot"
  quit 1
end
let const.rows = -1
let const.rows = length(time)
if not (const.rows eq 3)
  echo "ERROR: with infodevices=[np zz9] the plot has $&const.rows rows, expected 3"
  quit 1
end

shell rm -f infotimes-values.tmp
echo "INFO: the plot of a list of times has the output variables of Verilog-A instances and none of their parameters"
quit 0
