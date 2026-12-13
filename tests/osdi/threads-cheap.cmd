* a module with a cheap evaluation is evaluated on one thread
*
* OSDIload() (src/osdi/osdiload.c) evaluates the instances of a module and
* then loads the matrix. With OpenMP the evaluations can be divided among
* the threads of num_threads. That costs more than it saves where an
* evaluation is cheap. So the loader times the evaluations of a module in
* its first loads behind a setup, OSDI_TIMED_LOADS of them, which it runs
* on the thread that called, and gives the module to the threads from
* then on only if one evaluation took OSDI_THREADS_COST or longer
* (src/osdi/osdidefs.h). The variable osdi_threads_from, where it is set
* to a number, takes the place of the measuring.
*
* Which way a load went shows in nothing that is computed, so this test
* counts the threads of its own process: the line "Threads:" of
* /proc/self/status, before the first analysis and behind each one. The
* runtime starts the threads of a team when the first load asks for it and
* keeps them, so a process has one thread more from that load on, with
* num_threads at 2, and a process that never asked has the number it
* started with. That is why each of the threads-*.cmd tests has a process
* of its own, and why a run that starts the team is the last one of its
* test.
*
* crossdet (cross.va, compiled with hidden state) has a cheap evaluation.
* With nothing set:
*   run 1  threads-few.cir, 3 instances in three models: no thread is
*          added.
*   run 2  threads-1500.cir, 1500 instances in ten models: no thread is
*          added. A loader that goes by the number of instances and hands
*          a module of 1500 to the threads fails here, with one more
*          thread, and so does one that hands every module to them.
*   run 3  threads-few.cir again, two transients on the one circuit. The
*          first with osdi_threads_from at 1 and num_threads at 1: the
*          variable gives the module to the team from the first load on,
*          and the team is the thread that called and no other. The
*          second with the variable unset and num_threads at 2: the setup
*          takes the module back from the threads, the loader times it
*          and leaves it on one thread. No thread is added. A loader that
*          keeps "given to the threads" from the analysis before fails
*          here, with one more thread.
* Each transient has 30 points or more and every point is a load at
* least, several times the loads that are timed: the loader has decided
* long before the end of a run.
*
* No time is asserted here. But the count follows from a time that the
* loader measured: on a machine on which an evaluation of crossdet takes
* OSDI_THREADS_COST or longer the module is given to the threads, and this
* test fails. README has how far below that cost the module was measured.
*
* A build without OpenMP has no threads to give a module to, and a count
* says nothing in it: the test says so and passes. Whether the build has
* OpenMP is read from 'version -f', which names it among the compilation
* options. Where there is no /proc/self/status, or no line "Threads:" in
* it, the test says so and passes as well. The driver takes the OpenMP
* variables out of the environment of the run (tests/bin/check_osdi.sh):
* one of them can forbid the second thread.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 2
set noinit
set silent_fileio

* whether this build has OpenMP: 'version -f' has a line for it behind
* the line that heads the compilation options
version -f > threads-cheap.tmp
fopen fh threads-cheap.tmp r
if $fh < 0
  echo "ERROR: threads-cheap.tmp, the output of 'version -f', cannot be read"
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

osdi cross_hs.osdi

* defined before the first analysis, each with a value that fails
let run = 0
let base = -1
let thr = -1
let points = 0
let first = 0

while run <= 3
  if run eq 1
    source threads-few.cir
    tran 1n 60n
    let points = length(tran1.time)
  end
  if run eq 2
    remcirc
    source threads-1500.cir
    tran 10n 35n
    let points = length(tran2.time)
  end
  if run eq 3
    remcirc
    source threads-few.cir
    set num_threads = 1
    set osdi_threads_from = 1
    tran 1n 60n
    let first = length(tran3.time)
    unset osdi_threads_from
    set num_threads = 2
    tran 1n 60n
    let points = length(tran4.time)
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
      echo "ERROR: run 1: the process has $&thr threads behind a transient of 3 instances of crossdet, and had $&base before it; expected the same number, the evaluation of the module is cheap"
      quit 1
    end
  end
  if run eq 2
    if thr ne base
      echo "ERROR: run 2: the process has $&thr threads behind a transient of 1500 instances of crossdet, and had $&base at the start; expected the same number, the evaluation of the module is cheap"
      quit 1
    end
  end
  if run eq 3
    if not (first >= 30)
      echo "ERROR: run 3: the transient with osdi_threads_from at 1 has $&first points, expected 30 or more"
      quit 1
    end
    if thr ne base
      echo "ERROR: run 3: the process has $&thr threads behind a transient of 3 instances of crossdet that came behind one with osdi_threads_from at 1, and had $&base at the start; expected the same number, the variable is no longer set and the evaluation of the module is cheap"
      quit 1
    end
  end

  let thr = -1
  let points = 0
  let run = run + 1
end

echo "INFO: 3 and 1500 instances of a module with a cheap evaluation are evaluated on one thread, also behind an analysis in which the variable gave them to the threads"
quit 0
