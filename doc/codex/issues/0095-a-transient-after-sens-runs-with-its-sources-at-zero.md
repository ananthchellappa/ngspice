# Issue: A Transient After the `sens` Command Runs With Every Independent Source at Zero

## Status

Fixed 2026-12-13 on branch `ver_55`, by the change of `0108`
(`6512a04e9`), one day after it was met and before this issue was looked
into. Looked into on 2026-12-16 on the build of `81940aa97`: it is gone
there, the cause is the one that `0108` names for its first row, and a
test of its own now holds it. No code was changed for this issue.

Met on 2026-12-12 by the checker of `tests/osdi/analysis-values.cmd`,
in a probe of its own, and run again by hand the same day on the build of
`4424111c4`. Old: the checker saw the same on the build of `b438ff513` and
on the ngspice 45.2 of the system. No Verilog-A device is needed.

## Summary

In one session, a transient analysis that follows a `sens` command was
solved with every independent voltage source at 0 V, at every timepoint,
without a message. An `op` after it was right again, a second `tran` was
at 0 V again, and `reset` cured it (the last two from the checker's run).

Measured with a divider, `vs s 0 <source>`, `r1 s a 1k`, `r2 a 0 1k`, and
`tran 100n 300n`; the value is `v(s)` at the sixth timepoint:

```
source                           after `sens v(a)`   after `op`   after `sens v(a)`, now
dc 0.1 ac 1 pwl(0 0.3 1u 0.6)    0                   0.300144     0.300144
dc 0.1                           0                   0.1          0.1
dc 0.1 sin(0.3 0.1 1meg)         0                   0.300302     0.300302
```

An `op` behind the transient gives 0.1 V in all six runs. After the
`sens`, the "Initial Transient Solution" already had `s` at 0 (checker's
run).

In batch mode it was not seen: one deck with the cards `.sens v(a)` and
`.tran 100n 300n`, run with `-b`, has 0.3 V at time 0, on this build and
on the system's ngspice. The analyses of one task run in the order of
`analInfo[]` (`src/spicelib/analysis/analysis.c:38-61`), whatever the
order of the cards: ac, dc, op, tran, pz, tf, disto, noise, sens, pss,
sp, stb. The first entry of the table, `OPTinfo`, is the table of the
options and no analysis. So the transient of that deck ran before the
sensitivity analysis. Run on 2026-12-16 on the build of `81940aa97`: a
deck with the cards `.sens`, `.noise`, `.disto`, `.tf`, `.pz`, `.tran`,
`.op`, `.dc` and `.ac`, in that order, run with `-b -r`, wrote its
plots in the order ac, dc, op, tran, pz, tf, disto, noise, sens, and
`v(s)` is 0.3 V at time 0 of its transient. The places of pss, sp and
stb behind sens are read, not run.

## Impact

- A session, or a `.control` section, that runs `sens` and then `tran`
  got a transient of a circuit without its voltage sources, and nothing
  said so.
- `sens ... ac` in front did the same (run on 2026-12-16 on the system's
  ngspice 45.2, on a circuit that had run nothing before it).
- A current source kept its waveform in the transient: it has no
  parameter that makes it another kind of source.
- An operating point behind the `sens`, dc or ac, took 0 for a source of
  either kind that has a waveform and no dc value, where it had taken
  the waveform at time 0: `vwave n 0 sin(0.2 0.1 1meg)` read 0 V and not
  0.2 V, `iwave 0 n pwl(0 2m 1u 4m)` 0 A and not 2 mA (run the same day
  on that ngspice 45.2).

## Root Cause

`sens_sens()` (`src/spicelib/analysis/cktsens.c`) perturbs one parameter
of one device after the other: every parameter of the instance that can
be set and asked and is a real number, whether the deck gives it or not.
It sets the parameter through the routine of the device (`sens_setp()`,
now `cktsens.c:715`), loads the device, and sets the old value through
the same routine (`:780`). Before `6512a04e9` that was all it did to
take the change back. For a voltage source the routine is `VSRCparam()`
(`src/spicelib/devices/vsrc/vsrcpar.c`), and two things that it writes
are not undone by a second call with the old value:

- `here->VSRCfunctionType`. For `pwr` and for `freq`
  (`vsrcpar.c:362-379`) the routine sets it to `PORT`, in place of what
  the deck had made of the source: no waveform, `PWL` or `SINE`. In a
  transient `VSRCload()` goes by that variable
  (`vsrcload.c:91`), and for `PORT` it adds
  `VSRCVAmplitude * cos(...)` to a value that begins at 0
  (`vsrcload.c:36` and `:457-460`). The amplitude of a source that is
  no port is 0, so the source was 0 V at every timepoint, whatever its
  dc value and its waveform were. In an operating point and in a dc
  sweep `VSRCload()` takes the dc value first, where one is given
  (`vsrcload.c:75`), so these were right for a source with a dc value.
- `here->VSRCdcGiven`. For `dc` (`vsrcpar.c:46-49`) the routine notes
  the value as given. The old value of a source without a dc value is
  what the source answers when it is asked, 0, and from then on that 0
  was a dc value that is given: the same line `vsrcload.c:75` took it
  in an operating point and in a dc sweep, and no longer the waveform at
  time 0. `ISRCparam()` (`isrcpar.c:43-46`) and `ISRCload()`
  (`isrcload.c:47-48`) do the same for a current source.

The ac form of the command perturbs the same parameters. `reset` reads
the circuit anew, which is why it cured the session.

## Acceptance Criteria

1. The cause is named before anything is changed.
2. A test in `tests/regression` runs `sens` and then `tran` in one
   session and holds the source values of the transient, for a source
   with a DC value alone, with a pwl and with a sin waveform, and for a
   current source.
3. The same after `sens ... ac`.
4. The values of the `sens` analysis itself, of an `op` and of a second
   `sens` behind it are unchanged.

## Resolution

Nothing was changed in the code for this issue: `6512a04e9` had cured
it. Since that change `sens_sens()` copies the instance and its model
before a parameter is set and, behind the load, puts back every bit that
the two calls of the device's routine changed (`keep()`, `keep_note()`,
`keep_put_back()`, `cktsens.c:710-784`). The kind of the source and the
note that a dc value is given are such bits. `0108` has the whole of it,
and its test `sens-keep-tran.cmd` holds a transient behind the analysis
for one source with a dc value of 5 V.

