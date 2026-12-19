/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1988 Wayne A. Christopher, U. C. Berkeley CAD Group
Modified: 2000 AlansFixes, 2013/2015 patch by Krzysztof Blaszkowski
**********/

/*
 * This module replaces the old "writedata" routines in nutmeg.
 * Unlike the writedata routines, the OUT routines are only called by
 * the simulator routines, and only call routines in nutmeg.  The rest
 * of nutmeg doesn't deal with OUT at all.
 */

#include "ngspice/ngspice.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/dvec.h"
#include "ngspice/plot.h"
#include "ngspice/sim.h"
#include "ngspice/inpdefs.h"        /* for INPtables */
#include "ngspice/ifsim.h"
#include "ngspice/jobdefs.h"
#include "ngspice/iferrmsg.h"
#include "circuits.h"
#include "outitf.h"
#include "variable.h"
#include <fcntl.h>
#include "ngspice/cktdefs.h"
#include "ngspice/stbdefs.h"
#include "ngspice/trandefs.h"       /* the second plot of infotimes */
#include "ngspice/devdefs.h"        /* DEVices[]: the values of the devices */
#include "ngspice/hash.h"           /* the vectors that a plot still has */
#include "breakp2.h"
#include "runcoms.h"
#include "plotting/graf.h"
#include "../misc/misc_time.h"

#ifdef XSPICE
/* Evt_Ckt_Has_Node(): the event half of ckt_knows_name()'s question. */
#include "ngspice/evt.h"
#include "ngspice/evtproto.h"
#endif

extern char *spice_analysis_get_name(int index);
extern char *spice_analysis_get_description(int index);
extern int EVTsetup_plot(CKTcircuit* ckt, char* plotname);
extern int EVTresume_plot(CKTcircuit* ckt, char* plotname);

extern IFsimulator SIMinfo;
extern char Spice_Build_Date[];

extern char* eng(double value, int digits, bool numeric, bool bytes);

extern unsigned long long getMemorySize(void);
extern unsigned long long getPeakRSS(void);
extern unsigned long long getCurrentRSS(void);
extern unsigned long long getAvailableMemorySize(void);

static int beginPlot(JOB *analysisPtr, CKTcircuit *circuitPtr, char *cktName, char *analName,
                     char *refName, int refType, int numNames, char **dataNames, int dataType,
                     bool windowed, runDesc **runp);
static int addDataDesc(runDesc *run, char *name, int type, int ind, int meminit);
static int addSpecialDesc(runDesc *run, char *name, char *devname, char *param, int depind, int meminit);
static void fileInit(runDesc *run);
static void fileInit_pass2(runDesc *run);
static void fileStartPoint(FILE *fp, bool bin, int num);
static void fileAddRealValue(FILE *fp, bool bin, double value);
static void fileAddComplexValue(FILE *fp, bool bin, IFcomplex value);
static void fileAddRealDeviceValue(runDesc *run, double value);
static void fileEndPoint(FILE *fp, bool bin);
static void fileEnd(runDesc *run);
static void plotInit(runDesc *run);
static bool run_plot_sound(runDesc *run, bool *listed);
static void plotAddRealValue(dataDesc *desc, double value);
static void plotAddComplexValue(dataDesc *desc, IFcomplex value);
static void plotEnd(runDesc *run);
static bool parseSpecial(char *name, char *dev, char *param, char *ind);
static bool name_eq(char *n1, char *n2);
static bool name_eq_query(char *typed, char *stored);
static bool ckt_knows_name(CKTcircuit *ckt, char *name);
static bool case_twin_p(const char *token, const char *stored);
static char *ckt_case_twin(CKTcircuit *ckt, char *name);
static bool save_miss_first_time(char *name);
static bool report_save_case_miss(runDesc *run, char *name, int numNames, char **dataNames);
static bool getSpecial(dataDesc *desc, runDesc *run, IFvalue *val);
static void freeRun(runDesc *run);
static bool InterpFileAdd(runDesc *plotPtr, IFvalue *refValue, IFvalue *valuePtr);
static bool InterpPlotAdd(runDesc *plotPtr, IFvalue *refValue, IFvalue *valuePtr);
static void InterpPlotValue(runDesc *run, int i, double value, bool hold);
static void InterpPlotRelease(runDesc *run, bool all);
static double InterpInteger(double gridtime, double timeold, double timenew, double older, double newer);
static bool InterpGridStuck(CKTcircuit *ckt, double gridtime);
static double InterpGridBegin(CKTcircuit *ckt, double reftime);
static bool InterpBeforeStop(CKTcircuit *ckt, double gridtime);
static inline int vlength2delta(int len);
static void info_end(runDesc *tran);

/*Output data to spice module*/
#ifdef TCL_MODULE
#include "ngspice/tclspice.h"
#elif defined SHARED_MODULE
extern int sh_ExecutePerLoop(void);
extern int sh_vecinit(runDesc *run);
#endif

/*Suppressing progress info in -o option */
#ifndef HAS_WINGUI
extern bool orflag;
#endif

// fixme
//   ugly hack to work around missing api to specify the "type" of signals
int fixme_onoise_type = SV_NOTYPE;
int fixme_inoise_type = SV_NOTYPE;


#define DOUBLE_PRECISION    15


static clock_t lastclock, currclock, startclock;
static double *rowbuf;
static size_t column, rowbuflen;

static bool shouldstop = FALSE; /* Tell simulator to stop next time it asks. */
/* The analysis that is told so: the one whose row has made the request,
   see OUTstopnow(). Read only while shouldstop is set. */
static void *stopjob = NULL;

static bool interpolated = FALSE;
/* The front end is ending a run that is stopped, see OUTendFromOutside(). */
static bool endfromoutside = FALSE;

static bool savenone = FALSE;

/* The plot of the analysis that the circuit has as its last one
   (ci_last_an): the number (pl_serial) of the plot that the analysis which
   has begun or gone on last writes its rows into, and 0 where it writes
   them into a file. See OUTmeasPlot(). */
static unsigned long long lastanserial = 0;


/* A row of this run asks the simulator to stop: it has met a stop or has
   used up the count of a 'step', or its write has failed. The request is
   for the analysis that the row is of, see OUTstopnow(). */
static void
stop_request(runDesc *run)
{
    shouldstop = TRUE;
    stopjob = run->analysis;
}


/* The two "begin plot" routines share all their internals... */

int
OUTpBeginPlot(CKTcircuit *circuitPtr, JOB *analysisPtr,
              IFuid analName,
              IFuid refName, int refType,
              int numNames, IFuid *dataNames, int dataType, runDesc **plotPtr)
{
    char *name;
    int ret, n;
    runDesc* plot;

    if (ft_curckt->ci_ckt == circuitPtr)
        name = ft_curckt->ci_name;
    else
        name = "circuit name";

    ret = beginPlot(analysisPtr, circuitPtr, name,
                      analName, refName, refType, numNames,
                      dataNames, dataType, FALSE,
                      plotPtr);
    plot = *plotPtr;
    n = plot->numData;

    if (!cp_getvar("no_mem_check", CP_BOOL, NULL, 0)) {
        /* Estimate the required memory */
        double timesteps = ft_curckt->ci_ckt->CKTfinalTime / ft_curckt->ci_ckt->CKTstep;
        double dmemrequ = timesteps * (double)n * sizeof(double);
        double dmemavail = (double)getAvailableMemorySize();
        char *cmemrequ = eng(dmemrequ, 6, FALSE, TRUE);
        char *cmemavail = eng(dmemavail, 6, FALSE, TRUE);
        char *ctimesteps = eng(timesteps, 6, TRUE, FALSE);
        if (dmemrequ > dmemavail) {
#ifdef _WIN32
            fprintf(stderr, "\nError: memory required (%sB), made of\n"
                "       %d nodes and approximately %s time steps,\n"
                "       is more than the memory available (%sB)!\n",
                cmemrequ, n,ctimesteps, cmemavail);
            fprintf(stderr, "Setting the output memory is not possible.\n");
            tfree(cmemrequ);
            tfree(cmemavail);
            tfree(ctimesteps);
            controlled_exit(1);
#else
            fprintf(stderr, "\nWarning: memory required (%sB), made of\n"
                "       %d nodes and approximately %s time steps,\n"
                "       is more than the DRAM memory available (%sB)!\n",
                cmemrequ, n, ctimesteps, cmemavail);
            fprintf(stderr, "       Swapping data to SSD may slow down the simulation.\n");
#endif
        }
        tfree(cmemrequ);
        tfree(cmemavail);
        tfree(ctimesteps);
    }

    return ret;
}


