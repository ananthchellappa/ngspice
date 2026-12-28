* klu-stale-pivots.sp: a divider of 61 MOSFETs, the circuit of klu-stale-pivots.cmd
*
* klu-stale-pivots.cmd says what is tested: with KLU this circuit has
* the operating point and the transient that it has with Sparse.
*
* The circuit came with a report of the defect which that test holds:
* KLU ended the transient with "Timestep too small", Sparse ran it. It
* is here as it came, but for the card that selected the solver and for
* the .control section with the analysis: the command file gives both.
*
* A clock buffer (x10), two flip-flops in a ring (x2, x3) and an
* inverter that closes the ring (x4), with two generic BSIM4 models, so
* that no model library is needed. Sources of 0 V read currents: 108 in
* series with pins of the transistors (vend...), nearly all of them at a
* supply, and five at the pins of the block (vpin...). The supply va4
* has 5 V. The sources vd0, vd1 and vd2 take three pins from 2.5 V to
* 0 V, 1.96 V and 5 V within 50 ns, each behind 20 kOhm.
.subckt nfet_05v0 d g s b L=0.6u W=1u nf=1
m1 d g s b n5 l={L} w={W} ad={W*0.5u} as={W*0.5u} pd={2*W+1u} ps={2*W+1u}
.ends
.subckt pfet_05v0 d g s b L=0.5u W=1u nf=1
m1 d g s b p5 l={L} w={W} ad={W*0.5u} as={W*0.5u} pd={2*W+1u} ps={2*W+1u}
.ends
.model n5 nmos level=54 version=4.8.2 toxe=1.5e-8 vth0=0.7 u0=0.045
.model p5 pmos level=54 version=4.8.2 toxe=1.5e-8 vth0=-0.9 u0=0.012
.subckt div out_p clk_p n6f_p VSS_p VDD_p
vpin0 out_p out 0
vpin1 clk_p clk 0
vpin2 n6f_p n6f 0
vpin3 VSS_p VSS 0
vpin4 VDD_p VDD 0
vend5 VSS vend5n 0
vend6 VSS vend6n 0
XMx10_X_i_2_1 vend5n clk x10_Z_neg vend6n nfet_05v0 L=0.6u W=0.605u nf=1
vend7 VSS vend7n 0
vend8 VSS vend8n 0
XMx10_X_i_0_0 net1 x10_Z_neg vend7n vend8n nfet_05v0 L=0.6u W=0.455u nf=1
vend9 VSS vend9n 0
vend10 VSS vend10n 0
XMx10_X_i_0_1 vend9n x10_Z_neg net1 vend10n nfet_05v0 L=0.6u W=0.455u nf=1
vend11 VSS vend11n 0
vend12 VSS vend12n 0
XMx10_X_i_0_2 net1 x10_Z_neg vend11n vend12n nfet_05v0 L=0.6u W=0.455u nf=1
vend13 VSS vend13n 0
vend14 VSS vend14n 0
XMx10_X_i_0_3 vend13n x10_Z_neg net1 vend14n nfet_05v0 L=0.6u W=0.455u nf=1
vend15 VDD vend15n 0
vend16 VDD vend16n 0
XMx10_X_i_3_0 x10_Z_neg clk vend15n vend16n pfet_05v0 L=0.5u W=0.82u nf=1
vend17 VDD vend17n 0
vend18 VDD vend18n 0
XMx10_X_i_3_1 vend17n clk x10_Z_neg vend18n pfet_05v0 L=0.5u W=0.82u nf=1
vend19 VDD vend19n 0
vend20 VDD vend20n 0
XMx10_X_i_1_0 net1 x10_Z_neg vend19n vend20n pfet_05v0 L=0.5u W=1.22u nf=1
vend21 VDD vend21n 0
vend22 VDD vend22n 0
XMx10_X_i_1_1 vend21n x10_Z_neg net1 vend22n pfet_05v0 L=0.5u W=1.22u nf=1
vend23 VDD vend23n 0
vend24 VDD vend24n 0
XMx10_X_i_1_2 net1 x10_Z_neg vend23n vend24n pfet_05v0 L=0.5u W=1.22u nf=1
vend25 VDD vend25n 0
vend26 VDD vend26n 0
XMx10_X_i_1_3 vend25n x10_Z_neg net1 vend26n pfet_05v0 L=0.5u W=1.22u nf=1
vend129 VSS vend129n 0
vend130 VSS vend130n 0
XMx2_X_tn3 vend129n net1 x2_ncki vend130n nfet_05v0 L=0.6u W=0.405u nf=1
vend131 VSS vend131n 0
vend132 VSS vend132n 0
XMx2_X_tn4 x2_cki x2_ncki vend131n vend132n nfet_05v0 L=0.6u W=0.405u nf=1
vend133 VSS vend133n 0
vend134 VSS vend134n 0
XMx2_X_tn5 x2_net5 x2_ncki vend133n vend134n nfet_05v0 L=0.6u W=0.36u nf=1
vend135 VSS vend135n 0
XMx2_X_tn8 x2_net4 net4 x2_net5 vend135n nfet_05v0 L=0.6u W=0.36u nf=1
vend136 VSS vend136n 0
XMx2_X_tn6 x2_net6 x2_cki x2_net4 vend136n nfet_05v0 L=0.6u W=0.36u nf=1
vend137 VSS vend137n 0
vend138 VSS vend138n 0
XMx2_X_tn7 vend137n x2_net0 x2_net6 vend138n nfet_05v0 L=0.6u W=0.36u nf=1
vend139 VSS vend139n 0
vend140 VSS vend140n 0
XMx2_X_tn0 x2_net0 x2_net4 vend139n vend140n nfet_05v0 L=0.6u W=0.36u nf=1
vend141 VSS vend141n 0
XMx2_X_tn9 x2_net2 x2_cki x2_net0 vend141n nfet_05v0 L=0.6u W=0.36u nf=1
vend142 VSS vend142n 0
XMx2_X_tn11 x2_net1 x2_ncki x2_net2 vend142n nfet_05v0 L=0.6u W=0.36u nf=1
vend143 VSS vend143n 0
vend144 VSS vend144n 0
XMx2_X_tn12 vend143n x2_net3 x2_net1 vend144n nfet_05v0 L=0.6u W=0.36u nf=1
vend145 VSS vend145n 0
vend146 VSS vend146n 0
XMx2_X_tn10 x2_net3 x2_net2 vend145n vend146n nfet_05v0 L=0.6u W=0.4u nf=1
vend147 VSS vend147n 0
vend148 VSS vend148n 0
XMx2_X_tn1 net3 x2_net3 vend147n vend148n nfet_05v0 L=0.6u W=0.82u nf=1
vend149 VDD vend149n 0
vend150 VDD vend150n 0
XMx2_X_tp3 vend149n net1 x2_ncki vend150n pfet_05v0 L=0.5u W=0.865u nf=1
vend151 VDD vend151n 0
vend152 VDD vend152n 0
XMx2_X_tp4 x2_cki x2_ncki vend151n vend152n pfet_05v0 L=0.5u W=0.865u nf=1
vend153 VDD vend153n 0
vend154 VDD vend154n 0
XMx2_X_tp12 x2_net7 x2_cki vend153n vend154n pfet_05v0 L=0.5u W=0.36u nf=1
vend155 VDD vend155n 0
XMx2_X_tp11 x2_net4 net4 x2_net7 vend155n pfet_05v0 L=0.5u W=0.36u nf=1
vend156 VDD vend156n 0
XMx2_X_tp6 x2_net8 x2_ncki x2_net4 vend156n pfet_05v0 L=0.5u W=0.36u nf=1
vend157 VDD vend157n 0
vend158 VDD vend158n 0
XMx2_X_tp5 vend157n x2_net0 x2_net8 vend158n pfet_05v0 L=0.5u W=0.36u nf=1
vend159 VDD vend159n 0
vend160 VDD vend160n 0
XMx2_X_tp0 x2_net0 x2_net4 vend159n vend160n pfet_05v0 L=0.5u W=0.36u nf=1
vend161 VDD vend161n 0
XMx2_X_tp7 x2_net2 x2_ncki x2_net0 vend161n pfet_05v0 L=0.5u W=0.36u nf=1
vend162 VDD vend162n 0
XMx2_X_tp9 x2_net1x x2_cki x2_net2 vend162n pfet_05v0 L=0.5u W=0.36u nf=1
vend163 VDD vend163n 0
vend164 VDD vend164n 0
XMx2_X_tp10 vend163n x2_net3 x2_net1x vend164n pfet_05v0 L=0.5u W=0.36u nf=1
vend165 VDD vend165n 0
vend166 VDD vend166n 0
XMx2_X_tp8 x2_net3 x2_net2 vend165n vend166n pfet_05v0 L=0.5u W=0.8u nf=1
vend167 VDD vend167n 0
vend168 VDD vend168n 0
XMx2_X_tp1 net3 x2_net3 vend167n vend168n pfet_05v0 L=0.5u W=1.22u nf=1
vend169 VSS vend169n 0
vend170 VSS vend170n 0
XMx3_X_tn3 vend169n net1 x3_ncki vend170n nfet_05v0 L=0.6u W=0.405u nf=1
vend171 VSS vend171n 0
vend172 VSS vend172n 0
XMx3_X_tn4 x3_cki x3_ncki vend171n vend172n nfet_05v0 L=0.6u W=0.405u nf=1
vend173 VSS vend173n 0
vend174 VSS vend174n 0
XMx3_X_tn5 x3_net5 x3_ncki vend173n vend174n nfet_05v0 L=0.6u W=0.36u nf=1
vend175 VSS vend175n 0
XMx3_X_tn8 x3_net4 net3 x3_net5 vend175n nfet_05v0 L=0.6u W=0.36u nf=1
vend176 VSS vend176n 0
XMx3_X_tn6 x3_net6 x3_cki x3_net4 vend176n nfet_05v0 L=0.6u W=0.36u nf=1
vend177 VSS vend177n 0
vend178 VSS vend178n 0
XMx3_X_tn7 vend177n x3_net0 x3_net6 vend178n nfet_05v0 L=0.6u W=0.36u nf=1
vend179 VSS vend179n 0
vend180 VSS vend180n 0
XMx3_X_tn0 x3_net0 x3_net4 vend179n vend180n nfet_05v0 L=0.6u W=0.36u nf=1
vend181 VSS vend181n 0
XMx3_X_tn9 x3_net2 x3_cki x3_net0 vend181n nfet_05v0 L=0.6u W=0.36u nf=1
vend182 VSS vend182n 0
XMx3_X_tn11 x3_net1 x3_ncki x3_net2 vend182n nfet_05v0 L=0.6u W=0.36u nf=1
vend183 VSS vend183n 0
vend184 VSS vend184n 0
XMx3_X_tn12 vend183n x3_net3 x3_net1 vend184n nfet_05v0 L=0.6u W=0.36u nf=1
vend185 VSS vend185n 0
vend186 VSS vend186n 0
XMx3_X_tn10 x3_net3 x3_net2 vend185n vend186n nfet_05v0 L=0.6u W=0.4u nf=1
vend187 out vend187n 0
vend188 VSS vend188n 0
vend189 VSS vend189n 0
XMx3_X_tn1 vend187n x3_net3 vend188n vend189n nfet_05v0 L=0.6u W=0.82u nf=1
vend190 VDD vend190n 0
vend191 VDD vend191n 0
XMx3_X_tp3 vend190n net1 x3_ncki vend191n pfet_05v0 L=0.5u W=0.865u nf=1
vend192 VDD vend192n 0
vend193 VDD vend193n 0
XMx3_X_tp4 x3_cki x3_ncki vend192n vend193n pfet_05v0 L=0.5u W=0.865u nf=1
vend194 VDD vend194n 0
vend195 VDD vend195n 0
XMx3_X_tp12 x3_net7 x3_cki vend194n vend195n pfet_05v0 L=0.5u W=0.36u nf=1
vend196 VDD vend196n 0
XMx3_X_tp11 x3_net4 net3 x3_net7 vend196n pfet_05v0 L=0.5u W=0.36u nf=1
vend197 VDD vend197n 0
XMx3_X_tp6 x3_net8 x3_ncki x3_net4 vend197n pfet_05v0 L=0.5u W=0.36u nf=1
vend198 VDD vend198n 0
vend199 VDD vend199n 0
XMx3_X_tp5 vend198n x3_net0 x3_net8 vend199n pfet_05v0 L=0.5u W=0.36u nf=1
vend200 VDD vend200n 0
vend201 VDD vend201n 0
XMx3_X_tp0 x3_net0 x3_net4 vend200n vend201n pfet_05v0 L=0.5u W=0.36u nf=1
vend202 VDD vend202n 0
XMx3_X_tp7 x3_net2 x3_ncki x3_net0 vend202n pfet_05v0 L=0.5u W=0.36u nf=1
vend203 VDD vend203n 0
XMx3_X_tp9 x3_net1x x3_cki x3_net2 vend203n pfet_05v0 L=0.5u W=0.36u nf=1
vend204 VDD vend204n 0
vend205 VDD vend205n 0
XMx3_X_tp10 vend204n x3_net3 x3_net1x vend205n pfet_05v0 L=0.5u W=0.36u nf=1
vend206 VDD vend206n 0
vend207 VDD vend207n 0
XMx3_X_tp8 x3_net3 x3_net2 vend206n vend207n pfet_05v0 L=0.5u W=0.8u nf=1
vend208 out vend208n 0
vend209 VDD vend209n 0
vend210 VDD vend210n 0
XMx3_X_tp1 vend208n x3_net3 vend209n vend210n pfet_05v0 L=0.5u W=1.22u nf=1
vend211 VSS vend211n 0
vend212 VSS vend212n 0
XMx4_X_i_0 net4 out vend211n vend212n nfet_05v0 L=0.6u W=0.48u nf=1
vend213 VDD vend213n 0
vend214 VDD vend214n 0
XMx4_X_i_1 net4 out vend213n vend214n pfet_05v0 L=0.5u W=1.22u nf=1
.ends

xa a0 a1 a2 a3 a4 div
vd0 d0 0 pwl(0 2.5 1e-12 2.5 5e-08 0)
ra0 d0 a0 20000
vd1 d1 0 pwl(0 2.5 1e-12 2.5 5e-08 1.96)
ra1 d1 a1 20000
vd2 d2 0 pwl(0 2.5 1e-12 2.5 5e-08 5)
ra2 d2 a2 20000
va3 a3 0 0
va4 a4 0 5.0
.end
