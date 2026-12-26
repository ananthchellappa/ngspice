## Process this file with automake to produce Makefile.in

## Tests of the OSDI loader (src/osdi/) against Verilog-A models that are
## compiled ahead of time: 'make check' has no Verilog-A compiler, so the
## .osdi files are committed beside their .va sources. README says how they
## were built and what has to be rebuilt when a .va changes.
##
## A test is a command file for 'ngspice -p', as in tests/regression/pipe/,
## and asserts by exit code. The driver is tests/bin/check_osdi.sh, which
## skips the directory on a platform the committed .osdi files were not
## built for.
##
## The hidden-state tests are the ones that fail on a loader that does not
## pass the time step, call accept() or drive the transition() outputs;
## compact-passthrough.cmd and absdelay-tran.cmd hold the paths that such a
## loader already served. short-descriptor.cmd asserts on a message, through
## the .expect file the driver's header describes. absdelay-start.cmd fails
## on a loader whose delay line starts from 0 V instead of from its input.
## absdelay-td.cmd fails on a loader in which a call of absdelay() without
## maxdelay follows its delay instead of keeping the first one, and asserts
## on the warning for a delay that is ignored. absdelay-optran.cmd fails on
## a loader that delays in the transient that looks for an operating point
## ('optran'), or that takes the timepoints of that one for history.
##
## The cross-*.cmd tests and timer.cmd are the ones that fail on a loader
## that does not schedule monitored events: the models load and their events
## never occur. event-kinds.cmd asserts on the message for the event
## function that is not scheduled, cross-firststep.cmd on the warning for
## an event that could not be placed. cross-curved.cmd and
## cross-tolfloor.cmd hold the rule that an event is inside the tolerances
## its module gave or is named in a warning, and timer-tol.cmd holds it for
## timer(); the last two also assert that a warning is absent, and the
## last that one is printed once, through the .absent and .once files the
## driver's header describes. cross-touch.cmd and cross-startzero.cmd hold
## what a crossing is where the expression is exactly zero at a timepoint.
##
## The above-*.cmd tests fail on a loader that does not schedule above(),
## which refuses their model, and on one that schedules it in a transient
## only: above() also occurs in an operating point and in a DC sweep.
## above-dc.cmd and above-run.cmd also hold what a DC sweep does with the
## variables of a module: they last from point to point, and no further.
## above-mixed.cmd is for a circuit with XSPICE event-driven instances,
## whose operating point is found by analog and event-driven passes in
## turn (EVTop()): an event occurs there if its expression is positive in
## the pass that this ends with. Every analysis is held against the same
## one of the analog part with sources in the place of the bridges. It
## fails on a loader that keeps the event of an earlier pass for the
## passes behind it, which has the statement of the event, and the line of
## a display task in it, at an operating point at which the event does not
## occur, and on one that lets the pass behind a pass that a transient has
## found ('optran') start from what the events of that transient assigned
## (doc/codex/issues/0137). It loads digital.cm from the build tree and is
## run in a build with XSPICE only.
##
## finish-tran.cmd, finish-dc.cmd and stop-tran.cmd fail on a loader that
## does not act on $finish and $stop in the statement of an event: the
## analysis runs to its end. They also assert on the messages that name the
## task and the instance.
##
## stop-request.cmd is a stop of the command 'stop' that is met at the
## timepoint where $stop suspends a transient. The simulator does not ask
## for the request of that stop there, and the analysis that was given in
## place of the suspended run took it and was given up. It runs.
## doc/codex/issues/0130
##
## event-flag.cmd fails on a loader that does not set SCHEDULES_EVENTS in
## the flags of eval(). Its model is from a later compiler than the others:
## a module of that one warns, once, if it has events and is evaluated
## without the flag, and the .absent file holds that it does not.
##
## log-messages.cmd holds what the osdi_log callback prints for a module:
## every message whole and once, behind the prefix of its level. It fails
## on a loader that frees the format string of a message that could not be
## formatted. It passes on one that does not free the messages at all: that
## does not show in what is printed, and README says how valgrind is asked.
##
## The named-*.cmd tests fail on a loader that does not schedule named
## events, which refuses their model. named-tran.cmd fails on one that does
## not accept an instance between the evaluation that triggers a named event
## and the one in which it occurs (a count is lost), or that lets an event
## occur more than once at a timepoint (a ring does not end). named-op.cmd
## fails on one that has named events in a transient only, that loses the
## named event of an operating point at the start of the transient, or that
## lets the first step run its length behind a named event of a uic start.
## named-compact.cmd holds the same for a module without hidden state, where
## @(initial_step) triggers its event in every evaluation, and
## named-finish.cmd that $finish and $stop are acted on in the statement of
## a named event. named-transition.cmd fails on a loader that reads what
## accept() reports only behind the last accept of a timepoint, or that
## accepts with a step of 0 between two evaluations: a transition() is lost
## or jumps. named-slew.cmd fails on one that tells the evaluation behind
## such an accept the step of the timepoint once more: slew() moves twice.
##
## teardown-memory.cmd fails on a loader that does not free what a setup
## allocated for an instance when its circuit is removed or parsed again
## ('remcirc', 'reset'), or before the next run of a circuit that stays: the
## history of an absdelay(), the waveform of a transition() with the changes
## that wait, the state of the events. Its part with 1000 instances also
## fails on a ngspice that loses the node words of an instance line or the
## vector CKTrhsAccepted with each circuit. It asserts on the resident size
## of the process over many cycles of load, run and remove, which 'rusage
## space' reports; its header gives the sizes.
##
## The idtref-*.cmd tests are for the reference of a stored quantity. The
## unknown of idt(expr, ic, assert) and of idtmod() is a running integral
## that a reset does not set back, and the module names what its result is
## measured from (MODULEFLAG_REACT_REF, react_ref_off). The second word of
## a name says which part of the loader the test is for.
##
## idtref-lte-*.cmd, the truncation error. idtref-lte-late.cmd,
## idtref-lte-late-compact.cmd (the module without hidden state) and
## idtref-lte-idtmod.cmd fail on a loader that takes the tolerance of the
## truncation error from the unknown, which loosens the time step as the
## unknown grows: a late window is compared with an early one of the same
## run. The other four pass on that loader and are the controls for one
## that takes the tolerance from the result. idtref-lte-floor.cmd fails on
## one without a floor under that tolerance, where the result sits at 0
## ('Timestep too small'), and on one with a floor below the rounding of
## the unknown (timepoints that nothing asks for). idtref-lte-twin.cmd
## fails on one that shortens the steps of a module without a reference:
## it holds the timepoints of a plain idt(). idtref-lte-rerun.cmd fails on
## one that carries something of the reference from one analysis into the
## next, and idtref-lte-self.cmd on one that does not take
## idt(expr, 0, 1), whose reference is the stored quantity itself.
## idtref-lte-mixed.cmd is a fifth control, for the states of a module
## with both kinds of node: a node with a reference has three states and
## one without has two, and the setup, the load and the truncation error
## walk them. It fails on a loader in which the three do not step alike:
## two instances of such a module are compared, number for number, with
## its functions in four modules that have one stored node each.
##
## idtref-load-*.cmd, what the loader reads of a file. idtref-load-short.cmd,
## idtref-load-null.cmd and idtref-load-outside.cmd fail on a loader that
## loads a file whose module has the flag in a descriptor without the
## member, the flag and no array, or an entry outside the instance data;
## they assert on the message, through their .expect files.
## idtref-load-entry.cmd and idtref-load-noflag.cmd pass on a loader that
## does not know the member. The first fails on one that does not ignore
## the entry of a node that stores nothing, the second on one that looks
## at the member of a module without the flag when it loads the file, or
## in the truncation error alone; one that uses the member throughout
## passes it (README, "The numbers that two tests hold").
## idtref-load-flagoff.cmd fails on that one: its library has the flag
## cleared and the entry of a reference left in place. The libraries of
## these six are idtref_hs.osdi with bytes overwritten; README has the
## bytes.
##
## idtref-conv-cubic.cmd, the convergence test. It fails on a loader that
## tests the convergence of the unknown at its own size, which accepts an
## iteration that has not solved the equation of a result that is much
## smaller. A loader that has the tolerance of the truncation error right
## and the convergence test not fails it as well. idtref-conv-floor.cmd
## fails on a loader whose tolerance of that test has no floor at the
## rounding of the unknown: an iterate then has to repeat bit for bit,
## timepoints are rejected by the thousand and the integral stands still.
## Its circuit keeps the result away from every node, since NIconvTest()
## asks the same of a node that holds it, and its measure is a run of the
## same circuit with a small unknown. Its third run, the follower of
## idtref-conv-cubic.cmd with its unknown at 1e10, fails on a loader whose
## floor is above the tolerance of the result, as the floor of the
## truncation error would be.
##
## The initstep-*.cmd tests are for @(initial_step) in a module that is
## compiled with -s and has no hidden state. initstep-nostate.cmd fails on
## a loader that tells INITIAL_STEP only to a module with hidden state:
## the statement never runs. It also fails on one that tells such a module
## at every point of a DC sweep instead of the first. initstep-named.cmd
## fails on the first of these loaders, and on one that tells such a
## module once more in the further evaluation of the first timepoint of a
## transient, in which a named event occurs. initstep-compact.cmd is the
## control: the same modules as compact models, which run the statement
## in every evaluation.
##
## initstep-list.cmd is for @(initial_step) with a list of analyses, in a
## module without hidden state and in its twin with it. It fails on a
## loader that takes the analysis it tells such a module from the mode of
## the load: that one tells "dc" while the operating point of an ac or a
## noise analysis is solved, and "ac" in the load that linearizes an
## operating point, that of 'op' included, so that @(initial_step("ac"))
## runs in 'op' and @(initial_step("dc")) in an ac analysis. It holds the
## five rows of the standard's table in an op, a DC sweep, a transient, an
## ac and a noise analysis, through the outputs, the gains that the
## instances report, and its .expect, .absent and .once files.
##
## analysis-values.cmd is the record of what analysis() returns in an op,
## a DC sweep, a transient, an ac and a noise analysis: in a module that
## waits for INITIAL_STEP, which is told the analysis of the job with it,
## and in its twin without @(initial_step), which is told the flags of the
## mode of the load. It fails on a loader that tells the first what it
## tells the second: "dc" while the operating point of an ac or a noise
## analysis is solved, and "ac" beside "dc" in the load that linearizes an
## operating point. It also fails on one that changes what the twin is
## told. It holds the sum of the analyses that an evaluation was told,
## through the outputs, the sum that the instances report for the last
## load, and its .expect, .absent and .once files.
##
## The finalstep-*.cmd tests are for the warning that the statement under
## @(final_step) never runs. finalstep-warn.cmd fails on a loader that
## warns only of a module with hidden state: a module that is compiled
## with -s and has none waits for FINAL_STEP as well, and is not named.
## finalstep-compact.cmd fails on that loader too: it warns of a compact
## model with hidden state, which runs the statement in every evaluation.
## Both also hold what the warning says, through their .absent and
## .expect files: no line of the statement with -s, lines without.
##
## pz-lowpass.cmd, pz-events.cmd and sens-divider.cmd fail on a loader that
## sets an instance up from the start when a circuit that is set up is set
## up once more, which makes the nodes of the instance again: ngspice ends
## with an internal error, in the analysis behind a pole-zero analysis and
## in a sensitivity analysis itself. pz-lowpass.cmd also holds the poles
## of two low passes, pz-events.cmd that a transient behind a pole-zero
## analysis is the transient before it for modules that keep state, and
## sens-divider.cmd the derivatives of a divider and that of a module
## with nodes of its own.
##
## The strparam-*.cmd tests fail on a ngspice that does not hand a module
## the text between the double quotes as the deck wrote it: one that lower
## cases it with the card in the default case mode, or cuts it at its first
## blank in any mode. strparam-quoted.cmd holds a text with capitals and a
## blank on a model card, and that a text from a .param arrives as it did.
## strparam-list.cmd holds a text that the module limits to a list, which
## such a ngspice can only leave at its default: "pmos" is refused.
## strparam-instance.cmd holds the same for an instance parameter, on the
## instance line and on the model card. strparam-number.cmd fails on one
## that keeps the quotes of a module's cards for such a text and then reads
## a number or an expression in quotes other than before: it holds a
## quoted number, a quoted expression in braces, one with temper and the
## text of a .param. strparam-routes.cmd fails on one that gives the
## capitals back in the default mode only on a card that is one line of
## the deck file: its model cards and instance lines come from a library
## section, one of them through a section that the first names, and from
## a line that ends in two backslashes and the line behind it.
## strparam-blanks.cmd fails on one that makes one blank of a run of blanks
## or of a tab between the quotes, as the reader does on every card: its
## texts have such runs at both ends and inside, and a tab, on model cards
## and instance lines, in the three case modes, after 'reset' and from a
## library section. strparam-comment.cmd fails on one that takes the
## capitals for a text from a comment of the same card that quotes the
## words in other letters: an end-of-line comment ahead of the value, on
## the first line of the card or on a line that continues it, and a
## comment line between its lines. strparam-equals.cmd fails on one that
## looks for the next assignment of a card inside a quoted text
## (doc/codex/issues/0140): its texts have an = with a word behind it, with
## the name of a .param, with brackets and with angle brackets, on model
## cards and instance lines, in two case modes and after 'reset', and
## behind two of them stands an assignment whose value is still computed.
## Three of its model cards give the text without an = in front of it,
## label "text"; one of these texts ends with an =, and the assignment
## behind it is computed as well: the test fails on a reader that takes
## the quote behind that = for one that opens a text. strparam-temper.cmd
## fails on one that takes the word temper in a quoted text for a part of
## an expression in braces (doc/codex/issues/0141): its texts have the
## word between blanks, with capitals, behind a blank at the beginning,
## in front of one at the end and with two blanks on either side, on
## model cards and instance lines, in two case modes and after 'reset',
## and beside five of them stands an expression with temper, which is
## still worked out. In front of two more stands an expression in braces
## without temper, which is numparam's: the test fails on a reader that
## goes back from the word to a brace that is closed again in front of it.
##
## The vecparam-*.cmd tests are for a parameter array of a module, which is
## one parameter with as many values as the array has elements.
## vecparam-brackets.cmd fails on a ngspice that reads the values in
## brackets, k=[0.5 4], for an array of the model only: one that refuses
## them for an array of the instance, on the instance line or on the model
## card that gives it for all the instances of the model. It holds both,
## with blanks and with commas, beside other parameters, on continued
## cards, from a library section, with values from .param and in
## subcircuits, in two case modes, and beside them the forms that were
## always read. vecparam-refused.cmd fails on one that refuses a wrong
## number of values with the message of any value that cannot be used, or
## with "impossible error" for an array of the model without brackets, or
## that reads too many values in double quotes as the first and the last
## one: the message names the parameter, the number of values it takes and
## the number it was given, through the .once, .expect and .absent files,
## and the deck behind the refused ones runs. vecparam-one.cmd, with the
## module vecone.va, is for an array of one element. It fails on a ngspice
## that refuses the one value of such an array of the instance on a model
## card: in brackets, a=[5], which is new, or without them, a=5, where it
## was always read as the one word behind the name. It fails too on one
## whose message says that the array takes "1 values".
##
## intparam-round.cmd is for a number with a fraction that a card or the
## alter and altermod commands give for an integer parameter. It fails on
## a ngspice that takes the integer below the value plus one half, so that
## -2.5 is -2: Verilog-AMS rounds an exact half away from zero, to -3.
## The rule is that of the parser for every device; a Verilog-A module
## prints what arrived.
##
## vecparam-readback.cmd fails on a loader that makes no vector for the
## values of an array parameter that it is asked for: such a ngspice ends
## with a segmentation fault at 'print @nsa[k]', at 'show nsa : k' and at
## a plain 'show nsa' of an instance whose module has an array parameter.
##
## nline-parens.cmd is for an instance line whose nodes stand in
## parentheses. It fails on a ngspice that does not step over a
## parenthesis when it counts the words of such a line: that one does not
## return from the deck, and the time limit of the driver ends the test.
##
## save-text-array.cmd is for a text and an array of an instance among the
## saved values of a run into a rawfile. It fails on a ngspice whose output
## writer leaves the row one value short for the text, so that the file
## cannot be loaded, or writes the number of the elements of the array as
## if it were a real number: each is a column of zeros, with one warning
## that names it, through the .once file.
##
## fatal-setup.cmd, fatal-load.cmd and fatal-event.cmd are for $fatal and
## $finish of the module fatalat.va.
## They fail on a ngspice that reports the task of a module as an error of
## its own: "impossible error - can't occur" behind the line of the
## module. fatal-setup.cmd holds $fatal and $finish in the code that sets
## an instance up, fatal-load.cmd $fatal in an evaluation of an operating
## point analysis that has no other method left, fatal-event.cmd $fatal in
## the statement of a timer in a transient. Through their .once and
## .absent files the line of ngspice names the task and is there once.
## The first two also hold that the analysis has no values and that the
## circuit runs in the same session once the task is not called; the third
## that the transient has no row behind the event and that an operating
## point is solved behind it.
##
## threads-*.cmd are for the way the loader evaluates the instances of a
## module with OpenMP. With nothing set it times the evaluations of the
## module in its first loads behind a setup, on the thread that called,
## and divides the module among the threads from then on if one
## evaluation took long enough to gain from them; where the variable
## osdi_threads_from is set to a number, that number of instances decides
## and nothing is timed. The first four count the threads of their own
## process in /proc/self/status and pass, with a note, where there is
## none and in a build without OpenMP, which 'version -f' tells them;
## each needs a process that has not started a team before, and the
## driver takes the OpenMP variables out of its environment.
## threads-cheap.cmd (3 and 1500 threshold detectors) fails on a loader
## that goes by the number of instances, on one that hands every module
## to the threads, and on one that leaves a module with the threads that
## the variable gave it to in the analysis before. threads-costly.cmd
## (five instances of the module costly.va, whose evaluation is a loop
## of 400 rounds, in three analyses of the one circuit with 1, 2 and 3
## threads) fails on one that goes by the number of instances, on one
## that hands them none, and on one that does not measure anew in every
## analysis.
## threads-all.cmd (osdi_threads_from = 1) and threads-none.cmd (0, and
## the numbers on both sides of the instances of a deck) fail on a loader
## that does not read the variable. threads-results.cmd holds that a run
## gives the same rawfile, byte for byte behind its date, whichever way
## its instances were evaluated.
##
## unconn-op.cmd and unconn-eight.cmd are for the nets of a module that
## nothing is connected to in the instance: unknowns of the circuit that no
## row and no column of the matrix belongs to. They fail on a ngspice whose
## KLU matrix is made of the rows and columns that have elements: one that
## hands the solver the right-hand side of another row where such a net is
## not the last unknown, so that a source of 1 V reads 0 V with no message,
## and that gives the vectors of the solution the length of that matrix,
## which a module with several such nets reads and writes past. They hold
## the operating point, the ac analysis and the transient of the same
## circuit with KLU and with Sparse. With Sparse the nets behind the last
## row of the matrix are checked as well: a ngspice whose solution vectors
## end at that row reads them past the end, and unconn-eight.cmd fails on
## it where that storage does not hold 0.
## unconn-nodeset.cmd has the eight nets beside a .nodeset card and beside
## a .ic card, where the row of the node that the card names is emptied
## column by column: it fails on a ngspice whose Sparse matrix is asked for
## an element in the column of a net that has none, which ends with a
## segmentation fault at the operating point.
##
## The collapse-*.cmd tests are for the ties of a module, V(n1, n2) <+ 0
## and V(n1) <+ 0, which the loader carries out by making the two nets one
## node, or the net the reference node. collapse-ref.cmd fails on a loader
## that takes a net that is the reference node already for a node like the
## others when a later pair names it again, and collapse-twice.cmd on one
## that takes a pair whose two nets are one node already for a new one:
## the nets are at the wrong nodes, the instance is counted one node short
## and its last net has none, with no message. collapse-param.cmd holds
## both for ties under a parameter, on and off in one circuit, among them
## three instances of one model, and behind alter and altermod;
## collapse-reactive.cmd for a capacitor at a tied net, in an ac analysis
## and a transient. collapse-terminal.cmd holds what a terminal among the
## nets of a tie is: the nets are its node, in every order of the pairs,
## and the reference node where the ties name that as well.
##
## A tie between two connected terminals, or between one and the reference
## node, is carried out with a branch of 0 V, whose current is an unknown
## of the instance: the module's own where the module has that current,
## the loader's elsewhere. collapse-open.cmd fails on a loader that leaves
## such a tie open: it holds the potentials of both terminals, the current
## of the source and the current of the tie by its name for five lists of
## ties, for three instances of one model and three uses of a subcircuit
## that has its model card inside, and, through the .once and .absent
## files, which instances have such an unknown and that nothing is printed
## about a tie; its sensitivity analysis fails on one that loses the
## branch in a setup which an analysis makes for itself.
## collapse-branch-alter.cmd fails on a loader that keeps the branch, or
## does not make it, when a parameter switches the tie, behind alter and
## reset. collapse-branch-analyses.cmd fails on one that does not load the
## branch in one of the matrices: the DC sweep, the ac analysis, the
## transient, the transfer function, the noise and the sensitivity analysis
## beside the same network of plain elements, and the pole of a pole-zero
## analysis. collapse-branch-name.cmd fails on a loader that makes a branch
## for every terminal or every tie where the circuit has two of them at one
## node, or between two nodes that another instance has tied, which is a
## singular matrix, on one that takes the current of a tie from a module
## which reads it, on one that does not say so where such a module is left
## with 0 for that current, and on one whose own branch has a current that
## 'save' does not take by its name. collapse-branch-loop.cmd holds what a
## voltage source across such a tie is: a loop of two voltage sources,
## which ngspice calls a singular matrix as it does for two sources side
## by side, with the next circuit solved. All of them run with KLU and
## with Sparse.
##
## tie-source.cmd fails on a loader that takes a current of the module for
## the current of such a tie by what the library says of it alone: the
## library of another compiler says the same of the current of a source
## beside the tie, and the circuit is solved with that source in the place
## of the wire. The loader reads what the module loads in the row and the
## column of the current, ends the analysis with an error where that is
## not 0, and says so once; a branch that is a tie or 1 kOhm is not
## refused, nor one that was a tie in the setup and is a resistor in a
## load behind it, in a sensitivity analysis and in a sweep of the
## temperature; a branch whose tie such a sweep brings back is looked at
## again. tie-source-cur.cmd holds the decks of tiepar.va with the
## library of this fork's compiler, in which the tie gets a branch of the
## loader.
##
## collapse-temp.cmd and collapse-temp-up.cmd are for a tie that
## something switches behind the setup of the circuit: the nodes and
## the branches of an instance stay those of the setup, whatever the
## module says of its ties later. A sweep of the temperature announces
## its temperatures and is set up for them, see sweep-switch.cmd below.
## collapse-temp.cmd has a change that nothing announces: an instance
## is given a temperature or another value of a parameter in a
## transient that is stopped. It fails on a loader that goes on where
## the circuit does not follow the module, with a warning or without a
## word: a tie with a branch of the loader that the module takes back
## or brings on, and an inner net that was made one node with a
## terminal. The transient is not resumed; the error names the first
## such instance of a module, the two nodes and both temperatures
## where they differ, once; and a transient that is run anew has the
## values of the module as it is. It also fails on a loader that sees
## the change only behind a temperature update which something else
## has made, on one that still ends the transient where the instance
## was given back what it was set up with, on one that takes a change
## which switches nothing, or a tie between two terminals at one node
## of the deck, for such a switch, and on one that names a branch
## which the module's own equation carries, an analysis that sets the
## circuit up anew, or a tie that a sensitivity analysis switches by
## moving a parameter. With the library of the release compiler, a branch
## that comes on in a sweep behind a setup without it and whose equation
## is that of a source ends the sweep with the error of tie-source.cmd;
## collapse-temp-up.cmd fails on a loader that goes on there. Each
## library has a test of its own, since a card finds a module by its
## name.
##
## sens-collapse.cmd is for the sensitivity to a parameter whose value in
## the deck makes two nets of a module one node, a resistance of 0: r of
## col_res, which has an inner net at its terminal then. It fails on a
## ngspice that takes the load of the instance with r moved for the
## effect of r, which is 0 where the terminal is at a source and the
## rounding of that load elsewhere: at DC and at two frequencies, with
## the terminal at a source, behind a resistor of the deck, which r is
## in series with, and at the reference node, for two instances in
## series, one of them with a multiplier, with KLU and with Sparse. It
## also holds what the analysis has for the other devices, that a
## second analysis and one behind 'reset' have the same, and the
## operating point behind it. Where no source holds the terminal it
## holds the value for r to 1e-9 of the one worked out by hand, and
## fails on a ngspice that reads what the module has at its inner net
## with r moved, in one number with 1e6 S: off by 4.7e-8 of the value.
##
## sens-apart.cmd is the same for the modules of sensapart.va, which have
## what col_res has not: the tie written with the inner net first, an
## inner net at the reference node, two inner nets behind one terminal,
## an inner net at another inner net that is a node of the circuit, where
## the voltage of that node is asked for beside that of the output,
## charges at the inner net and beside the resistance, and a conductance
## that the module works out in each evaluation. Each value is held to
## 1e-9 of the one worked out by hand, at DC and at two frequencies, with
## KLU and with Sparse, and those of four instances in series on one
## thread and on three. It also holds the 0 for each of two instances
## of ap_term, a tie between two terminals, between the same two nodes:
## the one that is not moved is a tie still. Every part passed on the
## ngspice that it was written on; the head of the file says which
## ngspice each would fail on. The r of ap_eval in 'sens ... ac' is
## held by sens-ac-bias.cmd. sens-apart.absent and sens-collapse.absent
## hold that none of their parameters is said to be not worked out.
##
## sens-ac-bias.cmd is for 'sens ... ac' of a module that is not linear:
## ap_eval with r = 1k, whose conductance hangs on the voltage across it.
## The analysis has the module as it is at the operating point, and the
## value for a parameter whose effect is in the evaluation: rs, the r
## and the multiplier of the module and cb to 1e-8 of the values worked
## out by hand, at three frequencies, with KLU and with Sparse, on one
## thread and on three; and the r and the multiplier of the same module
## where r is 0 and a tie. And the modules of initstep-list.cir are told
## the small-signal analysis in an ac pass, as an ac analysis tells them:
## the output whose gain is 2 where the statement under
## @(initial_step("ac")) ran has the value 2 for the amplitude of the
## source. It fails on a
## ngspice that loads the devices of an ac pass from the vectors of a
## new setup, which has the module with no voltage across it, and on
## one that loads the ac matrix of a module twice from one evaluation,
## which has 0 for r (doc/codex/issues/0123; the tests of the same for
## a diode and for transistors are in tests/regression/pipe/).
##
## sens-terminal.cmd is for a parameter whose value in the deck makes a
## module a tie between two terminals, two nodes of the circuit that a
## branch of 0 V of the simulator holds together: ap_term. The effect of
## its r is a voltage across that branch, r times its current. It fails
## on a ngspice that takes the load of the instance with r moved for the
## effect of r, which is 0: behind a resistor of the deck, at a source,
## behind a current source, with a terminal at the reference node, and
## for two instances in series on one thread and on three, each value to
## 1e-9 of the one worked out by hand, at DC and at two frequencies,
## with KLU and with Sparse. It holds the 0 where that is the value:
## both terminals at one node of the deck, two instances between the
## same two nodes, three in a ring, an ap_term beside a tie_res of
## tieres.va that leans on its branch, and two arms of a star with a
## third instance across their ends. It fails on a ngspice that takes
## the current of a branch for that of the instance which has the
## branch, whatever leans on it, and on one that has 0 for every
## instance of a group of nodes in which one has no branch of its own:
## the third instance of part G is in series with the other two, and
## the third arm of the star of part J is not on the way between the
## ends of the other two. Part K holds the value where the module has a
## resistor at one node of its tie, ap_row with one of its two
## resistances at 0, for which a ngspice that loads the instance has
## the rounding of that load, 3.3 mV per Ohm where -0.375 is right.
##
## sens-lean.cmd is the same for a tie whose branch is the module's own,
## tie_res of tieres.va, which the loads follow: the load of the
## instance with r moved is the current of the branch through r, and
## that is the value where the instance is alone between its two nodes.
## It fails on a ngspice that takes that load for the effect of r where
## another instance leans on the branch, two tie_res or a tie_res and an
## ap_term between the same two nodes: -0.75 mV per Ohm where 0 is
## right. It holds the value of one tie_res alone and of one in series
## with two that lean on each other, and fails there on a ngspice that
## has 0 for every instance whose branch is its module's own.
## tieres_cur.osdi is loaded ahead of sensapart_compact.osdi in it, so
## that tie_res is set up first and has the branch; part I of
## sens-terminal.cmd has the two libraries the other way round.
##
## tie-many.cmd is for the time that the setup takes where many
## instances are a tie between the same two nodes: 40000 ap_term from
## one node to the reference node, written as subcircuits of ten. All
## but one find their two nodes joined, and the setup says of the
## branches on the way between them that another instance leans on
## them, once for all of them. The operating point is to take no longer
## than ten times that of the same 40000 with a node of its own each,
## which has 80002 unknowns in the place of 3, and two seconds. It fails
## on a ngspice that looks for the way once for each such instance,
## over all the instances and branches of the circuit: 45 s to 75 s
## against 0.2 s to 0.3 s on the machine that it was written on. Both
## times are read from 'rusage totalcputime' in the one run.
##
## sens-ring.cmd is for three ties in a ring inside a module, with a
## parameter of its own under each: rp_ring. With one moved the other
## two hold the nets together, and 0 is the value of each. It fails on a
## ngspice that loads the instance with the moved value, which has 1e6 S
## between two nets of one node there and prints the rounding of that
## load, 0.056 V per Ohm where the 1 kOhm of the deck has -0.0004.
##
## sens-unworked.cmd is for a tie that the moved value takes away and
## whose effect the analysis does not work out: one parameter under the
## three ties of a ring (rp_one), a tie among three terminals in a row
## (ap_row), and a tie between two terminals in a circuit that has a
## branch which a sweep of the temperature switches. The parameter has 0,
## with no rounding of a load in it, and one warning in an analysis,
## which names the instance, the module and the parameter:
## sens-unworked.once has each line, once, also for an ac analysis of
## two frequencies, and sens-unworked.absent that no other parameter and
## no other device has one. A parameter with which the module has
## nothing in the place of its ties (rp_open) has 0 and no warning. Each
## analysis has a circuit of its own, written line by line, so that its
## instance has a name of its own. It fails on a ngspice that loads the
## instance, which has a number of the size of 0.07 and no line, and on
## one that has the 0 and says nothing.
##
## sweep-switch.cmd is for a sweep of the temperature across the point at
## which a module switches a tie. The modules are asked ahead of the
## sweep what they join at each of its temperatures, and the circuit is
## set up with a branch for each pair of nodes that is not the same
## throughout: a wire at the points at which the module joins the two,
## and nothing at the others. The test holds the values of every point,
## which are those of an analysis at each temperature alone: a tie
## between two terminals, with a net inside the module and to the
## reference node, up and down, over three points, with a second sweep
## inside and outside, with two instances between the same two nodes,
## which would be a loop of two wires, beside an instance that keeps its
## wire, with a nodeset, in two sweeps of one run, and with a transient
## and a noise analysis behind the sweep in one run, each with KLU and
## with Sparse. It fails on a loader that leaves the circuit as it was
## set up, with or without a warning, on one that closes a loop, on one
## that forgets in a second sweep what the first has found, and on one
## that leaves such a branch behind for the next analysis. Its last part
## has the two modules of swtable.va, whose instances keep the samples
## of a $table_model(), written at each setup or at the initial step:
## asking them ahead what they join, a setup at each temperature of the
## sweep, has to leave every point the samples of an analysis alone.
##
## sweep-switch-file.cmd is the same for the two modules of swfile.va,
## whose $table_model() has its samples in a file. The compiled module
## reads the file itself, in the directory that the simulator runs in:
## the test writes its two files there and removes them. It holds the
## values of a sweep up and down across the switch and of one that
## stays below it, of an analysis at each temperature behind them, and
## of a sweep behind a change of the file, which has the new samples,
## each with KLU and with Sparse. It fails as well on a ngspice that
## hands the module the name of a file without its capitals.
##
## The sched-switch-*.cmd tests are for a schedule of the temperature on
## a transient analysis (param=temp param_vec=[...],
## doc/claude/specs/tran-temperature.md) across the point at which a
## module switches a tie. The schedule is known before the run, as the
## temperatures of a sweep are, and the run follows the module. They
## fail on a ngspice that leaves the circuit as it was set up: the
## module says so in an error at the change, and the run ends there.
## sched-switch-step.cmd holds a step up, a step down and a first pair
## at time 0: the values of the old temperature up to and at the change
## and those of a transient at the new one behind it.
## sched-switch-ramp.cmd holds a ramp with param_step, up and down,
## whose ties are switched at updates between the pairs, and a ramp
## that the final time cuts short, with no pair above the switch before
## it: that one fails on a ngspice that asks the modules ahead at the
## temperatures of the pairs alone.
## sched-switch-charge.cmd holds that a wire which the schedule closes
## between two charged nodes keeps their charge, against the closed form
## of its deck, and that the wire has the current that the two nodes
## exchange in every row behind the first one behind the change, with
## the trapezoidal rule and with Gear: it fails on a ngspice that raises
## the order right behind the step in which the wire closes.
## sched-switch-resume.cmd holds
## that a run which is stopped and resumed before, at, between and
## behind the changes has the rows of the run that was not stopped: it
## fails on a ngspice that takes the temperature of the schedule for a
## change by hand when the run is resumed, and, in its part with
## col_temp, on one that asks the modules ahead once more at a resume.
## sched-switch-none.cmd holds that a schedule which stays on the side
## of the switch that the circuit is on leaves the unknowns of the
## circuit as they are, and so does one whose step across the switch
## stands just behind the final time, which the run does not make; it
## reads their number from 'rusage equations', and its last part holds
## that the number sees a branch where a schedule does switch.
## sched-switch-ahead.cmd holds that asking the modules ahead leaves
## them at the temperature of the circuit where no new setup follows:
## a schedule that switches nothing, with a module whose table is made
## of the temperature, the second of two .tran cards of one run, and a
## .tran card behind a .dc card that sweeps the temperature. It fails on
## a ngspice whose modules are at the last temperature that they were
## asked about until the first update of the schedule.
## sched-switch-hand.cmd is for 'option temp' in a stopped
## transient, which nothing announces: the transient ends where it was
## stopped, with one error that names the instance and says that a
## schedule is the way to have the change followed, and with its plot
## ended. It fails on a ngspice whose step control is left to give up
## behind the error of the module, on one whose error does not name the
## schedule, and on one that leaves the plot open.
## sched-switch-param.cmd is for a pair that a parameter switches, an
## expression of temper or what 'alter' gives an instance in a stopped
## run: a schedule does not follow it, the transient ends at the update
## or at the resume with one error, and that error names no schedule,
## nor does it in a sweep of the temperature. It fails on a ngspice
## whose error names the schedule there, on one that leaves the end of
## a transient with a schedule to the step control, and on one that
## leaves the devices at the temperature of the run when a resume is
## refused.
## sched-switch-threads.cmd is the step up and down for several
## instances of each module, two of them between the same two nodes, on
## three threads. All of them run with KLU and with Sparse.
##
## instance-net.cmd is for a net inside an instance that an analysis is
## given as its output, n1#mid of the divider of unconn.va: tf, sens and
## noise, with KLU and with Sparse, as the first analysis of the circuit,
## behind an operating point and behind a sweep, and tf on a card. It
## fails on a ngspice that makes the name into a node of the netlist
## beside the net of the instance, where the analysis works on a node that
## nothing is connected to (a transfer function of 0 and 1 Ohm), and on
## one whose analysis reads the net through what a command found before
## the circuit was set up again. With the nets of the module tied the
## instance has no net of that name: the analysis ends with an error that
## names it, which the .once file holds, and the circuit is solved behind
## it. The same holds where altermod ties the nets between two analyses,
## and the analysis works again when it unties them.
## tests/regression/pipe/instance-net-analysis.cmd holds the same for a
## diode, with the pole-zero analysis.
##
## The simparamstr-*.cmd tests are for the strings that a module asks the
## simulator for, $simparam$str(). All but the last fail on a ngspice that
## hands a module no strings: the module ends its analysis. The modules of
## simstr.va turn each string into a number at an output.
## simparamstr-analyses.cmd holds analysis_type and analysis_name in an
## operating point, a DC sweep, an AC analysis, a transient and a noise
## analysis that follow each other, twice over, with Sparse and with KLU;
## simparamstr-names.cmd module, instance and path for instances at the top
## level and inside a subcircuit, by a name that is written out, that is a
## parameter and that is a variable, as the default of a parameter, also
## of a module that is set up again when an analysis starts, and in a
## variable that a module keeps from the first point of an analysis;
## simparamstr-cwd.cmd the working directory, which it finds out with a
## command in backquotes, before and after the command cd and in a
## transient that is resumed behind it. simparamstr-threads.cmd fails on a
## loader whose threads tell their instances a name through one list, or
## that tells all instances of a module one name: twelve instances, on one
## thread and on three, and it counts the threads as threads-all.cmd does.
## simparamstr-unknown.cmd holds that a string which ngspice does not have
## ends the analysis of the module that asked, with the text of the
## module, and that the next circuit is solved.
##
## save-flow.cmd fails on a frontend that takes the name of an unknown with
## parentheses of its own, the current flow(br) of a branch of tiepar.va,
## for a function around a name and saves nothing: by the .save card, by
## the save command, inside v() and with a comma in the name. It also holds
## that v() and i() around an ordinary name do what they did.
##
## noise-negative.cmd is for a noise source of a module whose power is
## negative, with the modules of negnoise.va, whose powers are parameters.
## It fails on a ngspice that uses the magnitude of such a power without
## a word: a line names each such source of a model in an analysis, with
## the first instance and the frequency at which the power was negative,
## through the .once and .absent files. Two instances of a model are one
## line and two models two, a second analysis and one behind 'reset' have
## their lines again, and so has each of two .noise cards of one run,
## which share a setup of the circuit: it fails on a loader that names a
## source once for a setup. It also holds that the numbers are those of
## the positive powers, the spectra and the integrated noise, with KLU
## and with Sparse.
## noise-negative-sp.cmd is for the same in the noise of an S-parameter
## analysis, 'sp ... 1', which has the modules hand it the powers through
## a routine of its own and has an arm of its own in the loader. It fails
## on a ngspice that has no line there, or none for the analyses that run
## second and third of the three cards of one run, two S-parameter
## analyses and a noise analysis. It also holds that NF, Rn, NFmin, SOpt
## and the noise matrix of the ports are those of the positive power, and
## that the magnitude of the power is in the matrix in full, with KLU and
## with Sparse.
##
## instparam-default.cmd is for a parameter of the model whose default
## reads a parameter of the instance, p = 2 * w in pdep.va. ngspice
## writes the w of a model card into each instance of the model, as it
## writes the w of an instance line, and the library works p out for each
## instance when it sets the instance up. The test passed on the ngspice
## that it was written on: no loader is known that fails it. It fails
## with a library in which p does not follow the w of the instance, as a
## library of OpenVAF-Reloaded before its commit 5962000d is said to be:
## such an instance has w = 4 and p = 2 (doc/codex/issues/0099; README
## says with which library that was seen). It holds w and p of six
## instances, by their currents and by their output variables: w on the
## model card, on the instance line, on both and on neither, and p given
## beside w; behind alter of w, behind altermod of p and behind reset; on
## one thread and on three, with KLU and with Sparse. Its .expect file
## holds that altermod refuses w, which is no parameter of the model.
##
## sens-kept.cmd is for the sensitivity to such a parameter. The analysis
## asked the model for its value, 2, where the instance works with 8, and
## had the effect of a step from 8 to 2.000002 for the sensitivity: 3e6
## where -1 is right (doc/codex/issues/0122). It fails on a ngspice that
## does not ask the instance, which a library of OpenVAF-Reloaded from
## d6a432af on answers (pdep_inst.osdi and pkept_compact.osdi; README).
## It holds the six instances of instparam-default.cir at DC and at two
## frequencies, the circuit behind the analyses, a second analysis, a
## second parameter that reads the first, one that reads an integer, a
## plain parameter beside them, a .sens card and two threads, with KLU
## and with Sparse.
##
## sens-kept-leftout.cmd is for a library that hands out no value,
## pdep_compact.osdi, and for a parameter that a module replaces where
## it is not given: pk_given of pkept.va, pk_both, whose library hands
## out a value for it that the module does not work with, and pk_pair,
## which is another one where the parameter alone is given and not
## where a second one is given with it. It fails on a ngspice that
## works such a parameter out, on one that makes no trial where the
## library hands out a value, on one that tries the parameters of an
## instance together, and on one that leaves out a parameter whose
## instance works with the value of its model. It holds that the
## parameter is not in the plot, that one line says so for an analysis,
## also for one of two frequencies, and none where the words of the
## command name no such parameter, and that the circuit is what it was.
##
## infotimes-plot.cmd is for the second plot of a transient with a list
## of times, 'Infotimes Snapshot' (doc/claude/specs/tran-infotimes.md,
## section 5): the values of an instance of a Verilog-A module in it are
## its output variables, taken as 'save' takes them. The run ends, the
## plot has its rows, and the two output variables of pk_chain of
## pkept.va have in each row the number of the row of the run. It fails
## on a ngspice that makes no such plot.
##
## The four infotimes-*.cmd behind it hold what that plot has for
## instances of Verilog-A modules (section 5.15 there). All four passed
## on the ngspice that they were written on; what each fails on is said
## at its head, and was tried in a build with a switch for it (section 8
## there). infotimes-values.cmd: which values. The output variables of
## the types real and integer, and no text, no parameter of the instance
## or of the model; the nets inside a module as the plot of a run has
## them; several instances of one module, six modules of three libraries,
## an instance in a subcircuit by its name and by a pattern, two threads;
## an instance without an output variable is named without a warning.
## Its modules iv_meter and iv_inner are infovals.va, which has an output
## variable of each kind. infotimes-temp.cmd: under a schedule of the
## temperature a row has the values of the temperature in force, for an
## output variable that reads $temperature, for an integer, and for one
## that follows a parameter which is an expression of temper; and the
## plot is sound across the temperature at which tie_hot and col_temp
## join two nodes. infotimes-kinds.cmd: a module with hidden state, one
## with a delay and one with noise sources. infotimes-runs.cmd: a run
## that is stopped and resumed, a second line, 'reset', 'alter' and
## 'altermod' between two runs, and a run into a file, binary and in
## letters, whose second plot has what its header says.
##
## resume-cards-off-setup.cmd is a deck with an .ac card and an .op card
## whose run is stopped in the first, and an instance of col_res that
## 'alter' gives a resistance during the stop, which takes its inner net
## off its terminal. A stop holds the run at the analysis that is
## stopped, and the 'resume' begins the cards behind it
## (doc/codex/issues/0135): in the setup that the run has, so the
## operating point is refused as the ac analysis is, with the one error
## of the module. It fails on a ngspice that does the card behind in the
## stopped part, and on one that begins it in the circuit that is not
## what the module is, where it ends in the step control. With KLU and
## with Sparse.
##
## resume-cards-setup.cmd holds what a card gets that the 'resume' begins
## behind the stopped one: the calls of a card of a run. Three decks,
## each stopped in the card that is done first and resumed. Two .tran
## cards of crossor, which keeps its counts from one point to the next:
## the second starts with the variables of the setup, 3 and 1 at its end,
## where it has 9 and 3 if it starts with what the first one left. An .ac
## card with a sweep of the temperature behind it, and one with a
## transient that has a schedule of the temperature, both across the
## 350 K at which tie_hot switches its wire: the circuit is set up once
## more for the card that begins, which has the values of both
## temperatures, where the module ends it with an error if it is not.
## With KLU and with Sparse.
##
## The six display-accept-*.cmd hold when a display task prints
## (doc/codex/issues/0136 and 0094): $strobe, $display, $write and
## $monitor once for each point that an analysis accepts, $debug in every
## iteration.
## disptask.va has a module with one task of each kind and one with a
## task in the analog block and in the statements of two events. Each
## test counts the lines in what the run has printed and compares them
## with the rows of its plots; each fails on a ngspice that prints a text
## when the module hands it over, with several lines for a point and
## lines for timepoints that the transient rejects.
## display-accept-tran.cmd: a transient with rejected timepoints, line by
## line against the times of the plot, and what analysis() returns in
## every iteration of it, in the line of $debug.
## display-accept-points.cmd: an operating point found by iteration, by
## gmin stepping, by source stepping and by a transient, a sweep, the
## analyses that linearize an operating point, the sensitivity analyses,
## a transient with uic, and an operating point analysis that fails,
## which prints no line of them.
## display-accept-again.cmd: two instances, two transients in a row and
## one behind 'reset', with KLU and with Sparse.
## display-accept-threads.cmd: the two instances on two threads, and
## the lines of $debug, which the threads write themselves: one whole
## line of each instance for every iteration. It fails as well on a
## loader that writes the name of the instance and the text of a message
## in two calls, where two threads write their lines into each other.
## display-accept-events.cmd: points with events, a run that is stopped
## at a breakpoint, resumed, and ended by $finish, and a transient with
## uic, whose event of time 0 occurs where that point is accepted: it
## fails on a loader that prints the operating point of a transient
## where CKTop() returns as well.
## display-accept-mixed.cmd: a circuit with XSPICE event-driven instances,
## whose operating point is found by analog and event-driven passes in
## turn (EVTop()). An op, an ac, a noise and a sensitivity analysis print
## the lines of the pass that this ends with, with the voltage of the
## operating point; a transient and a sweep one line for each row; an
## analysis whose passes do not end, or whose first pass has no solution,
## none. It fails on a loader that prints where the first analog pass
## returns, with the voltage of that pass. It loads digital.cm from the
## build tree and is run in a build with XSPICE only.
##
## The ten filetask-*.cmd hold what the loader does with the files of a
## module: $fopen, $fclose and the file tasks $fstrobe, $fdisplay,
## $fwrite, $fmonitor and $fdebug (doc/claude/specs/osdi-file-tasks.md).
## filetask.va has the modules that open their file in every evaluation,
## and filekeep.va two, compiled with hidden state, that open their file
## under @(initial_step) and keep the descriptor. Each test reads the
## files back that its modules have written in the directory of the run,
## which is the build directory, and holds their lines against the rows
## of its plots; each fails on a ngspice that does not fill the three
## entries of the library, where $fopen is 0 and no file is written.
## filetask-tran.cmd: a transient with rejected timepoints: one line of
## each of the four tasks for each row, with the time and the voltage of
## the row, and one of $fdebug for every iteration.
## filetask-points.cmd: an operating point, a DC sweep and an ac
## analysis, one line for each point, and an operating point that is not
## found: the file is there and empty.
## filetask-two.cmd: two instances that write to one name, with one
## thread and with two: the lines of both at every row, the same bytes,
## and whole lines of $fdebug.
## filetask-cycle.cmd: a module that opens, writes and closes in every
## evaluation, one instance and two: one line for each row and instance.
## filetask-runs.cmd: two analysis cards in one 'run', where the second
## appends; an analysis command given twice and one behind 'reset',
## where the file is made anew.
## filetask-resume.cmd: a transient that is stopped and resumed: the
## files are whole at the stop, and at the end they are the files of the
## run that was not stopped, also for the module that only writes to the
## descriptor it has kept.
## filetask-mcd.cmd: multichannel descriptors, two of them or-ed, one
## with the standard output beside it, and the file descriptors of the
## standard streams.
## filetask-refused.cmd: what gives 0, with one warning for the name in
## the run: a file that cannot be opened, a name that is asked for as the
## other kind, a type that is none, and the 31st multichannel file.
## filetask-close.cmd: a write behind $fclose goes nowhere until the
## module opens the name again, in one evaluation and from one timepoint
## to the next, and that open appends.
## filetask-event.cmd: a module that closes its file in the statement of
## a timer and triggers a named event there: what the evaluation for that
## event writes, at the timepoint of the close, goes nowhere until it has
## opened the name again.
##
## The seven setup-once-*.cmd hold how often a message is printed that a
## module issues where it is set up (doc/codex/issues/0138): once where an
## analysis begins, for the two calls of the set-up code that begin it,
## and once more for each later call that tells the module something new.
## setupmsg.va has the module: messages of every level in the set-up of
## its instance, one in the set-up of its model, one in every evaluation,
## and two parameters with which a set-up says something and ends with an
## error. Each test fails on a ngspice that prints what both calls say,
## with two lines of each message where an analysis begins.
## setup-once-op.cmd: an operating point, each line of the set-up once
## through its .once file.
## setup-once-tran.cmd: a transient: each message of the set-up once and
## the line of the evaluation once for each row, counted in what the run
## has printed, as in the three tests below.
## setup-once-again.cmd: an op, a transient behind it and an op behind
## 'reset', with KLU and with Sparse, on one thread and on three.
## setup-once-error.cmd: a set-up that the module ends with $fatal or
## $finish, in the instance and in the model: what was said in that
## set-up, by the call that ended it and by the calls ahead of it, is
## printed once, in the order in which it was said and ahead of the
## error, and the set-up of the analysis that runs behind them says each
## message once. Its first three parts pass on the ngspice that prints
## both calls and fail on one that only drops what the first call says;
## one that drops what a call said which was in order fails them for the
## line of the model.
## setup-once-temp.cmd: a sweep of the temperature, a second temperature,
## a schedule of the temperature and 'alter' in a run that is stopped:
## one line where the analysis begins and one for each later telling.
## setup-once-sens.cmd: a sensitivity analysis: one line where it begins
## and one for each call that it makes for a parameter, the call of the
## model where it comes to the set-up for another matrix among them.
## setup-once-keep.cmd: a module with hidden state (setupkeep.va), which
## is called once more where an analysis or a DC sweep starts, to put its
## variables back: an op, a transient, a sweep, a sweep inside a sweep of
## the temperature and a run of two cards, one line where each begins and
## none for the calls that put the variables back.
##
## The seven monitor-*.cmd hold where $monitor and $fmonitor show their
## text: at the first accepted point of an analysis that reaches the task
## and then only where a value of its list has changed
## (doc/claude/specs/osdi-monitor.md). monitor.va and monkeep.va have a
## $strobe with the same list in front of every $monitor, so the lines
## that $monitor is to show are known from those of $strobe; each test
## holds them line by line and against the numbers that its circuit
## gives, and each fails on a ngspice that does not fill the entry
## osdi_monitor of the library, where $monitor prints at every accepted
## point as $strobe does.
## monitor-points.cmd: an operating point, a DC sweep, the operating
## point of an ac analysis, a transient, an operating point that a
## transient has looked for and a transient that rejects timepoints; a
## value that never changes, one that is another at every point, one that
## changes, stays and changes again, $abstime alone and a text without
## arguments.
## monitor-again.cmd: what was shown is forgotten where an analysis
## begins and nowhere else: three cards of one 'run', two transients in a
## row, a transient that is stopped and resumed, one with 'alter' at the
## stop, one behind 'reset' and one of another circuit behind 'remcirc'.
## monitor-sites.cmd: a task in a loop, where each turn is remembered by
## itself, two tasks with one list, and a task under a condition, which
## keeps what it showed while it is not reached.
## monitor-file.cmd: $fmonitor to a file, to the file that the input
## selects, where a change of the descriptor writes a line, and to the
## descriptor of the standard output.
## monitor-threads.cmd: two instances on one thread and on two, with KLU
## and with Sparse.
## monitor-keep.cmd: a module with hidden state whose variable a timer and
## a named event change: a line in each of the evaluations of such a
## timepoint, and @(initial_step).
## monitor-resume.cmd: $fmonitor to a file that the module opens once, in
## a transient that is stopped and resumed: a call whose value is the one
## shown before the stop writes no line and opens no file again, and one
## whose value 'alter' has changed at the stop is written.
##
## The two inilim-*.cmd hold what $simparam("iniLim") gives a module
## where its set-up code runs (doc/codex/issues/0139): 0, whatever
## analysis ran before, since no iteration runs there. inilim.va has a
## module that keeps nothing and reads the value in the first value of a
## variable, inilimkeep.va one that reads it in an analog initial block
## into a variable that it keeps; the conductance of each says what it
## read, and each prints with $debug what the same call gives in the
## evaluation. Each test fails on a ngspice that takes the value of a
## set-up from the mode of the circuit, which is what the analysis before
## has left: 1 behind a DC sweep.
## inilim-setup.cmd: an op, a sweep, an op, a sweep, two transients, a
## sweep and the card of the deck behind 'reset', with Sparse and with
## KLU: 0 at the set-up of each, and in the evaluations 1 in the first
## of each analysis and 0 in every other one.
## inilim-temp.cmd: a sweep of the temperature, and one around a sweep of
## a source: 0 at every temperature.

