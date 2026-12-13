* A net inside an instance of a module as the output of an analysis
*
* unconn_compact.osdi: see unconn-op.cmd. The module unconn_eight is a
* divider, 2 mS from a to its net mid and 3 mS from mid to b. mid is a net
* inside the instance: the unknown n1#mid, which the instance makes when
* the circuit is set up and takes away when it is taken down.
*
* instance-net.cir: 1 V at in, 100 Ohm to a, the instance from a to
* ground. 1/933.33 A flows and mid is at 0.357143 V. The transfer function
* from va to n1#mid is that number, the resistance seen at mid is 600 Ohm
* beside 333.33 Ohm, 214.2857 Ohm, and the one seen by va 933.33 Ohm. The
* sensitivity of v(n1#mid) to va is the transfer function and the one to
* r1 is v(n1#mid) * i(va) / v(in). The only noise is that of r1, which
* reaches mid as the source does: sqrt(4 k T * 100) times the transfer
* function. Each analysis is run with KLU and with Sparse, as the first
* analysis of the circuit, behind an operating point and behind a sweep,
* and its numbers are compared with those of an operating point that is
* solved behind it. instance-net-card.cir has the transfer function on a
* card.
*
* The test fails on a ngspice in which the name of a net that does not
* exist yet is made into a node of the netlist, and the instance then
* makes a second node of that name for its net: as the first analysis of
* a circuit and on a card the output is the node that nothing is
* connected to, a transfer function of 0 and a resistance of 1 Ohm.
* Behind another analysis the command finds the net of the instance,
* which is freed and made again before the analysis reads it: what such a
* run gives is not defined.
*
* instance-net-tied.cir: with tie = 1 the instance has the one unknown
* n1#f0 and no net n1#mid. An analysis on n1#f0 gives the numbers above.
* One on n1#mid ends with an error that names the analysis and the net,
* which instance-net.once holds, makes no plot, and ngspice goes on.
*
* instance-net-alter.cir: tie of the model is changed between three
* transfer functions on n2#mid. The instance has the net, has it not and
* has it again, and the command works, is refused and works again. The
* test fails on a ngspice that still takes the name for a net of the
* instance when the instance has stopped having it: a transfer function
* of 0 and 1 Ohm.
*
* See transition-ramp.cmd for how this directory asserts, and unconn-op.cmd
* for the checks: the plot of an analysis is a new one, what a check
* compares is seeded with a number that fails it, and a check passes where
* the difference is below the bound, so that a value that is not a number
* fails it.

set prompt = ""
set num_threads = 1
osdi unconn_compact.osdi
let g = 0
let ri = 0
let ro = 0
let s1 = 0
let s2 = 0
let c = 1

foreach solver klu sparse
  foreach pre 0 1 2

* ---- tf: the transfer function and the two resistances -----------------
    source instance-net.cir
    option $solver
    set when = "as the first analysis"
    if $pre = 1
      set when = "behind an op"
      op
    end
    if $pre = 2
      set when = "behind a sweep"
      dc va 0 1 0.5
    end
    let const.g = 0
    let const.ri = 0
    let const.ro = 0
    set before = "$curplot"
    tf v(n1#mid) va
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: instance-net, $solver, $when: tf v(n1#mid) va left no plot"
      quit 1
    end
    let const.g = transfer_function
    let const.ri = va#input_impedance
    let const.ro = output_impedance_at_v(n1#mid)
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: instance-net, $solver, $when: the operating point behind the tf left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(n1#mid) - 0.357142857) + abs(const.g - v(n1#mid) / v(in)) + abs(const.ri + v(in) / i(va)) / 933 + abs(const.ro - 214.285714) / 214
    if not (const.c < 1e-6)
      print all
      echo "ERROR: instance-net, $solver, $when: tf v(n1#mid) va gives $&const.g, $&const.ri Ohm at va and $&const.ro Ohm at mid; expected 0.357143, 933.333 and 214.286, and v(n1#mid) = 0.357143 behind it (off by $&const.c)"
      quit 1
    end
    remcirc

* ---- sens: to the source and to r1 -------------------------------------
    source instance-net.cir
    option $solver
    if $pre = 1
      op
    end
    if $pre = 2
      dc va 0 1 0.5
    end
    let const.s1 = 0
    let const.s2 = 0
    set before = "$curplot"
    sens v(n1#mid)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: instance-net, $solver, $when: sens v(n1#mid) left no plot"
      quit 1
    end
    let const.s1 = va
    let const.s2 = r1
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: instance-net, $solver, $when: the operating point behind the sens left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(n1#mid) - 0.357142857) + abs(const.s1 - v(n1#mid) / v(in)) + 1k * abs(const.s2 - v(n1#mid) * i(va) / v(in))
    if not (const.c < 1e-6)
      print all
      echo "ERROR: instance-net, $solver, $when: sens v(n1#mid) gives $&const.s1 for va and $&const.s2 for r1; expected 0.357143 and -3.82653e-04, and v(n1#mid) = 0.357143 behind it (off by $&const.c)"
      quit 1
    end
    remcirc

* ---- noise: that of r1 at mid ------------------------------------------
    source instance-net.cir
    option $solver
    if $pre = 1
      op
    end
    if $pre = 2
      dc va 0 1 0.5
    end
    let const.g = 0
    set before = "$curplot"
    noise v(n1#mid) va lin 1 1k 1k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: instance-net, $solver, $when: noise v(n1#mid) va left no plot"
      quit 1
    end
    let const.g = onoise_spectrum
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: instance-net, $solver, $when: the operating point behind the noise left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(n1#mid) - 0.357142857) + abs(const.g / (sqrt(4 * boltz * 300.15 * 100) * v(n1#mid) / v(in)) - 1)
    if not (const.c < 1e-4)
      print all
      echo "ERROR: instance-net, $solver, $when: noise v(n1#mid) va gives an output noise of $&const.g; expected 4.5981e-10, and v(n1#mid) = 0.357143 behind it (off by $&const.c)"
      quit 1
    end
    remcirc
  end

* ---- the analysis on a card of the deck --------------------------------
  source instance-net-card.cir
  option $solver
  let const.g = 0
  let const.ro = 0
  set before = "$curplot"
  run
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: instance-net-card, $solver: the card .tf v(n1#mid) va left no plot"
    quit 1
  end
  let const.g = transfer_function
  let const.ro = output_impedance_at_v(n1#mid)
  let const.c = 1
  let const.c = abs(const.g - 0.357142857) + abs(const.ro - 214.285714) / 214
  if not (const.c < 1e-6)
    echo "ERROR: instance-net-card, $solver: the card .tf v(n1#mid) va gives $&const.g and $&const.ro Ohm at mid; expected 0.357143 and 214.286 (off by $&const.c)"
    quit 1
  end
  remcirc

* ---- instance-net-tied.cir: the one unknown of the instance ------------
  source instance-net-tied.cir
  option $solver
  let const.g = 0
  let const.ro = 0
  set before = "$curplot"
  tf v(n1#f0) va
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: instance-net-tied, $solver: tf v(n1#f0) va left no plot"
    quit 1
  end
  let const.g = transfer_function
  let const.ro = output_impedance_at_v(n1#f0)
  let const.c = 1
  let const.c = abs(const.g - 0.357142857) + abs(const.ro - 214.285714) / 214
  if not (const.c < 1e-6)
    echo "ERROR: instance-net-tied, $solver: tf v(n1#f0) va gives $&const.g and $&const.ro Ohm at the net; expected 0.357143 and 214.286 (off by $&const.c)"
    quit 1
  end
  remcirc
end

* ---- instance-net-tied.cir: a net that the instance does not have ------
* tf as the first analysis of the circuit, sens and noise behind an
* operating point: none makes a plot, and the circuit is solved behind
* each.
source instance-net-tied.cir
option klu
set before = "$curplot"
tf v(n1#mid) va
set same = 0
strcmp same "$curplot" "$before"
if $same ne 0
  echo "ERROR: instance-net-tied: tf on a net that the instance does not have made a plot"
  quit 1
end
foreach an 1 2
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: instance-net-tied: the operating point behind an analysis that was refused left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(n1#f0) - 0.357142857) + abs(v(a) - 0.892857143)
  if not (const.c < 1e-6)
    print all
    echo "ERROR: instance-net-tied: behind an analysis that was refused, expected v(n1#f0) = 0.357143 and v(a) = 0.892857 (off by $&const.c)"
    quit 1
  end
  set before = "$curplot"
  if $an = 1
    sens v(n1#mid)
  else
    noise v(n1#mid) va lin 1 1k 1k
  end
  set same = 0
  strcmp same "$curplot" "$before"
  if $same ne 0
    echo "ERROR: instance-net-tied: analysis $an on a net that the instance does not have made a plot"
    quit 1
  end
end

* ---- instance-net-alter.cir: a net that goes and comes with a parameter -
* Step 1, tie = 0: the instance has the net n2#mid and tf gives its
* numbers. Step 2, tie = 1: the instance has no such net, tf makes no plot
* and the circuit is solved behind it. Step 3, tie = 0 again: the numbers
* of step 1.
foreach solver klu sparse
  source instance-net-alter.cir
  option $solver
  foreach step 1 2 3
    if $step = 2
      altermod m1 tie = 1
    end
    if $step = 3
      altermod m1 tie = 0
    end
    let const.g = 0
    let const.ro = 0
    set before = "$curplot"
    tf v(n2#mid) va
    set same = 0
    strcmp same "$curplot" "$before"
    if $step = 2
      if $same ne 0
        print all
        echo "ERROR: instance-net-alter, $solver: with tie = 1 the instance has no net n2#mid, and tf v(n2#mid) va made a plot"
        quit 1
      end
      set before = "$curplot"
      op
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: instance-net-alter, $solver: the operating point behind the tf that was refused left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(v(n2#f0) - 0.357142857) + abs(v(a) - 0.892857143)
      if not (const.c < 1e-6)
        print all
        echo "ERROR: instance-net-alter, $solver: behind the tf that was refused, expected v(n2#f0) = 0.357143 and v(a) = 0.892857 (off by $&const.c)"
        quit 1
      end
    else
      if $same eq 0
        echo "ERROR: instance-net-alter, $solver, step $step: tf v(n2#mid) va left no plot"
        quit 1
      end
      let const.g = transfer_function
      let const.ro = output_impedance_at_v(n2#mid)
      let const.c = 1
      let const.c = abs(const.g - 0.357142857) + abs(const.ro - 214.285714) / 214
      if not (const.c < 1e-6)
        echo "ERROR: instance-net-alter, $solver, step $step: tf v(n2#mid) va gives $&const.g and $&const.ro Ohm at the net; expected 0.357143 and 214.286 (off by $&const.c)"
        quit 1
      end
    end
  end
  remcirc
end

echo "INFO: an analysis works on a net inside an instance of a module, and refuses a net that the instance does not have"
quit 0
