* a message that a module issues in a set-up which it then ends with an
* error is printed, once, ahead of the error
*
* setup-once-op.cmd says what the rule is, setupmsg.va what the module
* prints. Of the two calls of the code that sets a module up, the loader
* prints what the second one says, that of the temperature update. A
* set-up that the first call ends, with $fatal, with $finish or with a
* parameter out of its bounds, has no second one: what was said in that
* set-up is all there is, by the call that ended it and by the calls of
* the models and the instances ahead of it, and it has to be printed, in
* its order, ahead of the lines that name the error. A loader that only
* drops what the first call says loses the message that says why the
* analysis did not run.
*
* setup-once-bad.cir has one instance, n1 of the model mb. Five 'op':
*   0  bad = 1: the set-up of the instance prints its twelve messages, SB
*      ($strobe) and SF ($fatal), and ends
*   1  bad = 2: its twelve messages and SQ ($warning), and $finish ends it
*   2  mbad = 1: the set-up of the model prints MF ($strobe) and MX
*      ($fatal) and ends; the instance is not set up
*   3  both 0: the circuit is set up and solved
*   4  r = -5, which is out of the bounds of r: the set-up of the model
*      prints MF and hands the error back, and the loader names the
*      parameter
* What is held:
*   - 0, 1, 2 and 4 leave no plot and $sim_status at 1; 3 has 10/11 V at
*     a and leaves it at 0;
*   - 0 and 1: each message of the call that ends the set-up is printed
*     once, the line "Error in instance (or model for instance) n1" once
*     and behind all of them, and no line of the evaluation; MF, which
*     the set-up of the model said in a call that was in order, is
*     printed once as well, ahead of what the instance said: a set-up
*     that is given up prints all that was said in it, since no
*     temperature update follows that would say it;
*   - 2: MF and MX once, "Error in model mb" once and behind them, and no
*     message of the instance;
*   - 3: each message of the set-up once, and the line of the evaluation
*     once: this is the analysis that tells a loader which prints both
*     calls from one that prints one;
*   - 4: MF once, and behind it "Parameter r is out of bounds!" and
*     "Error in model mb", once each: what the module said stands ahead
*     of what the loader says of the error, also where the loader has a
*     line of its own for it;
*   - 0, 1, 2 and 4: the messages stand in the order in which the module
*     said them: MF of the model, the twelve of the instance as
*     setupmsg.va has them, SB and SF or SQ, and MX behind MF.
* setup-once-error.once holds the lines of the four errors, each a whole
* line that is printed once; setup-once-error.expect the lines that two
* or more of the analyses print alike; setup-once-error.absent that
* ngspice does not call the task of a module an error of its own.
*
* The lines are counted in what the run has printed so far, see
* setup-once-tran.cmd: run by hand, the standard output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi setupmsg_compact.osdi
source setup-once-bad.cir

* defined before the first analysis, each with a value that fails
* per analysis: the lines of each message (18) of n1 and of mb, and those
* that are wanted; -1 for a number that is not held
let cnt = vector(180) - 1000
let want = vector(180) + 1000
* per analysis: the lines that name the instance and the model as the one
* with the error and the line that names the parameter out of its bounds,
* the number of the first of them among the lines read and of the last
* line of the module, and the lines of the module that are none of its
* messages
let einst = vector(5) + 1000
let emod = vector(5) + 1000
let ebound = vector(5) + 1000
let eline = vector(5) * 0 - 1
let mline = vector(5) + 1e9
let other = vector(5) + 1000
* per analysis: the number, among the lines read, of the line of each
* message
let at = vector(180) * 0 - 1
let status = vector(5) - 1000
let sec = -1
let nall = 0
let c = 1

* ---- 0: $fatal in the set-up of the instance -------------------------------
echo "MARK 0"
set before = "$curplot"
op
set same = 1
strcmp same "$curplot" "$before"
if $same ne 0
  echo "ERROR: 0: the operating point analysis left a plot; the fatal task in the set-up of the instance did not end it"
  quit 1