On the build of `81940aa97` the three dividers of the summary have their
values in the transient behind `sens v(a)` and behind
`sens v(a) ac dec 1 1k 10k`, the last column of the table.

What this issue adds is `tests/regression/pipe/sens-keep-sources.cmd`
with the deck `sens-keep-sources.cir`: four voltage and four current
sources, of each kind one with a dc value alone, one with a dc value, an
ac value and a pwl waveform, one with a dc value and a sine waveform and
one with a waveform and no dc value. With Sparse and with KLU, on a
circuit that has run nothing before the first `sens`, for
`sens v(out)` and then for `sens v(out) ac dec 1 1k 10k`:

| what is run | what is held |
| --- | --- |
| the `sens` | the sensitivity to the dc value of the six sources that have one, or in the ac form to the ac value of the two that have one, and to the load, within 1e-4 of the derivative of v(out) |
| `tran 100n 300n` | each of the eight sources is within 1e-6 of what the deck says, in every row: the dc value, the pwl and the sine at the time of the row |
| `op` | the dc value, and the waveform at time 0 for a source without one |
| `dc vdc 0 0.2 0.1` | the same in three rows, and the swept value for vdc |
| `ac dec 1 1k 10k` | the ac value, 1 or 0, in two rows |
| the `sens` once more | as the first |

That holds criteria 2, 3 and 4. A source is held against the deck, not
against a run before the analysis.

The test is in `tests/regression/pipe` and not in `tests/regression/sens`:
the driver of that directory (`tests/bin/check.sh`) compares the output
behind a filter that takes out every line with "est" or "Error" in it,
the line that counts the failed tests among them, and does not look at
the exit status.

On the build of `81940aa97` the test passes. On the system's ngspice 45.2
(`/usr/bin/ngspice`, which sets the old value and nothing more) it ends
with exit status 1 and

```
ERROR: sparse: in tran behind sens v(out) dc, the source vdc is not within 1e-6 of its value in every row
```

with 0 for vdc in each of the 59 rows. With the transient taken out of
the test it ends there at "in op behind sens v(out) dc, the source vwave
is not within 1e-6 of its value in every row", 0 where 0.2 is expected,
and asked of the current sources alone at the same line for iwave, 0
where 2e-3 is expected. It was not run on a build of this fork from
before `6512a04e9`: there is none, and none was made for it.

`tests/regression/pipe` has 100 PASS and the one known FAIL
(`resource-keyword-case.cmd`) with it, of 101.

## Also Met, Not Changed

- The note of `VSRCtemp()` and `ISRCtemp()` on a source whose dc value is
  not its waveform at time 0, "dc value used for op instead of transient
  time=0 value.", comes at every temperature pass that the sensitivity
  analysis makes of its own, three for each parameter of a source and one
  for each frequency: on the deck of the test, four such sources, 48
  lines in `sens v(out)` and 148 in `sens v(out) ac dec 1 1k 10k`. The
  ngspice 45.2 has 65 and 210. `0108` made the other note of these two
  routines, "has no value, DC 0 assumed", keep quiet in these passes
  (`CKTsensTemp`); this one was left.
- The sensitivity to the dc value of a source that has a waveform and no
  dc value is no derivative: -3.99998e+04 for `vwave` and -3.99800e+05
  for `iwave` on the deck of the test, where the sources with a dc value
  have 0.2 and 200. The analysis gives the source a dc value of 1e-6 in
  place of its waveform at time 0, 0.2 V and 2 mA, and divides by 1e-6.
  The same on the ngspice 45.2. It is the form of "the sensitivity to a
  parameter that the deck does not give is what giving it does" of
  `0108`, "Also Met, Not Changed", that the commonest kind of source
  shows; the test does not ask for these two.
- Read, not run: where the load or the set routine of a device returns
  an error inside the loop over the parameters, `sens_sens()` leaves by
  its label `err` (`cktsens.c:675` and `:723`) with `ckt->CKTrhs`,
  `ckt->CKTirhs` and `ckt->CKTmatrix` still those of the analysis
  (`:562-564`), which the regular end puts back (`:932-934`), and with
  its plot not ended. What the next analysis makes of that was not
  followed.
- Issue `0096`, two `.sens` cards in one deck end a batch run with a
  signal, named this issue as what may be the same thing seen from
  another side. It is not. On the build of `81940aa97`, where the cause
  of this issue is gone, the deck of `0096` (`.sens v(out)` and
  `.sens v(out) ac dec 1 1k 10k`, run with `-b -r`) still ends with the
  status 134, behind "Warning: source stepping failed" and
  "malloc(): unsorted double linked list corrupted", with one
  sensitivity plot of 2 points in the rawfile; with the first card
  alone it ends with the status 0 (run on 2026-12-16). `0096` stays
  open, and nothing is changed for it here.
