#!/bin/sh

# cmc model check specific driver for the automake `check' target

# arguments:
#   ngspice-executable subdirectory/qaSpec-file

# (compile "./check_cmc.sh thexec nmos/qaSpec")

executable="$1"
qaspec="$2"
subdir="$(dirname $2)"
kind="$(basename $subdir)"

echo "qaspec = $qaspec"
echo "subdir = $subdir"
echo "executable = $executable"
echo "kind = $kind"

mkdir -p "$kind"

# clean_ngspice: the results of an earlier run are thrown away, so that every
# run simulates. Left in place they are taken for the results of this run
# as long as the version of the simulator is the same.
#
# The exit status is that of run_cmc_check: 1 if a comparison ended in FAIL.

exec "$(dirname $0)/run_cmc_check" \
    --executable="${executable}" \
    --srcdir="${subdir}/" \
    --results "$kind/results" \
    -qa "${qaspec}" \
    clean_ngspice ngspice