static int
beginPlot(JOB *analysisPtr, CKTcircuit *circuitPtr, char *cktName, char *analName, char *refName, int refType, int numNames, char **dataNames, int dataType, bool windowed, runDesc **runp)
{
    runDesc *run;
    struct save_info *saves;
    bool *savesused = NULL;
    int numsaves;
    int i, j, depind = 0;
    char namebuf[BSIZE_SP], parambuf[BSIZE_SP], depbuf[BSIZE_SP];
    char *ch, tmpname[BSIZE_SP];
    bool saveall  = TRUE;
    bool savealli = FALSE;
    bool savenosub = FALSE;
    bool savenointernals = FALSE;
    bool companion;
    char *an_name;
    int initmem;

    /* A run that begins or goes on is not being ended from outside. The
       mark is still set if a signal's jump has left com_remcirc() between
       its two calls of OUTendFromOutside(). */
    endfromoutside = FALSE;

    /*to resume a run, Reassign the file pointer and return
      (requires *runp to be NULL if this is not needed)*/
    if (dataType == 666 && numNames == 666) {
        run = *runp;
        run->writeOut = ft_getOutReq(&run->fp, &run->runPlot, &run->binary,
                                     run->type, run->name);
        /* option interp: rows that this run keeps back are from before
           its stop, see OUTendPlot() */
        run->interpHeldFresh = FALSE;

        /* The plot in memory: commands have been run since the stop, and
           may have destroyed it or removed vectors of it. The run goes on
           in it with the vectors that it still has. Without it the rows
           to come are the first rows of a new plot, as they are in the
           second plot of a transient with infotimes (OUTinfoBegin()):
           the new plot is the plot in use, as the plot of a run that
           begins is, and one line says so. The rows are counted on, for
           the stops as for the line of plotEnd(): the count is that of
           the run. What the iplots have kept of the plot is forgotten
           with it. doc/codex/issues/0127 */
        if (!run->writeOut) {
            bool listed;

            if (run_plot_sound(run, &listed)) {
                gr_iplot_forget(FALSE);
            } else {
                gr_iplot_forget(TRUE);
                plotInit(run);
                if (run->refIndex != -1) {
                    run->runPlot->pl_ndims = 1;
                    /* the scale as the analysis has asked for it
                       (OUTattributes()) */
                    run->runPlot->pl_scale->v_gridtype =
                        run->data[run->refIndex].gtype;
                }
#ifdef XSPICE
                /* the event data of the run are those of the new plot */
                if (run->runPlot->pl_typename)
                    EVTresume_plot(run->circuit, run->runPlot->pl_typename);
#endif
                fprintf(cp_out, "Note: the plot of this run %s: the run "
                        "goes on in a new plot, %s, which begins with row "
                        "%d of the run\n",
                        listed ? "has lost its scale" :
                                 "is no longer in the list of plots",
                        run->runPlot->pl_typename, run->pointCount + 1);
            }
        }

        /* The analysis that goes on is the last one of the circuit again,
           as it was when it began. The run has gone through its analyses
           once more before it came here, and each one that had reached
           its end was done again and named itself the last. The .measure
           lines are for the last analysis, see OUTmeasPlot(). */
        an_name = spice_analysis_get_name(((JOB *) run->analysis)->JOBtype);
        if (!eq(an_name, "STB"))
            ft_curckt->ci_last_an = an_name;

    } else {
        /*end saj*/

        /* Check to see if we want to print informational data. */
        if (cp_getvar("printinfo", CP_BOOL, NULL, 0))
            fprintf(cp_err, "(debug printing enabled)\n");

        /* Check to see if we want to save only interpolated data. The
           answer is that of this run: a run that begins without the
           variable is not interpolated, whatever the run before was. */
        interpolated = cp_getvar("interp", CP_BOOL, NULL, 0);
        if (interpolated)
            fprintf(cp_out, "Warning: Interpolated raw file data!\n\n");

        *runp = run = TMALLOC(struct runDesc, 1);

        /* First fill in some general information. */
        run->analysis = analysisPtr;
        run->circuit = circuitPtr;
        run->name = copy(cktName);
        run->type = copy(analName);
        run->windowed = windowed;
        run->numData = 0;

        an_name = spice_analysis_get_name(analysisPtr->JOBtype);
        /* A loop-gain analysis takes no .measure lines: the analysis
         * before it stays the last one for them, see dosim(). */
        if (!eq(an_name, "STB"))
            ft_curckt->ci_last_an = an_name;

        /* Now let's see which of these things we need.  First toss in the
         * reference vector.  Then toss in anything that getSaves() tells
         * us to save that we can find in the name list.  Finally unpack
         * the remaining saves into parameters.
         */
        /* The vectors of a loop-gain analysis are computed results, not
         * circuit nodes: 'save' does not apply to its two plots. */
        /* case-lint: keyword - analName is the title the analysis gives its plot */
        if (eq(analName, STB_PLOT_TITLE) || eq(analName, STB_MARGIN_TITLE)) {
            numsaves = 0;
            savenone = FALSE;
        } else {
            numsaves = ft_getSaves(&saves);
            savenone = ft_savenone();   /* If "none" appears, it is always alone. */
        }
        if (numsaves) {
            savesused = TMALLOC(bool, numsaves);
            saveall = FALSE;
            for (i = 0; i < numsaves; i++) {
                if (saves[i].analysis && !cieq(saves[i].analysis, an_name)) {
                    /* ignore this one this time around */
                    savesused[i] = TRUE;
                    continue;
                }

                /*  Check for ".save all" and new synonym ".save allv"  */

                if (cieq(saves[i].name, "all") || cieq(saves[i].name, "allv")) {
                    saveall = TRUE;
                    savesused[i] = TRUE;
                    continue;
                }

                /*  And now for the new ".save alli" option  */

                if (cieq(saves[i].name, "alli")) {
                    savealli = TRUE;
                    savesused[i] = TRUE;
                    continue;
                }

                if (cieq(saves[i].name, "nosub")) {
                    savenosub = TRUE;
                    savesused[i] = TRUE;
                    continue;
                }

                if (cieq(saves[i].name, "nointernals")) {
                    savenointernals = TRUE;
                    savesused[i] = TRUE;
                    continue;
                }
            }
        }

        /* The operating point plot of a loop-gain analysis. A save that
         * names nothing in it names a vector of the loop-gain plot, as the
         * saves do that are made for a ".print stb" line in batch mode:
         * it is not for this plot. If no save is left, the plot keeps all
         * its vectors, as it does when there is no save at all. */
        /* case-lint: keyword - analName is the title the analysis gives its plot */
        if (numsaves && eq(analName, STB_OP_TITLE)) {
            bool any = saveall || savealli || savenosub || savenointernals;
            for (i = 0; i < numsaves; i++) {
                if (savesused[i])
                    continue;
                for (j = 0; j < numNames; j++)
                    if (name_eq_query(saves[i].name, dataNames[j]))
                        break;
                if (j < numNames ||
                    parseSpecial(saves[i].name, namebuf, parambuf, depbuf))
                    any = TRUE;
                else
                    savesused[i] = TRUE;
            }
            if (!any) {
                for (i = 0; i < numsaves; i++) {
                    tfree(saves[i].analysis);
                    tfree(saves[i].name);
                }
                tfree(saves);
                tfree(savesused);
                numsaves = 0;
            }
        }

        if (numsaves && !saveall && !savenosub)
            initmem = numsaves;
        else
            initmem = numNames;

        /* Pass 0. */
        if (refName) {
            addDataDesc(run, refName, refType, -1, initmem);
            for (i = 0; i < numsaves; i++) {
                if (!savesused[i] && name_eq_query(saves[i].name, refName))
                    savesused[i] = TRUE;
            }
        } else {
            run->refIndex = -1;
        }


        /* Pass 1. */
        if (numsaves && !saveall && !savenosub && !savenointernals) {
            for (i = 0; i < numsaves; i++) {
                if (!savesused[i]) {
                    for (j = 0; j < numNames; j++) {
                        if (name_eq_query(saves[i].name, dataNames[j])) {
                            addDataDesc(run, dataNames[j], dataType, j, initmem);
                            savesused[i] = TRUE;
                            break;
                        }
                        /* generate a vector of real time information */
                        else if (ft_ngdebug && refName && eq(refName, "time") && eqc(saves[i].name, "speedcheck")) {
                            addDataDesc(run, "speedcheck", IF_REAL, j, initmem);
                            savesused[i] = TRUE;
                            break;
                        }
                        else if (ft_ngdebug && refName && eq(refName, "time") && eqc(saves[i].name, "deltacheck")) {
                            addDataDesc(run, "deltacheck", IF_REAL, j, initmem);
                            savesused[i] = TRUE;
                            break;
                        }
                    }
                }
            }
        } else if (!savenone) {
            for (i = 0; i < numNames; i++)
                if (!refName || !name_eq(dataNames[i], refName))
                    /*  Save the node (with restrictions) */
                        /* don't save subckt nodes */
                    if (!(savenosub && strchr(dataNames[i], '.')) &&
                        /* no internals at all, but still #branch */
                        (!(savenointernals && strstr(dataNames[i], "#")) || strstr(dataNames[i], "#branch")) &&
                        /* created by .probe (the names from here on
                           are left out of the second plot of infotimes
                           too: info_node()) */
                        !strstr(dataNames[i], "probe_int_") &&
                        /* don't save internal device nodes */
                        !strstr(dataNames[i], "#internal") &&
                        !strstr(dataNames[i], "#source") &&
                        !strstr(dataNames[i], "#drain") &&
                        !strstr(dataNames[i], "#collector") &&
                        !strstr(dataNames[i], "#collCX") &&
                        !strstr(dataNames[i], "#emitter") &&
                        !strstr(dataNames[i], "#base"))
                    {
                        addDataDesc(run, dataNames[i], dataType, i, initmem);
                    }
            /* generate a vector of real time information */
            if (ft_ngdebug && refName && eq(refName, "time")) {
                 addDataDesc(run, "speedcheck", IF_REAL, numNames, initmem);
                 addDataDesc(run, "deltacheck", IF_REAL, numNames, initmem);
            }
        }

        /* Pass 1 and a bit.
           This is a new pass which searches for all the internal device
           nodes, and saves the terminal currents instead  */

        if (savealli) {
            depind = 0;
            for (i = 0; i < numNames; i++) {
                if (strstr(dataNames[i], "#internal") ||
                    strstr(dataNames[i], "#source") ||
                    strstr(dataNames[i], "#drain") ||
                    strstr(dataNames[i], "#collector") ||
                    strstr(dataNames[i], "#collCX") ||
                    strstr(dataNames[i], "#emitter") ||
                    strstr(dataNames[i], "#base"))
                {
                    tmpname[0] = '@';
                    tmpname[1] = '\0';
                    strncat(tmpname, dataNames[i], BSIZE_SP-1);
                    ch = strchr(tmpname, '#');

                    if (strstr(ch, "#collector")) {
                        strcpy(ch, "[ic]");
                    } else if (strstr(ch, "#collCX")) {
                        strcpy(ch, "[ic]");
                    } else if (strstr(ch, "#base")) {
                        strcpy(ch, "[ib]");
                    } else if (strstr(ch, "#emitter")) {
                        strcpy(ch, "[ie]");
                        if (parseSpecial(tmpname, namebuf, parambuf, depbuf))
                            addSpecialDesc(run, tmpname, namebuf, parambuf, depind, initmem);
                        strcpy(ch, "[is]");
                    } else if (strstr(ch, "#drain")) {
                        strcpy(ch, "[id]");
                        if (parseSpecial(tmpname, namebuf, parambuf, depbuf))
                            addSpecialDesc(run, tmpname, namebuf, parambuf, depind, initmem);
                        strcpy(ch, "[ig]");
                    } else if (strstr(ch, "#source")) {
                        strcpy(ch, "[is]");
                        if (parseSpecial(tmpname, namebuf, parambuf, depbuf))
                            addSpecialDesc(run, tmpname, namebuf, parambuf, depind, initmem);
                        strcpy(ch, "[ib]");
                    } else if (strstr(ch, "#internal") && (tolower_c(tmpname[1]) == 'd')) {
                        strcpy(ch, "[id]");
                    } else {
                        fprintf(cp_err,
                                "Debug: could output current for %s\n", tmpname);
                        continue;
                    }
                    if (parseSpecial(tmpname, namebuf, parambuf, depbuf)) {
                        if (*depbuf) {
                            fprintf(stderr,
                                    "Warning : unexpected dependent variable on %s\n", tmpname);
                        } else {
                            addSpecialDesc(run, tmpname, namebuf, parambuf, depind, initmem);
                        }
                    }
                }
            }
        }


        /* Pass 2. */
        for (i = 0; i < numsaves; i++) {

            if (savesused[i])
                continue;

            if (!parseSpecial(saves[i].name, namebuf, parambuf, depbuf)) {
                /* The near miss, and nothing wider than it: a token that
                   simply does not resolve is left to the silence it has
                   always had.  doc/codex/issues/0057 Resolution 1. */
                if (report_save_case_miss(run, saves[i].name, numNames,
                                          dataNames))
                    continue;
                if (saves[i].analysis)
                    fprintf(cp_err, "Warning: can't parse '%s': ignored\n",
                            saves[i].name);
                continue;
            }

            /* Now, if there's a dep variable, do we already have it? */
            if (*depbuf) {
                for (j = 0; j < run->numData; j++)
                    if (name_eq_query(depbuf, run->data[j].name))
                        break;
                if (j == run->numData) {
                    /* Better add it. */
                    for (j = 0; j < numNames; j++)
                        if (name_eq_query(depbuf, dataNames[j]))
                            break;
                    if (j == numNames) {
                        fprintf(cp_err,
                                "Warning: can't find '%s': value '%s' ignored\n",
                                depbuf, saves[i].name);
                        continue;
                    }
                    addDataDesc(run, dataNames[j], dataType, j, initmem);
                    savesused[i] = TRUE;
                    depind = j;
                } else {
                    depind = run->data[j].outIndex;
                }
            }

            addSpecialDesc(run, saves[i].name, namebuf, parambuf, depind, initmem);
        }

        if (numsaves) {
            for (i = 0; i < numsaves; i++) {
                tfree(saves[i].analysis);
                tfree(saves[i].name);
            }
            tfree(saves);
            tfree(savesused);
        }

        /* "save none" asks for this.  A save list that names nothing real
         * did not, and must still be told. */
        if (!savenone && numNames &&
            ((run->numData == 1 && run->refIndex != -1) ||
             (run->numData == 0 && run->refIndex == -1)))
        {
            fprintf(cp_err, "Error: no data saved for %s; analysis not run\n",
                    spice_analysis_get_description(analysisPtr->JOBtype));
            return E_NOTFOUND;
        }

        /* Now that we have our own data structures built up, let's see what
         * nutmeg wants us to do.
         */
        run->writeOut = ft_getOutReq(&run->fp, &run->runPlot, &run->binary,
                                     run->type, run->name);

        /* the margins of a loop-gain analysis, the companion of the
         * loop-gain plot that was made just before */
        /* case-lint: keyword - analName is the title the analysis gives its plot */
        companion = eq(analName, STB_MARGIN_TITLE);

        if (run->writeOut) {
            fileInit(run);
            /* no plot is made: no margins plot to name */
            if (companion)
                cp_remvar("stb_marginplot");
        } else {
            plotInit(run);
            if (refName)
                run->runPlot->pl_ndims = 1;
            /* the variable stb_marginplot names the margins plot; the
             * loop-gain plot is made the current plot again when the
             * margins plot is complete, see OUTendPlot() */
            if (companion)
                cp_vset("stb_marginplot", CP_STRING,
                        run->runPlot->pl_typename);
#ifdef XSPICE
            /* set the current plot name into the event job */
            if (!companion && run->runPlot->pl_typename)
                EVTsetup_plot(run->circuit, run->runPlot->pl_typename);
#endif
        }
    }

    /* where the analysis that is the last one of the circuit has its rows */
    if (!eq(an_name, "STB"))
        lastanserial = run->writeOut ? 0 : run->plotSerial;

    /* define storage for old and new data, to allow interpolation. It is
       that of the run, and freeRun() frees it with the run. A run that is
       resumed keeps the storage it has: it holds the values of the
       computed point before the stop, from which the rows behind the stop
       are interpolated. */
    if (interpolated && run->circuit->CKTcurJob->JOBtype == 4 &&
        !run->interpValueOld) {
        run->interpValueOld = TMALLOC(double, run->numData);
        for (i = 0; i < run->numData; i++)
            run->interpValueOld[i] = 0.0;
        run->interpValueNew = TMALLOC(double, run->numData);
    }

    /*Start BLT, initilises the blt vectors saj*/
#ifdef TCL_MODULE
    blt_init(run);
#elif defined SHARED_MODULE
    sh_vecinit(run);
#endif

    startclock = clock();
    return (OK);
}

/* Initialze memory for the list of all vectors in the current plot.
   Add a standard vector to this plot */
static int
addDataDesc(runDesc *run, char *name, int type, int ind, int meminit)
{
    dataDesc *data;

    /* initialize memory (for all vectors or given by 'save') */
    if (!run->numData) {
        /* even if input 0, do a malloc */
        run->data = TMALLOC(dataDesc, ++meminit);
        run->maxData = meminit;
    }
    /* If there is need for more memory */
    else if (run->numData == run->maxData) {
        run->maxData = (int)(run->maxData * 1.1) + 1;
        run->data = TREALLOC(dataDesc, run->data, run->maxData);
    }

    data = &run->data[run->numData];
    /* so freeRun will get nice NULL pointers for the fields we don't set */
    memset(data, 0, sizeof(dataDesc));

    data->name = copy(name);
    data->type = type;
    data->gtype = GRID_LIN;
    data->regular = TRUE;
    data->outIndex = ind;

    /* It's the reference vector. */
    if (ind == -1)
        run->refIndex = run->numData;

    run->numData++;

    return (OK);
}

/* Initialze memory for the list of all vectors in the current plot.
   Add a special vector (e.g. @q1[ib]) to this plot */
static int
addSpecialDesc(runDesc *run, char *name, char *devname, char *param, int depind, int meminit)
{
    dataDesc *data;
    char *unique, *freeunique;       /* unique char * from back-end */
    int ret;

    if (!run->numData) {
        /* even if input 0, do a malloc */
        run->data = TMALLOC(dataDesc, ++meminit);
        run->maxData = meminit;
    }
    else if (run->numData == run->maxData) {
        run->maxData = (int)(run->maxData * 1.1) + 1;
        run->data = TREALLOC(dataDesc, run->data, run->maxData);
    }

    data = &run->data[run->numData];
    /* so freeRun will get nice NULL pointers for the fields we don't set */
    memset(data, 0, sizeof(dataDesc));

    data->name = copy(name);

    freeunique = unique = copy(devname);

    /* unique will be overridden, if it already exists */
    ret = INPinsertNofree(&unique, ft_curckt->ci_symtab);
    data->specName = unique;

    if (ret == E_EXISTS)
        tfree(freeunique);

    data->specParamName = copy(param);

    data->specIndex = depind;
    data->specType = -1;
    data->specFast = NULL;
    data->regular = FALSE;

    run->numData++;

    return (OK);
}


static void
OUTpD_memory(runDesc *run, IFvalue *refValue, IFvalue *valuePtr)
{
    int i, n = run->numData;

    for (i = 0; i < n; i++) {

        dataDesc *d;

#ifdef TCL_MODULE
        /*Locks the blt vector to stop access*/
        blt_lockvec(i);
#endif

        d = &run->data[i];

        if (d->outIndex == -1) {
            if (d->type == IF_REAL)
                plotAddRealValue(d, refValue->rValue);
            else if (d->type == IF_COMPLEX)
                plotAddComplexValue(d, refValue->cValue);
        } else if (d->regular) {
            if (ft_ngdebug && d->type == IF_REAL && eq(d->name, "speedcheck")) {
                /* current time */
                clock_t cl = clock();
                double tt = ((double)cl - (double)startclock) / CLOCKS_PER_SEC;
                plotAddRealValue(d, tt);
            }
            else if (ft_ngdebug && d->type == IF_REAL && eq(d->name, "deltacheck")) {
                plotAddRealValue(d, ft_curckt->ci_ckt->CKTdeltaOld[0]);
            }
            else if (d->type == IF_REAL)
                plotAddRealValue(d, valuePtr->v.vec.rVec[d->outIndex]);
            else if (d->type == IF_COMPLEX)
                plotAddComplexValue(d, valuePtr->v.vec.cVec[d->outIndex]);
        } else {
            IFvalue val;

            /* should pre-check instance */
            if (!getSpecial(d, run, &val))
                continue;

            if (d->type == IF_REAL)
                plotAddRealValue(d, val.rValue);
            else if (d->type == IF_COMPLEX)
                plotAddComplexValue(d, val.cValue);
            else if (d->type == IF_INTEGER)
                /* Enhancement-32: integer instance params/opvars (e.g. OSDI event
                   counters) are recorded as reals, like every other plot vector */
                plotAddRealValue(d, (double) val.iValue);
            else
                fprintf(stderr, "OUTpData: unsupported data type\n");
        }

#ifdef TCL_MODULE
        /*relinks and unlocks vector*/
        blt_relink(i, d->vec);
#endif

    }
}


