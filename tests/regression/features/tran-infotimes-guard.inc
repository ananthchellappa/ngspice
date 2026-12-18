* tran-infotimes-guard.inc: a chain of 500 inverters, 1000 MOS devices of level 54
*
* Included by tran-infotimes-guard.cir and tran-infotimes-guard-raw.cir.
* The second plot of a transient with a list of times has 55511 vectors
* for it: the time, 504 nodes and branches, 55 values of each of the
* 1000 devices, and 2 of each source and of the capacitor
* (doc/claude/specs/tran-infotimes.md, section 5.9).
vdd vdd 0 1.8
vin in 0 pulse(0 1.8 0 50p 50p 1n 2n)
x1 in out vdd c500
cl out 0 5f
.subckt inv a y vdd
m1 y a 0 0 nch w=1u l=0.18u
m2 y a vdd vdd pch w=2u l=0.18u
.ends
.subckt c10 a y vdd
x1 a n1 vdd inv
x2 n1 n2 vdd inv
x3 n2 n3 vdd inv
x4 n3 n4 vdd inv
x5 n4 n5 vdd inv
x6 n5 n6 vdd inv
x7 n6 n7 vdd inv
x8 n7 n8 vdd inv
x9 n8 n9 vdd inv
x10 n9 y vdd inv
.ends
.subckt c100 a y vdd
x1 a n1 vdd c10
x2 n1 n2 vdd c10
x3 n2 n3 vdd c10
x4 n3 n4 vdd c10
x5 n4 n5 vdd c10
x6 n5 n6 vdd c10
x7 n6 n7 vdd c10
x8 n7 n8 vdd c10
x9 n8 n9 vdd c10
x10 n9 y vdd c10
.ends
.subckt c500 a y vdd
x1 a n1 vdd c100
x2 n1 n2 vdd c100
x3 n2 n3 vdd c100
x4 n3 n4 vdd c100
x5 n4 y vdd c100
.ends
.model nch nmos level=54 version=4.8.2
.model pch pmos level=54 version=4.8.2
