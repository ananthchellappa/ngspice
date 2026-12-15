* A tie that the temperature switches in a sweep, which is one setup of
* the circuit: where the circuit does not follow the module, a warning
* names the instance, once, and the sweep goes on
*
* A tie of a module, V(n1, n2) <+ 0, is carried out when the circuit is set
* up: two nets are made one node (collapse-ref.cmd), and two terminals get
* a branch of 0 V between them (collapse-open.cmd). A sweep of the
* temperature is one setup, at the temperature of the circuit. At each of
* its points the module is told the temperature and says anew which of its
* ties are on; the nodes and the branches of the instance stay those of
* the setup. Where the module has a tie that the setup did not have, or
* has taken one back, the circuit is another one than the module, and its
* values can be wrong. The loader says so, and changes nothing else.
*
* tieres_cur.osdi is tieres.va built with the compiler of this fork, and
* coltemp_up.osdi is coltemp.va built with the release that this compiler
* comes from (README has both, and what each wrote). The decks have 3 V at
* a and 1 kOhm from b to the reference node.
*   tie_hot   a tie from a to b up to 350 K beside a source of the module.
*             In this library it has the pair of a and b alone, and the
*             tie gets a branch of the loader (tie-source-cur.cmd): 3 V at
*             b with the tie and 1.2 V without it
*   tie_temp  a branch that is a tie up to 350 K and 1 kOhm above, whose
*             current is a node of the module: the module's equation is
*             the branch, with the tie and without. 3 V and 1.5 V
*   tie_res   the same branch under a real parameter, a tie with r = 0
*   col_temp  an inner net n that is at a up to 350 K, with 1 kOhm from a
*             to n above and 1 kOhm from n to b in both: 1.5 V at b with
*             the tie
*   col_res   col_temp under a real parameter, n at a with r = 0
*
* A. tie-source-hot.cir, set up at 27 degrees with the tie and swept to
*    where the module has taken it back. The branch of the loader stays:
*    the warning says that the module does not join a and b there and did
*    in the setup, with the two temperatures.
* B. The same deck, set up where the tie is off ('option temp') and swept
*    down to 27 degrees. No branch is made at that point: the warning
*    says that the module joins a and b there and did not in the setup.
* C. is collapse-temp-up.cmd, with the library of the release.
* D. No warning where the circuit is what the module is. tie_hot in an
*    operating point at 27 degrees and, behind 'option temp', in one
*    above 350 K: each analysis command sets the circuit up, 3 V and
*    1.2 V. tie_temp in the sweep of A, whose branch follows the
*    temperature in the module's own equation: 3 V and 1.5 V. tie_temp in
*    the sweep of B, set up where the branch is 1 kOhm: its current is an
*    unknown of that setup, the module's equation is the tie from where
*    the module has it, and the two ends are joined without a tie of the
*    circuit: 1.5 V and 3 V. tie_res in 'sens v(b)', which moves r from 0
*    in the setup that has the tie: -3 mV per Ohm.
* E. collapse-temp.cir, col_temp set up at 27 degrees with n at a, and
*    swept to where the module has n between two resistors. The two stay
*    one node: the warning names a and n.
* F. collapse-temp-two.cir, two instances of tie_hot and one of tie_temp
*    in the sweep of A: one warning for the module, which names the first
*    instance and says that it is one of two, and none for tie_temp.
* G. collapse-temp-res.cir, col_res with r = 0 in 'sens v(b)'. The
*    analysis moves r, the module takes its tie back, and the temperature
*    is that of the setup: nothing is said, since it is not the
*    temperature that changed. What the analysis has for the source is
*    held, 0.5; what it has for r is not (issue 0118, "Also Met, Not
*    Changed").
* H. tie-source-hot.cir, set up at 17 degrees with the tie and swept
*    from 27 degrees over 77 to 127. The module has taken the tie back at
*    the second point and at the third: one warning, which names the
*    second.
* A, B, D, E and G with KLU and with Sparse, F and H once.
*
* The values that are held are those of the points at which the circuit
* is what the module is: the first point of each sweep. The value at the
* point of the warning is the one that can be wrong, and is not held.
*
* A warning is said once for a module in one setup. The second round, with
* Sparse, has its hot end at 137 degrees in the place of 127, so that its
* lines are other lines than those of the first: collapse-temp.once holds
* each of them, the one of F, the one of H, whatever temperature it
* names, and the line with the number of instances;
* collapse-temp.expect the lines behind the first; collapse-temp.absent
* that nt, nr, nq and nh2 are not named. An operating point of D that had
* a warning would have the line of A a second time.
*
* The test fails on a loader that says nothing where a sweep of the
* temperature switches a tie which the circuit does not follow, on one
* that says so at every point or for every instance, on one that warns of
* a branch which the module's own equation carries, on one that takes a
* parameter which a sensitivity analysis moves for the temperature, and on
* one that holds the temperature or the ties of an earlier setup against
* an analysis that has set the circuit up anew.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
* A sweep that takes a quarter of a second of processor time reports how
* far it is, on a line without an end, and what is printed next is then
* not at the start of a line. A run under valgrind is that slow.
set norefvalue
osdi tieres_cur.osdi
osdi coltemp_up.osdi
let c = 1
let ran = 0
set hot = 127
set up = 100
set down = -100

foreach solver klu sparse

* --- A. tie_hot: set up with the tie, swept to where it is off
  source tie-source-hot.cir
  option $solver
  set before = "$curplot"
  dc temp 27 $hot $up
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, tie_hot, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: A, tie_hot, $solver: the sweep from 27 to $hot degrees has $&const.ran points, expected 2: the warning does not end it"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: expected v(b) = 3 at 27 degrees, where the circuit was set up (off by $&const.c)"
    quit 1
  end
  remcirc

* --- B. tie_hot: set up without the tie, swept to where it is on
  source tie-source-hot.cir
  option $solver
  option temp=$hot
  set before = "$curplot"
  dc temp $hot 27 $down
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, tie_hot, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: B, tie_hot, $solver: the sweep from $hot to 27 degrees has $&const.ran points, expected 2: the warning does not end it"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, tie_hot, $solver: expected v(b) = 1.2 at $hot degrees, where the circuit was set up (off by $&const.c)"
    quit 1
  end
  remcirc

* --- D. tie_hot: two operating points, each a setup of its own
  source tie-source-hot.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, tie_hot, $solver: the operating point analysis at 27 degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b) - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, tie_hot, $solver: expected v(b) = 3 at 27 degrees (off by $&const.c)"
    quit 1
  end
  option temp=$hot
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, tie_hot, $solver: the operating point analysis at $hot degrees left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b) - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, tie_hot, $solver: expected v(b) = 1.2 at $hot degrees, in a setup of its own (off by $&const.c)"
    quit 1
  end
  remcirc

