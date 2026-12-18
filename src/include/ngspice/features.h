/*
 * What this ngspice is, for a program that starts it: the facts that
 * 'ngspice --features' prints (frontend/features.c), and the numbers that
 * announce what the fork adds. doc/claude/specs/features-switch.md
 */

#ifndef ngspice_FEATURES_H
#define ngspice_FEATURES_H

#include <stdio.h>

#include "ngspice/bool.h"

/* The first line of 'ngspice --features'. A key can be added without a
   new number; a key that changes its meaning or goes away raises it. */
#define FEATURES_FORMAT 1

/* What the fork adds, each with a number that goes up when what a program
   relies on changes. A number stands here and nowhere else: the lines
   capability.<name>= of 'ngspice --features' take it from here, and so do
   the variables <name>_version of a running ngspice (frontend/cpitf.c),
   where a comment says when each goes up. */
#define CAPABILITY_PIPE_SERVER  2   /* ngspice --pipe-server, endreply;
                                       from 2 resume and step say how
                                       they ended: endreply counts them
                                       and they write sim_status */
#define CAPABILITY_SAVEDECK     1   /* the commands savedeck and loaddeck */
#define CAPABILITY_PROBE        1   /* .probe I(...) of any terminal */
#define CAPABILITY_CASEMODE     1   /* the variable casemode */
#define CAPABILITY_ACCURACY     2   /* .options accuracy=<preset>; from 2
                                       the variable curaccuracy reads the
                                       preset in force */
#define CAPABILITY_RUNLOG       1   /* the lines "Run: " of a batch run */
#define CAPABILITY_FEATURES     FEATURES_FORMAT /* the switch: its format */
#define CAPABILITY_STB          1   /* the loop-gain analysis stb */
#define CAPABILITY_SAFERESET    1   /* a reset that fails changes nothing */
#define CAPABILITY_OPVMAX       1   /* .options opvmax */
#define CAPABILITY_REBIN        1   /* alter of w or l finds the model bin */
#define CAPABILITY_DEFAS        1   /* .options defas is the source area */
#define CAPABILITY_TRAN_TEMP    1   /* .tran ... param=temp param_vec=[...] */
#define CAPABILITY_TRAN_INFOTIMES 1 /* .tran ... infotimes=[...]: the plot
                                       "Infotimes Snapshot" of the run */
#define CAPABILITY_TRAN_INFODEVICES 1 /* ... infodevices=[...] beside it:
                                         the devices whose values that
                                         plot has */

/* What the executable was built with. The table ends with a name of NULL. */
struct build_feature {
    const char *name;       /* feature.<name> of 'ngspice --features' */
    const char *label;      /* its word on the "Run: version" line of the
                               run log; NULL: not named there */
    bool present;           /* compiled in */
};

extern const struct build_feature build_features[];

/* 'ngspice --features': every fact, one on a line. For main(), before
   anything has been read or loaded. FALSE when the options could not be
   read or the lines could not be written. */
extern bool features_print(FILE *fp);

#endif
