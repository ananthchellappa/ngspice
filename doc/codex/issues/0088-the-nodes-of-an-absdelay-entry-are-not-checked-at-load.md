# Issue: The Nodes of an `absdelay()` Entry Are Used Without a Check

## Status

Open. Pointed out on 2026-12-11 by the session that works on the compiler.
No library is known that triggers it: the compiler writes a node for both
members of every entry of the table of delays.

## Summary

The descriptor of a module with `absdelay()` has a table of delays, and
each entry names two nodes, `y_node` and `z_node`. The loader uses both as
indexes into the node mapping of an instance without asking whether they
are nodes of the module. A file in which one of them is `UINT32_MAX`, the
value that other tables of the descriptor use for "none", or any number
past the last node, makes the loader read outside the mapping.

## Impact

- None with a library that the compiler wrote, today.
- A file made by hand or by another compiler with such an entry is loaded
  without a message, and the setup or the first load reads a matrix index
  from memory that is not the mapping. What follows is not defined.
- The other load-time checks of the registry refuse a file for an entry of
  this kind (`react_ref_off` outside the instance data, for example); this
  table has none.

## Root Cause

By reading:

- `src/osdi/osdisetup.c:389-390`, `src/osdi/osdiload.c:221-222` and
  `src/osdi/osdiaccept.c:314` index `node_mapping` with
  `descr->absdelays[k].y_node` and `.z_node`.
- `src/osdi/osdiregistry.c` does not look at the two members when it loads
  the file.

## Acceptance Criteria

1. A file whose table of delays has an entry with `y_node` or `z_node`
   that is not below `num_nodes` is refused when it is loaded, with a
   message that names the module, as the other refused files are.
2. Every committed library of `tests/osdi` and `examples/osdi` is loaded as
   before.
3. A committed test holds 1 with a library that has the bytes overwritten,
   as the `idtref-load-*.cmd` tests do.

## Resolution

None yet.
