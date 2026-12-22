* @(above()) in a circuit with XSPICE event-driven instances: an event
* occurs at the operating point if its expression is positive in the
* analog pass that the search ends with, and not because it was positive
* in a pass before that one
*
* above-op.cmd says what above() does in an operating point. A circuit with
* event-driven instances has its operating point found by EVTop(): an
* event-driven pass, an analog pass, and so on until no output of the
* event-driven part changes. The first analog pass is a whole search,
* CKTop(); a later one starts from the solution of the pass before. Only
* the pass that this ends with is the operating point, and each pass is a
* point of its own for the events: none has occurred where it begins, and
* those occur whose expressions are positive in its solution. A loader
* that keeps the events of a pass for the passes behind it has the
* statement of an event in an operating point at which the event does not
* occur (doc/codex/issues/0137).
*
* above-mixed.cir has three chains, each a divider with an abovemode in
* its lower arm (m: 0.5 V, or 0.25 V once the event has occurred), the
* sample and hold of the LRM with its count (oh, ch) and a nevop, a module
* without hidden state whose statement of above() triggers a named event
* (hc and lc count its occurrences), and three dispev, whose statement of
* above() prints the line EA. The event-driven part
* makes the expression of the event positive
*   in the first analog pass only    chain 1, ne1
*   in the last pass only            chain 2, ne2
*   in both passes                   chain 3, ne3
* above-mixed-ref.cir is the analog part with sources in the place of the
* bridges, which hold what the bridges hold at the operating point. It is
* the circuit that the operating point is a solution of, and every analysis
* of the mixed circuit is held against the same analysis of this one:
*   op                      v(m), v(oh), v(ch), v(k), v(hc), v(lc) of
*                           each chain
*   ac lin 1 1k 1k          vm(m) of each chain
*   noise v(m1) va          onoise_spectrum
*   tran 1n 3n              v(m), v(oh), v(ch) of each chain in the first
*                           and in the last row
*   dc va 1 2 0.5           v(m) and v(ch) of each chain in each row
* The values of the reference circuit at its operating point are held
* against numbers: chain 1 has no event (0.5 V, 0 V, 0), chains 2 and 3
* have one (0.25 V, 0.7 V, 1).
*
* What else is held, in the mixed circuit:
*   - the transient: no count moves in any row. An event that has occurred
*     at the operating point does not occur once more at the first
*     timepoint, and one that has not occurred there does not either.
*   - dc vs 0.7 0.1 -0.3. vs is what the event-driven part reads, and at
*     0.1 V the bridges change over: c1 to 5 V, c2 to 0 V, c3 to 5 V. The
*     event of chain 1 occurs there, and that of chain 3, which is positive
*     before and behind, does not occur again: the counts are 0 0 1, 1 1 1
*     and 1 1 1.
*   - the operating point a second time, behind 'reset', with KLU, and
*     with the instances of each module on two threads: the same values.
*   - op under 'option noopalter', where the first analog pass is the only
*     one: chains 1 and 3 have their event and chain 2 has none. So the
*     circuit tells the first pass from the operating point.
*   - op of above-mixed-ring.cir, where the statement of the event moves
*     the node that the event-driven part reads, so that no pass is a
*     solution of the circuit of the next: the analysis fails, and the
*     operating point of above-mixed.cir behind it is the one of before.
*     above-mixed.expect has the line that says how it failed.
*   - above-mixed-finish.cir, two evact of evact.va at k1 and k3 whose
*     statement of above() calls $finish. That of nf1 is asked for in the
*     first pass only, at no point of an analysis: it is not named and
*     ends nothing, the transient runs to its end. That of nf3, asked for
*     in both passes, is named once in an operating point analysis.
*     above-mixed.once and above-mixed.absent have the lines.
*   - op, ac, tran and dc va behind 'optran 0 0 0 1n 20n 0', which has
*     every search for an operating point made by a transient of its own
*     (optran.c), against the reference circuit as the iteration has
*     solved it. The first analog pass is such a search and the
*     timepoints of its transient are accepted: the events of chains 1 and
*     3 occur in it, and the sample and hold keeps their input and their
*     count. The pass behind it is an iteration, and starts from what the
*     instances kept where the search of the operating point began, not
*     from what that transient left: 0 V and no event in chain 1, one
*     event in chain 3 and not two. above-mixed.expect has the line that
*     says that a transient has looked for an operating point.
*   - the lines of the three dispev. At an operating point each prints EU
*     once, and EA once if its event occurs there: not ne1 at the operating
*     point, which has "in=0.636364", below its threshold of 0.75 V; ne2
*     and ne3 do. In the transient each prints EU for every row and EA with
*     the first row or not at all. Under noopalter ne1 and ne3 print EA and
*     ne2 does not.
*
* A check that fails prints its line and the test goes on, so that one run
* names everything that is wrong; the exit status is 1 if any has failed.
*
* The lines are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue

