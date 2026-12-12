* a module with too few instances for the threads is evaluated on one
*
* OSDIload() (src/osdi/osdiload.c) evaluates the instances of a module and
* then loads the matrix. With OpenMP the evaluations can be divided among
* the threads of num_threads. That costs more than it saves where a module
* has few instances, so a module with fewer than OSDI_THREADS_FROM
* instances in the circuit, 1500, is evaluated by the thread that called,
* and no team of threads is started for it. The variable
* osdi_threads_from puts another number in the place of the 1500.
*
* Which way a load went shows in nothing that is computed, so this test
* counts the threads of its own process: the line "Threads:" of
* /proc/self/status, before the first analysis and behind each one. The
* runtime starts the threads of a team when the first load asks for it and
* keeps them, so a process has one thread more from that load on, with
* num_threads at 2, and a process that never asked has the number it
* started with. That is why each of the threads-*.cmd tests has a process
* of its own, and why the run that starts the team is the last one here.
*
* threads-1499.cir has 1499 instances of crossdet (cross.va, compiled
* with hidden state), in ten models.
*   run 1  nothing set: no thread is added. A loader that hands every
*          module to the threads fails here, with one more thread.
*   run 2  osdi_threads_from = 1499: the module has that many instances,
*          and one thread is added.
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
version -f > threads-below.tmp
fopen fh threads-below.tmp r
if $fh < 0
  echo "ERROR: threads-below.tmp, the output of 'version -f', cannot be read"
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
source threads-1499.cir

* defined before the first analysis, each with a value that fails
let run = 0
let base = -1
let thr = -1
let points = 0

while run <= 2
  if run eq 1
    tran 10n 35n
    let points = length(tran1.time)
  end
  if run eq 2
    set osdi_threads_from = 1499
    tran 10n 35n
    let points = length(tran2.time)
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
    if points < 5
      echo "ERROR: run $&run: the transient has $&points points, expected 5 or more"
      quit 1
    end
  end
  if run eq 1
    if thr ne base
      echo "ERROR: run 1: the process has $&thr threads behind a transient of 1499 instances, and had $&base before it; expected the same number, the module is below the 1500 instances that are divided among threads"
      quit 1
    end
  end
  if run eq 2
    if thr ne base + 1
      echo "ERROR: run 2: the process has $&thr threads behind a transient of 1499 instances with osdi_threads_from = 1499, and had $&base at the start; expected one more"
      quit 1
    end
  end

  let thr = -1
  let points = 0
  let run = run + 1
end

echo "INFO: 1499 instances are evaluated on one thread, and on two with osdi_threads_from = 1499"
quit 0
