* an array parameter of a Verilog-A module that is given the wrong number
* of values is refused, and the message says which parameter, how many
* values it takes and how many it was given
*
* A parameter array of a module takes as many values as it has elements.
* A card that gives another number is refused with its deck. So it was
* before, with one exception, but the message was that of any value that
* cannot be used, "parameter value out of range or the wrong type", and
* for an array of the model without brackets "impossible error - can't
* occur". The exception was an array of the instance in double quotes: it
* was read as the first and the last value between the quotes, and three
* values for an array of two were accepted as two.
*
* vecparam_hs.osdi is vecparam.va compiled with hidden state (openvaf-r
* -s). c, four reals, and n, three integers, are arrays of its model; k,
* two reals, is one of the instance, which an instance line gives, or the
* model card for all the instances of the model.
*
* Eighteen decks are sent line by line, with circbyline, each with one
* card that is wrong:
*   on a model card, an array of the model
*     c=[1 2 3]        too few
*     c=[1 2 3 4 5]    too many
*     c=[1]            one value
*     c=1              one value without brackets
*     c=1 2 3 4        the values without brackets, which a model
*                      card does not take; the message names the
*                      brackets
*     n=[1 2]          too few integers
*     c="1 2 3"        too few in double quotes
*   on a model card, the array of the instance
*     k=[2]            one value
*     k=[2 3 4]        too many
*     k=2              one value without brackets
*     k=2 3            the values without brackets
*   on an instance line
*     k=[0.5]          one value
*     k=[0.5 4 6]      too many
*     k=0.5            one value without brackets
*     k=0.5 4 6 8      too many without brackets
*     k=[0.5 "x"]      two values, and the second one is no number
*   more values in double quotes than the array of the instance has
*     k="2 3 4"        on a model card
*     k="0.5 4 6 8 9"  on an instance line
*   These were read as 2 and 4 and as 0.5 and 9, and accepted.
* A deck that is refused leaves a circuit that is not parsed: the
* transient behind it does not run, and the current plot stays the plot
* of the constants. An accepted deck makes the plot tran1 there.
*
* The message of a model card names the model, which is another one in
* every deck, so that vecparam-refused.once can hold each message as one
* line. The two decks with one value on an instance line have the same
* message, and vecparam-refused.expect holds it. vecparam-refused.absent
* holds that the two old messages are gone.
*
* The last deck is in order, and its transient runs: ngspice has lived
* through the eighteen and reads the next deck as it is written. The run
* is named by its plot, tran1, the first that an analysis of this file
* makes.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi vecparam_hs.osdi

* defined before the first analysis, with values that fail: they keep them
* if an analysis leaves no vectors
let ran = 0
let c = 1

* --- a model card, an array of the model ------------------------------------
circbyline * tests/osdi: three values for the four of c
circbyline .model mfew vecparam c=[1 2 3]
circbyline nfew sc sn sk si mfew
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: c=[1 2 3] on a model card was accepted, three values for an array of four"
  quit 1
end

circbyline * tests/osdi: five values for the four of c
circbyline .model mmany vecparam c=[1 2 3 4 5]
circbyline nmany sc sn sk si mmany
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: c=[1 2 3 4 5] on a model card was accepted, five values for an array of four"
  quit 1
end

circbyline * tests/osdi: one value for the four of c
circbyline .model msingle vecparam c=[1]
circbyline nsingle sc sn sk si msingle
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: c=[1] on a model card was accepted, one value for an array of four"
  quit 1
end

circbyline * tests/osdi: one value for the four of c, without brackets
circbyline .model mbare vecparam c=1
circbyline nbare sc sn sk si mbare
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: c=1 on a model card was accepted, one value for an array of four"
  quit 1
end

circbyline * tests/osdi: the four values of c without brackets
circbyline .model mlist vecparam c=1 2 3 4
circbyline nlist sc sn sk si mlist
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: c=1 2 3 4 on a model card was accepted, an array of the model without brackets"
  quit 1
end

circbyline * tests/osdi: two values for the three of n
circbyline .model mints vecparam n=[1 2]
circbyline nints sc sn sk si mints
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: n=[1 2] on a model card was accepted, two values for an array of three"
  quit 1
end

