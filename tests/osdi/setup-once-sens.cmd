* what a module says where it is set up, in a sensitivity analysis: once
* where the analysis begins, and as it comes in every call that the
* analysis makes for a parameter
*
* setup-once-op.cmd says what the rule is, setupmsg.va what the module
* prints. The loader keeps back what a module says in the first of the two
* calls with which a circuit is set up, and nothing else. The sensitivity
* analysis has the circuit set up as every analysis has, and then calls
* the code that sets a module up many times more: for each parameter of
* an instance that it moves it comes to the set-up of the module for
* another matrix, where the instance is set up and is given that matrix
* and its model is told again, and it tells the module the value that it
* moves and the one that it puts back. What the module says in each of
* these calls is printed as it comes. A loader that keeps back what the
* model says where the analysis comes for another matrix as well, as if
* that were the set-up of a circuit, loses a line of the model for each
* parameter.
*
* setup-once.cir has the instances n1, n2 and n3 of the models ma and mb.
* One 'sens v(a)', which moves four parameters of each instance (r and q
* of its model, m and $mfactor). What is held:
*   - the message of the set-up of a model (MF) is printed 20 times for
*     ma, which has one instance, and 39 times for mb, which has two;
*   - each of the twelve messages of the set-up of an instance is printed
*     18 times for each of the three instances;
*   - the line of the evaluation (SV) is printed once for each instance:
*     the analysis has one operating point;
*   - no other line of the module is printed;
*   - the sensitivity of v(a) to v1 is 5/6.
* The numbers are those of the calls that the analysis makes, counted on
* this loader, and they change with what the analysis does for a
* parameter; q given a value of its own, the model does not call the
* function that says MF, which is why a model has fewer lines than its
* instances have together. Four of the lines of ma and eight of those of
* mb are from the set-up for another matrix: a loader that keeps those
* back has 16 and 31. One that prints both calls of the set-up of the
* circuit has 21, 40 and 19.
*
* The lines are counted in what the run has printed so far, see
* setup-once-tran.cmd: run by hand, the standard output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi setupmsg_compact.osdi
source setup-once.cir

* defined before the analysis, each with a value that fails
let c = 1
* the lines of each message (14) of each name (5: n1, n2, n3, ma, mb), the
* lines of the module that are none of these, and the lines read
let cnt = vector(70) - 1000
let other = 1000
let nall = 0

echo "MARK 0"
set before = "$curplot"
sens v(a)
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the sensitivity analysis did not run"
  quit 1
end
let const.c = abs(v1 - 5 / 6)
if not (const.c < 1e-6)
  echo "ERROR: the sensitivity of v(a) to v1 is not 5/6 (off by $&const.c)"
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
* an instance: every message of its set-up 18 times and the line of the
* evaluation once; a model: the message of its set-up 20 times for ma and
* 39 times for mb
    let need = 18
    if i > 2.5
      let need = 0
      if t < 0.5
        let need = 20
        if i > 3.5
          let need = 39
        end
      end
    else
      if t < 0.5
        let need = 0
      end
      if t > 12.5
        let need = 1
      end
    end
    let got = const.cnt[14 * i + t]
    if not (abs(got - need) < 0.5)
      echo "ERROR: $tag of $name has printed $&got lines in a sensitivity analysis, expected $&need: what a module says is kept back in the first call of the set-up of the circuit and printed in every other call, also where the analysis comes to the set-up for another matrix"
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

echo "INFO: a sensitivity analysis: the message of the set-up of a model 20 and 39 times, each message of the set-up of an instance 18 times, the line of the evaluation once"
quit 0
