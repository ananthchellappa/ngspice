* $fmonitor in a transient that is stopped and resumed: a line that is not
* written opens no file again
*
* monitor-points.cmd says what the rule is and monitor-file.cmd what it is
* for $fmonitor. Where a run stops, the loader closes the files of the
* modules and keeps each name with its descriptor; in the run that goes on
* a file is opened again where the first text for it comes
* (doc/claude/specs/osdi-file-tasks.md). A call of $fmonitor whose list
* has not changed is no text for its file: it is dropped where its point
* is accepted and does nothing to a file, so it opens none again
* (doc/claude/specs/osdi-monitor.md, section B).
*
* monkeep_hs.osdi is monkeep.va, compiled with hidden state. n1, n2 and n3
* of monitor-resume.cir are mon_once, 1 mS behind one source. Each opens
* a file of its own under @(initial_step), which is reached while the
* first point of the transient is solved and nowhere else, and keeps the
* descriptor: nothing opens the name behind that. In every evaluation
* each calls $fmonitor to its file with the parameter k, OM, and n2 has a
* $fstrobe to the same file with the same list in front of it, OS.
*
* 'stop after 12', tran 5n 70n 0 5n, and at the stop:
*   - the file of n1 and that of n3 have one line, OM with the 3 of k: the
*     line of the first accepted point;
*   - the file of n2 has 12 lines OS, one for each row, and one line OM,
*     the second line of the file.
* The three files are removed there, 'alter n3 k = 5', 'resume', and at
* the end, with r rows:
*   - there is no file of n1. Its $fmonitor was called for each of the
*     r - 12 points behind the stop with the value that it showed before
*     the stop, and nothing else writes to the file. A loader that opens
*     the file again for a line that it does not write leaves an empty
*     file, and one that writes the line a file with r - 12 lines;
*   - the file of n2 has r - 12 lines OS and no line OM: the kept
*     descriptor is good behind the stop, a text for it opens the file
*     again, and what $fmonitor showed is not forgotten at the resume;
*   - the file of n3 has one line, OM with the 5: a value that has
*     changed is written through the same descriptor, once.
*
* The test reads the files back from the directory that it runs in and
* removes them. The line "com_fopen() cannot open monitor-resume-1.tmp" of
* a run that passes is that of the file which is not to be there.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f monitor-resume-1.tmp monitor-resume-2.tmp monitor-resume-3.tmp
osdi monkeep_hs.osdi
source monitor-resume.cir

* defined before the first analysis, each with a value that fails
* the rows at the stop and at the end
let part = -1000
let rows = -1000
* for each file, at the stop (0 to 2) and at the end (3 to 5): its lines,
* -1 where there is no file, the lines OS and OM, the place of the last
* line OM in the file and the value in it
let nl = vector(6) - 1000
let nos = vector(6) - 1000
let nom = vector(6) - 1000
let pom = vector(6) - 1000
let kom = vector(6) - 1000
let fi = 0
let nall = 0

stop after 12
tran 5n 70n 0 5n
let const.part = length(tran1.time)

foreach base 0 3
  if $base eq 3
    shell rm -f monitor-resume-1.tmp monitor-resume-2.tmp monitor-resume-3.tmp
    alter n3 k = 5
    resume
    let const.rows = length(tran1.time)
  end
  let const.fi = 0
  foreach name monitor-resume-1.tmp monitor-resume-2.tmp monitor-resume-3.tmp
    let at = $base + const.fi
    let const.fi = const.fi + 1
    let const.nos[at] = 0
    let const.nom[at] = 0
    let const.pom[at] = 0
    let const.kom[at] = 0
    let const.nall = 0
    set len = 0
    fopen fh $name r
    if $fh < 0
      let const.nl[at] = -1
    else
      let const.nl[at] = 0
      while $len >= 0 and const.nall < 100000
        fread line $fh len
        let const.nall = const.nall + 1
        if $len >= 0
          let const.nl[at] = const.nl[at] + 1
          strslice tag "$line" 0 5
          set other = 1
          strcmp other "$tag" "OS k="
          if $other eq 0
            let const.nos[at] = const.nos[at] + 1
          end
          set other = 1
          strcmp other "$tag" "OM k="
          if $other eq 0
            let const.nom[at] = const.nom[at] + 1
            let const.pom[at] = const.nl[at]
            strslice tok "$line" 5 30
            let const.kom[at] = $tok
          end
        end
      end
      fclose $fh
    end
  end