* tests/bin/spinit, which this directory runs with, loads no code models:
* see display-accept-mixed.cmd.
set cmdir = "../../src/xspice/icm"
set silent_fileio
let have_cm = 0
fopen fh "$cmdir/digital/digital.cm"
if $fh >= 0
  fclose $fh
  let have_cm = 1
end
unset silent_fileio
if have_cm < 1
  echo "ERROR: there is no digital.cm under $cmdir"
  quit 1
end
codemodel $cmdir/digital/digital.cm

osdi above_hs.osdi
osdi nevent_compact.osdi
osdi disptask_compact.osdi
osdi evact_hs.osdi

* the checks that have failed
let nfail = 0
* What is checked is defined before the first analysis, each with a value
* that fails.
* what the reference circuit has and what the mixed circuit has: 17 values
* of each chain, in the order of the list at the comparison below, and the
* noise
let ref = vector(52) + 1000
let got = vector(52) - 1000
* the mixed circuit where a transient looks for the operating point: the
* first 51 of them
let gott = vector(52) - 1000
* the same of the named event at the operating point: v(hc) and v(lc) of
* each chain
let refn = vector(6) + 1000
let gotn = vector(6) - 1000
compose wantn values 0 1 1 0 1 1
* the operating point of the reference circuit as it is calculated: v(m),
* v(oh), v(ch) and v(k) of the three chains
compose want values 0.5 0.25 0.25 0 0.7 0.7 0 1 1 0 1 0.8
* the first analog pass of the mixed circuit, the same twelve
compose first values 0.25 0.5 0.25 0.7 0 0.7 1 0 1 1 0 1
let alone = vector(12) - 1000
* the counts of the sweep of vs, three rows of each chain
compose wantvs values 0 0 1 1 1 1 1 1 1
let gotvs = vector(9) - 1000
* the lines: per section and instance those of EU and of EA, the lines of
* EU wanted, those of EA wanted, and the lines of ne1 with the voltage of
* its operating point
let cnt = vector(36) - 1000
let wanteu = vector(6) - 1000
compose wantea values 0 1 1 0 1 1 1 0 1 0 1 1 0 1 1 0 1 1
let eu1 = vector(6) - 1000
let moved = 1000
* the analysis that is to fail: v(m) and v(k) if it has an operating point
let ringm = -1000
let ringk = -1000
let j = 0
let i = 0
let d = 1000
let sec = -1
let nall = 0

* --- the analog part with sources in the place of the bridges ----------------
source above-mixed-ref.cir

echo "MARK 3"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: reference, op: the analysis left no plot"
  quit 1
end
let const.wanteu[3] = length(v(m1))
let const.j = 0
foreach n 1 2 3
  let const.ref[const.j] = v(m$n)
  let const.ref[const.j + 3] = v(oh$n)
  let const.ref[const.j + 6] = v(ch$n)
  let const.ref[const.j + 9] = v(k$n)
  let const.refn[const.j] = v(hc$n)
  let const.refn[const.j + 3] = v(lc$n)
  let const.j = const.j + 1
