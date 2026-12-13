* A voltage source across the two terminals of a tie is a loop of two
* voltage sources: ngspice says that the matrix is singular, as it does
* of two voltage sources side by side, and the next circuit is solved
*
* collapse_compact.osdi: see collapse-ref.cmd, and collapse-open.cmd for
* the branch of 0 V with which the loader carries out a tie between two
* terminals. The branch is a voltage source of 0 V between two nodes of
* the circuit. A deck that has a voltage source between the same two
* nodes, or an inductor, which is one at DC, has two of them in a loop,
* and no current of the loop is determined: the matrix is singular. That
* is the circuit of the module, which has a wire there, and ngspice
* answers it as it answers two voltage sources side by side. Such a deck
* ran while the tie was left open. What it needs is the source taken
* out, or a resistor in series with it.
*
* collapse-branch-loop.cir: n1 is V(a, b) <+ 0 as in collapse-open.cir,
* with vs, 0 V, between a and b. The operating point analysis is run with
* KLU and with Sparse. Each says that the matrix is singular and names
* one of the two currents of the loop, and goes through its other ways to
* an operating point. With KLU none of them gets there, and the analysis
* ends with no point in its plot. With Sparse the last of them does, the
* transient that ngspice runs in the place of the operating point: it
* has the potentials of the circuit, 0.4998750 V at a and at b, and two
* currents of half an ampere in the loop that mean nothing but for their
* sum, the 0.4998750 mA that leave b. Two plain sources of 0 V side by
* side in this network have the same from both solvers. So a round that
* has values is held to these, and one that has none is right as well.
* Then collapse-branch-alter.cir is read, whose n2 has the tie and no
* source across it, and is solved.
*
* collapse-branch-loop.expect holds what is printed. The test fails on a
* loader that leaves the tie open or takes its branch out where a source
* is across it, since nothing is singular then, on values that are not
* those of the circuit, and on a simulator that does not come back from
* the loop.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1
let ran = 0
let rp = 1 / (1m + 0.5u)
let want = rp / (1k + rp)

foreach solver klu sparse
  source collapse-branch-loop.cir
  option $solver
  op
* An analysis that ended without an operating point has begun its plot
* and has no point in it. Nothing can be read from a vector without
* values: the 'let' below is refused then, and ran stays 0.
  let const.ran = 0
  let const.ran = length(v(a))
  if const.ran > 0
    let const.c = 1
    let const.c = abs(v(a) - want) + abs(v(b) - want)
    let const.d = 1
    let const.d = 1k * abs(i(n1#tie:a:b) + i(vs) - want / 1k)
    if not (const.c + const.d < 1e-6)
      print all
      echo "ERROR: $solver: the loop of two voltage sources has an operating point: expected v(a) = v(b) = $&want (off by $&const.c) and 0.499875 mA in i(n1#tie:a:b) and vs together (off by $&const.d mA)"
      quit 1
    end
  end
  remcirc
end

* --- the next circuit
source collapse-branch-alter.cir
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis behind the loop left no plot"
  quit 1
end
let const.c = 1
let const.c = abs(v(a2) - want) + abs(v(b2) - want) + 1k * abs(i(n2#tie:a:b) - want / 1k)
if not (const.c < 1e-9)
  print all
  echo "ERROR: behind the loop: expected v(a2) = v(b2) = $&want with 0.499875 mA in the tie (off by $&const.c)"
  quit 1
end

echo "INFO: a voltage source across a tie between two terminals is a singular matrix, as two voltage sources side by side are, and the next circuit is solved"
quit 0