TESTS = \
	transition-ramp.cmd transition-delay.cmd transition-queue.cmd \
	transition-interrupt.cmd slew-crossing.cmd peak-hold.cmd \
	compact-passthrough.cmd absdelay-tran.cmd absdelay-start.cmd \
	absdelay-td.cmd absdelay-optran.cmd \
	short-descriptor.cmd \
	cross-sine.cmd cross-lte.cmd cross-samplehold.cmd cross-or.cmd \
	cross-enable.cmd cross-firststep.cmd cross-timepoint.cmd \
	cross-curved.cmd cross-tolfloor.cmd cross-touch.cmd \
	cross-startzero.cmd timer.cmd timer-tol.cmd \
	above-op.cmd above-dc.cmd above-tran.cmd above-uic.cmd above-run.cmd \
	finish-tran.cmd finish-dc.cmd stop-tran.cmd stop-request.cmd \
	log-messages.cmd \
	event-kinds.cmd event-flag.cmd \
	named-tran.cmd named-op.cmd named-compact.cmd named-finish.cmd \
	named-transition.cmd named-slew.cmd \
	teardown-memory.cmd \
	idtref-lte-late.cmd idtref-lte-late-compact.cmd idtref-lte-idtmod.cmd \
	idtref-lte-floor.cmd idtref-lte-twin.cmd idtref-lte-rerun.cmd \
	idtref-lte-self.cmd idtref-lte-mixed.cmd \
	idtref-load-short.cmd idtref-load-null.cmd idtref-load-outside.cmd \
	idtref-load-entry.cmd idtref-load-noflag.cmd idtref-load-flagoff.cmd \
	idtref-conv-cubic.cmd idtref-conv-floor.cmd \
	initstep-nostate.cmd initstep-named.cmd initstep-compact.cmd \
	initstep-list.cmd analysis-values.cmd \
	finalstep-warn.cmd finalstep-compact.cmd \
	pz-lowpass.cmd pz-events.cmd sens-divider.cmd \
	strparam-quoted.cmd strparam-list.cmd strparam-instance.cmd \
	strparam-number.cmd strparam-routes.cmd strparam-blanks.cmd \
	strparam-comment.cmd strparam-equals.cmd strparam-temper.cmd \
	vecparam-brackets.cmd vecparam-refused.cmd vecparam-one.cmd \
	intparam-round.cmd vecparam-readback.cmd \
	nline-parens.cmd \
	save-text-array.cmd \
	fatal-setup.cmd fatal-load.cmd fatal-event.cmd \
	threads-cheap.cmd threads-costly.cmd threads-all.cmd threads-none.cmd \
	threads-results.cmd \
	unconn-op.cmd unconn-eight.cmd unconn-nodeset.cmd \
	collapse-ref.cmd collapse-twice.cmd collapse-param.cmd \
	collapse-reactive.cmd collapse-terminal.cmd collapse-open.cmd \
	collapse-branch-alter.cmd collapse-branch-analyses.cmd \
	collapse-branch-name.cmd collapse-branch-loop.cmd \
	tie-source.cmd tie-source-cur.cmd \
	collapse-temp.cmd collapse-temp-up.cmd sens-collapse.cmd \
	sens-apart.cmd sens-terminal.cmd sens-ring.cmd sens-unworked.cmd \
	sens-lean.cmd tie-many.cmd sens-ac-bias.cmd \
	sweep-switch.cmd sweep-switch-file.cmd \
	sched-switch-step.cmd sched-switch-ramp.cmd sched-switch-charge.cmd \
	sched-switch-resume.cmd sched-switch-none.cmd sched-switch-hand.cmd \
	sched-switch-threads.cmd sched-switch-ahead.cmd sched-switch-param.cmd \
	instance-net.cmd \
	simparamstr-analyses.cmd simparamstr-names.cmd simparamstr-cwd.cmd \
	simparamstr-threads.cmd simparamstr-unknown.cmd \
	save-flow.cmd \
	noise-negative.cmd \
	instparam-default.cmd \
	sens-kept.cmd sens-kept-leftout.cmd \
	infotimes-plot.cmd infotimes-values.cmd infotimes-temp.cmd \
	infotimes-kinds.cmd infotimes-runs.cmd \
	resume-cards-off-setup.cmd resume-cards-setup.cmd \
	display-accept-tran.cmd display-accept-points.cmd \
	display-accept-again.cmd display-accept-threads.cmd \
	display-accept-events.cmd \
	filetask-tran.cmd filetask-points.cmd filetask-two.cmd \
	filetask-cycle.cmd filetask-runs.cmd filetask-resume.cmd \
	filetask-mcd.cmd filetask-refused.cmd filetask-close.cmd \
	filetask-event.cmd \
	setup-once-op.cmd setup-once-tran.cmd setup-once-again.cmd \
	setup-once-error.cmd setup-once-temp.cmd setup-once-sens.cmd \
	setup-once-keep.cmd \
	monitor-points.cmd monitor-again.cmd monitor-sites.cmd \
	monitor-file.cmd monitor-threads.cmd monitor-keep.cmd \
	monitor-resume.cmd \
	inilim-setup.cmd inilim-temp.cmd