end
let const.i = 0
foreach what v(hc1) v(hc2) v(hc3) v(lc1) v(lc2) v(lc3)
  let r = const.refn[const.i]
  let w = const.wantn[const.i]
  if not (abs(r - w) < 1e-9)
    echo "ERROR: reference, op: $what = $&r, calculated $&w"
    let const.nfail = const.nfail + 1
  end
  let const.i = const.i + 1
end
let const.i = 0
foreach what v(m1) v(m2) v(m3) v(oh1) v(oh2) v(oh3) v(ch1) v(ch2) v(ch3) v(k1) v(k2) v(k3)
  let r = const.ref[const.i]
  let w = const.want[const.i]
  if not (abs(r - w) < 1e-9)
    echo "ERROR: reference, op: $what = $&r, calculated $&w"
    let const.nfail = const.nfail + 1
  end
  let const.i = const.i + 1
end

echo "MARK 9"
set before = "$curplot"
ac lin 1 1k 1k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: reference, ac: the analysis left no plot"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.ref[const.j + 12] = vm(m$n)
  let const.j = const.j + 1
end

set before = "$curplot"
noise v(m1) va lin 1 1k 1k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: reference, noise: the analysis left no plot"
  quit 1
end
let const.ref[51] = onoise_spectrum[0]

echo "MARK 4"
set before = "$curplot"
tran 1n 3n
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: reference, tran: the analysis left no plot"
  quit 1
end
let const.wanteu[4] = length(time)
let last = length(time) - 1
let const.j = 0
foreach n 1 2 3
  let const.ref[const.j + 15] = v(m$n)[0]
  let const.ref[const.j + 18] = v(oh$n)[0]
  let const.ref[const.j + 21] = v(ch$n)[0]
  let const.ref[const.j + 24] = v(m$n)[last]
  let const.ref[const.j + 27] = v(oh$n)[last]
  let const.ref[const.j + 30] = v(ch$n)[last]
  let const.j = const.j + 1
end

echo "MARK 9"
set before = "$curplot"
dc va 1 2 0.5
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: reference, dc: the analysis left no plot"
  quit 1
end
let rows = length(v(m1))
if not (abs(rows - 3) < 0.5)
  echo "ERROR: reference, dc va 1 2 0.5: $&rows rows, expected 3"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.ref[const.j + 33] = v(m$n)[0]
  let const.ref[const.j + 36] = v(m$n)[1]
  let const.ref[const.j + 39] = v(m$n)[2]
  let const.ref[const.j + 42] = v(ch$n)[0]
  let const.ref[const.j + 45] = v(ch$n)[1]
  let const.ref[const.j + 48] = v(ch$n)[2]
  let const.j = const.j + 1
end

* --- the circuit with the bridges --------------------------------------------
source above-mixed.cir

echo "MARK 0"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: op: the analysis left no plot"
  quit 1
end
let const.wanteu[0] = length(v(m1))
let const.j = 0
foreach n 1 2 3
  let const.got[const.j] = v(m$n)
  let const.got[const.j + 3] = v(oh$n)
  let const.got[const.j + 6] = v(ch$n)
  let const.got[const.j + 9] = v(k$n)
  let const.gotn[const.j] = v(hc$n)
  let const.gotn[const.j + 3] = v(lc$n)
  let const.j = const.j + 1
end

echo "MARK 9"
set before = "$curplot"
ac lin 1 1k 1k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: ac: the analysis left no plot"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.got[const.j + 12] = vm(m$n)
  let const.j = const.j + 1
end

set before = "$curplot"
noise v(m1) va lin 1 1k 1k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: noise: the analysis left no plot"
  quit 1
end
let const.got[51] = onoise_spectrum[0]

echo "MARK 1"
set before = "$curplot"
tran 1n 3n
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: tran: the analysis left no plot"
  quit 1
end
let const.wanteu[1] = length(time)
let last = length(time) - 1
let const.j = 0
foreach n 1 2 3
  let const.got[const.j + 15] = v(m$n)[0]
  let const.got[const.j + 18] = v(oh$n)[0]
  let const.got[const.j + 21] = v(ch$n)[0]
  let const.got[const.j + 24] = v(m$n)[last]
  let const.got[const.j + 27] = v(oh$n)[last]
  let const.got[const.j + 30] = v(ch$n)[last]
  let const.j = const.j + 1