end
let const.status[0] = $sim_status

* ---- 1: $finish in the set-up of the instance ------------------------------
altermod mb bad = 2
echo "MARK 1"
op
set same = 1
strcmp same "$curplot" "$before"
if $same ne 0
  echo "ERROR: 1: the operating point analysis left a plot; the finish task in the set-up of the instance did not end it"
  quit 1
end
let const.status[1] = $sim_status

* ---- 2: $fatal in the set-up of the model ----------------------------------
altermod mb bad = 0
altermod mb mbad = 1
echo "MARK 2"
op
set same = 1
strcmp same "$curplot" "$before"
if $same ne 0
  echo "ERROR: 2: the operating point analysis left a plot; the fatal task in the set-up of the model did not end it"
  quit 1
end
let const.status[2] = $sim_status

* ---- 3: neither ------------------------------------------------------------
altermod mb mbad = 0
echo "MARK 3"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: 3: with bad and mbad at 0 the operating point analysis did not run"
  quit 1
end
let const.status[3] = $sim_status
let const.c = abs(v(a) - 10 / 11)
if not (const.c < 1e-9)
  echo "ERROR: 3: with bad and mbad at 0 the operating point is not 10/11 V at a (off by $&const.c)"
  quit 1
end

* ---- 4: a parameter out of its bounds --------------------------------------
setplot const
set before = "$curplot"
altermod mb r = -5
echo "MARK 4"
op
set same = 1
strcmp same "$curplot" "$before"
if $same ne 0
  echo "ERROR: 4: the operating point analysis left a plot; r out of its bounds did not end the set-up of the model"
  quit 1
end
let const.status[4] = $sim_status
echo "MARK 99"

let s = 0
foreach need 1 1 1 0 1
  let c = const.status[s]
  if not (abs(c - $need) < 0.5)
    echo "ERROR: $&s: the analysis left sim_status at $&c, expected $need"
    quit 1
  end
  let s = s + 1
end

* --- what is wanted ---------------------------------------------------------
* The messages in the order of the list below: 0 MF, 1 to 12 the twelve of
* the set-up of an instance, 13 SB, 14 SF, 15 SQ, 16 MX, 17 SV; n1 first,
* then mb.
let const.want = vector(180) * 0
foreach s 0 1 3
  let t = 1
  while t < 12.5
    let const.want[36 * $s + t] = 1
    let t = t + 1
  end
end
let const.want[13] = 1
let const.want[14] = 1
let const.want[36 + 15] = 1
let const.want[36 * 3 + 17] = 1
* the model: MF in every one, and MX in 2
let const.want[18] = 1
let const.want[36 + 18] = 1
let const.want[36 * 2 + 18] = 1
let const.want[36 * 2 + 18 + 16] = 1
let const.want[36 * 3 + 18] = 1
let const.want[36 * 4 + 18] = 1

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(180) * 0
let const.einst = vector(5) * 0
let const.emod = vector(5) * 0
let const.ebound = vector(5) * 0
let const.eline = vector(5) * 0 - 1
let const.mline = vector(5) * 0
let const.other = vector(5) * 0
let const.at = vector(180) * 0 - 1
let const.sec = -1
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
    let const.sec = $num
  end
  if const.sec > -0.5 and const.sec < 4.5
    let s = const.sec
    strstr hit "$line" "Parameter r is out of bounds!"
    if $hit eq 0
      let const.ebound[s] = const.ebound[s] + 1
      if const.eline[s] < 0
        let const.eline[s] = const.nall
      end
    end
    strstr hit "$line" "Error in instance (or model for instance) n1"
    if $hit eq 0
      let const.einst[s] = const.einst[s] + 1
      if const.eline[s] < 0
        let const.eline[s] = const.nall
      end
    end
    strstr hit "$line" "Error in model mb"
    if $hit eq 0
      let const.emod[s] = const.emod[s] + 1
      if const.eline[s] < 0
        let const.eline[s] = const.nall
      end
    end
    strstr hit "$line" "OSDI"
    if $hit eq 0
      let const.mline[s] = const.nall
