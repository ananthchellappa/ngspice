* An analysis that is given a net inside an instance works on that net
*
* An instance makes the nets it has inside when the circuit is set up, at
* the start of an analysis, and takes them away when the circuit is taken
* down, at the start of the next: the net between the series resistance
* and the junction of a diode (d1#internal), the unknown of the current of
* a voltage source (v1#branch). A card or a command that gives such a net
* to an analysis as its output is read before that, when the name is the
* name of nothing.
*
* instance-net-analysis.cir has the diode d1 with a series resistance and
* beside it the same branch with the resistance outside the diode, where
* the net is the node x of the netlist. Each analysis is run on
* d1#internal and on x and has to give the same: tf, sens, noise and pz
* (which only Sparse has), with KLU and with Sparse, as the first analysis
* of the circuit, behind an operating point and behind a sweep. The
* current of v1 is taken as v(v1#branch) and as i(v1), and
* instance-net-analysis-card.cir has the analysis on a card.
*
* The test fails on a ngspice in which the name of a net that does not
* exist yet is made into a node of the netlist, and the instance then
* makes a second node of that name for its net: as the first analysis of a
* circuit and on a card the output is the node that nothing is connected
* to, a transfer function of 0. Behind another analysis the command finds
* the net of the instance, which is freed and made again before the
* analysis reads it: what such a run gives is not defined.
*
* d2 has no series resistance and no such net, and no card has a node
* nosuch. An analysis that is given one of them ends with an error that
* names the analysis and the net, makes no plot, and ngspice goes on. The
* test fails on a ngspice that gives a transfer function of 0 for it, and
* on one that such a command ends when it comes behind another analysis.
*
* gnd on such a command is ground, as the reader of a deck makes it on a
* card: tf, sens, noise and pz with gnd as their reference give what they
* give with 0. The test fails on a ngspice that takes the gnd of a command
* for the name of a node that is not there.
*
* A command of these that cannot be read leaves the circuit as it was:
* the current of d1 that the operating point before it found is still
* read, and an operating point behind it is that of the circuit. The test
* fails on a ngspice that takes the circuit down before it reads the
* command, where the value is gone until the next analysis.
*
* A check reads the plot that the analysis before it made: that the plot
* is a new one is checked first. The values that a check compares are
* seeded with 0 and 1, so that a vector that is not there fails it, and a
* check passes where the difference is below the bound, so that a value
* that is not a number fails it.

set prompt = ""
set num_threads = 1
let fail_count = 0
let got = 0
let ref = 1
let got2 = 0
let ref2 = 1
let nmsg = 0

foreach solver klu sparse
  foreach pre 0 1 2

* ---- tf ----------------------------------------------------------------
    source instance-net-analysis.cir
    option $solver
    set when = "as the first analysis"
    if $pre = 1
      set when = "behind an op"
      op
    end
    if $pre = 2
      set when = "behind a sweep"
      dc v1 0.5 1 0.25
    end
    let const.got = 0
    let const.ref = 1
    set before = "$curplot"
    tf v(d1#internal) v1
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: tf v(d1#internal) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = transfer_function
    end
    set before = "$curplot"
    tf v(x) v1
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: tf v(x) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = transfer_function
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: tf v(d1#internal) v1 gives a transfer function of $&const.got, tf v(x) v1 one of $&const.ref"
      let const.fail_count = const.fail_count + 1
    end
    remcirc

* ---- sens: to the resistor of the branch and to the source -------------
    source instance-net-analysis.cir
    option $solver
    if $pre = 1
      op
    end
    if $pre = 2
      dc v1 0.5 1 0.25
    end
    let const.got = 0
    let const.ref = 1
    let const.got2 = 0
    let const.ref2 = 1
    set before = "$curplot"
    sens v(d1#internal)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: sens v(d1#internal) left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = r1
      let const.got2 = v1
    end
    set before = "$curplot"
    sens v(x)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: sens v(x) left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = r2
      let const.ref2 = v1
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: sens v(d1#internal) gives $&const.got for r1, sens v(x) gives $&const.ref for r2"
      let const.fail_count = const.fail_count + 1
    end
    if not (abs(const.got2 - const.ref2) < 1e-4 * abs(const.ref2))
      echo "ERROR: $solver, $when: sens v(d1#internal) gives $&const.got2 for v1, sens v(x) gives $&const.ref2"
      let const.fail_count = const.fail_count + 1
    end
    remcirc

* ---- noise -------------------------------------------------------------
    source instance-net-analysis.cir
    option $solver
    if $pre = 1
      op
    end
    if $pre = 2
      dc v1 0.5 1 0.25
    end
    let const.got = 0
    let const.ref = 1
    set before = "$curplot"
    noise v(d1#internal) v1 lin 1 1k 1k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: noise v(d1#internal) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = onoise_spectrum
    end
    set before = "$curplot"
    noise v(x) v1 lin 1 1k 1k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: noise v(x) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = onoise_spectrum
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: noise v(d1#internal) v1 gives an output noise of $&const.got, noise v(x) v1 one of $&const.ref"
      let const.fail_count = const.fail_count + 1
    end
    remcirc

* ---- the unknown of the current of v1 ----------------------------------
    source instance-net-analysis.cir
    option $solver
    if $pre = 1
      op
    end
    if $pre = 2
      dc v1 0.5 1 0.25
    end
    let const.got = 0
    let const.ref = 1
    set before = "$curplot"
    tf v(v1#branch) v1
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: tf v(v1#branch) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = transfer_function
    end
    set before = "$curplot"
    tf i(v1) v1
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: tf i(v1) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = transfer_function
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: tf v(v1#branch) v1 gives a transfer function of $&const.got, tf i(v1) v1 one of $&const.ref"
      let const.fail_count = const.fail_count + 1
    end
    remcirc

* ---- pz: the zero and a pole, with Sparse ------------------------------
    set nopz = 1
    strcmp nopz "$solver" "sparse"
    if $nopz eq 0
      source instance-net-analysis.cir
      option $solver
      if $pre = 1
        op
      end
      if $pre = 2
        dc v1 0.5 1 0.25
      end
      let const.got = 0
      let const.ref = 1
      let const.got2 = 0
      let const.ref2 = 1
      set before = "$curplot"
      pz in 0 d1#internal 0 vol pz
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $solver, $when: pz in 0 d1#internal 0 vol pz left no plot"
        let const.fail_count = const.fail_count + 1
      else
        let const.got = real(zero(1))
        let const.got2 = real(pole(1))
      end
      set before = "$curplot"
      pz in 0 x 0 vol pz
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $solver, $when: pz in 0 x 0 vol pz left no plot"
        let const.fail_count = const.fail_count + 1
      else
        let const.ref = real(zero(1))
        let const.ref2 = real(pole(1))
      end
      if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
        echo "ERROR: $solver, $when: pz to d1#internal has its zero at $&const.got, pz to x at $&const.ref"
        let const.fail_count = const.fail_count + 1
      end
      if not (abs(const.got2 - const.ref2) < 1e-4 * abs(const.ref2))
        echo "ERROR: $solver, $when: pz to d1#internal has a pole at $&const.got2, pz to x at $&const.ref2"
        let const.fail_count = const.fail_count + 1
      end
      remcirc
    end
  end

* ---- the analysis on a card of the deck --------------------------------
  source instance-net-analysis-card.cir
  option $solver
  let const.got = 0
  let const.ref = 1
  set before = "$curplot"
  run
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the card .tf v(d1#internal) v1 left no plot"
    let const.fail_count = const.fail_count + 1
  else
    let const.got = transfer_function
  end
  set before = "$curplot"
  tf v(x) v1
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: tf v(x) v1 behind the card left no plot"
    let const.fail_count = const.fail_count + 1
  else
    let const.ref = transfer_function
  end
  if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
    echo "ERROR: $solver: the card .tf v(d1#internal) v1 gives a transfer function of $&const.got, tf v(x) v1 one of $&const.ref"
    let const.fail_count = const.fail_count + 1
  end
  remcirc
end

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of an analysis on a net inside an instance failed"
  quit 1
end

* ---- a net that the instance does not have, a node that is not there ---
* Each analysis with KLU and with Sparse (pz with Sparse), as the first of
* a circuit and behind an op: no plot, one line that names the analysis and
* the net, and an operating point behind it that is the one of the circuit.
foreach solver klu sparse
  foreach net d2#internal nosuch
    foreach an tf sens noise pz
* pz is an analysis that only Sparse has
      set skip = 0
      set ispz = 1
      strcmp ispz "$an" "pz"
      set isklu = 1
      strcmp isklu "$solver" "klu"
      if $ispz eq 0
        if $isklu eq 0
          set skip = 1
        end
      end
      if $skip eq 0
        foreach pre 0 1
          source instance-net-analysis.cir
          option $solver
          set when = "as the first analysis"
          if $pre = 1
            set when = "behind an op"
            op
          end
          set before = "$curplot"
          set which = 1
          strcmp which "$an" "tf"
          if $which eq 0
            tf v($net) v1 >& ina_err.txt
          end
          strcmp which "$an" "sens"
          if $which eq 0
            sens v($net) >& ina_err.txt
          end
          strcmp which "$an" "noise"
          if $which eq 0
            noise v($net) v1 lin 1 1k 1k >& ina_err.txt
          end
          strcmp which "$an" "pz"
          if $which eq 0
            pz in 0 $net 0 vol pz >& ina_err.txt
          end
          set same = 0
          strcmp same "$curplot" "$before"
          if $same ne 0
            echo "ERROR: $solver, $an on $net, $when: a plot was made"
            let const.fail_count = const.fail_count + 1
          end
          let const.nmsg = 0
          set n1 = 1
          fopen f1 ina_err.txt r
          while $n1 >= 0
            set ln = "none"
            fread ln $f1 n1
            if $n1 >= 0
              strstr pos "$ln" "$an: no node named '$net'"
              if $pos >= 0
                let const.nmsg = const.nmsg + 1
              end
            end
          end
          fclose $f1
          if not (abs(const.nmsg - 1) < 0.1)
            echo "ERROR: $solver, $an on $net, $when: $&const.nmsg lines that name the analysis and the net, expected 1"
            let const.fail_count = const.fail_count + 1
          end
          let const.got = 0
          set before = "$curplot"
          op
          set same = 0
          strcmp same "$curplot" "$before"
          if $same eq 0
            echo "ERROR: $solver, $an on $net, $when: the operating point behind it left no plot"
            let const.fail_count = const.fail_count + 1
          else
            let const.got = v(x) / v(a)
          end
          if not (abs(const.got - 0.994) < 0.005)
            echo "ERROR: $solver, $an on $net, $when: the operating point behind it has v(x) / v(a) = $&const.got, expected 0.994"
            let const.fail_count = const.fail_count + 1
          end
          remcirc
        end
      end
    end
  end
end

shell rm -f ina_err.txt

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of an analysis on a net that is not there failed"
  quit 1
end

* ---- gnd on a command is ground ----------------------------------------
* One circuit for the four analyses, the tf as its first command or behind
* an op: each with gnd as the reference and then with 0.
foreach solver klu sparse
  foreach pre 0 1
    source instance-net-analysis.cir
    option $solver
    set when = "from the first command of the circuit on"
    if $pre = 1
      set when = "behind an op"
      op
    end
    let const.got = 0
    let const.ref = 1
    set before = "$curplot"
    tf v(x,gnd) v1
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: tf v(x,gnd) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = transfer_function
    end
    set before = "$curplot"
    tf v(x) v1
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: tf v(x) v1 left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = transfer_function
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: tf v(x,gnd) v1 gives a transfer function of $&const.got, tf v(x) v1 gives $&const.ref"
      let const.fail_count = const.fail_count + 1
    end
    let const.got = 0
    let const.ref = 1
    let const.got2 = 0
    let const.ref2 = 1
    set before = "$curplot"
    sens v(x,gnd)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: sens v(x,gnd) left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = r2
      let const.got2 = v1
    end
    set before = "$curplot"
    sens v(x)
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: sens v(x) left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = r2
      let const.ref2 = v1
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: sens v(x,gnd) gives for r2 $&const.got, sens v(x) gives $&const.ref"
      let const.fail_count = const.fail_count + 1
    end
    if not (abs(const.got2 - const.ref2) < 1e-4 * abs(const.ref2))
      echo "ERROR: $solver, $when: sens v(x,gnd) gives for v1 $&const.got2, sens v(x) gives $&const.ref2"
      let const.fail_count = const.fail_count + 1
    end
    let const.got = 0
    let const.ref = 1
    set before = "$curplot"
    noise v(x,gnd) v1 lin 1 1k 1k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: noise v(x,gnd) v1 lin 1 1k 1k left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.got = onoise_spectrum
    end
    set before = "$curplot"
    noise v(x) v1 lin 1 1k 1k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $when: noise v(x) v1 lin 1 1k 1k left no plot"
      let const.fail_count = const.fail_count + 1
    else
      let const.ref = onoise_spectrum
    end
    if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
      echo "ERROR: $solver, $when: noise v(x,gnd) v1 lin 1 1k 1k gives an output noise of $&const.got, noise v(x) v1 lin 1 1k 1k gives $&const.ref"
      let const.fail_count = const.fail_count + 1
    end
    set nopz = 1
    strcmp nopz "$solver" "sparse"
    if $nopz eq 0
      let const.got = 0
      let const.ref = 1
      let const.got2 = 0
      let const.ref2 = 1
      set before = "$curplot"
      pz in gnd x gnd vol pz
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $solver, $when: pz in gnd x gnd vol pz left no plot"
        let const.fail_count = const.fail_count + 1
      else
        let const.got = real(zero(1))
        let const.got2 = real(pole(1))
      end
      set before = "$curplot"
      pz in 0 x 0 vol pz
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $solver, $when: pz in 0 x 0 vol pz left no plot"
        let const.fail_count = const.fail_count + 1
      else
        let const.ref = real(zero(1))
        let const.ref2 = real(pole(1))
      end
      if not (abs(const.got - const.ref) < 1e-4 * abs(const.ref))
        echo "ERROR: $solver, $when: pz in gnd x gnd vol pz gives a zero at $&const.got, pz in 0 x 0 vol pz gives $&const.ref"
        let const.fail_count = const.fail_count + 1
      end
      if not (abs(const.got2 - const.ref2) < 1e-4 * abs(const.ref2))
        echo "ERROR: $solver, $when: pz in gnd x gnd vol pz gives a pole at $&const.got2, pz in 0 x 0 vol pz gives $&const.ref2"
        let const.fail_count = const.fail_count + 1
      end
    end
    remcirc
  end
end

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of an analysis with gnd as its reference failed"
  quit 1
end

* ---- a command that cannot be read leaves the circuit as it was --------
* The first word behind the command is neither v( ) nor i( ): nothing is
* read behind it. The current of d1 is that of the operating point, before
* the command and behind it, and the operating point behind it is the one
* of the circuit.
foreach an tf sens noise
  source instance-net-analysis.cir
  option klu
  op
  let const.got = 0
  let const.ref = 1
  let const.ref = @d1[id]
  set which = 1
  strcmp which "$an" "tf"
  if $which eq 0
    tf bogus v1 >& ina_err.txt
  end
  strcmp which "$an" "sens"
  if $which eq 0
    sens bogus >& ina_err.txt
  end
  strcmp which "$an" "noise"
  if $which eq 0
    noise bogus v1 lin 1 1k 1k >& ina_err.txt
  end
  let const.got = @d1[id]
  if not (abs(const.got - const.ref) < 1e-6 * abs(const.ref))
    echo "ERROR: behind a $an command that cannot be read, the current of d1 reads $&const.got; the operating point before it had $&const.ref"
    let const.fail_count = const.fail_count + 1
  end
  let const.got = 0
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: behind a $an command that cannot be read, the operating point left no plot"
    let const.fail_count = const.fail_count + 1
  else
    let const.got = v(x) / v(a)
  end
  if not (abs(const.got - 0.994) < 0.005)
    echo "ERROR: behind a $an command that cannot be read, the operating point has v(x) / v(a) = $&const.got, expected 0.994"
    let const.fail_count = const.fail_count + 1
  end
  remcirc
end

shell rm -f ina_err.txt

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of the circuit behind a command that cannot be read failed"
  quit 1
end

echo "INFO: an analysis works on a net inside an instance, and refuses a net that is not there"
quit 0
