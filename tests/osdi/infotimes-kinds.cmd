* the second plot of a transient with a list of times for Verilog-A modules of three kinds
*
* A transient with a list of times, infotimes=[...], keeps the values of
* the circuit and of its devices at each time that it reaches as one row
* of the plot 'Infotimes Snapshot' (doc/claude/specs/tran-infotimes.md,
* section 5.15). No part of the plot is written for a kind of module: a
* module is asked for its output variables as 'save' asks, and what it
* has inside is its own. With KLU and with Sparse:
*
* H. Hidden state. initstep-list.cir with isteplist_hs.osdi, compiled
*    with -s: n1 is ilist, which keeps nothing, and n2 is ilistk, whose
*    output pk is the largest input so far. Each has five output
*    variables, the gains of its outputs: gany and gtran are 2 in the
*    operating point of a transient, where @(initial_step) and
*    @(initial_step("tran")) run, and 1 at every time point behind it;
*    gac, gdc and gnoise are 1 throughout. The input goes from 0.3 V to
*    0.6 V in 1 us. The list is 0, 0.3 and 0.7 us:
*      - three rows, the first with the operating point, and ten values
*        of the two instances;
*      - gany and gtran are 2, 1 and 1 in them, the other gains 1; pk is
*        0.3, 0.39 and 0.51 V, and the output a2, gany times the input,
*        0.6, 0.39 and 0.51 V;
*      - each row has the numbers of the row of the run at that time for
*        pk, a2 and four of the gains, bit for bit.
*
* D. A delay. absdelay.cir with absdelay_compact.osdi: the output is the
*    input 1 ns before. The input is 1 V from 2 to 8 ns. The list is 1,
*    2.5, 3.5 and 9.5 ns, and the instance is named in infodevices: four
*    rows with the input at 0, 1, 1 and 0 V and the output at 0, 0, 1 and
*    0 V, each with the numbers of the row of the run; the module has no
*    output variable, so the plot has no value of a device, and the name
*    gets no warning.
*
* N. Noise sources. infotimes-kinds-noise.cir with negnoise_compact.osdi:
*    a resistor with three noise sources, which a transient does not look
*    at. The list is 3, 10 and 30 ns, the instance named: three rows with
*    the output at 0, 0.5 and 0 V, each with the numbers of the row of
*    the run; no value of a device and no warning.
*
* It fails on a ngspice that asks a device for its values at the first
* row alone, whose plot has the parameters of an instance too, or that
* warns of the name of an instance without a value.
*
* See transition-ramp.cmd for how this directory asserts.

set prompt = ""
set num_threads = 1
set norefvalue
osdi isteplist_hs.osdi
osdi absdelay_compact.osdi
osdi negnoise_compact.osdi

* defined with values that fail
let rows = -1
let nvals = -1
let off = 1
let hits = -1
let it = vector(4)
let ia = vector(4)
let ib = vector(4)
let ic = vector(4)
let id = vector(4)
let ie = vector(4)
let ig = vector(4)

foreach solver klu sparse

* --- H. hidden state
  source initstep-list.cir
  option $solver
  save all @n1[gany] @n1[gtran] @n2[gany] @n2[gtran]
  unset infotimes_plot
  set before = "$curplot"
  tran 0.1u 1u infotimes=[0 0.3u 0.7u]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: H, $solver: the transient with the list left no plot"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: H, $solver: the transient with the list leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  shell rm -f infotimes-kinds.tmp
  display > infotimes-kinds.tmp
  set c1 = "`grep -c '@n' infotimes-kinds.tmp`"
  let const.nvals = -1
  let const.nvals = $c1
  let const.rows = -1
  let const.rows = length(time)
  if not (const.rows eq 3 and const.nvals eq 10)
    display
    echo "ERROR: H, $solver: the second plot has $&const.rows rows and $&const.nvals values of the two instances, expected 3 and 10"
    quit 1
  end
  let const.off = 1
  let const.off = abs(time[0]) + abs(time[1] - 0.3u) + abs(time[2] - 0.7u) + abs(@n1[gany][0] - 2) + abs(@n1[gany][1] - 1) + abs(@n1[gany][2] - 1) + abs(@n1[gtran][0] - 2) + abs(@n1[gtran][1] - 1) + abs(@n1[gtran][2] - 1) + abs(@n2[gany][0] - 2) + abs(@n2[gany][1] - 1) + abs(@n2[gany][2] - 1) + abs(@n2[gtran][0] - 2) + abs(@n2[gtran][1] - 1) + abs(@n2[gtran][2] - 1) + vecmax(abs(@n1[gac] - 1)) + vecmax(abs(@n1[gdc] - 1)) + vecmax(abs(@n1[gnoise] - 1)) + vecmax(abs(@n2[gac] - 1)) + vecmax(abs(@n2[gdc] - 1)) + vecmax(abs(@n2[gnoise] - 1)) + abs(v(pk)[0] - 0.3) + abs(v(pk)[1] - 0.39) + abs(v(pk)[2] - 0.51) + abs(v(a2)[0] - 0.6) + abs(v(a2)[1] - 0.39) + abs(v(a2)[2] - 0.51)
  if not (const.off < 1e-9)
    print time @n1[gany] @n1[gtran] @n2[gany] @n2[gtran] v(pk) v(a2)
    echo "ERROR: H, $solver: the rows are expected at 0, 0.3 and 0.7 us, with gany and gtran of n1 and n2 at 2, 1 and 1, their other gains at 1, pk at 0.3, 0.39 and 0.51 V and a2 at 0.6, 0.39 and 0.51 V (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(pk)
  let const.ib = v(a2)
  let const.ic = @n1[gany]
  let const.id = @n1[gtran]
  let const.ie = @n2[gany]
  let const.ig = @n2[gtran]
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(pk) eq const.ia[$k]) * (v(a2) eq const.ib[$k]) * (@n1[gany] eq const.ic[$k]) * (@n1[gtran] eq const.id[$k]) * (@n2[gany] eq const.ie[$k]) * (@n2[gtran] eq const.ig[$k]))
  end
  if not (const.hits eq 3)
    echo "ERROR: H, $solver: $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for pk, a2 and gany and gtran of n1 and n2, expected 3"
    quit 1
  end

