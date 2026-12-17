* A sensitivity analysis leaves the parameters of a code model of XSPICE
* out, says so, and works out the others
*
* For each parameter the sensitivity analysis sets the one device up a
* second time, into a matrix of its own (sens_sens() in
* src/spicelib/analysis/cktsens.c). A code model cannot be set up twice
* (MIFsetup() in src/xspice/mif/mifsetup.c): its setup makes a branch
* equation for each voltage output and each current input, where the
* setup of every other device keeps the one it has; it forgets the states
* that the model has allocated; and it numbers the states of the inputs
* anew, from 0, where other devices keep theirs. So 'sens v(d)' of a
* circuit with a code model, without words that name parameters, ended
* in one of three ways:
*
*   - "Internal Error: node allocation in DEVsetup() during sensitivity
*     analysis" and exit status 1, with a model that has a voltage output
*     (sens-xspice-mult.cir);
*   - a segmentation fault, with a model that has no such port and keeps
*     states (an integrator with a current output; not held here);
*   - a plot, with a model that has neither (sens-xspice-states.cir, a
*     gain block with a current output): and the diode d1 of that
*     circuit, whose voltage is the first number that a device keeps,
*     had the 2 V of the input of the code model for its voltage behind
*     the analysis.
*
* The parameters of code models are left out of the analysis, which says
* so in one line: "Warning: sens: no sensitivity is worked out for the
* parameters of XSPICE code models; they are left out of the result (the
* first of them is a1:out_gain)". Every other parameter is worked out.
*
*   A. sens-xspice-mult.cir, 'sens v(d)': a plot; rd and re are what two
*      operating points give, to 1e-5 of the value; the plot has no
*      vector of a1; the line is printed once.
*   B. The same circuit, 'sens v(out) ac lin 3 100 1000': a plot with
*      three rows; rl has a positive real part and is what two ac
*      analyses give, to 1e-5; no vector of a1; the line once, not once
*      for each frequency.
*   C. 'sens v(d) rd re', which names no parameter of a code model, does
*      not print the line. 'sens v(d) a1:out_gain', which names nothing
*      else, prints it and leaves no plot.
*   D. sens-xspice-states.cir, 'sens v(y)': a plot without a vector of
*      a1, and behind it the diode has the voltage of the operating
*      point, to 1e-4 of it.
*
* It fails in A on a ngspice that sets a code model up for its
* parameters: the process ends with the internal error and status 1.
* With A to C cut out it fails in D: "the diode has 2 V".
*
* Each part runs with KLU and with Sparse.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first. Each number that a check reads is seeded
* with a value that fails, and each check passes on a comparison that a
* number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 1
let s = -1
let n = -1
let nvec = -1
let nlong = -1
let vd = 0

* tests/bin/spinit, which the pipe suite uses, loads no code models, so
* the one that is needed is loaded here from the build tree. The tests run
* with the build directory tests/regression/pipe as working directory, so
* the .cm files sit three levels up. Not to find it is a failure: the
* test is run in a build with XSPICE only (Makefile.am), so the file
* exists.
set cmdir = "../../../src/xspice/icm"
set silent_fileio
let have_cm = 0
fopen fh "$cmdir/analog/analog.cm"
if $fh >= 0
  fclose $fh
  let have_cm = 1
end
unset silent_fileio
if have_cm < 1
  echo "ERROR: there is no analog.cm under $cmdir"
  quit 1
end
codemodel $cmdir/analog/analog.cm

foreach solver klu sparse
* --- what two operating points give for rd and re, two ac analyses for rl
  source sens-xspice-mult.cir
  option $solver
  alter rd = 1000.1
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rd above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rd = 999.9
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with rd below left no plot"
    quit 1
  end
  let const.want_rd = 0
  let const.want_rd = ({$pa}.v(d) - v(d)) / 0.2
  alter rd = 1000
  alter re = 3000.3
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with re above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter re = 2999.7
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the operating point analysis with re below left no plot"
    quit 1
  end
  let const.want_re = 0
  let const.want_re = ({$pa}.v(d) - v(d)) / 0.6
  alter re = 3000
  let const.c = 1
  let const.c = abs(const.want_rd / -1.125e-3 - 1) + abs(const.want_re / 3.75e-4 - 1)
  if not (const.c < 1e-6)
    echo "ERROR: $solver: expected -1.125e-3 and 3.75e-4 from two operating points each for rd and re (they give $&const.want_rd and $&const.want_re)"
    quit 1
  end
  alter rl = 1000.1
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with rl above left no plot"
    quit 1
  end
  set pa = "$curplot"
  alter rl = 999.9
  set before = "$curplot"
  ac lin 3 100 1000
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the ac analysis with rl below left no plot"
    quit 1
  end
  set plot_rl = "$curplot"
  let want = ({$pa}.v(out) - v(out)) / 0.2
  alter rl = 1000

