## Process this file with automake to produce Makefile.in

## The word infotimes of a transient analysis, a list of times on the
## .tran card and on the 'tran' line (doc/claude/specs/tran-infotimes.md).
## The word is read, checked and kept in the job, and the run does not use
## it yet, so each deck holds that a list which can be read gives the run
## of the line without the word. What is printed for a list that cannot
## be read, and for a value that the run does not reach, is on the
## standard error, which the driver of this directory does not look at:
## tests/regression/exitstatus, tran-infotimes-*.cir.

TESTS = infotimes-line.cir infotimes-card.cir infotimes-words.cir \
	infotimes-2000.cir infotimes-outside.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out)

MAINTAINERCLEANFILES = Makefile.in