int
OUTpData(runDesc *plotPtr, IFvalue *refValue, IFvalue *valuePtr)
{
    runDesc *run = plotPtr;  // FIXME
    int i;

    run->pointCount++;

#ifdef TCL_MODULE
    steps_completed = run->pointCount;
#endif
    /* interpolated batch mode output to file/plot in transient analysis */
    if (interpolated && run->circuit->CKTcurJob->JOBtype == 4) {
        /* JOBtype == 4 means Transient Analysis.  FIX ME */

        /* A call writes one row at most. A computed step that is longer
           than the print step passes more than one point of the grid, and
           the step to the stop time may pass one before the row of the
           stop time: the writer says that this computed point has another
           row, and is called for it. */
        if (run->writeOut) { /* To file */
            while (InterpFileAdd(run, refValue, valuePtr))
                run->pointCount++;
        }
        else { /* To plot */
            /* The rows that a stop has kept back come first. The count is
               that of the rows in the plot, and they are counted as they
               are added. */
            if (run->interpHeldRows) {
                run->pointCount--;
                InterpPlotRelease(run, FALSE);
                run->pointCount++;
            }
            while (InterpPlotAdd(run, refValue, valuePtr))
                run->pointCount++;
            /* rows that wait now have been made or met by this computed
               point, see OUTendPlot() */
            run->interpHeldFresh = TRUE;
        }
        return OK;
    } else if (run->writeOut) {
        /* standard batch mode output to file */

        if (run->pointCount == 1) {
            fileInit_pass2(run);
        }

        fileStartPoint(run->fp, run->binary, run->pointCount);

        if (run->refIndex != -1) {
            if (run->isComplex) {
                if (run->data[run->refIndex].type == IF_COMPLEX) {
                    fileAddComplexValue(run->fp, run->binary, refValue->cValue);
                } else {
                    /* A real reference in a complex plot, as the frequency
                       of an ac analysis is: the analysis has set rValue and
                       nothing behind it. The imaginary part is 0, as it is
                       in a plot (OUTpD_memory()), and not the second half
                       of cValue. */
                    IFcomplex ref;
                    ref.real = refValue->rValue;
                    ref.imag = 0.0;
                    fileAddComplexValue(run->fp, run->binary, ref);
                }

                /*  While we're looking at the reference value, print it to the screen
                    every quarter of a second, to give some feedback without using
                    too much CPU time  */
#ifndef HAS_WINGUI
                if (!orflag && !ft_norefprint && !cp_background) {
                    currclock = clock();
                    if ((currclock-lastclock) > (0.25*CLOCKS_PER_SEC)) {
                        fprintf(stdout, " Reference value : % 12.5e\r",
                                refValue->cValue.real);
                        fflush(stdout);
                        lastclock = currclock;
                    }
                }
#endif
            }
            else { /* And the same for a non-complex (real) value  */
                fileAddRealValue(run->fp, run->binary, refValue->rValue);
#ifndef HAS_WINGUI
                if (!orflag && !ft_norefprint && !cp_background) {
                    currclock = clock();
                    if ((currclock-lastclock) > (0.25*CLOCKS_PER_SEC)) {
                        fprintf(stdout, " Reference value : % 12.5e\r",
                                refValue->rValue);
                        fflush(stdout);
                        lastclock = currclock;
                    }
                }
#endif
            }
        }

        for (i = 0; i < run->numData; i++) {
            /* we've already printed reference vec first */
            if (run->data[i].outIndex == -1) {
                continue;
            }

#ifdef TCL_MODULE
            blt_add(i, refValue ? refValue->rValue : NAN);
#endif

            if (run->data[i].regular) {
                if (ft_ngdebug && run->data[i].type == IF_REAL && eq(run->data[i].name, "speedcheck")) {
                    /* current time */
                    clock_t cl = clock();
                    double tt = ((double)cl - (double)startclock) / CLOCKS_PER_SEC;
                    fileAddRealValue(run->fp, run->binary, tt);
                }
                else if (ft_ngdebug && run->data[i].type == IF_REAL && eq(run->data[i].name, "deltacheck")) {
                    fileAddRealValue(run->fp, run->binary, ft_curckt->ci_ckt->CKTdeltaOld[0]);
                }
                else if (run->data[i].type == IF_REAL)
                    fileAddRealValue(run->fp, run->binary,
                            valuePtr->v.vec.rVec [run->data[i].outIndex]);
                else if (run->data[i].type == IF_COMPLEX)
                    fileAddComplexValue(run->fp, run->binary,
                            valuePtr->v.vec.cVec [run->data[i].outIndex]);
                else
                    fprintf(stderr, "OUTpData: unsupported data type\n");
            }
            else {
                IFvalue val;
                /* should pre-check instance */
                if (!getSpecial(&run->data[i], run, &val)) {

                    /*  If this is the first data point, print a warning for any unrecognized
                        variables, since this has not already been checked  */

                    if (run->pointCount == 1)
                        fprintf(stderr, "Warning: unrecognized variable - %s\n",
                                run->data[i].name);

                    if (run->isComplex) {
                        val.cValue.real = 0;
                        val.cValue.imag = 0;
                        fileAddComplexValue(run->fp, run->binary, val.cValue);
                    }
                    else {
                        val.rValue = 0;
                        fileAddRealValue(run->fp, run->binary, val.rValue);
                    }

                    continue;
                }

                if (run->data[i].type == IF_REAL)
                    fileAddRealDeviceValue(run, val.rValue);
                else if (run->data[i].type == IF_COMPLEX)
                    fileAddComplexValue(run->fp, run->binary, val.cValue);
                else if (run->data[i].type == IF_INTEGER)
                    /* Enhancement-32: integer instance params/opvars are written
                       as reals, like every other rawfile vector */
                    fileAddRealDeviceValue(run, (double) val.iValue);
                else
                    fprintf(stderr, "OUTpData: unsupported data type\n");
            }

#ifdef TCL_MODULE
            blt_add(i, valuePtr->v.vec.rVec [run->data[i].outIndex]);
#endif
        }

        fileEndPoint(run->fp, run->binary);

        /*  Check that the write to disk completed successfully, otherwise abort  */

        if (ferror(run->fp)) {
            fprintf(stderr, "Warning: rawfile write error !!\n");
            stop_request(run);
        }

    }
    else {
        /* option interp: this run was stopped with rows kept back, and it
           goes on without the option: the variable was unset while the
           run was stopped, and an analysis that began since has read it,
           the operating point that 'resume' computes again in front of
           the transient. The rows that wait are older than this computed
           point and come first, all of them; the stops are not asked for
           them. */
        if (run->interpHeldRows)
            InterpPlotRelease(run, TRUE);

        OUTpD_memory(run, refValue, valuePtr);

        /*  This is interactive mode. Update the screen with the reference
            variable just the same  */

#ifndef HAS_WINGUI
        if (!orflag && !ft_norefprint && !cp_background) {
            currclock = clock();
            if ((currclock-lastclock) > (0.25*CLOCKS_PER_SEC)) {
                if (run->isComplex) {
                    fprintf(stdout, " Reference value : % 12.5e\r",
                            refValue ? refValue->cValue.real : NAN);
                } else {
                    fprintf(stdout, " Reference value : % 12.5e\r",
                            refValue ? refValue->rValue : NAN);
                }
                fflush(stdout);
                lastclock = currclock;
            }
        }
#endif

        gr_iplot(run->runPlot);
    }

    if (ft_bpcheck(run->runPlot, run->pointCount) == FALSE)
        stop_request(run);

#ifdef TCL_MODULE
    Tcl_ExecutePerLoop();
#elif defined SHARED_MODULE
    sh_ExecutePerLoop();
#endif

    return OK;
} /* end of function OUTpData */


int
OUTendPlot(runDesc *plotPtr)
{
    if (plotPtr->writeOut) {
        fileEnd(plotPtr);
    } else {
        /* option interp: the run ends with rows that a stop has kept
           back. They are added if the simulator itself ends the run,
           behind the computed point that made them: a stop in the rows of
           its last computed point. It is not so in two cases. The run was
           stopped and the front end ends it from outside: it removes the
           circuit, for 'remcirc', 'reset' or 'quit', behind a 'step', and
           says so (OUTendFromOutside()). Or the run was resumed and has
           failed before its next computed point (interpHeldFresh). In
           both, commands have been run since the stop was met, on the
           same command line or on later ones, and the plot and its
           vectors may have been destroyed: nothing is added, and the rows
           that wait are given up. */
        if (plotPtr->interpHeldRows && plotPtr->interpHeldFresh &&
            !endfromoutside)
            InterpPlotRelease(plotPtr, TRUE);
        gr_end_iplot();
        plotEnd(plotPtr);
        /* The margins of a loop-gain analysis are complete: the loop-gain
         * plot, made just before, is the current plot again. Not earlier:
         * the data callback of the shared library reads the point just
         * written from the current plot. */
        /* case-lint: keyword - the type of a run is the title its analysis gave it */
        if (eq(plotPtr->type, STB_MARGIN_TITLE) && plotPtr->runPlot->pl_next)
            plot_setcur(plotPtr->runPlot->pl_next->pl_typename);
    }

    /* The plot of a transient analysis is complete: the second plot of
       the run, with the rows of infotimes, ends with it. */
    info_end(plotPtr);

    freeRun(plotPtr);

    return (OK);
}


/* The front end says that it ends a run that is stopped, in place of the
   simulator: with yes in front of the call that ends the run of a circuit
   it removes, and without it behind that call. Between the two
   OUTendPlot() adds no row to the plot of the run that ends, see there. */
void
OUTendFromOutside(bool yes)
{
    endfromoutside = yes;
}


int
OUTattributes(runDesc *plotPtr, IFuid varName, int param, IFvalue *value)
{
    runDesc *run = plotPtr;  // FIXME
    GRIDTYPE type;

    struct dvec *d;

    NG_IGNORE(value);

    if (param == OUT_SCALE_LIN)
        type = GRID_LIN;
    else if (param == OUT_SCALE_LOG)
        type = GRID_XLOG;
    else
        return E_UNSUPP;

    /* Both comparisons below ask name_eq()'s question rather than the save
       list's -- an analysis's own IFuid for a column against the name this
       run stored for it -- and stay byte exact for name_eq()'s reason: the
       search includes the scale, and a deck may call a node Time.  Every
       caller in the tree passes varName as NULL, so neither arm is reachable
       today; the interface is public, which is why they are classified rather
       than left frozen.  doc/codex/issues/0056 criterion 7. */

    if (run->writeOut) {
        if (varName) {
            int i;
            for (i = 0; i < run->numData; i++)
                /* case-lint: stored - both operands are names this run holds, see above */
                if (!strcmp(varName, run->data[i].name))
                    run->data[i].gtype = type;
        } else {
            run->data[run->refIndex].gtype = type;
        }
    } else {
        if (varName) {
            for (d = run->runPlot->pl_dvecs; d; d = d->v_next)
                /* case-lint: stored - both operands are names this run holds, see above */
                if (!strcmp(varName, d->v_name))
                    d->v_gridtype = type;
        } else if (param == PLOT_COMB) {
            for (d = run->runPlot->pl_dvecs; d; d = d->v_next)
                d->v_plottype = PLOT_COMB;
        } else {
            run->runPlot->pl_scale->v_gridtype = type;
            /* and for a plot that the run begins anew behind a stop
               (beginPlot()) */
            if (run->refIndex != -1)
                run->data[run->refIndex].gtype = type;
        }
    }

    return (OK);
}


/* The file writing routines.
   Write a raw file in batch mode (-b and -r flags).
   Writing a raw file in interactive or control  mode is handled
   by raw_write() in rawfile.c */
static void
fileInit(runDesc *run)
{
    char buf[513];
    int i;
    size_t n;

    lastclock = clock();

    /* This is a hack. */
    run->isComplex = FALSE;
    for (i = 0; i < run->numData; i++)
        if (run->data[i].type == IF_COMPLEX)
            run->isComplex = TRUE;

    n = 0;
    sprintf(buf, "Title: %s\n", run->name);
    n += strlen(buf);
    fputs(buf, run->fp);
    sprintf(buf, "Date: %s\n", datestring());
    n += strlen(buf);
    fputs(buf, run->fp);
    sprintf(buf, "Command: %s-%s, Build %s\n", ft_sim->simulator, ft_sim->version, Spice_Build_Date);
    n += strlen(buf);
    fputs(buf, run->fp);
    sprintf(buf, "Plotname: %s\n", run->type);
    n += strlen(buf);
    fputs(buf, run->fp);
    /* The identifier case mode this run is being produced under, if the
       session asked for it to be recorded.  raw_write()
       (src/frontend/rawfile.c) writes the same line for the plots it
       serialises, and the two writers share this format and no code, so
       without this arm a file written through -r or 'run <file>' looked
       exactly like a file from a release that has no such feature, and its
       consumer had to spawn a probe simulation to learn what the writing
       session already knew: doc/codex/issues/0071.

       Nothing about the line is decided here.  The key is 'Option:', the one
       key every existing reader already parses -- a new key aborts the load as
       a strange line.  The place is the line after 'Plotname:', because the
       reader's Option: arm needs a current plot to file the pair into and
       calls the line misplaced when there is none.  The value is the mode in
       force, inp_case_mode_name() (src/frontend/inpcom.c), and not the
       'casemode' variable, which holds what was requested and stops
       describing this run the moment a .control block moves it
       (doc/codex/issues/0060).  raw_write()'s remaining condition, that the
       plot did not come out of a file (doc/codex/issues/0070), has no
       counterpart here: this writer only ever writes data the running
       analysis is producing.

       The gate is read through cp_getvar_policy() (src/frontend/variable.c)
       rather than cp_getvar(), whose chain ends in the current plot's
       environment: a raw header carrying 'Option: casemodewrite' is parsed
       straight into that, so a plain read would let a file the user opened
       switch this writer on.  It is off by default because a file carrying
       the line can crash a released ngspice-46 that unsets the key
       (doc/codex/issues/0067, fixed here and in nothing released); unset, the
       header this function writes stays the one it has written since spice3.

       It is written in this function's own idiom -- into buf, counted into n,
       fputs -- and not as a bare fprintf, because n is the seek position
       fileEnd() backfills the point count into when ftell() is unusable,
       which is the run->fp == stdout arm a few lines below ('ngspice -s').
       tests/regression/pipe/rawfile-casemode-batch.cmd. */
    if (cp_getvar_policy("casemodewrite", CP_BOOL, NULL, 0)) {
        sprintf(buf, "Option: casemode=%s\n", inp_case_mode_name());
        n += strlen(buf);
        fputs(buf, run->fp);
    }
    sprintf(buf, "Flags: %s\n", run->isComplex ? "complex" : "real");
    n += strlen(buf);
    fputs(buf, run->fp);
    sprintf(buf, "No. Variables: %d\n", run->numData);
    n += strlen(buf);
    fputs(buf, run->fp);
    sprintf(buf, "No. Points: ");
    n += strlen(buf);
    fputs(buf, run->fp);

    /* The second plot of a transient with infotimes (info_end()): its
       rows are all there, so the header has their number at once, in the
       eight places that fileEnd() fills for a plot that is written row by
       row, and nothing is said of the plot. */
    if (run->infoRows) {
        fprintf(run->fp, "%-8d\n", run->pointCount);
        fprintf(run->fp, "Variables:\n");
        return;
    }

    fflush(run->fp);        /* Gotta do this for LATTICE. */
    if (run->fp == stdout || (run->pointPos = ftell(run->fp)) <= 0)
        run->pointPos = (long) n;
    fprintf(run->fp, "0       \n"); /* Save 8 spaces here. */

    fprintf(run->fp, "Variables:\n");

    printf("No. of Data Columns : %d  \n", run->numData);
}

