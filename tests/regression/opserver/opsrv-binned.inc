* opserver: a subcircuit with four model bins, included by savedeck-loaddeck.cir
.subckt dut d g s b
.param l=1 w=1
mn d g s b card l={l} w={w}
.model card.4 nmos level=54 version=4.5 lmin=1e-6 lmax=2.02e-5 wmin=3e-6 wmax=1.01e-3
.model card.3 nmos level=54 version=4.5 lmin=1e-6 lmax=2.02e-5 wmin=4.2e-7 wmax=3e-6
.model card.2 nmos level=54 version=4.5 lmin=1.5e-7 lmax=1e-6 wmin=3e-6 wmax=1.01e-3
.model card.1 nmos level=54 version=4.5 lmin=1.5e-7 lmax=1e-6 wmin=4.2e-7 wmax=3e-6
.ends dut
* a subcircuit that nothing uses: it is not in the stored deck
.subckt unused a b
r1 a b 1k
.ends unused
