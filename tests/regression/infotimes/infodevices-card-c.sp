the circuit of infodevices-card.cir with one .tran card

* Sourced by infodevices-card.cir, which runs it into a file. The .tran
* card has the list 10, 25 and 80 ns and names two devices, infodevices=[r1 m.x1.m1].
* The three files infodevices-card-a.sp, -b.sp and -c.sp differ in that
* card and in this comment only: the first line, which is the title of
* every plot, is the same.

.options noinit

v1 in 0 pulse(0 1.8 5n 1n 1n 20n 60n)
vdd vdd 0 1.8
r1 in out 1k
c1 out 0 10p
x1 in mo vdd inv
cm mo 0 5f

.subckt inv a y vdd
m1 y a 0 0 nch w=1u l=0.18u
m2 y a vdd vdd pch w=2u l=0.18u
.ends

.model nch nmos level=54 version=4.8.2
.model pch pmos level=54 version=4.8.2

.tran 1n 100n infotimes=[10n 25n 80n] infodevices=[r1 m.x1.m1]

.end
