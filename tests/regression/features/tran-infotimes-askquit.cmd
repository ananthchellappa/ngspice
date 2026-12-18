* tran-infotimes-askquit.cmd: the commands of tran-infotimes-askquit.cli,
* which says what they are for. No line of this file has the name of the
* second plot: the reader repeats each line, and the test looks for the
* name in what is printed.
set prompt = ""
set num_threads=1
set askquit
source tran-infotimes-raw.cir
tran 1n 100n infotimes=[10n 25n 80n]
if $?infotimes_plot
  echo "INFO: the second plot is there"
else
  echo "ERROR: the transient with the list leaves no variable infotimes_plot"
end
write tran-infotimes-askquit.raw
quit
