* A singular matrix is reported, and the message names the node
*
* Three circuits whose matrix is singular at the node x, each solved with
* KLU and with Sparse:
*
* emptyrow-zero.cir         x hangs on two capacitors: its row is zero in
*                           numbers at DC. This is the control: both
*                           solvers report it on any ngspice.
* emptyrow-zero-behind.cir  the same behind a node s that no device has a
*                           matrix element for. It fails on a ngspice
*                           whose KLU matrix leaves the equation of s out
*                           and reports the row it found by its number in
*                           that matrix: the message names s.
* emptyrow-nocolumn.cir     x is the output of a controlled current source
*                           alone: a row and no column. It fails on a
*                           ngspice whose KLU matrix leaves the column out
*                           and moves the row onto the one before it: that
*                           matrix is regular, and the analysis ends with
*                           values that solve another circuit and with no
*                           message.
*
* For each run the messages of the operating point analysis go into a
* file, ers_msg.txt, and are read back: at least one line says "singular
* matrix" and names x, and no line that says "singular matrix" names
* another node. An analysis that has values behind such a message has
* found them with another method (Sparse ends emptyrow-zero.cir in the
* transient that looks for an operating point), and then the source holds
* v(a) at 1 V. emptyrow-nocolumn.cir has no operating point: the analysis
* has no values.
*
* This directory is where the suite sees an exit status, which is what
* tells an analysis that ends with an error from a simulator that ends.
* Every check is fail-fast with 'quit 1'. The counts are seeded with
* values that fail, and v(a) is read only from a plot that the analysis
* made.

set prompt = ""
set num_threads = 1
let nsing = -1
let nx = -1
let ran = -1
let va = -1

foreach deck emptyrow-zero.cir emptyrow-zero-behind.cir emptyrow-nocolumn.cir
  foreach solver klu sparse
    source $deck
    option $solver
    set before = "$curplot"
    op >& ers_msg.txt

* --- the lines that say "singular matrix", and those of them that name x
    let const.nsing = 0
    let const.nx = 0
    set n1 = 1
    fopen f1 ers_msg.txt r
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" "singular matrix"
        strstr named "$ln" "check node x"
        if $pos >= 0
          let const.nsing = const.nsing + 1
          if $named >= 0
            let const.nx = const.nx + 1
          end
        end
      end
    end
    fclose $f1
    if const.nx < 1 or const.nsing > const.nx
      echo "ERROR: $deck, $solver: $&const.nsing lines say 'singular matrix' and $&const.nx of them name the node x, expected one or more and all of them"
      quit 1
    end

* --- the values of the analysis, if it has any. An analysis that made no
* --- plot has none. One that failed leaves a plot without values: the
* --- 'let' that reads the length is refused there ("RHS ... invalid" in
* --- the output) and the count stays 0
    let const.ran = 0
    set same = 0
    strcmp same "$curplot" "$before"
    if $same ne 0
      let const.ran = length(v(a))
    end
    let const.va = -1
    if const.ran > 0
      let const.va = v(a)
      if not (abs(const.va - 1) < 1e-6)
        echo "ERROR: $deck, $solver: the analysis reported a singular matrix and has v(a) = $&const.va, expected 1 or no value"
        quit 1
      end
    end
    set nocolumn = 1
    strcmp nocolumn "$deck" "emptyrow-nocolumn.cir"
    if $nocolumn eq 0 and const.ran > 0
      echo "ERROR: $deck, $solver: the operating point analysis has $&const.ran values; the circuit has no operating point"
      quit 1
    end
    remcirc
  end
end

echo "INFO: a singular matrix is reported with the name of its node, with KLU and with Sparse"
quit 0
