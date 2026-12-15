* tests/osdi: a sweep of the temperature across the point at which a module switches a tie
*
* A module can join two of its nodes under a condition on $temperature:
* tie_hot of tieres.va has a wire between its terminals a and b up to
* 350 K, and col_temp of coltemp.va has its inner net n at its terminal a
* up to 350 K. A sweep of the temperature is one setup of the circuit, and
* every point of it has to be the circuit that the module is at that
* temperature: the values below are those of an analysis at each
* temperature alone. No warning is printed, see sweep-switch.absent.
*
* tieres_cur.osdi is the library of this fork's compiler and
* coltemp_up.osdi that of OpenVAF-Reloaded v24.0.2mob, see README.
* swtable_cur.osdi, of the fork's compiler too, has two modules that keep
* the samples of a $table_model() in the instance, see part U.
*
* Every part runs with KLU and with Sparse. A part starts without a plot
* (destroy all), so that a sweep which did not run leaves no value behind
* and the check of its values fails.

set prompt = ""
set num_threads = 1
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
osdi swtable_cur.osdi
let c = 1
let ran = 0

foreach solver klu sparse

* A. tie_hot, set up at 27 degrees with the wire and swept up: 3 V at b,
* then 1.2 V. The current that the module reads is 1 mA and 1.2 mA, and
* c has twice that. The current of the wire is 2 mA, and 0 without it.

  destroy all
  source tie-source-hot.cir
  option $solver
  dc temp 27 127 100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: A, tie_hot, $solver: dc temp 27 127 100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (3)) + abs(v(b)[1] - (1.2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: dc temp 27 127 100: expected v(b) = 3 at 27 degrees and 1.2 at 127 (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vc)[0] - (-2m)) + abs(i(vc)[1] - (-2.4m))
  if not (const.c < 1e-12)
    print all
    echo "ERROR: A, tie_hot, $solver: dc temp 27 127 100: expected i(vc) = -2 mA at 27 degrees and -2.4 mA at 127 (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(nh#tie:a:b)[0] - (2m)) + abs(i(nh#tie:a:b)[1] - (0))
  if not (const.c < 1e-12)
    print all
    echo "ERROR: A, tie_hot, $solver: dc temp 27 127 100: expected 2 mA in the wire at 27 degrees and none at 127 (off by $&const.c)"
    quit 1
  end
  remcirc

* B. The same module, set up at 127 degrees without the wire and swept
* down: 1.2 V, then 3 V.

  destroy all
  source tie-source-hot.cir
  option $solver
  option temp=127
  dc temp 127 27 -100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: B, tie_hot from 127 degrees, $solver: dc temp 127 27 -100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (1.2)) + abs(v(b)[1] - (3))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, tie_hot from 127 degrees, $solver: dc temp 127 27 -100: expected v(b) = 1.2 at 127 degrees and 3 at 27 (off by $&const.c)"
    quit 1
  end
  remcirc