end
* no count moves in the transient
let const.moved = vecmax(abs(v(ch1) - v(ch1)[0])) + vecmax(abs(v(ch2) - v(ch2)[0])) + vecmax(abs(v(ch3) - v(ch3)[0]))

echo "MARK 9"
set before = "$curplot"
dc va 1 2 0.5
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: dc va: the analysis left no plot"
  quit 1
end
let rows = length(v(m1))
if not (abs(rows - 3) < 0.5)
  echo "ERROR: dc va 1 2 0.5: $&rows rows, expected 3"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.got[const.j + 33] = v(m$n)[0]
  let const.got[const.j + 36] = v(m$n)[1]
  let const.got[const.j + 39] = v(m$n)[2]
  let const.got[const.j + 42] = v(ch$n)[0]
  let const.got[const.j + 45] = v(ch$n)[1]
  let const.got[const.j + 48] = v(ch$n)[2]
  let const.j = const.j + 1
end

* every analysis against the same one of the reference circuit
let const.i = 0
foreach what op:v(m) op:v(oh) op:v(ch) op:v(k) ac:vm(m) tran-first-row:v(m) tran-first-row:v(oh) tran-first-row:v(ch) tran-last-row:v(m) tran-last-row:v(oh) tran-last-row:v(ch) dc-va-row-0:v(m) dc-va-row-1:v(m) dc-va-row-2:v(m) dc-va-row-0:v(ch) dc-va-row-1:v(ch) dc-va-row-2:v(ch)
  foreach n 1 2 3
    let g = const.got[const.i]
    let r = const.ref[const.i]
    if not (abs(g - r) < 1e-9 + 1e-6 * abs(r))
      echo "ERROR: $what of chain $n is $&g with the bridges and $&r with sources in their place"
      let const.nfail = const.nfail + 1
    end
    let const.i = const.i + 1
  end
end
let const.i = 0
foreach what v(hc) v(lc)
  foreach n 1 2 3
    let g = const.gotn[const.i]
    let r = const.refn[const.i]
    if not (abs(g - r) < 1e-9)
      echo "ERROR: op:$what of chain $n, the named event that the statement of above() triggers, is $&g with the bridges and $&r with sources in their place"
      let const.nfail = const.nfail + 1
    end
    let const.i = const.i + 1
  end
end
let g = const.got[51]
let r = const.ref[51]
if not (abs(g - r) < 1e-6 * abs(r))
  echo "ERROR: noise: onoise_spectrum of v(m1) is $&g with the bridges and $&r with sources in their place"
  let const.nfail = const.nfail + 1
end
let c = const.moved
if not (c < 1e-9)
  echo "ERROR: tran: the counts of the events move by $&c in the transient, in which no expression crosses its threshold: an event of the operating point has occurred once more, or one of a pass before it"
  let const.nfail = const.nfail + 1
end

* the sweep of what the event-driven part reads
set before = "$curplot"
dc vs 0.7 0.1 -0.3
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: dc vs: the analysis left no plot"
  quit 1
end
let rows = length(v(m1))
if not (abs(rows - 3) < 0.5)
  echo "ERROR: dc vs 0.7 0.1 -0.3: $&rows rows, expected 3"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.gotvs[const.j] = v(ch$n)[0]
  let const.gotvs[const.j + 1] = v(ch$n)[1]
  let const.gotvs[const.j + 2] = v(ch$n)[2]
  let const.j = const.j + 3
end
let c = vecmax(abs(const.gotvs - const.wantvs))
if not (c < 1e-9)
  echo "ERROR: dc vs 0.7 0.1 -0.3: the counts of the three chains in the three rows are"
  print const.gotvs
  echo "ERROR: expected 0 0 1 (the event of chain 1 at 0.1 V), 1 1 1 and 1 1 1"
  let const.nfail = const.nfail + 1
