* A tie that is not made is named in a warning, once for a module, and the
* analysis runs
*
* collapse_compact.osdi: see collapse-ref.cmd. A terminal that is
* connected is a node of the circuit, and ngspice does not make it one
* node with another terminal or with the reference node. A module that
* ties two terminals, or a terminal and the reference node, has no
* equation for the branch, since it has told the simulator that the two
* are one node: the circuit has an open where the module has a wire.
* The loader says so when it sets the circuit up: for each module once,
* with an instance that has such a tie, the module, the two nets of the
* tie, and the number of such instances if there are more. A warning for
* each model would be one for each use of a subcircuit that has its model
* card inside, which is how the transistors of a process are written.
*
* collapse-open.cir: 1 V behind 1 kOhm at the terminal a of every
* instance and 1 kOhm from its terminal b to the reference node.
*   n1   V(a, b) <+ 0;
*   n2   V(n1, a) <+ 0; V(n1, b) <+ 0;
*   n3   V(a) <+ 0;
*   n4   V(n1, a) <+ 0; V(n1) <+ 0;
*   n5   V(n1) <+ 0; V(n1, a) <+ 0;
*   n6   V(a, b) <+ 0.0 * I(a, b);   a branch with a current, no tie
*   n7   V(n1, n2) <+ 0; V(n1) <+ 0;   no terminal among them
*   n8, n9, n10   if (tie) V(a, b) <+ 0;   one model, tie = 1, 0 and 1
*   n11  V(a, b) <+ 0;   as n1, with a and b at one node of the circuit
*   x1, x2, x3   V(n1, b) <+ 0; V(n1) <+ 0;   a subcircuit with its own
*                model card, which is three models of the module
* collapse-open.once holds the warnings of n1 to n5, the one warning of
* the module of n8 to n10 and the one of the module of x1 to x3, each on
* one line, with the count of two and of three, and collapse-open.absent
* that n6, n7, n9, n10 and n11 are not named and that no other count is
* printed. n11 has a model of its own, of the module of n1: it is not
* counted with n1. Where the circuit makes the tie, there is nothing to
* say: the loader looks at the nodes of the circuit that the two nets
* are.
*
* No potential and no current of n1 to n5 is checked: what ngspice has
* for them is not what the module says, with a and b at one potential or
* a at the reference node. The control is: a and b of n6 are at one
* potential, 2 MOhm of the module and the 1 kOhm at b from there to the
* reference node, behind the 1 kOhm at a. The node that both terminals of
* n11 are at has the same potential, by the same numbers.
*
* The warning is said in the setup that serves the analyses of a run, so
* every run says it again, as every analysis says the other warnings of
* the loader again. It is not said again in a setup that an analysis makes
* for itself. collapse-open-sens.cir is n1 once more, as ns1, in a
* sensitivity analysis at three frequencies, which takes the setup down
* and makes it again at each: its warning is there once. That analysis
* is run with Sparse; what it answers is not checked.
*
* The test fails on a loader that makes no such tie and does not say so,
* on one that says it for every instance or for every model, on one that
* says it in every setup, and on one that says it of two terminals which
* the circuit has at one node. The operating point is run once, with
* KLU, so that a warning of its deck is one line of what is printed.
* collapse-terminal.cmd has three more such ties, with KLU and with
* Sparse.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
source collapse-open.cir
option klu
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis left no plot"
  quit 1
end

* --- the analysis has run: the source, the instance with the branch, and
* --- the one with both terminals at one node
let rp = 1 / (1m + 0.5u)
let want = rp / (1k + rp)
let const.c = 1
let const.c = abs(v(x) - 1) + abs(v(a6) - want) + abs(v(b6) - want) + abs(v(a11) - want)
if not (const.c < 1e-9)
  print all
  echo "ERROR: expected v(x) = 1 and v(a6) = v(b6) = v(a11) = $&want (off by $&const.c)"
  quit 1
end

remcirc

* --- an analysis that sets the circuit up again says it once
source collapse-open-sens.cir
set before = "$curplot"
sens v(a1) ac lin 3 1k 3k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the sensitivity analysis left no plot"
  quit 1
end

echo "INFO: the operating point is solved behind the warnings for the ties that are not made, and a sensitivity analysis at three frequencies has its warning once"
quit 0
