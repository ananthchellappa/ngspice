*ng_script
* Helper of the optran-smallsignal*.cmd tests: what an analysis has behind
* an operating point that the transient method found is what it has
* behind one that was found directly.
*
* The caller has done one analysis twice and names
*
*   ots_what     the circuit and the analysis, for the messages
*   ots_pdirect  the plot behind the operating point that was found
*                directly
*   ots_ptran    the plot behind the one of the transient method
*   ots_vecs     the vectors to compare
*   ots_main     the one of them that must not be 0 in any row
*   ots_bound    how near a row must be, as a part of its value
*
* Every vector has as many rows in both plots, at least one, and in every
* row the second plot is within the bound of the first. The rows are
* judged one by one, 1 for a row that is near, and the smallest of these
* must be 1. Each number that a check reads is seeded with a value that
* fails, and each check passes on a comparison that a number which is
* none does not pass. It fails with 'quit 1', and counts the pairs of
* plots it has compared in const.ots_compared.
let const.ots_ref = 0
let const.ots_ref = vecmin(abs({$ots_pdirect}.$ots_main))
if not (0 < const.ots_ref)
  print {$ots_pdirect}.$ots_main
  echo "ERROR: $ots_what, $ots_pdirect: $ots_main is 0 or no number in a row behind the operating point that was found directly"
  quit 1
end
foreach ots_v $ots_vecs
  let const.ots_rows = 0
  let const.ots_rows = length({$ots_pdirect}.$ots_v)
  if not (0.5 < const.ots_rows)
    echo "ERROR: $ots_what, $ots_pdirect: $ots_v has no row behind the operating point that was found directly"
    quit 1
  end
  let const.ots_rows = -1
  let const.ots_rows = length({$ots_ptran}.$ots_v) - length({$ots_pdirect}.$ots_v)
  if not (abs(const.ots_rows) < 0.5)
    echo "ERROR: $ots_what, $ots_pdirect and $ots_ptran: $ots_v has not as many rows behind the transient method as directly"
    quit 1
  end
  let const.ots_c = 0
  let const.ots_c = vecmin((abs({$ots_ptran}.$ots_v - {$ots_pdirect}.$ots_v) / (abs({$ots_pdirect}.$ots_v) + 1e-30)) lt $ots_bound)
  if not (0.5 < const.ots_c)
    print {$ots_pdirect}.$ots_v {$ots_ptran}.$ots_v
    echo "ERROR: $ots_what: $ots_v behind the operating point of the transient method is not within $ots_bound of what it is behind the one that was found directly"
    quit 1
  end
end
let const.ots_compared = const.ots_compared + 1
