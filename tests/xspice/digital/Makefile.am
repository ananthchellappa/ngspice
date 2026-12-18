## Process this file with automake to produce Makefile.in

TESTS = \
	d_ram.cir          \
	d_source.cir       \
	d_state.cir        \
	auto-bridge-family-null.cir \
	auto-bridge-family-empty.cir \
	auto-bridge-node-case-fold.cir \
	event-node-case-fold.cir \
	save-event-node.cir \
	stb-term-digital.cir \
	resume-destroyed-event.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) ngspice_scripts=. $(SHELL) $(top_srcdir)/tests/bin/check.sh "$(top_builddir)/src/ngspice -r foobaz"

# save-event-node.cir asserts on a diagnostic that goes to cp_err, which
# check.sh neither captures nor would let through its filter, so it writes the
# circuits it is about with echo and sources them with '>&'.  The sub-decks
# and the captures land in the build directory.  stb-term-digital.cir
# redirects the errors of its refused probes to a file as well.
#
# resume-destroyed-event.cir is a run that is stopped, with its plot
# destroyed during the stop, and resumed (doc/codex/issues/0127; the runs
# without event nodes are in tests/regression/exitstatus): the run goes on
# in a new plot, and the values of its event nodes are those of the whole
# run, also where the new plot has the name of an earlier run's plot.
CLEANFILES = sen_*.cir sen_*.txt *.stberr

EXTRA_DIST = \
	d_ram-stimulus.txt \
	d_source-stimulus.txt \
	d_state-stimulus.txt \
	d_state-updn.txt \
	$(TESTS) \
	$(TESTS:.cir=.out)

MAINTAINERCLEANFILES = Makefile.in
