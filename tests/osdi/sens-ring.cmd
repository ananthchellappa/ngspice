* A sensitivity analysis of a parameter that is 0 in the deck and is one
* of three ties in a ring inside a Verilog-A module
*
* rp_ring of sensapart.va is ap_two with a third tie: r1 Ohm from a to
* n1, r2 Ohm from n1 to n2 and r3 Ohm from a to n2, each a tie where it
* is 0. With the three at 0 both inner nets are at a. The sensitivity
* analysis moves one of the three by 1e-6, and the module then has 1e6 S
* in the place of that tie; the other two hold the nets together still,
* no current flows through the one that is moved, and nothing changes: 0
* for each. A load of the instance with the moved value has the 1e6 S
* between two nets of one node, where it is nothing, and beside it the
* other entries of the instance have lost seven digits: the analysis
* printed that rounding for the parameter, 0.056 where 0 is right.
*
* sensapart_compact.osdi is sensapart.va built with OpenVAF-Reloaded at
* its commit ab1a0664 (README).
*
* sens-ring.cir is the deck of sens-apart-two.cir with rp_ring: rs, the
* 1 kOhm of the deck, between 3 V and a, 2 kOhm from n1 and 1 kOhm from
* n2 to b, and 1 kOhm with 1 uF from b to the reference node. 0 for r1,
* r2 and r3 at DC and at two frequencies, held as a magnitude below 1e-12
* of what the analysis has for rs, -3 * 1k / (8k/3)^2 = -27/64 mV per
* Ohm, and -zb / (zb + 1k + 2k/3)^2 at the two frequencies, zb being the
* two at b. With KLU and with Sparse. sens-ring.absent holds that no line
* says of a parameter that it is not worked out: the 0 is the value.
*
* It fails on a ngspice that loads the instance with the moved value:
* 5.6e-2, 4.2e-2 and 4.6e-2 for the three at DC, and (6.4e-3, -5.8e-3)
* for r1 at the first frequency.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi sensapart_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let c = 1
let d = 1

foreach solver klu sparse
  source sens-ring.cir
  option $solver
  set before = "$curplot"
  sens v(b)
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the sensitivity analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = (abs(nq_r1) + abs(nq_r2) + abs(nq_r3)) / abs(rs)
  let const.d = 1
  let const.d = abs(rs * 64k / 27 + 1)
  if not (const.c < 1e-12)
    print nq_r1 nq_r2 nq_r3 rs
    echo "ERROR: $solver: expected a sensitivity of v(b) of 0 to r1, r2 and r3 of a ring of three ties, as the other two hold the nets together still (their magnitudes are $&const.c of that of rs together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print nq_r1 nq_r2 nq_r3 rs
    echo "ERROR: $solver: expected a sensitivity of v(b) to rs of -27/64 m (off by $&const.d of it)"
    quit 1
  end

  set before = "$curplot"
  sens v(b) ac lin 2 159.15494309189535 1591.5494309189535
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac sensitivity analysis left no plot"
    quit 1
  end
  let zb = 1k / (1 + j(2 * pi * frequency * 1m))
  let want = -zb / (zb + 1k + 2k / 3)^2
  let const.c = 1
  let const.c = vecmax((abs(nq_r1) + abs(nq_r2) + abs(nq_r3)) / abs(rs)) + abs(length(nq_r1) - 2)
  let const.d = 1
  let const.d = vecmax(abs(rs - want) / abs(want))
  if not (const.c < 1e-12)
    print nq_r1 nq_r2 nq_r3 rs
    echo "ERROR: $solver: expected a sensitivity of v(b) of 0 at each of two frequencies to r1, r2 and r3 of a ring of three ties (their magnitudes are $&const.c of that of rs together)"
    quit 1
  end
  if not (const.d < 1e-4)
    print rs want
    echo "ERROR: $solver: expected a sensitivity of v(b) to rs of -zb / (zb + 1k + 2k/3)^2 at each of two frequencies (off by $&const.d of it)"
    quit 1
  end
  remcirc
end

echo "INFO: a parameter of a Verilog-A module that is 0 in the deck and is one of three ties in a ring has a sensitivity of 0, as the other two hold the nets together, at DC and at two frequencies, with KLU and with Sparse"
quit 0
