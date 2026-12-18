/*
 * ngspice --features: what this executable has, for a program that asks
 * before it starts a run and wants to write no deck for the answer.
 *
 * One fact on a line of the standard output, key=value. The first line is
 * format=<n>. A value runs to the end of its line and is plain ASCII; a
 * key stands once. The order is fixed: the version, the build, what was
 * compiled in, what the fork adds, the bounds on a command line, the
 * options that .options takes in the order of their table, the analyses,
 * the device families.
 *
 * Nothing is written here a second time. The default of an option is read
 * from a task as CKTnewTask() makes it and from a circuit as CKTinit()
 * makes it; its name, its type and its description are those of the
 * option table; its words are those that CKTsetOpt() reads. What is new
 * text is in one table: the unit of an option, and a rule where what runs
 * is not what is set, or where the word of the option changes something
 * that is no option of its own.
 *
 * doc/claude/specs/features-switch.md
 */

#include "ngspice/ngspice.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/ifsim.h"
#include "ngspice/cktdefs.h"
#include "ngspice/tskdefs.h"
#include "ngspice/optdefs.h"
#include "ngspice/sperror.h"
#include "ngspice/features.h"


/* ---- what was compiled in */

#ifdef KLU
#define IN_KLU TRUE
#else
#define IN_KLU FALSE
#endif

#ifdef OSDI
#define IN_OSDI TRUE
#else
#define IN_OSDI FALSE
#endif

#ifdef XSPICE
#define IN_XSPICE TRUE
#else
#define IN_XSPICE FALSE
#endif

#ifdef CIDER
#define IN_CIDER TRUE
#else
#define IN_CIDER FALSE
#endif

#ifdef USE_OMP
#define IN_OPENMP TRUE
#else
#define IN_OPENMP FALSE
#endif

#ifdef PREDICTOR
#define IN_PREDICTOR TRUE
#else
#define IN_PREDICTOR FALSE
#endif

#ifdef WITH_PSS
#define IN_PSS TRUE
#else
#define IN_PSS FALSE
#endif

/* In the order of the run log, which names the first five. */
const struct build_feature build_features[] = {
    { "klu",        "KLU",      IN_KLU },
    { "osdi",       "OSDI",     IN_OSDI },
    { "xspice",     "XSPICE",   IN_XSPICE },
    { "cider",      "CIDER",    IN_CIDER },
    { "openmp",     "OpenMP",   IN_OPENMP },
    { "predictor",  NULL,       IN_PREDICTOR },
    { "pss",        NULL,       IN_PSS },
    { NULL,         NULL,       FALSE }
};


/* ---- what the fork adds */

static const struct {
    const char *name;
    int version;
} capabilities[] = {
    { "pipe-server",    CAPABILITY_PIPE_SERVER },
    { "savedeck",       CAPABILITY_SAVEDECK },
    { "probe",          CAPABILITY_PROBE },
    { "casemode",       CAPABILITY_CASEMODE },
    { "accuracy",       CAPABILITY_ACCURACY },
    { "runlog",         CAPABILITY_RUNLOG },
    { "features",       CAPABILITY_FEATURES },
    { "stb",            CAPABILITY_STB },
    { "safereset",      CAPABILITY_SAFERESET },
    { "opvmax",         CAPABILITY_OPVMAX },
    { "rebin",          CAPABILITY_REBIN },
    { "defas",          CAPABILITY_DEFAS },
    { "tran-temp",      CAPABILITY_TRAN_TEMP },
    { "tran-infotimes", CAPABILITY_TRAN_INFOTIMES },
    { "tran-infodevices", CAPABILITY_TRAN_INFODEVICES },
};


/* ---- what the option table does not say about an option

   Its unit, and one line of words where what runs is not what is set, or
   where the word of the option changes something that is no option of its
   own. An option that is not named here has neither. */

