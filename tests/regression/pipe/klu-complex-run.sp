*ng_script
* Helper of the klu-complex-*.cmd tests: one run of the circuit that the
* caller has just built, with the solver that $solver names.
*
* It selects the solver, does the cards of the deck with 'run' and keeps
* the names of the plots that the run left, oldest first, in
* kcc_new_sparse or kcc_new_klu. Then the circuit is removed.
* klu-complex-compare.sp compares the two lists.
option $solver
let const.kcc_before = 1e9
let const.kcc_before = $#plots
run
set kcc_new = ( )
let const.kcc_seen = 0
foreach kcc_pl $plots
  let const.kcc_seen = const.kcc_seen + 1
  if const.kcc_seen > const.kcc_before
    set kcc_new = ( $kcc_new $kcc_pl )
  end
end
set kcc_new_$solver = ( $kcc_new )
remcirc
