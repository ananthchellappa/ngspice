* a message that a module issues where it is set up is printed once for a
* transient analysis, and the line of its evaluation once for each row
*
* setup-once-op.cmd says what the rule is, setupmsg.va what the module
* prints. setup-once.cir has the instances n1, n2 and n3 of the models ma
* and mb. One 'tran 1n 3n'. What is held:
*   - each of the twelve messages of the set-up of an instance (SA, SK, SP,
*     SM, ST, SD, SW, SG, SI, SN, SE and SX, the text that cannot be
*     formatted) is printed once for each of the three instances, and the
*     message of the set-up of a model (MF) once for each of the two
*     models: the transient is set up once;
*   - the line of the evaluation (SV) is printed once for each row of the
*     plot for each instance: what the set-up says once takes nothing from
*     what the evaluation says at every accepted timepoint;
*   - no other line of the module is printed.
*
* The lines are counted in what the run has printed so far: the standard
* output of the run, /proc/self/fd/1, which the driver has in a file and
* 'ngspice -p' writes line by line. Run by hand, the standard output has
* to be a file as well.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi setupmsg_compact.osdi
source setup-once.cir

* defined before the analysis, each with a value that fails
let rows = -1
* the lines of each message (14) of each name (5: n1, n2, n3, ma, mb), the
* lines of the module that are none of these, and the lines read
let cnt = vector(70) - 1000
let other = 1000
let nall = 0

echo "MARK 0"
tran 1n 3n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(70) * 0
let const.other = 0
let sec = -1
set len = 0
fopen fh /proc/self/fd/1 r
if $fh < 0
  echo "ERROR: the standard output of this run, /proc/self/fd/1, cannot be read: the lines of the module are not counted"
  quit 1
end
while $len >= 0 and const.nall < 100000
  fread line $fh len
  let const.nall = const.nall + 1
  strstr hit "$line" "MARK "
  if $hit eq 0
    strslice num "$line" 5 3
    let sec = $num
  end
  strstr hit "$line" "OSDI"
  if $hit eq 0 and sec > -0.5 and sec < 0.5
* whose line: 0 to 2 the instances, 3 and 4 the models, -1 none of them
    let i = -1
    let k = 0
    foreach name n1 n2 n3 ma mb
      strstr hit "$line" " $name: "
      if $hit > 0
        let i = k
      end
      let k = k + 1
    end
* which message: 0 to 13 in the order of the list, -1 none of them
    let t = -1
    let k = 0
    foreach tag MF SA SK SP SM ST SD SW SG SI SN SE SX SV
      strstr hit "$line" ": $tag "
      if $hit > 0
        let t = k
      end
      let k = k + 1
    end
    strstr hit "$line" "failed to format"
    if $hit > 0
      let t = 12
    end
    if i > -0.5 and t > -0.5
      let j = 14 * i + t
      let const.cnt[j] = const.cnt[j] + 1
    else
      let const.other = const.other + 1
    end
  end
end
fclose $fh

let i = 0
foreach name n1 n2 n3 ma mb
  let t = 0
  foreach tag MF SA SK SP SM ST SD SW SG SI SN SE SX SV
* an instance: every message of its set-up once and the line of the
* evaluation for each row; a model: the message of its set-up once
    let need = 1
    if i > 2.5
      if t > 0.5
        let need = 0
      end
    else
      if t < 0.5
        let need = 0
      end
      if t > 12.5
        let need = const.rows
      end
    end
    let got = const.cnt[14 * i + t]
    if not (abs(got - need) < 0.5)
      echo "ERROR: $tag of $name has printed $&got lines in a transient with $&const.rows rows, expected $&need: a message of the set-up once, the line of the evaluation (SV) once for each row"
      quit 1
    end
    let t = t + 1
  end
  let i = i + 1
end
if not (const.other < 0.5)
  echo "ERROR: the module has printed $&const.other lines that are none of its messages"
  quit 1
end

echo "INFO: $&const.rows rows: each message of the set-up once for each of three instances and two models, and the line of the evaluation once for each row"
quit 0
