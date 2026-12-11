# Issue: `libngspice` Reads the Account's `.spiceinit`, and `ngSpice_nospiceinit()` Has No Effect on Linux

## Status

Open. Found by the shared-library check of 2026-12-10.

## Summary

In a build that has `pwd.h`, which is every Linux build, `ngSpice_Init()`
reads `.spiceinit` from the working directory if there is one, and otherwise
from the home directory that the password database gives for the user. It
does not look at `HOME`, and it does not look at the variable `no_spiceinit`,
so a call of `ngSpice_nospiceinit()` changes nothing. The `ngspice` binary on
the same machine takes the home directory from `HOME` and reads no
`.spiceinit` at all with `-n`.

This is established by reading the source. In the check of 2026-12-10 every
run of the library was started in a directory with a `.spiceinit` of its own,
and the line which that file echoed showed in every run; the file of the
account was never put to the test, on purpose. The library was not run again
for this write-up: the tree has no shared-library build.

## Impact

- A host program cannot keep the account's `.spiceinit` out. Not with
  `ngSpice_nospiceinit()`, which `sharedspice.h` describes without naming a
  platform, and not with a `HOME` that points at an empty directory. For the
  binary the call has a counterpart that works, `-n`, and the test drivers
  of this tree pass it. For the library the only way is a `.spiceinit` in
  the directory the host runs in.
- What a program that uses the library computes depends on a file that the
  program did not name. A test of the library that ran in `make check` would
  read the file of whoever runs it.
- The directory of the input file and `SPICE_USERINIT_DIR`, which the other
  branch tries first, are not tried.

## Root Cause

`ngSpice_Init()`, `src/sharedspice.c:963-981`, the branch for `HAVE_PWD_H`:

```c
if (access(".spiceinit", 0) == 0) {
    inp_source(".spiceinit");
} else {
    char *s;
    struct passwd *pw;
    pw = getpwuid(getuid());

    if (pw) {
        s = tprintf("%s" DIR_PATHSEP "%s", pw->pw_dir, INITSTR);

        if (access(s, 0) == 0) {
            inp_source(s);
        }
```

The test of `no_spiceinit` (`:992`) and the search through the caller's
`Infile_Path`, `SPICE_USERINIT_DIR`, the working directory, `HOME` (`:1024`)
and `USERPROFILE` are in the `#else` branch (`:982-1052`), which a build with
`pwd.h` does not compile. `ngSpice_nospiceinit()` (`:816-824`) only sets the
variable. `HAVE_PWD_H` comes from `AC_CHECK_HEADERS` in `configure.ac`.

The binary has no such branch: `src/main.c:1362-1410` reads the file only if
`-n` was not given and takes the home directory from `getenv("HOME")`.

## Acceptance Criteria

1. After `ngSpice_nospiceinit()`, `ngSpice_Init()` reads no `.spiceinit` on
   Linux, and prints the note that the other branch prints for it.
2. Without that call the library looks for the file where the binary does
   and in the same order, and `HOME` decides which home directory is meant.
3. A test of the library holds both with a `.spiceinit` that echoes a marker:
   one in the working directory, one in `HOME`, and one with
   `ngSpice_nospiceinit()` called before.

## Resolution

None yet. Until then a caller keeps the account's file out by running in a
directory that holds a `.spiceinit` of its own.
