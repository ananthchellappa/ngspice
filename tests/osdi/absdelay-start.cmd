* absdelay() before td has passed: the input of the operating point
*
* In a transient absdelay(v, td) is v(t - td), and from time 0 until td has
* passed it remains at v(0) (Verilog-AMS LRM, 4.5.7): the history of the
* input before time 0 is the operating point. A transient with uic has no
* operating point and solves nothing at time 0; there the history is the
* input of the first timepoint.
*
* absdelay-tran.cmd holds the delay on an input that is 0 V at time 0, where
* a history that starts at 0 V cannot be told from one that starts at the
* input. The inputs here are not 0 V at time 0 (absdelay-start.cir):
*   oc   a constant input, td = 1 ns: the output is that level at every
*        timepoint
*   om   an input of 1 V that rises by 1 V/ns from time 0 to 3 V, td = 1 ns:
*        the output is 1 V until 1 ns and the input of 1 ns before from
*        there, and where the one hands over to the other there is no step
*   oq   the same input, td = 2 ps: less than the longest step, so the
*        delayed value is looked up inside the step that is being solved
* The input is linear between its corners and the corners are timepoints
* (the test asserts that of the one at 2 ns), so the interpolation of the
* delay line is exact and the output is asserted to 1 nV at every timepoint.
* What om and oq are compared against is the rise of the input td later,
* kept between the level of the first point and the 3 V of the end; the test
* also counts the timepoints in each of these three parts, so that none of
* them is missing from the comparison.
*
* Decks 1 and 2 take three transients each, every one a command of its own:
*   run 1   from the operating point, the constant input at 1 V
*   run 2   the same again with the constant input at 2 V: a second
*           transient starts with a history of its own
*   run 3   with uic, the constant input at 3 V. There is no point at time
*           0. The first one is a fraction of a picosecond in, where the
*           rising input is already above 1 V, and that is the level its
*           outputs keep until td has passed.
* Deck 2, absdelay-start-ltra.cir, is the circuit of deck 1 beside a
* lossless line. The delay line looks its input up in the list of the
* timepoints of the transient, which the transient keeps itself if there is
* an LTRA line in the circuit and which the OSDI loader makes if there is
* not.
*
* Deck 3, absdelay-start-run.cir, is the circuit of deck 1 with the constant
* input at 4 V and three transients of its own, which one 'run' takes after
* one setup of the circuit: from the operating point, with uic, and from
* the operating point again. The history buffers are the same ones for all
* three, and the level the history starts at is not: 1 V on the rising
* input from the operating point, the input of the first timepoint with
* uic. Its plots are read from the last one back: run 1 is the transient
* that was taken last. These transients end at 1.9 ns, on the delayed rise
* and before the corner of the input (the deck says why), so the third part
* is not there to be counted.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi absdelay_compact.osdi

* defined before the first analysis, so that they are not vectors of one plot
let deck = 1
let run = 1
let level = 0
let isuic = 0
* it is set to 0 before every analysis and stays 0 if that one leaves no
* vectors: a check on a vector that does not exist would pass
let ran = 0

while deck <= 3
  if deck = 1
    source absdelay-start.cir
  end
  if deck = 2
    source absdelay-start-ltra.cir
  end
  if deck = 3
    source absdelay-start-run.cir
  end

  let run = 1
  while run <= 3
    if deck < 3
      setplot const
      let ran = 0
      let level = run
      if run = 1
        let isuic = 0
        alter vc dc = 1
        tran 5p 6n
      end
      if run = 2
        let isuic = 0
        alter vc dc = 2
        tran 5p 6n
      end
      if run = 3
        let isuic = 1
        alter vc dc = 3
        tran 5p 6n uic
      end
    else
      let level = 4
      if run = 1
        let isuic = 0
        setplot const
        let ran = 0
        run
      end
      if run = 2
        let isuic = 1
        setplot previous
      end
      if run = 3
        let isuic = 0
        setplot previous
      end
    end
    let ran = length(time)
    if ran < 2
      echo "ERROR: deck $&deck, run $&run: the transient did not run"
      quit 1
    end
    let n = length(time)
    let ix = vector(n)

    * --- the first point: time 0, or with uic the end of the first step ------
    let tfirst = time[0]
    let first = v(m)[0]
    if isuic = 0
      if abs(tfirst) > 0 or abs(first - 1) > 1e-12
        echo "ERROR: deck $&deck, run $&run: the first point is at $&tfirst s with v(m) = $&first V, expected 0 s and 1 V"
        quit 1
      end
    else
      if tfirst < 1e-15 or tfirst > 1e-12 or abs(first - 1 - tfirst * 1e9) > 1e-12
        echo "ERROR: deck $&deck, run $&run: the first point is at $&tfirst s with v(m) = $&first V, expected the end of the first step of a transient with uic, less than 1 ps in, and the input of that time"
        quit 1
      end
    end

    let tcorner = vecmin(abs(time - 2n))
    if deck < 3
      if tcorner > 1e-18
        echo "ERROR: deck $&deck, run $&run: the nearest timepoint is $&tcorner s away from the corner of the rising input at 2 ns, expected one on it"
        quit 1
      end
    end

    * --- oc: a constant input, td = 1 ns --------------------------------------
    let lo = vecmin(v(oc))
    let hi = vecmax(v(oc))
    if abs(lo - level) > 1e-9 or abs(hi - level) > 1e-9
      echo "ERROR: deck $&deck, run $&run: constant input of $&level V, td = 1 ns: v(oc) is between $&lo V and $&hi V, expected $&level V at every timepoint"
      quit 1
    end

    * --- om: a rising input, td = 1 ns ----------------------------------------
    let ramp = 1 + (time - 1n) * 1e9
    let want = first * (ramp le first) + ramp * (ramp gt first) * (ramp lt 3) + 3 * (ramp ge 3)
    let off = abs(v(om) - want)
    if vecmax(off) > 1e-9
      let j = vecmin(ix + n * (off le 1e-9))
      let tj = time[j]
      let vj = v(om)[j]
      let wj = want[j]
      echo "ERROR: deck $&deck, run $&run: rising input, td = 1 ns: v(om) is $&vj V at $&tj s, expected $&wj V"
      quit 1
    end
    let nheld = mean(ramp le first) * n
    let nrise = mean((ramp gt first) * (ramp lt 3)) * n
    let nend = mean(ramp ge 3) * n
    if nheld < 100 or nrise < 100
      echo "ERROR: deck $&deck, run $&run: $&nheld timepoints before td has passed and $&nrise on the delayed rise, expected at least 100 of each"
      quit 1
    end
    if deck < 3
      if nend < 100
        echo "ERROR: deck $&deck, run $&run: $&nend timepoints after the delayed rise, expected at least 100"
        quit 1
      end
    end

    * --- oq: the same input, td = 2 ps, shorter than a step -------------------
    let ramp = 1 + (time - 2p) * 1e9
    let want = first * (ramp le first) + ramp * (ramp gt first) * (ramp lt 3) + 3 * (ramp ge 3)
    let off = abs(v(oq) - want)
    if vecmax(off) > 1e-9
      let j = vecmin(ix + n * (off le 1e-9))
      let tj = time[j]
      let vj = v(oq)[j]
      let wj = want[j]
      echo "ERROR: deck $&deck, run $&run: rising input, td = 2 ps: v(oq) is $&vj V at $&tj s, expected $&wj V"
      quit 1
    end

    let run = run + 1
  end
  let deck = deck + 1
end

echo "INFO: absdelay() remained at the input of the start until td had passed, and delayed it from there"
quit 0
