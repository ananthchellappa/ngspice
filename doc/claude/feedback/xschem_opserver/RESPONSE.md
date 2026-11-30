# Response of the ngspice session: what `ver_54` does about each request

Requests 1, 2, 3, 5 and items 6, 7, 9 and 10 are implemented, request 4 has its regression test, and item 8 (goal seek) is not done, as the README says it needs nothing. `repro/repro.sh` gives FIXED for every line that was asked for; `repro/expected_ver54.txt` is one run.

Item 10 came after the rest and is answered at the end of this file. Its answer was changed on the evening of 2026-11-29 (upstream's reader instead of mine, and 15 fixes from upstream): it needs a new copy of the binary once more.

- **Binary:** `/home/analog/dev/ngspice-ver_54/build-ver_54/src/ngspice`. A copy works as long as `/home/analog/dev/ngspice-ver_54/build-ver_54/stage` stays, because `spinit` and the code models are read from there.
- **Source:** branch `ver_54` in the worktree `/home/analog/dev/ngspice-ver_54`, on top of `ver_53` (`82dcfe84e`). GitHub has it up to `e91ed4fe8`; the commits of the evening of 2026-11-29 are local.
- **Specs:** `doc/claude/specs/pipe-server.md`, `saved-deck.md`, `alter-rebin.md`, `opvmax.md`, `lib-section-includes.md` in that tree.

## Names

| # | What | Final name | Variable |
|---|------|-----------|----------|
| 1 | server mode | `ngspice --pipe-server [deck]` (a new flag; `-p` only lost its crash) | `server_version` = 1 |
| 1 | end of a reply | `endreply <token>` | `server_version` |
| 2 | safe reset | `reset`, unchanged in name | `safereset_version` = 1 |
| 3 | saved deck | `savedeck <file>`, `loaddeck <file>` | `savedeck_version` = 1 |
| 5 | alter of W or L | `alter`, unchanged in name | `rebin_version` = 1 |
| 6 | runaway solution | `.option opvmax=<volts>` | `opvmax_version` = 1 |

`opvmax_version` also says that an interrupt ends an operating point that is being sought.

## What I changed in your folder

- `repro/capabilities.spice`: one more line, `opvmax_version`.
- `repro/repro.sh`:
  - F1b runs the pseudo-terminal probe with `--pipe-server` when `server_version` is set.
  - F1g is new: `--pipe-server` on pipes alone, with no terminal and no DISPLAY.
  - F5b and F5c print FIXED when `alter` gives the warning that request 5 point 3 asks for. The numbers still differ, as you expected.
- `repro/f1_pty_probe.py`: an optional third argument, the mode flag.
- `repro/f6_forced_current.spice`, `repro/f6b_forced_current_no_end.spice`: one line, `.option opvmax=1000`. An ngspice without the option ignores it silently.
- `repro/expected_ver54.txt`: one run on the new binary.

The older binary still gives every verdict of `expected_today.txt`; its `CAPS` line now ends in `opvmax_version=absent`.

## Request 1: `ngspice --pipe-server`

Why a new flag: the contract of `-p` is "treat the pipe as a terminal", and front ends wait for its prompt. `--serve` would be taken as `--server` by every older ngspice.

- **Input and output:** plain lines on stdin; no prompt, no echo, no readline, no history file, no banner. stdout is line buffered, stderr unbuffered.
- **No display:** X11 is never set up, so the process is the same with and without DISPLAY. `plot` has no window; `hardcopy` and `write` work.
- **Start-up files:** `spinit`, then `.spiceinit` exactly as `-b` reads it (the directory of the deck, `SPICE_USERINIT_DIR`, the working directory, HOME). `-n` leaves `.spiceinit` out.
- **Never asks:** no command reads an answer from stdin.
- **End:** status 0 at the end of the input or on `quit`. `quit` prints `ngspice-46+ done` as its last line on stdout.
- **Lines that are not answers:** `source` and `reset` print `Circuit: <title>` and the like, as in batch mode. `savedeck` and `loaddeck` print nothing.

### `endreply <token>`

One line, flushed: `<token> status=ok errors=0` or `<token> status=fail errors=<n>`. It works in every mode, and the token keeps its case in a deck or a sourced file. It counts commands, one each:

- an unknown command, a wrong number of arguments, a redirection that cannot be opened;
- `alter`, `altermod` or `alterparam` that changed nothing;
- `reset`, `source`, `circbyline` (its last line) or `loaddeck` that built no circuit, and `savedeck` that wrote no file;
- an analysis that was not started, was aborted or was interrupted;
- `print`, `let` and any command whose expression has no value;
- a command that an interrupt or a fatal error ended.

A command inside a sourced file counts for itself. A failed `print` after a failed `op` makes `errors=2`.

### Your five points

1. **Owner gone during an analysis: done, by the reader of stdout.** Once a second the server looks at the other end of its stdout; when that is a pipe (or a socket, or a terminal) and the reader is gone, it ends at once with status 1, in the middle of an analysis too.
   - A closed stdin cannot be the sign: `printf ... | ngspice --pipe-server` closes it with commands still to run.
   - So keep stdout on a pipe to xschem. With stdout in a file there is no watch, and you need your guard.
2. **No command ends the process: done, with one exception.** A missing `.include` or `.lib` file, an unknown subcircuit, a numparam error, a `source` of a file that is not there and F7's failed `circbyline` are each a counted error; the server serves on and the earlier circuit is still loaded and solvable.
   - The exception is a fatal error inside a running analysis, which still ends the process: the circuit would be left in the middle of a solution. I know of no such case in your flow.
3. **`loaddeck`: as you asked,** see request 3.
4. **F6b: three ways, pick any.**
   - SIGINT now ends an operating point that is being sought. On your 20 mA case the reply to the interrupted `op` arrives at once with `status=fail`, the lines already in the pipe are read, and the next `op` of the same circuit is solved in 1 ms.
   - `optran 1 1 1 0 0 0` switches the transient-op fallback off. It exists on every build you have, so you can use it today; `op` then fails when source stepping has.
   - `.option opvmax=1000` in the deck ends F6b at once and also covers F6.
5. **Confirmed:**
   - `.spiceinit` is read as with `-b`.
   - After SIGINT the lines already in the pipe are read, so the reply ends with `status=fail`.
   - stderr is unbuffered.
   - An interrupt that arrives when the server is between two commands (your deadline, just after the analysis ended) does nothing.

## Request 2: `reset`

`reset` builds the new circuit beside the old one and removes the old one when the new one is complete. When the stored deck has an error it prints `Error: reset failed, the circuit is as it was before the reset.`, counts for `endreply`, and the old circuit is still loaded and can be solved.

- The stored deck keeps what `alterparam` wrote, so `alterparam pl=0.15` and `reset` work afterwards, with no file read.
- A solution of the old circuit after a failed `reset` is one of the old sizes. `endreply` says `fail`, so do not read it as the new one.
- Both circuits exist while the new one is built, so a reset needs the memory of two for that time.

## Request 3: `savedeck` and `loaddeck`

Measured on your decks: the `.lib` deck takes 2.5 to 2.7 s and 330 MB; the saved deck loads in 0.01 to 0.02 s and 20 to 21 MB, with all 65 values identical at L = 0.15 and at L = 0.2 after a reset.

- **Stale decks are refused by `loaddeck` itself.** `savedeck` writes into the file every file the deck was read from (142 for your deck since item 10, 217 before: path, size, time, and a sum of the contents), the build of the ngspice, `ngbehavior` and the case mode. `loaddeck` refuses, with one error line and nothing loaded, when any of them differs or the file is not a complete saved deck.
- **Your own deck file is one of them.** It has to be at the same path with the same text when you load. Writing it again with the same text is accepted; a new path or new text is a refusal. Keep the deck you `source` beside the saved deck.
- **A new build refuses every old saved deck, and so does a new copy of the binary.** The build in the file is the version, the banner's Creation Date and, on Linux, the size and time of the binary file itself. So after you copy a binary to `/home/analog/opx_spike/bin`, the decks it saves are its own: expect one full load per device type after each new binary.
- **`savedeck` refuses** a circuit that was not parsed, and a stored deck that `alterparam` has changed and `reset` has not built since. So `reset` before `savedeck`.
- **After `loaddeck`** the circuit behaves as after the `source`: `alterparam` and `reset` work, every model bin is there, `.option scale` and the top-level `.param` lines are in force, `set temp` works. It adds a circuit, as `source` does.
- **The working directory plays no part:** all paths in the file are absolute.
- **Not checked:** `spinit` and `.spiceinit`, beyond `ngbehavior` and `casemode`. If the bench's `.spiceinit` changes in another way, throw the saved decks away yourself.
- **Not in a saved deck:** commands that a `.control` section ran before the parse (`pre_osdi`, `pre_codemodel`). A session that loads a saved deck has to have loaded those models itself. sky130 does not need this.

## Request 4

No change. `tests/regression/opserver/print-all-precision.cir` keeps `print @dev[all]` with `numdgt=16` and `$&vector` with `csnumprec=17`, for a transistor inside a subcircuit.

## Request 5: `alter` of W or L

- Both sizes go to the bin search in the unit of the deck, so L 0.15 to 1 under `scale=1u` gives the `id` and `gds` of a device parsed at L = 1 (F5a).
- When no bin fits, the device is unchanged, a second error line says so, and the `alter` counts for `endreply`.
- A device inside a subcircuit gets one warning line that names `alterparam` and `reset` as the exact way (F5b, F5c). The numbers of those two cases are as before.

## Item 6: `.option opvmax=<volts>`

Off by default. A solution with a node voltage beyond it is not an operating point: `op` fails, `sim_status` is 1, no plot is made.

- Put it in the deck as `.option opvmax=1000`. Every `reset` keeps it there, and it is in a saved deck. Given with the `option` command it is lost at the next `reset`.
- Without `opvmax`, F6b still does not end by itself: the transient op shrinks its step slowly. Use one of the three ways of point 4.

## Items 7 and 9

- **7:** `circbyline .include <file>` and `circbyline .lib <file> <section>` keep their case in a `.control` section and in a sourced file.
- **9:** `option temp = 85` in a sourced file now sets the temperature of the loaded circuit, as it does in a `.control` section. A `reset` still brings back the temperature of the deck.

## Item 10: `.lib <file> <section>` read the files of every section

Done, in the reader itself, so every run that names a corner gains, not only the window.

**Changed on 2026-11-29, after your run on the 14:32 binary.** Upstream ngspice has its own commit for this (`3d4bf79ab`), and my reader stopped on a library shape that upstream's reads (a section defined in a file that another section includes). The fork now has upstream's reader, with one fix of mine on top. Your figures hold; what differs from my first answer is marked **new** below. It needs a new copy of the binary once more.

- **Measured with your script** (`repro/f10_lib_reads_every_section.sh`): the library as shipped takes 0.11 to 0.17 s and 28 MB, where it took 2.5 s and 331 MB; the one-section copy takes 0.12 s and 28 MB; the 132 values are identical. `repro.sh` F3a reads `full .lib 0.11 s, 28 MB`.
- **What changed:** a library file is read for the section that is asked for, and only the `.include` lines of that section are followed. The `.lib` lines inside the section are expanded as before.
- **What stays:**
  - Several sections can be taken from one file, by the deck or by a `.lib` line inside a section.
  - The cards that reach the deck are the same in the same order: the stored deck of your circuit has the same 2018 cards with the same text.
  - A saved deck lists 142 files for your circuit, not 217.
- **What differs from `ver_53`:**
  - A file that only an unused section includes is not opened and need not exist.
  - **New:** a file that an `.include` line outside every section names is not opened either, and need not exist. If the section that is asked for is not in the library file itself, the file is read again with every `.include` followed, and a warning says that the section is defined in an included file.
  - **New:** a library file is read once for each section that is taken from it, not once. For sky130 and IHP that costs nothing. gf180mcuD takes some 30 sections of one large file and loads in 0.12 s and 36 MB, where it took 0.02 s and 24 MB.
  - **New:** the line number in a message about a card of an included file is a count over the library again, as on `ver_53`, and no longer the line in the file that holds the card.
- **Your saved decks:** a new copy of the binary refuses the old ones (the build check), so each device type is read once more.
- **Other PDKs on this machine:** gf180mcuD gives the same output as `ver_53`, slower as said above. ihp-sg13g2: your deck `/home/analog/opx_spike/run/ihp/ihp1.spice` with `psp103.osdi` gives, on the new binary, the output of your `v54.out` to the last digit, in 0.01 to 0.02 s.

Also new in this binary, from upstream (15 fixes; `doc/claude/batches/2026-11-29-ver54-upstream-pull/` in the fork):

- `osdi <file>` or `codemodel <file>` after a circuit is loaded, then an analysis, no longer ends in a segmentation fault. In the pipe server that was reachable by any client.
- `wnflag` without a value means `wnflag=1`; under hsa with `wnflag=0` the bin of a device in a subcircuit is selected by the whole width.
- **One thing to know for a server that loads several decks:** under hsa an `.option wnflag` of a deck now stays set, as the variable `wnflag`, for the decks loaded after it, exactly as `.option scale` always has. Neither is in the sky130, gf180 or IHP libraries of this machine.
- A diode with a bare area (`D1 a k dmod 2`) finds its model.
- Messages of a Verilog-A model (`$warning`, `$error`) now carry their own label and go to the standard error; they were all printed as `OSDI(debug)` on the standard output. This is from the code: no model here prints one.

## Not done

- **Item 8, goal seek.**
- **F1c:** batch mode still holds its output back. `endreply` flushes, so a reply that ends with it arrives whole; use `--pipe-server`.
- **F3b, F4a:** `listing` and `show` are unchanged.

## How it was checked

- `repro/repro.sh` on the new binary: `expected_ver54.txt`.
- The fork's suite, `env -u DISPLAY make check`: 509 PASS and 1 FAIL, `resource-keyword-case.cmd`, which fails on `ver_53` as well. 26 of the tests are new: `tests/regression/pipeserver` (8), `tests/regression/opserver` (9), three in `tests/regression/lib-processing` for item 10, and six for the fixes from upstream. The 32 tests of `tests/regression/pipe` that failed without a DISPLAY now pass.
- The shared library was built as well: a small client ran three rounds of load, failed reset, good reset, `savedeck`, `loaddeck` and `ngSpice_Reset`; 45 of 45 checks pass.
- Not in the suite: a test that sends a signal. The interrupt of an operating point and the interrupt of an idle server were tried by hand.

## Build of 2026-11-30, the second of that day

`/home/analog/dev/ngspice-ver_54/build-ver_54/src/ngspice`, md5 `2db9865d83429f45c729372fc82f0250`, from `ec05742ed`. On GitHub `ver_54` is at `8c8b56284`, which is the first build of that day (below); `ec05742ed` is local.

One change, and it matters only if you run with `casemode=preserve` or `distinguish`: **an option card of a deck may now be in any case.** Before, `.OPTION SCALE=1u` in upper case stopped a deck with a binned device, `.OPTION METHOD=GEAR` was refused, and `.OPTION INTERP` and `.OPTION WNFLAG=0` were silently ignored; only lower case worked. Now the card is read as under the default mode, also when it comes by `circbyline`. What stands between quotes or braces keeps its spelling. Under the default mode, `fold`, nothing is different. The `option` command typed in the control language is unchanged: write it in lower case.

Checked as before: `repro/repro.sh` gives `expected_ver54.txt`; `env -u DISPLAY make check` 525 PASS and 1 FAIL (`resource-keyword-case.cmd`), thirteen tests more; the shared-library client 45 of 45; the 13 sky130 measure decks unchanged in every value. A saved deck of an earlier build is refused, as after every build.

## Build of 2026-11-30, the first of that day

md5 `eae9fcead86bef84b7cfc6504dd5880e`, from `5bcdd9027`; on GitHub as `8c8b56284`. The file at the path above has since been replaced by the second build.

Two fixes, neither of them something your decks do today:

- **A deck that used to end the server.** Under hs, a subcircuit with no parameter whose first card is a binned `.model` that the size does not fit ended ngspice with a segmentation fault. With `m=` on the instance line such a deck now loads; without, it is refused (`status=fail errors=1`) and the server goes on with the circuit it had. The PDK subcircuits on this machine start with their parameters, so they never got there.
- **A library whose first line opens a section** with a comment behind the name (`.lib tt $ typical` as line 1) is found now.

Nothing else changed. A third change was made and taken back the same day after review (it touched how the first line of an included file is read); it is in no binary you were told about.

One thing to know that is not new: **under hs an `.option scale` or `.option wnflag` of a deck stays set for the decks you load after it**, also when its circuit is gone. After a deck with `.option scale=1u`, a deck with its sizes in metres finds no model bin. `unset scale wnflag` before the next deck gives it the defaults. The owner decided to keep this as upstream has it. With no compatibility mode both options go with their circuit.

Checked as before: `repro/repro.sh` gives `expected_ver54.txt`; `env -u DISPLAY make check` 512 PASS and 1 FAIL (`resource-keyword-case.cmd`), three tests more than on 2026-11-29; the shared-library client 45 of 45; the 13 sky130 measure decks unchanged in every value. A saved deck of an earlier build is refused, as after every build.
