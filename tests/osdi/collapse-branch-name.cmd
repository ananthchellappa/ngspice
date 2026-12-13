* Which branches carry out the ties of an instance, the loader's or the
* module's, and what their currents are called
*
* collapse_compact.osdi and strparam_hs.osdi: see collapse-ref.cmd and
* strparam-quoted.cmd, and collapse-open.cmd for the branch of 0 V with
* which the loader carries out a tie between two terminals, or a terminal
* and the reference node.
*
* The module's branch. A module that has the current of a branch as a
* node of its own, because it reads that current or because the branch is
* a tie under one value of a parameter only, calls it flow(x,y), from the
* net x to the net y, flow(x), from x to the reference node, or flow(br)
* for a branch with the name br. Such a module has the equation of the
* branch, also where the branch is a tie: it says of the current, too,
* that it is the reference node then. Where the two terminals of the tie
* are two nodes of the circuit, the loader does not follow that: the node
* stays an unknown, the module's own equation is the branch of 0 V, and
* the module reads the current that flows. The unknown has the module's
* name with the tie on and off. A name with a comma is read in double
* quotes.
*
* The loader's branch. A tie for which the module has no current gets a
* branch of the loader's own. Its current is named as the current of a
* voltage source is, so that it is a current of the plot and is saved
* and read like one: n4#tie:a:b#branch, which is i(n4#tie:a:b), from the
* terminal that the module declares first to the other, and
* n12#tie:a#branch from a to the reference node. No node of a module can
* have such a name.
*
* Which branches. The nets that the ties of the instance make one are a
* group. Its terminals are nodes of the circuit, and with the reference
* node, if the group has it, these are as many nodes as the circuit makes
* of them: k different ones need k - 1 branches. The module's come first;
* the loader's run from the reference node if that is among them, else
* from the first terminal of the group. Two nodes that are tied already
* get no second branch, which would make the matrix singular: tied by the
* circuit, which has two terminals at one node, by another branch of the
* instance, or by a branch of another instance, of any module.
*
* collapse-branch-name.cir: every instance has a source of 3 V of its own
* and 1 kOhm from there to each terminal that is driven.
*   ns1  strparam, lab at 2 V by the module and tg tied to the reference
*        node: flow(lab), 1 mA, and flow(tg), 3 mA, both the module's
*   ns2  lab tied, tg at 1 V by the module: flow(lab), 3 mA, and
*        flow(tg), 2 mA
*   ns3  both tied, and at one node of the circuit: one branch, flow(lab),
*        3 mA, and no flow(tg)
*   n4   V(a, b) <+ 0; V(b, c) <+ 0; at three nodes, 1 kOhm from b and
*        from c to the reference node: 1 V at all three, tie:a:b and
*        tie:a:c with 1 mA each
*   n5   the same with a and b at one node: 1.5 V, one branch, tie:a:c,
*        1.5 mA, and no tie:a:b
*   n6   the same with b at the reference node of the circuit, a and c
*        behind 1 kOhm each: both at 0 V, and the branches start at b:
*        tie:a:b, 3 mA, and tie:b:c, -3 mA
*   n7   V(a, b) <+ 0; V(c, d) <+ 0; with a and c at one node and b and d
*        at another: 1.5 V at both, one branch, tie:a:b, 1.5 mA, and no
*        tie:c:d
*   n8   if (tie) V(b, a) <+ 0; else V(b, a) <+ 1k * I(b, a); with the
*        tie: 1.5 V at a and b, and the 1.5 mA from a to b are the
*        module's flow(b,a) = -1.5 mA
*   n9   the same without the tie: 2 V and 1 V, flow(b,a) = -1 mA
*   n10  V(a, b) <+ 1k * I(a, b); V(n1, a) <+ 0; V(n1, b) <+ 0; 1.5 V at
*        a and b, nothing in flow(a,b), the current of the 1 kOhm, and
*        1.5 mA in tie:a:b, the loader's branch beside it
*   n11  V(a, b) <+ 0; with b at the reference node of the circuit: a at
*        0 V, tie:a:b = 3 mA
*   n12  V(a) <+ 0; V(b, c) <+ 0; V(d) <+ 0; with a, c and d at one node
*        and b at another: both at 0 V, tie:a with 6 mA and tie:b:c with
*        3 mA, and no branch for d, whose node the first one ties
*   n13  the same with d at the reference node of the circuit: the same
*        two branches, and no unknown for d
*   n14, n15  V(a) <+ 0; two instances at one node, which has 100 Ohm to
*        the reference node: 0 V, and one branch for both, the one of
*        n15, which the setup comes to first, with the 3 mA
*   n16, n17  V(a, b) <+ 0; and V(n1, a) <+ 0; V(n1, b) <+ 0; two modules
*        between the same two nodes, each with its 2 MOhm from a to the
*        reference node: 1.4992504 V at both, and one branch, the one of
*        n16, with what the 1 kOhm at b takes
*   n18  V(a, b) <+ 0; I(c) <+ -I(a, b); the module reads the current of
*        its tie: 1.5 V at a and b, flow(a,b) = 1.5 mA, and 1.5 V at c,
*        which is that current in 1 kOhm
*   n19  the same with a branch br that is a tie or 1 kOhm, with the tie:
*        the values of n18, and the current is flow(br)
*   n20  without the tie: 2 V and 1 V, flow(br) = 1 mA, and 1 V at c
*   n21, n22  two of n18 side by side: 1.5 V at their a and b, one
*        branch, the one of n22, whose module reads the 1.5 mA; n21 has
*        no branch and reads nothing, 0 V at its c, which a warning says
*   n23, n24  V(n1, a) <+ 0; V(n1, b) <+ 0; I(c) <+ -I(n1, b); a tie over
*        an inner net whose current the module reads: 1.5 V at a and b,
*        and the branch is the loader's, tie:a:b with 1.5 mA, because the
*        loader does not find the two terminals in flow(n1,b); the module
*        reads nothing, which a warning says
*   n25, n26  the same with the current of the half at a read, flow(n1,a)
*        and flow(a,n1): that branch lies inside one node of the circuit,
*        and the warning names it all the same
*   n27  V(n1, a) <+ 0; V(n1) <+ 0; I(c) <+ -I(n1); a tie to the reference
*        node over an inner net: 0 V at a, the loader's tie:a with 3 mA,
*        and the warning for flow(n1)
* Each current is held against the one of the source in series, or the
* part of it that the resistors say. The circuit is solved with KLU and
* with Sparse.
*
* The warning. A module that reads the current of a tie, and has 0 for
* it because the branch that makes the tie is the loader's or that of
* another instance, gives a wrong result. The loader says so once for the
* module, with one instance, the current and the number of such
* instances: collapse-branch-name.expect has the lines for n21 and for
* n23 to n27, and collapse-branch-name.absent that no other instance is
* named.
*
* The unknowns: the round with KLU lists the vectors of its plot once.
* collapse-branch-name.once holds that each of the currents above is
* there, the loader's as a current, and collapse-branch-name.absent that
* the ones said to be missing are not.
*
* Saved by name. The circuit is read once more with three vectors to
* save: the current of a tie by its name, one as i(), and a node. The
* plot has these three, which 'print all' lists and the .once and
* .absent files hold, with their values.
*
* The test fails on a loader that leaves such a tie open, on one that
* makes a branch for every terminal of a group or for every tie (ns3,
* n5, n7 and n12 have a singular matrix), on one that makes a branch
* between two nodes that another instance has tied (n14 to n17, n21 and
* n22), on one that takes the current of a tie from a module which reads
* it (n18 and n19 have 0 V at c), on one that says nothing where a
* module has 0 for a current that flows, and on one whose branch has a
* name that 'save' does not take.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
osdi strparam_hs.osdi
let c = 1
let d = 1
* n16 and n17: what 1 kOhm beside the 1 MOhm of the two modules is, and
* the potential behind 1 kOhm from 3 V at that
let rq = 1 / (1m + 1u)
let want16 = 3 * rq / (1k + rq)

