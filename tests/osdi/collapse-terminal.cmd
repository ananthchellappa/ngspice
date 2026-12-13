* A terminal among the nets of a tie: the nets are the node of the
* circuit that the terminal is connected to, or the reference node where
* the ties name that as well
*
* collapse_compact.osdi: see collapse-ref.cmd, and the head of collapse.va
* for what its modules have beside their ties. A terminal that is
* connected is a node of the circuit. A net of the module that is tied to
* it is that node. A terminal that is tied to another terminal or to the
* reference node stays the node of the circuit that it is, and the loader
* carries the tie out with a branch of 0 V between the two
* (collapse-open.cmd).
*
* collapse-terminal.cir has nine instances, each with a source of 1 V of
* its own at a. n1 to n4 have b at 0.25 V, from a source:
*   n1  V(n1, b) <+ 0; V(n1, n2) <+ 0;
*   n2  V(n1, n2) <+ 0; V(b, n2) <+ 0;
*   n3  V(n1, b) <+ 0; V(n2, b) <+ 0; V(n1, n2) <+ 0;
*       n1 and n2 are b and take 0.75 mA each, n3 is at 0.5 V with
*       0.5 mA, and 0.75 uA flows from a to b: 2.00075 mA from a and
*       1.50075 mA into b
*   n4  V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3, b) <+ 0;
*       the three nets are b: 2.25075 mA from a, of which the 1 mS at n3
*       takes 0.25 mA to the reference node, 2.00075 mA into b
* n5 and n6 have b behind 1 kOhm from 0.25 V, and no statement for b but
* the tie:
*   n5  V(n1, b) <+ 0; V(n1) <+ 0;
*   n6  V(n1) <+ 0; V(n1, b) <+ 0;
*       n1 is the reference node and takes 1 mA, n2 is left alone at 1 V,
*       n3 has its 0.5 mA: 1.5 mA from a. b is the reference node as
*       well, by a branch of the loader: 0 V, behind its 1 kOhm.
* n7 to n9 are one model with a third terminal, t:
*       V(t) <+ 0; V(t, n1) <+ 0;
*   n7  leaves t out: t is a net like n1, both are the reference node
*   n8  has t at the reference node of the circuit: the tie holds
*   n9  has t behind 1 kOhm from 0.25 V: t is the reference node by a
*       branch of the loader, 0 V, and its source gives 0.25 mA
*       In each n1 is the reference node and takes 1 mA, n2 is at 0.5 V
*       with 0.5 mA, and 1 uA flows to b: 1.501 mA from a.
*
* collapse-terminal.absent holds that nothing is printed about a tie.
*
* The test fails on a loader that takes a net that is the reference node
* already for a node like the others: n6 and n7 (see collapse-ref.cmd).
* It fails on one that leaves a net at the terminal where the ties name
* the reference node as well: n5 and n9 have their net n1 at 0.25 V
* behind 1 kOhm, and too little current. And it fails on one that
* leaves a terminal apart from the reference node that it is tied to: b
* of n5 and n6 and t of n9 are at 0.25 V on it. n1 to n4 and n8 are the
* controls.
*
* The circuit is solved with KLU and with Sparse. See collapse-ref.cmd
* for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1

foreach solver klu sparse
  source collapse-terminal.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end

* --- n1 and n2 are b, n3 is at 0.5 V
  foreach k 1 2 3
    let const.c = 1
    let const.c = 1k * abs(i(va{$k}) + 2.00075m) + 1k * abs(i(vb{$k}) - 1.50075m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n3) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(va$k) = -2.00075m, i(vb$k) = 1.50075m (off by $&const.c mA) and v(n{$k}#n3) = 0.5 (off by $&const.d)"
      quit 1
    end
  end

* --- n1, n2 and n3 are b
  let const.c = 1
  let const.c = 1k * abs(i(va4) + 2.25075m) + 1k * abs(i(vb4) - 2.00075m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: n4, $solver: expected i(va4) = -2.25075m and i(vb4) = 2.00075m (off by $&const.c mA)"
    quit 1
  end

* --- n1 and b are the reference node, n2 is left alone, n3 is at 0.5 V
  foreach k 5 6
    let const.c = 1
    let const.c = 1k * abs(i(va{$k}) + 1.5m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n2) - 1) + abs(v(n{$k}#n3) - 0.5) + abs(v(b{$k}))
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(va$k) = -1.5m (off by $&const.c mA), v(n{$k}#n2) = 1, v(n{$k}#n3) = 0.5 and v(b$k) = 0 (off by $&const.d)"
      quit 1
    end
  end

* --- n1 is the reference node, n2 is at 0.5 V, with t left out, at the
* --- reference node and behind a resistor
  foreach k 7 8 9
    let const.c = 1
    let const.c = 1k * abs(i(va{$k}) + 1.501m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n2) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(va$k) = -1.501m (off by $&const.c mA) and v(n{$k}#n2) = 0.5 (off by $&const.d)"
      quit 1
    end
  end

* --- t of n9 is the reference node, behind 1 kOhm from 0.25 V
  let const.c = 1
  let const.c = 1k * abs(i(vs9) + 0.25m)
  let const.d = 1
  let const.d = abs(v(t9))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n9, $solver: expected i(vs9) = -0.25m (off by $&const.c mA) and v(t9) = 0 (off by $&const.d)"
    quit 1
  end
  remcirc
end

echo "INFO: the nets that are tied to a terminal are its node, and those that are tied to the reference node as well are the reference node, as the terminal is, with KLU and with Sparse"
quit 0
