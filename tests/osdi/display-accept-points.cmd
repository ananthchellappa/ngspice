* $strobe, $display, $write and $monitor print one line for each point that
* an analysis accepts: one for an operating point, however it is found, and
* one for each point of a sweep
*
* display-accept-tran.cmd says what the rule is and what disptask.va prints.
* n1 of display-accept-points.cir is dispdio behind 50 Ohm. The loader
* holds the texts of the last evaluation of the instance; an analysis
* accepts a point in one of three places, and each point in one of them
* only:
*   - CKTaccept(), every accepted timepoint of a transient, time 0 included;
*   - OSDIsweepAccept(), every solved point of a DC sweep;
*   - the end of CKTop(), every other operating point.
* An operating point is found by iteration, by gmin stepping, by source
* stepping or by a transient ('optran'), and none of the iterations and
* timepoints of the search is a point of the analysis. The analyses that
* linearize the operating point evaluate once more for that and accept
* nothing by it, and a sensitivity analysis evaluates for every parameter.
*
* Fifteen analyses, and the lines of each task that each has to print:
*    0  op                                    1
*    1  dc vin 0 1 0.1                        one for each row
*    2  ac                                    1, its operating point
*    3  noise                                 1
*    4  pz                                    1
*    5  tf                                    1
*    6  sens, DC                              1
*    7  sens, AC                              1
*    8  tran ... uic                          one for each row, and one more
*    9  op, by gmin stepping                  1
*   10  op, by source stepping                1
*   11  op, by a transient (optran)           1
*   12  tran, its operating point by optran   one for each row
*   13  dc vin 0 1 0.1 under ngbehavior=hs    one for each row
*   14  op of display-accept-fail.cir         none
* What is held for each of them:
*   - each of TS, DS, WS and MS has printed that many lines, in the order
*     of the module;
*   - $debug has printed more lines than that: it prints in every
*     iteration;
*   - in the two sweeps the k-th line of $strobe has the voltage of row k.
* 8: with 'uic' there is no operating point and no row for time 0, but the
* timepoint 0 is accepted as every other is, with the initial conditions
* as its solution, and the first line of each task is that of time 0.
* 13: a sweep finds its points by plain iteration and calls CKTop() only
* where that fails; in the compatibility mode hs it calls CKTop() for
* every point, so that both the end of CKTop() and OSDIsweepAccept() come
* to each point. The mode holds for the decks read while it is set.
* 14: every search of that operating point ends at a singular matrix, the
* search by a transient is switched off, and the analysis fails. What the
* tasks said in its iterations belongs to no point: none of it is printed,
* and $debug has printed in every iteration. display-accept-points.expect
* has the two lines that say that the analysis has failed.
* display-accept-points.expect has the notes of the searches.
*
* The lines are counted in what the run has printed so far, see
* display-accept-tran.cmd: run by hand, the standard output has to be a
* file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi disptask_compact.osdi
source display-accept-points.cir

* defined before the first analysis, each with a value that fails
let nsec = 15
* per section: the lines wanted, the lines of each task (4), of $debug,
* all lines of the four tasks, those out of order, those of another value
let want = vector(15) - 1000
let cnt = vector(60) - 2000
let ndg = vector(15) - 1000
let nd = vector(15) * 0
let order = vector(15) + 1000
let wrong = vector(15) + 1000
let va1 = vector(100) + 1000
let va13 = vector(100) + 1000
let sec = -1
let nall = 0

echo "MARK 0"
op
let const.want[0] = length(v(a))

echo "MARK 1"
dc vin 0 1 0.1
let const.want[1] = length(v(a))
let const.va1 = v(a)
let w = const.want[1]
if not (w > 10.5)
  echo "ERROR: the sweep has $&w rows, expected 11"
  quit 1
end

echo "MARK 2"
ac dec 1 1k 10k
let const.want[2] = 1

echo "MARK 3"
noise v(a) vin dec 1 1k 10k
let const.want[3] = 1

echo "MARK 4"
pz in 0 a 0 vol pz
let const.want[4] = 1

echo "MARK 5"
tf v(a) vin
let const.want[5] = 1

echo "MARK 6"
sens v(a)
let const.want[6] = 1

echo "MARK 7"
sens v(a) ac dec 1 1k 10k
let const.want[7] = 1

echo "MARK 8"
tran 1n 7n 0 1n uic
let const.want[8] = length(time) + 1
let w = const.want[8]
if not (w > 11.5)
  echo "ERROR: the transient with uic has $&w rows and one, expected more than 11"
  quit 1
end

source display-accept-points.cir
option noopiter
echo "MARK 9"
op
let const.want[9] = length(v(a))

source display-accept-points.cir
option noopiter gminsteps=0
echo "MARK 10"
op
let const.want[10] = length(v(a))

source display-accept-points.cir
optran 0 0 0 100n 10u 0
echo "MARK 11"
op
let const.want[11] = length(v(a))

echo "MARK 12"
tran 1n 7n 0 1n
let const.want[12] = length(time)
let w = const.want[12]
if not (w > 10.5)
  echo "ERROR: the transient behind optran has $&w rows, expected more than 10"
  quit 1
end

