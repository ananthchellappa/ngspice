* The arrays of a coupled-line model (CPL) can be read back
*
* A value of a model is read with @model[parameter] in an expression and
* listed by showmod. For a value that is an array the device makes a
* vector and the one who asked frees it. The CPL model handed out its own
* arrays R, L, G and C instead: the first question freed the array of the
* model, the second read it where it had been and freed it again, and
* ngspice ended with "double free detected", as 'showmod all' did on the
* circuit of tests/transmission/cpl3_4_line.cir.
*
* showmod-cpl.cir is that circuit. Its transient is run before any
* question, as the reference. Then each array is read three times, since
* an array that was freed shows at the next question only, and showmod
* and show list the model and the line. The transient behind the
* questions has to be the one before them, point for point: the model
* still has its arrays.
*
* R is read as the model has it behind its setup, which raises every
* element to at least 1e-4: the 0 between two lines on the model card is
* 1e-4 then. L, G and C are as the card gives them.

set prompt = ""
set num_threads = 1
source showmod-cpl.cir

* defined with values that fail: they keep them if a value cannot be read
let c = 1
let nk = 0

tran 0.2n 50n 0 0.05n
let nk = length(tran1.time)
if nk < 100
  echo "ERROR: the transient before the questions did not run"
  quit 1
end

* --- the arrays, three times each ---------------------------------------------
* A round ends with unlet: a question that fails must not find the vector
* of the one before it. (A comment inside a loop is taken for a command.)
foreach round 1 2 3
  let rr = @lossymode[r]
  let nk = length(rr)
  if nk <> 10
    echo "ERROR: @lossymode[r] has $&nk values, the model card gives 10 (question $round)"
    quit 1
  end
  let c = 1
  let c = abs(rr[0] - 0.3) + abs(rr[4] - 0.3) + abs(rr[7] - 0.3) + abs(rr[9] - 0.3) + abs(rr[1] - 1e-4) + abs(rr[8] - 1e-4)
  if c > 1e-12
    echo "ERROR: @lossymode[r] is not the R of the model behind its setup (question $round)"
    print rr
    quit 1
  end

  let ll = @lossymode[l]
  let nk = length(ll)
  if nk <> 10
    echo "ERROR: @lossymode[l] has $&nk values, the model card gives 10 (question $round)"
    quit 1
  end
  let c = 1
  let c = abs(ll[0] - 9e-9) + abs(ll[1] - 5.4e-9) + abs(ll[2]) + abs(ll[9] - 9e-9)
  if c > 1e-18
    echo "ERROR: @lossymode[l] is not the L of the model card (question $round)"
    print ll
    quit 1
  end

  let gg = @lossymode[g]
  let nk = length(gg)
  if nk <> 10
    echo "ERROR: @lossymode[g] has $&nk values, the model card gives 10 (question $round)"
    quit 1
  end
  let c = 1
  let c = vecmax(abs(gg))
  if c > 0
    echo "ERROR: @lossymode[g] is not the G of the model card, ten zeros (question $round)"
    print gg
    quit 1
  end

  let cc = @lossymode[c]
  let nk = length(cc)
  if nk <> 10
    echo "ERROR: @lossymode[c] has $&nk values, the model card gives 10 (question $round)"
    quit 1
  end
  let c = 1
  let c = abs(cc[0] - 3.5e-13) + abs(cc[1] + 3e-14) + abs(cc[2]) + abs(cc[9] - 3.5e-13)
  if c > 1e-24
    echo "ERROR: @lossymode[c] is not the C of the model card (question $round)"
    print cc
    quit 1
  end

  unlet rr ll gg cc
end

* --- the listings ----------------------------------------------------------------
showmod all
showmod all
showmod p1
show all
showmod p1 : r

* --- the model still has its arrays ------------------------------------------------
tran 0.2n 50n 0 0.05n
* a vector that 'let' makes belongs to the plot of the moment: both
* lengths are asked for by the name of their plot
let nd = 1
let nd = length(tran2.time) - length(tran1.time)
if nd <> 0
  echo "ERROR: the transient behind the questions has $&nd points more than the one before them"
  quit 1
end
let n2 = length(tran2.time)
let c = 1
let c = vecmax(abs(tran2.v(7) - tran1.v(7))) + vecmax(abs(tran2.v(9) - tran1.v(9))) + vecmax(abs(tran2.v(2) - tran1.v(2)))
if c > 0
  echo "ERROR: the transient behind the questions differs from the one before them by $&c V"
  quit 1
end

echo "INFO: the arrays of a CPL model were read back three times each and listed, and the transient behind the questions is the one before them, $&n2 points"
quit 0
