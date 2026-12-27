* A subcircuit that is defined twice is the first definition, defaults and all
*
* A deck that has two .subckt cards with one name in one scope, as a
* deck has that includes a file of a kit twice, gets the warning
* "redefinition of .subckt unit, ignored" for the later one, and the
* body that is built is that of the first. The default values of the
* parameters of a call were taken from the last definition all the
* same, and a parameter m that came to the subcircuit, from its own
* call or from a call of a block above it, was given to that one: a
* wrong current without a further word where the two differ in a
* default, and a deck that is not read where an m comes
* ("Mismatch: 1 formal but 2 actual params.", "Undefined parameter
* [m]") (doc/codex/issues/0143).
*
* Every deck has a source v1 of 1 V over resistors of 1 kOhm, unless its
* row says otherwise, so the mA that v1 delivers say which definition
* gave the default and how many copies were built. The first deck is
*
*   .subckt unit a b r=1k         .subckt unit a b r=2k       v1 n 0 1
*   r1 a b {r}                    r1 a b {r}                  x9 n 0 unit
*   .ends                         .ends
*
* and each row changes it in the way it names. mult-levels-row.sp, the
* helper of mult-levels.cmd, reads the deck of a row anew three times and
* finds its operating point: with no compatibility mode, with
* 'set ngbehavior=hsa', and with that and KLU. The two numbers of a row
* are the mA without a mode and under hsa; the number in brackets is the
* row of the table of the issue.
*
*   the default of a call: these were read, with the current of the
*   definition that is ignored
*   defaults      (1) the deck above                                 1    1
*   three         (2) a third definition with r=4k behind the two    1    1
*   nested        (3) the two inside cell, which calls unit          1    1
*   nested-three  three inside cell, 1k, 2k and 4k                   1    1
*   scopes-inner  unit at the top, and two (2k, 4k) inside cell      1.5  1.5
*   lib-sections  two sections of a library define unit, 1k first    1    1
*   nodes         the second has other nodes, one more, and 2k       1    1
*   upper         .SUBCKT UNIT, then .subckt unit, called as Unit    1    1
*
*   these were read rightly, and stay so
*   bodies        (7) no parameter, the bodies have 1k and 2k        1    1
*   call-param    (8) the same twice, x9 n 0 unit r=500              2    2
*   block         (9) the same twice below cell, no m anywhere       1    1
*   scopes        unit at the top and one inside cell: no            1.5  1.5
*                 redefinition, and no warning
*
*   a parameter comes to the subcircuit that the first definition has
*   not, or an m: these were not read
*   param-more    (4) the second has one parameter more, r=1k k=2    1    1
*   m             (5) the same twice, x9 n 0 unit m=2                2    2
*   m-beside      the same, and a cell that nothing calls            2    2
*   block-m       (6) the same twice below cell, x9 n 0 cell m=2     2    2
*   m3            the same twice with r1 a b {r} m=3, the call m=2   2    6
*   nested-m      the two inside cell, x9 n 0 cell m=2               2    2
*   calls         unit calls leaf, its second definition twice; m=2  2    2
*   include       a file with unit included twice, the call m=2      2    2
*   include-block the same, unit below cell, x9 n 0 cell m=2         2    2
*   lib           a section of a library read twice, the call m=2    2    2
*   if            the same twice in a deck with .if, the call m=2    2    2
*
*   a name that begins with an underscore: this was read so, and stays so
*   underscore    _u with r=1k and {r}, then with r=2k and {2*r}     0.25 0.25
*
* The row scopes is no redefinition: a subcircuit of the top level and
* one that is defined inside another are two subcircuits with one name,
* each in its scope. scopes-inner has both, a name of two scopes and
* inside cell the name twice: the call inside cell gets the first of
* the two that cell has.
*
* Where a line inside the subcircuit has an m of its own, the m of the
* call is multiplied with it under hs and takes its place without, an
* older matter that mult-levels.cmd holds: the row m3 has 6 mA under
* hsa and 2 mA without a mode, as a subcircuit that is defined once.
*
* A deck with .if keeps the subcircuits that nothing calls until the
* branches are decided, so in the row if the later definition is still
* a subcircuit of the deck, under the name the reader gave it, when the
* m is handed out.
*
* The reader renames a later definition with an underscore in the place
* of the first letter of its name. That leaves a name as it is which
* begins with one: the two cards keep one name, and of two such
* definitions the expansion builds the last, whatever the warning says
* (the issue, under "Left as it was"). The row underscore holds that a
* call of such a subcircuit has the default of the definition that is
* built, 2k in a body of 2*r: 0.25 mA. A reader that takes the default
* of the first one for it has 0.5 mA.
*
* The warning is on the standard error, which no command of this file
* can read: that it comes once for each later definition is in
* tests/regression/features, subckt-twice-warning*.cli. Two spellings of
* the name under casemode=preserve are in tests/regression/case,
* subckt-twice-case.cir.
*
* It fails on a ngspice that looks a subcircuit up among the
* definitions and finds the latest: the eight rows of the first group
* have the current of the last definition in the three arms (0.5 mA,
* 0.25 mA with three, 1.25 mA in scopes-inner), and the deck of
* param-more is not read, which ends the run with the status 1; so
* does each deck of the rows behind it when it is read by itself.
*
* A run that is wrong is counted and named, and the test goes on to the
* next, so that one run of it shows every row whose deck does not end
* ngspice; 'quit 1' at the end. The runs that are right are counted as
* well: the 24 rows of the table in three arms each.

set prompt = ""
set num_threads = 1
let const.mlr_ok = 0
let const.mlr_bad = 0
let const.mlr_ma = 0
let const.mlr_d = 1

* ---- the default of a call
set mlr_row = ( subckt-twice-defaults.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-three.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-nested.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-nested-three.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-scopes-inner.cir 1.5 1.5 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-lib-sections.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-nodes.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-upper.cir 1 1 )
source mult-levels-row.sp

* ---- read rightly before
set mlr_row = ( subckt-twice-bodies.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-call-param.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-block.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-scopes.cir 1.5 1.5 )
source mult-levels-row.sp

* ---- a parameter more, or an m
set mlr_row = ( subckt-twice-param-more.cir 1 1 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-m.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-m-beside.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-block-m.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-m3.cir 2 6 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-nested-m.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-calls.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-include.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-include-block.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-lib.cir 2 2 )
source mult-levels-row.sp
set mlr_row = ( subckt-twice-if.cir 2 2 )
source mult-levels-row.sp

* ---- a name that begins with an underscore
set mlr_row = ( subckt-twice-underscore.cir 0.25 0.25 )
source mult-levels-row.sp

* ---- the count
if not (const.mlr_bad < 0.5)
  echo "ERROR: $&const.mlr_bad of the runs above are wrong"
  quit 1
end
let const.mlr_d = 1
let const.mlr_d = abs(const.mlr_ok - 72)
if not (const.mlr_d < 0.5)
  echo "ERROR: $&const.mlr_ok runs were right, expected 72: 24 decks in three arms"
  quit 1
end
echo "subckt-twice: $&const.mlr_ok runs, each with the current of its row and the solver of its arm"
quit 0
