#!/usr/bin/env python3
"""vgdiff.py -- which blocks grow with the number of cycles.

    python3 -I vgdiff.py <log of N1 cycles> <log of N2 cycles>

Both logs are valgrind logs of tests/shared/shared_driver on one script,
made with "--leak-check=full --show-leak-kinds=all" (every kind of block
that is in use at the end, the still reachable ones included) and with
another "-n N" each; README beside this file says how. The number of cycles
is read from the command line that valgrind wrote into the log. The loss
records of each log are added up per allocation stack (the functions,
without addresses and line numbers), and every stack whose bytes differ
between the two logs is printed, with the bytes and blocks per cycle and
its kind. A stack that has a frame in src/osdi or in a compiled model is
marked "OSDI", which needs a build with debug information.
"""

import re
import sys

LOSS = re.compile(
    r"==\d+== ([\d,]+) (?:\(([\d,]+) direct, ([\d,]+) indirect\) )?bytes in "
    r"([\d,]+) blocks are (definitely lost|indirectly lost|possibly lost|"
    r"still reachable) in loss record")
FRAME = re.compile(r"==\d+==\s+(?:at|by) 0x[0-9A-Fa-f]+: (\S+) \((.*)\)\s*$")
CYCLES = re.compile(r"-n (\d+) ")


def num(text):
    return int(text.replace(",", "")) if text else 0


def read(path):
    cycles = None
    stacks = {}
    current = None
    with open(path, errors="replace") as f:
        for line in f:
            if cycles is None and "Command:" in line:
                m = CYCLES.search(line)
                if m:
                    cycles = int(m.group(1))
            m = LOSS.match(line)
            if m:
                total, direct, _indirect, blocks, kind = m.groups()
                current = [kind, num(direct) if direct else num(total),
                           num(blocks), [], False]
                continue
            m = FRAME.match(line)
            if m and current is not None:
                func, where = m.groups()
                current[3].append(func)
                if re.search(r"\bosdi[a-z]*\.c:", where) or ".osdi" in where:
                    current[4] = True
                continue
            if current is not None:
                key = (current[0], tuple(current[3]))
                old = stacks.get(key, (0, 0, False))
                stacks[key] = (old[0] + current[1], old[1] + current[2],
                               current[4])
                current = None
    return cycles, stacks


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    n1, s1 = read(sys.argv[1])
    n2, s2 = read(sys.argv[2])
    if not n1 or not n2 or n1 == n2:
        sys.exit("vgdiff.py: the two logs must be of different numbers of cycles")
    rows = []
    for key in set(s1) | set(s2):
        a = s1.get(key, (0, 0, False))
        b = s2.get(key, (0, 0, False))
        if a[0] != b[0]:
            rows.append(((b[0] - a[0]) / (n2 - n1), (b[1] - a[1]) / (n2 - n1),
                         key, a[2] or b[2]))
    rows.sort(key=lambda r: -r[0])
    total = {}
    for bytes_, blocks, (kind, frames), osdi in rows:
        mark = "OSDI" if osdi else "    "
        chain = " <- ".join(frames[:7])
        print("%8.1f B %5.1f blk per cycle  %-16s %s %s"
              % (bytes_, blocks, kind, mark, chain))
        t = total.setdefault((kind, osdi), [0.0, 0.0])
        t[0] += bytes_
        t[1] += blocks
    print()
    for (kind, osdi), t in sorted(total.items()):
        print("per cycle, %-16s %s: %8.1f B in %5.1f blocks"
              % (kind, "through src/osdi" if osdi else "elsewhere      ",
                 t[0], t[1]))


main()
