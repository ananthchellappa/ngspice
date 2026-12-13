*ng_script
* Helper of the accuracy-*.cmd tests: two transient runs are not the same
* run, they have not the same number of rows.
*
* It is the counterpart of accuracy-equal.sp, for the runs that a check of
* equality relies on being different: a preset that changed nothing would
* otherwise equal anything. The caller names the two plots in acc_a and
* acc_b and says in acc_what what is compared. const.acc_rows is made by
* the caller before its first analysis and is seeded here with a value that
* fails.
let const.acc_rows = 0
let const.acc_rows = length({$acc_a}.time) - length({$acc_b}.time)
if not (0.5 < abs(const.acc_rows))
  echo "ERROR: $acc_what: $acc_a and $acc_b have the same number of rows"
  quit 1
end
