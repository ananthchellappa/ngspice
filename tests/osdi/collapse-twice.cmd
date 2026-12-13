* A tie between two nets that are one node already, or that are both the
* reference node, changes nothing
*
* collapse_compact.osdi: see collapse-ref.cmd, and the head of collapse.va
* for what its modules have beside their ties and how the current of the
* source follows from them.
*
* collapse-twice.cir has four instances, each with a source of 1 V of its
* own. The last pair of each says what the pairs before it say:
*   n1  V(n1) <+ 0; V(n2) <+ 0; V(n1, n2) <+ 0;          2.501 mA
*   n2  V(n1, n2) <+ 0, on two branches with a name      0.501 mA
*   n3  V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3, n1) <+ 0;  0.751 mA
*   n4  V(n1, n2) <+ 0; V(n1) <+ 0; V(n2) <+ 0;          2.501 mA
* n1 and n4: n1 and n2 are the reference node, 1 mA each, and n3 is at
* 0.5 V with 0.5 mA. n2: n1 and n2 are one node that nothing else is
* connected to, at 1 V with no current, and n3 has its 0.5 mA. n3: the
* three nets are one node, 3 mS from a and 1 mS to the reference node,
* at 0.75 V with 0.75 mA. 1 uA flows to b in each.
*
* The test fails on a loader that takes such a pair for a new one: it
* moves every node above the two down by one, which makes the next one
* a node with them, and counts one node too few for the instance, whose
* last net then has none. That loader has 3.001 mA for n1, n3 and n4 and
* 0.751 mA for n2, with no message.
*
* The circuit is solved with KLU and with Sparse. See collapse-ref.cmd
* for the checks. A group of nets that are one node has the name of its
* first net.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1

foreach solver klu sparse
  source collapse-twice.cir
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
  foreach k 1 4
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

* --- n1 and n2 are one node at 1 V, n3 is at 0.5 V
  let const.c = 1
  let const.c = 1k * abs(i(v2) + 0.501m)
  let const.d = 1
  let const.d = abs(v(n2#n1) - 1) + abs(v(n2#n3) - 0.5)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n2, $solver: expected i(v2) = -0.501m (off by $&const.c mA), v(n2#n1) = 1 and v(n2#n3) = 0.5 (off by $&const.d)"
    quit 1
  end

* --- n1, n2 and n3 are one node at 0.75 V
  let const.c = 1
  let const.c = 1k * abs(i(v3) + 0.751m)
  let const.d = 1
  let const.d = abs(v(n3#n1) - 0.75)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n3, $solver: expected i(v3) = -0.751m (off by $&const.c mA) and v(n3#n1) = 0.75 (off by $&const.d)"
    quit 1
  end
  remcirc
end

echo "INFO: a tie between nets that are one node already, or both the reference node, changes nothing, with KLU and with Sparse"
quit 0