end
let x = v(m1)[0]
let y = v(m1)[2]
if not (abs(x - 0.5) < 1e-9 and abs(y - 0.25) < 1e-9)
  echo "ERROR: dc vs 0.7 0.1 -0.3: v(m1) is $&x in the first row and $&y in the last, expected 0.5 and 0.25: the event of chain 1 occurs where the bridge goes to 5 V"
  let const.nfail = const.nfail + 1
end

* the operating point again: a second time, behind reset, with KLU, on two
* threads
foreach how again reset klu threads
  set same = 0
  strcmp same "$how" "reset"
  if $same eq 0
    reset
  end
  strcmp same "$how" "klu"
  if $same eq 0
    source above-mixed.cir
    option klu
  end
  strcmp same "$how" "threads"
  if $same eq 0
    set num_threads = 2
    set osdi_threads_from = 1
    source above-mixed.cir
  end
  echo "MARK 9"
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: op, $how: the analysis left no plot"
    quit 1
  end
  let const.d = 0
  let const.j = 0
  foreach n 1 2 3
    let const.d = const.d + abs(v(m$n) - const.ref[const.j]) + abs(v(oh$n) - const.ref[const.j + 3]) + abs(v(ch$n) - const.ref[const.j + 6]) + abs(v(k$n) - const.ref[const.j + 9])
    let const.j = const.j + 1
  end
  let c = const.d
  if not (c < 1e-9)
    echo "ERROR: op, $how: v(m), v(oh), v(ch) and v(k) of the three chains are $&c in all from those of the reference circuit"
    print v(m1) v(m2) v(m3) v(oh1) v(oh2) v(oh3) v(ch1) v(ch2) v(ch3)
    let const.nfail = const.nfail + 1
  end
end
set num_threads = 1
unset osdi_threads_from

* the first analog pass alone
source above-mixed.cir
option noopalter
echo "MARK 2"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: op under noopalter: the analysis left no plot"
  quit 1
end
let const.wanteu[2] = length(v(m1))
let const.j = 0
foreach n 1 2 3
  let const.alone[const.j] = v(m$n)
  let const.alone[const.j + 3] = v(oh$n)
  let const.alone[const.j + 6] = v(ch$n)
  let const.alone[const.j + 9] = v(k$n)
  let const.j = const.j + 1
end
let const.i = 0
foreach what v(m1) v(m2) v(m3) v(oh1) v(oh2) v(oh3) v(ch1) v(ch2) v(ch3) v(k1) v(k2) v(k3)
  let g = const.alone[const.i]
  let w = const.first[const.i]
  if not (abs(g - w) < 1e-9)
    echo "ERROR: op under noopalter: $what = $&g, expected $&w, what the first analog pass has"
    let const.nfail = const.nfail + 1
  end
  let const.i = const.i + 1
end

* an alternation that does not end, and the operating point behind it
source above-mixed-ring.cir
echo "MARK 9"
op
if $sim_status eq 1
  echo "INFO: the operating point of above-mixed-ring.cir is not found, as it is meant to be"
else
  let const.ringm = v(m)
  let const.ringk = v(k)
  let x = const.ringm
  let y = const.ringk
  echo "ERROR: op of above-mixed-ring.cir: sim_status $sim_status and an operating point with v(m) = $&x and v(k) = $&y, expected the analysis to fail: m is at 0.5 V where k is below 0.5 V"
  let const.nfail = const.nfail + 1
end
source above-mixed.cir
echo "MARK 5"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: op behind the analysis that failed: the analysis left no plot"
  quit 1
end
let const.wanteu[5] = length(v(m1))
let const.d = 0
let const.j = 0
foreach n 1 2 3
  let const.d = const.d + abs(v(m$n) - const.ref[const.j]) + abs(v(oh$n) - const.ref[const.j + 3]) + abs(v(ch$n) - const.ref[const.j + 6]) + abs(v(k$n) - const.ref[const.j + 9])
  let const.j = const.j + 1
