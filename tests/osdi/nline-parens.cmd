* an instance line of a Verilog-A module whose nodes stand in parentheses
* is read, with the nodes it names
*
* Other simulators write the nodes of an instance in parentheses,
* 'np (in out) mod', and the line of a device without a model takes them
* so, 'r1 (a b) 1k': a parenthesis separates two words as a blank does.
* (The line of a transistor or a diode is refused.) On an N line the words
* were counted by a loop that stopped at a parenthesis and did not step
* over it, once where the deck is prepared (get_number_terminals() in
* inpcom.c) and once where the line is parsed (INP2N()). ngspice stayed
* in the first loop that met one and printed nothing.
*
* A ngspice with that defect does not return from the 'source' below.
* Nothing in this file can end it; the driver of this directory does,
* after 300 seconds (NGSPICE_OSDI_TIMEOUT) on a host that has the
* 'timeout' program, and reports the test as failed.
*
* vecparam_hs.osdi is vecparam.va compiled with hidden state (openvaf-r
* -s). Its four nodes carry four voltages, so that two nodes that changed
* places show: 277.75 V at sc, 777 V at sn and 77 V at si as the module
* is written, and at sk 40.5 V with k=[0.5 4] on the instance line and
* 2.75 V without.
*
* nline-parens.cir has the forms that are read: the nodes in parentheses,
* one parenthesis without the other, a pair and a single one behind the
* name of the model, the nodes in parentheses on a line of a subcircuit,
* and the nodes in parentheses with no blank in front of them,
* 'ni(sci sni ski sii) mi'. The name of that instance ends at the
* parenthesis. A ngspice that ends it at the blank instead returns from
* the deck: it has an instance 'ni(sci' on three nodes, each of which
* carries the voltage of the terminal in front of its own, and no node
* sci.
*
* Behind that deck one is sent whose line has a pair of parentheses and
* no node. It is refused as the line without the pair is, for the model
* that cannot be found on a line of two words, and nline-parens.expect
* holds that the message names the line. The last
* deck has the line as it was always read, and its operating point runs:
* ngspice has lived through the refused one.
*
* Each run is named by its plot, op1 and op2: were the second one not run,
* the vectors of the current plot would be those of the first.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
osdi vecparam_hs.osdi

* defined before the first analysis, with a value that fails: it keeps it
* if an analysis leaves no vectors
let c = 1

* --- the forms that are read ------------------------------------------------
source nline-parens.cir
op
foreach n sca scb scc scd sce scf sci scj
  let c = 1
  let c = abs(op1.v($n) - 277.75)
  if c > 1e-9
    echo "ERROR: v($n) is not the 277.75 V of the first node, sc"
    quit 1
  end
end
foreach n sna snb snc snd sne snf sni snj
  let c = 1
  let c = abs(op1.v($n) - 777)
  if c > 1e-9
    echo "ERROR: v($n) is not the 777 V of the second node, sn"
    quit 1
  end
end
foreach n ska skb skc skd skf ski
  let c = 1
  let c = abs(op1.v($n) - 40.5)
  if c > 1e-9
    echo "ERROR: v($n) is not the 40.5 V of the third node, sk, with k=[0.5 4] behind the model"
    quit 1
  end
end
foreach n ske skj
  let c = 1
  let c = abs(op1.v($n) - 2.75)
  if c > 1e-9
    echo "ERROR: v($n) is not the 2.75 V of the third node, sk, as the module is written"
    quit 1
  end
end
foreach n sia sib sic sid sie sif sii sij
  let c = 1
  let c = abs(op1.v($n) - 77)
  if c > 1e-9
    echo "ERROR: v($n) is not the 77 V of the fourth node, si"
    quit 1
  end
end

* --- a pair of parentheses and no node: refused, and ngspice goes on ---------
* A deck that is refused leaves a circuit that is not parsed: the operating
* point behind it does not run, and the current plot stays op1.
circbyline * tests/osdi: a pair of parentheses and no node
circbyline .model mg vecparam
circbyline ng () mg
circbyline .end
op
set same = 99
strcmp same "$curplot" "op1"
if $same <> 0
  echo "ERROR: 'ng () mg' was accepted, a line that names no node"
  quit 1
end

* --- the line as it was always read ------------------------------------------
circbyline * tests/osdi: the nodes without parentheses
circbyline .model mh vecparam
circbyline nh sch snh skh sih mh k=[0.5 4]
circbyline .end
op
let c = 1
let c = abs(op2.v(sch) - 277.75) + abs(op2.v(snh) - 777) + abs(op2.v(skh) - 40.5) + abs(op2.v(sih) - 77)
if c > 1e-9
  echo "ERROR: the deck behind the refused one was not read as it is written"
  quit 1
end

echo "INFO: an N line takes its nodes in parentheses"
quit 0
