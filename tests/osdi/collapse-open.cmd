* A tie between two terminals, or between a terminal and the reference
* node, is carried out: the two are at one potential, and the current of
* the tie is an unknown of the instance
*
* collapse_compact.osdi: see collapse-ref.cmd. A terminal that is
* connected is a node of the circuit, and ngspice does not make it one
* node with another terminal or with the reference node. A module that
* ties two terminals, or a terminal and the reference node, has no
* equation for the branch, since it has told the simulator that the two
* are one node. The loader carries such a tie out with a branch of 0 V of
* its own between the two nodes of the circuit, as a voltage source of
* 0 V is one, and the current of that branch is an unknown of the
* instance, named as the current of a voltage source is:
* n1#tie:a:b#branch, which is i(n1#tie:a:b), from the terminal a to the
* terminal b, and n3#tie:a#branch from a to the reference node.
*
* collapse-open.cir: every instance has a source of 1 V of its own,
* 1 kOhm from there to its terminal a and 1 kOhm from its terminal b to
* the reference node. The module has 1 uS from a to a net n2 and 1 uS
* from there to the reference node, 2 MOhm in all.
*   n1   V(a, b) <+ 0;
*   n2   V(n1, a) <+ 0; V(n1, b) <+ 0;
*        a and b are one node: 1 kOhm beside 2 MOhm behind 1 kOhm,
*        0.4998750 V at both, and what the 1 kOhm at b takes is the
*        current of the tie, 0.4998750 mA
*   n3   V(a) <+ 0;
*   n4   V(n1, a) <+ 0; V(n1) <+ 0;
*   n5   V(n1) <+ 0; V(n1, a) <+ 0;
*        a is the reference node: 0 V, and the 1 mA of the source is the
*        current of the tie; b is at 0
*   n6   V(a, b) <+ 0.0 * I(a, b);   a branch with a current, no tie:
*        the values of n1, and the current is the module's own unknown,
*        n6#flow(a,b), with no branch of the loader beside it
*   n7   V(n1, n2) <+ 0; V(n1) <+ 0;   no terminal among them: the module
*        of collapse-ref.cmd behind 1 kOhm, and no branch
*   n8, n9, n10   if (tie) V(a, b) <+ 0;   one model, tie = 1, 0 and 1:
*        n8 and n10 as n1; n9 keeps its open, 0.9995002 V at a and 0 at b,
*        and has no branch
*   n11  V(a, b) <+ 0;   as n1, with a and b at one node of the circuit:
*        0.4998750 V, and no branch, since there is nothing to carry out
*   x12, x13, x14   V(n1, b) <+ 0; V(n1) <+ 0;   a subcircuit with its own
*        model card, which is three models of the module. b is behind
*        1 kOhm from the source here and is the reference node: 0 V, with
*        1 mA in the tie, and a is at 0.4 V with its 0.6 mA.
* Each instance is read alone: the potentials of its a and b, the current
* of its source, and the current of its tie by name. The circuit is
* solved with KLU and with Sparse.
*
* The unknowns: the round with KLU lists the vectors of its plot once.
* collapse-open.once holds that each of the ties has its current there,
* and collapse-open.absent that n6, n7, n9 and n11 have none, that no
* instance but n6 has a current by the name of a module's own, and that
* nothing is printed about a tie.
*
* collapse-open-sens.cir is n1 once more, as ns1, in a sensitivity
* analysis at three frequencies, which takes the setup down and makes it
* again at each. The branch is there in each: v(a1) follows the source by
* 0.4998750 at every frequency, and changes with the 1 kOhm at b as the
* divider says, which it does not at all where a and b are left apart.
* That analysis is run with Sparse. The two resistors are read at the
* first frequency. It need not be that one: that a later frequency has
* the value of a plain resistor is held by
* tests/regression/pipe/sens-rows-dec.cmd.
*
* The test fails on a loader that leaves such a tie open (n1 to n5 have
* 0.9995002 V at a), on one that makes a branch where the circuit has
* the two at one node already (n11: the matrix is singular), on one that
* makes it for an instance whose tie is off, and on one that loses the
* branch in a setup that an analysis makes for itself.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1
* what 1 kOhm beside the 2 MOhm of the module is, the potential behind
* 1 kOhm from 1 V at that, and the same for the 2 MOhm alone
let rp = 1 / (1m + 0.5u)
let want = rp / (1k + rp)
let open = 2meg / (2meg + 1k)
* n7: from a, 2 mS to the nets at the reference node, 0.5 mS over n3 and
* 1 uS in series with the 1 kOhm at b
let g7 = 2.5m + 1 / (1meg + 1k)
let want7 = 1 / (1 + 1k * g7)

foreach solver klu sparse
  source collapse-open.cir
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

