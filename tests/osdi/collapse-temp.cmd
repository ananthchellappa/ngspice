* A tie that a change behind the setup of the circuit switches, and that
* no analysis has announced: the circuit cannot follow the module, and
* the analysis ends with an error that names the instance
*
* A tie of a module, V(n1, n2) <+ 0, is carried out when the circuit is set
* up: two nets are made one node (collapse-ref.cmd), and two terminals get
* a branch of 0 V between them (collapse-open.cmd). A sweep of the
* temperature says ahead of its first point which temperatures it has, and
* the circuit is set up for all of them: sweep-switch.cmd holds its
* values. A change that comes without that is another matter. In a
* transient that is stopped, 'alter' gives an instance a temperature of
* its own or another value of a parameter. The module is told when the
* transient is resumed, or before that where an 'altermod' of any model
* has made the temperature update of every device, and says anew which of
* its ties are on. The nodes and the branches of the instance are those of
* the setup. Where the module has a tie that the setup did not have, or
* has taken one back, the circuit is another one than the module and its
* values would be wrong: the transient is not resumed, and an error names
* the first such instance of the module, the two nodes, and what the
* module says now and said in the setup. An analysis that is run anew
* sets the circuit up for the module as it is.
*
* tieres_cur.osdi is tieres.va built with the compiler of this fork, and
* coltemp_up.osdi is coltemp.va built with the release v24.0.2mob of
* OpenVAF-Reloaded (README has both, and what each wrote). The decks have
* 3 V at a and 1 kOhm from b to the reference node; those with a
* transient have a diode beside that, for its model.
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
*   col_res   col_temp under a real parameter, n at a with r = 0, and r
*             Ohm from a to n otherwise: 1 V at b with 1 kOhm, 0.6 V with
*             3 kOhm
*
* A. collapse-temp-stop.cir, a transient that is set up at 27 degrees with
*    the tie and stopped at 1 ms. 'alter' gives the instance a temperature
*    at which the module has taken the tie back, and 'altermod' makes the
*    temperature update. The branch of the loader is there: the error
*    says that the module does not join a and b at that temperature and
*    did in the setup, with the two temperatures, and the transient ends
*    where it was stopped. A transient that is run anew is set up for the
*    module as it is: 1.2 V.
* B. The same deck, set up where the tie is off ('option temp'), and the
*    instance is given 27 degrees. No branch was made: the error says
*    that the module joins a and b there and did not in the setup.
* C. is collapse-temp-up.cmd, with the library of the release.
* D. No message where the circuit is what the module is. tie_hot in an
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
*    between two resistors. The two are one node: the error names a and n.
* F. collapse-temp-stop-two.cir, two instances of tie_hot and one of
*    tie_temp, each given 127 degrees: one error for the module, which
*    names the first instance and says that it is one of two, and none
*    for tie_temp.
* G. collapse-temp-res.cir, col_res with r = 0 in 'sens v(b)'. The
*    analysis moves r, the module takes its tie back, and the analysis
*    puts r back: nothing is said. What the analysis has for the source
*    is held, 0.5; what it has for r is not (issue 0118, "Also Met, Not
*    Changed").
* H. collapse-temp-stop.cir, set up at 17 degrees with the tie. The
*    instance is given 77 degrees and then 127, with a temperature update
*    behind each. The module has taken the tie back at both: one error.
* I. As A, with 'alter' alone: no temperature update comes ahead of
*    'resume'. The instance is told its temperature when the transient is
*    resumed, and the error is the same.
* J. As A, and the instance is given 27 degrees again, with a temperature
*    update behind each 'alter'. The module is what the circuit was set up
*    for: no message, the transient goes on to its end, and b is at 3 V
*    there.
* K. collapse-temp-stop-res.cir, col_res. Set up with r = 0 and given
*    1 kOhm with 'alter' alone: the error says that the module does not
*    join a and n now and did in the setup, and names no temperature; a
*    transient that is run anew has 1 V. Set up with 1 kOhm and given
*    r = 0, with a temperature update: that the module joins them now and
*    did not.
* L. The same deck, set up with 1 kOhm and given 3 kOhm with 'alter'
*    alone. No tie is switched: no message, the transient goes on to its
*    end, and b is at 0.6 V there, with the r that the instance was given.
* M. collapse-temp-stop-same.cir, tie_hot with a and b at one node of the
*    deck, given a temperature at which the module has taken the tie
*    back. The tie joins nothing that the deck has not joined: no message,
*    the transient goes on, and the module takes its 2 mA at c throughout.
* N. tie-source-res.cir, tie_res set up with 1 kOhm and given r = 0 with
*    'alter' alone. The current of the branch is an unknown of the setup
*    and the module's own equation is the tie from there on: no message,
*    the transient goes on, and b is at 3 V at its end.
* A, B, D, E, G, I, J, L, M and N with KLU and with Sparse, F, H and the
* two of K once.
*
* The values that are held ahead of a change are those of the circuit as
* it was set up: what the transient has at the point at which it is
* stopped. Behind an error the plot ends at that point.
*
* The error is said once. The second round, with Sparse, has its hot end
* at 137 degrees in the place of 127, and the temperature of I at 157 in
* the place of 147, so that its lines are other lines than those of the
* first: collapse-temp.once holds each of them, the one of F, the one of
* H, whatever temperature it names, the two of K and the line with the
* number of instances; collapse-temp.expect the lines behind the first
* and what ngspice says of an analysis that ended so; collapse-temp.absent
* that nothing is a warning any more and that nt, nr, nq, nh2 and ns are
* not named. An operating point of D that had an error would have the
* line of A a second time.
*
* The test fails on a loader that goes on where a change which no
* analysis has announced switches a tie that the circuit does not follow,
* with a warning or without a word; on one that sees the change only
* behind a temperature update that something else has made; on one that
* looks at the temperature alone and not at a parameter; on one that
* still ends the transient where the instance has been given back what it
* was set up with; on one that takes every change of a parameter, or a
* tie between two terminals that the deck has at one node, for such a
* switch; on one that says the error more than once or for every
* instance; on one that names a branch which the module's own equation
* carries; on one that takes a parameter which a sensitivity analysis
* moves for such a change; and on one that holds the temperature or the
* ties of an earlier setup against an analysis that has set the circuit
* up anew.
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
set alone = 147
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
  let const.c = time[length(time) - 1]
  if not (const.c < 1.5m)
    print all
    echo "ERROR: A, tie_hot, $solver: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
    quit 1
  end
  set before = "$curplot"
  tran 10u 1m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, tie_hot, $solver: the transient that is run anew left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: A, tie_hot, $solver: expected v(b) = 1.2 in a transient that is run anew, at $hot degrees (off by $&const.c)"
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
  let const.c = time[length(time) - 1]
  if not (const.c < 1.5m)
    print all
    echo "ERROR: B, tie_hot, $solver: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
    quit 1
  end
  remcirc

* --- I. tie_hot: as A, and nothing makes a temperature update ahead of the resume
  source collapse-temp-stop.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: I, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: I, tie_hot, $solver: expected v(b) = 3 where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  alter nh temp = $alone
  delete all
  resume
  let const.c = 1
  let const.c = time[length(time) - 1]
  if not (const.c < 1.5m)
    print all
    echo "ERROR: I, tie_hot, $solver: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
    quit 1
  end
  remcirc

* --- J. tie_hot: as A, and given back the temperature of the setup
  source collapse-temp-stop.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: J, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: J, tie_hot, $solver: expected v(b) = 3 where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  alter nh temp = $hot
  altermod dmod is=1e-14
  alter nh temp = 27
  altermod dmod is=1e-14
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: J, tie_hot, $solver: the transient has not gone on to 2 ms (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: J, tie_hot, $solver: expected v(b) = 3 at 2 ms (off by $&const.c)"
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
  let const.c = time[length(time) - 1]
  if not (const.c < 1.5m)
    print all
    echo "ERROR: E, col_temp, $solver: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
    quit 1
  end
  remcirc

* --- L. col_res: another r that switches no tie
  source collapse-temp-stop-res.cir
  option $solver
  alter nj r = 1k
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: L, col_res, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: L, col_res, $solver: expected v(b) = 1 where the transient is stopped, with 1 kOhm (off by $&const.c)"
    quit 1
  end
  alter nj r = 3k
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: L, col_res, $solver: the transient has not gone on to 2 ms (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 0.6)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: L, col_res, $solver: expected v(b) = 0.6 at 2 ms (off by $&const.c)"
    quit 1
  end
  remcirc

* --- M. tie_hot: the two ends of the tie are one node of the deck
  source collapse-temp-stop-same.cir
  option $solver
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: M, tie_hot, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vc)[length(i(vc)) - 1] + 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: M, tie_hot, $solver: expected i(vc) = -2m where the transient is stopped, at 27 degrees (off by $&const.c)"
    quit 1
  end
  alter ns temp = $hot
  altermod dmod is=1e-14
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: M, tie_hot, $solver: the transient has not gone on to 2 ms (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(i(vc)[length(i(vc)) - 1] + 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: M, tie_hot, $solver: expected i(vc) = -2m at 2 ms (off by $&const.c)"
    quit 1
  end
  remcirc

* --- N. tie_res: a branch of the module's own that a parameter makes a tie
  source tie-source-res.cir
  option $solver
  alter nr r = 1k
  stop when time > 1m
  set before = "$curplot"
  tran 10u 2m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: N, tie_res, $solver: the transient left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 1.5)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: N, tie_res, $solver: expected v(b) = 1.5 where the transient is stopped, with 1 kOhm (off by $&const.c)"
    quit 1
  end
  alter nr r = 0
  delete all
  resume
  let const.c = 1
  let const.c = abs(time[length(time) - 1] - 2m)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: N, tie_res, $solver: the transient has not gone on to 2 ms (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[length(v(b)) - 1] - 3)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: N, tie_res, $solver: expected v(b) = 3 at 2 ms (off by $&const.c)"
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
  set alone = 157
  set up = 110
  set down = -110
end

* --- F. two instances of tie_hot and one of tie_temp: one error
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
let const.c = time[length(time) - 1]
if not (const.c < 1.5m)
  print all
  echo "ERROR: F: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
  quit 1
end
remcirc

* --- H. tie_hot: two temperatures at which the module has taken the tie back,
* --- one error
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
let const.c = time[length(time) - 1]
if not (const.c < 1.5m)
  print all
  echo "ERROR: H: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
  quit 1
end
remcirc

* --- K. col_res: set up with the tie, and given an r with which it is off
source collapse-temp-stop-res.cir
option klu
stop when time > 1m
set before = "$curplot"
tran 10u 2m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: K, col_res with r = 0: the transient left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(b)[length(v(b)) - 1] - 1.5)
if not (const.c < 1e-9)
  print all
  echo "ERROR: K, col_res with r = 0: expected v(b) = 1.5 where the transient is stopped, with r = 0 (off by $&const.c)"
  quit 1
end
alter nj r = 1k
delete all
resume
let const.c = 1
let const.c = time[length(time) - 1]
if not (const.c < 1.5m)
  print all
  echo "ERROR: K, col_res with r = 0: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
  quit 1
end
set before = "$curplot"
tran 10u 1m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: K, col_res with r = 0: the transient that is run anew left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(b)[length(v(b)) - 1] - 1)
if not (const.c < 1e-9)
  print all
  echo "ERROR: K, col_res with r = 0: expected v(b) = 1 in a transient that is run anew, with 1 kOhm (off by $&const.c)"
  quit 1
end
remcirc

* --- K. col_res: set up without the tie, and given the r with which it is on
source collapse-temp-stop-res.cir
option sparse
alter nj r = 1k
stop when time > 1m
set before = "$curplot"
tran 10u 2m
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: K, col_res with 1 kOhm: the transient left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(b)[length(v(b)) - 1] - 1)
if not (const.c < 1e-9)
  print all
  echo "ERROR: K, col_res with 1 kOhm: expected v(b) = 1 where the transient is stopped, with 1 kOhm (off by $&const.c)"
  quit 1
end
alter nj r = 0
altermod dmod is=1e-14
delete all
resume
let const.c = 1
let const.c = time[length(time) - 1]
if not (const.c < 1.5m)
  print all
  echo "ERROR: K, col_res with 1 kOhm: the transient has gone on to $&const.c s, in a circuit that is not what the module is"
  quit 1
end
remcirc

echo "INFO: a tie that a change behind the setup switches, and that no analysis has announced, ends the analysis with an error that names it, once"
quit 0
