/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Wayne A. Christopher, U. C. Berkeley CAD Group
**********/

/*
 * Circuit simulation commands.
 */

#include "ngspice/ngspice.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/ftedev.h"
#include "ngspice/ftedebug.h"
#include "ngspice/dvec.h"
#include "ngspice/trandefs.h"
#include "ngspice/hash.h"

#include "circuits.h"
#include "runcoms2.h"
#include "runcoms.h"
#include "variable.h"
#include "breakp.h"
#include "breakp2.h"
#include "plotting/graf.h"
#include "spiceif.h"
#include "outitf.h"
#include "numparam/numpaif.h"
#include "inpc_stb.h"

#include "ngspice/inpdefs.h"

#if defined(XSPICE) && (defined(SIMULATOR) || defined(SHARED_MODULE))
#include "ngspice/evtproto.h"
#endif

extern void line_free_x(struct card *deck, bool recurse);
extern INPmodel *modtab;
extern NGHASHPTR modtabhash;
extern int DCtran_step_quit(CKTcircuit* ckt);

#ifdef SHARED_MODULE
extern void exec_controls(wordlist *newcontrols);
#endif

#define line_free(line, flag)                   \
    do {                                        \
        line_free_x(line, flag);                \
        line = NULL;                            \
    } while(0)


/* Continue a simulation. If there is non in progress, this is the
 * equivalent of "run".
 *
 * The command says how it ended as the command that began the run does
 * (dosim(), runcoms.c). sim_status is 0 while the run goes on and behind a
 * part that was stopped again or reached the end, and 1 behind a part that
 * was aborted: a deck reads the variable behind the command, and a batch
 * run at its end. A resume that leaves the run short of its end, or does
 * not begin, is a command that failed ('endreply'). Where it does not
 * begin sim_status is left as it is, as 'tran' and 'run' leave it there.
 * 'step' is this command for a number of time points. Where no run is in
 * progress the 'run' that is started says all of this for itself. A line
 * of either command that has a word too many is not run and leaves 1, as
 * such a line of 'tran' or 'run' (sim_refused(), runcoms.c).
 * doc/codex/issues/0129
 */

/* This is a hack to tell iplot routine to redraw the grid and initialize
   the display device
*/

bool resumption = FALSE;


/* The .measure lines of the circuit behind a 'resume' that has brought
 * the run to its end: they are evaluated and printed as they are at the
 * end of a run that was not stopped (dosim(), runcoms.c), the lines of
 * the analysis that came last, on all the rows of its plot. The part
 * that was stopped has printed them for the rows it had, and a part that
 * is stopped again prints none.
 *
 * They are evaluated on the plot of that analysis, which the output
 * writer knows (OUTmeasPlot(), outitf.c). At the end of a run that was
 * not stopped it is the plot in use. Here it need not be: a command may
 * have made another plot the one in use while the run was stopped, and a
 * loop-gain analysis that the run begins behind the stopped one, which
 * takes no .measure lines, has a plot of its own. So that plot is put in
 * use for the lines, and the plot that was in use is put back. Where the
 * analysis has written its rows into a file there is no plot of it, and
 * no line is evaluated.
 * doc/codex/issues/0134
 */
static void
resume_measure(void)
{
    struct plot *cur = plot_cur, *pl;

    if (!ft_curckt->ci_last_an || !ft_curckt->ci_meas)
        return;

    pl = OUTmeasPlot();
    if (!pl)
        return;

    if (pl != cur)
        plot_setcur(pl->pl_typename);
    do_measure(ft_curckt->ci_last_an, FALSE);
    if (pl != cur)
        plot_setcur(cur->pl_typename);
}


