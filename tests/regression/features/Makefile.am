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
## tran-infodevices-raw.cli is the rawfile of a card that names one
## device, infodevices=[r1] (capability.tran-infodevices in format.cli):
## the second plot has the values of that device alone, and its header
## the counts of what is written. The three tran-infodevices-case-*.cli
## hold that a name is held against the circuit by the rule of the case
## mode: one deck under fold, preserve and distinguish.
## tran-infodevices-case-typed.cli sends such a line to 'ngspice -p' in
## capitals: a line that is typed has not passed the reader of the deck,
## which makes the lines of a deck lower case without a case mode.
## tran-infodevices-codemodel.cli holds that a code model which has no
## value in the plot can be named, and gets no warning; only in a build
## with XSPICE. tran-infotimes-guard.cli and
## tran-infotimes-guard-raw.cli hold the one warning for a second plot
## that is estimated above 256 MB, in memory and for a run into a file,
## with its numbers, and that a plot below that gets none; their circuit,
## a chain of 500 inverters, is tran-infotimes-guard.inc.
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
##
## The three subckt-twice-*.cli are here for the driver as well: a deck
## that defines a subcircuit more than once gets a warning on the
## standard error for each later definition, and no other driver counts
## the lines of that stream (doc/codex/issues/0143).
## subckt-twice-warning.cli holds the three warnings of a deck with five
## definitions of two names and the current of the first definitions,
## subckt-twice-warning-hsa.cli the same under the compatibility mode
## hsa, and subckt-twice-probe.cli that .probe names the currents into
## such a subcircuit by the pins of the first definition. The values of
## more such decks are in tests/regression/pipe, subckt-twice.cmd.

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
	tran-infodevices-raw.cli \
	tran-infodevices-case-fold.cli tran-infodevices-case-preserve.cli \
	tran-infodevices-case-distinguish.cli \
	tran-infodevices-case-typed.cli \
	tran-infotimes-guard.cli tran-infotimes-guard-raw.cli \
	limit-words.cli tran-cards-raw.cli \
	subckt-twice-warning.cli subckt-twice-warning-hsa.cli \
	subckt-twice-probe.cli redirect-lost-pipe.cli

# A circuit with a code model: the model is loaded from the build tree.
if XSPICE_WANTED
TESTS += tran-infodevices-codemodel.cli
endif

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
	tran-infodevices-raw.cir tran-infodevices-case.cir \
	tran-infodevices-case-typed.cmd \
	tran-infodevices-codemodel.cli tran-infodevices-codemodel.cir \
	tran-infotimes-guard.cir tran-infotimes-guard-raw.cir \
	tran-infotimes-guard.inc \
	limit-words.cmd tran-cards-raw.cir \
	subckt-twice-warning.cir subckt-twice-probe.cir \
	redirect-lost.cmd

# what a failing run leaves behind, and the log of the MOS model of
# level 10 in tran-infotimes-quiet.cir
CLEANFILES = *.stdout *.stderr *.both *.out2 *.err2 *.seq *.status \
	tran-infotimes-raw.raw tran-infotimes-askquit.raw b4soiv1check.log \
	tran-cards-raw.raw tran-infodevices-raw.raw \
	tran-infotimes-guard-raw.raw

clean-local:
	rm -rf *.home *.scripts

MAINTAINERCLEANFILES = Makefile.in
