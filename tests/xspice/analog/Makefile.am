## Analog code-model AC Jacobian regression.
##
## filesource-equals.cir is a string parameter of a code model whose text
## has an = with a word behind it (doc/codex/issues/0140): the name of the
## file of a filesource, filesource-equals-mode=fast.txt. It fails on a
## ngspice that looks for the next assignment of the card inside the
## quotes: the word is computed as an expression, and the deck is not run.
## The card of its second model gives the name without an = in front of
## it, file "name".
TESTS = switch-ac.cir stb-xspice.cir stb-term-poly.cir codemodel-after-circuit.cir \
	filesource-equals.cir
TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) ngspice_scripts=. $(SHELL) $(top_srcdir)/tests/bin/check.sh $(top_builddir)/src/ngspice
EXTRA_DIST = $(TESTS) $(TESTS:.cir=.out) filesource-equals-mode=fast.txt
CLEANFILES = *.stblog *.stberr
MAINTAINERCLEANFILES = Makefile.in
