* run log: a process that grows by 128 MB and shrinks again
*
* The commands of peak-linux.cli. The vector is 16 million numbers, and
* unlet gives its memory back. What 'rusage space' prints then as
* "Maximum ngspice program size" is the largest size the process had, not
* the size it has, and so is the peak of the run log. The circuit is there
* for the run log, which starts when a circuit is loaded.
set runlog
set num_threads=1
circbyline * run log, a divider
circbyline v1 in 0 dc 1
circbyline r1 in out 1k
circbyline r2 out 0 1k
circbyline .end
let big = vector(16000000)
unlet big
rusage space
quit 0