end
let c = const.d
if not (c < 1e-9)
  echo "ERROR: op behind the analysis that failed: v(m), v(oh), v(ch) and v(k) of the three chains are $&c in all from those of the reference circuit"
  print v(m1) v(m2) v(m3) v(oh1) v(oh2) v(oh3) v(ch1) v(ch2) v(ch3)
  let const.nfail = const.nfail + 1
end
echo "MARK 9"

* what the statement of an event asks for: $finish of nf1, whose event
* occurs in the first analog pass only, and of nf3, whose event occurs in
* both
source above-mixed-finish.cir
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: op of above-mixed-finish.cir: the analysis left no plot"
  quit 1
end
let x = v(cf1)
let y = v(cf3)
if not (abs(x) < 1e-9 and abs(y - 1) < 1e-9)
  echo "ERROR: op of above-mixed-finish.cir: nf1 counts $&x events and nf3 $&y, expected 0 and 1"
  let const.nfail = const.nfail + 1
end
* nf3 without $finish: nothing ends the transient
altermod ef3 act=0
set before = "$curplot"
tran 1n 3n
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: tran of above-mixed-finish.cir: the analysis left no plot"
  quit 1
end
let rows = length(time)
let tend = time[rows - 1]
if not (rows > 10.5 and abs(tend - 3e-9) < 1e-15)
  echo "ERROR: tran of above-mixed-finish.cir: $&rows rows, the last at $&tend s, expected the transient to run to 3 ns: what the event of an analog pass that is not the operating point asked for has ended it"
  let const.nfail = const.nfail + 1
end
let x = vecmax(abs(v(cf1)))
let y = vecmax(abs(v(cf3) - 1))
if not (x < 1e-9 and y < 1e-9)
  echo "ERROR: tran of above-mixed-finish.cir: the count of nf1 is up to $&x from 0 and that of nf3 up to $&y from 1"
  let const.nfail = const.nfail + 1
end

* --- an analog pass that a transient of its own finds ------------------------
* The first analog pass is CKTop(), and with this optran its search is a
* transient, whose timepoints are accepted. The pass behind it is an
* iteration, as every pass of the reference circuit above was.
source above-mixed.cir
optran 0 0 0 1n 20n 0
echo "MARK 9"
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: op behind optran: the analysis left no plot"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.gott[const.j] = v(m$n)
  let const.gott[const.j + 3] = v(oh$n)
  let const.gott[const.j + 6] = v(ch$n)
  let const.gott[const.j + 9] = v(k$n)
  let const.j = const.j + 1
end

set before = "$curplot"
ac lin 1 1k 1k
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: ac behind optran: the analysis left no plot"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.gott[const.j + 12] = vm(m$n)
  let const.j = const.j + 1
end

set before = "$curplot"
tran 1n 3n
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: tran behind optran: the analysis left no plot"
  quit 1
end
let last = length(time) - 1
let const.j = 0
foreach n 1 2 3
  let const.gott[const.j + 15] = v(m$n)[0]
  let const.gott[const.j + 18] = v(oh$n)[0]
  let const.gott[const.j + 21] = v(ch$n)[0]
  let const.gott[const.j + 24] = v(m$n)[last]
  let const.gott[const.j + 27] = v(oh$n)[last]
  let const.gott[const.j + 30] = v(ch$n)[last]
  let const.j = const.j + 1
end

set before = "$curplot"
dc va 1 2 0.5
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: dc va behind optran: the analysis left no plot"
  quit 1
end
let rows = length(v(m1))
if not (abs(rows - 3) < 0.5)
  echo "ERROR: dc va 1 2 0.5 behind optran: $&rows rows, expected 3"
  quit 1
end
let const.j = 0
foreach n 1 2 3
  let const.gott[const.j + 33] = v(m$n)[0]
  let const.gott[const.j + 36] = v(m$n)[1]
  let const.gott[const.j + 39] = v(m$n)[2]
  let const.gott[const.j + 42] = v(ch$n)[0]
  let const.gott[const.j + 45] = v(ch$n)[1]
  let const.gott[const.j + 48] = v(ch$n)[2]
  let const.j = const.j + 1
