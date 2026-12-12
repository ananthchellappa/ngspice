* the values of a parameter array of a Verilog-A module can be read back
*
* A value of a device is read with @instance[parameter] or @model[parameter]
* in an expression, and listed by the show and showmod commands. For a
* value that is an array the device makes the vector and the one who asked
* frees it. The loader of Verilog-A modules made none: it copied the values
* of an array parameter to where a pointer that nobody had set pointed, so
* that 'print @nsa[k]', 'show nsa : k' and a plain 'show nsa' ended ngspice
* with a segmentation fault.
*
* vecparam_hs.osdi is vecparam.va compiled with hidden state (openvaf-r
* -s): c is an array of four reals and n one of three integers, both of
* the model, and k is an array of two reals of the instance. The deck
* gives each element its own value, so that an order that is turned round
* shows.
*
* The arrays are read before any analysis, which a parameter allows; each
* three times, since a vector that is freed twice or not at all shows only
* at the next question; then behind alter and altermod; then show and
* showmod list them, for one parameter and for all. The transient at the
* end shows that the module still has the values and that ngspice has
* lived through the questions. vecparam-readback.expect holds lines that
* the two commands print, an element of an array on a line of its own, and
* vecparam-readback.absent the question marks that show prints for a
* value it cannot get.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
* a line that reports how far a slow transient is has no end, and what the
* module prints next would not be at the start of a line
set norefvalue
osdi vecparam_hs.osdi
source vecparam-readback.cir

* defined with values that fail: they keep them if a value cannot be read
let c = 1
let nk = 0

* --- the array of the instance -------------------------------------------------
* A round ends with unlet: a question that fails must not find the vector
* of the one before it. (A comment inside a loop is taken for a command.)
foreach round 1 2 3
  let kk = @nsa[k]
  let nk = length(kk)
  if nk <> 2
    echo "ERROR: @nsa[k] has $&nk values, the array k has 2 (question $round)"
    quit 1
  end
  let c = 1
  let c = abs(kk[0] - 0.5) + abs(kk[1] - 4)
  if c > 1e-12
    echo "ERROR: @nsa[k] is not 0.5 4 (question $round)"
    print kk
    quit 1
  end
  unlet kk
end

* --- the arrays of the model -----------------------------------------------------
foreach round 1 2 3
  let cc = @ms[c]
  let nk = length(cc)
  if nk <> 4
    echo "ERROR: @ms[c] has $&nk values, the array c has 4 (question $round)"
    quit 1
  end
  let c = 1
  let c = abs(cc[0] - 1) + abs(cc[1] - 2) + abs(cc[2] - 3) + abs(cc[3] - 4)
  if c > 1e-12
    echo "ERROR: @ms[c] is not 1 2 3 4 (question $round)"
    print cc
    quit 1
  end
  let nn = @ms[n]
  let nk = length(nn)
  if nk <> 3
    echo "ERROR: @ms[n] has $&nk values, the array n has 3 (question $round)"
    quit 1
  end
  let c = 1
  let c = abs(nn[0] - 5) + abs(nn[1] - 6) + abs(nn[2] - 7)
  if c > 1e-12
    echo "ERROR: @ms[n] is not 5 6 7 (question $round)"
    print nn
    quit 1
  end
  unlet cc nn
end

* --- a parameter that is no array, beside them -----------------------------------
let c = 1
let c = abs(@ms[im] - 3) + abs(@nsa[ii] - 2)
if c > 1e-12
  echo "ERROR: @ms[im] and @nsa[ii] are not 3 and 2"
  quit 1
end

* --- behind alter and altermod ---------------------------------------------------
alter nsa k = [ 7 8 ]
altermod ms c = [ 4 3 2 1 ]
let kk = @nsa[k]
let cc = @ms[c]
let c = 1
let c = abs(length(kk) - 2) + abs(kk[0] - 7) + abs(kk[1] - 8)
if c > 1e-12
  echo "ERROR: @nsa[k] is not the 7 8 that alter gave"
  print kk
  quit 1
end
let c = 1
let c = abs(length(cc) - 4) + abs(cc[0] - 4) + abs(cc[1] - 3) + abs(cc[2] - 2) + abs(cc[3] - 1)
if c > 1e-12
  echo "ERROR: @ms[c] is not the 4 3 2 1 that altermod gave"
  print cc
  quit 1
end

* --- show and showmod ------------------------------------------------------------
echo "MARK show nsa : k"
show nsa : k
echo "MARK showmod nsa : c"
showmod nsa : c
echo "MARK showmod nsa : n"
showmod nsa : n
echo "MARK show nsa"
show nsa
echo "MARK showmod nsa"
showmod nsa
echo "MARK show all"
show all
echo "MARK showmod all"
showmod all
echo "MARK listed"

* --- the module still has the values ---------------------------------------------
let ran = 0
tran 1u 2u
let ran = length(tran1.time)
if ran < 2
  echo "ERROR: the transient behind the questions did not run"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(ska) - 87))
if c > 1e-9
  echo "ERROR: k of the module is not 7 8 behind the questions: v(ska) differs from 87 V by $&c"
  quit 1
end
let c = 1
let c = vecmax(abs(tran1.v(sca) - 1234))
if c > 1e-9
  echo "ERROR: c of the module is not 4 3 2 1 behind the questions: v(sca) differs from 1234 V by $&c"
  quit 1
end

echo "INFO: the arrays of a model and of an instance were read back three times each, behind alter and altermod, and listed by show and showmod"
quit 0
