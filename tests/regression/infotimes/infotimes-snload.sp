the circuit of infotimes-snload.cir, for 'snload'

* 'snload' reads a circuit from a file and then the state of a transient
* from a snapshot. It runs the commands of the file it reads, so the
* circuit is here once more without them.

.options noinit

v1 in 0 pulse(0 1 5n 1n 1n 20n 60n)
r1 in out 1k
c1 out 0 10p

.end
