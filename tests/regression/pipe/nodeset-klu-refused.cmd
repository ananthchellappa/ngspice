* What KLU says of a .nodeset or .ic card that it refuses is what happened
*
* A node with a .nodeset or a .ic card is held through the diagonal
* element of its row. Sparse makes an element that is not there. KLU
* cannot make one behind the set-up of the circuit, so with KLU a card on
* a node without a diagonal element ends the analysis: CKTic() says
* "The needed element doesn't exist in the matrix, but KLU mode cannot
* create a new element. Please specify an existing element for .nodeset"
* and returns an error, and tf_nodesets() in tfanal.c does the same for a
* transfer function analysis. The error was E_NOMEM, and the line behind
* the message read "doAnalyses: out of memory", which is not what
* happened. It is E_UNSUPP, as for the other things that KLU does not do:
* "doAnalyses: operation not supported".
*
*   nodeset-klu-refused-nodeset.cir  .nodeset on a node at which every
*                                    device is a voltage source
*   nodeset-klu-refused-ic.cir       the same with a .ic card
*
*   .nodeset, op           CKTic(), the .nodeset card
*   .nodeset, tf v(a) v1   tf_nodesets()
*   .ic, op                CKTic(), the .ic card
*
* With Sparse each of the three runs: v(a) is 1 V and the transfer
* function is 1. With KLU each is refused and leaves no plot. What the
* command writes for the user goes into a file, nkr_msg.txt, and is read
* back: it has one line that begins with "doAnalyses:", that line reads
* "doAnalyses: operation not supported", and no line has "out of memory".
* (The message of CKTic() itself is written with printf() and is not in
* the file.)
*
* It fails on a ngspice whose CKTic() or tf_nodesets() returns E_NOMEM
* for the element that KLU cannot make: "out of memory" is in the file.
*
* Every check is fail-fast with 'quit 1'. Each number that a check reads
* is seeded with a value that fails, and each check passes on a
* comparison that a number which is none does not pass. A file without a
* "doAnalyses:" line fails as well.

set prompt = ""
set num_threads = 1
let got = -1
let nline = -1
let nmem = 1000
let nwant = -1
let rounds = 0

foreach solver sparse klu
  foreach card nodeset ic
    foreach an op tf
* a transfer function analysis takes no .ic card: it runs with either
* solver, which tf-nodeset.cmd holds
      set skip = 1
      strcmp skip "$card$an" "ictf"
      if $skip ne 0
        source nodeset-klu-refused-{$card}.cir
        option $solver
        shell rm -f nkr_msg.txt
        set before = "$curplot"
        set isop = 1
        strcmp isop "$an" "op"
        if $isop eq 0
          op >& nkr_msg.txt
        else
          tf v(a) v1 >& nkr_msg.txt
        end

        set isklu = 1
        strcmp isklu "$solver" "klu"
        if $isklu ne 0
* --- Sparse makes the element: the analysis runs
          set same = 0
          strcmp same "$curplot" "$before"
          if $same eq 0
            echo "ERROR: $solver, .$card, $an: the analysis left no plot"
            quit 1
          end
          let const.got = -1
          if $isop eq 0
            let const.got = v(a)
          else
            let const.got = transfer_function
          end
          if not (abs(const.got - 1) < 1e-9)
            echo "ERROR: $solver, .$card, $an: v(a) or the transfer function is $&const.got, expected 1"
            quit 1
          end
        else
* --- KLU refuses the card
          set same = 1
          strcmp same "$curplot" "$before"
          if $same ne 0
            echo "ERROR: $solver, .$card, $an: the analysis left a plot, $curplot, though KLU cannot make the diagonal element of the node"
            quit 1
          end
          let const.nline = 0
          let const.nmem = 0
          let const.nwant = 0
          set n1 = 1
          fopen f1 nkr_msg.txt r
          while $n1 >= 0
            set ln = "none"
            fread ln $f1 n1
            if $n1 >= 0
              strstr pos "$ln" "doAnalyses:"
              if $pos >= 0
                let const.nline = const.nline + 1
              end
              strstr pos "$ln" "out of memory"
              if $pos >= 0
                let const.nmem = const.nmem + 1
              end
              strstr pos "$ln" "doAnalyses: operation not supported"
              if $pos >= 0
                let const.nwant = const.nwant + 1
              end
            end
          end
          fclose $f1
          if not (abs(const.nline - 1) < 0.1)
            echo "ERROR: $solver, .$card, $an: $&const.nline lines that begin with doAnalyses: behind the refusal, expected 1"
            quit 1
          end
          if not (const.nmem < 0.5)
            echo "ERROR: $solver, .$card, $an: the refusal of the card ends with 'out of memory' ($&const.nmem lines)"
            quit 1
          end
          if not (abs(const.nwant - 1) < 0.1)
            echo "ERROR: $solver, .$card, $an: $&const.nwant lines 'doAnalyses: operation not supported' behind the refusal, expected 1"
            quit 1
          end
        end
        remcirc
        let const.rounds = const.rounds + 1
      end
    end
  end
end

shell rm -f nkr_msg.txt

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 6) < 0.5)
  echo "ERROR: $&const.rounds of the 6 rounds (two solvers, three analyses) came to their end"
  quit 1
end

echo "INFO: with KLU a .nodeset or .ic card on a node without a diagonal element is refused with 'operation not supported', by op and by tf; with Sparse the analyses run"
quit 0
