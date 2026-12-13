* The branch of a tie between two terminals is made by the setup that
* finds the tie on, and is gone in the one that finds it off
*
* collapse_compact.osdi: see collapse-ref.cmd, and collapse-open.cmd for
* the branch of 0 V with which the loader carries out a tie between two
* terminals. Which ties are on is the instance's to say at its setup, and
* the branch is an unknown of that setup: the next one makes the unknowns
* of the instance anew.
*
* collapse-branch-alter.cir: two instances of one model of
*   if (tie) V(a, b) <+ 0;
* each with 1 V behind 1 kOhm at a and 1 kOhm from b to the reference
* node, and the 2 MOhm of the module from a to the reference node. With
* the tie, a and b are at 0.4998750 V and the tie has 0.4998750 mA; without
* it a is at 0.9995002 V and b at 0. n1 has tie = 0 in the deck and n2 has
* tie = 1.
*   1. the deck:                 n1 open, n2 tied
*   2. alter n1 tie = 1:         both tied
*   3. a DC sweep of v1 behind that, which is a second analysis of the
*      same circuit: n1 tied at each point, with twice the values at 2 V
*   4. alter n1 tie = 0:         n1 open, n2 tied
*   5. alter n1 tie = 1 and n2 tie = 0:   n1 tied, n2 open
*   6. reset, which reads the deck again:   n1 open, n2 tied
* with KLU and with Sparse.
*
* The test fails on a loader that makes no such branch (step 1, n2), on
* one that keeps the branch of an earlier setup, or its matrix entries,
* when the tie is off (steps 4 to 6), and on one that does not make it
* when the tie comes on (steps 2 and 5).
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

foreach solver klu sparse
  source collapse-branch-alter.cir
  option $solver

* --- 1. the deck
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, 1: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - open) + abs(v(b1)) + 1k * abs(i(v1) + (1 - open) / 1k)
  let const.d = 1
  let const.d = abs(v(a2) - want) + abs(v(b2) - want) + 1k * abs(i(n2#tie:a:b) - want / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, 1: expected n1 open, v(a1) = $&open and v(b1) = 0 (off by $&const.c), and n2 tied, v(a2) = v(b2) = $&want with 0.499875 mA in the tie (off by $&const.d)"
    quit 1
  end

* --- 2. the tie of n1 comes on
  alter n1 tie = 1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, 2: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - want) + abs(v(b1) - want) + 1k * abs(i(n1#tie:a:b) - want / 1k) + 1k * abs(i(v1) + (1 - want) / 1k)
  let const.d = 1
  let const.d = abs(v(a2) - want) + abs(v(b2) - want) + 1k * abs(i(n2#tie:a:b) - want / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, 2: expected n1 tied, v(a1) = v(b1) = $&want with 0.499875 mA in the tie (off by $&const.c), and n2 as well (off by $&const.d)"
    quit 1
  end

* --- 3. a second analysis of that circuit
  set before = "$curplot"
  dc v1 0 2 1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, 3: the DC sweep left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1)[2] - 2 * want) + abs(v(b1)[2] - 2 * want) + 1k * abs(n1#tie:a:b#branch[2] - 2 * want / 1k) + abs(v(b1)[0])
  let const.d = 1
  let const.d = abs(v(a2)[2] - want) + abs(v(b2)[2] - want) + abs(length(v(a1)) - 3)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, 3: expected n1 tied at each of three points, with v(a1) = v(b1) = 2 * $&want at 2 V (off by $&const.c), and n2 as before (off by $&const.d)"
    quit 1
  end

* --- 4. the tie of n1 goes off
  alter n1 tie = 0
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, 4: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - open) + abs(v(b1)) + 1k * abs(i(v1) + (1 - open) / 1k)
  let const.d = 1
  let const.d = abs(v(a2) - want) + abs(v(b2) - want) + 1k * abs(i(n2#tie:a:b) - want / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, 4: expected n1 open, v(a1) = $&open and v(b1) = 0 (off by $&const.c), and n2 tied (off by $&const.d)"
    quit 1
  end

* --- 5. the two change places
  alter n1 tie = 1
  alter n2 tie = 0
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, 5: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - want) + abs(v(b1) - want) + 1k * abs(i(n1#tie:a:b) - want / 1k)
  let const.d = 1
  let const.d = abs(v(a2) - open) + abs(v(b2)) + 1k * abs(i(v2) + (1 - open) / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, 5: expected n1 tied, v(a1) = v(b1) = $&want (off by $&const.c), and n2 open, v(a2) = $&open and v(b2) = 0 (off by $&const.d)"
    quit 1
  end

* --- 6. the deck again
  reset
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver, 6: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - open) + abs(v(b1)) + 1k * abs(i(v1) + (1 - open) / 1k)
  let const.d = 1
  let const.d = abs(v(a2) - want) + abs(v(b2) - want) + 1k * abs(i(n2#tie:a:b) - want / 1k)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, 6: expected n1 open, v(a1) = $&open and v(b1) = 0 (off by $&const.c), and n2 tied, v(a2) = v(b2) = $&want (off by $&const.d)"
    quit 1
  end
  remcirc
end

echo "INFO: the branch of a tie between two terminals is there when a parameter switches the tie on and gone when it switches it off, behind alter and behind reset, with KLU and with Sparse"
quit 0
