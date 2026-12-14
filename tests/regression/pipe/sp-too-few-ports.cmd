* An S-parameter analysis of a circuit with fewer than two RF ports ends
* with an error, and ngspice goes on
*
* The analysis needs two RF ports, voltage sources with a portnum. On a
* circuit with none or with one, SPan() in src/spicelib/analysis/span.c
* said so, "No RF Port is present" or "Only one RF Port is found", and
* then ended the process with exit status 1: the command behind 'sp' was
* never run, and a session with other circuits and plots in it was lost.
*
* It returns an error now, as an analysis does that cannot find what it
* was given: the command ends with "sp simulation(s) aborted", leaves no
* plot, and the next command runs.
*
*   sp-too-few-ports-none.cir  no RF port
*   sp-too-few-ports-one.cir   one RF port
*
* Each circuit is run with Sparse and with KLU. What the command writes
* for the user goes into a file, spp_msg.txt, and is read back: it has
* one line "sp simulation(s) aborted" and one line that begins with
* "doAnalyses:". (The message of SPan() itself is written to the standard
* error of the process and is not in the file.) $sim_status is 1 behind
* the refused command, which is what a script asks before it goes on,
* and 0 again behind the operating point that follows.
*
* The analysis has allocated and switched nothing when it returns, so the
* circuit is as usable as it was: an operating point and an ac analysis
* behind the refused 'sp' have the values that they have in a session
* without it.
*
* It fails on a ngspice whose SPan() ends the process: the driver sees
* the exit status 1 at the first 'sp', and none of the lines below it is
* run.
*
* Every check is fail-fast with 'quit 1'. That an analysis left a plot of
* its own, or none where none is wanted, is checked before a value is
* read, and the plots are kept by name. The rows are judged one by one, 1
* for a row that is near, and the smallest of these must be 1. Each
* number that a check reads is seeded with a value that fails, and each
* check passes on a comparison that a number which is none does not pass.

set prompt = ""
set num_threads = 1
let c = 0
let rows = -1
let naborted = -1
let nline = -1
let rounds = 0

foreach solver sparse klu
  foreach ports none one
* without the S-parameter analysis
    source sp-too-few-ports-{$ports}.cir
    option $solver
    set before = "$curplot"
    op
    set same = 0
    strcmp same "$curplot" "$before"
    if $same eq 0
      echo "ERROR: $solver, $ports: the operating point without an sp left no plot"
      quit 1
    end
    set op_alone = "$curplot"
    ac dec 1 1k 100k
    set same = 0
    strcmp same "$curplot" "$op_alone"
    if $same eq 0
      echo "ERROR: $solver, $ports: the ac analysis without an sp left no plot"
      quit 1
    end
    set ac_alone = "$curplot"
    remcirc

* the S-parameter analysis is refused
    source sp-too-few-ports-{$ports}.cir
    option $solver
    shell rm -f spp_msg.txt
    sp lin 1 1k 1k >& spp_msg.txt
    set same = 1
    strcmp same "$curplot" "$ac_alone"
    if $same ne 0
      echo "ERROR: $solver, $ports: the sp left a plot, $curplot, on a circuit with fewer than two RF ports"
      quit 1
    end
    let const.naborted = 0
    let const.nline = 0
    set n1 = 1
    fopen f1 spp_msg.txt r
    while $n1 >= 0
      set ln = "none"
      fread ln $f1 n1
      if $n1 >= 0
        strstr pos "$ln" "sp simulation(s) aborted"
        if $pos >= 0
          let const.naborted = const.naborted + 1
        end
        strstr pos "$ln" "doAnalyses:"
        if $pos >= 0
          let const.nline = const.nline + 1
        end
      end
    end
    fclose $f1
    if not (abs(const.naborted - 1) < 0.1)
      echo "ERROR: $solver, $ports: $&const.naborted lines 'sp simulation(s) aborted' behind the refused sp, expected 1"
      quit 1
    end
    if not (abs(const.nline - 1) < 0.1)
      echo "ERROR: $solver, $ports: $&const.nline lines that begin with doAnalyses: behind the refused sp, expected 1"
      quit 1
    end
    if $sim_status ne 1
      echo "ERROR: $solver, $ports: sim_status is $sim_status behind the refused sp, expected 1"
      quit 1
    end

* an operating point and an ac analysis behind it
    op
    set same = 0
    strcmp same "$curplot" "$ac_alone"
    if $same eq 0
      echo "ERROR: $solver, $ports: the operating point behind the refused sp left no plot"
      quit 1
    end
    if $sim_status ne 0
      echo "ERROR: $solver, $ports: sim_status is $sim_status behind the operating point that follows the refused sp, expected 0"
      quit 1
    end
    set op_behind = "$curplot"
    ac dec 1 1k 100k
    set same = 0
    strcmp same "$curplot" "$op_behind"
    if $same eq 0
      echo "ERROR: $solver, $ports: the ac analysis behind the refused sp left no plot"
      quit 1
    end
    set ac_behind = "$curplot"
    remcirc

    foreach n a b vin#branch
      let const.rows = -1
      let const.rows = length({$op_behind}.$n) - length({$op_alone}.$n)
      if not (abs(const.rows) < 0.5)
        echo "ERROR: $solver, $ports, operating point: $n has not as many rows behind the refused sp as without it"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$op_behind}.$n - {$op_alone}.$n) / (abs({$op_alone}.$n) + 1e-30)) lt 1e-12)
      if not (0.5 < const.c)
        print {$op_alone}.$n {$op_behind}.$n
        echo "ERROR: $solver, $ports, operating point: $n behind the refused sp is not within 1e-12 of what it is without it"
        quit 1
      end
    end
    foreach n frequency a b vin#branch
      let const.rows = -1
      let const.rows = length({$ac_behind}.$n) - length({$ac_alone}.$n)
      if not (abs(const.rows) < 0.5)
        echo "ERROR: $solver, $ports, ac: $n has not as many rows behind the refused sp as without it"
        quit 1
      end
      let const.c = 0
      let const.c = vecmin((abs({$ac_behind}.$n - {$ac_alone}.$n) / (abs({$ac_alone}.$n) + 1e-30)) lt 1e-12)
      if not (0.5 < const.c)
        print {$ac_alone}.$n {$ac_behind}.$n
        echo "ERROR: $solver, $ports, ac: $n behind the refused sp is not within 1e-12 of what it is without it in every row"
        quit 1
      end
    end
    let const.rounds = const.rounds + 1
  end
end

shell rm -f spp_msg.txt

* the rounds are counted: a loop that was left early fails here
if not (abs(const.rounds - 4) < 0.5)
  echo "ERROR: $&const.rounds of the 4 rounds (two solvers, no port and one port) came to their end"
  quit 1
end

echo "INFO: an sp on a circuit with no RF port or with one ends with 'sp simulation(s) aborted' and leaves no plot, with Sparse and with KLU; an operating point and an ac analysis behind it are what they are without it"
quit 0
