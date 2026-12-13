* The option accuracy acts on the transient analysis and on no other
*
* A preset scales RELTOL (doc/claude/specs/accuracy.md), and RELTOL is the
* tolerance of every analysis: of the operating point, of each point of a
* dc sweep, of the operating point that an ac, a transfer function and a
* noise analysis start from. Those are to run with RELTOL as it is set,
* also when they are in one deck with a transient and all of them are
* started by one 'run'. The analyses of such a run share the circuit, and
* they run in a fixed order whatever the order of the cards is: ac, dc,
* op, tran, pz, tf, disto, noise. So the preset is put on for the
* transient alone and taken back behind it; .tf and .noise stand here for
* the analyses that follow the transient, and they would be run with the
* scaled RELTOL if it were not taken back.
*
* The circuit, accuracy-rc.inc, has a diode that conducts at the operating
* point, and each of these analyses has other numbers with another RELTOL:
* with reltol=1e-4 in the place of 1e-3 the dc sweep moves by up to 4e-4 V,
* the ac analysis and the transfer function by 4e-6, and the noise spectrum
* by some 1e-14 of its 1e-9.
*
* Two decks, one with accuracy=conservative and one without, each with
* .ac, .dc, .tran, .tf and .noise cards and started by 'run'. Then the
* same two circuits without analysis cards, and the analyses typed as
* commands, the transient first. In both parts:
*
*   - the transient of the deck with the preset has another number of rows
*     than the one without: the preset was in force, and what follows is
*     not the comparison of two runs of today;
*   - v(out) of the dc sweep, v(out) of the ac analysis, the transfer
*     function and the output noise (its spectrum in the first part, its
*     integral in the second) are the same number in every row with and
*     without the preset.
*
* The two runs are the first analyses of the session, so their plots have
* the numbers 1 and 2, but for the noise analysis, which leaves two plots,
* the spectrum first: noise1 and noise3. The plots of the commands are
* numbered less plainly, and their names are kept in variables as they are
* made (accuracy-ran.sp holds that each command left one); the plot that
* is current behind a noise command is the integrated noise. Each number
* that a check reads is seeded with a value that fails, so a plot or a
* vector that is not there fails it, and the rows are judged one by one,
* so a row that is no number does not pass.
*
* It fails on a ngspice without the option at the first check: the word is
* no option, both decks run the transient of today, "the transient with
* accuracy=conservative has the number of rows of the one without".

set prompt = ""
set num_threads = 1
let rows = 0
let c = 0

* --- started by run: plots 1 with the preset, plots 2 without
circbyline accuracy: conservative, five analyses
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .noise v(out) v1 dec 2 0.01 10
circbyline .tf v(out) v1
circbyline .tran 5 200
circbyline .dc v1 1 5 0.5
circbyline .ac dec 2 0.01 10
circbyline .end
run

circbyline accuracy: no option, five analyses
circbyline .include accuracy-rc.inc
circbyline .noise v(out) v1 dec 2 0.01 10
circbyline .tf v(out) v1
circbyline .tran 5 200
circbyline .dc v1 1 5 0.5
circbyline .ac dec 2 0.01 10
circbyline .end
run

let const.rows = 0
let const.rows = length(tran1.time) - length(tran2.time)
if not (0.5 < abs(const.rows))
  echo "ERROR: run: the transient with accuracy=conservative has the number of rows of the one without"
  quit 1
end

let const.rows = -1
let const.rows = length(dc1.v(out)) - 9
if not (abs(const.rows) < 0.5)
  echo "ERROR: run: the dc sweep with accuracy=conservative has not 9 rows"
  quit 1
end
let const.rows = -1
let const.rows = length(dc2.v(out)) - 9
if not (abs(const.rows) < 0.5)
  echo "ERROR: run: the dc sweep without the option has not 9 rows"
  quit 1
end
let const.c = 0
let const.c = vecmin((dc1.v(out) - dc2.v(out)) eq 0)
if not (0.5 < const.c)
  print dc1.v(out) dc2.v(out)
  echo "ERROR: run: v(out) of the dc sweep is not the same with accuracy=conservative as without"
  quit 1
end

let const.rows = -1
let const.rows = length(ac1.v(out)) - 7
if not (abs(const.rows) < 0.5)
  echo "ERROR: run: the ac analysis with accuracy=conservative has not 7 rows"
  quit 1
end
let const.rows = -1
let const.rows = length(ac2.v(out)) - 7
if not (abs(const.rows) < 0.5)
  echo "ERROR: run: the ac analysis without the option has not 7 rows"
  quit 1
end
let const.c = 0
let const.c = vecmin(abs(ac1.v(out) - ac2.v(out)) eq 0)
if not (0.5 < const.c)
  print ac1.v(out) ac2.v(out)
  echo "ERROR: run: v(out) of the ac analysis is not the same with accuracy=conservative as without"
  quit 1
end

