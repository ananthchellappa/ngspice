* A tie that the temperature switches in a sweep, in the library of the
* release compiler: a branch of the module that comes on behind the setup
* is the module's to carry, with no warning, and the loads look at its
* equation from there on
*
* collapse-temp.cmd has what the warning is for, and the same decks with
* the library of this fork's compiler. tieres_up.osdi is tieres.va built
* with the release that this compiler comes from (README has both). A
* card finds a module by its name, and the two libraries have the same
* modules: each has a test of its own.
*
* In this library tie_hot has the current of its source, flow(a,b), at
* the reference node while the tie is on, as it has the current of a tie
* (tie-source.cmd). Set up with the tie, the instance has that node for
* the branch, and the loads look at its equation: tie-source.cmd holds
* the sweep that starts at 127 degrees in such a setup, which is right at
* its first point and ends with an error at the second.
*
* C. tie-source-hot.cir, set up where the tie is off ('option temp') and
*    swept down to 27 degrees. The setup has no tie. At 27 degrees the
*    module says of flow(a,b), which is an unknown of that setup, what it
*    says of the current of a tie between a and b: the instance has it as
*    a branch of the module from there on, and the loads look at its
*    equation. It is that of the source, the source alone joins a and b,
*    and the sweep ends at that point with the error of tie-source.cmd.
*    1.2 V at the first point, which is right, is held, and that the sweep
*    has no second point.
* D. tie-source-temp.cir, tie_temp in a sweep from 27 degrees to above
*    350 K, and set up above 350 K and swept down. The branch is the
*    module's and its equation follows the temperature, with the tie of
*    the setup and with the tie that comes on behind it: 3 V and 1.5 V,
*    1.5 V and 3 V, no warning and no error.
* Each with KLU and with Sparse, the second round with its hot end at 137
* degrees in the place of 127. collapse-temp-up.expect holds the error of
* C, and collapse-temp-up.absent that no warning names nh or nt and no
* error nt.
*
* The test fails on a loader that goes on without a word where a sweep
* of the temperature brings on a tie which the setup did not have and
* which the module's equation does not make, on one that only warns
* there, and on one that warns of a branch which the module's own
* equation carries.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
* A sweep that takes a quarter of a second of processor time reports how
* far it is, on a line without an end, and what is printed next is then
* not at the start of a line. A run under valgrind is that slow.
set norefvalue
osdi tieres_up.osdi
let c = 1
let ran = 0
set hot = 127
set up = 100
set down = -100

foreach solver klu sparse

* --- C. tie_hot: set up without the tie, swept to where it is on
  source tie-source-hot.cir
  option $solver
  option temp=$hot
  set before = "$curplot"
  dc temp $hot 27 $down
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, tie_hot, $solver: the sweep of the temperature left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b)[0] - 1.2)
  if not (const.c < 1e-9)
    print all
    echo "ERROR: C, tie_hot, $solver: expected v(b) = 1.2 at $hot degrees, where the circuit was set up (off by $&const.c)"
    quit 1
  end
  let const.ran = 2
  let const.ran = length(v(b))
  if not (const.ran < 2)
    print all
    echo "ERROR: C, tie_hot, $solver: the sweep from $hot degrees has a point at 27. The module has its tie there, which the setup did not have and which the equation of flow(a,b) does not make: v(b) at that point is not a solution"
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

* the hot end of the second round
  set hot = 137
  set up = 110
  set down = -110
end

echo "INFO: with the library of the release compiler, a branch of the module that a sweep of the temperature brings on behind the setup has no warning, is right where its equation is the tie and ends the sweep with an error where it is not, with KLU and with Sparse"
quit 0
