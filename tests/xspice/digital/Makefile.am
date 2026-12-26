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
	resume-destroyed-event.cir \
	reset-event-nodes.cir \
	resume-cards-event.cir \
	resume-cards-event-two.cir \
	string-array-equals.cir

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
#
# reset-event-nodes.cir is what the commands of the event nodes answer
# behind a 'reset' that goes through and behind one that fails
# (doc/codex/issues/0133): the nodes of the circuit that is loaded, where
# 'edisplay' said that no circuit is loaded and an 'esave' was lost. The
# end of a batch run into a rawfile behind a 'reset' is in
# tests/regression/exitstatus, reset-rawfile.cir.
#
# resume-cards-event.cir is a deck with an .op card in front of the .tran
# card, stopped in the second and resumed (doc/codex/issues/0135; the
# decks without event nodes are in tests/regression/exitstatus,
# resume-cards-*.cir): the 'resume' goes on with the stopped card and
# leaves the operating point alone, where it was done again on the event
# data of the stopped run and ended ngspice. This driver does not compare
# the status: a run that ends there prints none of the lines behind the
# 'resume'. resume-cards-event-two.cir has two .tran cards and is stopped
# in the one that is done first: the 'resume' begins the card behind it
# as a card of a run is begun, with event data of its own (EVTsetup()),
# so its event node has the points and the events of the full run. It
# fails on a ngspice that begins that card in the event data that the
# card in front of it has left: 14 points of the node for 6.
#
# string-array-equals.cir is an array of texts of a code model whose
# elements have an = in them (doc/codex/issues/0140): one ends with an =,
# one has a word behind it, and an assignment with the name of a .param
# as its value stands behind the array. It fails on a ngspice that looks
# for the next assignment of the card inside a text ("Undefined parameter
# [fast]"), and on one that takes the quote behind the = that ends a
# text for an opening one ("MIF-ERROR - model: dp - Bad real value": the
# assignment behind the array is passed over).
CLEANFILES = sen_*.cir sen_*.txt *.stberr

EXTRA_DIST = \
	d_ram-stimulus.txt \
	d_source-stimulus.txt \
	d_state-stimulus.txt \
	d_state-updn.txt \
	$(TESTS) \
	$(TESTS:.cir=.out)

MAINTAINERCLEANFILES = Makefile.in
