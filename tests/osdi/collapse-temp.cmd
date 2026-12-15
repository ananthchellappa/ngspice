* A tie that a change of temperature switches behind the setup of the
* circuit, and that no sweep has announced: the circuit does not follow
* the module, and a warning names the instance, once
*
* A tie of a module, V(n1, n2) <+ 0, is carried out when the circuit is set
* up: two nets are made one node (collapse-ref.cmd), and two terminals get
* a branch of 0 V between them (collapse-open.cmd). A sweep of the
* temperature says ahead of its first point which temperatures it has, and
* the circuit is set up for all of them: sweep-switch.cmd holds its
* values. A temperature that comes without that is another matter. In a
* transient that is stopped, 'alter' gives an instance a temperature of
* its own, and 'altermod' of any model makes the temperature update of
* every device: the module is told the new temperature and says anew
* which of its ties are on, and the nodes and the branches of the instance
* stay those of the setup. Where the module has a tie that the setup did
* not have, or has taken one back, the circuit is another one than the
* module, and its values can be wrong. The loader says so, and changes
* nothing else.
*
* tieres_cur.osdi is tieres.va built with the compiler of this fork, and
* coltemp_up.osdi is coltemp.va built with the release that this compiler
* comes from (README has both, and what each wrote). The decks have 3 V at
* a and 1 kOhm from b to the reference node; those of A, B, E, F and H
* have a diode beside that, for its model.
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
* A. collapse-temp-stop.cir, a transient that is set up at 27 degrees with
*    the tie and stopped at 1 ms. The instance is given a temperature at
*    which the module has taken the tie back. The branch of the loader
*    stays: the warning says that the module does not join a and b there
*    and did in the setup, with the two temperatures. The transient goes
*    on to its end.
* B. The same deck, set up where the tie is off ('option temp'), and the
*    instance is given 27 degrees. No branch is made: the warning says
*    that the module joins a and b there and did not in the setup.
* C. is collapse-temp-up.cmd, with the library of the release.
* D. No warning where the circuit is what the module is. tie_hot in an
*    operating point at 27 degrees and, behind 'option temp', in one
*    above 350 K: each analysis command sets the circuit up, 3 V and
*    1.2 V. tie_temp in a sweep of the temperature, whose branch follows
*    the temperature in the module's own equation: 3 V and 1.5 V. tie_temp
*    in the sweep down, set up where the branch is 1 kOhm: its current is
*    an unknown of that setup, the module's equation is the tie from where
*    the module has it, and the two ends are joined without a tie of the
*    circuit: 1.5 V and 3 V. tie_res in 'sens v(b)', which moves r from 0
*    in the setup that has the tie: -3 mV per Ohm.
* E. collapse-temp-stop-col.cir, col_temp set up at 27 degrees with n at
*    a, and the instance is given a temperature at which the module has n
*    between two resistors. The two stay one node: the warning names a
*    and n.
* F. collapse-temp-stop-two.cir, two instances of tie_hot and one of
*    tie_temp, each given 127 degrees ahead of one temperature update:
*    one warning for the module, which names the first instance and says
*    that it is one of two, and none for tie_temp.
* G. collapse-temp-res.cir, col_res with r = 0 in 'sens v(b)'. The
*    analysis moves r, the module takes its tie back, and the temperature
*    is that of the setup: nothing is said, since it is not the
*    temperature that changed. What the analysis has for the source is
*    held, 0.5; what it has for r is not (issue 0118, "Also Met, Not
*    Changed").
* H. collapse-temp-stop.cir, set up at 17 degrees with the tie. The
*    instance is given 77 degrees and then 127, with a temperature update
*    behind each. The module has taken the tie back at both: one warning,
*    which names the first.
* A, B, D, E and G with KLU and with Sparse, F and H once.
*
* The values that are held are those of the circuit as it was set up:
* what the transient has at the point at which it is stopped. What it has
* behind the warning is what can be wrong, and is not held; that it goes
* on to its end is.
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
* The test fails on a loader that says nothing where a temperature which
* no sweep has announced switches a tie that the circuit does not follow,
* on one that says so at every update or for every instance, on one that
* warns of a branch which the module's own equation carries, on one that
* takes a parameter which a sensitivity analysis moves for the
* temperature, and on one that holds the temperature or the ties of an
* earlier setup against an analysis that has set the circuit up anew.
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

* --- A. tie_hot: set up with the tie, and told a temperature at which it is off
  source collapse-temp-stop.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: expected v(b) = 3 where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  alter nh temp = $hot
  altermod dmod is=1e-14
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: the transient has not gone on to 2 ms: the warning does not end it (off by $&const.c)"
    quit 1
  end
  remcirc

* --- B. tie_hot: set up without the tie, and told a temperature at which it is on
  source collapse-temp-stop.cir
  option $solver
  option temp=$hot
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, tie_hot, $solver: expected v(b) = 1.2 where the transient is stopped, at $hot degrees (off by $&const.c)"
    quit 1
  end
  alter nh temp = 27
  altermod dmod is=1e-14
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: B, tie_hot, $solver: the transient has not gone on to 2 ms: the warning does not end it (off by $&const.c)"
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

* --- E. col_temp: an inner net at its terminal, and told a temperature at which it is not
  source collapse-temp-stop-col.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: E, col_temp, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, col_temp, $solver: expected v(b) = 1.5 where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  alter nc temp = $hot
  altermod dmod is=1e-14
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: E, col_temp, $solver: the transient has not gone on to 2 ms: the warning does not end it (off by $&const.c)"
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
source collapse-temp-stop-two.cir
option klu
stop when time > 1m
set before = "$curplot"
tran 10u 2m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: F: the transient left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(b1)[length(v(b1)) - 1] - 3)
if not (const.c < 1e-9)
  print all
  echo "ERROR: F: expected v(b1) = 3 where the transient is stopped, at 27 degrees (off by $&const.c)"
  quit 1
end
alter nh1 temp = 127
alter nh2 temp = 127
alter nt temp = 127
altermod dmod is=1e-14
delete all
resume
let const.c = 1
let const.c = abs(time[length(time) - 1] - 2m)
if not (const.c < 1e-9)
  print all
  echo "ERROR: F: the transient has not gone on to 2 ms: the warning does not end it (off by $&const.c)"
  quit 1
end
remcirc

* --- H. tie_hot: two temperatures at which the module has taken the tie back,
* --- one warning
source collapse-temp-stop.cir
option klu
option temp=17
stop when time > 1m
set before = "$curplot"
tran 10u 2m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: H: the transient left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(b)[length(v(b)) - 1] - 3)
if not (const.c < 1e-9)
  print all
  echo "ERROR: H: expected v(b) = 3 where the transient is stopped, at 17 degrees (off by $&const.c)"
  quit 1
end
alter nh temp = 77
altermod dmod is=1e-14
alter nh temp = 127
altermod dmod is=1e-14
delete all
resume
let const.c = 1
let const.c = abs(time[length(time) - 1] - 2m)
if not (const.c < 1e-9)
  print all
  echo "ERROR: H: the transient has not gone on to 2 ms: the warning does not end it (off by $&const.c)"
  quit 1
end
remcirc

echo "INFO: a tie that a change of temperature switches behind the setup, and that no sweep has announced, is named in a warning, once"
quit 0
