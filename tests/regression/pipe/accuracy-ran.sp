*ng_script
* Helper of the accuracy-*.cmd tests: the analysis that was just started
* left a plot of its own.
*
* An analysis that fails leaves the plot that was current, and what is
* compared afterwards would be an older run. The caller keeps the name of
* the plot that was current before its first analysis in acc_before and
* sources this file after every analysis. It fails with 'quit 1' if the
* current plot is still that one, and then moves acc_before on to the new
* plot, for the analysis that follows.
set acc_same = 0
strcmp acc_same "$curplot" "$acc_before"
if $acc_same eq 0
  echo "ERROR: the analysis that followed the plot $acc_before left no plot"
  quit 1
end
set acc_before = "$curplot"
