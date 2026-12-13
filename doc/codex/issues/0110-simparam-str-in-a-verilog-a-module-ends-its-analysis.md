# Issue: `$simparam$str()` in a Verilog-A Module Ends Its Analysis: ngspice Hands a Module No Strings

## Status

Fixed 2026-12-13 on branch `ver_55`. Old: the empty list is in the
commit that brought the OSDI loader (`acfaf023b`, 2022-04-20). Reported
on 2026-12-13 from the work on the Verilog-A compiler.

## Summary

```verilog
module m(a);
    inout a;
    electrical a;
    real g;
    analog begin
        g = 1m;
        if ($simparam$str("analysis_type") == "tran")
            g = 2m;
        I(a) <+ g * V(a);
    end
endmodule
```

A module that calls `$simparam$str()` ended every analysis it was in,
whichever name it asked for. The module itself ends the call, with the
text of the compiler, which has no blank in front of the name and no
end of line:

| where the module asks | what ngspice printed | when |
| --- | --- | --- |
| in the analog block | `OSDI(fatal) nn: unknown $simparam_strno_such_string`, then "The operating point could not be simulated successfully", `doAnalyses: a Verilog-A module ended the analysis with $fatal`, `op simulation(s) aborted` | in the first evaluation of the instance |
| as the default of a parameter | `OSDI(fatal) ms3: unknown $simparam_strinstanceOSDI(fatal) ms3: unknown $simparam_strcwdOSDI(fatal) ms3: unknown $simparam_stranalysis_typeOSDI(fatal) ms3: unknown $simparam_stranalysis_nameOSDI(fatal) ms3: unknown $simparam_strinstanceOSDI(fatal) ms3: unknown $simparam_strpathError in model ms3`, `doAnalyses: a Verilog-A module ended the analysis with $fatal detected in routine "OSDI setup_model"` | when the circuit is set up, in front of every analysis |

The first row is `tests/osdi/simparamstr-unknown.cir` and the second
`tests/osdi/simparamstr-names.cir` on the build before the change. The
session went on in both.

The Verilog-AMS standard (2023, 9.15, the table of the string
parameters) names six strings that "shall be supported by
`$simparam$str`". ngspice now has them:

| name | what a module is given | whose choice |
| --- | --- | --- |
| `analysis_name` | the name ngspice gives the job that runs: "Operating Point", "DC transfer characteristic", "AC Analysis", "Transient Analysis", "Noise Analysis", "Transfer Function", "Pole-Zero Analysis", "Distortion Analysis", "Sensitivity Analysis", "STB Analysis", ... | ngspice's own: an analysis has no name that the user gives it, so every analysis of one kind has the same name |
| `analysis_type` | the name ngspice has for the analysis that the job is, in lower case: `op`, `dc`, `ac`, `tran`, `noise`, `tf`, `sens`, `pz`, `disto`, `pss`, `sp`, `stb` | ngspice's own words. An operating point analysis is `op`, not `dc`; a sweep is `dc` |
| `cwd` | the working directory of the process, as it was when the circuit was last set up | the directory ngspice was started in, unless the command `cd` was given: then the next analysis has the new one |
| `module` | the name of the module, from the descriptor of the compiled model | the standard's |
| `instance` | the name ngspice has for the instance, the one that `show` prints: `n1`, and `n.x1.n1` for N1 inside X1 | ngspice's own form of a name inside a subcircuit |
| `path` | the same as `instance` | ngspice's own: a circuit is flattened when it is read, and an instance has this one name |

