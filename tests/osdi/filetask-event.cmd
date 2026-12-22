* a named event behind $fclose: what the instance writes in the evaluation
* for the event, at the timepoint whose accept closed its file, goes
* nowhere until that evaluation has opened the name again
*
* A close takes effect where its point is accepted, and from there on the
* file takes no text of the instance that closed it
* (doc/claude/specs/osdi-file-tasks.md, section D). An event that occurs
* at an accepted timepoint has its instance evaluated once more at that
* timepoint, and a named event that its statement triggers once more
* again. The second of these is behind the accept of the first, so behind
* a close that the statement of the first made: what it writes to the
* descriptor, with $fstrobe or with $fdebug, is for a file that the module
* has closed, and is not written. The close itself is carried out later,
* so that the instances which are accepted behind this one still write.
*
* filekeep_hs.osdi is filekeep.va, compiled with hidden state. ft_event
* opens its file under @(initial_step) and keeps the descriptor. In every
* evaluation it writes EG ($fdebug) and ES ($fstrobe) to it and EV
* ($strobe) to the standard output, each with the time in 16 digits and
* the variable n, which is 0 from the start. Behind them, under
* @(timer(1n)), it closes the file, sets n to 1 and triggers the event
* more; the statement of that event sets n to 2 and, with again = 1, opens
* the file again. So a line with n=1 is one of the evaluation for the
* named event, at 1 ns, and it is written ahead of the open of that
* evaluation.
*
* filetask-event.cir has two instances behind a sine in a circuit that is
* linear: n1 with again = 0 and filetask-event.tmp, and n2 with again = 1
* and filetask-event-again.tmp.
*
* What is held, for 'tran 0.2n 2n':
*   - filetask-event.tmp has the line ES of each row of the plot up to
*     1 ns, the row at 1 ns included, with the time of the row, and no
*     line behind them: every line of it says n=0;
*   - filetask-event-again.tmp has the line ES of every row of the plot,
*     with n=0 up to 1 ns and n=2 behind it: the open in the statement of
*     the event appends, and the rows behind it are written;
*   - neither file has a line with n=1, of ES or of EG;
*   - both have more lines EG than ES: $fdebug writes in every iteration;
*   - the transient has rows behind 1 ns, or this would hold nothing;
*   - filetask-event.once: each instance has printed EV with n=1 once, so
*     the evaluation behind the close has taken place.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-event.tmp filetask-event-again.tmp
osdi filekeep_hs.osdi
source filetask-event.cir

* defined before the analysis, each with a value that fails
let rows = -1
* the rows up to the close, the row of the close included, and behind it
let nbefore = -1
let nafter = -1
* per file: its lines ES and EG, those that are neither, those of ES with
* another time than their row, and those with another n than their time
* has
let ns = -1
let ng = -1
let other = 1000
let wrong = 1000
let late = 1000
* the lines ES that the file is to have
let want = -1
let nall = 0

tran 0.2n 2n
let const.rows = length(tran1.time)
if not (const.rows > 10)
  echo "ERROR: the transient has $&const.rows rows, expected more than 10"
  quit 1
end
let const.nbefore = 0
let const.nafter = 0
let k = 0
while k < const.rows - 0.5
  if tran1.time[k] < 1.0005e-9
    let const.nbefore = const.nbefore + 1
  else
    let const.nafter = const.nafter + 1
  end
  let k = k + 1
end
echo "INFO: $&const.rows rows: $&const.nbefore up to 1 ns, $&const.nafter behind it"
if not (const.nbefore > 2.5)
  echo "ERROR: the transient has $&const.nbefore rows up to 1 ns, expected three or more"
  quit 1
end
if not (const.nafter > 2.5)
  echo "ERROR: the transient has $&const.nafter rows behind 1 ns, expected three or more: this run does not show a file that is closed"
  quit 1
end

foreach name filetask-event.tmp filetask-event-again.tmp
  let const.want = const.nbefore
  set same = 1
  strcmp same "$name" "filetask-event-again.tmp"
  if $same eq 0
    let const.want = const.rows
  end
  let const.ns = 0
  let const.ng = 0
  let const.other = 0
  let const.wrong = 0
  let const.late = 0
  let const.nall = 0
  set len = 0
  fopen fh $name r
  if $fh < 0
    echo "ERROR: $name cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let t = -1
      strslice tok "$line" 3 21
      let t = $tok
* n is 0 up to the close and 2 behind the statement of the named event
      let good = 0
      if t < 1.0005e-9
        strstr hit "$line" " n=0"
      else
        strstr hit "$line" " n=2"
      end
      if $hit eq 24 and $len eq 28
        let good = 1
      end
      if not (t > -0.5)
        let good = 0
      end
      if good < 0.5
        let const.late = const.late + 1
      end
      let kind = 2
      strstr hit "$line" "EG "
      if $hit eq 0
        let kind = 0
        let const.ng = const.ng + 1
      end
      strstr hit "$line" "ES "
      if $hit eq 0
        let kind = 1
        let d = 1
        if const.ns < const.rows - 0.5
          let d = abs(t - tran1.time[const.ns]) - 1e-12 * abs(t)
        end
        if not (d < 1e-25)
          let const.wrong = const.wrong + 1
        end
        let const.ns = const.ns + 1
      end
      if kind > 1.5
        let const.other = const.other + 1
      end
    end
  end
  fclose $fh
  echo "INFO: $name has $&const.ns lines ES and $&const.ng lines EG for $&const.rows rows, $&const.nbefore of them up to 1 ns"
  if not (const.late < 0.5)
    echo "ERROR: $name has $&const.late lines with another n than 0 up to 1 ns and 2 behind it: a line with n=1 is one that the instance wrote behind its own close, in the evaluation for the named event"
    quit 1
  end
  if not (abs(const.ns - const.want) < 0.5)
    echo "ERROR: $name has $&const.ns lines ES, expected $&const.want: of $&const.rows rows, $&const.nbefore are up to the close at 1 ns"
    quit 1
  end
  if not (const.other < 0.5)
    echo "ERROR: $name has $&const.other lines that are neither ES nor EG"
    quit 1
  end
  if not (const.wrong < 0.5)
    echo "ERROR: $name has $&const.wrong lines ES with another time than the row of the plot that they are the lines of"
    quit 1
  end
  if not (const.ng > const.ns + 0.5)
    echo "ERROR: $name has $&const.ng lines EG and $&const.ns lines ES, expected more of EG: one in every iteration"
    quit 1
  end
end

shell rm -f filetask-event.tmp filetask-event-again.tmp
echo "INFO: the evaluation for a named event writes nothing to a file that its instance has closed at that timepoint"
quit 0
