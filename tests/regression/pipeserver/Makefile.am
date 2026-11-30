## Process this file with automake to produce Makefile.in

## ngspice --pipe-server: commands on the standard input, answers on the
## standard output, no terminal and no display.  Each <name>.srv is sent to
## the standard input of a simulator that tests/bin/check_server.sh has
## taken the controlling terminal and DISPLAY away from; the header of that
## driver describes the files beside it (.out, .lines, .flags, .status,
## .watch).  pipe-noterm.srv is 'ngspice -p' in the same surroundings, where
## it used to end in a segmentation fault.
## doc/claude/specs/pipe-server.md

TESTS = serve-basic.srv serve-eof.srv serve-errors.srv serve-circuit.srv \
	serve-fatal.srv serve-watch.srv serve-savedeck.srv pipe-noterm.srv \
	serve-fatal-binmodel.srv

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_server.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	serve-basic.out serve-eof.out serve-errors.out serve-circuit.out \
	serve-fatal.out serve-watch.out serve-watch.watch \
	serve-savedeck.out serve-fatal-binmodel.out \
	pipe-noterm.flags pipe-noterm.lines

CLEANFILES = *.stdout *.stderr srv_*.deck

clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
