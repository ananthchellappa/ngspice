#!/usr/bin/env python3
"""vgsum.py -- what a valgrind (memcheck) log says, in a few lines.

    python3 -I vgsum.py [-r|-t] vg-log...

The log is one of a run of tests/shared/shared_driver or of ngspice under
"valgrind --leak-check=full"; README beside this file says how it is made.
For each log: the number of errors that are not leaks (invalid read or write,
use of an uninitialised value, invalid or mismatched free), the bytes and
blocks that are definitely and indirectly lost, and the same split in two:
loss records whose allocation stack goes through src/osdi (a frame in an
osdi*.c file, or in a compiled .osdi model), and all the others. The split
needs a build with debug information: without it a frame names no file.

-r also lists every loss record: bytes, blocks, the class, and the chain of
the first functions above the allocator.

-t prints one line per log instead: the name of the log, the number of error
contexts that are not leaks, and bytes/blocks definitely lost through
src/osdi and elsewhere (the indirectly lost bytes behind them in brackets).
"""

import re
import sys

LOSS = re.compile(
    r"==\d+== ([\d,]+) (?:\(([\d,]+) direct, ([\d,]+) indirect\) )?bytes in "
    r"([\d,]+) blocks are (definitely|indirectly|possibly) lost in loss record")
FRAME = re.compile(r"==\d+==\s+(?:at|by) 0x[0-9A-Fa-f]+: (\S+) \((.*)\)\s*$")
ERROR = re.compile(
    r"==\d+== (Invalid read|Invalid write|Invalid free|Mismatched free|"
    r"Conditional jump or move depends on uninitialised|"
    r"Use of uninitialised value|Syscall param|Source and destination overlap|"
    r"Argument .* of function .* has a fishy|Jump to the invalid address|"
    r"Process terminating)")
ALLOCATORS = {"malloc", "calloc", "realloc", "tmalloc", "trealloc", "strdup",
              "copy", "dup_string", "tprintf", "tvprintf", "copy_substring",
              "memalign", "posix_memalign"}


def num(text):
    return int(text.replace(",", "")) if text else 0


def is_osdi(frames):
    for func, where in frames:
        if re.search(r"\bosdi[a-z]*\.c:", where) or ".osdi" in where:
            return True
    return False


def summarize(path, records, table=False):
    errors = {}
    losses = []
    current = None
    with open(path, errors="replace") as f:
        for line in f:
            m = LOSS.match(line)
            if m:
                total, direct, indirect, blocks, kind = m.groups()
                current = {
                    "kind": kind,
                    "direct": num(direct) if direct else num(total),
                    "indirect": num(indirect),
                    "blocks": num(blocks),
                    "frames": [],
                }
                losses.append(current)
                continue
            m = ERROR.match(line)
            if m:
                errors[m.group(1)] = errors.get(m.group(1), 0) + 1
                current = None
                continue
            m = FRAME.match(line)
            if m and current is not None:
                current["frames"].append((m.group(1), m.group(2)))
                continue
            if not line.strip("=0123456789 \n"):
                current = None

    split = {True: [0, 0, 0, 0], False: [0, 0, 0, 0]}
    for rec in losses:
        osdi = is_osdi(rec["frames"])
        if rec["kind"] == "definitely":
            split[osdi][0] += rec["direct"]
            split[osdi][1] += rec["blocks"]
            split[osdi][2] += rec["indirect"]
        elif rec["kind"] == "indirectly":
            # counted with the record of the block that owns it, if that
            # one says "(n direct, m indirect)"; valgrind lists these
            # records only with --show-leak-kinds=indirect
            split[osdi][3] += rec["direct"]

    if table:
        name = path.split("/")[-1]
        o, e = split[True], split[False]
        print("%-40s errors %2d  osdi %7d B /%4d blk (+%d)  elsewhere %7d B /%4d blk (+%d)"
              % (name, sum(errors.values()), o[0], o[1], o[2], e[0], e[1], e[2]))
        return

    print(path)
    if errors:
        for what, count in sorted(errors.items()):
            print("  ERROR CONTEXTS: %d x %s" % (count, what))
    else:
        print("  no invalid read, write or free, no use of uninitialised memory")

    for osdi, name in ((True, "through src/osdi"), (False, "elsewhere      ")):
        d = split[osdi]
        print("  %s: definitely lost %7d bytes in %4d blocks, "
              "indirectly lost with them %7d bytes" % (name, d[0], d[1], d[2]))

    if records:
        for rec in sorted(losses, key=lambda r: -(r["direct"] + r["indirect"])):
            if rec["kind"] == "possibly":
                continue
            chain = [f for f, w in rec["frames"] if f not in ALLOCATORS][:5]
            print("    %-10s %7d bytes %4d blocks  %s  %s" % (
                rec["kind"], rec["direct"], rec["blocks"],
                "OSDI" if is_osdi(rec["frames"]) else "    ",
                " <- ".join(chain)))


def main():
    args = sys.argv[1:]
    records = False
    table = False
    while args and args[0] in ("-r", "-t"):
        if args[0] == "-r":
            records = True
        else:
            table = True
        args = args[1:]
    if not args:
        print(__doc__)
        return 2
    for path in args:
        summarize(path, records, table)
    return 0


if __name__ == "__main__":
    sys.exit(main())