* --- A. the DC form without words, in a circuit that is read anew
  source sens-xspice-mult.cir
  option $solver
  set before = "$curplot"
  sens v(d) >& sxs_dc.txt
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: A, $solver: sens v(d) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(rd / const.want_rd - 1) + abs(re / const.want_re - 1)
  if not (const.c < 1e-5)
    print rd re
    echo "ERROR: A, $solver: sens v(d) has not what two operating points give for rd and re, $&const.want_rd and $&const.want_re, to 1e-5 of it (off by $&const.c)"
    quit 1
  end
  display >& sxs_dc_vec.txt

* --- B. the ac form without words
  set before = "$curplot"
  sens v(out) ac lin 3 100 1000 >& sxs_ac.txt
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: B, $solver: sens v(out) ac lin 3 100 1000 left no plot"
    quit 1
  end
  let const.s = -1
  let const.s = vecmin(real(rl))
  if not (const.s > 0)
    print rl {$plot_rl}.want
    echo "ERROR: B, $solver: the value of sens v(out) ac for rl has a real part that is not positive at each of the three frequencies (the least is $&const.s)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(rl - {$plot_rl}.want) / abs({$plot_rl}.want)) + abs(length(rl) - 3)
  if not (const.c < 1e-5)
    print rl {$plot_rl}.want
    echo "ERROR: B, $solver: sens v(out) ac has not what two ac analyses give for rl at each of three frequencies, to 1e-5 of it (off by $&const.c)"
    quit 1
  end
  display >& sxs_ac_vec.txt

* --- C. with words
  set before = "$curplot"
  sens v(d) rd re >& sxs_words.txt
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: C, $solver: sens v(d) rd re left no plot"
    quit 1
  end
  set before = "$curplot"
  sens v(d) a1:out_gain >& sxs_named.txt
  set same = 0
  strcmp same "$curplot" "$before"
  if $same ne 0
    echo "ERROR: C, $solver: sens v(d) a1:out_gain left a plot, $curplot, where no parameter is worked out"
    quit 1
  end

* --- D. a code model without a branch equation, and the diode beside it
  source sens-xspice-states.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.vd = 0
  let const.vd = @d1[vd]
  if not (abs(const.vd / 0.67987 - 1) < 1e-3)
    echo "ERROR: D, $solver: expected 0.67987 V across the diode at the operating point (it has $&const.vd)"
    quit 1
  end
  set before = "$curplot"
  sens v(y) >& sxs_states.txt
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: sens v(y) left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(@d1[vd] / const.vd - 1)
  if not (const.c < 1e-4)
    let const.s = @d1[vd]
    echo "ERROR: D, $solver: behind sens v(y) the diode has $&const.s V, not the $&const.vd V of the operating point"
    quit 1
  end
  display >& sxs_states_vec.txt

* --- the lines of each file of messages that say what is left out, and
* --- the lines of each list of vectors that name a vector, and one of a1
  foreach f sxs_dc.txt sxs_ac.txt sxs_words.txt sxs_named.txt sxs_states.txt sxs_dc_vec.txt sxs_ac_vec.txt sxs_states_vec.txt
    let const.n = 0
    let const.nvec = 0
    let const.nlong = 0
    set n1 = 1
    fopen f1 $f r
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" "left out of the result"
        if $pos >= 0
          let const.n = const.n + 1
        end
        strstr pos "$ln" "a1:"
        if $pos >= 0
          let const.nvec = const.nvec + 1
        end
        strstr pos "$ln" " long"
        if $pos >= 0
          let const.nlong = const.nlong + 1
        end
      end
    end
    fclose $f1
    set islist = 0
    strstr islist "$f" "_vec.txt"
    if $islist >= 0
      if not (0.5 < const.nlong)
        echo "ERROR: $solver: $f: the list of the vectors of the plot names no vector, so it does not show that those of the code model a1 are missing"
        quit 1
      end
      if not (const.nvec < 0.5)
        echo "ERROR: $solver: $f: the plot of the analysis has $&const.nvec vectors of the code model a1, expected none"
        quit 1
      end
    else
      set want_n = 1
      set iswords = 1
      strcmp iswords "$f" "sxs_words.txt"
      if $iswords eq 0
        set want_n = 0
      end
      if not (abs(const.n - $want_n) < 0.5)
        echo "ERROR: $solver: $f: the analysis says $&const.n times that the parameters of code models are left out, expected $want_n"
        quit 1
      end
    end
  end
end

echo "INFO: a sensitivity analysis leaves the parameters of a code model of XSPICE out, says so once, and works out the others"
quit 0