/* Trying to guess the type of a vector, using either their special names
   or special parameter names for @ vectors. FIXME This guessing may fail
   due to the many options, especially for the @ vectors. pltypename
   may be run->type in batch mode or the plot name in control mode. */
static int
guess_type(const char *name, char* pltypename)
{
    int type;

    if (substring("#branch", name))
        type = SV_CURRENT;
    else if (cieq(name, "time"))
        type = SV_TIME;
    else if ( cieq(name, "speedcheck"))
        type = SV_TIME;
    else if ( cieq(name, "deltacheck"))
        type = SV_TIME;
    else if (cieq(name, "frequency"))
        type = SV_FREQUENCY;
    else if (ciprefix("inoise", name))
        type = fixme_inoise_type;
    else if (ciprefix("onoise", name))
        type = fixme_onoise_type;
    else if (cieq(name, "temp-sweep"))
        type = SV_TEMP;
    else if (cieq(name, "res-sweep"))
        type = SV_RES;
    else if (cieq(name, "i-sweep"))
        type = SV_CURRENT;
    else if (strstr(name, ":power\0"))
        type = SV_POWER;
    /* Special treatment if plot has been generated by S-parameter simulation */
    else if (pltypename && ciprefix("sp", pltypename) && ciprefix("S_", name))
        type = SV_SPARAM;
    else if (pltypename && ciprefix("sp", pltypename) && ciprefix("Y_", name))
        type = SV_ADMITTANCE;
    else if (pltypename && ciprefix("sp", pltypename) && ciprefix("Z_", name))
        type = SV_IMPEDANCE;
    else if (pltypename && ciprefix("sp", pltypename) && cieq(name, "NF"))
        type = SV_DB;
    else if (pltypename && ciprefix("sp", pltypename) && cieq(name, "NFmin"))
        type = SV_DB;
    else if (pltypename && ciprefix("sp", pltypename) && cieq(name, "Rn"))
        type = SV_IMPEDANCE;
    else if (pltypename && ciprefix("sp", pltypename) && cieq(name, "SOpt"))
        type = SV_NOTYPE;
    else if (pltypename && ciprefix("sp", pltypename) && ciprefix("Cy_", name))
        type = SV_CURRENT;
    /* Vectors of a loop-gain (stability) analysis, in its two plots (not in
       its operating point plot): computed results, not node voltages */
    else if (pltypename && ciprefix("stb", pltypename) && !ciprefix("stb op", pltypename) &&
             (ciprefix("phasemarginfreq", name) || ciprefix("gainmarginfreq", name)))
        type = SV_FREQUENCY;
    else if (pltypename && ciprefix("stb", pltypename) && !ciprefix("stb op", pltypename) &&
             (ciprefix("loopgain", name) || ciprefix("phasemargin", name) || ciprefix("gainmargin", name)))
        type = SV_NOTYPE;
    else if (pltypename && ciprefix("stb", pltypename) && !ciprefix("stb op", pltypename) &&
             ciprefix("stb_i", name))
        type = SV_CURRENT;
    /* current source ISRC parameters for current */
    else if (substring("@i", name) && (substring("[c]", name) || substring("[dc]", name) || substring("[current]", name)))
            type = SV_CURRENT;
    else if ((*name == '@') && substring("[g", name)) /* token starting with [g */
        type = SV_ADMITTANCE;
    else if ((*name == '@') && substring("[c", name))
        type = SV_CAPACITANCE;
    else if ((*name == '@') && substring("[i", name))
        type = SV_CURRENT;
    else if ((*name == '@') && substring("[q", name))
        type = SV_CHARGE;
    else if ((*name == '@') && substring("[p]", name)) /* token is exactly [p] */
        type = SV_POWER;
    else
        type = SV_VOLTAGE;

    return type;
}


static void
fileInit_pass2(runDesc *run)
{
    int i, type;

    bool keepbranch = cp_getvar("keep#branch", CP_BOOL, NULL, 0);

    for (i = 0; i < run->numData; i++) {

        char *name = run->data[i].name;

        /* Use run->type to detect SP analysis */
        type = guess_type(name, run->type);

        if (type == SV_CURRENT && !keepbranch) {
            char *branch = strstr(name, "#branch");
            if (branch)
                *branch = '\0';
            fprintf(run->fp, "\t%d\ti(%s)\t%s", i, name, ft_typenames(type));
            if (branch)
                *branch = '#';
        } else if (type == SV_VOLTAGE) {
            fprintf(run->fp, "\t%d\tv(%s)\t%s", i, name, ft_typenames(type));
        } else {
            fprintf(run->fp, "\t%d\t%s\t%s", i, name, ft_typenames(type));
        }

        if (run->data[i].gtype == GRID_XLOG)
            fprintf(run->fp, "\tgrid=3");

        fprintf(run->fp, "\n");
    }

    fprintf(run->fp, "%s:\n", run->binary ? "Binary" : "Values");
    fflush(run->fp);

    /*  Allocate Row buffer  */

    if (run->binary) {
        rowbuflen = (size_t) (run->numData);
        if (run->isComplex)
            rowbuflen *= 2;
        rowbuf = TMALLOC(double, rowbuflen);
    } else {
        rowbuflen = 0;
        rowbuf = NULL;
    }
}


static void
fileStartPoint(FILE *fp, bool bin, int num)
{
    if (!bin)
        fprintf(fp, "%d\t", num - 1);

    /*  reset buffer pointer to zero  */

    column = 0;
}


static void
fileAddRealValue(FILE *fp, bool bin, double value)
{
    if (bin)
        rowbuf[column++] = value;
    else
        fprintf(fp, "\t%.*e\n", DOUBLE_PRECISION, value);
}


static void
fileAddComplexValue(FILE *fp, bool bin, IFcomplex value)
{
    if (bin) {
        rowbuf[column++] = value.real;
        rowbuf[column++] = value.imag;
    } else {
        fprintf(fp, "\t%.*e,%.*e\n", DOUBLE_PRECISION, value.real,
                DOUBLE_PRECISION, value.imag);
    }
}


/* A real value of a device in a row of the file of this run. Every value
   of a complex file, as that of an ac analysis is, is a complex number:
   there the value is written with the imaginary part 0, as a plot holds it
   (AddRealValueToVector()). As one number it would be a line that 'load'
   refuses in an ASCII file, and in a binary file it would move every value
   behind it by 8 bytes. */
static void
fileAddRealDeviceValue(runDesc *run, double value)
{
    if (run->isComplex) {
        IFcomplex cvalue;
        cvalue.real = value;
        cvalue.imag = 0.0;
        fileAddComplexValue(run->fp, run->binary, cvalue);
    } else {
        fileAddRealValue(run->fp, run->binary, value);
    }
}


static void
fileEndPoint(FILE *fp, bool bin)
{
    /*  write row buffer to file  */
    /* otherwise the data has already been written */

    if (bin)
        fwrite(rowbuf, sizeof(double), rowbuflen, fp);
}


/* Here's the hack...  Run back and fill in the number of points. */

static void
fileEnd(runDesc *run)
{
    if (run->fp != stdout) {
        long place = ftell(run->fp);
        fseek(run->fp, run->pointPos, SEEK_SET);
        fprintf(run->fp, "%d", run->pointCount);
        fprintf(stdout, "\nNo. of Data Rows : %d\n", run->pointCount);
        fseek(run->fp, place, SEEK_SET);
    } else {
        /* Yet another hack-around */
        fprintf(stderr, "@@@ %ld %d\n", run->pointPos, run->pointCount);
    }

    fflush(run->fp);

    tfree(rowbuf);
}


/* The plot maintenance routines. */

static void
plotInit(runDesc *run)
{
    struct plot *pl = plot_alloc(run->type);
    struct dvec *v;
    int i;

    pl->pl_title = copy(run->name);
    pl->pl_name = copy(run->type);
    pl->pl_date = copy(datestring());
    pl->pl_ndims = 0;
    plot_new(pl);
    plot_setcur(pl->pl_typename);
    run->runPlot = pl;
    run->plotSerial = pl->pl_serial;

    /* This is a hack. */
    /* if any of them complex, make them all complex */
    run->isComplex = FALSE;
    for (i = 0; i < run->numData; i++)
        if (run->data[i].type == IF_COMPLEX)
            run->isComplex = TRUE;

    for (i = 0; i < run->numData; i++) {
        dataDesc *dd = &run->data[i];
        char *name;

        if (isdigit_c(dd->name[0]))
            name = tprintf("V(%s)", dd->name);
        else
            name = copy(dd->name);

        /* Use pl->pl_typename to detect SP analysis */
        v = dvec_alloc(name,
                       guess_type(name, pl->pl_typename),
                       run->isComplex
                       ? (VF_COMPLEX | VF_PERMANENT)
                       : (VF_REAL | VF_PERMANENT),
                       0, NULL);

        vec_new(v);
        dd->vec = v;
        dd->vecSerial = v->v_serial;
    }
}

/* The plot that a run has made, if it is still in the list of plots, and
   NULL if not. The address that the run kept is compared with the plots
   of the list and is not followed: the plot may have been destroyed. The
   address alone does not say that a plot is the one of the run: the
   memory of a plot that is destroyed is given to the next plot that is
   made ('load', 'setplot new'), which is in the list at that address
   then. So the number of the plot is asked as well, which no other plot
   has (pl_serial). */
static struct plot *
run_plot_listed(const runDesc *run)
{
    struct plot *pl;

    for (pl = plot_list; pl; pl = pl->pl_next)
        if (pl == run->runPlot)
            return pl->pl_serial == run->plotSerial ? pl : NULL;

    return NULL;
}


/* The plot on which the .measure lines of the circuit are evaluated behind
   a run that 'resume' has brought to its end (com_resume(), runcoms2.c):
   the plot of the analysis that is the last one of the circuit, the one
   that ci_last_an names, if it is in the list of plots. NULL if that
   analysis has written its rows into a file. The plot is told by its
   number: the run that has made it is over when this is asked. It need not
   be the plot in use. Commands have been run while the run was stopped,
   and an analysis of the run that was done again when the run went on has
   a new plot, which is in use then. */
struct plot *
OUTmeasPlot(void)
{
    struct plot *pl;

    if (lastanserial)
        for (pl = plot_list; pl; pl = pl->pl_next)
            if (pl->pl_serial == lastanserial)
                return pl;

    return NULL;
}


/* The plot of a run that was stopped, when the run goes on (beginPlot()).
   Commands have been run since the stop. They may have destroyed the
   plot ('destroy') or removed vectors of it ('unlet', 'remzerovec'), and
   the run still points at what it made: its next row would be written
   into memory that was freed.

   The run can go on in the plot if the plot is in the list of plots
   (listed) and still has the scale of the run; where the run has no
   scale, one of its vectors. A vector of the run that is not in the plot
   any more is forgotten, and so is one that a command has made real in a
   plot whose values are complex, which has no room for a row: such a
   vector gets no more rows and is left as the user has it. A vector of
   which only the values or their number were changed is written on, as
   ever.

   The vectors are told as the plot is (run_plot_listed()): by their
   addresses, which are compared and not followed, and by their numbers
   (v_serial). A vector that is gone may have had its address given to
   another one since, also to one of the same name in this plot ('unlet
   a in', 'let a = 5'), and that one is not a vector of the run. */
static bool
run_plot_sound(runDesc *run, bool *listed)
{
    struct plot *pl = run_plot_listed(run);
    struct dvec *v;
    NGHASHPTR there;
    bool sound = FALSE;
    int i;

    *listed = pl != NULL;
    if (!pl)
        return FALSE;

    /* the vectors that the plot has now */
    there = nghash_init_pointer(run->numData);
    for (v = pl->pl_dvecs; v; v = v->v_next)
        nghash_insert(there, v, v);

    for (i = 0; i < run->numData; i++) {
        dataDesc *dd = &run->data[i];

        v = dd->vec ? (struct dvec *) nghash_find(there, dd->vec) : NULL;
        if (v && (v->v_serial != dd->vecSerial ||
                  !(v->v_flags & VF_PERMANENT) ||
                  (run->isComplex && !iscomplex(v))))
            v = NULL;
        dd->vec = v;

        if (v && (i == run->refIndex || run->refIndex == -1))
            sound = TRUE;
    }

    nghash_free(there, NULL, NULL);

    return sound;
}


/* prepare the vector length data for memory allocation
   If new, and tran or pss, length is TSTOP / TSTEP plus some margin.
   If allocated length is exceeded, check progress. When > 20% then extrapolate memory needed,
   if less than 20% then just double the size.
   If not tran or pss, return fixed value (1024) of memory to be added.
   */
static inline int
vlength2delta(int len)
{
    if (savenone)
        return 1;        /* We need just a vector length of 1 */

    /* TSTOP / TSTEP */
    int points = ft_curckt->ci_ckt->CKTtimeListSize;
    /* transient and pss analysis (points > 0) upon start */
    if ((ft_curckt->ci_ckt->CKTmode & MODETRAN) && len == 0 && points > 0) {
        /* number of timesteps plus some overhead */
        return points + 100;
    }
    /* transient and pss if original estimate is exceeded */
    else if ((ft_curckt->ci_ckt->CKTmode & MODETRAN) && points > 0) {
        /* check where we are */
        double timerel = ft_curckt->ci_ckt->CKTtime / ft_curckt->ci_ckt->CKTfinalTime;
        /* return an estimate of the appropriate number of time points, if more than 20% of
           the anticipated total time has passed */
        if (timerel > 0.2) {
            int proposed = (int)(len / timerel) - len + 1;

            if (proposed > 0)
                return proposed;
            return 16; // Probably enough as past end of simulation.
        } else {
            /* If not, just double the available memory */

            return len;
        }
    }
    /* op */
    else if (ft_curckt->ci_ckt->CKTmode & MODEDCOP) {
        /* op with length 1 */
        return 1;
    }
    /* other analysis types that do not set CKTtimeListSize */
    else
        return 1024;
}

