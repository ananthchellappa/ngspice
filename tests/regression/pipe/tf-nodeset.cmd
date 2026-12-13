* A transfer function analysis runs on a circuit with a .nodeset card
*
* A node with a .nodeset card is held at its voltage in the first
* iterations of an operating point: CKTload() empties the row of the node
* and writes the diagonal element through a pointer that the node keeps.
* CKTic() looks that element up, and CKTdoJob() calls CKTic() in front of
* an analysis whose entry in the table of the analyses asks for it. The
* entry of the transfer function analysis does not, though the analysis
* begins with an operating point as the others do: where no analysis of
* the same run had called CKTic() in front of it, the pointer was null. A
* deck with a .nodeset card whose first analysis is that of its .tf card
* ended ngspice with a segmentation fault at 'run', with Sparse and with
* KLU, and so did the command 'tf', also behind an 'op'. TFanal() now
* looks the elements of the .nodeset cards up itself.
*
* The first part: the .nodeset cards.
*
* Two circuits, each as a deck with the .nodeset card and as the same
* deck without it:
*
*   tf-nodeset-divider-with.cir   two resistors, .nodeset v(a)=0.6 where
*                                 the solution is 0.5 V
*   tf-nodeset-diode-with.cir     a resistor and a diode, .nodeset
*                                 v(a)=0.6 near the solution, RELTOL 1e-6
*   tf-nodeset-*-without.cir      the same without the card
*
* Each deck is read anew for every run, with Sparse and then with KLU,
* and the analysis is run in two ways:
*
*   card      run                 the .tf card, the first analysis
*   command   op, tf v(a) v1      the command behind an operating point
*
* The transfer function, the input resistance and the output resistance
* of the deck with the card are compared with those of the deck without
* it, so no number is written down here. A nodeset is where the search
* for the operating point starts and not where it ends. The divider is
* linear: the two decks have the same matrix and agree to rounding, 1e-9
* of the value. The two decks of the diode come to their operating point
* by other iterations and agree as far as an operating point is solved:
* within 1e-3 of the value, which is some times what the tolerances of
* the decks leave open (tf-nodeset-diode-with.cir).
*
* It fails on a ngspice whose transfer function analysis does not look
* the elements up: the first 'run' ends it with a segmentation fault, and
* the driver reports the exit status 139.
*
* The second part: the .ic cards. The analysis does not go through
* CKTic() for the .nodeset cards, because CKTic() takes the .ic cards as
* well, and a transfer function analysis has never taken them. A deck
* with a .ic card has the values of the same deck without it, as it had
* before:
*
*   tf-nodeset-icsource-with.cir    .ic on two nodes that have no
*                                   diagonal element. With KLU, CKTic()
*                                   refuses such a card
*   tf-nodeset-icbistable-with.cir  a ring with three operating points
*                                   and a .ic that names another one than
*                                   the search from 0 V ends at
*   tf-nodeset-ic*-without.cir      the same without the card
*
* Each with Sparse and with KLU, by 'run' and by the command 'tf v(a) v1'
* as the first analysis ('op' is refused on the first deck with KLU), and
* within 1e-9 of the value: the card has no part in the analysis.
*
* It fails on a ngspice that calls CKTic() in front of the analysis. The
* first deck is refused with KLU ("Please specify an existing element
* for .ic") and leaves no plot. The second is done at the operating point
* that the .ic names, where the transfer function is another one.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own is checked first. The two plots of a run are kept by name, and
* the names are forgotten before the next: a command that fails ends a
* loop, and the plots of the run before would then be compared. Each
* number that a check reads is seeded with a value that fails, so a
* vector that is not there fails it, and each check passes on a
* comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let ref = 0
let d = 1
let rounds = 0
let ops = 0
let icrounds = 0

foreach deck divider diode
  set tol = 1e-9
  set same = 1
  strcmp same "$deck" "diode"
  if $same eq 0
    set tol = 1e-3
  end
  foreach solver sparse klu
    foreach way card command
      set plot_with = none
      set plot_without = none
      foreach nodeset with without
        source tf-nodeset-{$deck}-{$nodeset}.cir
        option $solver
        set same = 1
        strcmp same "$way" "command"
        if $same eq 0
          set before = "$curplot"
          op
          set same = 0
          strcmp same "$curplot" "$before"
          if $same eq 0
            echo "ERROR: $deck $nodeset the .nodeset card, $solver, $way: op left no plot"
            quit 1
          end
          let const.ops = const.ops + 1
          set before = "$curplot"
          tf v(a) v1
        else
          set before = "$curplot"
          run
        end
        set same = 0
        strcmp same "$curplot" "$before"
        if $same eq 0
          echo "ERROR: $deck $nodeset the .nodeset card, $solver, $way: the transfer function analysis left no plot"
          quit 1
        end
        set plot_$nodeset = "$curplot"
        remcirc
      end
      set same = 0
      strcmp same "$plot_without" "none"
      if $same eq 0
        echo "ERROR: $deck, $solver, $way: the runs with and without the .nodeset card did not both come to their end"
        quit 1
      end
      foreach n transfer_function v1#input_impedance output_impedance_at_v(a)
        let const.ref = 0
        let const.ref = abs({$plot_without}.$n)
        if not (0 < const.ref)
          echo "ERROR: $deck, $solver, $way: $n of the deck without the .nodeset card is 0 or no number"
          quit 1
        end
        let const.d = 1
        let const.d = abs({$plot_with}.$n - {$plot_without}.$n) / const.ref
        if not (const.d < $tol)
          print {$plot_with}.$n {$plot_without}.$n
          echo "ERROR: $deck, $solver, $way: $n with the .nodeset card is $&const.d of its value away from what it is without the card, expected less than $tol"
          quit 1
        end
      end
      let const.rounds = const.rounds + 1
    end
  end
end

* a command that fails ends a loop: every round came to its end, and the
* command way went through its operating points
if not (abs(const.rounds - 8) < 0.5)
  echo "ERROR: $&const.rounds of the 8 rounds (two circuits, two solvers, two ways) came to their end"
  quit 1
end
if not (abs(const.ops - 8) < 0.5)
  echo "ERROR: $&const.ops operating points in front of the command tf, expected 8"
  quit 1
end

* the second part: a .ic card has no part in the analysis
foreach deck icsource icbistable
  foreach solver sparse klu
    foreach way card command
      set plot_with = none
      set plot_without = none
      foreach ic with without
        source tf-nodeset-{$deck}-{$ic}.cir
        option $solver
        set before = "$curplot"
        set same = 1
        strcmp same "$way" "command"
        if $same eq 0
          tf v(a) v1
        else
          run
        end
        set same = 0
        strcmp same "$curplot" "$before"
        if $same eq 0
          echo "ERROR: $deck $ic the .ic card, $solver, $way: the transfer function analysis left no plot"
          quit 1
        end
        set plot_$ic = "$curplot"
        remcirc
      end
      set same = 0
      strcmp same "$plot_without" "none"
      if $same eq 0
        echo "ERROR: $deck, $solver, $way: the runs with and without the .ic card did not both come to their end"
        quit 1
      end
      foreach n transfer_function v1#input_impedance output_impedance_at_v(a)
        let const.ref = 0
        let const.ref = abs({$plot_without}.$n)
        if not (0 < const.ref)
          echo "ERROR: $deck, $solver, $way: $n of the deck without the .ic card is 0 or no number"
          quit 1
        end
        let const.d = 1
        let const.d = abs({$plot_with}.$n - {$plot_without}.$n) / const.ref
        if not (const.d < 1e-9)
          print {$plot_with}.$n {$plot_without}.$n
          echo "ERROR: $deck, $solver, $way: $n with the .ic card is $&const.d of its value away from what it is without the card, expected less than 1e-9"
          quit 1
        end
      end
      let const.icrounds = const.icrounds + 1
    end
  end
end

if not (abs(const.icrounds - 8) < 0.5)
  echo "ERROR: $&const.icrounds of the 8 rounds of the .ic cards (two circuits, two solvers, two ways) came to their end"
  quit 1
end

echo "INFO: a transfer function analysis beside a .nodeset card runs and has the values of the deck without the card, on a .tf card and as a command behind an op, with Sparse and with KLU; beside a .ic card it is as it was"
quit 0
