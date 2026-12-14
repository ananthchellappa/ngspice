*ng_script
* Helper of the rshunt-klu*.cmd tests: one run of the circuit that the
* caller has just built, for the arm that $arm names.
*
*   without   the deck has no '.options rshunt' card; Sparse
*   sparse    the deck has the card; Sparse
*   klu       the deck has the card; KLU
*
* It selects the solver and does the analyses: the cards of the deck with
* 'run', or, where $rsk_how is 'session', the two commands 'ac' and 'op'
* one behind the other. It keeps the names of the plots that they left,
* oldest first, in rsk_new_without, rsk_new_sparse or rsk_new_klu. Then
* the circuit is removed. rshunt-klu-compare.sp compares the three lists.
set rsk_solver = sparse
strcmp rsk_is "$arm" "klu"
if $rsk_is eq 0
  set rsk_solver = klu
end
option $rsk_solver
let const.rsk_before = 1e9
let const.rsk_before = $#plots
strcmp rsk_is "$rsk_how" "session"
if $rsk_is eq 0
  ac dec 1 1k 100k
  op
else
  run
end
set rsk_new = ( )
let const.rsk_seen = 0
foreach rsk_pl $plots
  let const.rsk_seen = const.rsk_seen + 1
  if const.rsk_seen > const.rsk_before
    set rsk_new = ( $rsk_new $rsk_pl )
  end
end
set rsk_new_$arm = ( $rsk_new )
remcirc