void
AddRealValueToVector(struct dvec *v, double value)
{
    if (savenone)
        v->v_length = 0;        /* always save new data to same location */

    if (v->v_length >= v->v_alloc_length)
        dvec_extend(v, v->v_length + vlength2delta(v->v_length));

    if (isreal(v)) {
        v->v_realdata[v->v_length] = value;
    } else {
        /* a real parading as a VF_COMPLEX */
        v->v_compdata[v->v_length].cx_real = value;
        v->v_compdata[v->v_length].cx_imag = 0.0;
    }

    v->v_length++;
    v->v_dims[0] = v->v_length; /* va, must be updated */
}

/* A vector that was removed from the plot while the run was stopped has
   no further row: the run has forgotten it (run_plot_sound()). */
static void
plotAddRealValue(dataDesc *desc, double value)
{
    if (desc->vec)
        AddRealValueToVector(desc->vec, value);
}

static void
plotAddComplexValue(dataDesc *desc, IFcomplex value)
{
    struct dvec *v = desc->vec;

    if (!v)
        return;

    if (savenone)
        v->v_length = 0;

    if (v->v_length >= v->v_alloc_length)
        dvec_extend(v, v->v_length + vlength2delta(v->v_length));

    v->v_compdata[v->v_length].cx_real = value.real;
    v->v_compdata[v->v_length].cx_imag = value.imag;

    v->v_length++;
    v->v_dims[0] = v->v_length; /* va, must be updated */
}


static void
plotEnd(runDesc *run)
{
    fprintf(stdout, "\nNo. of Data Rows : %d\n", run->pointCount);
}


/* ---- infotimes: the second plot of a transient analysis

   The line of a transient analysis may list times, infotimes=[...], and
   the run has a time point at each of them (DCtran()). The values of the
   circuit and of its devices at these points are the rows of a second
   plot of the run, INFO_PLOT_TITLE (doc/claude/specs/tran-infotimes.md):

   - its scale is time, and it has one row for each time point of the run
     that reached a time of the list;
   - its vectors are the nodes that the plot of a run has when nothing is
     saved and, for every instance of every device, each value that 'show'
     prints, that the device only gives and that is one real or integer
     number, under the name that 'save' takes for it: @m1[gm]. The save
     list does not count here;
   - it is made with its first row, so a run that reaches no time of its
     list has none. The plot of the run stays the current one, and the
     variable INFO_PLOT_VAR has the name by which 'setplot' takes this one;
   - a run that writes into a file has one plot open there. Its rows are
     kept in memory and are written when the plot of the run is complete,
     as the plot behind it (info_end()).

   The job of the analysis owns the handle, TRANinfoPlot: a run that is
   stopped goes on with it, and where a run is never ended it is freed
   with the job. The handle is a runDesc, so that the writers of a file
   take it. Nothing of it goes through OUTpData(): the plot is not
   interpolated, no row of it is counted or printed, and the callbacks of
   the shared library do not see it. */

#define INFO_PLOT_TITLE "Infotimes Snapshot"
#define INFO_PLOT_VAR   "infotimes_plot"

/* The size that the plot can come to is estimated before its first row:
   for each vector 8 bytes for each row that the run can still add, and
   what the vector takes beside its rows. That was measured on a chain of
   1000 MOS devices of level 54, 55511 vectors, as the largest size of the
   process with the plot less that of the run without it, by the number
   of vectors (section 5.9 of the spec): 340 bytes where the plot is in
   memory, the vector of the plot with its name and what the run keeps to
   ask for its value; 120 bytes where the run writes into a file and
   keeps the rows, for the name and what is kept to ask alone. A plot
   that is estimated above INFO_PLOT_LARGE bytes gets a warning. */
#define INFO_VEC_BYTES      340
#define INFO_VEC_BYTES_FILE 120
#define INFO_PLOT_LARGE     (256.0 * 1024.0 * 1024.0)


/* A node that the plot of a run has when nothing is saved: what
   beginPlot() leaves out there is left out here. */
static bool
info_node(const char *name)
{
    return !strstr(name, "probe_int_") &&
           !strstr(name, "#internal") &&
           !strstr(name, "#source") &&
           !strstr(name, "#drain") &&
           !strstr(name, "#collector") &&
           !strstr(name, "#collCX") &&
           !strstr(name, "#emitter") &&
           !strstr(name, "#base");
}


/* One value of a device, asked for as INPaName() asks for a saved
   @device[value], without CKTask() between the two: a value that the
   device cannot give here is no error of the run, with strict errors
   neither, and gets no message. */
static bool
info_ask(const dataDesc *d, CKTcircuit *ckt, double *value)
{
    IFvalue val, selector;

    memset(&val, 0, sizeof(val));
    memset(&selector, 0, sizeof(selector));
    if (DEVices[d->specType]->DEVask(ckt, d->specFast, d->specId, &val,
                                     &selector) != OK) {
        FREE(errMsg);
        return FALSE;
    }

    *value = d->type == IF_INTEGER ? (double) val.iValue : val.rValue;
    return TRUE;
}


/* The values of one device type that the plot has, as places in the table
   of the type, and their number. They are those that 'show' prints
   (param_forall() in device.c) and that the device only gives: it can be
   asked for them, and they cannot be set. Each is one real or integer
   number. Where the table has a word twice, a saved @device[word] is the
   first value of that word that can be asked for (INPaName()): the plot
   has that one under the name, or none. */
static int
info_values(const IFdevice *dev, int **placesp)
{
    IFparm *p = dev->instanceParms;
    int n = (p && dev->numInstanceParms) ? *dev->numInstanceParms : 0;
    int *places = NULL;
    int i, j, count = 0;

    for (i = 0; i < n; i++) {
        int kind = p[i].dataType & IF_VARTYPES;

        if (!(p[i].dataType & IF_ASK) ||
            (p[i].dataType & (IF_SET | IF_REDUNDANT | IF_UNINTERESTING)))
            continue;
        if (kind != IF_REAL && kind != IF_INTEGER)
            continue;
        for (j = 0; j < i; j++)
            /* case-lint: keyword - two words of the table of a device type, compared as INPaName() compares */
            if ((p[j].dataType & IF_ASK) && cieq(p[i].keyword, p[j].keyword))
                break;
        if (j < i)
            continue;
        if (!places)
            places = TMALLOC(int, n);
        places[count++] = i;
    }

    *placesp = places;
    return count;
}


/* An instance with this name is one whose values the plot has: the line
   of the analysis has no list of infodevices, or an entry of the list
   names the instance, as itself or as a pattern (ng_idmatch()). Each
   entry that names it is marked in hit: an entry that is not marked when
   every instance has been asked names nothing. */
static bool
info_named(const TRANan *job, const char *name, bool *hit)
{
    bool named = job->TRANinfoDevCount == 0;
    int i;

    for (i = 0; i < job->TRANinfoDevCount; i++)
        if (ng_idmatch(job->TRANinfoDevs[i], name))
            named = hit[i] = TRUE;

    return named;
}


/* One warning for the entries of infodevices that name no instance of the
   circuit: how many of how many, and the first three of them. The run
   goes on, as it does for a time of infotimes that it does not reach. */
static void
info_unnamed(const TRANan *job, const bool *hit)
{
    char *names = NULL;
    int i, missing = 0;

    for (i = 0; i < job->TRANinfoDevCount; i++)
        if (!hit[i] && ++missing <= 3) {
            char *more = names ?
                tprintf("%s, %s", names, job->TRANinfoDevs[i]) :
                copy(job->TRANinfoDevs[i]);
            tfree(names);
            names = more;
        }

    if (missing > 3)
        fprintf(cp_err, "Warning: infodevices: %d of %d names match no "
                "device: %s and %d more\n", missing, job->TRANinfoDevCount,
                names, missing - 3);
    else if (missing > 0)
        fprintf(cp_err, "Warning: infodevices: %d of %d names match no "
                "device: %s\n", missing, job->TRANinfoDevCount, names);
    tfree(names);
}


/* The handle of the plot, with what the plot has: the time, the nodes,
   and the values of the devices. A device is asked for each value here,
   at the time point of the first row: a value that it cannot give is not
   in the plot.

   Where the line of the analysis names devices, infodevices=[...], the
   plot has the values of the instances that an entry names, in the order
   that they have without the word, and the time and the nodes as ever.
   tran is the plot of the run, whose analysis is the job of the
   transient that calls (DCtran()): the job has the names, and is told
   what the plot has, for the run log. left is the number of rows that
   the run can still add to the plot, one for each time of its list that
   it had not reached before this time point. */
static runDesc *
info_begin(CKTcircuit *ckt, runDesc *tran, int left)
{
    runDesc *run = TMALLOC(struct runDesc, 1);
    TRANan *job = (TRANan *) tran->analysis;
    bool *hit = NULL;       /* the entries of infodevices that name something */
    int insts = 0;          /* the instances that have a value in the plot */
    double bytes;
    CKTnode *node;
    int i, type;

    if (job->TRANinfoDevCount > 0)
        hit = TMALLOC(bool, job->TRANinfoDevCount);

    run->analysis = tran->analysis;
    run->circuit = ckt;
    run->name = copy(tran->name);
    run->type = copy(INFO_PLOT_TITLE);
    run->writeOut = tran->writeOut;

    addDataDesc(run, "time", IF_REAL, -1, ckt->CKTmaxEqNum);

    /* the place of a node in this list is its place in the values of a
       time point, as it is for the plot of the run (CKTnames()). A node
       that has the name of the scale is left out, as beginPlot() leaves
       it out of the plot of the run: the plot has one vector of that
       name, and a program that reads 'time' reads the scale */
    for (node = ckt->CKTnodes->next, i = 0; node; node = node->next, i++)
        if (info_node(node->name) && !name_eq(node->name, "time"))
            addDataDesc(run, node->name, IF_REAL, i, 0);

    for (type = 0; type < DEVmaxnum; type++) {
        GENmodel *model;
        GENinstance *inst;
        IFparm *parms;
        int *places = NULL;
        int count = 0, k;

        if (!DEVices[type] || !ckt->CKThead[type])
            continue;

        if (DEVices[type]->DEVask)
            count = info_values(&DEVices[type]->DEVpublic, &places);
        /* A device type of which the plot has no value: its instances are
           looked at all the same where the line names devices, because an
           entry that names one of them names something. */
        if (!count && !hit)
            continue;

        parms = DEVices[type]->DEVpublic.instanceParms;

        for (model = ckt->CKThead[type]; model; model = model->GENnextModel)
            for (inst = model->GENinstances; inst; inst = inst->GENnextInstance) {
                int before = run->numData;

                if (!info_named(job, inst->GENname, hit))
                    continue;

                for (k = 0; k < count; k++) {
                    IFparm *p = &parms[places[k]];
                    dataDesc ask, *d;
                    double value;
                    char *name;

                    memset(&ask, 0, sizeof(ask));
                    ask.type = p->dataType & IF_VARTYPES;
                    ask.specType = type;
                    ask.specFast = inst;
                    ask.specId = p->id;
                    if (!info_ask(&ask, ckt, &value))
                        continue;

                    name = tprintf("@%s[%s]", inst->GENname, p->keyword);
                    addDataDesc(run, name, ask.type, 0, 0);
                    tfree(name);
                    d = &run->data[run->numData - 1];
                    d->regular = FALSE;
                    d->specType = type;
                    d->specFast = inst;
                    d->specId = p->id;
                }

                if (run->numData > before)
                    insts++;
            }

        tfree(places);
    }

    if (hit) {
        info_unnamed(job, hit);
        tfree(hit);
    }

    /* What the plot can come to: a vector for each of these, with a row
       for each time that is left. Where the run writes into a file, the
       rows are kept until the plot of the run is complete there. */
    bytes = (double) run->numData *
        ((run->writeOut ? INFO_VEC_BYTES_FILE : INFO_VEC_BYTES) + 8.0 * left);
    if (bytes > INFO_PLOT_LARGE)
        fprintf(cp_err, "Warning: infotimes: %d vectors at %d times take "
                "about %.0f MB; infodevices=[name ...] names fewer "
                "devices\n", run->numData, left, bytes / (1024.0 * 1024.0));

    /* for the line of the run log; a plot in memory adds its name
       (info_plot()) */
    job->TRANinfoVecs = run->numData;
    job->TRANinfoInsts = insts;
    job->TRANinfoName[0] = '\0';

    return run;
}


/* The plot in memory. It is put into the list of plots and is not made
   the current one: the plot of the run stays that, for the commands
   behind the analysis, for the data callback of the shared library, and
   for the event data of XSPICE, which belong to the plot of the run
   (plot_setcur()). So the vectors are linked here and not by vec_new(),
   which links into the current plot. */
static void
info_plot(runDesc *run)
{
    struct plot *pl = plot_alloc(run->type);
    int i;

    pl->pl_title = copy(run->name);
    pl->pl_name = copy(run->type);
    pl->pl_date = copy(datestring());
    pl->pl_ndims = 1;
    /* 'quit' in a session that has set 'askquit' names the plots that
       were not written into a file, and asks. It does not ask for this
       one, which the user did not make: it asks what it asks behind a
       run without the word */
    pl->pl_written = TRUE;
    plot_new(pl);
    run->runPlot = pl;
    run->plotSerial = pl->pl_serial;

    for (i = 0; i < run->numData; i++) {
        dataDesc *dd = &run->data[i];
        struct dvec *v;
        char *name;

        if (isdigit_c(dd->name[0]))
            name = tprintf("V(%s)", dd->name);
        else
            name = copy(dd->name);

        v = dvec_alloc(name, guess_type(name, pl->pl_typename),
                       VF_REAL | VF_PERMANENT, 0, NULL);
        v->v_plot = pl;
        v->v_next = pl->pl_dvecs;
        pl->pl_dvecs = v;
        /* the first one is the time */
        if (!pl->pl_scale)
            pl->pl_scale = v;
        dd->vec = v;
        dd->vecSerial = v->v_serial;
    }

    cp_vset(INFO_PLOT_VAR, CP_STRING, pl->pl_typename);
    /* and for the line of the run log (info_begin()) */
    snprintf(((TRANan *) run->analysis)->TRANinfoName,
             sizeof(((TRANan *) run->analysis)->TRANinfoName),
             "%s", pl->pl_typename);
}


