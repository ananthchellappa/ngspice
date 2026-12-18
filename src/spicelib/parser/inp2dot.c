/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1988 Thomas L. Quarles
Modified: 2000 AlansFixes
**********/

#include "ngspice/ngspice.h"
#include <stdio.h>
#include "ngspice/ifsim.h"
#include "ngspice/iferrmsg.h"
#include "ngspice/const.h"
#include "ngspice/inpdefs.h"
#include "ngspice/inpmacs.h"
#include "ngspice/fteext.h"
#include "inpxx.h"
#include "ngspice/cpdefs.h"
#include "ngspice/tskdefs.h"
#include "ngspice/stbdefs.h"

static int
dot_noise(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
          TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int which;			/* which analysis we are performing */
    int error;			/* error code temporary */
    char *name;			/* the resistor's name */
    char *nname1;		/* the first node's name */
    char *nname2;		/* the second node's name */
    CKTnode *node1;		/* the first node's node pointer */
    CKTnode *node2;		/* the second node's node pointer */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    char *steptype;		/* ac analysis, type of stepping function */

    int found;
    char *point;

    /* .noise V(OUTPUT,REF) SRC {DEC OCT LIN} NP FSTART FSTOP <PTSPRSUM> */
    which = ft_find_analysis("NOISE");
    if (which == -1) {
        LITERR("Noise analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Noise Analysis", &foo, task));
    INPgetTok(&line, &name, 1);

    /* Make sure the ".noise" command is followed by V(xxxx).  If it
       is, extract 'xxxx'.  If not, report an error. */

    if (name != NULL) {

        if ((*name == 'V' || *name == 'v') && !name[1]) {

            /* the output node is a name this card resolves, not one it puts
               on the netlist, so a miss here is an undefined node and not a
               definition; INPtermCaseCheck() reports it at the end of the
               parse, where a miss can still be told from a forward reference.
               doc/claude/decisions/0008-undefined-node-diagnostic.md */
            INPgetNetTok(&line, &nname1, 0);
            INPtermInsertAnalysis(ckt, &nname1, tab, &node1);
            ptemp.nValue = node1;
            GCA(INPapName, (ckt, which, foo, "output", &ptemp));

            if (*line != ')') {
                INPgetNetTok(&line, &nname2, 1);
                INPtermInsertAnalysis(ckt, &nname2, tab, &node2);
                ptemp.nValue = node2;
            } else {
                ptemp.nValue = gnode;
            }
            GCA(INPapName, (ckt, which, foo, "outputref", &ptemp));

            tfree(name);
            INPgetTok(&line, &name, 1);
            INPinsert(&name, tab);
            ptemp.uValue = name;
            GCA(INPapName, (ckt, which, foo, "input", &ptemp));

            INPgetTok(&line, &steptype, 1);
            ptemp.iValue = 1;
            error = INPapName(ckt, which, foo, steptype, &ptemp);
            tfree(steptype);
            if (error)
                current->error = INPerrCat(current->error, INPerror(error));
            parm = INPgetValue(ckt, &line, IF_INTEGER, tab);
            error = INPapName(ckt, which, foo, "numsteps", parm);
            if (error)
                current->error = INPerrCat(current->error, INPerror(error));
            parm = INPgetValue(ckt, &line, IF_REAL, tab);
            error = INPapName(ckt, which, foo, "start", parm);
            if (error)
                current->error = INPerrCat(current->error, INPerror(error));
            parm = INPgetValue(ckt, &line, IF_REAL, tab);
            error = INPapName(ckt, which, foo, "stop", parm);
            if (error)
                current->error = INPerrCat(current->error, INPerror(error));

            /* now see if "ptspersum" has been specified by the user */

            for (found = 0, point = line; (!found) && (*point != '\0'); found = ((*point != ' ') && (*(point++) != '\t')))
                ;
            if (found) {
                parm = INPgetValue(ckt, &line, IF_INTEGER, tab);
                error = INPapName(ckt, which, foo, "ptspersum", parm);
                if (error)
                    current->error = INPerrCat(current->error, INPerror(error));
            } else {
                ptemp.iValue = 0;
                error = INPapName(ckt, which, foo, "ptspersum", &ptemp);
                if (error)
                    current->error = INPerrCat(current->error, INPerror(error));
            }
        } else
            LITERR("bad syntax "
                   "[.noise v(OUT) SRC {DEC OCT LIN} "
                   "NP FSTART FSTOP <PTSPRSUM>]\n");
    } else {
        LITERR("bad syntax "
               "[.noise v(OUT) SRC {DEC OCT LIN} "
               "NP FSTART FSTOP <PTSPRSUM>]\n");
    }
    return 0;
}


static int
dot_op(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
       TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int which;			/* which analysis we are performing */
    int error;			/* error code temporary */

    NG_IGNORE(line);
    NG_IGNORE(tab);
    NG_IGNORE(gnode);

    /* .op */
    which = ft_find_analysis("OP");
    if (which == -1) {
        LITERR("DC operating point analysis unsupported\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Operating Point", &foo, task));
    return (0);
}


static int
dot_disto(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
          TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int which;			/* which analysis we are performing */
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    char *steptype;		/* ac analysis, type of stepping function */

    NG_IGNORE(gnode);

    /* .disto {DEC OCT LIN} NP FSTART FSTOP <F2OVERF1> */
    which = ft_find_analysis("DISTO");
    if (which == -1) {
        LITERR("Small signal distortion analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Distortion Analysis", &foo, task));
    INPgetTok(&line, &steptype, 1);	/* get DEC, OCT, or LIN */
    ptemp.iValue = 1;
    GCA(INPapName, (ckt, which, foo, steptype, &ptemp));
    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);	/* number of points */
    GCA(INPapName, (ckt, which, foo, "numsteps", parm));
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* fstart */
    GCA(INPapName, (ckt, which, foo, "start", parm));
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* fstop */
    GCA(INPapName, (ckt, which, foo, "stop", parm));
    if (*line) {
        parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* f1phase */
        GCA(INPapName, (ckt, which, foo, "f2overf1", parm));
    }
    return (0);
}