# The S-parameter analysis, which --disable-sp leaves out.
if SP_WANTED
TESTS += noise-negative-sp.cmd
endif

# A circuit with event-driven code models, which a build without XSPICE
# (--disable-xspice) does not have. The driver has no way for a test to
# be skipped but for the platform, so the tests are not in the list there.
if XSPICE_WANTED
TESTS += display-accept-mixed.cmd above-mixed.cmd
endif

TESTS_ENVIRONMENT = \
	ngspice_vpath=$(srcdir) \
	NGSPICE_OSDI_DIR=$(srcdir) \
	$(SHELL) $(top_srcdir)/tests/bin/check_osdi.sh $(top_builddir)/src/ngspice

EXTRA_DIST = \
	$(TESTS) README \
	quant.va quant_hs.osdi quant_compact.osdi quant_short.osdi \
	short-descriptor.expect \
	slewlc.va slewlc_hs.osdi \
	peak.va peak_hs.osdi \
	absdelay.va absdelay_compact.osdi \
	quant-ramp.cir quant-delay.cir quant-queue.cir quant-interrupt.cir \
	slewlc.cir peak.cir absdelay.cir \
	absdelay-start.cir absdelay-start-ltra.cir absdelay-start-run.cir \
	absdelay_var.va absdelay_var_compact.osdi \
	absdelay-td.cir absdelay-td-run.cir \
	absdelay-td.expect absdelay-td.once absdelay-td.absent \
	absdelay-optran.expect absdelay-optran.once absdelay-optran.absent \
	cross.va cross_hs.osdi crosstp.va crosstp.osdi \
	timer.va timer_hs.osdi evkinds.va evkinds_hs.osdi \
	above.va above_hs.osdi timertol.va timertol_hs.osdi \
	edge.va edge_hs.osdi evact.va evact_hs.osdi \
	evflag.va evflag_hs.osdi \
	logmsg.va logmsg_hs.osdi \
	nevent.va nevent_hs.osdi nevent_compact.osdi \
	event-kinds.expect cross-firststep.expect \
	cross-tolfloor.expect cross-tolfloor.absent \
	timer-tol.expect timer-tol.absent timer-tol.once \
	cross-startzero.absent \
	finish-tran.expect finish-dc.expect stop-tran.expect \
	stop-request.expect \
	event-flag.absent \
	log-messages.once log-messages.expect \
	named-finish.expect named-compact.expect \
	cross-sine.cir cross-lte.cir cross-samplehold.cir cross-or.cir \
	cross-enable.cir cross-firststep.cir cross-timepoint.cir \
	cross-curved.cir cross-tolfloor.cir cross-touch.cir \
	cross-startzero.cir timer.cir timer-tol.cir \
	above-op.cir above-dc.cir above-tran.cir above-uic.cir above-run.cir \
	finish-tran.cir finish-timer.cir finish-leak.cir finish-op.cir \
	finish-dc.cir stop-dc.cir stop-tran.cir stop-start.cir \
	log-messages.cir \
	evkinds.cir event-flag.cir \
	named-tran.cir named-op.cir named-uic.cir named-uic-alone.cir \
	named-finish.cir \
	named-stop.cir named-transition.cir named-slew.cir \
	teardown-queue.cir teardown-events.cir \
	idtref.va idtref_hs.osdi idtref_compact.osdi \
	idtref-late.cir idtref-idtmod.cir idtref-floor.cir idtref-twin.cir \
	idtref-self.cir idtref_mix.va idtref_mix_hs.osdi idtref-mixed.cir idtref-mixed-sep.cir \
	idtref_short.osdi idtref_null.osdi idtref_outside.osdi \
	idtref_entry.osdi idtref_noflag.osdi idtref_flagoff.osdi \
	idtref-load-short.expect idtref-load-null.expect \
	idtref-load-outside.expect idtref-entry.cir \
	idtref-cubic.cir idtref-ladder.cir \
	initstep.va initstep_hs.osdi initstep_compact.osdi \
	initstep.cir initstep-named.cir \
	initstep-nostate.expect initstep-nostate.absent initstep-named.once \
	isteplist.va isteplist_hs.osdi initstep-list.cir \
	initstep-list.expect initstep-list.absent initstep-list.once \
	anavals.va anavals_hs.osdi analysis-values.cir \
	analysis-values.expect analysis-values.absent analysis-values.once \
	finalstep.va finalstep_hs.osdi finalstep_compact.osdi finalstep.cir \
	finalstep-warn.once finalstep-warn.absent \
	finalstep-compact.expect finalstep-compact.absent \
	pz-lowpass.cir sens-divider.cir \
	strparam.va strparam_hs.osdi \
	strparam-quoted.cir strparam-list.cir strparam-instance.cir \
	strparam-number.cir strparam-routes.cir strparam-routes.lib \
	strparam-quoted.once strparam-quoted.absent \
	strparam-list.once strparam-list.absent \
	strparam-instance.once strparam-instance.absent \
	strparam-number.once strparam-number.absent \
	strparam-routes.once strparam-routes.absent \
	strparam-blanks.cir strparam-blanks-again.cir strparam-blanks.lib \
	strparam-blanks.once strparam-blanks.absent \
	strparam-comment.cir strparam-comment-list.cir \
	strparam-comment.once strparam-comment.absent \
	strparam-equals.cir strparam-equals-reset.cir \
	strparam-equals.once strparam-equals.absent \
	strparam-temper.cir strparam-temper-reset.cir \
	strparam-temper.once strparam-temper.absent \
	vecparam.va vecparam_hs.osdi \
	vecparam-instance.cir vecparam-model.cir \
	vecparam-routes.cir vecparam-routes.lib \
	vecparam-brackets.once vecparam-brackets.absent \
	vecparam-refused.once vecparam-refused.expect vecparam-refused.absent \
	vecone.va vecone_hs.osdi vecparam-one.cir \
	vecparam-one.once vecparam-one.absent \
	intparam-round.cir intparam-round.expect intparam-round.absent \
	vecparam-readback.cir vecparam-readback.expect vecparam-readback.absent \
	nline-parens.cir nline-parens.expect \
	save-text-array.cir save-text-array.once save-text-array.absent \
	fatalat.va fatalat_compact.osdi \
	fatal-setup.cir fatal-setup-finish.cir fatal-load.cir fatal-event.cir \
	fatal-setup.once fatal-setup.absent fatal-setup.expect \
	fatal-load.once fatal-load.absent \
	fatal-event.once fatal-event.absent \
	costly.va costly_compact.osdi \
	threads-few.cir threads-1500.cir threads-costly.cir \
	unconn.va unconn_compact.osdi \
	unconn-mid.cir unconn-last.cir unconn-eight.cir unconn-eight-tied.cir \
	unconn-nodeset.cir unconn-ic.cir \
	collapse.va collapse_compact.osdi \
	collapse-ref.cir collapse-twice.cir collapse-param.cir \
	collapse-reactive.cir collapse-terminal.cir collapse-open.cir \
	collapse-open-sens.cir \
	collapse-terminal.absent \
	collapse-open.once collapse-open.absent \
	collapse-branch-alter.cir collapse-branch-analyses.cir \
	collapse-branch-pz.cir collapse-branch-name.cir collapse-branch-loop.cir \
	collapse-branch-name.once collapse-branch-name.absent \
	collapse-branch-name.expect collapse-branch-loop.expect \
	tiepar.va tiepar_up.osdi tiepar_cur.osdi tieres.va tieres_up.osdi \
	tie-source-par0.cir tie-source-par1.cir tie-source-first.cir \
	tie-source-sw.cir tie-source-res.cir tie-source-temp.cir \
	tie-source-hot.cir \
	tie-source.expect tie-source.once tie-source.absent \
	tie-source-cur.absent \
	save-flow.cir \
	tieres_cur.osdi coltemp.va coltemp_up.osdi \
	collapse-temp.cir collapse-temp-res.cir collapse-temp-two.cir \
	collapse-temp.once collapse-temp.expect collapse-temp.absent \
	collapse-temp-up.expect collapse-temp-up.absent \
	collapse-temp-stop.cir collapse-temp-stop-col.cir \
	collapse-temp-stop-two.cir collapse-temp-stop-res.cir \
	collapse-temp-stop-same.cir \
	sens-collapse.cir sens-collapse-two.cir sens-collapse-ref.cir \
	sens-collapse.absent \
	sensapart.va sensapart_compact.osdi \
	sens-apart-rev.cir sens-apart-ref.cir sens-apart-two.cir \
	sens-apart-inner.cir sens-apart-cap.cir sens-apart-eval.cir \
	sens-apart-pair.cir sens-apart-chain.cir sens-apart.absent \
	sens-ac-bias.cir \
	sens-terminal.cir sens-terminal-src.cir sens-terminal-cur.cir \
	sens-terminal-ref.cir sens-terminal-same.cir sens-terminal-two.cir \
	sens-terminal-lean.cir sens-terminal-ring.cir sens-terminal.absent \
	sens-terminal-star.cir sens-terminal-row.cir \
	sens-lean-two.cir sens-lean-mix.cir sens-lean-one.cir \
	sens-lean-way.cir sens-lean.absent \
	tie-many-same.cir tie-many-own.cir \
	sens-ring.cir sens-ring.absent \
	sens-unworked.once sens-unworked.absent \
	sweep-switch-par.cir sweep-switch-fix.cir sweep-switch-ref.cir \
	sweep-switch-ns.cir sweep-switch-twice.cir \
	sweep-switch-run.cir sweep-switch-noise.cir sweep-switch.absent \
	swtable.va swtable_cur.osdi sweep-switch-table.cir \
	swfile.va swfile_cur.osdi sweep-switch-file.cir \
	sweep-switch-file.absent \
	sched-switch.cir sched-switch-charge.cir sched-switch-rc.cir \
	sched-switch-three.cir sched-switch-cards.cir sched-switch-sweep.cir \
	sched-switch-param.cir \
	sched-switch-step.absent sched-switch-ramp.absent \
	sched-switch-charge.absent sched-switch-resume.absent \
	sched-switch-none.absent sched-switch-threads.absent \
	sched-switch-ahead.absent \
	sched-switch-hand.once sched-switch-hand.expect \
	sched-switch-hand.absent \
	sched-switch-param.once sched-switch-param.expect \
	sched-switch-param.absent \
	resume-cards-off-setup.once resume-cards-off-setup.absent \
	instance-net.cir instance-net-card.cir instance-net-tied.cir \
	instance-net-alter.cir instance-net.once \
	simstr.va simstr_hs.osdi simstr_compact.osdi \
	simparamstr-analyses.cir simparamstr-names.cir simparamstr-threads.cir \
	simparamstr-unknown.cir \
	simparamstr-names.absent simparamstr-threads.absent \
	simparamstr-unknown.expect \
	negnoise.va negnoise_compact.osdi \
	noise-negative.cir noise-negative-models.cir noise-negative-swing.cir \
	noise-negative.once noise-negative.absent \
	noise-negative-sp.cmd noise-negative-sp.cir \
	noise-negative-sp.once noise-negative-sp.absent \
	pdep.va pdep_compact.osdi \
	instparam-default.cir instparam-default.expect \
	pdep_inst.osdi pkept.va pkept_compact.osdi \
	sens-kept.cir sens-kept-card.cir sens-kept-given.cir \
	sens-kept-both.cir sens-kept-pair.cir \
	infotimes-plot.cir \
	infovals.va infovals_compact.osdi \
	infotimes-values.cir infotimes-values.once infotimes-values.absent \
	infotimes-temp.cir infotimes-temp.absent \
	infotimes-kinds-noise.cir infotimes-kinds.absent \
	infotimes-runs.cir \
	disptask.va disptask_compact.osdi \
	display-accept.cir display-accept-tran.once \
	display-accept-tran.absent \
	display-accept-points.cir display-accept-points.expect \
	display-accept-fail.cir \
	display-accept-two.cir \
	display-accept-events.cir display-accept-finish.cir \
	display-accept-events-uic.cir \
	display-accept-events.once \
	display-accept-mixed.cmd display-accept-mixed.cir \
	display-accept-mixed-fail.cir display-accept-mixed-nopoint.cir \
	display-accept-mixed.expect \
	above-mixed.cmd above-mixed.cir above-mixed-ref.cir \
	above-mixed-ring.cir above-mixed-finish.cir \
	above-mixed.expect above-mixed.once above-mixed.absent \
	filetask.va filetask_compact.osdi filekeep.va filekeep_hs.osdi \
	filetask-tran.cir filetask-tran.absent \
	filetask-points.cir filetask-fail.cir \
	filetask-two.cir \
	filetask-cycle.cir filetask-cycle-two.cir \
	filetask-runs.cir filetask-resume.cir \
	filetask-mcd.cir filetask-mcd.absent \
	filetask-refused.cir filetask-many.cir \
	filetask-refused.once filetask-refused.absent \
	filetask-close.cir filetask-close.absent \
	filetask-event.cir filetask-event.once filetask-event.absent \
	setupmsg.va setupmsg_compact.osdi \
	setup-once.cir setup-once-bad.cir \
	setup-once-op.once setup-once-op.expect \
	setup-once-error.once setup-once-error.expect \
	setup-once-error.absent \
	setup-once-temp.once \
	setupkeep.va setupkeep_hs.osdi \
	setup-once-keep.cir setup-once-keep.expect setup-once-keep.once \
	monitor.va monitor_compact.osdi monkeep.va monkeep_hs.osdi \
	monitor-val.cir monitor-cards.cir monitor-reject.cir \
	monitor-site.cir monitor-file.cir monitor-keep.cir \
	monitor-resume.cir \
	monitor-points.expect monitor-threads.expect \
	inilim.va inilim_compact.osdi inilimkeep.va inilimkeep_hs.osdi \
	inilim.cir