* C. Set up at 17 degrees and swept over three points: 77 degrees is
* 350.15 K, above the point at which the wire goes.

  destroy all
  source tie-source-hot.cir
  option $solver
  option temp=17
  dc temp 27 127 50
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: C, tie_hot from 17 degrees, $solver: dc temp 27 127 50 has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (3)) + abs(v(b)[1] - (1.2)) + abs(v(b)[2] - (1.2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, tie_hot from 17 degrees, $solver: dc temp 27 127 50: expected v(b) = 3 at 27 degrees and 1.2 at 77 and at 127 (off by $&const.c)"
    quit 1
  end
  remcirc

* D. col_temp, whose inner net n is at a up to 350 K and has 1 kOhm to a
* above: 1.5 V at b, then 1 V, with n at 3 V and at 2 V. The sweep down
* from 127 degrees has 1 V, then 1.5 V.

  destroy all
  source collapse-temp.cir
  option $solver
  dc temp 27 127 100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: D, col_temp, $solver: dc temp 27 127 100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (1.5)) + abs(v(b)[1] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, col_temp, $solver: dc temp 27 127 100: expected v(b) = 1.5 at 27 degrees and 1 at 127 (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nc#n[0] - (3)) + abs(nc#n[1] - (2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, col_temp, $solver: dc temp 27 127 100: expected n at 3 V at 27 degrees and at 2 V at 127 (off by $&const.c)"
    quit 1
  end

* H. An analysis behind the sweep is a setup of its own, at one
* temperature: 1.5 V at b, and n is one node with a again and has no
* value of its own.

  destroy all
  op
  let const.c = 1
  let const.c = abs(v(b) - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: H, col_temp, $solver: expected v(b) = 1.5 in an operating point behind the sweep (off by $&const.c)"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(nc#n)
  if not (const.ran < 0.5)
    print all
    echo "ERROR: H, col_temp, $solver: the operating point behind the sweep has n as a node of its own"
    quit 1
  end
  remcirc

  destroy all
  source collapse-temp.cir
  option $solver
  option temp=127
  dc temp 127 27 -100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: D, col_temp from 127 degrees, $solver: dc temp 127 27 -100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (1)) + abs(v(b)[1] - (1.5))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, col_temp from 127 degrees, $solver: dc temp 127 27 -100: expected v(b) = 1 at 127 degrees and 1.5 at 27 (off by $&const.c)"
    quit 1
  end
  remcirc

* E. Two instances with the same wire: one branch of 0 V between a and b
* at 27 degrees, not a loop of two. 3 V at b, then 24/11 V. The wire has
* the 3 mA of rb less the 1 mA of each module, in one of the instances,
* and the other has none.

  destroy all
  source sweep-switch-par.cir
  option $solver
  dc temp 27 127 100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: E, two tie_hot between the same nodes, $solver: dc temp 27 127 100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (3)) + abs(v(b)[1] - (24/11))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, two tie_hot between the same nodes, $solver: dc temp 27 127 100: expected v(b) = 3 at 27 degrees and 24/11 at 127 (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(nh1#tie:a:b)[0] + i(nh2#tie:a:b)[0] - 1m) + 1k * abs(i(nh1#tie:a:b)[0] * i(nh2#tie:a:b)[0])
  if not (const.c < 1e-12)
    print all
    echo "ERROR: E, two tie_hot between the same nodes, $solver: expected 1 mA in the wire of one instance at 27 degrees and none in the other (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(nh1#tie:a:b)[1]) + abs(i(nh2#tie:a:b)[1])
  if not (const.c < 1e-12)
    print all
    echo "ERROR: E, two tie_hot between the same nodes, $solver: expected no current in either wire at 127 degrees (off by $&const.c)"
    quit 1
  end
  remcirc

* F. One instance keeps its wire, with a temperature of its own, and the
* other follows the sweep: 3 V at b at both points.

  destroy all
  source sweep-switch-fix.cir
  option $solver
  dc temp 27 127 100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: F, tie_hot beside one at 27 degrees, $solver: dc temp 27 127 100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (3)) + abs(v(b)[1] - (3))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: F, tie_hot beside one at 27 degrees, $solver: dc temp 27 127 100: expected v(b) = 3 at both points (off by $&const.c)"
    quit 1
  end
  remcirc

* G. The wire leads to the reference node: 0 V at a, then 1.8 V.

  destroy all
  source sweep-switch-ref.cir
  option $solver
  dc temp 27 127 100
  let const.ran = 0
  let const.ran = length(v(a))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: G, tie_hot to the reference node, $solver: dc temp 27 127 100 has $&const.ran points, expected 2"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a)[0] - (0)) + abs(v(a)[1] - (1.8))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: G, tie_hot to the reference node, $solver: dc temp 27 127 100: expected v(a) = 0 at 27 degrees and 1.8 at 127 (off by $&const.c)"
    quit 1
  end
  remcirc

* N. A sweep of the source inside the sweep of the temperature, and the
* other way round. With 2 V and 3 V at a, b is at these up to 350 K and
* at 1.1 V and 1.2 V above.

  destroy all
  source tie-source-hot.cir
  option $solver
  dc va 2 3 1 temp 27 127 100
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 4) < 0.5)
    print all
    echo "ERROR: N, tie_hot, the source inside, $solver: dc va 2 3 1 temp 27 127 100 has $&const.ran points, expected 4"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (2)) + abs(v(b)[1] - (3)) + abs(v(b)[2] - (1.1)) + abs(v(b)[3] - (1.2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: N, tie_hot, the source inside, $solver: dc va 2 3 1 temp 27 127 100: expected v(b) = 2, 3 at 27 degrees and 1.1, 1.2 at 127 (off by $&const.c)"
    quit 1
  end
  remcirc

  destroy all
  source tie-source-hot.cir
  option $solver
  dc temp 27 127 100 va 2 3 1
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 4) < 0.5)
    print all
    echo "ERROR: N, tie_hot, the temperature inside, $solver: dc temp 27 127 100 va 2 3 1 has $&const.ran points, expected 4"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - (2)) + abs(v(b)[1] - (1.1)) + abs(v(b)[2] - (3)) + abs(v(b)[3] - (1.2))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: N, tie_hot, the temperature inside, $solver: dc temp 27 127 100 va 2 3 1: expected v(b) = 2, 1.1 with 2 V at a and 3, 1.2 with 3 V (off by $&const.c)"
    quit 1
  end
  remcirc

