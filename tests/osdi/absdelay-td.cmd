* absdelay() without maxdelay keeps the delay it is first evaluated with
*
* The Verilog-AMS LRM (4.5.7): "If maxdelay is not specified, the value of
* td when the absdelay() is first evaluated shall be used and any future
* changes to td shall be ignored." With maxdelay the delay may change, and
* is maxdelay at most. The first evaluation of a transient is its operating
* point; with uic there is none, and it is the first timepoint.
*
* absdelay_var.va has one call of each kind on one input, and the delay of
* both is 1 ns/V * V(ctl). The input m is 1 V at time 0 and rises by 1 V/ns.
* The control s rises by 1 V between 4 ns and 4.001 ns, so the delay would
* be 1 ns longer from there (absdelay-td.cir):
*   os   no maxdelay: the input of the delay of the first point before, at
*        every timepoint
*   osm  maxdelay 10 ns: the input of the delay of that timepoint before
*   ol   no maxdelay, as os, in a model whose other call is limited
*   olm  maxdelay 1.5 ns: as osm, with a delay of 1.5 ns at most
*   ok, okm  the same two calls on a control that does not change
* The input is linear, so the interpolation of the delay line is exact and
* every output is asserted to 1 nV at every timepoint. The test also holds
* what it stands on: that the control changes by 1 V, with at least 100
* timepoints before and after, and that this moves the output by 1 V.
*
* Run 1 is one transient from the operating point, where the delay is 1 ns.
* It is suspended behind 5 ns, where the delay would be 2 ns, and resumed:
* a transient that is resumed keeps the delay of its first point.
*
* Runs 2 to 4 are the three transients of absdelay-td-run.cir, which one
* 'run' takes after one setup of the circuit: from the operating point, with
* uic and from the operating point again. A new analysis keeps a delay of
* its own: 1 ns from the operating point and 2 ns with uic, where the
* control is 2 V at the first timepoint (the deck says how). Its plots are
* read from the last one back, as in absdelay-start.cmd.
*
* A delay that is ignored is named in a warning, once per instance and
* analysis: absdelay-td.expect, .once and .absent hold that, see
* tests/bin/check_osdi.sh. The instances of run 1 are named once although
* that transient is taken in two parts.
*
* Last, an ac analysis of the first circuit. A small-signal analysis has one
* point, its operating point, and the delay of that one is the delay of
* both calls: 1 ns, and not the 2 ns the transient before it ended with.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi absdelay_var_compact.osdi

* defined before the first analysis, so that they are not vectors of one plot
let run = 1
let isuic = 0
* it is set to 0 before every analysis and stays 0 if that one leaves no
* vectors: a check on a vector that does not exist would pass
let ran = 0

* --- run 1: suspended behind 5 ns and resumed ------------------------------
source absdelay-td.cir
stop when time gt 5n
tran 5p 8n
let ran = length(time)
if ran < 2
  echo "ERROR: run 1: the transient did not run"
  quit 1
end
let tsus = time[ran - 1]
if tsus <= 5n or tsus > 5.1n
  echo "ERROR: run 1: the last point is at $&tsus s, expected the transient to be suspended just behind 5 ns"
  quit 1
end
delete all
resume