* --- D. a delay
  source absdelay.cir
  option $solver
  unset infotimes_plot
  set before = "$curplot"
  tran 0.1n 10n infotimes=[1n 2.5n 3.5n 9.5n] infodevices=[n1]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: D, $solver: the transient with the list left no plot"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: D, $solver: the transient with the list leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  shell rm -f infotimes-kinds.tmp
  display > infotimes-kinds.tmp
  set c1 = "`grep -c '@' infotimes-kinds.tmp`"
  let const.nvals = -1
  let const.nvals = $c1
  let const.rows = -1
  let const.rows = length(time)
  if not (const.rows eq 4 and const.nvals eq 0)
    display
    echo "ERROR: D, $solver: the second plot has $&const.rows rows and $&const.nvals values of devices, expected 4 and none"
    quit 1
  end
  let const.off = 1
  let const.off = abs(v(in)[0]) + abs(v(in)[1] - 1) + abs(v(in)[2] - 1) + abs(v(in)[3]) + abs(v(out)[0]) + abs(v(out)[1]) + abs(v(out)[2] - 1) + abs(v(out)[3])
  if not (const.off < 1e-6)
    print time v(in) v(out)
    echo "ERROR: D, $solver: the rows at 1, 2.5, 3.5 and 9.5 ns are expected with the input at 0, 1, 1 and 0 V and the output, 1 ns behind it, at 0, 0, 1 and 0 V (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(in)
  let const.ib = v(out)
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2 3
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(in) eq const.ia[$k]) * (v(out) eq const.ib[$k]))
  end
  if not (const.hits eq 4)
    echo "ERROR: D, $solver: $&const.hits of the 4 rows of the second plot have the numbers of a row of the run for in and out, expected 4"
    quit 1
  end

* --- N. noise sources
  source infotimes-kinds-noise.cir
  option $solver
  unset infotimes_plot
  set before = "$curplot"
  tran 1n 100n infotimes=[3n 10n 30n] infodevices=[n1]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: N, $solver: the transient with the list left no plot"
    quit 1
  end
  if $?infotimes_plot
    set tp = "$curplot"
  else
    echo "ERROR: N, $solver: the transient with the list leaves no variable infotimes_plot"
    quit 1
  end
  setplot $infotimes_plot
  shell rm -f infotimes-kinds.tmp
  display > infotimes-kinds.tmp
  set c1 = "`grep -c '@' infotimes-kinds.tmp`"
  let const.nvals = -1
  let const.nvals = $c1
  let const.rows = -1
  let const.rows = length(time)
  if not (const.rows eq 3 and const.nvals eq 0)
    display
    echo "ERROR: N, $solver: the second plot has $&const.rows rows and $&const.nvals values of devices, expected 3 and none"
    quit 1
  end
  let const.off = 1
  let const.off = abs(v(out)[0]) + abs(v(out)[1] - 0.5) + abs(v(out)[2])
  if not (const.off < 1e-9)
    print time v(in) v(out)
    echo "ERROR: N, $solver: the rows at 3, 10 and 30 ns are expected with the output at 0, 0.5 and 0 V (off by $&const.off together)"
    quit 1
  end
  let const.it = time
  let const.ia = v(in)
  let const.ib = v(out)
  setplot $tp
  let const.hits = 0
  foreach k 0 1 2
    let const.hits = const.hits + vecmax((time eq const.it[$k]) * (v(in) eq const.ia[$k]) * (v(out) eq const.ib[$k]))
  end
  if not (const.hits eq 3)
    echo "ERROR: N, $solver: $&const.hits of the 3 rows of the second plot have the numbers of a row of the run for in and out, expected 3"
    quit 1
  end

end

shell rm -f infotimes-kinds.tmp
echo "INFO: the plot of a list of times is sound for a module with hidden state, one with a delay and one with noise sources"
quit 0
