## Process this file with automake to produce Makefile.in


TESTS = binning-1.cir binning-edges.cir special-names-1.cir instance-defaults.cir bjt-qco-1.cir vdmos-tj-ground.cir vdmos-tj-ground-soa.cir binning-edges-draws.cir vdmos-tempco-ask.cir \
	binning-wnflag.cir version-string-1.cir diode-area.cir \
	binning-wnflag-session.cir binning-model-first.cir

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	$(TESTS:.cir=.out)

MAINTAINERCLEANFILES = Makefile.in
