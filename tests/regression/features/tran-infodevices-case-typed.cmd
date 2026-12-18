* tran-infodevices-case-typed.cmd: the commands of
* tran-infodevices-case-typed.cli, which says what they are for. The
* circuit is that of tran-infotimes-raw.cir: v1, r1 and c1.
set prompt = ""
set num_threads=1
set runlog
source tran-infotimes-raw.cir
let rows = -1
tran 1n 100n infotimes=[10n 25n] infodevices=[R1 ZZ9]
if $?infotimes_plot
  setplot $infotimes_plot
  let const.rows = length(@r1[i])
end
if const.rows eq 2
  echo "INFO: the plot has the current of r1 in two rows"
else
  echo "ERROR: the plot has $&const.rows rows of the current of r1, expected 2"
end
quit 0
