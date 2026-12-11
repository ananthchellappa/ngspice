# Issue: An `.osdi` File Whose `OSDI_DESCRIPTOR_SIZE` Does Not Fit Its Descriptors Crashes the Loader

## Status

Open. Found on 2026-12-11 by the review of the load-time checks of the OSDI
registry, while test libraries were patched by hand. No compiler is known to
write such a file.

## Summary

A library states the size of one descriptor in `OSDI_DESCRIPTOR_SIZE`, and
the loader steps through the array `OSDI_DESCRIPTORS` by that size. If the
size is not the real one and the file has more than one module, the second
and every later descriptor is read out of step, and the loader follows the
pointers it finds there.

`tests/osdi/idtref_hs.osdi` has six modules, 416 bytes apart. In a copy of
it the four bytes of `OSDI_DESCRIPTOR_SIZE` at the file offset 0x7a50 were
changed from `a0 01 00 00` (416) to `90 01 00 00` (400), and nothing else.
Loading the copy (it is called `size400.osdi` here, and the second and third
line of each message are left out):

```
osdi ./size400.osdi
Error: OSDI module "leakyr" in "././size400.osdi" sets MODULEFLAG_REACT_REF, but its descriptor of 400 bytes is too short to hold react_ref_off (416 bytes are needed).
Error: OSDI module "<17 bytes that are no text>" in "././size400.osdi" sets MODULEFLAG_REACT_REF, but its descriptor of 400 bytes is too short to hold react_ref_off (416 bytes are needed).
Error: OSDI module "hold0" in "././size400.osdi" sets MODULEFLAG_REACT_REF, but its descriptor of 400 bytes is too short to hold react_ref_off (416 bytes are needed).
Segmentation fault
```

The exit status is 139, and the command behind `osdi` in the command file
does not run. Run on 2026-12-11 with the `ngspice` binary built from
`2d4b91852`. The review of the same day placed the fault with a debugger in
the scan of the parameters, at the read of `num_alias` through a
`param_opvar` that was 5; that was not repeated here.

## Impact

- A file that the loader is about to refuse, and says so three times, ends
  the process with a signal instead. In `libngspice` that takes the host
  down with it.
- It limits how the hand-made libraries of `tests/osdi` can be made. A
  library with a stated size that is not its own has to state one descriptor,
  which is what `idtref_short.osdi` does (`tests/osdi/README`, "The libraries
  that are idtref_hs.osdi with bytes overwritten").

## Root Cause

`load_object_file()` in `src/osdi/osdiregistry.c`:

- The stated size is compared only with the smallest size that the version
  of the file needs (`:515-523`; for version 0.5 that is
  `offsetof(OsdiDescriptor, jacobian_values)`, `:506`). Any size from there
  up is taken as the distance between two descriptors (`:576-579`).
- The first thing the loop does with a descriptor is to look through its
  parameters for `m`, `dt`, `dtemp` and `temp` (`:580-600`). That reads
  `descr->num_params` and `descr->param_opvar`, then `param->num_alias` and
  `param->name[j]`, and compares the names. In a descriptor that is read out
  of step these are whatever lies there.
- The checks that refuse a module come behind the scan (`:623-663`), and the
  file is given up only behind the loop (`:666-670`). So a file whose first
  module has been refused is still walked to its last descriptor.

## Acceptance Criteria

1. The copy described above is refused with a message, and ngspice goes on
   with the next command. No signal.
2. The committed libraries of `tests/osdi` are loaded or refused as they are
   today.
3. A test in `tests/osdi` holds 1 with a hand-made library that
   `tests/osdi/README` describes byte for byte, like the others.

## Resolution

None yet.
