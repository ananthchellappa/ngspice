* A parameter of the model whose default reads a parameter of the instance
* has the value that follows from the instance, whichever card gave that
*
* A Verilog-A module may have
*     (* type = "instance" *) parameter real w = 1;
*     parameter real p = 2 * w;
* By the language the default of p is worked out with the w that the
* instance has. ngspice takes a parameter of the instance on a .model card
* for the value of every instance of that model: it writes the w of the
* card into each instance, as it writes the w of an instance line, and
* never into the model. The compiled module therefore has to work p out
* for each instance, in the code that sets the instance up. A library of
* OpenVAF-Reloaded before its commit 5962000d is said not to: on
* 2026-12-12 a module of 8ea6a5ae worked with w = 4 and p = 2 where the
* model card or the instance line gave w = 4 (doc/codex/issues/0099).
*
* pdep_compact.osdi is pdep.va (README): p siemens from the terminal a
* and w siemens from the terminal b to the reference node, and the two
* numbers once more as the output variables pv and wv of the instance.
* instparam-default.cir has six instances, each with a source of 1 V of
* its own at each terminal, so that the current of the source at a is
* -p ampere and that of the source at b is -w ampere:
*   n1  w = 4 on the model card                        w 4, p 8
*   n2  w = 4 on the instance line                     w 4, p 8
*   n3  the model of n2, w on no card                  w 1, p 2
*   n4  w = 4 on the model card                        w 4, p 8
*   n5  the model of n4, w = 3 on the instance line    w 3, p 6
*   n6  w = 4 and p = 5 on the model card              w 4, p 5
* Every check reads an instance five times: the two currents, the two
* output variables, and @n[w], the w that ngspice reads back.
*
* A. With one thread, with KLU and with Sparse, seven operating points
*    of the one circuit:
*    1  the deck
*    2  the same analysis once more
*    3  behind 'altermod ptwo w = 5'. ngspice has no altermod for a
*       parameter of the instance: the command is refused, which the
*       .expect file holds, and every instance is what it was
*    4  behind 'alter' of w on n3, n4, n5 and n6: p of the first three is
*       twice the new w, also of n4, whose w was that of its model card;
*       p of n6 stays the 5 of its card
*    5  behind 'altermod' of p on the models of n1 and n6: p is the value
*       that the command gave, for n1 in the place of the default
*    6  behind 'reset': the instances of the deck again, n1 with the
*       default once more
*    7  behind the 'alter' commands of 4 once more
*    The p that is given on a card or by altermod is read back as
*    @pboth[p]. The p of a model that no card gives is not read back
*    here: what ngspice reads is the model's own number, twice the w of
*    the model, which ngspice does not write, and not the p of an
*    instance (doc/codex/issues/0099, under "Limits").
* B. With three threads and osdi_threads_from = 1, which divides the six
*    instances among the threads from the first load on (threads-all.cmd),
*    with KLU and with Sparse: the operating point of the deck, and a
*    transient in which every timepoint has the same currents. The
*    process has two threads more behind this part than before it, which
*    is how the test knows that three threads evaluated the instances
*    (threads-cheap.cmd says what is counted). In a build without OpenMP,
*    and where there is no /proc/self/status or no line "Threads:" in it,
*    the test says so, counts nothing, and still holds the numbers.
*
* The test passes on the ngspice that it was written on: the difference
* of 2026-12-12 was in the library. It fails with a library whose p does
* not follow the w of the instance, at n1 of the first operating point,
* with w = 4 and p = 2.
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
set noinit
set silent_fileio

* whether this build has OpenMP: 'version -f' has a line for it behind
* the line that heads the compilation options
version -f > instparam-default.tmp
fopen fh instparam-default.tmp r
if $fh < 0
  echo "ERROR: instparam-default.tmp, the output of 'version -f', cannot be read"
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

osdi pdep_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each check sets its sums to a value that fails first.
* ep and ew are the p and the w that instance k is expected to work
* with, at the index k; eg is the p that is given for the model of n6.
let c = 1
let d = 1
let e = 1
let ep = vector(7)
let ew = vector(7)
let eg = -1
let xp = -1
let xw = -1
let gp = -1
let gw = -1
let n = 0
let base = -1
let thr = -1

* --- A. one thread ---------------------------------------------------------
foreach solver klu sparse
  source instparam-default.cir
  option $solver

  foreach stage 1 2 3 4 5 6 7
* the instances of the deck
    if $stage eq 1 or $stage eq 6
      let const.ep[1] = 8
      let const.ep[2] = 8
      let const.ep[3] = 2
      let const.ep[4] = 8
      let const.ep[5] = 6
      let const.ep[6] = 5
      let const.ew[1] = 4
      let const.ew[2] = 4
      let const.ew[3] = 1
      let const.ew[4] = 4
      let const.ew[5] = 3
      let const.ew[6] = 4
      let const.eg = 5
    end
* a parameter of the instance is no parameter of the model for altermod
    if $stage eq 3
      altermod ptwo w = 5
    end
