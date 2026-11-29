## Process this file with automake to produce Makefile.in

## What a program that keeps one ngspice running needs from the commands:
## an end of reply with a status (endreply) and a reset that fails without
## taking the circuit away.
## These decks run the commands in batch mode; the process itself,
## ngspice --pipe-server, is tested in tests/regression/pipeserver.
## doc/claude/specs/pipe-server.md

TESTS = endreply-count.cir reset-keeps-circuit.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out) \
	endreply-inner.ngs

MAINTAINERCLEANFILES = Makefile.in
