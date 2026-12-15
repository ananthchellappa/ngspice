* A tie beside a source of the module, in a library that has no node at
* the reference node for the current of that source: the tie is made
* with a branch of the loader, and nothing is said
*
* tiepar_cur.osdi is tiepar.va built with the compiler of this fork
* (README has it). tie-source.cmd has the same decks with the library of
* the release v24.0.2mob of OpenVAF-Reloaded, and what the two modules
* are. In this library
*   tie_par  has the pair of a and b alone. flow(a,b), the current of
*            the source beside the tie, is a node like any other, and
*            the tie has no current in the module: the loader makes its
*            own branch for it, tie:a:b#branch
*   tie_sw   has no pair: its branch has an equation with the tie on as
*            with the tie off, and its current, flow(br), is an unknown
*            in both
*
* tie-source-par0.cir, tie-source-par1.cir: 3 V at a and at b, and the
*   3 mA of the 1 kOhm at b are the 1 mA of the source, flow(a,b), and
*   2 mA in the tie. vc has nothing with sense = 0 and gives the 2 mA
*   that the module sends into c with sense = 1.
* tie-source-first.cir: two instances with sense = 1 in one circuit,
*   each with these values.
* tie-source-sw.cir: the values of tie-source.cmd.
* Each with KLU and with Sparse.
*
* tie-source-cur.absent holds that no instance is named in a warning or
* an error.
*
* The test fails on a loader that refuses a tie beside a source where the
* library has no current for the tie, or that leaves such a tie open.
*
* See transition-ramp.cmd for how this directory asserts, and
* collapse-ref.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi tiepar_cur.osdi
let c = 1
let d = 1

foreach solver klu sparse

* --- tie_par: the tie is the loader's, beside the source of the module
  foreach sense 0 1
    source tie-source-par{$sense}.cir
    option $solver
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: tie_par with sense = $sense, $solver: the operating point analysis left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(a) - 3) + abs(v(b) - 3)
    let const.d = 1
    let const.d = 1k * abs(i(va) + 3m) + 1k * abs(i(vc) + $sense * 2m) + 1k * abs("np{$sense}#flow(a,b)" - 1m) + 1k * abs(i(np{$sense}#tie:a:b) - 2m)
    if not (const.c + const.d < 1e-9)
      print all
      echo "ERROR: tie_par with sense = $sense, $solver: expected v(a) = v(b) = 3 (off by $&const.c), i(va) = -3m, i(vc) = -2m times sense, np{$sense}#flow(a,b) = 1m and i(np{$sense}#tie:a:b) = 2m (off by $&const.d mA)"
      quit 1
    end
    remcirc
  end

* --- two instances of tie_par in one circuit
  source tie-source-first.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: two instances of tie_par, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(b1) - 3) + abs(v(b2) - 3)
  let const.d = 1
  let const.d = 1k * abs(i(va1) + 3m) + 1k * abs(i(vc1) + 2m) + 1k * abs(i(nq1#tie:a:b) - 2m) + 1k * abs(i(va2) + 3m) + 1k * abs(i(vc2) + 2m) + 1k * abs(i(nq2#tie:a:b) - 2m)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: two instances of tie_par, $solver: expected v(b1) = v(b2) = 3 (off by $&const.c), i(va1) = i(va2) = -3m, i(vc1) = i(vc2) = -2m and 2m in each tie (off by $&const.d mA)"
    quit 1
  end
  remcirc

* --- tie_sw: a branch of the module with the tie on and off
  source tie-source-sw.cir
  option $solver
  set before = "$curplot"
  op
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: tie_sw, $solver: the operating point analysis left no plot"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(a1) - 3) + abs(v(b1) - 3) + abs(v(a0) - 3) + abs(v(b0) - 1.5)
  let const.d = 1
  let const.d = 1k * abs("ns1#flow(br)" - 3m) + 1k * abs(i(vc1) - 3m) + 1k * abs(i(va1) + 3m) + 1k * abs("ns0#flow(br)" - 1.5m) + 1k * abs(i(vc0) - 1.5m) + 1k * abs(i(va0) + 1.5m)
  if not (const.c + const.d < 1e-9)
    print all
    echo "ERROR: tie_sw, $solver: expected v(b1) = 3 with the tie and v(b0) = 1.5 without it (off by $&const.c), ns1#flow(br) = 3m and ns0#flow(br) = 1.5m, each as i(vc) and -i(va) of its instance (off by $&const.d mA)"
    quit 1
  end
  remcirc
end

echo "INFO: a tie beside a source of the module is made with a branch of the loader where the library has no node at the reference node for the current of the source, and a branch that is a tie or 1 kOhm is the module's, with KLU and with Sparse"
quit 0