# The driver keeps the output of a failing test for the reader.
# teardown-memory.cmd reads the report of 'rusage space' from a file,
# idtref-conv-floor.cmd that of 'rusage rejected' and 'rusage traniter',
# the first four threads-*.cmd and simparamstr-threads.cmd that of
# 'version -f'. sweep-switch-file.cmd writes the two files of its tables.
# sched-switch-none.cmd reads the report of 'rusage equations' from a file,
# instparam-default.cmd that of 'version -f'. sens-kept.cmd reads the list
# of the vectors of a plot from a file, and sens-kept-leftout.cmd that and
# what each of its analyses printed. The four infotimes-*.cmd behind
# infotimes-plot.cmd read what 'display' and 'show' print from a file, and
# infotimes-runs.cmd writes a rawfile. display-accept-tran.cmd reads the
# reports of 'rusage rejected' and 'rusage totiter' from a file, and
# display-accept-threads.cmd that of 'rusage totiter'. The ten
# filetask-*.cmd read the files that their modules write, all of them
# named filetask-*.tmp, monitor-file.cmd the two named
# monitor-file-*.tmp and monitor-resume.cmd the three named
# monitor-resume-*.tmp. monitor-points.cmd reads the report of 'rusage
# rejected' from a file.
CLEANFILES = *.log teardown-memory.tmp idtref-conv-floor.tmp \
	save-text-array.raw threads-results.raw \
	threads-cheap.tmp threads-costly.tmp threads-all.tmp threads-none.tmp \
	simparamstr-threads.tmp \
	sweep-switch-file.tbl Sweep-Switch-File-2.tbl \
	sched-switch-none.tmp \
	instparam-default.tmp tie-many.tmp \
	sens-kept.tmp sens-kept-leftout-*.tmp \
	infotimes-values.tmp infotimes-temp.tmp infotimes-kinds.tmp \
	infotimes-runs.tmp infotimes-runs.raw \
	display-accept-tran.tmp display-accept-threads.tmp \
	filetask-*.tmp monitor-file-*.tmp monitor-resume-*.tmp \
	monitor-points.tmp

# the HOME of a run that was stopped before the driver had removed it
clean-local:
	rm -rf *.home

MAINTAINERCLEANFILES = Makefile.in
