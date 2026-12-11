## Analog code-model AC Jacobian regression.
TESTS = switch-ac.cir stb-xspice.cir stb-term-poly.cir codemodel-after-circuit.cir
TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) ngspice_scripts=. $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice
EXTRA_DIST = $(TESTS) $(TESTS:.cir=.out)
CLEANFILES = *.stblog *.stberr
MAINTAINERCLEANFILES = Makefile.in