let const.c = 0
let const.c = vecmin((tf1.transfer_function - tf2.transfer_function) eq 0)
if not (0.5 < const.c)
  print tf1.transfer_function tf2.transfer_function
  echo "ERROR: run: the transfer function, which follows the transient, is not the same with accuracy=conservative as without"
  quit 1
end

let const.rows = -1
let const.rows = length(noise1.onoise_spectrum) - 7
if not (abs(const.rows) < 0.5)
  echo "ERROR: run: the noise analysis with accuracy=conservative has not 7 rows"
  quit 1
end
let const.rows = -1
let const.rows = length(noise3.onoise_spectrum) - 7
if not (abs(const.rows) < 0.5)
  echo "ERROR: run: the noise analysis without the option has not 7 rows"
  quit 1
end
let const.c = 0
let const.c = vecmin((noise1.onoise_spectrum - noise3.onoise_spectrum) eq 0)
if not (0.5 < const.c)
  print noise1.onoise_spectrum noise3.onoise_spectrum
  echo "ERROR: run: the noise spectrum, which follows the transient, is not the same with accuracy=conservative as without"
  quit 1
end

* --- typed as commands: the names of the plots are kept
set acc_before = "$curplot"
circbyline accuracy: conservative, the commands
circbyline .include accuracy-rc.inc
circbyline .options accuracy=conservative
circbyline .end
tran 5 200
source accuracy-ran.sp
set p_tran = "$curplot"
dc v1 1 5 0.5
source accuracy-ran.sp
set p_dc = "$curplot"
ac dec 2 0.01 10
source accuracy-ran.sp
set p_ac = "$curplot"
tf v(out) v1
source accuracy-ran.sp
set p_tf = "$curplot"
noise v(out) v1 dec 2 0.01 10
source accuracy-ran.sp
set p_noise = "$curplot"

circbyline accuracy: no option, the commands
circbyline .include accuracy-rc.inc
circbyline .end
tran 5 200
source accuracy-ran.sp
set n_tran = "$curplot"
dc v1 1 5 0.5
source accuracy-ran.sp
set n_dc = "$curplot"
ac dec 2 0.01 10
source accuracy-ran.sp
set n_ac = "$curplot"
tf v(out) v1
source accuracy-ran.sp
set n_tf = "$curplot"
noise v(out) v1 dec 2 0.01 10
source accuracy-ran.sp
set n_noise = "$curplot"

let const.rows = 0
let const.rows = length({$p_tran}.time) - length({$n_tran}.time)
if not (0.5 < abs(const.rows))
  echo "ERROR: commands: the transient with accuracy=conservative has the number of rows of the one without"
  quit 1
end

let const.rows = -1
let const.rows = length({$p_dc}.v(out)) - 9
if not (abs(const.rows) < 0.5)
  echo "ERROR: commands: the dc sweep with accuracy=conservative has not 9 rows"
  quit 1
end
let const.rows = -1
let const.rows = length({$n_dc}.v(out)) - 9
if not (abs(const.rows) < 0.5)
  echo "ERROR: commands: the dc sweep without the option has not 9 rows"
  quit 1
end
let const.c = 0
let const.c = vecmin(({$p_dc}.v(out) - {$n_dc}.v(out)) eq 0)
if not (0.5 < const.c)
  print {$p_dc}.v(out) {$n_dc}.v(out)
  echo "ERROR: commands: v(out) of the dc sweep is not the same with accuracy=conservative as without"
  quit 1
end

let const.rows = -1
let const.rows = length({$p_ac}.v(out)) - 7
if not (abs(const.rows) < 0.5)
  echo "ERROR: commands: the ac analysis with accuracy=conservative has not 7 rows"
  quit 1
end
let const.rows = -1
let const.rows = length({$n_ac}.v(out)) - 7
if not (abs(const.rows) < 0.5)
  echo "ERROR: commands: the ac analysis without the option has not 7 rows"
  quit 1
end
let const.c = 0
let const.c = vecmin(abs({$p_ac}.v(out) - {$n_ac}.v(out)) eq 0)
if not (0.5 < const.c)
  print {$p_ac}.v(out) {$n_ac}.v(out)
  echo "ERROR: commands: v(out) of the ac analysis is not the same with accuracy=conservative as without"
  quit 1
end

let const.c = 0
let const.c = vecmin(({$p_tf}.transfer_function - {$n_tf}.transfer_function) eq 0)
if not (0.5 < const.c)
  print {$p_tf}.transfer_function {$n_tf}.transfer_function
  echo "ERROR: commands: the transfer function is not the same with accuracy=conservative as without"
  quit 1
end

let const.c = 0
let const.c = vecmin(({$p_noise}.onoise_total - {$n_noise}.onoise_total) eq 0)
if not (0.5 < const.c)
  print {$p_noise}.onoise_total {$n_noise}.onoise_total
  echo "ERROR: commands: the output noise, integrated, is not the same with accuracy=conservative as without"
  quit 1
end

quit 0
