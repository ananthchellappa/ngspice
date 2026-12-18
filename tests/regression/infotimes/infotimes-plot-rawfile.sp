the circuit of infotimes-plot-rawfile.cir, with a list of which the run reaches no value

* The run of a transient with 'uic' does not solve the instant 0, and a
* value of the list that the point of 0 reaches is no row
* (infotimes-plot.cir, uic). 0.5 fs is such a value, so this run has a
* list and no second plot.

.options noinit

v1 in 0 pulse(0 1 5n 1n 1n 20n 60n)
r1 in out 1k
c1 out 0 10p

.ac dec 1 1k 10k
.op
.tran 1n 100n uic infotimes=[0.5f]
.tf v(out) v1

.end