* --- a and b are one node
  foreach k 1 2 8 10
    let const.c = 1
    let const.c = abs(v(a{$k}) - want) + abs(v(b{$k}) - want)
    let const.d = 1
    let const.d = 1k * abs(i(v{$k}) + (1 - want) / 1k) + 1k * abs(i(n{$k}#tie:a:b) - want / 1k)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected v(a$k) = v(b$k) = $&want (off by $&const.c), i(v$k) = -0.500125m and i(n{$k}#tie:a:b) = 0.499875m (off by $&const.d mA)"
      quit 1
    end
  end

* --- the same by a branch of the module, whose current is the module's
  let const.c = 1
  let const.c = abs(v(a6) - want) + abs(v(b6) - want)
  let const.d = 1
  let const.d = 1k * abs(i(v6) + (1 - want) / 1k) + 1k * abs("n6#flow(a,b)" - want / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n6, $solver: expected v(a6) = v(b6) = $&want (off by $&const.c), i(v6) = -0.500125m and n6#flow(a,b) = 0.499875m (off by $&const.d mA)"
    quit 1
  end

* --- a is the reference node
  foreach k 3 4 5
    let const.c = 1
    let const.c = abs(v(a{$k})) + abs(v(b{$k}))
    let const.d = 1
    let const.d = 1k * abs(i(v{$k}) + 1m) + 1k * abs(i(n{$k}#tie:a) - 1m)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: n$k, $solver: expected v(a$k) = v(b$k) = 0 (off by $&const.c), i(v$k) = -1m and i(n{$k}#tie:a) = 1m (off by $&const.d mA)"
      quit 1
    end
  end

* --- ties among the nets of the module alone
  let const.c = 1
  let const.c = abs(v(a7) - want7) + abs(v(b7) - want7 * 1k / (1meg + 1k)) + abs(v(n7#n3) - want7 / 2)
  let const.d = 1
  let const.d = 1k * abs(i(v7) + (1 - want7) / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n7, $solver: expected v(a7) = $&want7, v(b7) a 1001th and v(n7#n3) half of that (off by $&const.c), and i(v7) = -0.714367m (off by $&const.d mA)"
    quit 1
  end

* --- the instance with the tie off keeps its open
  let const.c = 1
  let const.c = abs(v(a9) - open) + abs(v(b9))
  let const.d = 1
  let const.d = 1k * abs(i(v9) + (1 - open) / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n9, $solver: expected v(a9) = $&open and v(b9) = 0 (off by $&const.c), and i(v9) = -0.49975u (off by $&const.d mA)"
    quit 1
  end

* --- the circuit has both terminals at one node
  let const.c = 1
  let const.c = abs(v(a11) - want)
  let const.d = 1
  let const.d = 1k * abs(i(v11) + (1 - want) / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: n11, $solver: expected v(a11) = $&want (off by $&const.c) and i(v11) = -0.500125m (off by $&const.d mA)"
    quit 1
  end

* --- three models of one module: b is the reference node in each
  foreach k 12 13 14
    let const.c = 1
    let const.c = abs(v(a{$k}) - 0.4) + abs(v(b{$k}))
    let const.d = 1
    let const.d = 1k * abs(i(v{$k}) + 1.6m) + 1k * abs(i(n.x{$k}.n1#tie:b) - 1m)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: x$k, $solver: expected v(a$k) = 0.4 and v(b$k) = 0 (off by $&const.c), i(v$k) = -1.6m and i(n.x{$k}.n1#tie:b) = 1m (off by $&const.d mA)"
      quit 1
    end
  end
  remcirc
end

* --- an analysis that sets the circuit up again: the branch is there at
* --- each of its three frequencies
source collapse-open-sens.cir
option sparse
set before = "$curplot"
sens v(a1) ac dec 1 1k 100k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the sensitivity analysis left no plot"
  quit 1
end
let const.c = 1
let const.c = vecmax(abs(v1_acmag - want)) + abs(length(v1_acmag) - 3)
let const.d = 1
let const.d = abs(r1a[0] + rp / (1k + rp)^2) + abs(r1b[0] - 1k / (1k + rp)^2 * (2meg / (2meg + 1k))^2)
if not (const.c + 40 * const.d < 1e-6)
  print v1_acmag r1a r1b
  echo "ERROR: sens v(a1) ac: expected v(a1) to follow v1 by $&want at each of three frequencies (off by $&const.c), and to change by -2.5e-4 per Ohm of r1a and 2.49875e-4 per Ohm of r1b at the first (off by $&const.d)"
  quit 1
end

echo "INFO: a tie between two terminals, or a terminal and the reference node, is a branch of 0 V with its current as an unknown, with KLU and with Sparse, and is there again in every setup of a sensitivity analysis"
quit 0
