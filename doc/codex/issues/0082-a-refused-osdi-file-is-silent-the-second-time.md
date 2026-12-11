# Issue: A Refused `.osdi` File Is Refused Silently the Second Time, and the OSDI Warning Then Precedes Every Deck

## Status

Open. Found by the shared-library check of 2026-12-10 and met again by the
review of the load-time checks of the OSDI registry on 2026-12-11.

## Summary

Two things follow a library that the loader refuses.

1. The first `osdi` command prints why and that the library could not be
   loaded. A second `osdi` command for the same file in the same process
   prints nothing and reports no error. The modules are not there.
2. From the first refusal on, every deck that is read is preceded by a
   warning that the OSDI libraries were not loaded, for the rest of the
   process, whether or not the deck has a Verilog-A model in it.

`tests/osdi/idtref_null.osdi` is a library that is made to be refused. With
it, and with this deck as `rc.cir`:

```spice
* a deck with no Verilog-A model in it
v1 in 0 1
r1 in 0 1k
.end
```

the session is (the path of the library is shortened here, and blank lines
and the `echo` commands between the lines are left out):

```
ngspice 103 -> osdi idtref_null.osdi
Error: OSDI module "leakyp" in "<tree>/tests/osdi/idtref_null.osdi" sets MODULEFLAG_REACT_REF, but its react_ref_off is NULL.
    The module says that it has references of its stored quantities and gives none.
    That is an error in the compiler's output, not in the model or the netlist; the file is not loaded.
Error: Library idtref_null.osdi couldn't be loaded!
ngspice 105 -> osdi idtref_null.osdi
ngspice 107 -> source rc.cir
Note: No compatibility mode selected!
Warning: OSDI libs have not been loaded successfully.
    Any of the following steps may fail, if Verilog A models are involved!.
Circuit: * a deck with no verilog-a model in it
ngspice 109 -> source rc.cir
Note: No compatibility mode selected!
Warning: OSDI libs have not been loaded successfully.
    Any of the following steps may fail, if Verilog A models are involved!.
Circuit: * a deck with no verilog-a model in it
ngspice 111 -> op
```

The `op` runs and `v(in)` is 1 V. Run on 2026-12-11 with the `ngspice` binary
built from `2d4b91852`.

## Impact

- A program that tries the load again, or a script that names a library in
  two places, gets no message and no error the second time. The deck that
  uses the model then fails on an unknown model type. The warning of the
  second point stands in front of it, but that warning names neither the
  library nor the reason: those were printed once, at the first `osdi`
  command.
- The warning in front of every deck cannot be cleared. A process that lives
  long, a pipe server or a host of the library, prints it for good after one
  bad file, also for decks that have nothing to do with Verilog-A. By
  reading, a good library that is loaded afterwards does not end it either:
  nothing sets the flag back.
- By reading, `ngSpice_Reset()` clears the table of known files, so the file
  is refused with its message again afterwards, but not the flag of the
  warning.

## Root Cause

1. `load_object_file()` in `src/osdi/osdiregistry.c` enters the handle that
   `dlopen()` gave into `known_object_files` before it has checked anything,
   and returns `EMPTY_OBJECT`, no modules and no error, for a handle that is
   already there (`:479-482`). The refusals behind it return
   `INVALID_OBJECT` and leave the handle in the table: an unsupported version
   (`:507-513`, `:529-534`), a descriptor that is too small (`:516-523`), a
   module with hidden state and no `accept()` (`:624-636`), a module that was
   refused in the loop (`:666-670`). `dlopen()` gives the same handle for a
   file that is still mapped, so the next call ends at `:479`. `load_osdi()`
   reports an error only for a negative number of modules
   (`src/spicelib/devices/dev.c:648-656`).
2. `com_osdi()` sets `ft_osdierror = TRUE` when a load fails
   (`src/frontend/com_dl.c:38`). That is the only assignment in the tree.
   `inp_readall_cards()` prints the two lines for every deck that is not a
   command file while the flag is set (`src/frontend/inpcom.c:1777-1780`).
   The flag for code models next to it is cleared once it has been printed
   (`:1781-1785`).

The table is emptied by `osdi_forget_object_files()`
(`osdiregistry.c:352-362`), which `spice_destroy_devices()` calls.

## Acceptance Criteria

1. A second `osdi` command for a file that was refused prints the reason
   again, or says that the file was refused before, and fails as the first
   one did.
2. A second `osdi` command for a file that was loaded stays silent and
   succeeds, which is what the table is for.
3. After a failed load the warning precedes the next deck and not every deck
   after it, as the warning for code models does.
4. A test in `tests/osdi` holds 1 to 3 with `idtref_null.osdi`.

## Resolution

None yet.
