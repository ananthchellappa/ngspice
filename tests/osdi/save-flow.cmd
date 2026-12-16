* save of an unknown whose name has parentheses of its own
*
* A voltage contribution to a branch gives a module one more unknown, the
* current of that branch. The compiler names it flow(br) for the branch br
* and flow(a,b) for a branch without a name, and ngspice puts the name of
* the instance before it: ns0#flow(br). The save command and the .save card
* took every word with a parenthesis in it for a function around a name, as
* v(out) is, kept what stood inside the innermost pair and saved a vector
* 'br' that no circuit has. Nothing was saved and nothing was said.
*
* Four forms, each with an ordinary name beside it, so that a list of saves
* is in force and a vector that was not named is absent: the .save card of
* save-flow.cir, the name as 'display' shows it, the name inside v(), as a
* raw file writes it, and a name with a comma in it. The functions around
* an ordinary name do what they did: v(b0) is b0 and i(va0) is va0#branch,
* also for the current of a tie, np0#tie:a:b#branch.
*
* Every value is read into a vector that was set to -1 first: a vector that
* is not there leaves the -1, and the check fails. See transition-ramp.cmd
* for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi tiepar_cur.osdi
source save-flow.cir

* --- the .save card of the deck: ns0#flow(br) and v(b0) --------------------
op
let got = -1
let got = ns0#flow(br)
if not (abs(got - 1.5e-3) < 1e-9)
  echo "ERROR: .save ns0#flow(br): the vector reads $&got, expected 1.5e-3"
  quit 1
end
let got = -1
let got = b0
if not (abs(got - 1.5) < 1e-9)
  echo "ERROR: .save v(b0): the vector reads $&got, expected 1.5"
  quit 1
end
let got = -1
let got = a0
if not (got < 0)
  echo "ERROR: the card names two vectors, and a0 was saved as well"
  quit 1
end

* --- the save command, the name as display shows it ------------------------
delete all
save ns0#flow(br) b0
op
let got = -1
let got = ns0#flow(br)
if not (abs(got - 1.5e-3) < 1e-9)
  echo "ERROR: save ns0#flow(br): the vector reads $&got, expected 1.5e-3"
  quit 1
end
let got = -1
let got = b0
if not (abs(got - 1.5) < 1e-9)
  echo "ERROR: save b0: the vector reads $&got, expected 1.5"
  quit 1
end
let got = -1
let got = a0
if not (got < 0)
  echo "ERROR: the command names two vectors, and a0 was saved as well"
  quit 1
end

* --- inside v(), as a raw file writes the name, and i() beside it ----------
delete all
save v(ns0#flow(br)) i(va0) v(b0)
op
let got = -1
let got = ns0#flow(br)
if not (abs(got - 1.5e-3) < 1e-9)
  echo "ERROR: save v(ns0#flow(br)): the vector reads $&got, expected 1.5e-3"
  quit 1
end
let got = -1
let got = i(va0)
if not (abs(got - -1.5e-3) < 1e-9)
  echo "ERROR: save i(va0): the vector reads $&got, expected -1.5e-3"
  quit 1
end
let got = -1
let got = b0
if not (abs(got - 1.5) < 1e-9)
  echo "ERROR: save v(b0): the vector reads $&got, expected 1.5"
  quit 1
end
let got = -1
let got = a0
if not (got < 0)
  echo "ERROR: the command names three vectors, and a0 was saved as well"
  quit 1
end

* --- a name with a comma in it, and the current of a tie -------------------
delete all
save np0#flow(a,b) i(np0#tie:a:b) b
op
let got = -1
let got = "np0#flow(a,b)"
if not (abs(got - 1e-3) < 1e-9)
  echo "ERROR: save np0#flow(a,b): the vector reads $&got, expected 1e-3"
  quit 1
end
let got = -1
let got = i(np0#tie:a:b)
if not (abs(got - 2e-3) < 1e-9)
  echo "ERROR: save i(np0#tie:a:b): the vector reads $&got, expected 2e-3"
  quit 1
end
let got = -1
let got = b
if not (abs(got - 3) < 1e-9)
  echo "ERROR: save b: the vector reads $&got, expected 3"
  quit 1
end
let got = -1
let got = a
if not (got < 0)
  echo "ERROR: the command names three vectors, and a was saved as well"
  quit 1
end

quit
