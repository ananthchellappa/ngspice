* a module with 1500 instances is divided among the threads
*
* The other side of threads-below.cmd, which says what is counted and why:
* threads-1500.cir has 1500 instances of crossdet, in ten models, which is
* OSDI_THREADS_FROM (src/osdi/osdidefs.h). With nothing set, the first
* load of the transient starts the team: the process has one thread more
* behind it than before, with num_threads at 2. A loader that evaluates
* this module on one thread fails here, with the number of threads it
* started with: one that takes "fewer than 1500" for "1500 or fewer", one
* with a larger number in the place of the 1500, and one that divides no
* module at all.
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
version -f > threads-from.tmp
fopen fh threads-from.tmp r
if $fh < 0
  echo "ERROR: threads-from.tmp, the output of 'version -f', cannot be read"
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
source threads-1500.cir

* defined before the first analysis, each with a value that fails
let run = 0
let base = -1
let thr = -1
let points = 0

while run <= 1
  if run eq 1
    tran 10n 35n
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
      echo "ERROR: the process has $&thr threads behind a transient of 1500 instances, and had $&base before it; expected one more, the module has the 1500 instances that are divided among threads"
      quit 1
    end
  end

  let thr = -1
  let run = run + 1
end

echo "INFO: 1500 instances are divided among the threads"
quit 0
