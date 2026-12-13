## Process this file with automake to produce Makefile.in

## ngspice --features: what the executable has, one "key=value" on a line
## of the standard output, for a program that asks before it starts a run:
## the version, the build, what was compiled in, the capabilities the
## fork adds, every option that .options takes with its type, its default,
## its unit and what runs when that is not what is set, the analyses and
## the device families. It reads no deck and no init file and looks at no
## other word of the command line. doc/claude/specs/features-switch.md
##
## A test here is a <name>.cli that tests/bin/check_cli.sh reads; the
## header of the driver has the statements. format.cli has the grammar,
## twelve.cli and other-options.cli the options. The two agree-*.cli make
## a second run and hold what the switch says against what a run does:
## the defaults against the listing of the command option after an
## operating point, the features against the full version. The four
## method-*.cli run a deck with each word of option.method.words and with
## one that is not among them. reads-nothing.cli, reads-nothing-env.cli
## and ignored.cli give the switch init files that end a run, no
## environment and a command line full of other words; init-spinit.cli,
## init-spiceinit.cli and env-none.cli show that those statements of the
## driver do to a run what they say, and selftest-checks.cli that its
## checks distinct, all, first and as fail when they should.

TESTS = format.cli twelve.cli other-options.cli \
	agree-option.cli agree-build.cli \
	method-trap.cli method-trapezoidal.cli method-gear.cli \
	method-euler.cli \
	reads-nothing.cli reads-nothing-env.cli ignored.cli \
	init-spinit.cli init-spiceinit.cli env-none.cli \
	help.cli time.cli selftest-checks.cli

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_cli.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	op.cir build.cir home.cir \
	method-trap.cir method-trapezoidal.cir method-gear.cir \
	method-euler.cir \
	quit3.init

# what a failing run leaves behind
CLEANFILES = *.stdout *.stderr *.both *.out2 *.err2 *.seq *.status

clean-local:
	rm -rf *.home *.scripts

MAINTAINERCLEANFILES = Makefile.in
