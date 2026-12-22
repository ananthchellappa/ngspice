* a module that is told a new temperature, or a new parameter, says what
* it has to say once more: once for each telling, and once where the
* analysis begins
*
* setup-once-op.cmd says what the rule is, setupmsg.va what the module
* prints. Where an analysis begins the code that sets a module up is
* called twice, and what it says is printed once. Every later call is one
* that tells the module something new, and what it says there is printed
* as it comes: a point of a sweep of the temperature, the temperature
* that the sweep or the transient puts back at its end, an update of a
* schedule of the temperature, a parameter that 'alter' has given an
* instance of a run that is stopped. ST of the module has the temperature
* that the instance is told, in K.
*
* setup-once.cir has the instances n1, n2 and n3 of the models ma and mb.
* Six parts, and the lines of each message of the set-up of each instance
* and of each model that each has to print:
*   0  dc temp 20 40 10                      5: where the sweep begins, at
*                                            each of its three points, and
*                                            for the 27 degrees that it
*                                            puts back
*   1  option temp = 50, op                  1
*   2  tran with param=temp, 60 degrees      3: where it begins, at the
*      from 2 ns on                          update, and for the 27 degrees
*                                            that it puts back
*   3  tran that 'stop after 5' stops        1
*   4  alter n1 m = 2                        0: the module is told where
*                                            the run goes on
*   5  resume                                1
* A loader that prints both calls of the beginning has 6, 2, 4, 2, 0 and 1.
* The line of the evaluation (SV) is printed once for each row: 3 in the
* sweep, 1 in the op, one for each row of the transients, of which the
* stopped one has its first five in 3 and the others in 5.
* setup-once-temp.once holds the lines of ST with a temperature that the
* run has once: 20, 30 and 40 degrees of the sweep, the 50 degrees of the
* op and the 60 degrees of the schedule.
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

* defined before the first analysis, each with a value that fails
* per part: the rows, the lines of each message (14) of each name (5: n1,
* n2, n3, ma, mb) and the lines of the module that are none of these
let rows = vector(6) - 1000
let cnt = vector(420) - 1000
let other = vector(6) + 1000
let sec = -1
let nall = 0

echo "MARK 0"
dc temp 20 40 10
let const.rows[0] = length(v(a))

echo "MARK 1"
option temp = 50
op
let const.rows[1] = length(v(a))

option temp = 27
echo "MARK 2"
tran 1n 4n param=temp param_vec=[2n 60]
let const.rows[2] = length(time)

stop after 5
echo "MARK 3"
tran 1n 4n
let const.rows[3] = length(time)
echo "MARK 4"
alter n1 m = 2
let const.rows[4] = 0
echo "MARK 5"
resume
let const.rows[5] = length(time) - const.rows[3]
echo "MARK 99"

let r = const.rows[0]
if not (abs(r - 3) < 0.5)
  echo "ERROR: 0: the sweep of the temperature has $&r rows, expected 3"
  quit 1
end
let r = const.rows[1]
if not (abs(r - 1) < 0.5)
  echo "ERROR: 1: the operating point analysis at 50 degrees has $&r rows, expected 1"
  quit 1
end
let r = const.rows[2]
if not (r > 10)
  echo "ERROR: 2: the transient with a schedule of the temperature has $&r rows, expected more than 10"
  quit 1
end
let r = const.rows[3]
if not (abs(r - 5) < 0.5)
  echo "ERROR: 3: the transient was stopped with $&r rows, expected 5"
  quit 1
end
let r = const.rows[5]
if not (r > 10)
  echo "ERROR: 5: the transient that went on has $&r rows behind the stop, expected more than 10"
  quit 1
end

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(420) * 0
let const.other = vector(6) * 0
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
  strstr hit "$line" "OSDI"
  if $hit eq 0 and const.sec > -0.5 and const.sec < 5.5
    let s = const.sec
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
      let j = 70 * s + 14 * i + t
      let const.cnt[j] = const.cnt[j] + 1
    else
      let const.other[s] = const.other[s] + 1
    end
  end
end
fclose $fh

let s = 0
foreach tellings 5 1 3 1 0 1
  let r = const.rows[s]
  let i = 0
  foreach name n1 n2 n3 ma mb
    let t = 0
    foreach tag MF SA SK SP SM ST SD SW SG SI SN SE SX SV
* an instance: every message of its set-up once for each telling and the
* line of the evaluation for each row; a model: the message of its set-up
* once for each telling
      let need = $tellings
      if i > 2.5
        if t > 0.5
          let need = 0
        end
      else
        if t < 0.5
          let need = 0
        end
        if t > 12.5
          let need = r
        end
      end
      let got = const.cnt[70 * s + 14 * i + t]
      if not (abs(got - need) < 0.5)
        echo "ERROR: part $&s: $tag of $name has printed $&got lines, expected $&need: a message of the set-up once where the analysis begins and once for each later telling ($tellings in all), the line of the evaluation (SV) once for each of $&r rows"
        quit 1
      end
      let t = t + 1
    end
    let i = i + 1
  end
  let c = const.other[s]
  if not (c < 0.5)
    echo "ERROR: part $&s: the module has printed $&c lines that are none of its messages"
    quit 1
  end
  echo "INFO: part $&s: $&r rows, each message of the set-up $tellings times"
  let s = s + 1
end

echo "INFO: a sweep of the temperature, a second temperature, a schedule of the temperature and a parameter given to a stopped run: each message of the set-up once where the analysis begins and once for each later telling"
quit 0
