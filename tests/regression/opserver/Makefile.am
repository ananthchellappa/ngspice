## Process this file with automake to produce Makefile.in

## What a program that keeps one ngspice running needs from the commands:
## an end of reply with a status (endreply), a reset that fails without
## taking the circuit away or the blocks of its cpl lines (issue 0132),
## the stored deck on disk (savedeck, loaddeck),
## an alter of w or l that finds the model bin or changes nothing, a
## circbyline that keeps the case of a file name, an op that does not take
## a solution with a node at a voltage of no circuit (opvmax), an option
## line of a sourced file that acts on the loaded circuit, and every value
## of a device with all its digits.
## These decks run the commands in batch mode; the process itself,
## ngspice --pipe-server, is tested in tests/regression/pipeserver.
## doc/claude/specs/pipe-server.md, doc/claude/specs/saved-deck.md,
## doc/claude/specs/alter-rebin.md, doc/claude/specs/opvmax.md

TESTS = endreply-count.cir reset-keeps-circuit.cir alter-rebin-scale.cir \
	circbyline-include-case.cir savedeck-loaddeck.cir \
	capability-variables.cir opvmax.cir option-in-script.cir \
	print-all-precision.cir reset-keeps-cpl.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	endreply-inner.ngs \
	option-in-script.ngs \
	opsrv-binned.inc \
	MixedCase/opsrv-divider.inc \
	MixedCase/opsrv-Divider.lib

# savedeck-loaddeck.cir writes its saved decks, and the files it makes to
# see them refused, into the build directory.
# print-all-precision.cir prints the values of a device into a file.
CLEANFILES = opsrv_*.deck opsrv_*.inc opsrv_*.txt

MAINTAINERCLEANFILES = Makefile.in