static const struct {
    int id;
    const char *unit;
    const char *rule;
} option_notes[] = {
#ifdef XSPICE
    { OPT_ENH_RAMPTIME, "s",    NULL },
    { OPT_ENH_RSHUNT,   "Ohm",  NULL },
#endif
    { OPT_CSHUNT,       "F",    NULL },
    { OPT_GMIN,         "S",    NULL },
    /* accuracy_put_on(), cktdojob.c */
    { OPT_RELTOL,       NULL,
      "a transient under accuracy=liberal runs 10 times the value, up to"
      " 0.01, and under accuracy=conservative a tenth of it" },
    { OPT_GSHUNT,       "S",    NULL },
    { OPT_OPVMAX,       "V",    NULL },
    { OPT_ABSTOL,       "A",    NULL },
    { OPT_VNTOL,        "V",    NULL },
#ifdef XSPICE
    /* CKTdoJob() */
    { OPT_TRTOL,        NULL,
      "a value above 1, the default too, runs as 1 in a circuit that holds"
      " a code model, or as the variable xtrtol says when that is set" },
#endif
    { OPT_CHGTOL,       "C",    NULL },
    { OPT_TNOM,         "degC", NULL },
    { OPT_TEMP,         "degC", NULL },
    /* NIiter(), which every iteration limit is given to */
    { OPT_ITL1,         NULL,   "a value below 100 runs as 100" },
    { OPT_ITL2,         NULL,   "a value below 100 runs as 100" },
    { OPT_ITL4,         NULL,   "a value below 100 runs as 100" },
    /* DCtran(), which raises the order from 1 to 2 and no further */
    { OPT_MAXORD,       NULL,
      "a value above 2 runs as 2: a transient has the orders 1 and 2" },
    /* accuracy_put_on(), cktdojob.c */
    { OPT_METHOD,       NULL,
      "a transient under accuracy=conservative runs gear unless a method"
      " is given" },
    /* TRANinit(), traninit.c. The largest time step is no option; its
       rule stands under the option whose word changes it. */
    { OPT_ACCURACY,     NULL,
      "with no tmax on the .tran card the largest time step of a transient"
      " is tstep or (tstop-tstart)/50, the smaller, without the option,"
      " which is accuracy=moderate; tstep or (tstop-tstart)/100, the"
      " smaller, under accuracy=conservative; (tstop-tstart)/50 under"
      " accuracy=liberal; tstep does not count when the variable"
      " nostepsizelimit is set; a tmax on the card holds" },
    { OPT_DEFL,         "m",    NULL },
    { OPT_DEFW,         "m",    NULL },
    /* DCtran(), where a transient starts */
    { OPT_MINBREAK,     "s",
      "0 runs as a time that the transient analysis works out" },
    { OPT_DEFAD,        "m^2",  NULL },
    { OPT_DEFAS,        "m^2",  NULL },
    { OPT_ABSDV,        "V",    NULL },
    { OPT_LTEABSTOL,    "V",    NULL },
#ifndef PREDICTOR
    /* CKTsetOpt() */
    { OPT_NEWTRUNC,     NULL,
      "runs as off: this executable was built without the predictor" },
#endif
};


/* ---- a line */

/* One fact, group[.name][.field]=value. Blanks at the end of the value
   are left out, and what is not a printable ASCII character is a blank. */
static void
fact(FILE *fp, const char *group, const char *name, const char *field,
     const char *value)
{
    size_t i, n;

    fputs(group, fp);
    if (name)
        fprintf(fp, ".%s", name);
    if (field)
        fprintf(fp, ".%s", field);
    putc('=', fp);

    for (n = value ? strlen(value) : 0; n > 0 && isspace_c(value[n - 1]); n--)
        ;
    for (i = 0; i < n; i++)
        putc((value[i] >= ' ' && value[i] <= '~') ? value[i] : ' ', fp);
    putc('\n', fp);
}


static void
fact_int(FILE *fp, const char *group, const char *name, int value)
{
    char text[32];

    snprintf(text, sizeof(text), "%d", value);
    fact(fp, group, name, NULL, text);
}


/* ---- the bounds on a command line */

/* The words that a command takes behind its name. The command reader
   counts them and does not run a line that has more (docommand()). LOTS
   is the bound of most commands that take a list. 'tran' has its own
   line, read from the command table: its line is as long as the schedule
   of the temperature on it, and a program that writes one asks here how
   long it may be. "none": the table has no bound for it. */
static void
limits(FILE *fp)
{
    const struct comm *c;

    fact_int(fp, "limit", "command-words", LOTS);
    for (c = cp_coms; c->co_comname; c++)
        if (eq(c->co_comname, "tran")) {
            if (c->co_maxargs == NOLIMIT)
                fact(fp, "limit", "tran-words", NULL, "none");
            else
                fact_int(fp, "limit", "tran-words", c->co_maxargs);
            break;
        }
}


