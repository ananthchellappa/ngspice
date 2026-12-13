* run log: the commands of tran.cmd behind 'set runlog'
*
* pipe-runlog.cli sends this file to 'ngspice -p'. With the variable
* runlog set the log is printed in every mode: its start when the first
* circuit is loaded, the lines of every analysis, its end at exit.
set runlog
set num_threads=1
circbyline * run log, an RC stage
circbyline v1 in 0 pulse(0 1 0 1n 1n 10n 20n)
circbyline r1 in out 1k
circbyline c1 out 0 1p
circbyline .end
tran 0.1n 5n
quit 0
