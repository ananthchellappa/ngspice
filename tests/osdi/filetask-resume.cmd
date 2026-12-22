* the files of a transient that is stopped and resumed: whole at the stop,
* and at the end the files of the run that was not stopped
*
* Where a run stops, the loader writes out and closes the files of the
* modules and remembers each name with its descriptor
* (doc/claude/specs/osdi-file-tasks.md). A run that goes on appends: to a
* file that the module opens again, and to one that it only writes to,
* with the descriptor that it has kept.
*
* filetask-resume.cir has n1 of ft_dio (filetask.va), which opens
* filetask-resume.tmp in every evaluation and writes FS, FD, FW and FM
* for each accepted timepoint, and n2 of ft_keep (filekeep.va, compiled
* with hidden state), which opens filetask-resume-keep.tmp under
* @(initial_step) and nowhere else in this run, keeps the descriptor in a
* variable and writes KP for each accepted timepoint.
*
* What is held:
*   - 'tran 1n 7n 0 1n', tran1, is the run that is not stopped: its two
*     files are kept beside the test;
*   - 'stop after 12' and the transient once more, tran2: it stops, and
*     at the stop filetask-resume.tmp has four lines for each row that
*     tran2 has then and filetask-resume-keep.tmp one: what was written is
*     in the files, not in a buffer of the simulator;
*   - 'resume': tran2 has the rows of tran1, and each of the two files is
*     the file of the first run, line for line: nothing was lost at the
*     stop, nothing written twice, and the file was not made anew;
*   - the transient a third time, which stops again, and 'quit' with the
*     run stopped: the test ends with the status 0.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
shell rm -f filetask-resume.tmp filetask-resume-dbg.tmp filetask-resume-keep.tmp
shell rm -f filetask-ref-resume.tmp filetask-ref-resume-keep.tmp
osdi filetask_compact.osdi
osdi filekeep_hs.osdi
source filetask-resume.cir

* defined before the first analysis, each with a value that fails
let rows = -1
let part = -1
let whole = -1
* the lines of a file, of its reference, and the lines that differ
let nd = -1
let nref = -1
let differ = 1000
let nall = 0

tran 1n 7n 0 1n
let const.rows = length(tran1.time)
if not (const.rows > 20)
  echo "ERROR: the transient has $&const.rows rows, expected more than 20"
  quit 1
end
shell cp filetask-resume.tmp filetask-ref-resume.tmp
shell cp filetask-resume-keep.tmp filetask-ref-resume-keep.tmp

stop after 12
tran 1n 7n 0 1n
let const.part = length(tran2.time)
if not (const.part > 5)
  echo "ERROR: the transient that is stopped has $&const.part rows, expected more than 5"
  quit 1
end
if not (const.part < const.rows - 5)
  echo "ERROR: the transient has $&const.part of $&const.rows rows behind 'stop after 12': it was not stopped"
  quit 1
end

* --- at the stop: the lines of the rows so far are in the files -----------
foreach name filetask-resume.tmp filetask-resume-keep.tmp
  let const.nd = 0
  let const.nall = 0
  set len = 0
  fopen fh $name r
  if $fh < 0
    echo "ERROR: at the stop: $name cannot be read: the module has not written its file"
    quit 1
  end
  while $len >= 0 and const.nall < 100000
    fread line $fh len
    let const.nall = const.nall + 1
    if $len >= 0
      let const.nd = const.nd + 1
    end
  end
  fclose $fh
  let per = 4
  set same = 1
  strcmp same "$name" "filetask-resume-keep.tmp"
  if $same eq 0
    let per = 1
  end
  echo "INFO: at the stop: $&const.part rows, $name has $&const.nd lines"
  if not (abs(const.nd - per * const.part) < 0.5)
    echo "ERROR: at the stop: $name has $&const.nd lines for $&const.part rows, expected $&per for each row"
    quit 1
  end
end

resume
let const.whole = length(tran2.time)
if not (abs(const.whole - const.rows) < 0.5)
  echo "ERROR: the transient that was resumed has $&const.whole rows, and the one that was not stopped $&const.rows"
  quit 1
end

* --- at the end: the files of the run that was not stopped ---------------
foreach name resume.tmp resume-keep.tmp
  let const.nd = 0
  let const.nref = 0
  let const.differ = 0
  let const.nall = 0
  fopen f1 filetask-ref-$name r
  fopen f2 filetask-$name r
  if $f1 < 0 or $f2 < 0
    echo "ERROR: filetask-$name or its copy of the first run cannot be read"
    quit 1
  end
  set len1 = 0
  set len2 = 0
  while ($len1 >= 0 or $len2 >= 0) and const.nall < 100000
    fread line1 $f1 len1
    fread line2 $f2 len2
    let const.nall = const.nall + 1
    if $len1 >= 0
      let const.nref = const.nref + 1
    end
    if $len2 >= 0
      let const.nd = const.nd + 1
    end
    set same = 1
    strcmp same "$line1" "$line2"
    if $same ne 0
      let const.differ = const.differ + 1
    end
  end
  fclose $f1
  fclose $f2
  echo "INFO: behind the resume: filetask-$name has $&const.nd lines, that of the run that was not stopped $&const.nref, $&const.differ differ"
  if not (const.nref > const.rows - 0.5)
    echo "ERROR: filetask-$name of the run that was not stopped has $&const.nref lines for $&const.rows rows"
    quit 1
  end
  if not (abs(const.nd - const.nref) < 0.5)
    echo "ERROR: filetask-$name has $&const.nd lines behind the resume, and $&const.nref in the run that was not stopped"
    quit 1
  end
  if not (const.differ < 0.5)
    echo "ERROR: $&const.differ lines of filetask-$name differ from those of the run that was not stopped"
    quit 1
  end
end

* --- a run that is stopped and not resumed --------------------------------
tran 1n 7n 0 1n
let const.part = -1
let const.part = length(tran3.time)
if not (const.part > 5)
  echo "ERROR: the third transient has $&const.part rows, expected more than 5"
  quit 1
end
if not (const.part < const.rows - 5)
  echo "ERROR: the third transient has $&const.part of $&const.rows rows: it was not stopped"
  quit 1
end
shell rm -f filetask-resume.tmp filetask-resume-dbg.tmp filetask-resume-keep.tmp
shell rm -f filetask-ref-resume.tmp filetask-ref-resume-keep.tmp
echo "INFO: a transient that is stopped and resumed leaves the files of one that is not stopped"
quit 0
