*ng_script
* Helper of klu-near-singular.cmd: an analysis has been done by its
* command, and it warned of a nearly singular matrix as often as the
* caller says.
*
* The caller has sent what the command writes for the user into the file
* kns_msg.txt, which it had removed before, and names
*
*   kns_what   the circuit, the solver and the run, for the messages
*   kns_kind   the analysis: the word that the name of its plot begins with
*   kns_last   the plot that was current before the command
*   kns_want   how many lines "nearly singular matrix:" the file is to
*              have
*   kns_nodes  the nodes of which each such line is to name one
*
* The analysis left a plot of its own: the warning is no error. The lines
* "Warning: singular matrix:", which a factorization that failed writes,
* are counted for the caller in const.kns_sing.
*
* It fails with 'quit 1', and counts the analyses it has seen in
* const.kns_ran. Each number that a check reads is seeded with a value
* that fails.
set kns_same = 0
strcmp kns_same "$curplot" "$kns_last"
set kns_pos = -1
strstr kns_pos "$curplot" "$kns_kind"
if $kns_same eq 0
  set kns_pos = -1
end
if $kns_pos ne 0
  echo "ERROR: $kns_what: $kns_kind left no plot of its own, the current one is $curplot"
  quit 1
end

let const.kns_near = -1
let const.kns_named = -2
let const.kns_sing = -1
set kns_n1 = 1
set kns_f1 = -1
fopen kns_f1 kns_msg.txt r
if $kns_f1 < 0
  echo "ERROR: $kns_what: there is no file kns_msg.txt with what the analysis wrote"
  quit 1
end
let const.kns_near = 0
let const.kns_named = 0
let const.kns_sing = 0
while $kns_n1 >= 0
  set kns_ln = "none"
  fread kns_ln $kns_f1 kns_n1
  if $kns_n1 >= 0
    set kns_pos = -1
    strstr kns_pos "$kns_ln" "nearly singular matrix:"
    if $kns_pos >= 0
      let const.kns_near = const.kns_near + 1
      foreach kns_nd $kns_nodes
        set kns_pos = -1
        strstr kns_pos "$kns_ln" "check node $kns_nd ("
        if $kns_pos >= 0
          let const.kns_named = const.kns_named + 1
        end
      end
    end
    set kns_pos = -1
    strstr kns_pos "$kns_ln" "Warning: singular matrix:"
    if $kns_pos eq 0
      let const.kns_sing = const.kns_sing + 1
    end
  end
end
fclose $kns_f1
if not (abs(const.kns_near - $kns_want) < 0.1)
  shell cat kns_msg.txt
  echo "ERROR: $kns_what: $&const.kns_near lines 'nearly singular matrix:', expected $kns_want"
  quit 1
end
if not (abs(const.kns_named - const.kns_near) < 0.1)
  shell cat kns_msg.txt
  echo "ERROR: $kns_what: $&const.kns_named of the $&const.kns_near lines 'nearly singular matrix:' name a node that is expected there"
  quit 1
end
let const.kns_ran = const.kns_ran + 1
