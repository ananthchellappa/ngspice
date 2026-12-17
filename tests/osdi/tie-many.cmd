* The setup of a circuit in which many instances of a Verilog-A module are
* a tie between the same two nodes
*
* ap_term of sensapart.va with r = 0 is a tie between its two terminals.
* The instance that is set up first gets a branch of 0 V between the two
* nodes, and every other one finds them joined and gets none
* (collapse-terminal.cmd). The setup then says of the branches on the way
* between the two nodes that another instance leans on them, for the
* sensitivity analysis (sens-terminal.cmd, part G). That is worked out
* once in a setup, for all such instances together, in a time that grows
* with their number as the rest of the setup does.
*
* tie-many-same.cir has 40000 of them from one node to the reference
* node, and tie-many-own.cir the same 40000 with a node of its own for
* each, where none finds its two nodes joined and each has a branch. The
* operating point of the first is to take no longer than ten times that
* of the second and two seconds: it has 3 unknowns where the other has
* 80002, and takes half of its time. The time is the one that
* 'rusage totalcputime' reports for the process, read before and behind
* each analysis as teardown-memory.cmd reads the resident size: the
* report is written to a file and read back. With the two in one run, a
* machine that is slow or busy is so for both, and the bound is wide: on
* the machine that this was written on it is 4.5 s, where the first deck
* takes 0.1 s.
*
* It fails on a ngspice that looks for the way between the two nodes
* once for each instance that finds them joined, over all the instances
* and all the branches of the circuit: 45 s to 75 s for the first deck
* where the second takes 0.2 s to 0.3 s, on the machine that this was
* written on.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi sensapart_compact.osdi

* defined before the first analysis, so that they are not vectors of one
* plot; each is set to a value that fails first
let t0 = -1
let t1 = -1
let town = -1
let tsame = 1e30
let vown = 1e30
let vsame = 1e30
let bound = 0

foreach deck own same
  source tie-many-{$deck}.cir
  option klu

  let const.t0 = -1
  set line = ""
  set found = -1
  set num = "none"
  rusage totalcputime > tie-many.tmp
  fopen fh tie-many.tmp r
  fread line $fh len
  fclose $fh
  strstr found "$line" "Total elapsed time (seconds) = "
  if $found eq 0
    strslice num "$line" 31 12
  else
    strstr found "$line" "Total CPU time (seconds) = "
    if $found eq 0
      strslice num "$line" 27 12
    end
  end
  let const.t0 = $num
  if not (const.t0 >= 0)
    echo "ERROR: $deck: 'rusage totalcputime' did not report the time ahead of the analysis, its line is [$line]"
    quit 1
  end

  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $deck: the operating point analysis left no plot"
    quit 1
  end

  let const.t1 = -1
  set line = ""
  set found = -1
  set num = "none"
  rusage totalcputime > tie-many.tmp
  fopen fh tie-many.tmp r
  fread line $fh len
  fclose $fh
  strstr found "$line" "Total elapsed time (seconds) = "
  if $found eq 0
    strslice num "$line" 31 12
  else
    strstr found "$line" "Total CPU time (seconds) = "
    if $found eq 0
      strslice num "$line" 27 12
    end
  end
  let const.t1 = $num
  if not (const.t1 >= const.t0)
    echo "ERROR: $deck: 'rusage totalcputime' did not report the time behind the analysis, its line is [$line]"
    quit 1
  end

  set same = 1
  strcmp same "$deck" "own"
  if $same eq 0
    let const.vown = 1e30
    let const.vown = v(t)
    let const.town = const.t1 - const.t0
  else
    let const.vsame = 1e30
    let const.vsame = v(t)
    let const.tsame = const.t1 - const.t0
  end
  remcirc
end

if not (abs(vown - 1) < 1e-9)
  echo "ERROR: expected 1 V at t with 40000 ties from nodes of their own to the reference node, 1 mA into 1 kOhm, not $&vown"
  quit 1
end
if not (abs(vsame) < 1e-9)
  echo "ERROR: expected 0 V at t with 40000 ties from t to the reference node, not $&vsame"
  quit 1
end
if not (town >= 0)
  echo "ERROR: the time of the operating point of 40000 ties between nodes of their own was not read ($&town)"
  quit 1
end
let bound = 10 * town + 2
if not (tsame < bound)
  echo "ERROR: the operating point of 40000 ties between the same two nodes took $&tsame s, where that of 40000 ties between nodes of their own took $&town s: expected no more than ten times that and two seconds, $&bound s"
  quit 1
end

echo "INFO: the operating point of 40000 instances of a Verilog-A module that are a tie between the same two nodes took $&tsame s, and that of 40000 with a node of its own each $&town s: what the setup works out of the branches that other instances lean on, it works out once for all of them"
quit 0
