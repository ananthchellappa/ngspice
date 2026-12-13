*ng_script
* Helper of the accuracy-*.cmd tests: two transient runs are the same run.
*
* The caller names the two plots in acc_a and acc_b and says in acc_what
* what is compared. It fails with 'quit 1' unless the two are different
* plots, have the same number of rows, and have the same number in every
* row of time and of v(out). The rows are judged one by one, 1 for a row
* that is equal, and the smallest of these has to be 1: a row that is no
* number does not pass. Nothing is allowed for rounding, the two runs have
* to take the same steps with the same tolerances.
*
* const.acc_rows and const.acc_c are made by the caller before its first
* analysis. Each is seeded here with a value that fails, so a plot or a
* vector that is not there fails the check.
set acc_same = 0
strcmp acc_same "$acc_a" "$acc_b"
if $acc_same eq 0
  echo "ERROR: $acc_what: one plot, $acc_a, is compared with itself"
  quit 1
end
let const.acc_rows = -1
let const.acc_rows = length({$acc_a}.time) - length({$acc_b}.time)
if not (abs(const.acc_rows) < 0.5)
  echo "ERROR: $acc_what: $acc_a and $acc_b have not the same number of rows"
  quit 1
end
foreach acc_n time v(out)
  let const.acc_c = 0
  let const.acc_c = vecmin(({$acc_a}.$acc_n - {$acc_b}.$acc_n) eq 0)
  if not (0.5 < const.acc_c)
    echo "ERROR: $acc_what: $acc_n of $acc_a and of $acc_b is not the same in every row"
    quit 1
  end
end
