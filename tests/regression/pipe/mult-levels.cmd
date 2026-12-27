* The m of a subcircuit call reaches every level below the call
*
* A call 'x9 n 0 cell m=2' asks for two copies of cell in parallel. The
* reader gives cell a parameter m and every line of its body 'm={m}', a
* call of another subcircuit among them, and the subcircuit which that
* call names needs the parameter in its turn, and so on down to the
* devices. It was given one only where its call stood below the call
* with m=2 in the deck: with the .subckt lines above the circuit, as a
* netlister writes them, the subcircuit one level down was built once,
* and nothing said so (doc/codex/issues/0142).
*
* Every deck has a source v1 of 1 V over resistors of 1 kOhm, unless its
* row says otherwise, so the mA that v1 delivers count the resistors
* that were built. The first deck is
*
*   .subckt unit a b r=1k         .subckt cell a b       v1 n 0 1
*   r1 a b {r}                    x1 a b unit            x9 n 0 cell m=2
*   .ends                         .ends
*
* and each row changes it in the one way it names. mult-levels-row.sp
* reads the deck of a row anew three times and finds its operating
* point: with no compatibility mode, with 'set ngbehavior=hsa', and with
* that and KLU, which the circuit of that arm has to have as its option
* and the two others must not. The two numbers of a row are the mA
* without a mode and under hsa.
*
*   the table of the issue
*   base           the deck above                                    2  2
*   above          v1 and x9 above .subckt cell                      2  2
*   inner-m1       x1 a b unit m=1                                   2  2
*   noparam        unit without a parameter                          2  2
*   below          .subckt unit below .subckt cell                   2  2
*   expr           x9 n 0 cell m={mm}, .param mm=2                   2  2
*   twice          a second call of cell, without m                  3  3
*   top            a call of unit at the top level besides           3  3
*   deep-m3        cell holds x2 a b mid m=3, mid holds x1 a b unit  2  6
*   inner-m3       x1 a b unit m=3                                   2  6
*   r-m3           no unit, r1 a b 1k m=3 in cell                    2  6
*
*   more levels, more calls
*   deep           four levels, m on the call at the top only        2  2
*   deep-below     the same, each .subckt below its call             2  2
*   blocks         unit in two blocks, called with m=2 and m=3       5  5
*   blocks-one     unit in two blocks, one called with m=2           3  3
*   diamond        unit reached on two ways from one call with m=2   4  4
*   calls          cell called with m=2 and with m=3                 5  5
*   inner-param    x1 a b unit r=500                                 4  4
*   params         params: on both .subckt lines, r={q} of 500 Ohm   4  4
*   own-m          unit has a parameter m of its own                 2  2
*   above-m3       x1 a b unit m=3, v1 and x9 above .subckt cell     2  6
*   deep-m3-below  deep-m3, each .subckt below its call              2  6
*
*   a subcircuit defined inside cell
*   nested-above   unit defined inside cell, above its call          2  2
*   nested-below   unit defined inside cell, below its call          2  2
*   nested-behind  nested-above, and r2 a b 500 of cell behind .ends 6  6
*   nested-m3      unit defined inside cell, x1 a b unit m=3         2  6
*   nested-deep    unit inside cell calls leaf of the top level      2  2
*
*   a dot card in a subcircuit that is given the m
*   nodeset        unit is two halves around a node x, .nodeset v(x) 2  2
*   ic             the same with c1 x b 1n and .ic v(x)=0.2          2  2
*   options        unit holds .options reltol=1e-4                   2  2
*   ic-cell        no unit: cell has the node, c1 and the .ic card   2  2
*
*   nom            no call has an m                                  1  1
*   upper          the first deck in upper case                      2  2
*
* Where a line inside the subcircuit has an m of its own, the m of the
* call is multiplied with it under hs and takes its place without: the
* rows with m=3 have 6 mA under hsa and 2 mA without a mode. That is as
* it was, an older matter than this test, and the rows hold it so that
* it does not change unnoticed.
*
* A dot card is no device and takes no m. The reader gave every dot card
* of such a subcircuit but .model the ' m={m}' of a device line, and a
* .nodeset, a .ic or a .options card that ends with it is refused
* (".ic syntax error."). That was so for the subcircuit which the call
* with the m names (ic-cell). A reader that goes down the calls and does
* the same refuses the three decks above ic-cell as well, which were
* read until then. Behind the table a transient with uic of the deck of
* ic has to start at the 0.2 V of its card: the card is in force, at the
* node of the one copy that is built.
*
* Behind the table, a deck whose inner call names a subcircuit that is
* not there is refused in both modes, as it was, and the first deck is
* read and right behind it.
*
* It fails on a ngspice that gives the parameter only to the subcircuit
* of a call it comes to: base has 1 mA in the three arms, and the deck
* of noparam is not read ("Mismatch: 0 formal but 1 actual params."),
* which ends the run with the status 1. On one that goes down but takes
* the first .ends for the end of the body, three of the five rows with a
* subcircuit defined inside cell fail: nested-below under hsa, where
* unit is given the parameter twice, and the two behind it. On one that
* goes down and gives a dot card the m, the four rows with a dot card
* leave no operating point and there is no transient.
*
* A run that is wrong is counted and named, and the test goes on to the
* next, so that one run of it shows every row whose deck does not end
* ngspice; 'quit 1' at the end. The runs that are right are counted as
* well: the 33 rows of the table and the first deck once more, three
* arms each, and the two transients.

