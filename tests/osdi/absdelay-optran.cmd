* absdelay() when the operating point is found by a transient (optran)
*
* 'optran' has the operating point looked for by a transient of its own: as
* the last resort when the iteration and the stepping of gmin and of the
* sources have failed, or at once when they are not tried, which is what
* 'optran 0 0 0 100n 10u 0' asks for here. No time passes for the circuit
* in that transient: its sources stay at their value of time 0, and it ends
* in the operating point. So absdelay() returns its input in it, as in every
* operating point, whatever its delay is and whether it has a maxdelay.
*
* The transient that asked for the operating point starts from it like from
* any other (absdelay-start.cmd, absdelay-td.cmd): until td has passed the
* output remains at the input of the operating point, and a call without
* maxdelay keeps the delay of that point. The timepoints of the search are
* not part of its history, and nothing of the search is reported: a delay
* that is ignored is named once, when the control changes at 4 ns, and never
* for the instance whose control is constant (absdelay-optran.once, .absent).
*
* The circuit is absdelay-td.cir: the input m is 1 V at time 0 and rises by
* 1 V/ns, the delay of every call is 1 ns/V * V(ctl), the control s rises by
* 1 V between 4 ns and 4.001 ns and the control k is constant.
*   os, ol   no maxdelay: the input of 1 ns before, at every timepoint
*   osm      maxdelay 10 ns: the input of the delay of that timepoint before
*   olm      maxdelay 1.5 ns: as osm, with a delay of 1.5 ns at most
*   ok, okm  the same two calls on the constant control
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi absdelay_var_compact.osdi
source absdelay-td.cir
optran 0 0 0 100n 10u 0

* it is set to 0 before every analysis and stays 0 if that one leaves no
* vectors: a check on a vector that does not exist would pass
let ran = 0

* --- the operating point: every output is the input -------------------------
op
let ran = length(v(m))
if ran < 1
  echo "ERROR: op: the analysis did not run"
  quit 1
end
let vin = v(m)[0]
if abs(vin - 1) > 1e-9
  echo "ERROR: op: v(m) is $&vin V, expected 1 V"
  quit 1
end
let apart = abs(v(os)[0] - vin) + abs(v(osm)[0] - vin) + abs(v(ol)[0] - vin)
let apart = apart + abs(v(olm)[0] - vin) + abs(v(ok)[0] - vin) + abs(v(okm)[0] - vin)
if apart > 1e-9
  let a = v(os)[0]
  let b = v(osm)[0]
  let c = v(ol)[0]
  let d = v(olm)[0]
  let e = v(ok)[0]
  let f = v(okm)[0]
  echo "ERROR: op: the outputs os, osm, ol, olm, ok, okm are $&a, $&b, $&c, $&d, $&e, $&f V, expected the input of $&vin V from every one"
  quit 1
end

* --- the transient that starts from that operating point --------------------
setplot const
let ran = 0
tran 5p 8n
let ran = length(time)
if ran < 2
  echo "ERROR: tran: the transient did not run"
  quit 1
end
let n = length(time)
let ix = vector(n)
let tfirst = time[0]
let first = v(m)[0]
let sfirst = v(s)[0]
if abs(tfirst) > 0 or abs(first - 1) > 1e-12 or abs(sfirst - 1) > 1e-9
  echo "ERROR: tran: the first point is at $&tfirst s with v(m) = $&first V and v(s) = $&sfirst V, expected 0 s, 1 V and 1 V"
  quit 1
end
let nheld = mean(time lt 1n) * n
let nbefore = mean(time lt 4n) * n
let nafter = mean(time gt 4.001n) * n
if nheld < 100 or nbefore < 100 or nafter < 100
  echo "ERROR: tran: $&nheld timepoints before 1 ns, $&nbefore before 4 ns and $&nafter after 4.001 ns, expected at least 100 of each"
  quit 1
end

let tdnow = 1e-9 * v(s)
let tdlim = tdnow * (tdnow lt 1.5n) + 1.5n * (tdnow ge 1.5n)
let ramp = 1 + (time - 1n) * 1e9
let wone = first * (ramp le first) + ramp * (ramp gt first)
let ramp = 1 + (time - tdnow) * 1e9
let wnow = first * (ramp le first) + ramp * (ramp gt first)
let ramp = 1 + (time - tdlim) * 1e9
let wlim = first * (ramp le first) + ramp * (ramp gt first)

let off = abs(v(os) - wone)
if vecmax(off) > 1e-9
  let j = vecmin(ix + n * (off le 1e-9))
  let tj = time[j]
  let vj = v(os)[j]
  let wj = wone[j]
  echo "ERROR: tran: no maxdelay: v(os) is $&vj V at $&tj s, expected $&wj V, the input of 1 ns before and until then the 1 V of the operating point"
  quit 1
end
let off = abs(v(ol) - wone)
if vecmax(off) > 1e-9
  let j = vecmin(ix + n * (off le 1e-9))
  let tj = time[j]
  let vj = v(ol)[j]
  let wj = wone[j]
  echo "ERROR: tran: no maxdelay, beside a call that has one: v(ol) is $&vj V at $&tj s, expected $&wj V, the input of 1 ns before and until then the 1 V of the operating point"
  quit 1
end
let off = abs(v(osm) - wnow)
if vecmax(off) > 1e-9
  let j = vecmin(ix + n * (off le 1e-9))
  let tj = time[j]
  let vj = v(osm)[j]
  let wj = wnow[j]
  echo "ERROR: tran: maxdelay 10 ns: v(osm) is $&vj V at $&tj s, expected $&wj V, the input of the delay of that timepoint before and until then the 1 V of the operating point"
  quit 1
end
let off = abs(v(olm) - wlim)
if vecmax(off) > 1e-9
  let j = vecmin(ix + n * (off le 1e-9))
  let tj = time[j]
  let vj = v(olm)[j]
  let wj = wlim[j]
  echo "ERROR: tran: maxdelay 1.5 ns: v(olm) is $&vj V at $&tj s, expected $&wj V, the input of the delay of that timepoint before, which is 1.5 ns at most"
  quit 1
end
let off = abs(v(ok) - wone)
if vecmax(off) > 1e-9
  let j = vecmin(ix + n * (off le 1e-9))
  let tj = time[j]
  let vj = v(ok)[j]
  let wj = wone[j]
  echo "ERROR: tran: constant control, no maxdelay: v(ok) is $&vj V at $&tj s, expected $&wj V, the input of 1 ns before"
  quit 1
end
let off = abs(v(okm) - wone)
if vecmax(off) > 1e-9
  let j = vecmin(ix + n * (off le 1e-9))
  let tj = time[j]
  let vj = v(okm)[j]
  let wj = wone[j]
  echo "ERROR: tran: constant control, maxdelay 10 ns: v(okm) is $&vj V at $&tj s, expected $&wj V, the input of 1 ns before"
  quit 1
end

echo "INFO: absdelay() returned its input in an operating point that a transient found, and the transient from it started at that input"
quit 0
