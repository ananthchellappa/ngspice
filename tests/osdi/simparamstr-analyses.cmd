* $simparam$str("analysis_type") and $simparam$str("analysis_name") are
* those of the analysis that runs, in five analyses that follow each other
*
* simstr_compact.osdi is simstr.va compiled without '-s'. Its module
* simstr asks for both strings in every evaluation and numbers what it is
* given: 1 for "op" and "Operating Point", 2 for "dc" and "DC transfer
* characteristic", 3 for "ac" and "AC Analysis", 4 for "tran" and
* "Transient Analysis", 5 for "noise" and "Noise Analysis", 0 for anything
* else. The type is the name ngspice has for the analysis, in lower case,
* and the name is the one it gives the job. The output typ carries the
* number of the type and nam that of the name, as a gain from drive: see
* the head of simstr.va.
*
* simparamstr-analyses.cir has one instance, 1 V and an AC source of 1 at
* drive. An operating point analysis, a DC sweep, an AC analysis, a
* transient and two noise analyses, one for each output, are run one after
* the other in one session, and then all of them once more: the strings
* are those of the job that runs, also where a job of that kind has run
* before. The whole is done with Sparse and with KLU.
*
* The strings go by the job and not by the mode of a load. The operating
* point of a transient is solved in the mode of an operating point, and so
* are the points of an AC and of a noise analysis that are solved first:
* there the type is "tran", "ac" and "noise". The first point of the
* transient is checked with the others, and the gain of an AC analysis is
* that of the evaluations of its operating point.
*
* On a ngspice that hands a module no strings the model ends the first
* analysis: "unknown $simparam_str" and the name, from the defaults of
* its parameters when the circuit is set up.
*
* See transition-ramp.cmd for how this directory asserts, and
* unconn-op.cmd for the checks: the plot of an analysis is a new one, the
* sum that a check compares is seeded with 1, and a sum that is not a
* number fails it.

set prompt = ""
set num_threads = 1
osdi simstr_compact.osdi
let c = 1

foreach solver sparse klu
  source simparamstr-analyses.cir
  option $solver

  foreach round 1 2
* --- the operating point analysis
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, round $round: the operating point analysis left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = abs(v(typ) - 1) + abs(v(nam) - 1)
    if not (const.c < 1e-9)
      print v(typ) v(nam)
      echo "ERROR: $solver, round $round, op: expected v(typ) = 1 and v(nam) = 1, for op and Operating Point (off by $&const.c)"
      quit 1
    end

* --- the DC sweep
    set before = "$curplot"
    dc vin 1 2 0.5
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, round $round: the DC sweep left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = vecmax(abs(v(typ) - 2 * v(drive))) + vecmax(abs(v(nam) - 2 * v(drive))) + abs(length(v(typ)) - 3)
    if not (const.c < 1e-9)
      print v(drive) v(typ) v(nam)
      echo "ERROR: $solver, round $round, dc: expected v(typ) and v(nam) twice v(drive) at each of three points, for dc and DC transfer characteristic (off by $&const.c)"
      quit 1
    end

* --- the AC analysis
    set before = "$curplot"
    ac dec 1 1k 10k
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, round $round: the AC analysis left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = vecmax(abs(v(typ) - 3)) + vecmax(abs(v(nam) - 3)) + abs(length(v(typ)) - 2)
    if not (const.c < 1e-9)
      print v(typ) v(nam)
      echo "ERROR: $solver, round $round, ac: expected v(typ) = 3 and v(nam) = 3 at each of two frequencies, for ac and AC Analysis (off by $&const.c)"
      quit 1
    end

* --- the transient, its first point with the others
    set before = "$curplot"
    tran 1u 5u
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, round $round: the transient left no plot"
      quit 1
    end
    let const.c = 1
    let const.c = vecmax(abs(v(typ) - 4)) + vecmax(abs(v(nam) - 4))
    if not (const.c < 1e-9)
      print v(typ) v(nam)
      echo "ERROR: $solver, round $round, tran: expected v(typ) = 4 and v(nam) = 4 at every timepoint, for tran and Transient Analysis (off by $&const.c)"
      quit 1
    end
    if not (length(v(typ)) > 4)
      echo "ERROR: $solver, round $round, tran: the transient has fewer than five timepoints"
      quit 1
    end

* --- the noise analysis: the gain from vin to an output is what divides
* --- the noise at the output into the noise at the input
    foreach out typ nam
      set before = "$curplot"
      noise v($out) vin lin 1 1k 1k
      set same = 0
      strcmp same "$curplot" "$before"
      if $same eq 0
        echo "ERROR: $solver, round $round: the noise analysis of $out left no plot"
        quit 1
      end
      let const.c = 1
      let const.c = abs(onoise_spectrum[0] / inoise_spectrum[0] - 5)
      if not (const.c < 1e-9)
        print onoise_spectrum inoise_spectrum
        echo "ERROR: $solver, round $round, noise: expected a gain of 5 from vin to $out, for noise and Noise Analysis (off by $&const.c)"
        quit 1
      end
    end
  end
  remcirc
end

echo "INFO: analysis_type and analysis_name were those of the analysis that ran: op, dc, ac, tran and noise, twice over, with Sparse and with KLU"
quit 0
