* run log: commands for a run that reads them from the standard input
*
* pipe-default.cli and server-default.cli send this file to 'ngspice -p'
* and to 'ngspice --pipe-server'. Neither prints a run log unless the
* variable runlog is set.
set num_threads=1
circbyline * run log, an RC stage
circbyline v1 in 0 pulse(0 1 0 1n 1n 10n 20n)
circbyline r1 in out 1k
circbyline c1 out 0 1p
circbyline .end
tran 0.1n 5n
quit 0