end
* the search by a transient as it is where ngspice starts
optran 1 1 1 100n 10u 0

let const.i = 0
foreach what op:v(m) op:v(oh) op:v(ch) op:v(k) ac:vm(m) tran-first-row:v(m) tran-first-row:v(oh) tran-first-row:v(ch) tran-last-row:v(m) tran-last-row:v(oh) tran-last-row:v(ch) dc-va-row-0:v(m) dc-va-row-1:v(m) dc-va-row-2:v(m) dc-va-row-0:v(ch) dc-va-row-1:v(ch) dc-va-row-2:v(ch)
  foreach n 1 2 3
    let g = const.gott[const.i]
    let r = const.ref[const.i]
    if not (abs(g - r) < 1e-9 + 1e-6 * abs(r))
      echo "ERROR: behind optran, $what of chain $n is $&g with the bridges and $&r in the reference circuit: an analog pass behind one that a transient has found starts from what the instances kept before that transient"
      let const.nfail = const.nfail + 1
    end
    let const.i = const.i + 1
  end
end

* --- the lines that the run has printed -------------------------------------
* sections: 0 op, 1 tran, 2 op under noopalter, 3 op and 4 tran of the
* reference circuit, 5 op behind the analysis that failed
echo "INFO: counting the lines of the three dispev in the standard output of this run"
let const.cnt = vector(36) * 0
let const.eu1 = vector(6) * 0
let const.sec = -1
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the modules are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  strstr hit "$line" "OSDI ne"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 5.5
    let s = const.sec
    strslice num "$line" 7 1
    let inst = $num - 1
    let kind = -1
    strstr hit "$line" ": EU "
    if $hit eq 8
      let kind = 0
    end
    strstr hit "$line" ": EA "
    if $hit eq 8
      let kind = 1
    end
    if kind > -0.5 and inst > -0.5 and inst < 2.5
      let const.cnt[6 * s + 2 * inst + kind] = const.cnt[6 * s + 2 * inst + kind] + 1
    end
    strstr hit "$line" "OSDI ne1: EU 0.000000000000000e+00 in=0.636364"
    if $hit eq 0
      let const.eu1[s] = const.eu1[s] + 1
    end
  end
end
fclose $fh

let s = 0
foreach name op tran op-noopalter reference-op reference-tran op-behind-failure
  let w = const.wanteu[s]
  if not (w > 0.5)
    echo "ERROR: lines, $name: the analysis left nothing to count by"
    let const.nfail = const.nfail + 1
  end
  let inst = 0
  foreach who ne1 ne2 ne3
    let u = const.cnt[6 * s + 2 * inst]
    let a = const.cnt[6 * s + 2 * inst + 1]
    let wa = const.wantea[3 * s + inst]
    echo "INFO: lines, $name, $who: $&u of EU and $&a of EA, expected $&w and $&wa"
    if not (abs(u - w) < 0.5)
      echo "ERROR: lines, $name: $who has printed $&u lines of EU, expected $&w: one for each point that the analysis accepts"
      let const.nfail = const.nfail + 1
    end
    if not (abs(a - wa) < 0.5)
      echo "ERROR: lines, $name: $who has printed $&a lines of EA, the task in the statement of its above() event, expected $&wa: the event occurs at the operating point if its expression is positive there"
      let const.nfail = const.nfail + 1
    end
    let inst = inst + 1
  end
  let s = s + 1
end
foreach s 0 3 5
  let u = const.eu1[$s]
  if not (abs(u - 1) < 0.5)
    echo "ERROR: lines, section $s: ne1 has printed $&u lines 'EU 0.000000000000000e+00 in=0.636364', expected 1: the operating point has e1 below the 0.75 V of ne1"
    let const.nfail = const.nfail + 1
  end
end

let c = const.nfail
if not (c < 0.5)
  echo "ERROR: $&c checks have failed"
  quit 1
end
let x = const.got[0]
let f = const.alone[0]
echo "INFO: an above() event of an earlier analog pass has not occurred at the operating point: v(m1) = $&x V where the first analog pass alone has $&f V"
quit 0