* plain iteration and the two steppings again, for the operating points
* that CKTop() is asked for from here on
optran 1 1 1 100n 10u 0
set ngbehavior = hs
source display-accept-points.cir
echo "MARK 13"
dc vin 0 1 0.1
let const.want[13] = length(v(a))
let const.va13 = v(a)
let w = const.want[13]
if not (w > 10.5)
  echo "ERROR: the sweep under ngbehavior=hs has $&w rows, expected 11"
  quit 1
end

* the search by a transient off
optran 1 1 1 0 0 0
unset ngbehavior
source display-accept-fail.cir
echo "MARK 14"
op
let const.want[14] = 0
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(60) * 0
let const.ndg = vector(15) * 0
let const.order = vector(15) * 0
let const.wrong = vector(15) * 0
let const.sec = -1
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 200000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    strslice num "$line" 5 3
    let const.sec = $num
  end
  strstr hit "$line" "OSDI"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 14.5
    let s = const.sec
    strstr hit "$line" "OSDI(debug) n1: DG "
    if $hit eq 0
      let const.ndg[s] = const.ndg[s] + 1
    end
    strstr hit "$line" "OSDI n1: "
    if $hit eq 0
* which task: 0 to 3 in the order of the module, 4 for none of them
      let kind = 4
      strstr hit "$line" "TS "
      if $hit eq 9
        let kind = 0
      end
      strstr hit "$line" "DS "
      if $hit eq 9
        let kind = 1
      end
      strstr hit "$line" "WS "
      if $hit eq 9
        let kind = 2
      end
      strstr hit "$line" "MS "
      if $hit eq 9
        let kind = 3
      end
      if kind < 3.5
        let const.cnt[4 * s + kind] = const.cnt[4 * s + kind] + 1
      end
      let j = const.nd[s]
      if not (abs(kind - j % 4) < 0.5)
        let const.order[s] = const.order[s] + 1
      end
* a sweep: the voltage that $strobe has printed is that of row k
      if kind < 0.5 and (abs(s - 1) < 0.5 or abs(s - 13) < 0.5)
        let k = floor(j / 4)
        let x = -1000
        strslice tok "$line" 36 14
        let x = $tok
        let d = 1
        if k < const.want[s] - 0.5
          if s < 1.5
            let d = abs(x - const.va1[k]) - 2e-6 * abs(x)
          else
            let d = abs(x - const.va13[k]) - 2e-6 * abs(x)
          end
        end
        if not (d < 1e-9)
          let const.wrong[s] = const.wrong[s] + 1
        end
      end
* a transient with uic: the first line is that of time 0
      if j < 0.5 and abs(s - 8) < 0.5
        let t = -1
        strslice tok "$line" 12 21
        let t = $tok
        if not (abs(t) < 1e-25)
          let const.wrong[s] = const.wrong[s] + 1
        end
      end
      let const.nd[s] = j + 1
    end
  end
end
fclose $fh

let s = 0
foreach name op sweep ac noise pz tf sens sens-ac tran-uic op-gmin op-source op-optran tran-optran sweep-hs
  let w = const.want[s]
  let g = const.ndg[s]
  let c0 = const.cnt[4 * s]
  let c1 = const.cnt[4 * s + 1]
  let c2 = const.cnt[4 * s + 2]
  let c3 = const.cnt[4 * s + 3]
  echo "INFO: $&s $name: $&w wanted, lines: $&c0 of strobe, $&c1 of display, $&c2 of write, $&c3 of monitor, $&g of debug"
  if not (w > 0.5)
    echo "ERROR: $&s $name: the analysis left nothing to count by"
    quit 1
  end
  if not (abs(c0 - w) + abs(c1 - w) + abs(c2 - w) + abs(c3 - w) < 0.5)
    echo "ERROR: $&s $name: the four tasks have printed $&c0, $&c1, $&c2 and $&c3 lines, expected $&w of each: one for each point that the analysis accepts"
    quit 1
  end
  let c = const.order[s]
  if not (c < 0.5)
    echo "ERROR: $&s $name: $&c lines of the four tasks are not in the order of the module, TS DS WS MS for each evaluation"
    quit 1
  end
  let c = const.wrong[s]
  if not (c < 0.5)
    echo "ERROR: $&s $name: $&c lines of strobe have another value than the point that they are the lines of"
    quit 1
  end
  if not (g > w + 0.5)
    echo "ERROR: $&s $name: debug has printed $&g lines for $&w points, expected more, one in every iteration"
    quit 1
  end
  let s = s + 1
end

* --- 14: the analysis that fails
let w = const.want[14]
let g = const.ndg[14]
let c = const.nd[14]
echo "INFO: 14 op-fails: $&c lines of the four tasks, $&g of debug"
if not (abs(w) < 0.5)
  echo "ERROR: 14 op-fails: the operating point analysis was not run"
  quit 1
end
if not (c < 0.5)
  echo "ERROR: 14 op-fails: the four tasks have printed $&c lines in an operating point analysis that failed, expected none: no point was accepted"
  quit 1
end
if not (g > 1.5)
  echo "ERROR: 14 op-fails: debug has printed $&g lines, expected one in every iteration of the searches"
  quit 1
end

echo "INFO: one line of each display task for each point that an analysis accepts, in 14 analyses, and none in an analysis that fails"
quit 0
