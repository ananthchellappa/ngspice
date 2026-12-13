* A net that is tied to the reference node and to another net: both are
* the reference node, wherever the tie to the reference node stands
*
* collapse_compact.osdi is collapse.va compiled without '-s'. Each of its
* modules is a list of ties, V(n1) <+ 0 and V(n1, n2) <+ 0, which the
* module hands to the simulator as pairs of nodes to be made one. The
* head of collapse.va says what the modules have beside their ties, 1 mS
* from the terminal a to each of the nets n1, n2 and n3 and 1 mS from n3
* to the reference node among it, and how the current of a source of 1 V
* at a follows from the ties.
*
* collapse-ref.cir has nine instances, each with a source of its own. In
* the first six the pair with the reference node stands in front of a
* pair that names one of its nets again:
*   n1  V(n1) <+ 0; V(n1, n2) <+ 0;                    2.501 mA
*   n2  V(n1) <+ 0; V(n2, n1) <+ 0;                    2.501 mA
*   n3  V(n2) <+ 0; V(n1, n2) <+ 0;                    2.501 mA
*   n4  V(n1) <+ 0; V(n1, n2) <+ 0; V(n2, n3) <+ 0;    3.501 mA
*   n5  V(n1, n2) <+ 0; V(n2) <+ 0; V(n2, n3) <+ 0;    3.501 mA
*   n6  V(n1, g) <+ 0; V(n1, n2) <+ 0; with ground g   2.501 mA
* n1 and n2 are the reference node and take 1 mA each, n3 is at 0.5 V and
* takes 0.5 mA, and 1 uA flows to b. In n4 and n5 n3 is the reference
* node as well, and a fourth net that no tie names is at 0.5 V. The last
* three are the controls, with the reference node in the last pair:
*   n7  V(n1, n2) <+ 0; V(n1) <+ 0;                    2.501 mA
*   n8  V(n2, n1) <+ 0; V(n1) <+ 0;                    2.501 mA
*   n9  V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3) <+ 0;    3.501 mA
*
* The test fails on a loader that takes the pairs one after the other and
* a net that is the reference node already for a node like the others:
* behind V(n1) <+ 0, the pair of V(n1, n2) <+ 0 makes n1 the node of n2
* again, and one node too few is counted for the instance, whose last net
* then has none. That loader has 1.001 mA for n1, n2 and n3, 1.751 mA for
* n4 and n5 and 0.501 mA for n6, with no message, and passes the
* controls. The pairs have to stand in the library in the order of the
* statements for that: README has the list.
*
* The circuit is solved with KLU and with Sparse. See transition-ramp.cmd
* for how this directory asserts, and unconn-op.cmd for the checks: the
* plot of an analysis is a new one, the sums that a check compares are
* seeded with 1, and a sum that is not a number fails it. A net that is
* the reference node has no vector: the potential that is checked is that
* of a net that is left, and where the nets are at other nodes than these
* its vector is not there and the check fails with the seed.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1

foreach solver klu sparse
  source collapse-ref.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end

* --- n1 and n2 are the reference node, n3 is at 0.5 V
  foreach k 1 2 3 6 7 8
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

* --- the net that is declared ground is an unknown of its own, at 0
  let const.c = 1
  let const.c = abs(v(n6#g))
  if not (const.c < 1e-9)
    print all
    echo "ERROR: n6, $solver: expected v(n6#g) = 0 (off by $&const.c)"
    quit 1
  end

* --- n1, n2 and n3 are the reference node, n4 is at 0.5 V
  foreach k 4 5 9
    let const.c = 1
    let const.c = 1k * abs(i(v{$k}) + 3.501m)
    let const.d = 1
    let const.d = abs(v(n{$k}#n4) - 0.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected i(v$k) = -3.501m (off by $&const.c mA) and v(n{$k}#n4) = 0.5 (off by $&const.d)"
      quit 1
    end
  end
  remcirc
end

echo "INFO: a net that is tied to the reference node and to another net is the reference node with it, in every order of the ties, with KLU and with Sparse"
quit 0
