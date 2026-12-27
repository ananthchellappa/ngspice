*ng_script
* Helper of mult-levels.cmd: one row of its table.
*
* $mlr_row is ( <deck> <mA without a mode> <mA under hsa> ). The deck is
* read three times, each time anew, and its operating point is found:
*
*   none   no compatibility mode, Sparse
*   hsa    set ngbehavior=hsa, Sparse
*   klu    set ngbehavior=hsa, KLU
*
* The solver is chosen with 'set', for the circuit that has just been
* read. An 'option' line cannot do it here: in a file that is sourced it
* is kept for the circuits that are read later, and it is a command only
* where a circuit is loaded when the file is read, so it never becomes a
* line of the loop below. Before the operating point is found the circuit
* is asked whether it has the option klu, and it has to have it in the
* arm klu and in no other. That the solver did the work is the line
* "Using KLU as Direct Linear Solver" of the run: the simulator writes it
* to its standard output, where no redirection of a command reaches it,
* so it is for the reader of the log and no check here reads it.
*
* The source v1 of the deck has 1 V, and what it delivers has to be the
* number of mA that the row names for the mode, within 1e-6 mA. A run
* that has it is counted in const.mlr_ok and one that has not, or that
* left no operating point, or whose circuit has not the solver of its
* arm, in const.mlr_bad, with a line that names the deck, the arm and
* what is wrong. The caller makes the two counters and the vectors
* const.mlr_ma and const.mlr_d.
*
* The operating point is read from the plot that 'op' left, by its name,
* and only where it left one: a deck that is not read leaves no circuit,
* and the circuit of every run is removed behind it. The number that is
* compared is seeded with 0 mA, which no row asks for, and the answer of
* the circuit with 2, which no arm asks for.
foreach mlr_arm none hsa klu
  unset ngbehavior
  set mlr_want = $mlr_row[2]
  set mlr_solver = sparse
  set mlr_wantklu = 0
  set mlr_is = 1
  strcmp mlr_is "$mlr_arm" "none"
  if $mlr_is ne 0
    set ngbehavior = hsa
    set mlr_want = $mlr_row[3]
  end
  set mlr_is = 1
  strcmp mlr_is "$mlr_arm" "klu"
  if $mlr_is eq 0
    set mlr_solver = klu
    set mlr_wantklu = 1
  end
  set mlr_before = "$curplot"
  source $mlr_row[1]
  set $mlr_solver
  set mlr_klu = 2
  if $?klu
    set mlr_klu = 1
  else
    set mlr_klu = 0
  end
  op
  set mlr_same = 0
  strcmp mlr_same "$curplot" "$mlr_before"
  if $mlr_same eq 0
    echo "ERROR: $mlr_row[1], $mlr_arm: no operating point, expected $mlr_want mA"
    let const.mlr_bad = const.mlr_bad + 1
  else
    set mlr_plot = "$curplot"
    let const.mlr_ma = 0
    let const.mlr_ma = -1000 * {$mlr_plot}.i(v1)
    let const.mlr_d = 1
    let const.mlr_d = abs(const.mlr_ma - $mlr_want)
    if $mlr_klu ne $mlr_wantklu
      echo "ERROR: $mlr_row[1], $mlr_arm: the circuit has the option klu: $mlr_klu, expected $mlr_wantklu (1 it has, 0 it has not)"
      let const.mlr_bad = const.mlr_bad + 1
    else
      if not (const.mlr_d < 1e-6)
        echo "ERROR: $mlr_row[1], $mlr_arm: the source delivers $&const.mlr_ma mA, expected $mlr_want mA"
        let const.mlr_bad = const.mlr_bad + 1
      else
        echo "$mlr_row[1], $mlr_arm: $mlr_want mA"
        let const.mlr_ok = const.mlr_ok + 1
      end
    end
  end
  remcirc
end
unset ngbehavior