set prompt = ""
set num_threads = 1
let const.mlr_ok = 0
let const.mlr_bad = 0
let const.mlr_ma = 0
let const.mlr_d = 1
let const.mlr_ic = 0

* ---- the table of the issue
set mlr_row = ( mult-levels-base.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-above.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-inner-m1.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-noparam.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-below.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-expr.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-twice.cir 3 3 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-top.cir 3 3 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-deep-m3.cir 2 6 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-inner-m3.cir 2 6 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-r-m3.cir 2 6 )
source mult-levels-row.sp

* ---- more levels, more calls
set mlr_row = ( mult-levels-deep.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-deep-below.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-blocks.cir 5 5 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-blocks-one.cir 3 3 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-diamond.cir 4 4 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-calls.cir 5 5 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-inner-param.cir 4 4 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-params.cir 4 4 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-own-m.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-above-m3.cir 2 6 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-deep-m3-below.cir 2 6 )
source mult-levels-row.sp

* ---- a subcircuit defined inside cell
set mlr_row = ( mult-levels-nested-above.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-nested-below.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-nested-behind.cir 6 6 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-nested-m3.cir 2 6 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-nested-deep.cir 2 2 )
source mult-levels-row.sp

* ---- a dot card in a subcircuit that is given the m
set mlr_row = ( mult-levels-nodeset.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-ic.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-options.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-ic-cell.cir 2 2 )
source mult-levels-row.sp

* ---- no m, and upper case
set mlr_row = ( mult-levels-nom.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( mult-levels-upper.cir 2 2 )
source mult-levels-row.sp

* ---- the .ic card of unit is in force: a transient with uic starts at it
foreach mlr_mode none hsa
  unset ngbehavior
  set mlr_is = 1
  strcmp mlr_is "$mlr_mode" "none"
  if $mlr_is ne 0
    set ngbehavior = hsa
  end
  set mlr_before = "$curplot"
  source mult-levels-ic.cir
  tran 10n 2u uic
  set mlr_same = 0
  strcmp mlr_same "$curplot" "$mlr_before"
  if $mlr_same eq 0
    echo "ERROR: mult-levels-ic.cir, $mlr_mode: no transient"
    let const.mlr_bad = const.mlr_bad + 1
  else
    set mlr_plot = "$curplot"
    let const.mlr_ma = 0
    let const.mlr_ma = {$mlr_plot}.v(x9.x1.x)[0]
    let const.mlr_d = 1
    let const.mlr_d = abs(const.mlr_ma - 0.2)
    if not (const.mlr_d < 1e-3)
      echo "ERROR: mult-levels-ic.cir, $mlr_mode: the node x of unit starts at $&const.mlr_ma V, expected the 0.2 V of the .ic card"
      let const.mlr_bad = const.mlr_bad + 1
    else
      echo "mult-levels-ic.cir, $mlr_mode: the transient starts at the 0.2 V of the .ic card"
      let const.mlr_ic = const.mlr_ic + 1
    end
  end
  remcirc
end
unset ngbehavior

* ---- an inner call of a subcircuit that is not there
foreach mlr_mode none hsa
  unset ngbehavior
  set mlr_is = 1
  strcmp mlr_is "$mlr_mode" "none"
  if $mlr_is ne 0
    set ngbehavior = hsa
  end
  set mlr_before = "$curplot"
  source mult-levels-notfound.cir
  op
  set mlr_same = 1
  strcmp mlr_same "$curplot" "$mlr_before"
  if $mlr_same ne 0
    echo "ERROR: mult-levels-notfound.cir, $mlr_mode: an operating point of a deck that calls a subcircuit which is not there"
    let const.mlr_bad = const.mlr_bad + 1
  end
  remcirc
end
unset ngbehavior
set mlr_row = ( mult-levels-base.cir 2 2 )
source mult-levels-row.sp

* ---- the count
if not (const.mlr_bad < 0.5)
  echo "ERROR: $&const.mlr_bad of the runs above are wrong"
  quit 1
end
let const.mlr_d = 1
let const.mlr_d = abs(const.mlr_ok - 102)
if not (const.mlr_d < 0.5)
  echo "ERROR: $&const.mlr_ok runs were right, expected 102: 34 decks in three arms"
  quit 1
end
let const.mlr_d = 1
let const.mlr_d = abs(const.mlr_ic - 2)
if not (const.mlr_d < 0.5)
  echo "ERROR: $&const.mlr_ic transients started at the .ic card, expected 2"
  quit 1
end
echo "mult-levels: $&const.mlr_ok runs, each with the current of its row and the solver of its arm, and $&const.mlr_ic transients from the .ic card"
quit 0