end
shell rm -f monitor-resume-1.tmp monitor-resume-2.tmp monitor-resume-3.tmp

let c = const.part
let r = const.rows
let d = r - c
echo "INFO: $&c rows at the stop and $&r at the end"
if not (abs(c - 12) < 0.5)
  echo "ERROR: the transient has $&c rows behind 'stop after 12', expected 12: it was not stopped there"
  quit 1
end
if not (d > 9.5)
  echo "ERROR: the transient that was resumed has $&r rows, expected 10 or more behind the 12 of the stop"
  quit 1
end

* --- behind the resume: no file for a line that is not written ------------
let n = const.nl[3]
echo "INFO: behind the resume: the file of n1 has $&n lines, -1 for no file"
if not (abs(n + 1) < 0.5)
  echo "ERROR: monitor-resume-1.tmp is there behind the resume, with $&n lines: it was removed at the stop, and the value of its fmonitor is the one that it showed before the stop, so no line was to be written and nothing was to open the file again"
  quit 1
end

* --- at the stop: the line of the first point ------------------------------
foreach i 0 2
  let n = const.nl[$i]
  let m = const.nom[$i]
  let k = const.kom[$i]
  let w = $i + 1
  echo "INFO: at the stop: the file of n$&w has $&n lines, $&m of them OM, the last one with k = $&k"
  if not (abs(n - 1) < 0.5 and abs(m - 1) < 0.5 and abs(k - 3) < 0.5)
    echo "ERROR: at the stop: the file of n$&w has $&n lines and $&m lines OM, the last with k = $&k, expected the one line OM of the first point, with k = 3"
    quit 1
  end
end
let n = const.nl[1]
let s = const.nos[1]
let m = const.nom[1]
let p = const.pom[1]
let k = const.kom[1]
echo "INFO: at the stop: the file of n2 has $&n lines, $&s OS and $&m OM, which is line $&p, with k = $&k"
if not (abs(s - c) < 0.5)
  echo "ERROR: at the stop: monitor-resume-2.tmp has $&s lines OS for $&c rows, expected one for each"
  quit 1
end
if not (abs(m - 1) < 0.5 and abs(p - 2) < 0.5 and abs(k - 3) < 0.5)
  echo "ERROR: at the stop: monitor-resume-2.tmp has $&m lines OM, the last one as line $&p with k = $&k, expected one, behind the OS of the first point, with k = 3"
  quit 1
end
if not (abs(n - c - 1) < 0.5)
  echo "ERROR: at the stop: monitor-resume-2.tmp has $&n lines for $&c rows, expected one more than rows"
  quit 1
end

* --- behind the resume: the descriptor is good, and nothing is shown again -
let n = const.nl[4]
let s = const.nos[4]
let m = const.nom[4]
echo "INFO: behind the resume: the file of n2 has $&n lines, $&s OS and $&m OM, for $&d rows behind the stop"
if not (abs(s - d) < 0.5 and abs(n - d) < 0.5)
  echo "ERROR: behind the resume: monitor-resume-2.tmp has $&n lines, $&s of them OS, expected $&d of each, one OS for each row behind the stop: -1 lines say that the file was not opened again for a text"
  quit 1
end
if not (abs(m) < 0.5)
  echo "ERROR: behind the resume: monitor-resume-2.tmp has $&m lines OM, expected none: k is what the task showed before the stop"
  quit 1
end
let n = const.nl[5]
let m = const.nom[5]
let k = const.kom[5]
echo "INFO: behind the resume: the file of n3 has $&n lines, $&m of them OM, the last one with k = $&k"
if not (abs(n - 1) < 0.5 and abs(m - 1) < 0.5 and abs(k - 5) < 0.5)
  echo "ERROR: behind the resume: monitor-resume-3.tmp has $&n lines and $&m lines OM, the last with k = $&k, expected one line OM with the 5 that alter gave k at the stop"
  quit 1
end

echo "INFO: behind a stop fmonitor has opened no file for a line that it did not write, and has written the one whose value had changed"
quit 0