/* The plot of a run that was stopped is still what the run has made: it
   is in the list of plots, and each vector is in it, real, with the rows
   of the run. Commands have been run since the stop, and may have
   destroyed the plot or changed its vectors. The vectors were put in
   front of the list of the plot one by one, so the list has them in the
   reverse order, behind and between those that commands have added. The
   plot and the vectors are told by their addresses and their numbers,
   as those of the run itself are (run_plot_listed()). */
static bool
info_sound(const runDesc *run)
{
    struct plot *pl = run_plot_listed(run);
    struct dvec *v;
    int i;

    if (!pl)
        return FALSE;

    i = run->numData - 1;
    for (v = pl->pl_dvecs; v && i >= 0; v = v->v_next)
        if (v == run->data[i].vec) {
            if (v->v_serial != run->data[i].vecSerial ||
                !isreal(v) || v->v_length != run->pointCount ||
                v->v_alloc_length < v->v_length ||
                (v->v_length > 0 && !v->v_realdata))
                return FALSE;
            i--;
        }

    return i < 0;
}


/* Room for the row that comes: for twice the rows that there are, and for
   no more than the run can still have, which is one for each time of its
   list that it had not reached before this row (left). */
static void
info_room(runDesc *run, int left)
{
    int room = MAX(2 * run->infoRoom, 4);
    int i;

    if (room > run->pointCount + left)
        room = run->pointCount + left;
    if (room <= run->pointCount)
        room = run->pointCount + 1;

    if (run->writeOut)
        run->infoRows = TREALLOC(double, run->infoRows,
                                 (size_t) room * (size_t) run->numData);
    else
        for (i = 0; i < run->numData; i++)
            dvec_extend(run->data[i].vec, room);

    run->infoRoom = room;
}


/* A transient analysis begins (restart) or goes on behind a stop.

   One that begins has no second plot yet: it gets one with its first row.
   A handle that is still there is of an earlier run of this job that was
   stopped and not gone on with: its plot stays as it is, and rows that
   were kept for a file are given up, as the plot of that run was never
   completed there.

   One that goes on adds its rows to the plot that it has, if the commands
   since the stop have left it as it was (info_sound()); if not, the rows
   to come are the first of a new plot. The variable is set for the plot
   that the run has and removed where it has none, so that it never names
   the plot of another run when the command returns. */
void
OUTinfoBegin(runDesc **infop, int restart)
{
    runDesc *run = *infop;

    if (run && (restart || (!run->writeOut && !info_sound(run)))) {
        freeRun(run);
        run = *infop = NULL;
    }

    if (run && !run->writeOut) {
        /* the vectors have the room that they say they have */
        run->infoRoom = run->pointCount;
        cp_vset(INFO_PLOT_VAR, CP_STRING, run->runPlot->pl_typename);
    } else {
        cp_remvar(INFO_PLOT_VAR);
    }
}


/* The time point that the run stands on has reached a time of its list:
   its values are a row of the second plot. They are taken where the plot
   of the run takes its row (CKTdump() in DCtran()), and from the same
   places: the time, the solution of the time point for the nodes, and
   the devices, asked as they are for a saved @device[value]. So a vector
   that both plots have has the same number in both. tran is the plot of
   the run: it says whether the run writes into a file. */
void
OUTinfoRow(runDesc **infop, CKTcircuit *ckt, runDesc *tran, int left)
{
    runDesc *run = *infop;
    int i, row;

    if (!tran)
        return;

    if (!run) {
        run = *infop = info_begin(ckt, tran, left);
        if (!run->writeOut)
            info_plot(run);
    }

    row = run->pointCount;
    if (row >= run->infoRoom)
        info_room(run, left);

    for (i = 0; i < run->numData; i++) {
        dataDesc *d = &run->data[i];
        double value = 0.0;

        if (d->outIndex == -1)
            value = ckt->CKTtime;
        else if (d->regular)
            value = ckt->CKTrhsOld[d->outIndex + 1];
        else
            /* a value that the device gave for the first row and does
               not give now is 0 */
            (void) info_ask(d, ckt, &value);

        if (run->writeOut) {
            run->infoRows[(size_t) row * (size_t) run->numData + (size_t) i] = value;
        } else {
            d->vec->v_realdata[row] = value;
            d->vec->v_length = row + 1;
            d->vec->v_dims[0] = row + 1;
        }
    }

    run->pointCount = row + 1;
}


/* The job is deleted. Where its run was ended, the handle went with the
   plot of the run (info_end()); this is for a run that was not: one that
   was stopped and never gone on with, or that an error ended without
   ending its plot. The plot in memory stays, with the rows that it has. */
void
OUTinfoFree(runDesc **infop)
{
    if (*infop) {
        freeRun(*infop);
        *infop = NULL;
    }
}


/* A plot leaves the list of plots: it is destroyed ('destroy'), or the
   circuit that it belongs to is removed with its plots ('removecirc').
   The variable does not go on naming it. */
void
OUTinfoGone(const struct plot *pl)
{
    char buf[BSIZE_SP];

    /* case-lint: keyword - the name of a plot against the title that this file gives such a plot */
    if (!pl->pl_name || !pl->pl_typename || !eq(pl->pl_name, INFO_PLOT_TITLE))
        return;

    /* case-lint: stored - the name by which a plot is listed against the one that the variable holds */
    if (cp_getvar(INFO_PLOT_VAR, CP_STRING, buf, sizeof(buf) - 1) && eq(buf, pl->pl_typename))
        cp_remvar(INFO_PLOT_VAR);
}


/* The plot of a run ends (OUTendPlot()). If it is that of a transient
   analysis which has a second plot, that one ends with it, whoever ends
   the run: the simulator at the end or at an error, or the front end for
   a circuit that it removes.

   The plot in memory is complete as it is. For a run that writes into a
   file the plot of the run is complete there now, and the rows that were
   kept are written behind it, as a plot of its own with the header of
   every plot. Not behind a plot of the run that has no row: the header of
   that one was left without its variables, and the file is as it is
   without the word. */
static void
info_end(runDesc *tran)
{
    JOB *job = tran->analysis;
    TRANan *tjob;
    runDesc *run;

    if (!job || !eq(spice_analysis_get_name(job->JOBtype), "TRAN"))
        return;
    tjob = (TRANan *) job;
    run = tjob->TRANinfoPlot;
    /* tran is the plot of the run itself, and no other plot that is
       begun and ended while the job runs */
    if (!run || tjob->TRANplot != tran)
        return;

    if (run->infoRows && tran->writeOut &&
        (tran->pointCount > 0 || tran->interpBegun)) {
        int i, row;

        run->fp = tran->fp;
        run->binary = tran->binary;
        fileInit(run);
        fileInit_pass2(run);
        for (row = 0; row < run->pointCount; row++) {
            fileStartPoint(run->fp, run->binary, row + 1);
            for (i = 0; i < run->numData; i++)
                fileAddRealValue(run->fp, run->binary,
                        run->infoRows[(size_t) row * (size_t) run->numData + (size_t) i]);
            fileEndPoint(run->fp, run->binary);
        }
        fflush(run->fp);
        tfree(rowbuf);
    }

    freeRun(run);
    tjob->TRANinfoPlot = NULL;
}


/* ParseSpecial takes something of the form "@name[param,index]" and rips
 * out name, param, andstrchr.
 */

static bool
parseSpecial(char *name, char *dev, char *param, char *ind)
{
    char *s;

    *dev = *param = *ind = '\0';

    if (*name != '@')
        return FALSE;
    name++;

    s = dev;
    while (*name && (*name != '['))
        *s++ = *name++;
    *s = '\0';

    if (!*name)
        return TRUE;
    name++;

    s = param;
    while (*name && (*name != ',') && (*name != ']'))
        *s++ = *name++;
    *s = '\0';

    if (*name == ']')
        return (!name[1] ? TRUE : FALSE);
    else if (!*name)
        return FALSE;
    name++;

    s = ind;
    while (*name && (*name != ']'))
        *s++ = *name++;
    *s = '\0';

    if (*name && !name[1])
        return TRUE;
    else
        return FALSE;
}


/* Reduce a name with a V() around it to the name inside, in buf.  Returns
   NULL on an opening parenthesis that is never closed, which both callers
   below report as "not the same name". */

static char *
name_unwrap(char *n, char *buf)
{
    char *s;

    if ((s = strchr(n, '(')) != NULL) {
        strcpy(buf, s);
        if ((s = strchr(buf, ')')) == NULL)
            return NULL;
        *s = '\0';
        return buf;
    }

    return n;
}


/* This routine must match two names with or without a V() around them.
   Both operands are names this run produced -- a variable name out of
   dataNames[] and the reference vector's name -- so the question is which
   column of the run this is, not whether two spellings are one name.  It
   stays byte exact in every mode, and folding it would delete a vector: a
   deck whose mid node is called Time keeps that node beside the constructed
   scale vector 'time' under preserve only because this compare is exact.
   doc/codex/issues/0056 criterion 2. */

static bool
name_eq(char *n1, char *n2)
{
    char buf1[BSIZE_SP], buf2[BSIZE_SP];

    if ((n1 = name_unwrap(n1, buf1)) == NULL)
        return FALSE;

    if ((n2 = name_unwrap(n2, buf2)) == NULL)
        return FALSE;

    /* case-lint: stored - both operands are names this run holds, see above */
    return (strcmp(n1, n2) ? FALSE : TRUE);
}


/* The same match for a name the caller asked for -- a .save card's token or a
   'save' command's -- against a name this run stores.  That is the frontend's
   Class C question and vec_name_eq() is its one answer: case insensitive
   under fold and preserve, exact only under distinguish.
   doc/claude/decisions/0001-distinguish.md decision 3, doc/codex/issues/0056
   criterion 1. */

static bool
name_eq_query(char *typed, char *stored)
{
    char buf1[BSIZE_SP], buf2[BSIZE_SP];

    if ((typed = name_unwrap(typed, buf1)) == NULL)
        return FALSE;

    if ((stored = name_unwrap(stored, buf2)) == NULL)
        return FALSE;

    return vec_name_eq(stored, typed);
}


/* Does the circuit itself know this name, exactly as the token spells it?
   Only the near miss below asks, and it asks because a circuit that has the
   token has no case mistake in it to report: a run whose columns are only
   part of the circuit -- noise, disto, sens and tf build their own column
   list holding none of the node voltages -- would otherwise offer the twin
   of a name the deck spelled correctly.  Branch currents are on the analog
   list too, under the '<name>#branch' that copynode()
   (src/frontend/breakp2.c) has already produced.

   A mixed-signal circuit has two node lists, and an XSPICE event node is on
   only the second: EVTinit() builds ckt->evt->info.node_table and puts
   nothing on ckt->CKTnodes.  The second is asked through Evt_Ckt_Has_Node()
   (src/xspice/evt/evtplot.c), which is Evt_Node_Name_Eq()'s case rule -- the
   event side of the same question vec_name_eq() answers here.
   doc/codex/issues/0057 criterion 3. */

static bool
ckt_knows_name(CKTcircuit *ckt, char *name)
{
    CKTnode *n;

    if (!ckt)
        return FALSE;

    for (n = ckt->CKTnodes; n; n = n->next)
        if (n->name && vec_name_eq(n->name, name))
            return TRUE;

#ifdef XSPICE
    if (Evt_Ckt_Has_Node(ckt, name))
        return TRUE;
#endif

    return FALSE;
}


/* A name this circuit has that differs from the token only in case, or NULL.
   The '!eq' is the whole of the test's meaning and not a micro-optimisation:
   a name equal ignoring case AND equal byte for byte is the token itself,
   which is not a near miss.  Reachable with ".save all" in force, where a
   named save entry is never marked used and its column is in the run all the
   same -- without the exclusion that deck is told 'onoise_spectrum' differs
   only in case from 'onoise_spectrum'.

   The event node table is deliberately not searched: an event node with a
   case variant has its own diagnostic in EVTnode_case_check()
   (src/xspice/evt/evttermi.c, doc/claude/decisions/0003), and reaching the
   event table here would need a second lookup shape -- this scan folds,
   Evt_Node_Name_Eq() does not.  So a save spelled DOUT against the event
   node dout is silent from this site; that is a stated gap, recorded in
   doc/codex/issues/0057 criterion 3. */

static bool
case_twin_p(const char *token, const char *stored)
{
    /* case-lint: neither - the deliberate case-insensitive twin scan of decision 2, not an identity test */
    if (!cieq(token, stored))
        return FALSE;

    /* case-lint: neither - excludes the token itself from its own twin scan */
    return eq(token, stored) ? FALSE : TRUE;
}


static char *
ckt_case_twin(CKTcircuit *ckt, char *name)
{
    CKTnode *n;

    if (!ckt)
        return NULL;

    for (n = ckt->CKTnodes; n; n = n->next)
        if (n->name && case_twin_p(name, n->name))
            return n->name;

    return NULL;
}


/* The tokens this simulation has already reported, emptied by dosim()
   (src/frontend/runcoms.c) when the next one starts.  beginPlot() runs once
   per plot and one analysis may open several -- noise opens two, disto up to
   six -- so without a memory the report would count plots instead of
   mistakes and a consumer counting lines would read one mistake as two or
   six.  That is doc/codex/issues/0046's hazard and doc/codex/issues/0058's,
   and refusing it is doc/codex/issues/0057 criterion 6, whose unit is one
   line per token per simulation. */

static wordlist *save_miss_reported = NULL;


void
OUTsaveMissClear(void)
{
    wl_free(save_miss_reported);
    save_miss_reported = NULL;
}


static bool
save_miss_first_time(char *name)
{
    wordlist *wl;

    for (wl = save_miss_reported; wl; wl = wl->wl_next)
        /* case-lint: neither - a token against a remembered copy of itself, a dedup and not an identity test */
        if (eq(wl->wl_word, name))
            return FALSE;

    save_miss_reported = wl_cons(copy(name), save_miss_reported);

    return TRUE;
}


/* A save name that missed AND has a case variant among the names this run
   does have.  Both halves are required, which is the whole of this report's
   contract: decision 2 of doc/claude/decisions/0001-distinguish.md, ":76-78",
   conditions the near-miss warning on exactly that pair, and the wider report
   0057 first shipped -- every unresolved save name, in every mode -- was
   withdrawn because a name that is merely absent is not a case defect and is
   not this diagnostic's business.  An unresolved .save has always been silent
   here and is silent again; what is new is only the case near miss, at a
   resolution site decision 2's table did not list.  Returns TRUE when it
   spoke, so that a .print-derived token gets this message instead of, and not
   beside, "can't parse".

   Structurally this fires only under distinguish, and the mode test says so
   rather than relying on the argument: under fold and preserve the resolution
   in Pass 1 folds (name_eq_query(), doc/codex/issues/0056), so a token with a
   case variant among the run's columns cannot reach here at all.  The two
   shipped modes are therefore byte identical to what they printed before,
   which is the claim the withdrawal is worth making.

   The wording is decision 2's, duplicated rather than reused because
   vec_warn_case_near_miss() (src/frontend/vectors.c) needs a plot's lookup
   table and there is no plot here yet -- plotInit() is below.  That is
   doc/codex/issues/0032's conclusion for rawfile.c's scale= reference, for
   the same reason. */

