* a message that a module issues where it is set up is printed once for each
* analysis of a session: for an operating point, for a transient behind it
* and for an operating point behind 'reset', with KLU and with Sparse, on
* one thread and on three
*
* setup-once-op.cmd says what the rule is, setupmsg.va what the module
* prints. setup-once.cir has the instances n1, n2 and n3 of the models ma
* and mb. Each analysis command sets the circuit up anew, and the module is
* told once more: what it says belongs to that analysis and is printed
* once for it, twice in a session of two analyses. Nothing of the first
* set-up may be left for the next one, or lost in it, and 'reset' builds
* the instances anew.
*
* Twelve analyses: for one thread and for three, with osdi_threads_from at
* 1, which gives the three instances to the threads of a load; for each of
* KLU and Sparse an 'op', a 'tran 1n 3n' behind it, and an 'op' behind
* 'reset'. The circuit is set up on one thread whatever num_threads is.
* What is held, for each of the twelve:
*   - each of the twelve messages of the set-up of an instance is printed
*     once for each of the three instances, and the message of the set-up
*     of a model once for each of the two models;
*   - the line of the evaluation (SV) is printed once for each row of the
*     plot for each instance;
*   - no other line of the module is printed.
*
* The lines are counted in what the run has printed so far, see
* setup-once-tran.cmd: run by hand, the standard output has to be a file.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set osdi_threads_from = 1
set norefvalue
osdi setupmsg_compact.osdi

* defined before the first analysis, each with a value that fails
let rows = vector(12) - 1000
* per analysis: the lines of each message (14) of each name (5: n1, n2,
* n3, ma, mb) and the lines of the module that are none of these
let cnt = vector(840) - 1000
let other = vector(12) + 1000
let sec = -1
let nall = 0

foreach nthr 1 3
  set num_threads = $nthr
  foreach solver klu sparse
    source setup-once.cir
    option $solver
    foreach round first second reset
      let const.sec = const.sec + 1
      echo "MARK $&const.sec"
      set before = "$curplot"
      set same = 1
      strcmp same "$round" "second"
      if $same eq 0
        tran 1n 3n
      else
        set same = 1
        strcmp same "$round" "reset"
        if $same eq 0
          reset
          option $solver
        end
        op
      end
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $nthr threads, $solver, $round analysis: the analysis left no plot"
        quit 1
      end
      let const.rows[const.sec] = length(v(a))
    end
  end
end
echo "MARK 99"

* --- the lines that the run has printed -------------------------------------
echo "INFO: counting the lines of the module in the standard output of this run"
let const.cnt = vector(840) * 0
let const.other = vector(12) * 0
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
  if $hit eq 0 and const.sec > -0.5 and const.sec < 11.5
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
foreach nthr 1 3
  foreach solver klu sparse
    foreach round first second reset
      let r = const.rows[s]
      if not (r > 0.5)
        echo "ERROR: $nthr threads, $solver, $round analysis: the plot has $&r rows, expected one or more"
        quit 1
      end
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
              let need = r
            end
          end
          let got = const.cnt[70 * s + 14 * i + t]
          if not (abs(got - need) < 0.5)
            echo "ERROR: $nthr threads, $solver, $round analysis: $tag of $name has printed $&got lines for $&r rows, expected $&need: a message of the set-up once for each analysis, the line of the evaluation (SV) once for each row"
            quit 1
          end
          let t = t + 1
        end
        let i = i + 1
      end
      let c = const.other[s]
      if not (c < 0.5)
        echo "ERROR: $nthr threads, $solver, $round analysis: the module has printed $&c lines that are none of its messages"
        quit 1
      end
      echo "INFO: $nthr threads, $solver, $round analysis: $&r rows, each message of the set-up once"
      let s = s + 1
    end
  end
end
* the two transients of each number of threads have rows to tell an
* evaluation from a set-up by
let r = const.rows[1]
if not (r > 10)
  echo "ERROR: the first transient has $&r rows, expected more than 10"
  quit 1
end

* The threads of this process behind the last analysis, -1 where they
* cannot be counted. In a build with OpenMP there are three: the INFO
* line says the number, and threads-all.cmd asserts on such a count.
let thr = -1
set at = -1
set len = 0
fopen fh /proc/self/status r
if $fh >= 0
  while $len >= 0 and $at < 0
    fread line $fh len
    strstr at "$line" "Threads:"
  end
  fclose $fh
end
if $at >= 0
  strslice count "$line" 9 20
  let thr = $count
end

echo "INFO: each message of the set-up is printed once for each of twelve analyses, twice for the two analyses of a session, and the line of the evaluation once for each row; the process has $&thr threads behind the analyses with num_threads at 3"
quit 0
