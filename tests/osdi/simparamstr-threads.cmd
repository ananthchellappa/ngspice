* $simparam$str("instance") is the instance's own where the instances of
* a module are evaluated by several threads at once
*
* simstr_hs.osdi is simstr.va compiled with hidden state (openvaf-r -s).
* simparamstr-threads.cir has twelve instances of simstr and twelve of
* simkeep, each with the name that ngspice has for it in the parameter
* iname. The instances of a module share their outputs, so an output is
* the sum of what the twelve say (the head of simstr.va has the numbers):
*   own  84: each instance of simstr has 1 for its module, 2 for its
*        instance and 4 for its path
*   req  36: 1 and 2 for the string "instance" asked for by a name in a
*        parameter and by a name in a variable
*   par  372: 1 for the default of an instance parameter that is the
*        instance, computed in the setup, 2 and 4 for the two defaults
*        that are empty there, 8 and 16 for the two defaults of the
*        model that are empty because a model has no instance
*   kin  12: each instance of simkeep stored the string "instance" in a
*        variable while the first point was solved, and it is still its
*        own name at every later timepoint. The module keeps the pointer
*        it was handed, not a copy.
*   kty  48: the analysis_type that each one stored is "tran"
*   kpa  36: 1 and 2 for two defaults of parameters of simkeep that are
*        empty, analysis_type and analysis_name, in a module that is set
*        up again when the transient starts
* An instance that is told the name of another one has 2, 4, 1 or 1 less
* in own, req, par or kin, and simstr prints a line in every evaluation
* in which that is so, which simparamstr-threads.absent holds against.
*
* With osdi_threads_from = 2 the loader divides the evaluations of a
* module of two instances or more among the threads of num_threads, from
* the first load of an analysis on (threads-all.cmd), where it would keep
* modules as cheap as these on the thread that called.
*   run 1  num_threads = 1: the team is the thread that called
*   run 2  num_threads = 3: each thread evaluates four instances of a
*          module, and the process has two threads more behind the
*          transient than before it. That is how the test knows that the
*          instances were evaluated by three threads: threads-cheap.cmd
*          says what is counted and why the run that starts the team is
*          the last one.
* A loader whose threads tell their instances a name through one list
* fails run 2, and one that tells every instance of a module the same
* name fails both.
*
* In a build without OpenMP, and where there is no /proc/self/status or
* no line "Threads:" in it, the test says so, counts nothing, and still
* holds the sums of both runs.
*
* On a ngspice that hands a module no strings the model ends the first
* analysis: "unknown $simparam_str" and the name.
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
set osdi_threads_from = 2
set noinit
set silent_fileio

* whether this build has OpenMP: 'version -f' has a line for it behind
* the line that heads the compilation options
version -f > simparamstr-threads.tmp
fopen fh simparamstr-threads.tmp r
if $fh < 0
  echo "ERROR: simparamstr-threads.tmp, the output of 'version -f', cannot be read"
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
set counted = 1
if $omp < 0
  echo "NOTE: this build has no OpenMP, every module is evaluated on one thread and the threads of the process are not counted"
  set counted = 0
end

osdi simstr_hs.osdi
source simparamstr-threads.cir

* defined before the first analysis, each with a value that fails
let c = 1
let run = 1
let base = -1
let thr = -1

while run <= 2
  if run eq 2
    set num_threads = 3
  end

* the threads of this process before the transient
  if $counted
    fopen fh /proc/self/status r
    if $fh < 0
      echo "NOTE: /proc/self/status cannot be read, the threads of the process are not counted"
      set counted = 0
    end
  end
  if $counted
    set len = 0
    set at = -1
    while $len >= 0 and $at < 0
      fread line $fh len
      strstr at "$line" "Threads:"
    end
    fclose $fh
    if $at < 0
      echo "NOTE: /proc/self/status has no line 'Threads:', the threads of the process are not counted"
      set counted = 0
    end
  end
  if $counted
    strslice count "$line" 9 20
    let const.base = -1
    let const.base = $count
    if not (const.base > 0)
      echo "ERROR: the line 'Threads:' of /proc/self/status reads '$line', no number of threads"
      quit 1
    end
  end

  set before = "$curplot"
  tran 1u 40u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: run $&const.run: the transient left no plot"
    quit 1
  end
  if not (length(time) > 20)
    echo "ERROR: run $&const.run: the transient has twenty timepoints or fewer"
    quit 1
  end

  let const.c = 1
  let const.c = vecmax(abs(v(own) - 84))
  if not (const.c < 1e-9)
    echo "ERROR: run $&const.run: expected v(own) = 84 at every timepoint, 7 for each of twelve instances that are told their module, their own instance and their own path (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(req) - 36))
  if not (const.c < 1e-9)
    echo "ERROR: run $&const.run: expected v(req) = 36 at every timepoint, 3 for each of twelve instances that ask for their instance by a name in a parameter and in a variable (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(par) - 372))
  if not (const.c < 1e-9)
    echo "ERROR: run $&const.run: expected v(par) = 372 at every timepoint, 31 for each of twelve instances whose default of an instance parameter is their own instance (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(kin) - 12))
  if not (const.c < 1e-9)
    echo "ERROR: run $&const.run: expected v(kin) = 12 at every timepoint, 1 for each of twelve instances that kept their own instance from the first point (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(kty) - 48))
  if not (const.c < 1e-9)
    echo "ERROR: run $&const.run: expected v(kty) = 48 at every timepoint, 4 for each of twelve instances that kept the analysis_type tran from the first point (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(kpa) - 36))
  if not (const.c < 1e-9)
    echo "ERROR: run $&const.run: expected v(kpa) = 36 at every timepoint, 3 for each of twelve instances whose defaults that are the type and the name of an analysis are empty (off by $&const.c)"
    quit 1
  end

* the threads of this process behind the transient
  if $counted
    fopen fh /proc/self/status r
    set len = 0
    set at = -1
    while $len >= 0 and $at < 0
      fread line $fh len
      strstr at "$line" "Threads:"
    end
    fclose $fh
    strslice count "$line" 9 20
    let const.thr = -1
    let const.thr = $count
    if run eq 1
      if not (abs(const.thr - const.base) < 0.5)
        echo "ERROR: run 1: the process has $&const.thr threads behind a transient with num_threads = 1, and had $&const.base before it; expected as many"
        quit 1
      end
    end
    if run eq 2
      if not (abs(const.thr - const.base - 2) < 0.5)
        echo "ERROR: run 2: the process has $&const.thr threads behind a transient with num_threads = 3 and osdi_threads_from = 2, and had $&const.base before it; expected two more: the instances were not evaluated by three threads"
        quit 1
      end
    end
  end

  let const.run = const.run + 1
end

echo "INFO: twelve instances of a module were each told their own instance, on one thread and on three, in an evaluation and in what they kept from the first point"
quit 0