* --- D. tie_temp: the module's own branch follows the temperature
  source tie-source-temp.cir
  option $solver
  set before = "$curplot"
  dc temp 27 $hot $up
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, tie_temp, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 3) + abs(v(b)[1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, tie_temp, $solver: expected v(b) = 3 at 27 degrees and 1.5 at $hot (off by $&const.c)"
    quit 1
  end
  remcirc

* --- D. tie_temp: set up where the branch is 1 kOhm, swept to where the
* --- module's own equation is the tie
  source tie-source-temp.cir
  option $solver
  option temp=$hot
  set before = "$curplot"
  dc temp $hot 27 $down
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, tie_temp from $hot degrees, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 1.5) + abs(v(b)[1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: D, tie_temp from $hot degrees, $solver: expected v(b) = 1.5 at $hot degrees and 3 at 27 (off by $&const.c)"
    quit 1
  end
  remcirc

* --- D. tie_res: a sensitivity analysis moves the parameter of the tie
  source tie-source-res.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, tie_res, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(nr_r / -3m - 1)
  if not (const.c < 1e-4)
    print all
    echo "ERROR: D, tie_res, $solver: expected a sensitivity of v(b) to r of -3m (off by $&const.c of it)"
    quit 1
  end
  remcirc

* --- E. col_temp: an inner net at its terminal, swept to where it is not
  source collapse-temp.cir
  option $solver
  set before = "$curplot"
  dc temp 27 $hot $up
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, col_temp, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.ran = 0
  let const.ran = length(v(b))
  if not (abs(const.ran - 2) < 0.5)
    print all
    echo "ERROR: E, col_temp, $solver: the sweep from 27 to $hot degrees has $&const.ran points, expected 2: the warning does not end it"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, col_temp, $solver: expected v(b) = 1.5 at 27 degrees, where the circuit was set up (off by $&const.c)"
    quit 1
  end
  remcirc

* --- G. col_res: a sensitivity analysis moves the parameter of the tie
  source collapse-temp-res.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: G, col_res, $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(va / 0.5 - 1)
  if not (const.c < 1e-4)
    print all
    echo "ERROR: G, col_res, $solver: expected a sensitivity of v(b) to the source of 0.5 (off by $&const.c of it)"
    quit 1
  end
  remcirc

* the hot end of the second round
  set hot = 137
  set up = 110
  set down = -110
end

* --- F. two instances of tie_hot and one of tie_temp: one warning
source collapse-temp-two.cir
option klu
set before = "$curplot"
dc temp 27 127 100
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: F: the sweep of the temperature left no plot"
  quit 1
end
let const.ran = 0
let const.ran = length(v(b1))
if not (abs(const.ran - 2) < 0.5)
  print all
  echo "ERROR: F: the sweep from 27 to 127 degrees has $&const.ran points, expected 2: the warning does not end it"
  quit 1
end
let const.c = 1
let const.c = abs(v(b1)[0] - 3) + abs(v(b2)[0] - 3) + abs(v(b3)[0] - 3) + abs(v(b3)[1] - 1.5)
if not (const.c < 1e-9)
  print all
  echo "ERROR: F: expected v(b1) = v(b2) = v(b3) = 3 at 27 degrees, where the circuit was set up, and v(b3) = 1.5 at 127, where tie_temp is 1 kOhm (off by $&const.c)"
  quit 1
end
remcirc

* --- H. tie_hot: two points at which the module has taken the tie back,
* --- one warning
source tie-source-hot.cir
option klu
option temp=17
set before = "$curplot"
dc temp 27 127 50
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: H: the sweep of the temperature left no plot"
  quit 1
end
let const.ran = 0
let const.ran = length(v(b))
if not (abs(const.ran - 3) < 0.5)
  print all
  echo "ERROR: H: the sweep from 27 over 77 to 127 degrees has $&const.ran points, expected 3: the warning does not end it"
  quit 1
end
let const.c = 1
let const.c = abs(v(b)[0] - 3)
if not (const.c < 1e-9)
  print all
  echo "ERROR: H: expected v(b) = 3 at 27 degrees, where the module has the tie of the setup at 17 (off by $&const.c)"
  quit 1
end

echo "INFO: a tie that a sweep of the temperature switches and that the circuit does not follow is named in a warning, once for its module, with both temperatures, and the sweep goes on, and a branch that the module carries, a setup of its own and a parameter that a sensitivity analysis moves have none, with KLU and with Sparse"
quit 0
