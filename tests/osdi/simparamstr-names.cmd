* $simparam$str("module"), ("instance") and ("path"): the module of the
* descriptor and the name ngspice has for the instance, for each instance
* its own, also where the module keeps the string
*
* simstr_hs.osdi is simstr.va compiled with hidden state (openvaf-r -s).
* The head of simstr.va says what the outputs of its modules are. In
* simparamstr-names.cir every instance has the name that ngspice has for
* it in the parameter iname: n1 and nk1 at the top level, n.x1.n1 and
* n.x1.nk1 for the two inside the subcircuit X1, which is how 'show'
* names them, and n3. n1 and n.x1.n1 are of one model card, so one
* module is asked by two instances in every load.
*
*   own  7 for an instance of simstr: its module is "simstr", and both
*        instance and path are iname. ngspice has one name for an
*        instance, and path is that name.
*   req  3: the string asked for by a name that is a string parameter,
*        and the one asked for by a name that is a string variable, are
*        what they are when the name is written out. n1 asks for
*        "instance" both ways, n.x1.n1 for "path", n3 for "module".
*   par  31: the default of a parameter is computed when the circuit is
*        set up. For the instance parameter pinst that is "instance" and
*        gives iname (1). No analysis runs then: the defaults that are
*        "analysis_type" and "analysis_name" are empty strings (2, 4).
*        A model is set up for no instance: the defaults of two
*        parameters of the model that are "instance" and "path" are
*        empty strings (8, 16), on the first model card of the module
*        and on the second, which is set up behind the instances of
*        the first.
*   kin  1 for an instance of simkeep, which stores the string "instance"
*        in a variable while the first point of the analysis is solved
*        and compares that with iname in every evaluation. The module
*        does not copy the string, it keeps the pointer: at every later
*        timepoint of the transient the output is what the simulator
*        left behind that pointer.
*   kty  the analysis_type that simkeep stored the same way: 1 in the
*        operating point analysis, 4 at every timepoint of the transient,
*        whose first point is solved as an operating point and is a point
*        of the transient all the same.
*   kpa  3 for an instance of simkeep: 1 and 2 for the defaults of an
*        instance parameter and of a parameter of the model that are
*        "analysis_type" and "analysis_name". A module that keeps
*        variables is set up again when an analysis starts, so simkeep
*        is set up while an analysis runs, where simstr is set up once,
*        before the first one. The defaults are empty strings in both: a
*        default does not hang on whether a module keeps a variable.
*
* simparamstr-names.absent holds that no instance is told another name
* than its own in any evaluation: simstr prints a line where it is.
*
* On a ngspice that hands a module no strings the model ends the first
* analysis: "unknown $simparam_str" and the name.
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks.

set prompt = ""
set num_threads = 1
osdi simstr_hs.osdi
let c = 1
let d = 1

source simparamstr-names.cir

* --- the operating point analysis
set before = "$curplot"
op
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the operating point analysis left no plot"
  quit 1
end
foreach k 1 2 3
  let const.c = 1
  let const.c = abs(v(own{$k}) - 7)
  if not (const.c < 1e-9)
    print v(own{$k})
    echo "ERROR: op, instance $k: expected v(own$k) = 7: 1 for the module, 2 for the instance and 4 for the path (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(req{$k}) - 3)
  if not (const.c < 1e-9)
    print v(req{$k})
    echo "ERROR: op, instance $k: expected v(req$k) = 3: 1 for the string named by a parameter and 2 for the one named by a variable (off by $&const.c)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(par{$k}) - 31)
  if not (const.c < 1e-9)
    print v(par{$k})
    echo "ERROR: op, instance $k: expected v(par$k) = 31: 1 for the default that is the instance, 2 and 4 for the defaults that are the type and the name of an analysis and are empty, 8 and 16 for the defaults of the model that are the instance and the path and are empty (off by $&const.c)"
    quit 1
  end
end
foreach k 1 2
  let const.c = 1
  let const.c = abs(v(kin{$k}) - 1)
  let const.d = 1
  let const.d = abs(v(kty{$k}) - 1)
  if not (const.c + const.d < 1e-9)
    print v(kin{$k}) v(kty{$k})
    echo "ERROR: op, instance $k of simkeep: expected v(kin$k) = 1 (off by $&const.c) and v(kty$k) = 1, for op (off by $&const.d)"
    quit 1
  end
  let const.c = 1
  let const.c = abs(v(kpa{$k}) - 3)
  if not (const.c < 1e-9)
    print v(kpa{$k})
    echo "ERROR: op, instance $k of simkeep: expected v(kpa$k) = 3: 1 and 2 for the defaults that are the type and the name of an analysis and are empty, also in a module that is set up again when the analysis starts (off by $&const.c)"
    quit 1
  end
end

* --- the transient: every timepoint
set before = "$curplot"
tran 1u 20u
set same = 0
strcmp same "$curplot" "$before"
if $same eq 0
  echo "ERROR: the transient left no plot"
  quit 1
end
if not (length(time) > 10)
  echo "ERROR: the transient has ten timepoints or fewer"
  quit 1
end
foreach k 1 2 3
  let const.c = 1
  let const.c = vecmax(abs(v(own{$k}) - 7)) + vecmax(abs(v(req{$k}) - 3)) + vecmax(abs(v(par{$k}) - 31))
  if not (const.c < 1e-9)
    print v(own{$k}) v(req{$k}) v(par{$k})
    echo "ERROR: tran, instance $k: expected v(own$k) = 7, v(req$k) = 3 and v(par$k) = 31 at every timepoint (off by $&const.c)"
    quit 1
  end
end
foreach k 1 2
  let const.c = 1
  let const.c = vecmax(abs(v(kin{$k}) - 1))
  let const.d = 1
  let const.d = vecmax(abs(v(kty{$k}) - 4))
  if not (const.c + const.d < 1e-9)
    print v(kin{$k}) v(kty{$k})
    echo "ERROR: tran, instance $k of simkeep: expected v(kin$k) = 1 at every timepoint, for the name it kept (off by $&const.c), and v(kty$k) = 4, for tran (off by $&const.d)"
    quit 1
  end
  let const.c = 1
  let const.c = vecmax(abs(v(kpa{$k}) - 3))
  if not (const.c < 1e-9)
    print v(kpa{$k})
    echo "ERROR: tran, instance $k of simkeep: expected v(kpa$k) = 3 at every timepoint, for two defaults that are empty (off by $&const.c)"
    quit 1
  end
end

echo "INFO: module, instance and path were those of each instance, at the top level and inside a subcircuit, also by a name in a parameter or a variable, as a default of a parameter and in a variable that is kept"
quit 0