* w of four instances: p follows it where no card gave p
    if $stage eq 4 or $stage eq 7
      alter n3 w = 2.5
      alter n4 w = 6
      alter @n5[w] = 7
      alter n6 w = 9
      let const.ep[3] = 5
      let const.ep[4] = 12
      let const.ep[5] = 14
      let const.ew[3] = 2.5
      let const.ew[4] = 6
      let const.ew[5] = 7
      let const.ew[6] = 9
    end
* p of two models: the value of the command, whatever w is
    if $stage eq 5
      altermod pcard p = 3
      altermod pboth p = 11
      let const.ep[1] = 3
      let const.ep[6] = 11
      let const.eg = 11
    end
    if $stage eq 6
      reset
      option $solver
    end

    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: A$stage, $solver: the operating point analysis left no plot"
      quit 1
    end

    foreach k 1 2 3 4 5 6
      let const.xp = const.ep[$k]
      let const.xw = const.ew[$k]
      let const.c = 1
      let const.c = abs(i(va{$k}) + const.xp)
      let const.d = 1
      let const.d = abs(i(vb{$k}) + const.xw)
      let const.e = 1
      let const.e = abs(@n{$k}[pv] - const.xp) + abs(@n{$k}[wv] - const.xw) + abs(@n{$k}[w] - const.xw)
      if not (const.c + const.d + const.e < 1e-9)
        let const.gp = -1
        let const.gp = -i(va{$k})
        let const.gw = -1
        let const.gw = -i(vb{$k})
        print @n{$k}[pv] @n{$k}[wv] @n{$k}[w]
        echo "ERROR: A$stage, $solver: n$k works with p = $&const.gp and w = $&const.gw by the currents of its two sources, expected p = $&const.xp and w = $&const.xw in the currents (off by $&const.c and $&const.d), in the output variables pv and wv and in the w that is read back from n$k (off by $&const.e together)"
        quit 1
      end
    end

    let const.c = 1
    let const.c = abs(@pboth[p] - const.eg)
    if not (const.c < 1e-9)
      print @pboth[p]
      echo "ERROR: A$stage, $solver: @pboth[p] is not the $&const.eg that was given for the model (off by $&const.c)"
      quit 1
    end
  end
  remcirc
end

* --- B. three threads --------------------------------------------------------
set num_threads = 3
set osdi_threads_from = 1
let const.ep[1] = 8
let const.ep[2] = 8
let const.ep[3] = 2
let const.ep[4] = 8
let const.ep[5] = 6
let const.ep[6] = 5
let const.ew[1] = 4
let const.ew[2] = 4
let const.ew[3] = 1
let const.ew[4] = 4
let const.ew[5] = 3
let const.ew[6] = 4

* the threads of this process before the first analysis of this part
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

foreach solver klu sparse
  source instparam-default.cir
  option $solver

  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the operating point analysis left no plot"
    quit 1
  end
  foreach k 1 2 3 4 5 6
    let const.xp = const.ep[$k]
    let const.xw = const.ew[$k]
    let const.c = 1
    let const.c = abs(i(va{$k}) + const.xp)
    let const.d = 1
    let const.d = abs(i(vb{$k}) + const.xw)
    let const.e = 1
    let const.e = abs(@n{$k}[pv] - const.xp) + abs(@n{$k}[wv] - const.xw) + abs(@n{$k}[w] - const.xw)
    if not (const.c + const.d + const.e < 1e-9)
      let const.gp = -1
      let const.gp = -i(va{$k})
      let const.gw = -1
      let const.gw = -i(vb{$k})
      print @n{$k}[pv] @n{$k}[wv] @n{$k}[w]
      echo "ERROR: B, $solver, three threads: n$k works with p = $&const.gp and w = $&const.gw by the currents of its two sources in the operating point, expected p = $&const.xp and w = $&const.xw in the currents (off by $&const.c and $&const.d), in the output variables pv and wv and in the w that is read back from n$k (off by $&const.e together)"
      quit 1
    end
  end

  set before = "$curplot"
  tran 1u 20u
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: the transient left no plot"
    quit 1
  end
  let const.n = 0
  let const.n = length(time)
  if not (const.n > 20)
    echo "ERROR: B, $solver: the transient has $&const.n timepoints, twenty or fewer"
    quit 1
  end
  foreach k 1 2 3 4 5 6
    let const.xp = const.ep[$k]
    let const.xw = const.ew[$k]
    let const.c = 1
    let const.c = vecmax(abs(i(va{$k}) + const.xp))
    let const.d = 1
    let const.d = vecmax(abs(i(vb{$k}) + const.xw))
    if not (const.c + const.d < 1e-9)
      echo "ERROR: B, $solver, three threads: n$k does not work with p = $&const.xp and w = $&const.xw at every timepoint of the transient: the currents of its two sources are off by up to $&const.c and $&const.d"
      quit 1
    end
  end
  remcirc
end

* the threads of this process behind the analyses of this part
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
  if not (abs(const.thr - const.base - 2) < 0.5)
    echo "ERROR: B: the process has $&const.thr threads behind the analyses with num_threads = 3 and osdi_threads_from = 1, and had $&const.base before them; expected two more: the instances were not evaluated by three threads"
    quit 1
  end
end

echo "INFO: the default of a model parameter that reads an instance parameter follows the w of each instance: from the model card, from the instance line, behind alter and reset, on one thread and on three, with KLU and with Sparse"
quit 0
