## Process this file with automake to produce Makefile.in

## ngspice --features: what the executable has, one "key=value" on a line
## of the standard output, for a program that asks before it starts a run:
## the version, the build, what was compiled in, the capabilities the
## fork adds, every option that .options takes with its type, its default,
## its unit and what runs when that is not what is set, or what its word
## changes that is no option of its own, the analyses and the device
## families. It reads no deck and no init file and looks at no other word
## of the command line. doc/claude/specs/features-switch.md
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
##
## The two tran-temp-*.cli are here for the driver: their subject is what a
## run prints once and what it does not print, which no other driver
## counts. A transient analysis can be given a schedule of the temperature
## (doc/claude/specs/tran-temperature.md, capability.tran-temp in
## format.cli). tran-temp-said.cli holds that one line says so and none
## for an update, tran-temp-option.cli that 'option temp' in a run that is
## stopped steps the temperature and says so once. The values of a
## schedule are in tests/regression/temper, tran-temp-*.cir.
##
## The three tran-infotimes-*.cli are here for the driver too. A transient
## with a list of times has a second plot of the values at those times
## (doc/claude/specs/tran-infotimes.md, capability.tran-infotimes in
## format.cli). tran-infotimes-raw.cli holds the rawfile of
## 'ngspice -b -r' with both plots and that the run prints for the second
## one nothing, tran-infotimes-quiet.cli that a value which a device does
## not give is left out of the plot without a word,
## tran-infotimes-askquit.cli that 'quit' in a session with 'askquit'
## does not ask for the second plot. The rows and the values of the plot
## are in tests/regression/infotimes, infotimes-plot*.cir.
##
## limit-words.cli holds the two lines limit.command-words and
## limit.tran-words against a run: 'ac' with as many words as the first
## says is taken and with one more is refused, with that number in the
## error, and 'tran' with more runs (doc/codex/issues/0124).
##
## tran-cards-raw.cli holds the rawfile of 'ngspice -b -r' on a deck with
## three equal .tran cards: three plots, each with as many points as a
## line 'tran' with the same values in the control section of the deck,
## which stands on the corners of its sources (doc/codex/issues/0126).
## That the runs are the same row by row is in tests/regression/misc,
## tran-cards.cir.

TESTS = format.cli twelve.cli other-options.cli \
	agree-option.cli agree-build.cli \
	method-trap.cli method-trapezoidal.cli method-gear.cli \
	method-euler.cli \
	reads-nothing.cli reads-nothing-env.cli ignored.cli \
	init-spinit.cli init-spiceinit.cli env-none.cli \
	help.cli time.cli selftest-checks.cli \
	tran-temp-said.cli tran-temp-option.cli \
	tran-infotimes-raw.cli tran-infotimes-quiet.cli \
	tran-infotimes-askquit.cli \
	limit-words.cli tran-cards-raw.cli

TESTS_ENVIRONMENT = ngspice_vpath=$(srcdir) $(SHELL) $(top_srcdir)/tests/bin/check_cli.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) \
	op.cir build.cir home.cir \
	method-trap.cir method-trapezoidal.cir method-gear.cir \
	method-euler.cir \
	quit3.init \
	tran-temp-run.cir tran-temp-tc.cir \
	tran-temp-said.cmd tran-temp-option.cmd \
	tran-infotimes-raw.cir tran-infotimes-quiet.cir \
	tran-infotimes-quiet.cmd tran-infotimes-askquit.cmd \
	limit-words.cmd tran-cards-raw.cir

# what a failing run leaves behind, and the log of the MOS model of
# level 10 in tran-infotimes-quiet.cir
CLEANFILES = *.stdout *.stderr *.both *.out2 *.err2 *.seq *.status \
	tran-infotimes-raw.raw tran-infotimes-askquit.raw b4soiv1check.log \
	tran-cards-raw.raw

clean-local:
	rm -rf *.home *.scripts

MAINTAINERCLEANFILES = Makefile.in