while run <= 4
  if run = 2
    source absdelay-td-run.cir
    setplot const
    let ran = 0
    run
  end
  if run > 2
    setplot previous
  end
  let isuic = 0
  if run = 3
    let isuic = 1
  end

  let ran = length(time)
  if ran < 2
    echo "ERROR: run $&run: the transient did not run"
    quit 1
  end
  let n = length(time)
  let ix = vector(n)
  let tend = time[n - 1]
  if abs(tend - 8n) > 1e-15
    echo "ERROR: run $&run: the transient ended at $&tend s, expected 8 ns"
    quit 1
  end

  * --- the first point: time 0, or with uic the end of the first step ------
  let tfirst = time[0]
  let first = v(m)[0]
  let sfirst = v(s)[0]
  if isuic = 0
    if abs(tfirst) > 0 or abs(first - 1) > 1e-12 or abs(sfirst - 1) > 1e-9
      echo "ERROR: run $&run: the first point is at $&tfirst s with v(m) = $&first V and v(s) = $&sfirst V, expected 0 s, 1 V and 1 V"
      quit 1
    end
  else
    if tfirst < 1e-15 or tfirst > 1e-12 or abs(first - 1 - tfirst * 1e9) > 1e-12 or abs(sfirst - 2) > 1e-9
      echo "ERROR: run $&run: the first point is at $&tfirst s with v(m) = $&first V and v(s) = $&sfirst V, expected the end of the first step of a transient with uic, less than 1 ps in, the input of that time and 2 V"
      quit 1
    end
  end

  * --- the control: 1 V more, with timepoints on both sides ----------------
  let send = v(s)[n - 1]
  let nbefore = mean(time lt 4n) * n
  let nafter = mean(time gt 4.001n) * n
  if abs(send - sfirst - 1) > 1e-9 or nbefore < 100 or nafter < 100
    echo "ERROR: run $&run: v(s) goes from $&sfirst V to $&send V with $&nbefore timepoints before 4 ns and $&nafter after 4.001 ns, expected a rise of 1 V and at least 100 timepoints on either side"
    quit 1
  end

  * --- what a delay line gives: the rising input of td before, and until td
  * has passed the level of the first point. td is the delay of the first
  * point, the delay of each timepoint, that one limited to 1.5 ns, or 1 ns.
  let tdfirst = 1e-9 * sfirst
  let tdnow = 1e-9 * v(s)
  let tdlim = tdnow * (tdnow lt 1.5n) + 1.5n * (tdnow ge 1.5n)
  let ramp = 1 + (time - tdfirst) * 1e9
  let wkept = first * (ramp le first) + ramp * (ramp gt first)
  let ramp = 1 + (time - tdnow) * 1e9
  let wnow = first * (ramp le first) + ramp * (ramp gt first)
  let ramp = 1 + (time - tdlim) * 1e9
  let wlim = first * (ramp le first) + ramp * (ramp gt first)
  let ramp = 1 + (time - 1n) * 1e9
  let wone = first * (ramp le first) + ramp * (ramp gt first)
  let apart = vecmax(abs(wkept - wnow))
  if abs(apart - 1) > 1e-9
    echo "ERROR: run $&run: the delay of the first point and the delay of each timepoint give outputs that are $&apart V apart at most, expected 1 V"
    quit 1
  end

  * --- no maxdelay: the delay of the first point is kept -------------------
  let off = abs(v(os) - wkept)
  if vecmax(off) > 1e-9
    let j = vecmin(ix + n * (off le 1e-9))
    let tj = time[j]
    let vj = v(os)[j]
    let wj = wkept[j]
    let fj = wnow[j]
    echo "ERROR: run $&run: no maxdelay: v(os) is $&vj V at $&tj s, expected $&wj V, the input of $&tdfirst s before, which is the delay of the first point ($&fj V is the input of the delay of that timepoint before)"
    quit 1
  end
  let off = abs(v(ol) - wkept)
  if vecmax(off) > 1e-9
    let j = vecmin(ix + n * (off le 1e-9))
    let tj = time[j]
    let vj = v(ol)[j]
    let wj = wkept[j]
    let fj = wnow[j]
    echo "ERROR: run $&run: no maxdelay, beside a call that has one: v(ol) is $&vj V at $&tj s, expected $&wj V, the input of $&tdfirst s before, which is the delay of the first point ($&fj V is the input of the delay of that timepoint before)"
    quit 1
  end

  * --- maxdelay 10 ns: the delay follows the control -----------------------
  let off = abs(v(osm) - wnow)
  if vecmax(off) > 1e-9
    let j = vecmin(ix + n * (off le 1e-9))
    let tj = time[j]
    let vj = v(osm)[j]
    let wj = wnow[j]
    echo "ERROR: run $&run: maxdelay 10 ns: v(osm) is $&vj V at $&tj s, expected $&wj V, the input of the delay of that timepoint before"
    quit 1
  end

  * --- maxdelay 1.5 ns: the delay follows the control up to there ----------
  let off = abs(v(olm) - wlim)
  if vecmax(off) > 1e-9
    let j = vecmin(ix + n * (off le 1e-9))
    let tj = time[j]
    let vj = v(olm)[j]
    let wj = wlim[j]
    echo "ERROR: run $&run: maxdelay 1.5 ns: v(olm) is $&vj V at $&tj s, expected $&wj V, the input of the delay of that timepoint before, which is 1.5 ns at most"
    quit 1
  end

  * --- a control that does not change: 1 ns from both calls ----------------
  let off = abs(v(ok) - wone)
  if vecmax(off) > 1e-9
    let j = vecmin(ix + n * (off le 1e-9))
    let tj = time[j]
    let vj = v(ok)[j]
    let wj = wone[j]
    echo "ERROR: run $&run: constant control, no maxdelay: v(ok) is $&vj V at $&tj s, expected $&wj V, the input of 1 ns before"
    quit 1
  end
  let off = abs(v(okm) - wone)
  if vecmax(off) > 1e-9
    let j = vecmin(ix + n * (off le 1e-9))
    let tj = time[j]
    let vj = v(okm)[j]
    let wj = wone[j]
    echo "ERROR: run $&run: constant control, maxdelay 10 ns: v(okm) is $&vj V at $&tj s, expected $&wj V, the input of 1 ns before"
    quit 1
  end

  let run = run + 1
end

* --- small signal: the delay of the operating point, from both calls -------
* At 100 MHz a delay of 1 ns turns the input by a tenth of a turn.
source absdelay-td.cir
setplot const
let ran = 0
ac lin 1 100meg 100meg
let ran = length(frequency)
if ran < 1
  echo "ERROR: ac: the analysis did not run"
  quit 1
end
let wre = cos(0.2 * pi)
let wim = 0 - sin(0.2 * pi)
let gre = real(v(os)[0])
let gim = imag(v(os)[0])
if abs(gre - wre) > 1e-9 or abs(gim - wim) > 1e-9
  echo "ERROR: ac: no maxdelay: v(os) is $&gre and $&gim j at 100 MHz, expected $&wre and $&wim j, the input turned by the 1 ns of the operating point"
  quit 1
end
let gre = real(v(osm)[0])
let gim = imag(v(osm)[0])
if abs(gre - wre) > 1e-9 or abs(gim - wim) > 1e-9
  echo "ERROR: ac: maxdelay 10 ns: v(osm) is $&gre and $&gim j at 100 MHz, expected $&wre and $&wim j, the input turned by the 1 ns of the operating point"
  quit 1
end

echo "INFO: absdelay() without maxdelay kept the delay of its first point, and with maxdelay followed its delay"
quit 0
