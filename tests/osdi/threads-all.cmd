* osdi_threads_from = 1 gives every module to the threads
*
* threads-below.cmd says what is counted and why. cross-lte.cir has one
* instance of crossdet, far below the 1500 from which a module is divided
* among the threads when nothing is set. With osdi_threads_from = 1 the
* loader starts the team for it: the process has one thread more behind
* the transient than before, with num_threads at 2. That is what a user
* sets for a model whose evaluation is expensive, which gains from the
* threads at any number of instances. A loader that does not read the
* variable fails here, with the number of threads it started with.
*
* In a build without OpenMP, and where there is no /proc/self/status or
* no line "Threads:" in it, the test says so and passes.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 2
set osdi_threads_from = 1
set noinit
set silent_fileio

* whether this build has OpenMP: 'version -f' has a line for it behind
* the line that heads the compilation options
version -f > threads-all.tmp
fopen fh threads-all.tmp r
if $fh < 0
  echo "ERROR: threads-all.tmp, the output of 'version -f', cannot be read"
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
source cross-lte.cir

* defined before the first analysis, each with a value that fails
let run = 0
let base = -1
let thr = -1
let points = 0

while run <= 1
  if run eq 1
    tran 10n 100n
    let points = length(tran1.time)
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
  if run eq 1
    if points < 5
      echo "ERROR: the transient has $&points points, expected 5 or more"
      quit 1
    end
    if thr ne base + 1
      echo "ERROR: the process has $&thr threads behind a transient of one instance with osdi_threads_from = 1, and had $&base before it; expected one more"
      quit 1
    end
  end

  let thr = -1
  let run = run + 1
end

echo "INFO: with osdi_threads_from = 1 a module of one instance is given to the threads"
quit 0
