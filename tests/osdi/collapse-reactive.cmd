* A capacitor at a net that is tied: the charge is at the node that the
* ties make of the net, in an ac analysis and in a transient
*
* collapse_compact.osdi: see collapse-ref.cmd. col_cap_ref and
* col_cap_ring have 1 uF from the terminal a to their net n2, 1 mS from a
* to n1 and to n3, 1 mS from n3 to the reference node and 1 uS from a to
* b, which is at the reference node here.
*   n1  col_cap_ref: V(n1) <+ 0; V(n1, n2) <+ 0;
*       n1 and n2 are the reference node. From a to it 1 mS, 1 uF, 0.5 mS
*       over n3 and 1 uS: Y = 1.501 mS + jw 1 uF
*   n2  col_cap_ring: V(n1, n2) <+ 0; V(n2, n3) <+ 0; V(n3, n1) <+ 0;
*       the three nets are one node. From a to it 2 mS and 1 uF, from it
*       to the reference node 1 mS, and 1 uS beside them:
*       Y = (2 mS + jw 1 uF) 1 mS / (3 mS + jw 1 uF) + 1 uS
* collapse-reactive.cir has a source for each, and the same two networks
* once more, made of resistors and a capacitor, at v3 and v4.
*
* The operating point, with 1 V: 1.501 mA for n1, with n3 at 0.5 V, and
* 2/3 mA + 1 uA for n2, with its one node at 2/3 V. The ac analysis at
* 1 kHz: the current of each source is -Y, in both parts. The transient,
* in which the sources rise from 1 V to 2 V in 1 ms: the currents of v1
* and v2 are those of v3 and v4 at every timepoint, and at the end, with
* 2 V and 1 mA into the 1 uF, v1 has 4.002 mA.
*
* The test fails on a loader that takes a net that is the reference node
* already for a node like the others (n1: the two nets are one node that
* nothing else is connected to, and the capacitor has no current), and on
* one that takes a pair that says nothing new for a new one (n2: no node
* is counted for the three nets, which are read at the reference node).
* See collapse-ref.cmd and collapse-twice.cmd.
*
* The circuit is solved with KLU and with Sparse. See collapse-ref.cmd
* for the checks.

set prompt = ""
set num_threads = 1
osdi collapse_compact.osdi
let c = 1
let d = 1

foreach solver klu sparse
  source collapse-reactive.cir
  option $solver

* --- the operating point
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = 1k * abs(i(v1) + 1.501m) + 1k * abs(i(v2) + 2m / 3 + 1u)
  let const.d = 1
  let const.d = abs(v(n1#n3) - 0.5) + abs(v(n2#n1) - 2 / 3)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, op: expected i(v1) = -1.501m, i(v2) = -0.667667m (off by $&const.c mA), v(n1#n3) = 0.5 and v(n2#n1) = 0.666667 (off by $&const.d)"
    quit 1
  end

* --- the ac analysis: the complex matrix
  set before = "$curplot"
  ac lin 1 1k 1k
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis left no plot"
    quit 1
  end
  let w = 2 * pi * 1k * 1u
  let y1 = 1.501m + j(w)
  let y2 = (2m + j(w)) * 1m / (3m + j(w)) + 1u
  let const.c = 1
  let const.c = 1k * abs(i(v1) + y1) + 1k * abs(i(v1) - i(v3))
  let const.d = 1
  let const.d = 1k * abs(i(v2) + y2) + 1k * abs(i(v2) - i(v4))
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: $solver, ac: expected i(v1) = i(v3) = -(1.501m + j 6.283185m) (off by $&const.c mA), i(v2) = i(v4) = -(0.939117m + j 0.129608m) (off by $&const.d mA)"
    quit 1
  end

* --- the transient: every timepoint
  set before = "$curplot"
  tran 10u 1m
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the transient left no plot"
    quit 1
  end
  let last = length(time) - 1
  let const.c = 1
  let const.c = 1k * vecmax(abs(i(v1) - i(v3))) + 1k * abs(i(v1)[last] + 4.002m)
  let const.d = 1
  let const.d = 1k * vecmax(abs(i(v2) - i(v4)))
  if not (const.c + const.d < 1e-9)
    print i(v1)[last] i(v2)[last] i(v3)[last] i(v4)[last]
    echo "ERROR: $solver, tran: expected i(v1) = i(v3) at every timepoint and -4.002m at the end (off by $&const.c mA), and i(v2) = i(v4) at every timepoint (off by $&const.d mA)"
    quit 1
  end
  remcirc
end

echo "INFO: a capacitor at a net that is tied has its charge at the node that the ties make of the net, in an ac analysis and in a transient, with KLU and with Sparse"
quit 0
