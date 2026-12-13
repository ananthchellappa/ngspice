* The circuit of the accuracy-*.cmd tests.
*
* A source that stands at 5 V and falls to 0 V and rises again every 50 s,
* a diode between two RC sections. The times are seconds, so that the
* largest time steps of the presets, (tstop-tstart)/50 and
* (tstop-tstart)/100, are whole numbers for a transient of 200 s, and a
* tmax on the .tran card gives the same number without any rounding. The
* diode conducts at the operating point, so the dc, ac, transfer function
* and noise analyses depend on RELTOL too.
v1 in 0 dc 5 ac 1 pulse(5 0 1 1 1 20 50)
r1 in out 1k
c1 out 0 1m
d1 out mid dm
r2 mid 0 470
c2 mid 0 2m
.model dm d(is=1n rs=10 cjo=100u)
