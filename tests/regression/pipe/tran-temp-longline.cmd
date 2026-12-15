* A 'tran' line that is longer than 512 characters
*
* A schedule of the temperature (doc/claude/specs/tran-temperature.md) is a
* list of pairs on the analysis, and makes a 'tran' line as long as its
* pairs are many. if_run() made the card of such a line in a buffer of 512
* characters: a longer line ended ngspice ('buffer overflow detected',
* exit status 134, on a build that checks its buffers). The card has the
* length of the line now, and the line is read as the .tran card of a deck
* is, which was never limited.
*
* tran-temp-resume.cir has v = temper at t. The line below has 80 pairs
* and 836 characters: pair k stands at k times 10 us and has 27 + k/2
* degrees, the last one 67 degrees at 0.8 ms.
*
* For Sparse and for KLU: the run goes to its end at 1 ms; a row stands at
* the time of each pair; and t has 27 degrees up to and at 10 us, then the
* value of each pair behind its time up to and at the time of the next,
* and 67 degrees from 0.8 ms on.
*
* The checks are counted and not fail-fast.

set prompt = ""
set num_threads = 1
let fails = 0

* --- what the checks read, with values that fail
let tlast = -1
let dist = 1
let err = 1

foreach solver sparse klu
  source tran-temp-resume.cir
  option $solver
  set before = "$curplot"
  tran 10u 1m param=temp param_vec=[0.01m 27.5 0.02m 28 0.03m 28.5 0.04m 29 0.05m 29.5 0.06m 30 0.07m 30.5 0.08m 31 0.09m 31.5 0.10m 32 0.11m 32.5 0.12m 33 0.13m 33.5 0.14m 34 0.15m 34.5 0.16m 35 0.17m 35.5 0.18m 36 0.19m 36.5 0.20m 37 0.21m 37.5 0.22m 38 0.23m 38.5 0.24m 39 0.25m 39.5 0.26m 40 0.27m 40.5 0.28m 41 0.29m 41.5 0.30m 42 0.31m 42.5 0.32m 43 0.33m 43.5 0.34m 44 0.35m 44.5 0.36m 45 0.37m 45.5 0.38m 46 0.39m 46.5 0.40m 47 0.41m 47.5 0.42m 48 0.43m 48.5 0.44m 49 0.45m 49.5 0.46m 50 0.47m 50.5 0.48m 51 0.49m 51.5 0.50m 52 0.51m 52.5 0.52m 53 0.53m 53.5 0.54m 54 0.55m 54.5 0.56m 55 0.57m 55.5 0.58m 56 0.59m 56.5 0.60m 57 0.61m 57.5 0.62m 58 0.63m 58.5 0.64m 59 0.65m 59.5 0.66m 60 0.67m 60.5 0.68m 61 0.69m 61.5 0.70m 62 0.71m 62.5 0.72m 63 0.73m 63.5 0.74m 64 0.75m 64.5 0.76m 65 0.77m 65.5 0.78m 66 0.79m 66.5 0.80m 67]
  set same = 0
  strcmp same "$curplot" "$before"
  if $same eq 0
    echo "ERROR: $solver: the line with 80 pairs left no plot"
    let const.fails = const.fails + 1
  else
    let const.tlast = -1
    let const.tlast = time[length(time) - 1]
    if not (abs(const.tlast - 1m) < 1e-12)
      echo "ERROR: $solver: the run ends at $&const.tlast s, expected 1 ms"
      let const.fails = const.fails + 1
    else
      echo "$solver: the line with 80 pairs runs to its end at 1 ms"
    end
    let const.dist = 0
    let k = 1
    while k < 80.5
      let const.dist = const.dist + vecmin(abs(time - k*10u))
      let k = k + 1
    end
    if not (const.dist < 1e-13)
      echo "ERROR: $solver: the rows next to the 80 pairs are $&const.dist s from them together, expected a row at each"
      let const.fails = const.fails + 1
    else
      echo "$solver: a row stands at each of the 80 pairs"
    end
* the pairs whose time lies before the row: none up to 10 us, 80 from 0.8 ms on
    let n = floor((time - 1e-10)/10u)
    let m1 = n ge 0
    let m2 = n lt 80
    let stair = 27 + 0.5*(n*m1*m2 + 80*(1 - m2))
    let const.err = 1
    let const.err = vecmax(abs(v(t) - stair))
    if not (const.err < 1e-9)
      echo "ERROR: $solver: t is off by $&const.err from the stair of the 80 pairs, 27 degrees up to 10 us and half a degree more behind each pair"
      let const.fails = const.fails + 1
    else
      echo "$solver: t has the value of each pair behind its time"
    end
  end
  remcirc
  destroy all
end

if const.fails eq 0
  echo "tran-temp-longline: all checks passed"
  quit 0
else
  echo "ERROR: tran-temp-longline: $&const.fails checks failed"
  quit 1
end