foreach solver klu sparse
  source collapse-branch-name.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end

* --- the unknowns of the circuit, once
  set same = 1
  strcmp same "$solver" "klu"
  if $same eq 0
    display
  end

* --- ns1: lab is driven by the module, tg is tied
  let const.c = 1
  let const.c = abs(v(l1) - 2) + abs(v(t1))
  let const.d = 1
  let const.d = 1k * abs("ns1#flow(lab)" - 1m) + 1k * abs("ns1#flow(tg)" - 3m) + 1k * abs(i(v1) + "ns1#flow(lab)" + "ns1#flow(tg)")
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: ns1, $solver: expected v(l1) = 2 and v(t1) = 0 (off by $&const.c), ns1#flow(lab) = 1m and ns1#flow(tg) = 3m, which i(v1) gives (off by $&const.d mA)"
    quit 1
  end

* --- ns2: the other way round
  let const.c = 1
  let const.c = abs(v(l2)) + abs(v(t2) - 1)
  let const.d = 1
  let const.d = 1k * abs("ns2#flow(lab)" - 3m) + 1k * abs("ns2#flow(tg)" - 2m) + 1k * abs(i(v2) + "ns2#flow(lab)" + "ns2#flow(tg)")
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: ns2, $solver: expected v(l2) = 0 and v(t2) = 1 (off by $&const.c), ns2#flow(lab) = 3m and ns2#flow(tg) = 2m, which i(v2) gives (off by $&const.d mA)"
    quit 1
  end