static int
dot_ac(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
       TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */
    char *steptype;		/* ac analysis, type of stepping function */
    bool pdef = FALSE;  /* issue a warning if default parameters are used */
    char* mline = line; /* for debug printout */
    double startval, stopval;

    NG_IGNORE(gnode);

    /* .ac {DEC OCT LIN} NP FSTART FSTOP */
    which = ft_find_analysis("AC");
    if (which == -1) {
        LITERR("AC small signal analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "AC Analysis", &foo, task));
    INPgetTok(&line, &steptype, 1);	/* get DEC, OCT, or LIN */
    if (!*steptype || (!ciprefix("dec", steptype) && !ciprefix("oct", steptype) && !ciprefix("lin", steptype))) {
        LITERR("Missing DEC, OCT, or LIN.\n");
        return (0);
    }
    ptemp.iValue = 1;
    GCA(INPapName, (ckt, which, foo, steptype, &ptemp));
    tfree(steptype);

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab); /* number of points */
    if (parm->iValue < 1) {
        pdef = TRUE;
        parm->iValue = 10;
    }
    GCA(INPapName, (ckt, which, foo, "numsteps", parm));

    if((*line != '.' && !isdigit(*line)) || (*line == '.' && !isdigit(*(line+1))))
        pdef = TRUE;
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* fstart */
    startval = parm->rValue;
    if (startval < 0) {
        pdef = TRUE;
        startval = parm->rValue = 1.;
    }
    GCA(INPapName, (ckt, which, foo, "start", parm));

    if((*line != '.' && !isdigit(*line)) || (*line == '.' && !isdigit(*(line+1))))
        pdef = TRUE;
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* fstop */
    stopval = parm->rValue;
    if (stopval < startval) {
        pdef = TRUE;
        parm->rValue = 1000. * startval;
    }
    GCA(INPapName, (ckt, which, foo, "stop", parm));

    if (pdef) {
        fprintf(stderr, "Warning, ngspice assumes default parameter(s) for ac simulation\n");
        fprintf(stderr, "    Check your input line '.ac %s'\n\n", mline);
    }
    return (0);
}

/* .stb <probe> {DEC OCT LIN} NP FSTART FSTOP [localgnd=<node>] [diag=1]
 *
 * A line that cannot be read does not stop the deck from loading: the job
 * is made, the problem is stored with it and is reported when it is run.
 * Only what cannot be read is found here; STBan() checks the values. */
static int
dot_stb(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
        TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package the values into */
    int which;			/* which analysis we are performing */
    char *probe;		/* the name of the probe */
    char *steptype;		/* type of stepping function */
    char *word;			/* what follows the sweep: name=value */
    char *val;			/* the value, as it is written */
    char *msg = NULL;		/* what is wrong with the line */
    double points = 0.0, start = 0.0, stop = 0.0;
    int bad = 0;

    NG_IGNORE(gnode);

    which = ft_find_analysis("STB");
    if (which == -1) {
        LITERR("Loop-gain (stability) analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, STB_PLOT_TITLE, &foo, task));
    if (error)
        return (0);

    INPgetNetTok(&line, &probe, 1);
    if (!*probe || cieq(probe, "dec") || cieq(probe, "oct") || cieq(probe, "lin")) {
        tfree(probe);
        msg = copy("no probe given; usage: "
                   "stb <probe> dec|oct|lin <points> <fstart> <fstop> "
                   "[localgnd=<node>] [diag=1]");
        INPinsert(&msg, tab);
        ptemp.sValue = msg;
        GCA(INPapName, (ckt, which, foo, "error", &ptemp));
        return (0);
    }
    INPinsert(&probe, tab);
    ptemp.sValue = probe;
    GCA(INPapName, (ckt, which, foo, "probe", &ptemp));

    INPgetTok(&line, &steptype, 1);	/* get DEC, OCT, or LIN */
    ptemp.iValue = 1;
    if (cieq(steptype, "dec"))
        GCA(INPapName, (ckt, which, foo, "dec", &ptemp));
    else if (cieq(steptype, "oct"))
        GCA(INPapName, (ckt, which, foo, "oct", &ptemp));
    else if (cieq(steptype, "lin"))
        GCA(INPapName, (ckt, which, foo, "lin", &ptemp));
    else if (*steptype)
        msg = tprintf("probe %s: expected dec, oct or lin, not \"%s\"",
                      probe, steptype);
    else
        msg = tprintf("probe %s: the sweep is missing "
                      "(dec|oct|lin <points> <fstart> <fstop>)", probe);
    tfree(steptype);

    if (!msg) {
        points = INPevaluate(&line, &bad, 1);	/* number of points */
        if (bad)
            msg = tprintf("probe %s: the number of points is missing "
                          "or not a number", probe);
    }
    if (!msg) {
        start = INPevaluate(&line, &bad, 1);	/* fstart */
        if (bad)
            msg = tprintf("probe %s: the start frequency is missing "
                          "or not a number", probe);
    }
    if (!msg) {
        stop = INPevaluate(&line, &bad, 1);	/* fstop */
        if (bad)
            msg = tprintf("probe %s: the stop frequency is missing "
                          "or not a number", probe);
    }
    while (!msg && *line) {			/* something follows */
        /* the word as it is written: up to a blank, or to the equals
         * sign that ends a name */
        char *end;
        int known;
        /* a comma before the word separates as a blank does: the stop
         * frequency is read without the comma that follows it */
        while (isspace_c(*line) || *line == ',')
            line++;
        if (!*line)
            break;
        end = line;
        while (*end && !isspace_c(*end) && (*end != '=' || end == line))
            end++;
        word = copy_substring(line, end);
        while (isspace_c(*end))
            end++;
        /* a word typed at the prompt has not been made lower case */
        known = cieq(word, "localgnd") ? 1 : cieq(word, "diag") ? 2 : 0;
        if (!known || *end != '=') {
            msg = tprintf("probe %s: unknown argument \"%s\" "
                          "(known: localgnd=<node>, diag=1)", probe, word);
            tfree(word);
            break;
        }
        tfree(word);

        /* the value: up to a blank, or to a comma, which separates on a
         * card as a blank does, also between the equals sign and the
         * value; if a name is given twice, the last one counts */
        for (end++; isspace_c(*end) || *end == ','; end++)
            ;
        line = end;
        while (*end && !isspace_c(*end) && *end != ',')
            end++;
        val = copy_substring(line, end);
        while (isspace_c(*end) || *end == ',')
            end++;
        line = end;

        if (known == 1) {
            if (!*val) {
                msg = tprintf("probe %s: localgnd needs a node name", probe);
                tfree(val);
            } else {
                INPinsert(&val, tab);
                ptemp.sValue = val;
                GCA(INPapName, (ckt, which, foo, "localgnd", &ptemp));
            }
        } else {
            char *rest;
            double d = strtod(val, &rest);
            if (!*val || *rest || (d != 0 && d != 1)) {
                msg = tprintf("probe %s: diag must be 0 or 1, not \"%s\"",
                              probe, val);
            } else {
                ptemp.iValue = (d != 0);
                GCA(INPapName, (ckt, which, foo, "diag", &ptemp));
            }
            tfree(val);
        }
    }
    if (!msg && !(fabs(points) < INT_MAX))	/* not a number of points */
        msg = tprintf("probe %s: the number of points is out of range "
                      "(it is %g)", probe, points);

    if (msg) {
        INPinsert(&msg, tab);
        ptemp.sValue = msg;
        GCA(INPapName, (ckt, which, foo, "error", &ptemp));
        return (0);
    }

    ptemp.iValue = (int) floor(0.5 + points);
    GCA(INPapName, (ckt, which, foo, "numsteps", &ptemp));
    ptemp.rValue = start;
    GCA(INPapName, (ckt, which, foo, "start", &ptemp));
    ptemp.rValue = stop;
    GCA(INPapName, (ckt, which, foo, "stop", &ptemp));

    return (0);
}

static int
dot_pz(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
       TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */
    char *steptype;		/* ac analysis, type of stepping function */

    NG_IGNORE(gnode);

    /* .pz nodeI nodeG nodeJ nodeK {V I} {POL ZER PZ} */
    which = ft_find_analysis("PZ");
    if (which == -1) {
        LITERR("Pole-zero analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Pole-Zero Analysis", &foo, task));
    parm = INPgetValue(ckt, &line, IF_NODE, tab);
    GCA(INPapName, (ckt, which, foo, "nodei", parm));
    parm = INPgetValue(ckt, &line, IF_NODE, tab);
    GCA(INPapName, (ckt, which, foo, "nodeg", parm));
    parm = INPgetValue(ckt, &line, IF_NODE, tab);
    GCA(INPapName, (ckt, which, foo, "nodej", parm));
    parm = INPgetValue(ckt, &line, IF_NODE, tab);
    GCA(INPapName, (ckt, which, foo, "nodek", parm));
    INPgetTok(&line, &steptype, 1);	/* get V or I */
    ptemp.iValue = 1;
    GCA(INPapName, (ckt, which, foo, steptype, &ptemp));
    INPgetTok(&line, &steptype, 1);	/* get POL, ZER, or PZ */
    ptemp.iValue = 1;
    GCA(INPapName, (ckt, which, foo, steptype, &ptemp));
    return (0);
}


static int
dot_dc(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
       TSKtask *task, CKTnode *gnode, JOB *foo)
{
    char *name;			/* the resistor's name */
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */

    NG_IGNORE(gnode);

    /* .dc SRC1NAME Vstart1 Vstop1 Vinc1 [SRC2NAME Vstart2 Vstop2 Vinc2]
       Return 1 upon error because of bad syntax (missing tokens).*/
    which = ft_find_analysis("DC");
    if (which == -1) {
        LITERR("DC transfer curve analysis unsupported\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "DC transfer characteristic", &foo, task));
    INPgetTok(&line, &name, 1);
    if (*name == '\0')
        return 1;
    INPinsert(&name, tab);
    ptemp.uValue = name;
    GCA(INPapName, (ckt, which, foo, "name1", &ptemp));
    if (*line == '\0')
        return 1;
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* vstart1 */
    GCA(INPapName, (ckt, which, foo, "start1", parm));
    if (*line == '\0')
        return 1;
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* vstop1 */
    GCA(INPapName, (ckt, which, foo, "stop1", parm));
    if (*line == '\0')
        return 1;
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* vinc1 */
        if (parm->rValue == 0)
            return 1;
    GCA(INPapName, (ckt, which, foo, "step1", parm));
    if (*line) {
        INPgetTok(&line, &name, 1);
        if (*line == '\0')
            return 1;
        INPinsert(&name, tab);
        ptemp.uValue = name;
        GCA(INPapName, (ckt, which, foo, "name2", &ptemp));
        parm = INPgetValue(ckt, &line, IF_REAL, tab); /* vstart2 */
        if (*line == '\0')
            return 1;
        GCA(INPapName, (ckt, which, foo, "start2", parm));
        parm = INPgetValue(ckt, &line, IF_REAL, tab); /* vstop2 */
        if (*line == '\0')
            return 1;
        GCA(INPapName, (ckt, which, foo, "stop2", parm));
        parm = INPgetValue(ckt, &line, IF_REAL, tab); /* vinc2 */
        if (parm->rValue == 0)
            return 1;
        GCA(INPapName, (ckt, which, foo, "step2", parm));
    }
    return 0;
}


static int
dot_tf(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
       TSKtask *task, CKTnode *gnode, JOB *foo)
{
    char *name;			/* the resistor's name */
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    int which;			/* which analysis we are performing */
    char *nname1;		/* the first node's name */
    char *nname2;		/* the second node's name */
    CKTnode *node1;		/* the first node's node pointer */
    CKTnode *node2;		/* the second node's node pointer */

    /* .tf v( node1, node2 ) src */
    /* .tf vsrc2             src */
    which = ft_find_analysis("TF");
    if (which == -1) {
        LITERR("Transfer Function analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Transfer Function", &foo, task));
    INPgetTok(&line, &name, 0);
    /* name is now either V or I or a serious error */
    if (cieq(name, "v")) {
        if (*line != '(' ) {
            /* error, bad input format */
        }
        /* a resolved name, not a definition; see dot_noise() above */
        INPgetNetTok(&line, &nname1, 0);
        INPtermInsertAnalysis(ckt, &nname1, tab, &node1);
        ptemp.nValue = node1;
        GCA(INPapName, (ckt, which, foo, "outpos", &ptemp));
        if (*line != ')') {
            INPgetNetTok(&line, &nname2, 1);
            INPtermInsertAnalysis(ckt, &nname2, tab, &node2);
            ptemp.nValue = node2;
            GCA(INPapName, (ckt, which, foo, "outneg", &ptemp));
            ptemp.sValue = tprintf("V(%s,%s)", nname1, nname2);
            GCA(INPapName, (ckt, which, foo, "outname", &ptemp));
        } else {
            ptemp.nValue = gnode;
            GCA(INPapName, (ckt, which, foo, "outneg", &ptemp));
            ptemp.sValue = tprintf("V(%s)", nname1);
            GCA(INPapName, (ckt, which, foo, "outname", &ptemp));
        }
    } else if (cieq(name, "i")) {
        INPgetTok(&line, &name, 1);
        INPinsert(&name, tab);
        ptemp.uValue = name;
        GCA(INPapName, (ckt, which, foo, "outsrc", &ptemp));
    } else {
        LITERR("Syntax error: voltage or current expected.\n");
        return 0;
    }
    INPgetTok(&line, &name, 1);
    INPinsert(&name, tab);
    ptemp.uValue = name;
    GCA(INPapName, (ckt, which, foo, "insrc", &ptemp));
    return (0);
}


/* The n characters at s are a word of the card that stands behind its
 * positional values. A list ends at such a word. */
static bool
tran_word(const char *s, size_t n)
{
    static const char *const words[] = {
        "uic", "param", "param_vec", "param_step", "infotimes", "infodevices"
    };
    size_t i;

    for (i = 0; i < NUMELEMS(words); i++)
        if (strlen(words[i]) == n && ciprefix(words[i], s))
            return TRUE;
    return FALSE;
}


/* The next value of a list of the card, of a schedule of the temperature
 * or of infotimes, as it is written: the
 * word behind the blanks at *line, in a copy, and *line behind it. The
 * words are taken apart as the values of every card are (INPgetUTok()):
 * at a blank, a comma, '=' and a parenthesis, and a sign behind a number
 * begins the next one, but for the sign of an exponent, which that
 * function knows behind the letter e alone: 5u-40 is 5u and -40, 1e-3 is
 * one word, and 1d-3 is 1d and -3. NULL where no value stands, and *line
 * there: at a comma, at the end of the card, and at the next word of the
 * card, which ends a list.
 *
 * A name of the list of infodevices (name) is taken apart at a blank, a
 * comma, '=' and a parenthesis only: it is a name of a device or a
 * pattern for one, in which a sign begins nothing and * is no operator.
 * A square bracket that is still in the line there is part of the name
 * (tran_words()). */
static char *
sched_value(char **line, bool name)
{
    char *s = *line, *value;

    while (*s && strchr(" \t\r=()", *s))
        s++;
    *line = s;
    if (!*s || *s == ',')
        return NULL;
    if (name) {
        char *end = s;

        while (*end && !strchr(" \t\r=(),", *end))
            end++;
        value = copy_substring(s, end);
        s = end;
    } else if (INPgetUTok(&s, &value, 0) != OK) {
        return NULL;
    }
    if (!*value || tran_word(value, strlen(value))) {
        tfree(value);
        return NULL;
    }
    *line = s;
    return value;
}


/* A number of a schedule of the temperature, and of the list of
 * infotimes, is what a card of the deck
 * has for one: an optional sign; digits, with at most one point among
 * them; an optional exponent, the letter e or d and digits, with an
 * optional sign between them; and then letters or other characters, of
 * which INPevaluate() reads the scale factor (1m, 2.5k, 1meg) and passes
 * over the rest as a unit (1ms, 27degC). Of the exponents with a sign
 * only the one with e comes here in one word: behind d the sign has begun
 * the next word (sched_value()), so 1d-3 comes as 1d, which is none, as
 * 1e is. INPevaluate() takes the number at the front of any word that
 * begins with a digit and passes over whatever follows, so 0x55 was 0 and
 * 1e+ and 1..2 were 1, without a message. Here the word has to be a
 * number as a whole: behind the number no digit, no point and no sign,
 * which a unit does not have, and the letter of an exponent has something
 * behind it, digits or the letters of a unit. TRUE and the value, or
 * FALSE. doc/claude/specs/tran-temperature.md, section 4.1 */
static bool
sched_number(char *word, double *value)
{
    char *s = word;
    int digits = 0;
    int error;

    if (*s == '+' || *s == '-')
        s++;
    for (; isdigit_c(*s); s++)
        digits++;
    if (*s == '.')
        for (s++; isdigit_c(*s); s++)
            digits++;
    if (!digits)
        return FALSE;

    if (*s == 'e' || *s == 'E' || *s == 'd' || *s == 'D') {
        char *x = s + 1;

        if (*x == '+' || *x == '-')
            x++;
        if (isdigit_c(*x)) {
            while (isdigit_c(*x))
                x++;
            s = x;
        } else if (x != s + 1 || !*x) {
            return FALSE;       /* a sign and no digit, or nothing at all */
        }
    }

    for (; *s; s++)
        if (isdigit_c(*s) || *s == '.' || *s == '+' || *s == '-')
            return FALSE;

    *value = INPevaluate(&word, &error, 0);
    return !error;
}


/* The names of a list of infodevices, and their vector. */
static void
sched_names_free(char **names, int n)
{
    int i;

    for (i = 0; names && i < n; i++)
        tfree(names[i]);
    tfree(names);
}


/* The values of a list of the card, behind param_vec= or infotimes=, at
 * *line, which is left behind them. Each has to be a number
 * (sched_number()). A comma separates two values as a blank does, and two
 * commas with no value between them are a value that is missing. The
 * values are put into *vec, which grows, and *n is their number. Returns
 * NULL, or what is wrong, with the place of the value in the list; of a
 * list of pairs, a time and a temperature, the pair of the value is
 * named too.
 *
 * With names, the list is that of infodevices=: its values are names of
 * devices and patterns for them, and are put into *names as they are
 * written. A name is held against the names of the circuit, so it is
 * kept in the spelling that the deck has those in: under fold the reader
 * of the deck has made a card lower case, and a word typed at the prompt
 * has not been. */
static char *
sched_list(char **line, const char *name, bool pairs, double **vec,
           char ***names, int *n)
{
    char *t = *line, *val, *msg = NULL;
    int comma = 0;      /* a comma, and no value behind it yet */

    *n = 0;
    for (;;) {
        double value;
        val = sched_value(&t, names != NULL);
        if (!val) {
            if (*t != ',' || comma)
                break;
            comma = 1;
            t++;
            continue;
        }
        if (names) {
            if (inp_case_folding())
                strtolower(val);
            comma = 0;
            *names = TREALLOC(char *, *names, *n + 1);
            (*names)[(*n)++] = val;
            continue;
        }
        if (!sched_number(val, &value)) {
            msg = tprintf("%s has a value that is no number: %s, value %d",
                          name, val, *n + 1);
            tfree(val);
            break;
        }
        tfree(val);
        comma = 0;
        *vec = TREALLOC(double, *vec, *n + 1);
        (*vec)[(*n)++] = value;
    }
    if (!msg && *t == ',')
        msg = tprintf("%s has an empty value between two commas: value %d",
                      name, *n + 1);
    if (msg) {
        char *whole = pairs ?
            tprintf("%s, the %s of pair %d\n", msg,
                    *n % 2 ? "temperature" : "time", *n / 2 + 1) :
            tprintf("%s\n", msg);
        tfree(msg);
        msg = whole;
    }
    *line = t;
    return msg;
}


/* What stands behind the positional values of .tran: uic, and a schedule
 * of the temperature,
 *     param=temp param_vec=[t1 v1 t2 v2 ...] param_step=h
 * pairs of a time in seconds and a temperature in degrees C, the words in
 * any order (doc/claude/specs/tran-temperature.md). The square brackets
 * are accepted and not required, so they are read as blanks, and the list
 * ends at the next word of the card or at its end: whatever else stands
 * in it has to be a number (sched_number()). A comma separates two values
 * as a blank does, and two commas with no value between them are a value
 * that is missing. If a word is given twice, the last one counts. A
 * schedule that cannot be read is an error of the card that names what is
 * wrong: the analysis is not run without it.
 *
 * And a list of times, in seconds and in any order,
 *     infotimes=[t1 t2 ...]
 * which is read as the list of param_vec is, and is an error of the card
 * if it cannot be read (doc/claude/specs/tran-infotimes.md). A time that
 * the run does not reach, one below 0, one behind tstop, or 0 on a card
 * with uic, which does not solve that instant, is no error: a program
 * that writes the card for its user may write one. Such times are
 * dropped with one warning for the card, and the job gets the others.
 * tstop in another spelling than that of the card is tstop.
 *
 * Beside such a list, the names of the devices whose values are kept at
 * those times,
 *     infodevices=[name name ...]
 * read as the list of infotimes is, each a name of an instance or a
 * pattern with * and ?. The job gets them as they are written; they are
 * held against the circuit when the run makes its second plot
 * (info_begin() in frontend/outitf.c). An instance can have square
 * brackets in its name, r1[0]: a schematic editor names the instances of
 * an array so. Such a name is written as it is, so a bracket inside a
 * name of this list is not read as a blank. */
static void
tran_words(char *line, CKTcircuit *ckt, int which, JOB *foo,
           struct card *current, double tstop)
{
    char *tail = copy(line);    /* the brackets are taken out of a copy */
    char *t, *word, *val;
    char *behind = NULL;        /* directly behind a word of the card */
    bool names = FALSE;         /* in the list of infodevices */
    int open = 0;               /* brackets of a name that are not closed */
    char *param = NULL;         /* the word behind param= */
    double *vec = NULL;         /* the values behind param_vec= */
    int nvec = -1;              /* how many; -1: no param_vec */
    double step = 0.0;          /* the value behind param_step= */
    int step_given = 0;
    double *info = NULL;        /* the values behind infotimes= */
    int ninfo = -1;             /* how many; -1: no infotimes */
    char **devs = NULL;         /* the names behind infodevices= */
    int ndevs = -1;             /* how many; -1: no infodevices */
    int uic = 0;                /* the card has uic */
    char *msg = NULL;           /* what is wrong */
    IFvalue ptemp;
    int error, i;

    /* The brackets around a list are read as blanks. In the list of
       infodevices, from that word to the next word of the card, a '['
       that stands directly behind a character of a name belongs to the
       name, and so does the ']' that closes it. */
    for (t = tail; *t; t++) {
        /* a character of a word stands in front of this one */
        bool inside = t > tail && t != behind &&
                      !strchr(" \t\r,=()", t[-1]);

        if (!inside) {
            size_t n = strcspn(t, " \t\r,=()[]");

            if (tran_word(t, n)) {
                names = n == 11 && ciprefix("infodevices", t);
                open = 0;
                behind = t + n;
                t = behind - 1;
                continue;
            }
        }
        if (*t == '[' && names && inside)
            open++;
        else if (*t == ']' && names && open > 0)
            open--;
        else if (*t == '[' || *t == ']')
            *t = ' ';
    }

    t = tail;
    while (!msg && *t) {
        INPgetTok(&t, &word, 1);
        /* a word typed at the prompt has not been made lower case */
        if (cieq(word, "uic")) {
            uic = 1;
            ptemp.iValue = 1;
            GCA(INPapName, (ckt, which, foo, "uic", &ptemp));
        } else if (cieq(word, "param")) {
            tfree(param);
            INPgetTok(&t, &param, 1);
        } else if (cieq(word, "param_vec")) {
            msg = sched_list(&t, "param_vec", TRUE, &vec, NULL, &nvec);
        } else if (cieq(word, "infotimes")) {
            msg = sched_list(&t, "infotimes", FALSE, &info, NULL, &ninfo);
        } else if (cieq(word, "infodevices")) {
            /* given twice, the last one counts, as for the other lists */
            sched_names_free(devs, ndevs);
            devs = NULL;
            msg = sched_list(&t, "infodevices", FALSE, NULL, &devs, &ndevs);
        } else if (cieq(word, "param_step")) {
            step_given = 1;
            val = sched_value(&t, FALSE);
            if (!val)
                msg = copy("param_step has no value\n");
            else if (!sched_number(val, &step))
                msg = tprintf("param_step has a value that is no number: "
                              "%s\n", val);
            tfree(val);
        } else if (*word) {
            msg = copy(" Error: unknown parameter on .tran - ignored\n");
        }
        tfree(word);
    }

    if (!msg && param && !cieq(param, "temp"))
        msg = tprintf("param=%s: a schedule of a parameter other than temp "
                      "is not supported\n", param);
    if (!msg && nvec >= 0 && !param)
        msg = copy("param_vec without param: param=temp names what the "
                   "values are for\n");
    if (!msg && nvec < 0 && (param || step_given))
        msg = tprintf("%s needs param_vec, the pairs of a time and a "
                      "temperature\n", param ? "param=temp" : "param_step");
    if (!msg && nvec == 0)
        msg = copy("param_vec has no values: it takes pairs of a time and "
                   "a temperature\n");
    if (!msg && nvec > 0 && nvec % 2 != 0)
        msg = tprintf("param_vec has an odd number of values, %d: it takes "
                      "pairs of a time and a temperature\n", nvec);
    for (i = 0; !msg && i < nvec; i += 2) {
        if (!isfinite(vec[i]) || !isfinite(vec[i + 1]))
            msg = tprintf("param_vec has a value that is not finite: %g s, "
                          "%g degrees C\n", vec[i], vec[i + 1]);
        else if (i == 0 && !(vec[0] >= 0))
            msg = tprintf("param_vec has a time below 0, %g s\n", vec[0]);
        else if (i > 0 && !(vec[i] > vec[i - 2]))
            msg = tprintf("param_vec has times that are not rising: %g s "
                          "stands behind %g s\n", vec[i], vec[i - 2]);
        else if (!(vec[i + 1] > -CONSTCtoK))
            msg = tprintf("param_vec has a temperature of %g degrees C, "
                          "which is not above -273.15\n", vec[i + 1]);
    }
    if (!msg && step_given && !isfinite(step))
        msg = tprintf("param_step is not finite, %g s\n", step);
    if (!msg && !(step >= 0))
        msg = tprintf("param_step is a negative step, %g s\n", step);
    if (!msg && ninfo == 0)
        msg = copy("infotimes has no values: it takes the times at which "
                   "the values of the devices are kept\n");
    for (i = 0; !msg && i < ninfo; i++)
        if (!isfinite(info[i]))
            msg = tprintf("infotimes has a time that is not finite: %g s\n",
                          info[i]);
    if (!msg && ndevs == 0)
        msg = copy("infodevices has no names: it takes the names of the "
                   "devices whose values are kept\n");
    if (!msg && ndevs > 0 && ninfo < 0)
        msg = copy("infodevices without infotimes: infotimes=[t1 t2 ...] "
                   "has the times at which the values of the devices are "
                   "kept\n");

    /* The times that the run reaches stay, in the order written. The
       warning stands where an error of the card would: a card that has
       one is not run, and gets no warning beside it. */
    if (!msg && ninfo > 0) {
        int left = 0;           /* how many times stay */
        double first = 0.0;     /* the first one that does not */

        for (i = 0; i < ninfo; i++) {
            /* tstop is reached, however it is written: 100n and 1e-7 are
               one time, but the number read from the one differs from
               that of the other in its last digit, and may be the larger
               one; a program that has computed the time may have it less
               exactly than that. A time that is tstop to twelve digits
               is tstop, and is kept as that. Not where tstop is infinite:
               there every time would be it. */
            if (isfinite(tstop) && fabs(info[i] - tstop) <= 1e-12 * tstop)
                info[i] = tstop;
            if (info[i] < 0 || info[i] > tstop || (uic && info[i] == 0)) {
                if (left == i)
                    first = info[i];
            } else {
                info[left++] = info[i];
            }
        }
        if (left < ninfo && !current->error)
            fprintf(cp_err, "Warning: infotimes: %d of %d times are outside "
                    "the run and are dropped, the first of them %g s\n",
                    ninfo - left, ninfo, first);
        if (left > 0) {
            ptemp.v.numValue = left;
            ptemp.v.vec.rVec = info;        /* the job keeps it */
            info = NULL;
            GCA(INPapName, (ckt, which, foo, "infotimes", &ptemp));
            /* and the names for them. A job without times has no second
               plot, and no use for names */
            if (ndevs > 0) {
                ptemp.v.numValue = ndevs;
                ptemp.v.vec.sVec = devs;    /* the job keeps them */
                devs = NULL;
                GCA(INPapName, (ckt, which, foo, "infodevices", &ptemp));
            }
        }
    }

    if (msg) {
        current->error = INPerrCat(current->error, msg);
    } else if (nvec > 0) {
        ptemp.v.numValue = nvec;
        ptemp.v.vec.rVec = vec;         /* the job keeps it */
        vec = NULL;
        GCA(INPapName, (ckt, which, foo, "param_vec", &ptemp));
        ptemp.rValue = step;
        GCA(INPapName, (ckt, which, foo, "param_step", &ptemp));
    }

    tfree(vec);
    tfree(info);
    sched_names_free(devs, ndevs);
    tfree(param);
    tfree(tail);
}


static int
dot_tran(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
         TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */
    double dtemp;		/* random double precision temporary */
    double tstop;		/* Tstop, which a time of infotimes is held against */

    NG_IGNORE(gnode);

    /* .tran Tstep Tstop <Tstart <Tmax> > <UIC>
     *       <param=temp param_vec=[t1 v1 t2 v2 ...] <param_step=h> >
     *       <infotimes=[t1 t2 ...] <infodevices=[name name ...]> > */
    which = ft_find_analysis("TRAN");
    if (which == -1) {
        LITERR("Transient analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Transient Analysis", &foo, task));
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* Tstep */
    GCA(INPapName, (ckt, which, foo, "tstep", parm));
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* Tstop */
    tstop = parm->rValue;
    GCA(INPapName, (ckt, which, foo, "tstop", parm));
    if (*line) {
        dtemp = INPevaluate(&line, &error, 1);	/* tstart? */
        if (error == 0) {
            ptemp.rValue = dtemp;
            GCA(INPapName, (ckt, which, foo, "tstart", &ptemp));
            dtemp = INPevaluate(&line, &error, 1);	/* tmax? */
            if (error == 0) {
                ptemp.rValue = dtemp;
                GCA(INPapName, (ckt, which, foo, "tmax", &ptemp));
            }
        }
    }
    if (*line)
        tran_words(line, ckt, which, foo, current, tstop);	/* uic, a schedule, infotimes, infodevices */
    return (0);
}


static int
dot_sens(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
         TSKtask *task, CKTnode *gnode, JOB *foo)
{
    char *name;			/* the resistor's name */
    int error;			/* error code temporary */
    int filters, fidx;          /* Filter allocation and index. */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */
    char *nname1;		/* the first node's name */
    char *nname2;		/* the second node's name */
    CKTnode *node1;		/* the first node's node pointer */
    CKTnode *node2;		/* the second node's node pointer */
    char *steptype;		/* ac analysis, type of stepping function */
    char *cp;                   /* Scan for filters. */

    extern char **Sens_filter;  /* cktsens.c */

    which = ft_find_analysis("SENS");
    if (which == -1) {
        LITERR("Sensitivity unsupported.\n");
        return (0);
    }

    IFC(newAnalysis, (ckt, which, "Sensitivity Analysis", &foo, task));

    /* Format is:
     *      .sens <output> [<filter strings>]
     *      + [ac [dec|lin|oct] <pts> <low freq> <high freq> | dc ]
     */

    /* Get the output voltage or current */
    INPgetTok(&line, &name, 0);
    /* name is now either V or I or a serious error */
    if (cieq(name, "v")) {
        if (*line != '(') {
            LITERR("Syntax error: '(' expected after 'v'\n");
            return 0;
        }
        /* a resolved name, not a definition; see dot_noise() above */
        INPgetNetTok(&line, &nname1, 0);
        INPtermInsertAnalysis(ckt, &nname1, tab, &node1);
        ptemp.nValue = node1;
        GCA(INPapName, (ckt, which, foo, "outpos", &ptemp));

        if (*line != ')') {
            INPgetNetTok(&line, &nname2, 1);
            INPtermInsertAnalysis(ckt, &nname2, tab, &node2);
            ptemp.nValue = node2;
            GCA(INPapName, (ckt, which, foo, "outneg", &ptemp));
            ptemp.sValue = tprintf("V(%s,%s)", nname1, nname2);
            GCA(INPapName, (ckt, which, foo, "outname", &ptemp));
        } else {
            ptemp.nValue = gnode;
            GCA(INPapName, (ckt, which, foo, "outneg", &ptemp));
            ptemp.sValue = tprintf("V(%s)", nname1);
            GCA(INPapName, (ckt, which, foo, "outname", &ptemp));
        }
    } else if (cieq(name, "i")) {
        INPgetTok(&line, &name, 1);
        INPinsert(&name, tab);
        ptemp.uValue = name;
        GCA(INPapName, (ckt, which, foo, "outsrc", &ptemp));
    } else {
        LITERR("Syntax error: voltage or current expected.\n");
        return 0;
    }

    /* Scan for filters for the parameter names to be varied.
     * INPgetTok() breaks on '*' so scan by hand.
     */

    if (Sens_filter)
        FREE(Sens_filter);
    fidx = 0;
    filters = -1; // Ensure room for NULL.
    name = NULL;
    while (*line && *line > ' ')
            ++line;
    for (;;) {
        int l;

        while (*line && *line <= ' ')
            ++line;
        if (!*line)
            break;
        cp = line;
        while (*cp && *cp > ' ')
            ++cp;
        l = (int)(cp - line);
        name = TMALLOC(char, l + 1);
        strncpy(name, line, l);
        name[l] = 0;
        line = cp;
        if (cieq(name, "ac") || cieq(name, "dc"))
            break;
        if (fidx >= filters) {
            filters += 8;
            Sens_filter = TREALLOC(char *, Sens_filter, filters + 1);
        }
        Sens_filter[fidx++] = name;
        name = NULL;
    }
    if (Sens_filter) {
        Sens_filter[fidx] = NULL;
    }

    if (name && cieq(name, "ac")) {
        INPgetTok(&line, &steptype, 1);	/* get DEC, OCT, or LIN */
        ptemp.iValue = 1;
        GCA(INPapName, (ckt, which, foo, steptype, &ptemp));
        parm = INPgetValue(ckt, &line, IF_INTEGER, tab); /* number of points */
        GCA(INPapName, (ckt, which, foo, "numsteps", parm));
        parm = INPgetValue(ckt, &line, IF_REAL, tab); /* fstart */
        GCA(INPapName, (ckt, which, foo, "start", parm));
        parm = INPgetValue(ckt, &line, IF_REAL, tab); /* fstop */
        GCA(INPapName, (ckt, which, foo, "stop", parm));
        return (0);
    } else if (name && *name && !cieq(name, "dc")) {
        /* Bad flag */
        LITERR("Syntax error: 'ac' or 'dc' expected.\n");
    }
    if (name)
        FREE(name);
    return 0;
}


#ifdef WANT_SENSE2
static int
dot_sens2(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
          TSKtask *task, CKTnode *gnode, JOB *foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */
    char *token;		/* a token from the line */

    NG_IGNORE(gnode);

    /* .sens {AC} {DC} {TRAN} [dev=nnn parm=nnn]* */
    which = ft_find_analysis("SENS2");
    if (which == -1) {
        LITERR("Sensitivity-2 analysis unsupported\n");
        return (0);
    }

    IFC(newAnalysis, (ckt, which, "Sensitivity-2 Analysis", &foo, task));

    while (*line) {

        IFparm *if_parm;

        /* read the entire line */
        INPgetTok(&line, &token, 1);

        if_parm = ft_find_analysis_parm(which, token);

        if (!if_parm) {
            /* didn't find it! */
            LITERR(" Error: unknown parameter on .sens-ignored \n");
            continue;
        }

        /* found it, analysis which, parameter i */
        if (if_parm->dataType & IF_FLAG) {

            /* one of the keywords! */
            ptemp.iValue = 1;
            error = ft_sim->setAnalysisParm (ckt, foo,
                                             if_parm->id,
                                             &ptemp,
                                             NULL);
            if (error)
                current->error = INPerrCat(current->error, INPerror(error));

        } else {

            parm = INPgetValue(ckt, &line, if_parm->dataType, tab);
            error = ft_sim->setAnalysisParm (ckt, foo,
                                             if_parm->id,
                                             parm,
                                             NULL);
            if (error)
                current->error = INPerrCat(current->error, INPerror(error));
        }
    }

    return (0);
}
#endif

#ifdef WITH_PSS
/*SP: Steady State Analyis */
static int
dot_pss(char *line, void *ckt, INPtables *tab, struct card *current,
        void *task, void *gnode, JOB *foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue *parm;		/* a pointer to a value struct for function returns */
    char *nname;		/* the oscNode name */
    CKTnode *nnode;		/* the oscNode node */
    int which;			/* which analysis we are performing */
    char *word;			/* something to stick a word of input into */

    NG_IGNORE(gnode);

    /* .pss Fguess StabTime OscNode <UIC>*/
    which = ft_find_analysis("PSS");
    if (which == -1) {
        LITERR("Periodic steady state analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Periodic Steady State Analysis", &foo, task));

    parm = INPgetValue(ckt, &line, IF_REAL, tab);		/* Fguess */
    GCA(INPapName, (ckt, which, foo, "fguess", parm));

    parm = INPgetValue(ckt, &line, IF_REAL, tab);		/* StabTime */
    GCA(INPapName, (ckt, which, foo, "stabtime", parm));

    /* a resolved name, not a definition; see dot_noise() above */
    INPgetNetTok(&line, &nname, 0);
    INPtermInsertAnalysis(ckt, &nname, tab, &nnode);
    ptemp.nValue = nnode;
    GCA(INPapName, (ckt, which, foo, "oscnode", &ptemp));	/* OscNode given as string */

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);		/* PSS points */
    GCA(INPapName, (ckt, which, foo, "points", parm));

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);		/* PSS harmonics */
    GCA(INPapName, (ckt, which, foo, "harmonics", parm));

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);		/* SC iterations */
    GCA(INPapName, (ckt, which, foo, "sc_iter", parm));

    parm = INPgetValue(ckt, &line, IF_REAL, tab);		/* Steady coefficient */
    GCA(INPapName, (ckt, which, foo, "steady_coeff", parm));

    if (*line) {
        INPgetTok(&line, &word, 1);	/* uic? */
        if (cieq(word, "uic")) {
            ptemp.iValue = 1;
            GCA(INPapName, (ckt, which, foo, "uic", &ptemp));
        } else {
            fprintf(stderr,"Error: unknown parameter %s on .pss - ignored\n", word);
        }
    }
    return (0);
}
/* SP */
#endif


#ifdef RFSPICE
/* S-Parameter Analyis */
static int
dot_sp(char* line, void* ckt, INPtables* tab, struct card* current,
    void* task, void* gnode, JOB* foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue* parm;		/* a pointer to a value struct for function returns */
    int which;			/* which analysis we are performing */
    char* steptype;		/* ac analysis, type of stepping function */

    NG_IGNORE(gnode);

    /* .ac {DEC OCT LIN} NP FSTART FSTOP */
    which = ft_find_analysis("SP");
    if (which == -1) {
        LITERR("S-Params analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "SP Analysis", &foo, task));
    INPgetTok(&line, &steptype, 1);	/* get DEC, OCT, or LIN */
    ptemp.iValue = 1;
    GCA(INPapName, (ckt, which, foo, steptype, &ptemp));
    tfree(steptype);
    parm = INPgetValue(ckt, &line, IF_INTEGER, tab); /* number of points */
    GCA(INPapName, (ckt, which, foo, "numsteps", parm));
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* fstart */
    GCA(INPapName, (ckt, which, foo, "start", parm));
    parm = INPgetValue(ckt, &line, IF_REAL, tab);	/* fstop */
    GCA(INPapName, (ckt, which, foo, "stop", parm));
    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);	/* fstop */
    GCA(INPapName, (ckt, which, foo, "donoise", parm));
    return (0);
}

#ifdef WITH_HB
/*SP: Steady State Analyis */
static int
dot_hb(char* line, void* ckt, INPtables* tab, struct card* current,
    void* task, void* gnode, JOB* foo)
{
    int error;			/* error code temporary */
    IFvalue ptemp;		/* a value structure to package resistance into */
    IFvalue* parm;		/* a pointer to a value struct for function returns */
    char* nname;		/* the oscNode name */
    CKTnode* nnode;		/* the oscNode node */
    int which;			/* which analysis we are performing */
    char* word;			/* something to stick a word of input into */

    NG_IGNORE(gnode);

    /* .pss Fguess StabTime OscNode <UIC>*/
    which = ft_find_analysis("PSS");
    if (which == -1) {
        LITERR("Periodic steady state analysis unsupported.\n");
        return (0);
    }
    IFC(newAnalysis, (ckt, which, "Harmonic Balance State Analysis", &foo, task));

    parm = INPgetValue(ckt, &line, IF_REALVEC, tab);		/* Fguess */
    GCA(INPapName, (ckt, which, foo, "freq", parm));

    parm = INPgetValue(ckt, &line, IF_INTVEC, tab);		/* StabTime */
    GCA(INPapName, (ckt, which, foo, "harmonics", parm));

    /* a resolved name, not a definition; see dot_noise() above */
    INPgetNetTok(&line, &nname, 0);
    INPtermInsertRef(ckt, &nname, tab, &nnode);
    ptemp.nValue = nnode;
    GCA(INPapName, (ckt, which, foo, "oscnode", &ptemp));	/* OscNode given as string */

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);		/* PSS points */
    GCA(INPapName, (ckt, which, foo, "points", parm));

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);		/* PSS harmonics */
    GCA(INPapName, (ckt, which, foo, "harmonics", parm));

    parm = INPgetValue(ckt, &line, IF_INTEGER, tab);		/* SC iterations */
    GCA(INPapName, (ckt, which, foo, "sc_iter", parm));

    parm = INPgetValue(ckt, &line, IF_REAL, tab);		/* Steady coefficient */
    GCA(INPapName, (ckt, which, foo, "steady_coeff", parm));

    if (*line) {
        INPgetTok(&line, &word, 1);	/* uic? */
        if (cieq(word, "uic")) {
            ptemp.iValue = 1;
            GCA(INPapName, (ckt, which, foo, "uic", &ptemp));
        }
        else {
            fprintf(stderr, "Error: unknown parameter %s on .pss - ignored\n", word);
        }
    }
    return (0);
}
#endif

#endif


static int
dot_options(char *line, CKTcircuit *ckt, INPtables *tab, struct card *current,
            TSKtask *task, CKTnode *gnode, JOB *foo)
{
    NG_IGNORE(line);
    NG_IGNORE(gnode);
    NG_IGNORE(foo);

    /* .option - specify program options - rather complicated */
    /* use a subroutine to handle all of them to keep this    */
    /* subroutine managable.                                  */

    INPdoOpts(ckt, &(task->taskOptions), current, tab);
    return (0);
}


int
INP2dot(CKTcircuit *ckt, INPtables *tab, struct card *current, TSKtask *task, CKTnode *gnode)
{

    /* .<something> Many possibilities */
    char *token;		/* a token from the line, tmalloc'ed */
    JOB *foo = NULL;		/* pointer to analysis */
    /* the part of the current line left to parse */
    char *line = current->line;
    int rtn = 0;

    INPgetTok(&line, &token, 1);
    if (cieq(token, ".model")) {
        /* don't have to do anything, since models were all done in
         * pass 1 */
        goto quit;
    } else if (cieq(token, ".param")) {
        /* don't have to do anything, since params were all done
         * elsewhere */
        goto quit;
    } else if ((cieq(token, ".width")) ||
               cieq(token, ".print") || cieq(token, ".plot")) {
        /* obsolete - ignore */
        char* token2 = tprintf(" obsolete dot command '%s' - ignored \n", token);
        LITERR(token2);
        tfree(token2);
        goto quit;
    } else if ((cieq(token, ".temp"))) {
        /* .temp temp1 temp2 temp3 temp4 ..... */
        /* not yet implemented - warn & ignore */
        /*
        LITERR(" Warning: .TEMP card obsolete - use .options TEMP and TNOM\n");
        */
        goto quit;
    } else if ((cieq(token, ".op"))) {
        rtn = dot_op(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".nodeset"))) {
        goto quit;
    } else if ((cieq(token, ".disto"))) {
        rtn = dot_disto(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".noise"))) {
        rtn = dot_noise(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".four"))
               || (cieq(token, ".fourier"))) {
        /* .four */
        /* not implemented - warn & ignore */
        LITERR("Use fourier command to obtain fourier analysis\n");
        goto quit;
    } else if ((cieq(token, ".ic"))) {
        goto quit;
    } else if ((cieq(token, ".ac"))) {
        rtn = dot_ac(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".pz"))) {
        rtn = dot_pz(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".dc"))) {
        rtn = dot_dc(line, ckt, tab, current, task, gnode, foo);
        if (rtn == 1) {
            current->error = copy("Bad syntax! ");
        }
        goto quit;
    } else if ((cieq(token, ".tf"))) {
        rtn = dot_tf(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".stb"))) {
        rtn = dot_stb(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    } else if ((cieq(token, ".tran"))) {
        rtn = dot_tran(line, ckt, tab, current, task, gnode, foo);
        goto quit;
#ifdef WITH_PSS
        /* SP: Steady State Analysis */
    } else if ((cieq(token, ".pss"))) {
        rtn = dot_pss(line, ckt, tab, current, task, gnode, foo);
        goto quit;
        /* SP */
#endif
#ifdef RFSPICE
    }
    else if ((cieq(token, ".sp"))) {
        rtn = dot_sp(line, ckt, tab, current, task, gnode, foo);
        goto quit;
        /* SP */
#ifdef WITH_HB
    }
    else if ((cieq(token, ".hb"))) {
        rtn = dot_hb(line, ckt, tab, current, task, gnode, foo);
        goto quit;
        /* SP */
#endif
#endif
    } else if ((cieq(token, ".subckt")) ||
               (cieq(token, ".ends"))) {
        /* not yet implemented - warn & ignore */
        LITERR(" Warning: Subcircuits not yet implemented - ignored \n");
        goto quit;
    } else if ((cieq(token, ".end"))) {
        /* .end - end of input */
        /* not allowed to pay attention to additional input - return */
        rtn = 1;
        goto quit;
    } else if (cieq(token, ".sens")) {
        rtn = dot_sens(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    }
#ifdef WANT_SENSE2
    else if ((cieq(token, ".sens2"))) {
        rtn = dot_sens2(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    }
#endif
    else if ((cieq(token, ".probe"))) {
        /* Maybe generate a "probe" format file in the future. */
        goto quit;
    } else if ((cieq(token, ".options"))||
               (cieq(token, ".option")) ||
               (cieq(token, ".opt"))) {
        rtn = dot_options(line, ckt, tab, current, task, gnode, foo);
        goto quit;
    }
    /* Added by H.Tanaka to find .global option */
    else if (cieq(token, ".global")) {
        rtn = 0;
        LITERR(" Warning: .global not yet implemented - ignored \n");
        goto quit;
    }
    /* ignore .meas statements -- these will be handled after analysis */
    /* also ignore .param statements */
    /* ignore .prot, .unprot */
    else if (cieq(token, ".meas") || ciprefix(".para", token) || cieq(token, ".measure") ||
             cieq(token, ".prot") || cieq(token, ".unprot")) {
        rtn = 0;
        goto quit;
    }
    char *token2 = tprintf(" unimplemented dot command '%s'\n", token);
    LITERR(token2);
    tfree(token2);
quit:
    tfree(token);
    return rtn;
}
