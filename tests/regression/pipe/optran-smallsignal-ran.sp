*ng_script
* Helper of the optran-smallsignal*.cmd tests: an analysis has been done
* by its command. It left a plot of its own, and it used the transient
* method as often as the caller says.
*
* The caller has sent what the command writes for the user into the file
* ots_msg.txt, which it had removed before, and names
*
*   ots_what   the circuit and the arm, for the messages
*   ots_kind   the analysis: the word that the name of its plot begins with
*   ots_last   the plot that was current before the command
*   ots_want   how many times the search for the operating point is to
*              have ended in the transient method: the lines "Transient
*              op finished successfully" in the file
*   ots_sing   how many times the matrix of that operating point is to
*              have been factored with a conductance that the circuit
*              does not have: the lines "the matrix of the operating
*              point is singular" in the file. A caller that does not
*              name it expects none.
*
* It fails with 'quit 1', and counts the analyses it has seen in
* const.ots_ran. Each number that a check reads is seeded with a value
* that fails.
set ots_same = 0
strcmp ots_same "$curplot" "$ots_last"
set ots_pos = -1
strstr ots_pos "$curplot" "$ots_kind"
if $ots_same eq 0
  set ots_pos = -1
end
if $ots_pos ne 0
  echo "ERROR: $ots_what: $ots_kind left no plot of its own, the current one is $curplot"
  quit 1
end

let const.ots_n = -1
let const.ots_s = -1
set ots_n1 = 1
set ots_f1 = -1
fopen ots_f1 ots_msg.txt r
if $ots_f1 < 0
  echo "ERROR: $ots_what, $ots_kind: there is no file ots_msg.txt with what the analysis wrote"
  quit 1
end
let const.ots_n = 0
let const.ots_s = 0
while $ots_n1 >= 0
  set ots_ln = "none"
  fread ots_ln $ots_f1 ots_n1
  if $ots_n1 >= 0
    strstr ots_pos "$ots_ln" "Transient op finished successfully"
    if $ots_pos >= 0
      let const.ots_n = const.ots_n + 1
    end
    strstr ots_pos "$ots_ln" "the matrix of the operating point is singular"
    if $ots_pos >= 0
      let const.ots_s = const.ots_s + 1
    end
  end
end
fclose $ots_f1
if not (abs(const.ots_n - $ots_want) < 0.1)
  echo "ERROR: $ots_what, $ots_kind: $&const.ots_n lines 'Transient op finished successfully', expected $ots_want"
  quit 1
end
set ots_swant = 0
if $?ots_sing
  set ots_swant = $ots_sing
end
if not (abs(const.ots_s - $ots_swant) < 0.1)
  echo "ERROR: $ots_what, $ots_kind: $&const.ots_s lines 'the matrix of the operating point is singular', expected $ots_swant"
  quit 1
end
let const.ots_ran = const.ots_ran + 1