circbyline * tests/osdi: three values for the four of c, in double quotes
circbyline .model mquote vecparam c="1 2 3"
circbyline nquote sc sn sk si mquote
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: c in double quotes on a model card was accepted with three values for an array of four"
  quit 1
end

* --- a model card, the array of the instance --------------------------------
circbyline * tests/osdi: one value for the two of k, on a model card
circbyline .model mkone vecparam k=[2]
circbyline nkone sc sn sk si mkone
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=[2] on a model card was accepted, one value for an array of two"
  quit 1
end

circbyline * tests/osdi: three values for the two of k, on a model card
circbyline .model mkmany vecparam k=[2 3 4]
circbyline nkmany sc sn sk si mkmany
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=[2 3 4] on a model card was accepted, three values for an array of two"
  quit 1
end

circbyline * tests/osdi: one value for the two of k, on a model card without brackets
circbyline .model mkbare vecparam k=2
circbyline nkbare sc sn sk si mkbare
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=2 on a model card was accepted, one value for an array of two"
  quit 1
end

circbyline * tests/osdi: the two values of k on a model card without brackets
circbyline .model mklist vecparam k=2 3
circbyline nklist sc sn sk si mklist
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=2 3 on a model card was accepted, an array without brackets"
  quit 1
end

* --- an instance line --------------------------------------------------------
circbyline * tests/osdi: one value for the two of k
circbyline .model mi vecparam
circbyline nione sc sn sk si mi k=[0.5]
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=[0.5] on an instance line was accepted, one value for an array of two"
  quit 1
end

circbyline * tests/osdi: three values for the two of k
circbyline .model mi vecparam
circbyline nimany sc sn sk si mi k=[0.5 4 6]
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=[0.5 4 6] on an instance line was accepted, three values for an array of two"
  quit 1
end

circbyline * tests/osdi: one value for the two of k, without brackets
circbyline .model mi vecparam
circbyline nibare sc sn sk si mi k=0.5
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=0.5 on an instance line was accepted, one value for an array of two"
  quit 1
end

circbyline * tests/osdi: four values for the two of k, without brackets
circbyline .model mi vecparam
circbyline nilist sc sn sk si mi k=0.5 4 6 8
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k=0.5 4 6 8 on an instance line was accepted, four values for an array of two"
  quit 1
end

circbyline * tests/osdi: a text where the second value of k stands
circbyline .model mi vecparam
circbyline nitext sc sn sk si mi k=[0.5 "x"]
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: a text in quotes for the second value of k on an instance line was accepted"
  quit 1
end

* --- more values in double quotes than the array of the instance has --------
circbyline * tests/osdi: three values for the two of k, in double quotes on a model card
circbyline .model mkquote vecparam k="2 3 4"
circbyline nkquote sc sn sk si mkquote
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k in double quotes on a model card was accepted with three values for an array of two"
  quit 1
end

circbyline * tests/osdi: five values for the two of k, in double quotes
circbyline .model mi vecparam
circbyline niquote sc sn sk si mi k="0.5 4 6 8 9"
circbyline .end
tran 1u 2u
set same = 99
strcmp same "$curplot" "const"
if $same <> 0
  echo "ERROR: k in double quotes on an instance line was accepted with five values for an array of two"
  quit 1
end

* --- a deck that is in order -------------------------------------------------
circbyline * tests/osdi: the arrays as they are to be given
circbyline .model mgood vecparam c=[1 2 3 4] n=[1 2 3]
circbyline ngood sc sn sk si mgood k=0.5 4
circbyline .end
tran 1u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: the deck in order: the transient did not run"
  quit 1
end
let c = vecmax(abs(tran1.v(sc) - 4321))
if c > 1e-9
  echo "ERROR: the deck in order: c is not 1 2 3 4, v(sc) differs from 4321 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sn) - 321))
if c > 1e-9
  echo "ERROR: the deck in order: n is not 1 2 3, v(sn) differs from 321 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sk) - 40.5))
if c > 1e-9
  echo "ERROR: the deck in order: k is not 0.5 and 4, v(sk) differs from 40.5 V by $&c"
  quit 1
end

echo "INFO: eighteen cards with the wrong values for an array were refused, each with its message, and the deck behind them ran"
quit 0