* whose line: 0 the instance, 1 the model, -1 neither
      let i = -1
      let k = 0
      foreach name n1 mb
        strstr hit "$line" " $name: "
        if $hit > 0
          let i = k
        end
        let k = k + 1
      end
* which message: 0 to 17 in the order of the list, -1 none of them
      let t = -1
      let k = 0
      foreach tag MF SA SK SP SM ST SD SW SG SI SN SE SX SB SF SQ MX SV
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
        let j = 36 * s + 18 * i + t
        let const.cnt[j] = const.cnt[j] + 1
        let const.at[j] = const.nall
      else
        let const.other[s] = const.other[s] + 1
      end
    end
  end
end
fclose $fh

let s = 0
foreach what fatal finish model-fatal neither bounds
  let i = 0
  foreach name n1 mb
    let t = 0
    foreach tag MF SA SK SP SM ST SD SW SG SI SN SE SX SB SF SQ MX SV
      let need = const.want[36 * s + 18 * i + t]
      let got = const.cnt[36 * s + 18 * i + t]
      if need > -0.5
        if not (abs(got - need) < 0.5)
          echo "ERROR: $&s $what: $tag of $name has printed $&got lines, expected $&need: what is said in a set-up that a call ends is printed once, also what the calls ahead of that one said, and what the set-up of an analysis that runs says is printed once"
          quit 1
        end
      end
      let t = t + 1
    end
    let i = i + 1
  end
  let c = const.other[s]
  if not (c < 0.5)
    echo "ERROR: $&s $what: the module has printed $&c lines that are none of its messages"
    quit 1
  end
  let s = s + 1
end

* the lines that name the error, and where they stand
let s = 0
foreach need 1 1 0 0 0
  let c = const.einst[s]
  if not (abs(c - $need) < 0.5)
    echo "ERROR: $&s: $&c lines name the instance n1 as the one with the error, expected $need"
    quit 1
  end
  let s = s + 1
end
let s = 0
foreach need 0 0 1 0 1
  let c = const.emod[s]
  if not (abs(c - $need) < 0.5)
    echo "ERROR: $&s: $&c lines name the model mb as the one with the error, expected $need"
    quit 1
  end
  let s = s + 1
end
let s = 0
foreach need 0 0 0 0 1
  let c = const.ebound[s]
  if not (abs(c - $need) < 0.5)
    echo "ERROR: $&s: $&c lines name r as a parameter out of its bounds, expected $need"
    quit 1
  end
  let s = s + 1
end
foreach s 0 1 2 4
  let e = const.eline[$s]
  let m = const.mline[$s]
  if not (m > 0.5 and e > m)
    echo "ERROR: $s: the first line that names the error is line $&e of the run and the last line of the module line $&m: what the module said has to stand ahead of the error"
    quit 1
  end
end

* The order of what was said in a set-up that ended with an error: each
* message that is wanted stands behind the one that the module said ahead
* of it. MF and MX, the first and the last of the list, are the model's,
* the others the instance's.
foreach s 0 1 2 4
  let last = 0
  let k = 0
  foreach tag MF SA SK SP SM ST SD SW SG SI SN SE SX SB SF SQ MX
    let j = 36 * $s + k
    if k < 0.5 or k > 15.5
      let j = 36 * $s + 18 + k
    end
    if const.want[j] > 0.5
      let a = const.at[j]
      if not (a > last)
        echo "ERROR: $s: $tag stands on line $&a of the run and the message that the module said ahead of it on line $&last: what was said in a set-up that ended with an error has to be printed in the order in which it was said"
        quit 1
      end
      let last = a
    end
    let k = k + 1
  end
end

echo "INFO: four set-ups that ended with an error have printed what the module said once, in its order and ahead of the error, and the set-up of the analysis that ran has printed each message once"
quit 0