Both analysis strings go by the job and not by the mode of a load: at
the operating point of a transient, and at the first point of an AC or
a noise analysis, the type is `tran`, `ac` and `noise`. The type and
the name were read in a run, from a module that prints both, in `op`,
`dc`, `ac`, `tran`, `noise`, `tf`, `sens` (dc and ac), `pz`, `disto`,
`stb`, `sp` ("SP Analysis") and `pss` ("Periodic Steady State
Analysis").

In the default of a parameter, which is computed when the circuit is
set up, `analysis_name` and `analysis_type` are empty strings, and
`instance` and `path` are empty in the default of a parameter of the
model (see Resolution).

A name that is none of the six ends the analysis as before, with the
message of the module.

## Impact

No module that asks the simulator for a string could be used: its
analysis was aborted, in the set-up or at the first load, with a
message that names neither the call nor a remedy. The compiler takes
one argument for `$simparam$str()` (a second one, a value for a string
that is missing, is refused: "invalid argument count: expected 1
arguments but found 2"), so a model could not guard against it.

A model that does not call `$simparam$str()` was not met and is as it
was.

## Root Cause

`get_simparams()` (`src/osdi/osdiload.c:286-304` at `f53ee23a1`) is
where the loader makes the `OsdiSimParas` that every call into a
compiled model is handed. Its list of the names of the strings was
`char *sim_params_str[1] = {NULL}` (`:281`), which is an empty list,
and the list of the values was `NULL` (`:302`). A compiled module looks
a name up in `names_str`, up to the entry that is `NULL`, and takes the
value at the same place of `vals_str`. With an empty list no name is
found, and the module ends the call.

The real-valued list beside it (`names`, `vals`: `gmin`, `tnom`,
`simulatorVersion`, ...) was filled and worked.

## Acceptance Criteria

1. Each of the six names gives the value of the table, in an operating
   point analysis, a DC sweep, an AC analysis, a transient and a noise
   analysis that follow each other in one session, and again when they
   are run once more, with Sparse and with KLU.
2. Every instance is told its own name: at the top level and inside a
   subcircuit, two instances of one model card in one run, and twelve
   instances of one module that are evaluated by three threads.
3. A pointer that a module was handed stays good, with the same text
   behind it, for as long as the circuit is there: a module keeps the
   pointer and not a copy, in a variable or in a parameter.
4. The default of a parameter is the same whichever set-up computed it.
   In the default of a parameter of the model, `instance` and `path`
   are empty on every model card of a module, also on one that is set
   up behind the instances of another card.
5. The working directory is read once in a set-up of a circuit. No
   evaluation makes a system call, allocates or copies a string for
   it.
6. A string that ngspice does not have ends the analysis of the module
   that asks, and ngspice solves the next circuit.
7. What `$simparam()` returns, `src/osdi/osdi.h`, the 41 compiled
   models that were in `tests/osdi` and every reference output of the
   suite are as they were.

## Resolution

`sim_params_str[]` in `src/osdi/osdiload.c` has the six names, in the
order of an `enum` in `src/osdi/osdidefs.h` (`OSDI_STR_ANALYSIS_NAME`
... `OSDI_NUM_STR`), and ends with `NULL`. `get_simparams()` takes
three more arguments: the registry entry of the module, whether an
analysis runs and evaluates the module, and an array of
`OSDI_NUM_STR` pointers that belongs to its caller and becomes
`vals_str`. `OsdiSimParas` has the four members it had.

**Who calls, and what each passes.**

| caller | what it hands to | analysis strings | the array |
| --- | --- | --- | --- |
| `OSDIload()`, through `osdi_sim_info()` (`osdiload.c`) | `eval` of every instance | those of `CKTcurJob` | on its stack; a copy for each thread where the instances are divided among threads |
| `occur()`, through `osdi_sim_info()` (`osdievent.c`) | the evaluation of one instance at an event | those of `CKTcurJob` | on its stack |
| `accept_hidden_state()` and `osdi_accept_instance()`, through `accept_info()` (`osdiaccept.c`) | `accept` | those of `CKTcurJob` | on their stack |
| `OSDIsetup()` (`osdisetup.c`) | `setup_model`, `setup_instance` | empty | on its stack |
| `setup_again()` (`osdisetup.c`), which is `OSDItemp()`, `OSDIanalysisStart()` and `OSDIsweepStart()` | `setup_model`, `setup_instance` | empty | on its stack |

`OSDInoise()` hands a model no `OsdiSimParas` (`load_noise` takes the
instance, the model, the frequency and the densities), and neither do
the AC and the pole-zero load. A noise analysis evaluates its modules
in the loads of its operating point, where the type is `noise`.

**The name of the instance.** `osdi_simparams_inst()`
(`osdidefs.h`) writes the name of the instance that is called next
into the two places of the array, `instance` and `path`, or the empty
string for `setup_model`. `osdi_eval()`, `accept_instance()` and the
two set-ups call it in front of each call into the model. That is what
an evaluation costs now: two stores of a pointer for each instance,
where there was nothing. For each module and load there are six stores
more, one comparison of the name of the job with the text kept of the
last one (about twenty characters) and one of its number.

**Threads.** `OSDIload()` divides the instances of a module among
threads (`#pragma omp parallel`). Each thread has its own copy of the
array and of the two `OsdiSimInfo` that point to it (80 bytes each),
made when the region starts; with one array for all, a thread would
write a name while the module of another reads one.

**Whose the strings are.** A compiled module does not copy a string:
it keeps the pointer it read, in the instance for a variable, in the
model for a parameter. So the text behind a pointer that was handed
out never changes and stays for as long as the circuit does.

| string | whose memory | how long it is there |
| --- | --- | --- |
| `module` | `OsdiDescriptor.name`, in the object file of the compiled model | the file stays mapped until ngspice ends |
| `instance`, `path` | `GENname` of the instance, an entry of the symbol table of the circuit | until the circuit is removed: the table is freed behind the devices |
| `analysis_name` | a copy, kept once for each different name (`keep_text()` in `osdiload.c`) | until ngspice ends |
| `analysis_type` | a copy, kept once for each different type | until ngspice ends |
| `cwd` | a copy, kept once for each different directory | until ngspice ends |

`JOBname` itself is not handed out. The jobs of an analysis command
are freed when the next analysis command is given (`if_run()`), while
the circuit and its models stay, and a job that `snload` reads has its
name on the heap. The kept copies are a handful of names and types and
one text for each directory in which a circuit was set up; nothing is
added by an evaluation or by an analysis whose texts are there. They
are never freed, also not by `ngSpice_Reset()` of the shared library:
a pointer may be in a model of a circuit that is still there.

**The working directory.** `OSDIsetup()` reads it, once in a set-up of
a circuit: the first OSDI module that `CKTsetup()` comes to calls
`osdi_simparams_cwd()`, which asks `getcwd()` and keeps the text. Every
module is told that text until a circuit is set up again. A transient
that is resumed behind `cd` is not set up again and has the directory
it began in; the next analysis command sets the circuit up and has the
new one. A sensitivity analysis sets a device up again for each
parameter it perturbs, and the directory is read again where that
device is of the first module of the circuit: in a set-up, never in a
load.

**The set-up.** `setup_model` and `setup_instance` compute the defaults
of parameters, and a default that is `$simparam$str(...)` is read
there. Three kinds of set-up call them:

- the one that `CKTdoJob()` makes for the analyses of a run, where
  `CKTcurJob` is `NULL`: no job runs;
- one that an analysis makes for itself. `OSDIanalysisStart()` and
  `OSDIsweepStart()` set a module up again when an analysis or a sweep
  starts, but only a module that keeps variables; a sensitivity
  analysis sets the whole circuit up again, and the device of each
  parameter it perturbs once more (`cktsens.c`). A job runs in these.
  A pole-zero analysis is not among them: it gives every instance a
  new matrix (`OSDIpzSetup()`) and calls neither function;
- a temperature update (`OSDItemp()`). Behind `altermod`, or where a
  parameter depends on `temper`, `CKTcurJob` is the job of an analysis
  that is over, and it can be one that `if_run()` has freed:
  `CKTdoJob()` updates such parameters before it clears the pointer.

`analysis_name` and `analysis_type` are empty in all three. With the
strings of the job in the second kind, the same default would be
"tran" in a module that keeps a variable and empty in one that keeps
none, and it would hang on which set-up came last; in the third the
job cannot be relied on. The compiler says the same of such a default
(warning L015: "call to $simparam in a constant is evaluated before the
simulation"). `instance` and `path` are the instance's in
`setup_instance` and empty in `setup_model`, which has no instance. A
default of an instance parameter is computed in both, and the value of
`setup_instance` is the one the instance has.

Decided against:

- A list in a global, as the real-valued one is. Two threads cannot
  write the name of their instance into one list.
- A list in the data of every instance, filled in the set-up. It costs
  six pointers for each instance of every model, also of one that
  never asks, and the analysis strings would have to be written into
  all of them when a job starts.
- `JOBname` as `analysis_name`, without a copy: see above.
- `getcwd()` in `get_simparams()`. It is a system call and an
  allocation for each module in every load.
- Freeing the kept texts with a circuit. They are shared by all
  circuits; a list for each circuit would need a place in
  `CKTcircuit`, for a few hundred bytes in a session.
- The strings of the job in a set-up that an analysis makes: see "The
  set-up".

Tests, all in `tests/osdi`, with the modules of `simstr.va`
(`simstr_hs.osdi` built with `-s`, `simstr_compact.osdi` without; the
README there has the compiler, the commands and what the tests need of
the files). On the build before the change each of the first four ends
at its first analysis with the line of the second row of the table in
the Summary and "left no plot"; the fifth sees the message it expects
and then fails at its second circuit the same way.

- `simparamstr-analyses.cmd`: `analysis_type` and `analysis_name` in
  `op`, `dc`, `ac`, `tran` and `noise`, one after the other and then
  once more, at every point, with Sparse and with KLU. With the texts
  of the first job kept for every later one (built for this and taken
  out again) it fails: "sparse, round 1, dc: expected v(typ) and
  v(nam) twice v(drive) at each of three points ... (off by 4)".
- `simparamstr-names.cmd`: `module`, `instance` and `path` for five
  instances, two of them inside a subcircuit and two of one model
  card; a name that is a parameter and one that is a variable; the
  defaults of parameters; a string that a module with hidden state
  stored at the first point of an analysis, read at every later
  timepoint. With one name for every instance it fails: "op, instance
  1: expected v(own1) = 7 ... (off by 6)". With the strings of the job
  in the set-up that an analysis makes: "op, instance 1 of simkeep:
  expected v(kpa1) = 3 ... (off by 3)". The deck has two model cards
  of `simstr`, and the defaults of two parameters of the model are
  `instance` and `path`. With the name of the last instance left in
  the list when the next model card is set up in a temperature update
  (the line of `setup_again()` that empties the two, taken out for
  this and put back) it fails: "op, instance 1: expected v(par1) = 31
  ... (off by 24)". The same line of `OSDIsetup()` can be taken out
  alone with the test still passing: a temperature update follows
  every set-up and computes the defaults of the model again, so
  nothing that a module can show hangs on that one.
- `simparamstr-cwd.cmd`: the directory of the test, in an evaluation
  and as the default of a parameter; a transient that is stopped,
  resumed behind `cd /` and still has the first directory; the next
  analysis, which has the other one. With the directory read in every
  call it fails: "2: expected v(dir) = 3 at every timepoint of a
  transient that was resumed after 'cd /' ... (off by 1)".
- `simparamstr-threads.cmd`: twelve instances of each of two modules,
  on one thread and on three (`osdi_threads_from = 2`), and the number
  of threads of the process is counted. With one list for all threads
  it fails in the run with three threads, in four runs out of four:
  "run 2: expected v(own) = 84 at every timepoint ... (off by 12)",
  and by 20, 18 and 18. With one name for every instance it fails in
  the first run: "(off by 66)". Without `osdi_threads_from` the count
  fails: "the instances were not evaluated by three threads".
- `simparamstr-unknown.cmd`: the module `simnone` asks for
  "no_such_string"; the three lines of the first row of the table in
  the Summary are expected, the analysis has no values, and the next
  circuit is solved in the same session.

Under valgrind, three analyses on `simparamstr-names.cir` have nothing
lost indirectly or possibly and no invalid read or write; 52 bytes in
9 blocks are definitely lost, the same with nine analyses and the same
on the build before the change, where the analyses end in the set-up.
They are the texts of the string parameters on the nine instance lines
(`0090`, at its end). `tests/osdi/README` has the numbers.

Not run for this change: a build with `--disable-osdi`, a build
without OpenMP, and the shared library build.

## Also Met, Not Changed

- The message of the module, "unknown $simparam_str" and the name, has
  no blank in front of the name and no end of line. It is the text of
  the compiler. Where several defaults are missing they stand on one
  line with the loader's "Error in model" behind them.
- The compiler (commit `fcfa7469` of the fork) takes one argument for
  `$simparam$str()`. The form with a second argument, which a module
  could use for a string that a simulator may not have, is refused, so
  what such a form gives on ngspice was not tested.
- The compiler warns of a default that is `analysis_type` or
  `analysis_name` (L015) and not of one that is `instance`, `path` or
  `cwd`, which are computed in the set-up as well.
- A string that a module stored in one analysis cannot be read by it
  in another one: the variables of a module start over when an
  analysis starts (`OSDIanalysisStart()`), a set-up gives the empty
  string, and a transient that is stopped is lost when another circuit
  is run ("losing old state for circuit"). So "a kept `analysis_type`
  still says the analysis it was read in after another analysis has
  run" has no test. The pointer would be good: these texts are never
  freed. What is held is a type that is kept through a whole
  transient, from its operating point on.
- The real-valued list is one global array that every call of
  `get_simparams()` writes again, and the call converts
  `PACKAGE_VERSION` with `strtod()` each time. Both are as they were:
  the function is not called from the threads of a load.
- Read in the code, not run: `CKTcurJob` keeps pointing to the job of
  the last analysis command when `if_run()` deletes the task of that
  command for the next one, and `CKTdoJob()` clears the pointer only
  behind `inp_evaluate_temper()`. Where a parameter of a model depends
  on `temper`, that function sets it through `altermod`, which runs
  the temperature step of every device when the time of the circuit
  is above 0, as it is behind a transient. Devices read
  `CKTcurJob->JOBtype` in that step (`restemp.c:42`, `indtemp.c:41`,
  `asrctemp.c:30`, `b3temp.c:655`, the BSIM4 files), from a job that
  has been freed by then. The OSDI loader does not read the job in a
  set-up. It would make an item of its own.
- The S-parameter analysis makes a noise job of its own whose name is
  `NULL` (`span.c:341`). A job without a name has the empty string for
  `analysis_name`; not run.
