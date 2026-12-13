* a module with an expensive evaluation is divided among the threads
*
* The other side of threads-cheap.cmd, which says what is counted and why.
* threads-costly.cir has five instances of costly (costly.va), in two
* models, and an evaluation of that module is a loop of 400 rounds of
* exp, ln, tanh, sqrt and pow: many times the cost from which the loader
* gives a module to the threads (OSDI_THREADS_COST in
* src/osdi/osdidefs.h; README has the numbers). With nothing set, the
* loader times the first loads of a transient on the thread that called
* and gives the module to the team from the next one on. It does so anew
* behind every setup of the circuit, and every analysis begins with one.
* The transient is run three times on the one circuit:
*   run 1  num_threads at 1: there is no team to give the module to. No
*          thread is added.
*   run 2  num_threads at 2: the module is timed and given to a team of
*          two. The process has one thread more.
*   run 3  num_threads at 3: the module is timed again and given to a
*          team of three. The process has two threads more than at the
*          start.
* Each transient has 30 points or more and every point is a load at
* least, several times the loads that are timed (OSDI_TIMED_LOADS).
*
* A loader that goes by the number of instances and keeps a module of
* five on one thread fails in run 2, with the number of threads it
* started with, and so does one that divides no module at all. One that
* keeps the count of its timed loads from the analysis before fails in
* run 3: it times nothing there, decides nothing, and the process keeps
* the threads of run 2.
*
* In a build without OpenMP, and where there is no /proc/self/status or
* no line "Threads:" in it, the test says so and passes.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 2
set noinit
set silent_fileio

* whether this build has OpenMP: 'version -f' has a line for it behind
* the line that heads the compilation options
version -f > threads-costly.tmp
fopen fh threads-costly.tmp r
if $fh < 0
  echo "ERROR: threads-costly.tmp, the output of 'version -f', cannot be read"
  quit 1
end
set len = 0
set at = -1
while $len >= 0 and $at < 0
  fread line $fh len
  strstr at "$line" "compilation options"
end
set omp = -1
while $len >= 0 and $omp < 0
  fread line $fh len
  strstr omp "$line" "OpenMP"
end
fclose $fh
if $at < 0
  echo "ERROR: 'version -f' printed no line with 'compilation options', it is not known whether this build has OpenMP"
  quit 1
end
if $omp < 0
  echo "NOTE: this build has no OpenMP, every module is evaluated on one thread and the threads of the process are not counted"
  quit 0
end

osdi costly_compact.osdi
source threads-costly.cir

* defined before the first analysis, each with a value that fails
let run = 0
let base = -1
let thr = -1
let points = 0

while run <= 3
  if run eq 1
    set num_threads = 1
    tran 1n 60n
    let points = length(tran1.time)
  end
  if run eq 2
    set num_threads = 2
    tran 1n 60n
    let points = length(tran2.time)
  end
  if run eq 3
    set num_threads = 3
    tran 1n 60n
    let points = length(tran3.time)
  end

* the threads of this process
  fopen fh /proc/self/status r
  if $fh < 0
    echo "NOTE: /proc/self/status cannot be read, the threads of the process are not counted"
    quit 0
  end
  set len = 0
  set at = -1
  while $len >= 0 and $at < 0
    fread line $fh len
    strstr at "$line" "Threads:"
  end
  fclose $fh
  if $at < 0
    echo "NOTE: /proc/self/status has no line 'Threads:', the threads of the process are not counted"
    quit 0
  end
  strslice count "$line" 9 20
  let thr = $count

  if run eq 0
    let base = thr
    if base < 1
      echo "ERROR: the line 'Threads:' of /proc/self/status reads '$line', no number of threads"
      quit 1
    end
  end
  if run > 0
    if not (points >= 30)
      echo "ERROR: run $&run: the transient has $&points points, expected 30 or more"
      quit 1
    end
  end
  if run eq 1
    if thr ne base
      echo "ERROR: run 1: the process has $&thr threads behind a transient of 5 instances of costly with num_threads = 1, and had $&base before it; expected the same number"
      quit 1
    end
  end
  if run eq 2
    if thr ne base + 1
      echo "ERROR: run 2: the process has $&thr threads behind a transient of 5 instances of costly with num_threads = 2, and had $&base at the start; expected one more, the evaluation of the module is expensive"
      quit 1
    end
  end
  if run eq 3
    if thr ne base + 2
      echo "ERROR: run 3: the process has $&thr threads behind a transient of 5 instances of costly with num_threads = 3, and had $&base at the start; expected two more, the module is timed anew in every analysis and its evaluation is expensive"
      quit 1
    end
  end

  let thr = -1
  let points = 0
  let run = run + 1
end

echo "INFO: 5 instances of a module with an expensive evaluation are divided among the threads, in every analysis of the circuit anew"
quit 0
