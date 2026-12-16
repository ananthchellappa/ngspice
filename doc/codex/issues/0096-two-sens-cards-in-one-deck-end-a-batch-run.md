# Issue: Two `.sens` Cards in One Deck End a Batch Run With a Signal

## Status

Open. Met on 2026-12-12 by the checker of the fix of issue 0092
(`f97a6ef69`), in a probe of its own, and run again by hand the same day
on the build of that commit and on the ngspice 45.2 of the system. Old:
the checker saw the same on the build of `730a62795`. No saved value of
a device is needed. Nothing is changed.

## Summary

A deck with two `.sens` cards, run in batch mode into a rawfile
(`ngspice -b -r <file>`), ends with

```
malloc(): unsorted double linked list corrupted
```

and the status 134, SIGABRT. The rawfile holds the plot of one of the
two analyses. Each card alone ends with the status 0.

```
* two sensitivity cards
v1 in 0 dc 1 ac 1
r1 in out 2k
r2 out 0 1k
c1 out 0 1n
.options num_threads=1 filetype=ascii
.sens v(out)
.sens v(out) ac dec 1 1k 10k
.end
```

Measured by hand with this circuit; "ac" is the second card above, "dc"
the first:

```
cards                      status   plots in the rawfile
dc, ac                     134      one sensitivity plot, 2 points
ac, dc                     134      one sensitivity plot, 1 point
dc, dc                     134      one sensitivity plot, 1 point
ac, ac                     134      one sensitivity plot, 2 points
dc alone                   0        one sensitivity plot, 1 point
ac alone                   0        one sensitivity plot, 2 points
dc, .ac dec 1 1k 10k       0        AC Analysis, then the sensitivity plot
dc, .op                    0        Operating Point, then the sensitivity plot
```

In the four runs that end with 134 the standard error has, before the
line of malloc, `Warning: source stepping failed`: the operating point
of the analysis that runs second does not converge by the normal route,
in a circuit of one source, two resistors and a capacitor. So the
circuit that the second analysis meets is not the one of the deck.

With two diodes in the circuit (the checker's deck) the pair "dc, ac"
ends with 134 as well, on this build and on the system's ngspice,
behind `Error: Transient op failed, timestep too small`. On this build
the pair "ac, dc" of that deck ends with the status 1 and
`doAnalyses: SENS:  Timestep too small; frequency = 0: trouble with
dn-instance d1`, without a signal, and one plot of 1 point in the file.

As commands in one session it was not seen: `sens v(out)`, `sens v(out)
ac dec 1 1k 10k` and `sens v(out)` again, with `ngspice -p`, give the
plots sens1, sens2 and sens3 and the status 0, on this build and on the
system's ngspice. Their values were not compared.

## Impact

- A deck that asks for the dc and the ac sensitivity with two cards
  cannot be run in batch mode: the run ends with a signal and the
  rawfile has one of the two plots.
- Not tried: a batch run without `-r`, more than two cards, the
  sensitivity of a current, and a `.sens` card with a `.tran` card
  behind it other than in issue 0095.
- Met on 2026-12-12 by the checker of issue 0100: a `.pss` card behind
  a `.sens` card, run with `run` in `ngspice -p`, in decks with
  Verilog-A instances (one without was not tried). valgrind reports
  reads and writes of storage that has been freed, on the build of
  `ef3eacbc6` as well. One deck ends with `free(): invalid pointer` and
  the status 134. Another ends with the status 0, behind
  `Warning: singular matrix` and `doAnalyses: pss failed`. So a status
  of 0 does not say that the analysis behind a `.sens` card met the
  circuit of the deck.

## Root Cause

Not looked into. It is not the cause of issue 0095, where a transient
that followed the `sens` command in one session ran with its sources at
zero. That cause went with the change of issue 0108 (`6512a04e9`), and
on the build of `81940aa97` the deck of the summary still ends with the
status 134, behind `Warning: source stepping failed` and the line of
malloc, with one sensitivity plot of 2 points in the rawfile (run on
2026-12-16). In both an analysis meets a circuit that a sensitivity
analysis has left; what is left here is not what that change puts
back.

## Acceptance Criteria

1. The cause is named before anything is changed.
2. A test in `tests/regression/exitstatus` runs a deck with a dc and an
   ac `.sens` card with `-r`: the status is 0 and the rawfile has both
   plots. If two such cards are to be refused instead, the test holds
   one message that says so and a status that is no signal.
3. The values of each of the two plots are those of the deck with that
   card alone.
4. The same for the cards in the other order and for two equal cards.
5. A deck with one `.sens` card, and one with a `.sens` card and an
   `.op` or `.ac` card, write what they wrote before.

## Resolution

None yet.
