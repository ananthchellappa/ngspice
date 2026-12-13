* Ties under a parameter: each instance has the nodes that its own ties
* make of its nets, and has them anew when the parameter changes
*
* collapse_compact.osdi: see collapse-ref.cmd, and the head of collapse.va
* for what its modules have beside their ties and how the current of the
* source follows from them. Which ties of a module are on is the
* instance's to say when it is set up: a tie can stand under a parameter.
*
* collapse-param.cir has nine instances, each with a source of 1 V of its
* own, in one circuit:
*   n1, n2  V(n1) <+ 0; if (sw) V(n1, n2) <+ 0;        2.501 and 1.501 mA
*   n3, n4  if (sw) V(n1) <+ 0; V(n1, n2) <+ 0;        2.501 and 0.501 mA
*   n5, n6  V(n1, n2) <+ 0; V(n2, n3) <+ 0;
*           if (sw) V(n3, n1) <+ 0;                    0.751 and 0.751 mA
*   n7, n8, n9  as n1, sw being a parameter of the
*           instance, in one model                     2.501, 1.501, 2.501 mA
* The first of each has sw = 1, the second sw = 0, and n9 sw = 1 again.
* With both ties n1 and n2 are the reference node (1 mA each, 0.5 mA of
* n3, 1 uA). n2 and n8: n2 is left alone, at 1 V. n4: n1 and n2 are one
* node that nothing else is connected to, at 1 V. n5 and n6: the three
* nets are one node at 0.75 V, with the ring closed or open.
*
* Then sw is changed, with altermod for n1 and n2 and with alter for n7
* and n8, and the circuit is solved again: n1 and n7 have 1.501 mA, n2
* and n8 2.501 mA, and the others what they had.
*
* The test fails on a loader that takes a net that is the reference node
* already for a node like the others (n1, n3, n7, n9, and behind the
* change n2 and n8), and on one that takes a pair that says nothing new
* for a new one (n5): see collapse-ref.cmd and collapse-twice.cmd. Either
* counts one node too few for such an instance, and its last net is given
* a node from the list of the instance before it.
*
* The circuit is solved with KLU and with Sparse. See collapse-ref.cmd
* for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1

foreach solver klu sparse
  source collapse-param.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end

* --- both ties: n1 and n2 are the reference node, n3 is at 0.5 V
  foreach k 1 3 7 9
    let const.c = 1
    let const.c = 1k * abs(i(v{$k}) + 2.501m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n3) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(v$k) = -2.501m (off by $&const.c mA) and v(n{$k}#n3) = 0.5 (off by $&const.d)"
      quit 1
    end
  end

* --- the tie to the reference node alone: n2 is left alone, at 1 V
  foreach k 2 8
    let const.c = 1
    let const.c = 1k * abs(i(v{$k}) + 1.501m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n2) - 1) + abs(v(n{$k}#n3) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(v$k) = -1.501m (off by $&const.c mA), v(n{$k}#n2) = 1 and v(n{$k}#n3) = 0.5 (off by $&const.d)"
      quit 1
    end
  end

* --- the tie between the two nets alone: one node at 1 V
  let const.c = 1
  let const.c = 1k * abs(i(v4) + 0.501m)
  let const.d = 1
  let const.d = abs(v(n4#n1) - 1) + abs(v(n4#n3) - 0.5)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n4, $solver: expected i(v4) = -0.501m (off by $&const.c mA), v(n4#n1) = 1 and v(n4#n3) = 0.5 (off by $&const.d)"
    quit 1
  end

* --- the ring, closed and open: one node at 0.75 V
  foreach k 5 6
    let const.c = 1
    let const.c = 1k * abs(i(v{$k}) + 0.751m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n1) - 0.75)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(v$k) = -0.751m (off by $&const.c mA) and v(n{$k}#n1) = 0.75 (off by $&const.d)"
      quit 1
    end
  end

* --- the parameter changes: the next setup makes the nodes anew
  altermod mt1 sw = 0
  altermod mt0 sw = 1
  alter n7 sw = 0
  alter n8 sw = 1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis behind the change left no plot"
    quit 1
  end
  foreach k 2 3 8 9
    let const.c = 1
    let const.c = 1k * abs(i(v{$k}) + 2.501m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n3) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver, behind the change: expected i(v$k) = -2.501m (off by $&const.c mA) and v(n{$k}#n3) = 0.5 (off by $&const.d)"
      quit 1
    end
  end
  foreach k 1 7
    let const.c = 1
    let const.c = 1k * abs(i(v{$k}) + 1.501m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n2) - 1) + abs(v(n{$k}#n3) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver, behind the change: expected i(v$k) = -1.501m (off by $&const.c mA), v(n{$k}#n2) = 1 and v(n{$k}#n3) = 0.5 (off by $&const.d)"
      quit 1
    end
  end
  let const.c = 1
  let const.c = 1k * abs(i(v4) + 0.501m) + 1k * abs(i(v5) + 0.751m) + 1k * abs(i(v6) + 0.751m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: $solver, behind the change: expected i(v4) = -0.501m, i(v5) = i(v6) = -0.751m (off by $&const.c mA)"
    quit 1
  end
  remcirc
end

echo "INFO: each instance has the nodes that its own ties make, and has them anew when a parameter changes them, with KLU and with Sparse"
quit 0
