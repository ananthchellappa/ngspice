* snsave on a circuit that has had no analysis is a warning, and ngspice
* goes on
*
* snsave writes the state of a transient analysis into a file. It asks
* what kind the analysis of the circuit is, through the list of analyses
* of the circuit, and that list is empty as long as none has been asked
* for: 'snsave file' right behind 'source' followed a null pointer and
* ended ngspice with a segmentation fault.
*
* The circuit is sent line by line. snsave is given right behind it, and
* once more behind an operating point, which is an analysis but no
* transient: both times it has to print the one warning that only a
* transient is saved, and write nothing. What it prints goes to a file
* whose lines are counted. The operating point between the two shows that
* ngspice has lived through the first.

set prompt = ""
set num_threads = 1
let fail_count = 0

circbyline * tests/regression/pipe: snsave before any analysis
circbyline v1 a 0 1
circbyline r1 a b 1k
circbyline r2 b 0 1k
circbyline .end

* --- before any analysis ---------------------------------------------------------
snsave snna_state.snap >& snna_msg.txt
let nmsg = 0
set n1 = 1
fopen f1 snna_msg.txt r
while $n1 >= 0
  set ln = "none"
  fread ln $f1 n1
  if $n1 >= 0
    strstr pos "$ln" "tran analysis"
    if $pos >= 0
      let nmsg = nmsg + 1
    end
  end
end
fclose $f1
if abs(nmsg - 1) > 0.1
  echo "ERROR: snsave before any analysis printed $&nmsg lines about a transient analysis, expected 1"
  let const.fail_count = const.fail_count + 1
end

* --- the circuit is still there ----------------------------------------------------
op
let x = -1
let x = op1.v(b)
if abs(x - 0.5) > 1e-9
  echo "ERROR: the operating point behind snsave gives v(b) = $&x, expected 0.5"
  let const.fail_count = const.fail_count + 1
end

* --- behind an analysis that is no transient ---------------------------------------
snsave snna_state.snap >& snna_msg.txt
let nmsg = 0
set n1 = 1
fopen f1 snna_msg.txt r
while $n1 >= 0
  set ln = "none"
  fread ln $f1 n1
  if $n1 >= 0
    strstr pos "$ln" "tran analysis"
    if $pos >= 0
      let nmsg = nmsg + 1
    end
  end
end
fclose $f1
if abs(nmsg - 1) > 0.1
  echo "ERROR: snsave behind an operating point printed $&nmsg lines about a transient analysis, expected 1"
  let const.fail_count = const.fail_count + 1
end

shell rm -f snna_msg.txt snna_state.snap

if const.fail_count > 0
  echo "ERROR: $&const.fail_count checks of snsave on a circuit without a transient analysis"
  quit 1
else
  echo "INFO: snsave on a circuit without a transient analysis is a warning, before any analysis too, and ngspice goes on"
  quit 0
end
