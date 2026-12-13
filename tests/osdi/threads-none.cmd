* osdi_threads_from, set to a number, takes the place of the measuring
*
* threads-cheap.cmd says what is counted and why. With the variable at a
* number the loader times nothing: a module with that many instances or
* more is divided among the threads from its first load on, and no other
* module is. Each run here is one in which the measuring would go the
* other way.
*
* threads-costly.cir has five instances of costly, whose evaluation is
* expensive: with nothing set they are divided among the threads
* (threads-costly.cmd).
*   run 1  osdi_threads_from = 0: no thread is added. A loader that does
*          not read the variable fails here, and so does one that hands
*          every module to the threads, each with one more thread.
*   run 2  osdi_threads_from = 6: the module has fewer instances than
*          that, and no thread is added.
* threads-1500.cir has 1500 instances of crossdet, whose evaluation is
* cheap: with nothing set they stay on one thread (threads-cheap.cmd).
*   run 3  osdi_threads_from = 1501: no thread is added.
*   run 4  osdi_threads_from = 1500: one thread is added. A loader that
*          does not read the variable fails here, with the number of
*          threads it started with. The variable is read in every setup
*          of the circuit, so it holds for the analysis that follows it.
* The transients of runs 1 and 2 have 30 points or more, several times
* the loads that a loader which does not read the variable would time.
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
version -f > threads-none.tmp
fopen fh threads-none.tmp r
if $fh < 0
  echo "ERROR: threads-none.tmp, the output of 'version -f', cannot be read"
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
osdi costly_compact.osdi

* defined before the first analysis, each with a value that fails
let run = 0
let base = -1
let thr = -1
let points = 0

while run <= 4
  if run eq 1
    source threads-costly.cir
    set osdi_threads_from = 0
    tran 1n 60n
    let points = length(tran1.time)
  end
  if run eq 2
    set osdi_threads_from = 6
    tran 1n 60n
    let points = length(tran2.time)
  end
  if run eq 3
    remcirc
    source threads-1500.cir
    set osdi_threads_from = 1501
    tran 10n 35n
    let points = length(tran3.time)
  end
  if run eq 4
    set osdi_threads_from = 1500
    tran 10n 35n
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
      echo "ERROR: run 1: the process has $&thr threads behind a transient of 5 instances of costly with osdi_threads_from = 0, and had $&base before it; expected the same number"
      quit 1
    end
  end
  if run eq 2
    if thr ne base
      echo "ERROR: run 2: the process has $&thr threads behind a transient of 5 instances of costly with osdi_threads_from = 6, and had $&base at the start; expected the same number"
      quit 1
    end
  end
  if run eq 3
    if thr ne base
      echo "ERROR: run 3: the process has $&thr threads behind a transient of 1500 instances of crossdet with osdi_threads_from = 1501, and had $&base at the start; expected the same number"
      quit 1
    end
  end
  if run eq 4
    if thr ne base + 1
      echo "ERROR: run 4: the process has $&thr threads behind a transient of 1500 instances of crossdet with osdi_threads_from = 1500, and had $&base at the start; expected one more"
      quit 1
    end
  end

  let thr = -1
  let points = 0
  let run = run + 1
end

echo "INFO: osdi_threads_from at 0 and at 6 keeps 5 expensive instances on one thread, at 1501 it keeps 1500 cheap ones there, and at 1500 it divides them"
quit 0
