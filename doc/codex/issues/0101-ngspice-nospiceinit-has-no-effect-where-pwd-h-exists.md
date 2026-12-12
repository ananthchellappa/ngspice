# Issue: `ngSpice_nospiceinit()` Has No Effect Where `<pwd.h>` Exists

## Status

Open. Read in the source on 2026-12-12, while the test directory
`tests/shared` was written (`578805edb`); not run. Old: the lines that
read the file are of 2013, the check of the variable in the other branch
is of 2024. Nothing is changed.

## Summary

A program that links `libngspice` calls `ngSpice_nospiceinit()` before
`ngSpice_Init()` to keep the init file of the user out of its session.
The call sets the variable `no_spiceinit`. `ngSpice_Init()` has two
branches for the user's init file (`src/sharedspice.c`, behind "Read the
user config files"):

- with `HAVE_PWD_H`, which a build on Linux has: it reads `.spiceinit`
  in the current directory and, if there is none, `.spiceinit` in the
  home directory that `getpwuid()` gives for the account. The variable is
  not looked at, and neither is `HOME`.
- without it: it looks for the file in several places, and only if
  `no_spiceinit` is not set; otherwise it prints "Note: .spiceinit is
  ignored, because ngSpice_nospiceinit() has been called."

So on Linux the call changes nothing.

## Impact

- A caller of the library that asks for no init file gets the settings of
  the account all the same: a solver, a compatibility mode, a number of
  threads. Its results then depend on who runs it.
- Setting `HOME` for the process does not help, because the home
  directory is taken from the password database.
- The one way to keep the file of the account out is a `.spiceinit` in
  the current directory of the process. `tests/bin/check_shared.sh` does
  that for every run and fails a run that did not read the file it wrote.

## Root Cause

The branch under `#ifdef HAVE_PWD_H` in `ngSpice_Init()` was written
before `ngSpice_nospiceinit()` existed, and the check of `no_spiceinit`
was added to the other branch only.

## Acceptance Criteria

1. Behind `ngSpice_nospiceinit()`, `ngSpice_Init()` reads no `.spiceinit`,
   neither the one of the current directory nor the one of the account,
   on every platform, and says so in the line the other branch prints.
2. Without that call the files are read as now.
3. A script of `tests/shared` holds both: it needs a line of the driver
   that makes the call, and a run directory without a `.spiceinit`, which
   the driver refuses today so that no test reads the file of the account.
4. The test is shown to fail on the library as it is.

## Resolution

None yet. A fix is tested in a tree configured `--with-ngshared`.