void
com_resume(wordlist *wl)
{
    struct dbcomm *db;
    int err;
    int status = 0;

    /*rawfile output saj*/
    bool dofile = FALSE;
    char buf[BSIZE_SP];
    bool ascii = AsciiRawFile;
    /*end saj*/

    NG_IGNORE(wl);

    /*saj fix segment*/
    if (!ft_curckt) {
        fprintf(cp_err, "Error: there aren't any circuits loaded.\n");
        cp_cmd_failed();
        return;
    } else if (ft_curckt->ci_ckt == NULL) { /* Set noparse? */
        fprintf(cp_err, "Error: circuit not parsed.\n");
        cp_cmd_failed();
        return;
    }
    /*saj*/

    if (ft_curckt->ci_inprogress == FALSE) {
        fprintf(cp_err, "Note: run starting\n");
        com_run(NULL);
        return;
    }
    ft_curckt->ci_inprogress = TRUE;
    ft_setflag = TRUE;

    reset_trace();
    for (db = dbs, resumption = FALSE; db; db = db->db_next)
        if (db->db_type == DB_IPLOT || db->db_type == DB_IPLOTALL)
            resumption = TRUE;

    /*rawfile output saj*/
    if (last_used_rawfile)
        dofile = TRUE;

    if (cp_getvar("filetype", CP_STRING, buf, sizeof(buf))) {
        if (eqc(buf, "binary"))
            ascii = FALSE;
        else if (eqc(buf, "ascii"))
            ascii = TRUE;
        else
            fprintf(cp_err,
                    "Warning: strange file type \"%s\" (using \"ascii\")\n", buf);
    }

    if (dofile) {
        if (!last_used_rawfile)
            rawfileFp = stdout;
#if defined(__MINGW32__) || defined(_MSC_VER)
        /* ask if binary or ASCII, open file with w or wb   hvogt 15.3.2000 */
        else if (ascii) {
            if ((rawfileFp = fopen(last_used_rawfile, "a")) == NULL) {
                perror(last_used_rawfile);
                ft_setflag = FALSE;
                cp_cmd_failed();
                return;
            }
        } else if (!ascii) {
            if ((rawfileFp = fopen(last_used_rawfile, "ab")) == NULL) {
                perror(last_used_rawfile);
                ft_setflag = FALSE;
                cp_cmd_failed();
                return;
            }
        }
        /*---------------------------------------------------------------------------*/
#else
        else if (!(rawfileFp = fopen(last_used_rawfile, "a"))) {
            perror(last_used_rawfile);
            ft_setflag = FALSE;
            cp_cmd_failed();
            return;
        }
#endif
        rawfileBinary = !ascii;
    } else {
        rawfileFp = NULL;
    } /* if dofile */

    /*end saj*/

    cp_vset("sim_status", CP_NUM, &status);

    err = if_run(ft_curckt->ci_ckt, "resume", NULL,
                 ft_curckt->ci_symtab);

    /*close rawfile saj*/
    if (rawfileFp) {
        if (ftell(rawfileFp) == 0) {
            (void) fclose(rawfileFp);
            (void) unlink(last_used_rawfile);
        } else {
            (void) fclose(rawfileFp);
            runlog_rawfile(last_used_rawfile);
        }
    }
    /*end saj*/

    if (err == 1) {
        /* The circuit was interrupted somewhere. */

        fprintf(cp_err, "simulation interrupted\n");
        cp_cmd_failed();
    } else if (err == 2) {
        fprintf(cp_err, "simulation aborted\n");
        ft_curckt->ci_inprogress = FALSE;
        status = 1;
        cp_vset("sim_status", CP_NUM, &status);
        cp_cmd_failed();
    } else {
        ft_curckt->ci_inprogress = FALSE;
    }

    /* The run is over: what is left of the count of a 'step' was for
       its points (breakp.c). */
    if (!ft_curckt->ci_inprogress)
        ft_stepclear();

    /* the run has reached its end */
    if (err == 0)
        resume_measure();
}


/* Throw out the circuit struct and recreate it from the deck. */
void
com_rset(wordlist *wl)
{
    NG_IGNORE(wl);

    if (ft_curckt == NULL) {
        fprintf(cp_err, "Warning: there is no circuit loaded.\n");
        fprintf(cp_err, "    Command 'reset' is ignored.\n");
        cp_cmd_failed();
        return;
    }

    /* The new circuit is built before the old one is removed (inp.c), so a
       reset that fails does not take the circuit away. */
    if (inp_reset() != 0) {
        if (ft_curckt && ft_curckt->ci_ckt)
            fprintf(cp_err,
                    "Error: reset failed, the circuit is as it was before the reset.\n");
        else
            fprintf(cp_err, "Error: reset failed, no circuit is loaded.\n");
        cp_cmd_failed();
    }
}


