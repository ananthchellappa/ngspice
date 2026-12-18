the circuit of infotimes-plot.cir with a node that has the name of the scale

* The plot of a transient has a vector 'time', its scale, and leaves out
* a node of that name when nothing is saved. The second plot of a run
* with a list does the same (infotimes-plot.cir, check 'node').

.options noinit

v1 in 0 pulse(0 1 5n 1n 1n 20n 60n)
r1 in time 1k
c1 time 0 10p

.end
