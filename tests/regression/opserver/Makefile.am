## Process this file with automake to produce Makefile.in

## What a program that keeps one ngspice running needs from the commands:
## an end of reply with a status (endreply), a reset that fails without
## taking the circuit away, an alter of w or l that finds the model bin or
## changes nothing, a circbyline that keeps the case of a file name.
## These decks run the commands in batch mode; the process itself,
## ngspice --pipe-server, is tested in tests/regression/pipeserver.
## doc/claude/specs/pipe-server.md, doc/claude/specs/alter-rebin.md

TESTS = endreply-count.cir reset-keeps-circuit.cir alter-rebin-scale.cir \
	circbyline-include-case.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	endreply-inner.ngs \
	MixedCase/opsrv-divider.inc \
	MixedCase/opsrv-Divider.lib

MAINTAINERCLEANFILES = Makefile.in
