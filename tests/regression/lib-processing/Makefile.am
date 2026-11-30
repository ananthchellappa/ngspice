## Process this file with automake to produce Makefile.in


TESTS = ex1a.cir ex1b.cir ex2a.cir ex3a.cir ex4a.cir scope-1.cir scope-2.cir scope-3.cir \
	secinc-1.cir secinc-2.cir secinc-3.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	ex1.lib ex2.lib ex3.lib extra3.lib \
	ex4.lib ex4-typical.inc ex4-shared.inc ex4-outer.lib ex4-inner.lib \
	secinc.lib secinc/used.inc secinc/deeper.inc secinc/outer.inc \
	secinc-cmt.lib secinc/c1.inc secinc/c2.inc secinc/c3.inc \
	secinc-first.lib \
	$(TESTS) \
	$(TESTS:.cir=.out)

MAINTAINERCLEANFILES = Makefile.in