/* ---- the options */

/* Every option that .options takes: the entries of the option table,
   which is the analysis 'which', that can be set, in its order. FALSE
   when there is no task to read the defaults from. */
static bool
options(FILE *fp, int which)
{
    IFanalysis *table;
    CKTcircuit *ckt = NULL;
    TSKtask *task = NULL;
    int i;
    size_t k;

    /* The defaults: a task and a circuit as they are when no option has
       been given. The circuit is not taken down again; the process ends
       when the facts are printed. */
    if (which < 0 || CKTinit(&ckt) != OK ||
            CKTnewTask(ckt, &task, "features", NULL) != OK)
        return FALSE;
    table = ft_sim->analyses[which];

    for (i = 0; i < table->numParms; i++) {
        IFparm *p = &table->analysisParms[i];
        const char *type, *words, *unit = NULL, *rule = NULL;
        char def[64] = "";
        IFvalue val;
        bool has;

        if (!(p->dataType & IF_SET))
            continue;
        has = (CKTgetOpt(ckt, task, p->id, &val) == OK);

        switch (p->dataType & IF_VARTYPES) {
        case IF_REAL:
            type = "real";
            if (has)
                snprintf(def, sizeof(def), "%.15g", val.rValue);
            break;
        case IF_INTEGER:
            type = "integer";
            if (has)
                snprintf(def, sizeof(def), "%d", val.iValue);
            break;
        case IF_FLAG:
            type = "flag";
            if (has)
                snprintf(def, sizeof(def), "%d", val.iValue ? 1 : 0);
            break;
        case IF_STRING:
            type = "word";
            if (has)
                snprintf(def, sizeof(def), "%s", val.sValue);
            break;
        default:
            continue;
        }

        for (k = 0; k < NUMELEMS(option_notes); k++)
            if (option_notes[k].id == p->id) {
                unit = option_notes[k].unit;
                rule = option_notes[k].rule;
                break;
            }

        fact(fp, "option", p->keyword, "type", type);
        words = CKToptWords(p->id);
        if (words)
            fact(fp, "option", p->keyword, "words", words);
        fact(fp, "option", p->keyword, "default", def);
        if (unit)
            fact(fp, "option", p->keyword, "unit", unit);
        fact(fp, "option", p->keyword, "description", p->description);
        if (rule)
            fact(fp, "option", p->keyword, "rule", rule);
    }

    tfree(task);
    return TRUE;
}


/* ---- all of it */

bool
features_print(FILE *fp)
{
    const struct build_feature *f;
    int which = ft_find_analysis("options");
    char name[64];
    size_t k;
    int i;
    bool whole;

    fact_int(fp, "format", NULL, FEATURES_FORMAT);
    fact(fp, "version", NULL, NULL, ft_sim->version);
    fact(fp, "build", "date", NULL, Spice_Build_Date);

    for (f = build_features; f->name; f++)
        fact_int(fp, "feature", f->name, f->present ? 1 : 0);

    for (k = 0; k < NUMELEMS(capabilities); k++)
        fact_int(fp, "capability", capabilities[k].name,
                 capabilities[k].version);

    limits(fp);

    whole = options(fp, which);

    /* the analyses by the word that starts one as a command; the option
       table is among them and is no analysis */
    for (i = 0; i < ft_sim->numAnalyses; i++) {
        const char *s = ft_sim->analyses[i]->name;

        if (i == which)
            continue;
        for (k = 0; s[k] && k < sizeof(name) - 1; k++)
            name[k] = tolower_c(s[k]);
        name[k] = '\0';
        fact_int(fp, "analysis", name, 1);
    }

    /* the devices that are built in: no code model and no OSDI model has
       been loaded */
    for (i = 0; i < ft_sim->numDevices; i++)
        if (ft_sim->devices[i])
            fact(fp, "device", ft_sim->devices[i]->name, NULL,
                 ft_sim->devices[i]->description);

    /* a caller that reads a file must not take a cut one for the facts */
    if (fflush(fp) == EOF || ferror(fp))
        whole = FALSE;
    return whole;
}
