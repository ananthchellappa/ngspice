the circuit of infodevices-brackets.cir with a .tran card

* Sourced by infodevices-brackets.cir. The .tran card has the list
* 10 ns and names two devices whose names have square brackets,
* infodevices=[r1[0] r.x1[0].r9]: the reader of the deck comes first
* here, and leaves what stands behind the word as it is.

.options noinit

v1 in 0 pulse(0 1.8 5n 1n 1n 20n 60n)
r1 in out 1k
r1[1] in o1 1k
r1[0] in o0 2k
c1 out 0 10p
c[1] o1 0 10p
c[0] o0 0 10p
x1[0] o0 inv

.subckt inv a
r9 a 0 10k
.ends

.tran 1n 100n infotimes=[10n] infodevices=[r1[0] r.x1[0].r9]

.end