/* Clears ckt and removes current circuit from database */
void
com_remcirc(wordlist *wl)
{
    struct variable *v, *next;
    struct card *dd;     /*in: the spice deck */
    struct circ *p, *prev = NULL;

    NG_IGNORE(wl);

    if (ft_curckt == NULL) {
        fprintf(cp_err, "Warning: there is no circuit loaded.\n");
        fprintf(cp_err, "    Command 'remcirc' is ignored.\n");
        return;
    }

    /* delete numparam data structure dicoS */
    nupa_del_dicoS();
    /* delete entry in dicoslist */
    nupa_rem_dicoslist(ft_curckt->ci_dicos);

    dbfree(ft_curckt->ci_dbs);
    ft_curckt->ci_dbs = NULL;
    dbs = NULL;

    /* The next lines stem from com_rset */
    INPkillMods();

#if defined(XSPICE) && (defined(SIMULATOR) || defined(SHARED_MODULE))
    /* remove event queues, if XSPICE and not nutmeg */
    if (ft_curckt->ci_ckt)
        EVTunsetup(ft_curckt->ci_ckt);
#endif

    /* remove remnants of run after incomplete transient sim with 'step'.
       The run is stopped, and it is ended here from outside, not by the
       simulator: the output writer is told, see OUTendPlot() */
    if (ft_curckt->ci_ckt) {
        OUTendFromOutside(TRUE);
        DCtran_step_quit(ft_curckt->ci_ckt);
        OUTendFromOutside(FALSE);
    }

    /* A run of this circuit that is stopped goes with the circuit, and
       with it what is left of the count of a 'step' that something else
       has cut short (breakp.c). Behind the lines above: what they do with
       the plot of the run is as it was. */
    if (ft_curckt->ci_inprogress)
        ft_stepclear();

    if_cktfree(ft_curckt->ci_ckt, ft_curckt->ci_symtab);
    for (v = ft_curckt->ci_vars; v; v = next) {
        next = v->va_next;
        tfree(v->va_name);
        if (v->va_type == CP_STRING)
            tfree(v->va_string);
        tfree(v);
    }
    ft_curckt->ci_vars = NULL;
    /* delete the deck, parameter list, and options list in ft_curckt */
    dd = ft_curckt->ci_deck;
    line_free(dd, TRUE);
    dd = ft_curckt->ci_param;
    line_free(dd, TRUE);
    dd = ft_curckt->ci_options;
    line_free(dd, TRUE);
    dd = ft_curckt->ci_meas;
    line_free(dd, TRUE);
    dd = ft_curckt->ci_auto;
    line_free(dd, TRUE);

    wl_free(ft_curckt->ci_commands);

    tfree(ft_curckt->FTEstats);

    ft_sim->deleteTask (ft_curckt->ci_ckt, ft_curckt->ci_defTask);
    if (ft_curckt->ci_specTask)
        ft_sim->deleteTask (ft_curckt->ci_ckt, ft_curckt->ci_specTask);

    if (ft_curckt->ci_name)
        tfree(ft_curckt->ci_name);
    if (ft_curckt->ci_filename)
        tfree(ft_curckt->ci_filename);
    rem_tlist(ft_curckt->devtlist);
    rem_tlist(ft_curckt->modtlist);

    inp_stb_free(ft_curckt->ci_stbprobes);

    inp_origin_free(ft_curckt->ci_mcorigin);
    ft_curckt->ci_mcorigin = NULL;

    inp_mc_free();

    /* delete the actual circuit entry from ft_circuits */
    for (p = ft_circuits; p; p = p->ci_next) {
        if (ft_curckt == p) {
            if (prev == NULL) {
                ft_circuits = p->ci_next;
                tfree(p);
                p = NULL;
                break;
            } else {
                prev->ci_next = p->ci_next;
                tfree(p);
                p = NULL;
                break;
            }
        }
        prev = p;
    }

    /* make first entry in ft_circuits the current circuit (or NULL) */
    ft_curckt = ft_circuits;
    if (ft_curckt) {
        modtab = ft_curckt->ci_modtab;
        modtabhash = ft_curckt->ci_modtabhash;
        dbs = ft_curckt->ci_dbs;
        nupa_set_dicoslist(ft_curckt->ci_dicos);
    }
}