* P. A nodeset, whose entry of the matrix is taken behind the setup: the
* one of the setup that the sweep makes for itself.

  destroy all
  source sweep-switch-ns.cir
  option $solver
  dc temp 27 127 100
  let const.c = 1
  let const.c = abs(v(b)[0] - 3) + abs(v(b)[1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: P, tie_hot with a nodeset, $solver: expected v(b) = 3 at 27 degrees and 1.2 at 127 (off by $&const.c)"
    quit 1
  end
  remcirc

* T. Two sweeps in one run, see sweep-switch-twice.cir. The second finds
* a tie of nh2 to switch, and the setup that it makes keeps the one of
* nh1, which the first has found: 3 V at b1 and at b2 at 27 degrees and
* 1.2 V at both at 147. The plot is the one of the sweep that ran last.
* Of the sweep to 127 degrees it would have 3 V at b2 at both points: the
* test is written for the order in which ngspice runs the two.

  destroy all
  source sweep-switch-twice.cir
  option $solver
  run
  let const.c = 1
  let const.c = abs(v(b1)[0] - 3) + abs(v(b1)[1] - 1.2) + abs(v(b2)[0] - 3) + abs(v(b2)[1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: T, two sweeps in one run, $solver: expected v(b1) = v(b2) = 3 at 27 degrees and 1.2 at 147, in the sweep that ran last (off by $&const.c)"
    quit 1
  end
  remcirc

* R. A sweep and a transient in one run, which is one setup. The sweep
* puts the temperature back, and the transient behind it has the circuit
* of that temperature: 3 V at b at 27 degrees, and 1.2 V at 127.

  destroy all
  source sweep-switch-run.cir
  option $solver
  run
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3) + abs(time[length(time) - 1] - 2u)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: R, tie_hot at 27 degrees, $solver: expected 3 V at b at the end of the transient behind the sweep (off by $&const.c)"
    quit 1
  end
  remcirc

  destroy all
  source sweep-switch-run.cir
  option $solver
  option temp=127
  run
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.2) + abs(time[length(time) - 1] - 2u)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: R, tie_hot at 127 degrees, $solver: expected 1.2 V at b at the end of the transient behind the sweep (off by $&const.c)"
    quit 1
  end
  remcirc

* S. A sweep and a noise analysis in one run: the matrix of the
* small-signal analyses has the wire at 27 degrees, and b has no noise,
* and has none of it at 127 degrees, where b has that of rb.

  destroy all
  source sweep-switch-noise.cir
  option $solver
  run
  let const.c = 1
  let const.c = abs(onoise_total)
  if not (const.c < 1e-12)
    print all
    echo "ERROR: S, tie_hot at 27 degrees, $solver: expected no noise at b behind the sweep, with b at a (it is $&const.c)"
    quit 1
  end
  remcirc

  destroy all
  source sweep-switch-noise.cir
  option $solver
  option temp=127
  run
  let const.c = 0
  let const.c = abs(onoise_total)
  if not (const.c > 1e-8)
    print all
    echo "ERROR: S, tie_hot at 127 degrees, $solver: expected the noise of rb at b behind the sweep, 0.13 uV (it is $&const.c)"
    quit 1
  end
  if not (const.c < 1e-6)
    print all
    echo "ERROR: S, tie_hot at 127 degrees, $solver: expected the noise of rb at b behind the sweep, 0.13 uV (it is $&const.c)"
    quit 1
  end
  remcirc

* U. A tie that the temperature switches in front of a table whose
* samples the instance keeps: those of sw_ttab are written at each setup,
* of the temperature, and those of sw_itab at the initial step. The sweep
* asks both modules ahead what they join at each of its temperatures, and
* that has to leave every point the samples it would have in an analysis
* alone: up, down, in an analysis at 127 and at 27 degrees behind the
* sweeps, and in a sweep behind those.

  destroy all
  source sweep-switch-table.cir
  option $solver
  destroy all
  dc temp 27 127 50
  let const.ran = 0
  let const.ran = length(i(vt))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: U, the two tables, $solver: dc temp 27 127 50 has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt)[0] - (1.50075))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, sw_ttab, $solver: dc temp 27 127 50: expected 1.50075 A at 27 degrees, 0.5 V on the table with the wire (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt)[1] - ((0.5 - 0.5 / 3502.5) / 1000)) + abs(i(vt)[2] - ((0.5 - 0.5 / 4002.5) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, sw_ttab, $solver: dc temp 27 127 50: expected 0.499857 mA at 77 degrees and 0.499875 mA at 127, the 1 kOhm in front of the table of each temperature (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vi)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, sw_itab, $solver: dc temp 27 127 50: expected 1 A at 27 degrees, 0.5 V on the table with the wire (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vi)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vi)[2] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, sw_itab, $solver: dc temp 27 127 50: expected 0.499750 mA at 77 and at 127 degrees, the 1 kOhm in front of the table of the initial step (off by $&const.c)"
    quit 1
  end

  destroy all
  dc temp 127 27 -50
  let const.ran = 0
  let const.ran = length(i(vt))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: U, the two tables, $solver: dc temp 127 27 -50 has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt)[2] - (1.50075))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, sw_ttab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 1.50075 A at 27 degrees, 0.5 V on the table with the wire (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt)[1] - ((0.5 - 0.5 / 3502.5) / 1000)) + abs(i(vt)[0] - ((0.5 - 0.5 / 4002.5) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, sw_ttab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 0.499857 mA at 77 degrees and 0.499875 mA at 127, the 1 kOhm in front of the table of each temperature (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vi)[2] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, sw_itab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 1 A at 27 degrees, 0.5 V on the table with the wire (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vi)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vi)[0] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, sw_itab, $solver: dc temp 127 27 -50, behind the sweep upwards: expected 0.499750 mA at 77 and at 127 degrees, the 1 kOhm in front of the table of the initial step (off by $&const.c)"
    quit 1
  end

  destroy all
  option temp=127
  op
  let const.c = 1
  let const.c = abs(i(vt) - ((0.5 - 0.5 / 4002.5) / 1000)) + abs(i(vi) - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, the two tables, $solver: op at 127 degrees behind the sweeps: expected 0.499875 mA and 0.499750 mA (off by $&const.c)"
    quit 1
  end

  destroy all
  option temp=27
  op
  let const.c = 1
  let const.c = abs(i(vt) - (1.50075)) + abs(i(vi) - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, the two tables, $solver: op at 27 degrees behind the one at 127: expected 1.50075 A and 1 A (off by $&const.c)"
    quit 1
  end

  destroy all
  dc temp 27 127 50
  let const.ran = 0
  let const.ran = length(i(vt))
  if not (abs(const.ran - 3) < 0.5)
    print all
    echo "ERROR: U, the two tables, $solver: dc temp 27 127 50 has $&const.ran points, expected 3"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt)[0] - (1.50075))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, sw_ttab, $solver: dc temp 27 127 50, behind the two analyses: expected 1.50075 A at 27 degrees, 0.5 V on the table with the wire (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vt)[1] - ((0.5 - 0.5 / 3502.5) / 1000)) + abs(i(vt)[2] - ((0.5 - 0.5 / 4002.5) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, sw_ttab, $solver: dc temp 27 127 50, behind the two analyses: expected 0.499857 mA at 77 degrees and 0.499875 mA at 127, the 1 kOhm in front of the table of each temperature (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vi)[0] - (1))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: U, sw_itab, $solver: dc temp 27 127 50, behind the two analyses: expected 1 A at 27 degrees, 0.5 V on the table with the wire (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vi)[1] - ((0.5 - 0.5 / 2001) / 1000)) + abs(i(vi)[2] - ((0.5 - 0.5 / 2001) / 1000))
  if not (const.c < 1e-11)
    print all
    echo "ERROR: U, sw_itab, $solver: dc temp 27 127 50, behind the two analyses: expected 0.499750 mA at 77 and at 127 degrees, the 1 kOhm in front of the table of the initial step (off by $&const.c)"
    quit 1
  end
  remcirc

end

quit 0