static bool
report_save_case_miss(runDesc *run, char *name, int numNames, char **dataNames)
{
    char buf[BSIZE_SP];
    char *stored;
    int j;

    if (inp_case_mode() != NG_CASE_DISTINGUISH)
        return FALSE;

    if (ckt_knows_name(run->circuit, name))
        return FALSE;

    stored = NULL;

    for (j = 0; j < numNames; j++) {
        char *column = name_unwrap(dataNames[j], buf);
        if (column && case_twin_p(name, column)) {
            stored = dataNames[j];
            break;
        }
    }

    /* dataNames[] is the column list of the analysis opening this plot, and
       for op, dc, ac and tran that is the circuit's node list entire; noise,
       disto, sens and tf build their own, holding none of the node voltages,
       so a deck whose only analysis is one of those needs the node list
       asked as well.  dataNames[] is searched first, so the twin named is
       the one the run would have produced when it has one. */
    if (!stored)
        stored = ckt_case_twin(run->circuit, name);

    if (!stored)
        return FALSE;

    if (!save_miss_first_time(name))
        return TRUE;

    fprintf(cp_err,
            "Warning: no vector named '%s'; '%s' differs only in case (casemode=distinguish)\n",
            name, stored);

    return TRUE;
}


/* The value of a saved name "@device[parameter]" for one row. TRUE with
   the value in val and its kind in desc->type: IF_REAL, IF_INTEGER or, in
   a run whose rows are complex, IF_COMPLEX. FALSE for a name that the
   circuit does not have.

   A row of a plot or of a rawfile holds numbers, all of them real or all
   of them complex. A flag is the integer 1 or 0. A value that a row
   cannot hold is a real 0 in every row, with one warning that names it:
   a complex value in a run whose rows are real, a text, an array, and
   whatever else is no number. The device is not asked for it again in
   this run. For an array that matters: a device makes a new one each
   time it is asked (VSRCask(), osdi_read_param()), and the one who asked
   frees it, as parmtolist() (spiceif.c) and free_if_vec() (device.c) do.
   A text is not freed: that of a Verilog-A module is the module's own.

   The value is all zero before the device is asked, so that an answer
   which sets nothing is 0 and not what the stack of the caller held: a
   resistor answers so for its ac sensitivity when there is no
   sensitivity analysis (RESask()). */
static bool
getSpecial(dataDesc *desc, runDesc *run, IFvalue *val)
{
    IFvalue selector;
    struct variable *vv;

    memset(val, 0, sizeof(*val));

    if (desc->refused)
        return TRUE;

    selector.iValue = desc->specIndex;
    if (INPaName(desc->specParamName, val, run->circuit, &desc->specType,
                 desc->specName, &desc->specFast, ft_sim, &desc->type,
                 &selector) == OK) {
        const char *why;

        /* the kind of the value, without the other bits */
        desc->type &= IF_VARTYPES;

        if (desc->type & IF_VECTOR) {
            /* the array that the device made for this question; all the
               members of the union are pointers */
            tfree(val->v.vec.rVec);
            why = "an array, not one number";
        } else {
            switch (desc->type) {
            case IF_REAL:
                return TRUE;
            case IF_INTEGER:
                /* Enhancement-32: integer instance params/opvars (e.g. OSDI
                   event counters) are recorded as reals downstream */
                return TRUE;
            case IF_FLAG:
                val->iValue = val->iValue ? 1 : 0;
                desc->type = IF_INTEGER;
                return TRUE;
            case IF_COMPLEX:
                if (run->isComplex)
                    return TRUE;
                why = "a complex value in an analysis whose values are real";
                break;
            case IF_STRING:
                why = "a text, not a number";
                break;
            default:
                why = "not a number";
                break;
            }
        }

        fprintf(stderr, "Warning: %s is saved as 0: %s\n", desc->name, why);
        memset(val, 0, sizeof(*val));
        desc->type = IF_REAL;
        desc->refused = TRUE;
        return TRUE;
    }

    if ((vv = if_getstat(run->circuit, &desc->name[1])) != NULL) {
        /* skip @ sign */
        desc->type = IF_REAL;
        if (vv->va_type == CP_REAL)
            val->rValue = vv->va_real;
        else if (vv->va_type == CP_NUM)
            val->rValue = vv->va_num;
        else if (vv->va_type == CP_BOOL)
            val->rValue = (vv->va_bool ? 1.0 : 0.0);
        else
            return FALSE; /* not a real */
        tfree(vv);
        return TRUE;
    }

    return FALSE;
}


static void
freeRun(runDesc *run)
{
    int i;

    for (i = 0; i < run->numData; i++) {
        tfree(run->data[i].name);
        tfree(run->data[i].specParamName);
    }

    tfree(run->data);
    tfree(run->type);
    tfree(run->name);
    tfree(run->interpValueOld);
    tfree(run->interpValueNew);
    tfree(run->interpHeld);
    tfree(run->interpHeldSet);
    tfree(run->infoRows);

    tfree(run);
}


/* The simulator asks whether it is to pause: for an interrupt of the
   user, or for the request of a row (stop_request()).

   Such a request is for the analysis that the row is of, and no other
   one takes it. That analysis takes it at its next question: behind the
   row, or in front of its first point where the row is the one of the
   operating point that the analysis keeps in a plot of its own
   (.options keepopinfo), a plot that is ended before the analysis asks.
   Behind its last row an analysis does not ask, a transient is at its
   end there, and the request is left. Taken by the next analysis that
   asks, it would stop the wrong one: the operating point behind a
   transient that ends on the row of its 'stop after' was given up for
   it. So the request is given up where an analysis asks that is not the
   one it was made for, the next one of the same 'run', and the analysis
   of the next command begins without one (OUTstopForget()). An
   interrupt of the user is not the request of a row: whichever analysis
   asks takes it. doc/codex/issues/0130 */
int
OUTstopnow(void)
{
    if (shouldstop && !(ft_curckt && ft_curckt->ci_ckt &&
                        ft_curckt->ci_ckt->CKTcurJob == stopjob))
        shouldstop = FALSE;

    if (ft_intrpt || shouldstop) {
        ft_intrpt = shouldstop = FALSE;
        return (1);
    }

    return (0);
}


/* The command of an analysis begins (dosim(), runcoms.c). No row of that
   analysis has asked for a stop yet: a request that is still there is of
   an analysis before it, which did not ask behind the row that made it.
   That is one which ended on that row, or a transient that $stop of a
   Verilog-A module has suspended at the time point of a stop that was
   met and that is given up for this command. OUTstopnow() tells the two
   analyses apart by their jobs, and the job of this command may have
   been made where the one before it was freed. */
void
OUTstopForget(void)
{
    shouldstop = FALSE;
}


/* Print out error messages. */

static struct mesg {
    char *string;
    long flag;
} msgs[] = {
    { "Warning", ERR_WARNING } ,
    { "Fatal error", ERR_FATAL } ,
    { "Panic", ERR_PANIC } ,
    { "Note", ERR_INFO } ,
    { NULL, 0 }
};


void
OUTerror(int flags, char *format, IFuid *names)
{
    struct mesg *m;
    char buf[BSIZE_SP], *s, *bptr;
    int nindex = 0;

    if ((flags == ERR_INFO) && cp_getvar("printinfo", CP_BOOL, NULL, 0))
        return;

    for (m = msgs; m->flag; m++)
        if (flags & m->flag)
            fprintf(cp_err, "%s: ", m->string);

    for (s = format, bptr = buf; *s; s++) {
        if (*s == '%' && (s == format || s[-1] != '%') && s[1] == 's') {
            if (names[nindex])
                strcpy(bptr, names[nindex]);
            else
                strcpy(bptr, "(null)");
            bptr += strlen(bptr);
            s++;
            nindex++;
        } else {
            *bptr++ = *s;
        }
    }

    *bptr = '\0';
    fprintf(cp_err, "%s\n", buf);
    fflush(cp_err);
}


void
OUTerrorf(int flags, const char *format, ...)
{
    struct mesg *m;
    va_list args;

    if ((flags == ERR_INFO) && cp_getvar("printinfo", CP_BOOL, NULL, 0))
        return;

    for (m = msgs; m->flag; m++)
        if (flags & m->flag)
            fprintf(cp_err, "%s: ", m->string);

    va_start (args, format);

    vfprintf(cp_err, format, args);
    fputc('\n', cp_err);

    fflush(cp_err);

    va_end(args);
}


/* A saved integer on the grid of "option interp". An integer, the region
   of operation of a transistor or a count of events, is not interpolated:
   at the time of a point of the grid it has the value of the nearer of the
   two computed timepoints, older at timeold and newer at timenew, and the
   newer value at equal distance. So every value that is written is one the
   device reported. */
static double
InterpInteger(double gridtime, double timeold, double timenew, double older, double newer)
{
    return (gridtime - timeold < timenew - gridtime) ? older : newer;
}


/* With "option interp": whether the print step is too small to move the
   grid on from gridtime. A print step below the resolution of a time of
   that size adds nothing to it (.tran 1e-26 2n 1n), and a loop that goes
   from point to point of such a grid never ends. A grid that fine has a
   point wherever a double can hold a time: every computed point is one
   of its points and has its row. The sum is stored before it is
   compared, so that it has the precision of the times of the grid. */
static bool
InterpGridStuck(CKTcircuit *ckt, double gridtime)
{
    volatile double next = gridtime + ckt->CKTstep;

    return !(next > gridtime);
}


/* With "option interp": the first point of the grid that can have a row,
   asked for when the first computed point of a run is handed over, at
   reftime. The grid begins one print step behind the start time. With a
   start time above 0 the first computed point may lie behind points of
   the grid. No computed point before them is handed over, so there is
   nothing to interpolate their values from, and they get no row. On a
   grid that the print step cannot move on, the computed point is the
   first point. */
static double
InterpGridBegin(CKTcircuit *ckt, double reftime)
{
    double gridtime = ckt->CKTinitTime + ckt->CKTstep;

    while (gridtime < reftime) {
        if (InterpGridStuck(ckt, gridtime))
            return reftime;
        gridtime += ckt->CKTstep;
    }

    return gridtime;
}


/* With "option interp": whether the point of the grid at gridtime lies
   before the stop time and so has a row of its own. The points of the
   grid are made by adding the print step again and again. Where the stop
   time is one of them, the sum can fall short of it by the rounding of
   the additions, at most half a unit in the last place of a time for
   each. Such a point is the stop time, which has its row anyway. */
static bool
InterpBeforeStop(CKTcircuit *ckt, double gridtime)
{
    double steps = (ckt->CKTfinalTime - ckt->CKTinitTime) / ckt->CKTstep;

    return ckt->CKTfinalTime - gridtime >
           (steps + 1.0) * DBL_EPSILON * ckt->CKTfinalTime;
}


/* Hands one computed point of a transient with "option interp" to the
   rawfile and writes one row at most. Returns TRUE if the computed point
   has another row: OUTpData() counts it and calls again. */