* --- ns3: two terminals at one node of the circuit, one branch
  let const.c = 1
  let const.c = abs(v(c3))
  let const.d = 1
  let const.d = 1k * abs("ns3#flow(lab)" - 3m) + 1k * abs(i(v3) + "ns3#flow(lab)")
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: ns3, $solver: expected v(c3) = 0 (off by $&const.c) and ns3#flow(lab) = 3m, which i(v3) gives (off by $&const.d mA)"
    quit 1
  end

* --- n4: three terminals at three nodes, two branches from the first
  let const.c = 1
  let const.c = abs(v(a4) - 1) + abs(v(b4) - 1) + abs(v(c4) - 1)
  let const.d = 1
  let const.d = 1k * abs(i(n4#tie:a:b) - 1m) + 1k * abs(i(n4#tie:a:c) - 1m) + 1k * abs(i(v4) + i(n4#tie:a:b) + i(n4#tie:a:c))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n4, $solver: expected v(a4) = v(b4) = v(c4) = 1 (off by $&const.c), i(n4#tie:a:b) = i(n4#tie:a:c) = 1m, which i(v4) gives (off by $&const.d mA)"
    quit 1
  end

* --- n5: two of the three at one node, one branch
  let const.c = 1
  let const.c = abs(v(ab5) - 1.5) + abs(v(c5) - 1.5)
  let const.d = 1
  let const.d = 1k * abs(i(n5#tie:a:c) - 1.5m) + 1k * abs(i(v5) + i(n5#tie:a:c))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n5, $solver: expected v(ab5) = v(c5) = 1.5 (off by $&const.c) and i(n5#tie:a:c) = 1.5m, which i(v5) gives (off by $&const.d mA)"
    quit 1
  end

* --- n6: one of the three at the reference node, the branches start there
  let const.c = 1
  let const.c = abs(v(a6)) + abs(v(c6))
  let const.d = 1
  let const.d = 1k * abs(i(n6#tie:a:b) - 3m) + 1k * abs(i(n6#tie:b:c) + 3m) + 1k * abs(i(v6) + i(n6#tie:a:b) - i(n6#tie:b:c))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n6, $solver: expected v(a6) = v(c6) = 0 (off by $&const.c), i(n6#tie:a:b) = 3m and i(n6#tie:b:c) = -3m, which i(v6) gives (off by $&const.d mA)"
    quit 1
  end

* --- n7: two ties that the circuit makes one, one branch
  let const.c = 1
  let const.c = abs(v(p7) - 1.5) + abs(v(q7) - 1.5)
  let const.d = 1
  let const.d = 1k * abs(i(n7#tie:a:b) - 1.5m) + 1k * abs(i(v7) + i(n7#tie:a:b))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n7, $solver: expected v(p7) = v(q7) = 1.5 (off by $&const.c) and i(n7#tie:a:b) = 1.5m, which i(v7) gives (off by $&const.d mA)"
    quit 1
  end

* --- n8, n9: the module's own current, with the tie and without
  let const.c = 1
  let const.c = abs(v(a8) - 1.5) + abs(v(b8) - 1.5) + abs(v(a9) - 2) + abs(v(b9) - 1)
  let const.d = 1
  let const.d = 1k * abs("n8#flow(b,a)" + 1.5m) + 1k * abs(i(v8) - "n8#flow(b,a)") + 1k * abs("n9#flow(b,a)" + 1m) + 1k * abs(i(v9) - "n9#flow(b,a)")
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n8 and n9, $solver: expected v(a8) = v(b8) = 1.5, v(a9) = 2 and v(b9) = 1 (off by $&const.c), n8#flow(b,a) = -1.5m and n9#flow(b,a) = -1m, as i(v8) and i(v9) (off by $&const.d mA)"
    quit 1
  end

* --- n10: the loader's branch beside a current of the module
  let const.c = 1
  let const.c = abs(v(a10) - 1.5) + abs(v(b10) - 1.5)
  let const.d = 1
  let const.d = 1k * abs("n10#flow(a,b)") + 1k * abs(i(n10#tie:a:b) - 1.5m) + 1k * abs(i(v10) + i(n10#tie:a:b))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n10, $solver: expected v(a10) = v(b10) = 1.5 (off by $&const.c), n10#flow(a,b) = 0 and i(n10#tie:a:b) = 1.5m, which i(v10) gives (off by $&const.d mA)"
    quit 1
  end

* --- n11: the second terminal at the reference node of the circuit
  let const.c = 1
  let const.c = abs(v(a11))
  let const.d = 1
  let const.d = 1k * abs(i(n11#tie:a:b) - 3m) + 1k * abs(i(v11) + i(n11#tie:a:b))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n11, $solver: expected v(a11) = 0 (off by $&const.c) and i(n11#tie:a:b) = 3m, which i(v11) gives (off by $&const.d mA)"
    quit 1
  end

* --- n12, n13: a node that one branch ties to the reference node needs no
* --- second one
  foreach k 12 13
    let const.c = 1
    let const.c = abs(v(p{$k})) + abs(v(q{$k}))
    let const.d = 1
    let const.d = 1k * abs(i(n{$k}#tie:a) - 6m) + 1k * abs(i(n{$k}#tie:b:c) - 3m) + 1k * abs(i(v{$k}) + i(n{$k}#tie:a))
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected v(p$k) = v(q$k) = 0 (off by $&const.c), i(n{$k}#tie:a) = 6m, which i(v$k) gives, and i(n{$k}#tie:b:c) = 3m (off by $&const.d mA)"
      quit 1
    end
  end

* --- n14, n15: two instances that tie one node, one branch
  let const.c = 1
  let const.c = abs(v(t14))
  let const.d = 1
  let const.d = 1k * abs(i(n15#tie:a) - 3m) + 1k * abs(i(v14) + i(n15#tie:a))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n14 and n15, $solver: expected v(t14) = 0 (off by $&const.c) and i(n15#tie:a) = 3m, which i(v14) gives (off by $&const.d mA)"
    quit 1
  end

* --- n16, n17: two modules that tie the same two nodes, one branch
  let const.c = 1
  let const.c = abs(v(p16) - want16) + abs(v(q16) - want16)
  let const.d = 1
  let const.d = 1k * abs(i(n16#tie:a:b) - want16 / 1k) + 1k * abs(i(v16) + (3 - want16) / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n16 and n17, $solver: expected v(p16) = v(q16) = $&want16 (off by $&const.c), i(n16#tie:a:b) = 1.4992504m and i(v16) = -1.5007496m (off by $&const.d mA)"
    quit 1
  end

* --- n18, n19: the module reads the current of its tie
  foreach k 18 19
    let const.c = 1
    let const.c = abs(v(a{$k}) - 1.5) + abs(v(b{$k}) - 1.5)
    let const.d = 1
    let const.d = abs(v(c{$k}) - 1.5)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected v(a$k) = v(b$k) = 1.5 (off by $&const.c) and v(c$k) = 1.5, the current of the tie in 1 kOhm (off by $&const.d)"
      quit 1
    end
  end
  let const.d = 1
  let const.d = 1k * abs("n18#flow(a,b)" - 1.5m) + 1k * abs(i(v18) + "n18#flow(a,b)") + 1k * abs("n19#flow(br)" - 1.5m) + 1k * abs(i(v19) + "n19#flow(br)")
  if not (const.d < 1e-9)
    print all
    echo "ERROR: n18 and n19, $solver: expected n18#flow(a,b) = n19#flow(br) = 1.5m, which i(v18) and i(v19) give (off by $&const.d mA)"
    quit 1
  end

* --- n20: the same module without the tie
  let const.c = 1
  let const.c = abs(v(a20) - 2) + abs(v(b20) - 1) + abs(v(c20) - 1)
  let const.d = 1
  let const.d = 1k * abs("n20#flow(br)" - 1m) + 1k * abs(i(v20) + "n20#flow(br)")
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n20, $solver: expected v(a20) = 2, v(b20) = 1 and v(c20) = 1 (off by $&const.c), and n20#flow(br) = 1m, which i(v20) gives (off by $&const.d mA)"
    quit 1
  end

* --- n21, n22: two modules with a current for one tie, one branch
  let const.c = 1
  let const.c = abs(v(p21) - 1.5) + abs(v(q21) - 1.5) + abs(v(c22) - 1.5) + abs(v(c21))
  let const.d = 1
  let const.d = 1k * abs("n22#flow(a,b)" - 1.5m) + 1k * abs(i(v21) + "n22#flow(a,b)")
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n21 and n22, $solver: expected v(p21) = v(q21) = v(c22) = 1.5 and v(c21) = 0 (off by $&const.c), and n22#flow(a,b) = 1.5m, which i(v21) gives (off by $&const.d mA)"
    quit 1
  end

* --- n23 to n26: a tie over an inner net whose current the module reads
  foreach k 23 24 25 26
    let const.c = 1
    let const.c = abs(v(a{$k}) - 1.5) + abs(v(b{$k}) - 1.5)
    let const.d = 1
    let const.d = 1k * abs(i(n{$k}#tie:a:b) - 1.5m) + 1k * abs(i(v{$k}) + i(n{$k}#tie:a:b))
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected v(a$k) = v(b$k) = 1.5 (off by $&const.c) and i(n{$k}#tie:a:b) = 1.5m, which i(v$k) gives (off by $&const.d mA)"
      quit 1
    end
  end

* --- n27: a tie to the reference node over an inner net, the same
  let const.c = 1
  let const.c = abs(v(a27))
  let const.d = 1
  let const.d = 1k * abs(i(n27#tie:a) - 3m) + 1k * abs(i(v27) + i(n27#tie:a))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n27, $solver: expected v(a27) = 0 (off by $&const.c) and i(n27#tie:a) = 3m, which i(v27) gives (off by $&const.d mA)"
    quit 1
  end
  remcirc
end

* --- the current of a tie is saved by its name, and by i()
source collapse-branch-name.cir
save n4#tie:a:b#branch i(n11#tie:a:b) v(a4)
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis with three vectors to save left no plot"
  quit 1
end
let const.c = 1
let const.c = 1k * abs(n4#tie:a:b#branch - 1m) + 1k * abs(i(n11#tie:a:b) - 3m) + abs(v(a4) - 1)
if not (const.c < 1e-9)
  print all
  echo "ERROR: saved by name: expected n4#tie:a:b#branch = 1m, i(n11#tie:a:b) = 3m and v(a4) = 1 (off by $&const.c)"
  quit 1
end
print all

echo "INFO: the ties of an instance between k nodes of the circuit have k - 1 branches, the module's where it has the current and the loader's elsewhere, none where another instance has tied the nodes, a module that has 0 for a current that flows is named, and the loader's currents are saved by name, with KLU and with Sparse"
quit 0
