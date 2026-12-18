the circuit of infotimes-plot-devices.cir, with cards that name what is saved

* The second plot of a run with a list does not follow what is saved
* (infotimes-plot-devices.cir). Here the circuit has a .save card with
* one node, a .probe card with the current of a resistor, which puts a
* source of 0 V in front of it, and '.options savecurrents', which saves
* the current of every device.

.options noinit savecurrents

v1 in 0 pulse(0 1.8 5n 1n 1n 20n 60n)
vdd vdd 0 1.8
i1 0 nb dc 20u
r1 in out 1k
c1 out 0 10p
l1 out nl 1u
rl nl 0 2k
d1 out nd dmod
rd nd 0 5k
q1 nc nb 0 qmod
rc vdd nc 10k
x1 in mo vdd inv
cm mo 0 5f

.subckt inv a y vdd
m1 y a 0 0 nch w=1u l=0.18u
m2 y a vdd vdd pch w=2u l=0.18u
.ends

.model nch nmos level=54 version=4.8.2
.model pch pmos level=54 version=4.8.2
.model dmod d is=1e-14
.model qmod npn bf=100

.save v(out)
.probe i(rd)

.end