static bool
InterpFileAdd(runDesc *run, IFvalue *refValue, IFvalue *valuePtr)
{
    int i;
    /* What is kept from one computed point to the next is that of the
       run (runDesc): the times of the two computed points between which a
       row is interpolated and the next point of the grid, which go back
       into the run below, and the values of the two points. The first
       computed point of a run sets what it reads of the times. */
    double timeold = run->interpTimeOld, timenew = run->interpTimeNew;
    double timestep = run->interpTimeStep;
    double *valueold = run->interpValueOld, *valuenew = run->interpValueNew;
    bool nodata = FALSE;
    bool interpolatenow = FALSE;
    bool more = FALSE;
    bool firstpoint = !run->interpBegun;

    /* The first computed point of this run. It is not told by pointCount,
       which counts the rows: with a start time above 0 points are left out
       before the first row, and pointCount is 1 again at each of them. */
    if (!run->interpBegun) {
        fileInit_pass2(run);
        timestep = InterpGridBegin(run->circuit, refValue->rValue);
        run->interpBegun = TRUE;
    }

    if (run->refIndex != -1) {
        /*  On a grid that the print step cannot move on, this computed
            point is the next point  */
        if (refValue->rValue > timestep &&
            InterpGridStuck(run->circuit, timestep))
            timestep = refValue->rValue;

        /*  Save first time step  */
        if (refValue->rValue == run->circuit->CKTinitTime) {
            fileStartPoint(run->fp, run->binary, run->pointCount);
            fileAddRealValue(run->fp, run->binary, run->circuit->CKTinitTime);
            interpolatenow = nodata = FALSE;
        }
        /*  Save last time step, behind the points of the grid that the
            step to it has passed  */
        else if (refValue->rValue == run->circuit->CKTfinalTime &&
                 !InterpBeforeStop(run->circuit, timestep)) {
            fileStartPoint(run->fp, run->binary, run->pointCount);
            fileAddRealValue(run->fp, run->binary, run->circuit->CKTfinalTime);
            interpolatenow = nodata = FALSE;
        }
        /*  Save exact point  */
        else if (refValue->rValue == timestep) {
            fileStartPoint(run->fp, run->binary, run->pointCount);
            fileAddRealValue(run->fp, run->binary, timestep);
            timestep += run->circuit->CKTstep;
            interpolatenow = nodata = FALSE;
        }
        else if (refValue->rValue > timestep) {
            /* add the next time step value to the vector */
            fileStartPoint(run->fp, run->binary, run->pointCount);
            timenew = refValue->rValue;
            fileAddRealValue(run->fp, run->binary, timestep);
            timestep += run->circuit->CKTstep;
            nodata = FALSE;
            interpolatenow = TRUE;
            /* The step has passed the next point of the grid as well, or
               ends at the stop time: another row, for which the values
               of the computed point before this one are kept */
            more = refValue->rValue > timestep ||
                   refValue->rValue == run->circuit->CKTfinalTime;
        }
        else {
            /* Do not save this step */
            run->pointCount--;
            nodata = TRUE;
            interpolatenow = FALSE;
        }
#ifndef HAS_WINGUI
        if (!orflag && !ft_norefprint && !cp_background) {
            currclock = clock();
            if ((currclock-lastclock) > (0.25*CLOCKS_PER_SEC)) {
                fprintf(stdout, " Reference value : % 12.5e\r",
                        refValue->rValue);
                fflush(stdout);
                lastclock = currclock;
            }
        }
#endif

    }

    for (i = 0; i < run->numData; i++) {
        /* we've already printed reference vec first */
        if (run->data[i].outIndex == -1)
            continue;

#ifdef TCL_MODULE
        /* a computed point once, with its last row */
        if (!more)
            blt_add(i, refValue ? refValue->rValue : NAN);
#endif

        if (run->data[i].regular) {
        /*  Store value or interpolate and store or do not store any value to file */
            if (!interpolatenow && !nodata) {
                /* store the first or last value */
                valueold[i] = valuePtr->v.vec.rVec [run->data[i].outIndex];
                fileAddRealValue(run->fp, run->binary, valueold[i]);
            }
            else if (interpolatenow) {
            /*  Interpolate time if actual time is greater than proposed next time step  */
                double newval;
                valuenew[i] = valuePtr->v.vec.rVec [run->data[i].outIndex];
                newval = (timestep -  run->circuit->CKTstep - timeold)/(timenew - timeold) * (valuenew[i] - valueold[i]) + valueold[i];
                fileAddRealValue(run->fp, run->binary, newval);
                if (!more)
                    valueold[i] = valuenew[i];
            }
            else if (nodata)
                /* Just keep the transient output value corresponding to timeold, 
                    but do not store to file */
                valueold[i] = valuePtr->v.vec.rVec [run->data[i].outIndex];
        } else {
            IFvalue val;
            /* should pre-check instance */
            if (!getSpecial(&run->data[i], run, &val)) {

                /*  If this is the first data point, print a warning for any unrecognized
                    variables, since this has not already been checked  */
                if (firstpoint)
                fprintf(stderr, "Warning: unrecognized variable - %s\n",
                        run->data[i].name);
                /*  A 0 in every row. A computed point that is left out has
                    no row, and nothing is written for it  */
                if (!nodata) {
                    val.rValue = 0;
                    fileAddRealValue(run->fp, run->binary, val.rValue);
                }
                continue;
            }
            /* An integer value is kept and written as a real, as the
               writer without interpolation does (OUTpData()). */
            if (run->data[i].type == IF_INTEGER)
                val.rValue = (double) val.iValue;
            if (!interpolatenow && !nodata) {
                /* store the first or last value */
                valueold[i] = val.rValue;
                fileAddRealValue(run->fp, run->binary, valueold[i]);
            }
            else if (interpolatenow) {
            /*  Interpolate time if actual time is greater than proposed next time step  */
                double newval;
                valuenew[i] = val.rValue;
                if (run->data[i].type == IF_INTEGER)
                    newval = InterpInteger(timestep - run->circuit->CKTstep, timeold, timenew, valueold[i], valuenew[i]);
                else
                    newval = (timestep -  run->circuit->CKTstep - timeold)/(timenew - timeold) * (valuenew[i] - valueold[i]) + valueold[i];
                fileAddRealValue(run->fp, run->binary, newval);
                if (!more)
                    valueold[i] = valuenew[i];
            }
            else if (nodata)
                /* Just keep the transient output value corresponding to timeold, 
                    but do not store to file */
                valueold[i] = val.rValue;
        }

#ifdef TCL_MODULE
        if (!more)
            blt_add(i, valuePtr->v.vec.rVec [run->data[i].outIndex]);
#endif

    }
    /*  The computed point is the older one of the next interpolation,
        once it has no further row  */
    if (!more)
        timeold = refValue->rValue;
    /*  The times are kept in the run  */
    run->interpTimeOld = timeold;
    run->interpTimeNew = timenew;
    run->interpTimeStep = timestep;
    /*  The row is complete. A computed point that is left out has no row,
        and the buffer of a binary file still holds the row before it  */
    if (!nodata)
        fileEndPoint(run->fp, run->binary);

    /*  Check that the write to disk completed successfully, otherwise abort  */
    if (ferror(run->fp)) {
        fprintf(stderr, "Warning: rawfile write error !!\n");
        stop_request(run);
    }

    /*  The stops are asked for a row. A computed point that is left out
        has none: the count of the rows is that of the row before, for
        which they have been asked, and 'stop after' would be met again  */
    if (!nodata && ft_bpcheck(run->runPlot, run->pointCount) == FALSE)
        stop_request(run);

#ifdef TCL_MODULE
    Tcl_ExecutePerLoop();
#elif defined SHARED_MODULE
    sh_ExecutePerLoop();
#endif
    return more;
}

/* With "option interp": one value of the row that InterpPlotAdd() is
   making, for the vector i of the run. It is added to the plot, or, with
   hold, kept with the row that a stop keeps back. */
static void
InterpPlotValue(runDesc *run, int i, double value, bool hold)
{
    if (hold) {
        size_t at = (size_t) run->interpHeldRows * (size_t) run->numData + (size_t) i;

        run->interpHeld[at] = value;
        run->interpHeldSet[at] = TRUE;
    } else {
        plotAddRealValue(&run->data[i], value);
    }
}


/* With "option interp": adds to the plot the rows that a stop has kept
   back, the oldest first. Each is a row like any other: it is counted,
   and the stops are asked for it. A stop that is met keeps the rows
   behind it back once more. With all, at the end of the run or when the
   run goes on without the option, every row is added and no stop is
   asked.

   A computed step that is longer than the print step has several rows.
   A stop is met at one of them, and the run has to stop with that row as
   its last one: 'stop after 30' with 30 rows, 'stop when time = 30n' with
   the row of 30 ns. The simulator stops behind the computed point, so the
   other rows of the point are made while its values are at hand, by the
   code that makes them in a run that is not stopped, and wait here. The
   run that goes on computes its next point first; its rows come behind
   those that wait, and wait with them if a stop is met among those. */
static void
InterpPlotRelease(runDesc *run, bool all)
{
    int i, row = 0;
    size_t width = (size_t) run->numData;

    while (row < run->interpHeldRows && (all || !shouldstop)) {
        double *value = run->interpHeld + (size_t) row * width;
        bool *set = run->interpHeldSet + (size_t) row * width;

        for (i = 0; i < run->numData; i++) {
            if (!set[i])
                continue;
#ifdef TCL_MODULE
            /*Locks the blt vector to stop access*/
            blt_lockvec(i);
#endif
            plotAddRealValue(&run->data[i], value[i]);
#ifdef TCL_MODULE
            /*relinks and unlocks vector*/
            blt_relink(i, (run->data[i]).vec);
#endif
        }
        row++;
        run->pointCount++;

        gr_iplot(run->runPlot);

        if (!all && ft_bpcheck(run->runPlot, run->pointCount) == FALSE)
            stop_request(run);

#ifdef TCL_MODULE
        Tcl_ExecutePerLoop();
#elif defined SHARED_MODULE
        sh_ExecutePerLoop();
#endif
    }

    /* the rows that go on waiting are the first ones again */
    run->interpHeldRows -= row;
    if (row > 0 && run->interpHeldRows > 0) {
        size_t cells = (size_t) run->interpHeldRows * width;

        memmove(run->interpHeld, run->interpHeld + (size_t) row * width,
                cells * sizeof(double));
        memmove(run->interpHeldSet, run->interpHeldSet + (size_t) row * width,
                cells * sizeof(bool));
    }
}


/* The same for the plot in memory: one computed point, one row at most,
   TRUE if the computed point has another row. */
static bool
InterpPlotAdd(runDesc *run, IFvalue *refValue, IFvalue *valuePtr)
{
    int i, iscale = -1;
    /* The times and the values that the run keeps, as in InterpFileAdd() */
    double timeold = run->interpTimeOld, timenew = run->interpTimeNew;
    double timestep = run->interpTimeStep;
    double *valueold = run->interpValueOld, *valuenew = run->interpValueNew;
    bool nodata = FALSE;
    bool interpolatenow = FALSE;
    bool more = FALSE;
    /* A stop has been met, at a row of this computed point or at one of
       the rows that were kept back before it, and the run stops with that
       row as its last one. The row that is made now is not for the plot
       yet: it is kept back, and InterpPlotRelease() adds it when the run
       goes on. What is kept of the computed point for the interpolation
       is the same either way. */
    bool hold = shouldstop;

    /* The first computed point of this run, as in InterpFileAdd() */
    if (!run->interpBegun) {
        timestep = InterpGridBegin(run->circuit, refValue->rValue);
        run->interpBegun = TRUE;
    }

    /* room for one more row behind those that are kept back, with none
       of its values there yet */
    if (hold) {
        size_t cells = (size_t) (run->interpHeldRows + 1) * (size_t) run->numData;

        run->interpHeld = TREALLOC(double, run->interpHeld, cells);
        run->interpHeldSet = TREALLOC(bool, run->interpHeldSet, cells);
        for (i = 0; i < run->numData; i++)
            run->interpHeldSet[cells - (size_t) run->numData + (size_t) i] = FALSE;
    }

    /* find the scale vector */
    for (i = 0; i < run->numData; i++)
        if (run->data[i].outIndex == -1) {
            iscale = i;
            break;
        }
    if (iscale == -1)
        fprintf(stderr, "Error: no scale vector found\n");

#ifdef TCL_MODULE
    /*Locks the blt vector to stop access*/
    blt_lockvec(iscale);
#endif

    /*  On a grid that the print step cannot move on, this computed point
        is the next point, as in InterpFileAdd()  */
    if (refValue->rValue > timestep &&
        InterpGridStuck(run->circuit, timestep))
        timestep = refValue->rValue;

    /*  Save first time step  */
    if (refValue->rValue == run->circuit->CKTinitTime) {
        InterpPlotValue(run, iscale, refValue->rValue, hold);
        interpolatenow = nodata = FALSE;
    }
    /*  Save last time step, behind the points of the grid that the step
        to it has passed  */
    else if (refValue->rValue == run->circuit->CKTfinalTime &&
             !InterpBeforeStop(run->circuit, timestep)) {
        InterpPlotValue(run, iscale, run->circuit->CKTfinalTime, hold);
        interpolatenow = nodata = FALSE;
    }
    /*  Save exact point  */
    else if (refValue->rValue == timestep) {
        InterpPlotValue(run, iscale, timestep, hold);
        timestep += run->circuit->CKTstep;
        interpolatenow = nodata = FALSE;
    }
    else if (refValue->rValue > timestep) {
        /* add the next time step value to the vector */
        timenew = refValue->rValue;
        InterpPlotValue(run, iscale, timestep, hold);
        timestep += run->circuit->CKTstep;
        nodata = FALSE;
        interpolatenow = TRUE;
        /* The step has passed the next point of the grid as well, or ends
           at the stop time: another row, for which the values of the
           computed point before this one are kept */
        more = refValue->rValue > timestep ||
               refValue->rValue == run->circuit->CKTfinalTime;
    }
    else {
        /* Do not save this step */
        run->pointCount--;
        nodata = TRUE;
        interpolatenow = FALSE;
    }

#ifdef TCL_MODULE
    /*relinks and unlocks vector*/
    blt_relink(iscale, (run->data[iscale]).vec);
#endif

#ifndef HAS_WINGUI
    if (!orflag && !ft_norefprint && !cp_background) {
        currclock = clock();
        if ((currclock-lastclock) > (0.25*CLOCKS_PER_SEC)) {
            fprintf(stdout, " Reference value : % 12.5e\r",
                    refValue->rValue);
            fflush(stdout);
            lastclock = currclock;
        }
    }
#endif

    for (i = 0; i < run->numData; i++) {
        if (i == iscale)
            continue;

#ifdef TCL_MODULE
        /*Locks the blt vector to stop access*/
        blt_lockvec(i);
#endif

        if (run->data[i].regular) {
        /*  Store value or interpolate and store or do not store any value to file */
            if (!interpolatenow && !nodata) {
                /* store the first or last value */
                valueold[i] = valuePtr->v.vec.rVec [run->data[i].outIndex];
                InterpPlotValue(run, i, valueold[i], hold);
            }
            else if (interpolatenow) {
            /*  Interpolate time if actual time is greater than proposed next time step  */
                double newval;
                valuenew[i] = valuePtr->v.vec.rVec [run->data[i].outIndex];
                newval = (timestep -  run->circuit->CKTstep - timeold)/(timenew - timeold) * (valuenew[i] - valueold[i]) + valueold[i];
                InterpPlotValue(run, i, newval, hold);
                if (!more)
                    valueold[i] = valuenew[i];
            }
            else if (nodata)
                /* Just keep the transient output value corresponding to timeold, 
                    but do not store to file */
                valueold[i] = valuePtr->v.vec.rVec [run->data[i].outIndex];
        } else {
            IFvalue val;
            /* should pre-check instance */
            if (!getSpecial(&run->data[i], run, &val))
                continue;
            /* An integer value is kept and written as a real, as the
               writer without interpolation does (OUTpD_memory()). */
            if (run->data[i].type == IF_INTEGER)
                val.rValue = (double) val.iValue;
            if (!interpolatenow && !nodata) {
                /* store the first or last value */
                valueold[i] = val.rValue;
                InterpPlotValue(run, i, valueold[i], hold);
            }
            else if (interpolatenow) {
            /*  Interpolate time if actual time is greater than proposed next time step  */
                double newval;
                valuenew[i] = val.rValue;
                if (run->data[i].type == IF_INTEGER)
                    newval = InterpInteger(timestep - run->circuit->CKTstep, timeold, timenew, valueold[i], valuenew[i]);
                else
                    newval = (timestep -  run->circuit->CKTstep - timeold)/(timenew - timeold) * (valuenew[i] - valueold[i]) + valueold[i];
                InterpPlotValue(run, i, newval, hold);
                if (!more)
                    valueold[i] = valuenew[i];
            }
            else if (nodata)
                /* Just keep the transient output value corresponding to timeold, 
                    but do not store to file */
                valueold[i] = val.rValue;
        }

#ifdef TCL_MODULE
        /*relinks and unlocks vector*/
        blt_relink(i, (run->data[i]).vec);
#endif

    }
    /*  The computed point is the older one of the next interpolation,
        once it has no further row  */
    if (!more)
        timeold = refValue->rValue;
    /*  The times are kept in the run  */
    run->interpTimeOld = timeold;
    run->interpTimeNew = timenew;
    run->interpTimeStep = timestep;

    /*  A row that is kept back is counted, shown and asked for a stop
        when it is added to the plot  */
    if (hold) {
        if (!nodata) {
            run->interpHeldRows++;
            run->pointCount--;
        }
        return more;
    }

    gr_iplot(run->runPlot);

    /*  The stops are asked for a row, as in InterpFileAdd()  */
    if (!nodata && ft_bpcheck(run->runPlot, run->pointCount) == FALSE)
        stop_request(run);

#ifdef TCL_MODULE
    Tcl_ExecutePerLoop();
#elif defined SHARED_MODULE
    sh_ExecutePerLoop();
#endif

    return more;
}
