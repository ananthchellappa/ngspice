/*************
 * Header file for outitf.c
 * 1999 E. Rouat
 ************/

#ifndef ngspice_OUTITF_H
#define ngspice_OUTITF_H

#include "ngspice/typedefs.h"


typedef struct dataDesc {
    char *name;                 /* The name of the vector. */
    int type;                   /* The type. */
    GRIDTYPE gtype;             /* default plot scale */
    bool regular;               /* Is this given to us? */
    int outIndex;               /* If regular then the index. */
    char *specName;             /* The device name if special. */
    char *specParamName;        /* The parameter name if special. */
    int specIndex;              /* For sensitivity, if special. */
    int specType;
    GENinstance *specFast;
    int specId;                 /* In the second plot of a transient
                                   (infotimes): the number by which the
                                   device is asked for the value. */
    bool refused;               /* If special: a value that a row cannot
                                   hold. It is a 0 in every row, and the
                                   device is not asked for it again. */
    int refIndex;               /* The index of our ref vector. */
    struct dvec *vec;
    unsigned long long vecSerial; /* The number of that vector (v_serial):
                                   by it a run that goes on behind a stop
                                   tells its vector from another one that
                                   has got the same address since. */
} dataDesc;


struct runDesc {
    void *analysis;
    CKTcircuit *circuit;
    char *name;
    char *type;
    int numData;
    int refIndex;
    dataDesc *data;
    bool writeOut;
    bool windowed;
    bool binary;
    struct plot *runPlot;
    unsigned long long plotSerial; /* The number of that plot (pl_serial):
                                   by it a run that goes on behind a stop
                                   tells its plot from another one that
                                   has got the same address since. */
    FILE *fp;
    long pointPos;              /* where to write pointCount */
    int pointCount;
    int isComplex;
    int windowCount;
    int maxData;
    bool interpBegun;           /* option interp: the first computed point
                                   has been handed over */
    double *interpValueOld;     /* option interp: what the run keeps for the
                                   interpolation from one computed point to
                                   the next. The values of the computed
                                   point before, numData of them, */
    double *interpValueNew;     /* those of the computed point that is
                                   being written, */
    double interpTimeOld;       /* the times of these two points, */
    double interpTimeNew;
    double interpTimeStep;      /* and the next point of the grid */
    int interpHeldRows;         /* option interp: the rows behind a stop
                                   that are not in the plot yet, */
    double *interpHeld;         /* their values, numData for each row, */
    bool *interpHeldSet;        /* and which of these values there are */
    bool interpHeldFresh;       /* option interp: the simulator has handed
                                   over a computed point since it began or
                                   resumed this run. If not, the rows that
                                   wait are from before a stop, and commands
                                   have been typed since (OUTendPlot()) */
    int infoRoom;               /* infotimes, the second plot of a
                                   transient: the number of rows that its
                                   vectors, or infoRows, have room for, */
    double *infoRows;           /* and, where the run writes into a file,
                                   the rows, numData values for each: they
                                   are kept here until the plot of the run
                                   is complete in the file (OUTendPlot()) */
};


int OUTpBeginPlot(CKTcircuit *circuitPtr, JOB *analysisPtr,
                  IFuid analName,
                  IFuid refName, int refType,
                  int numNames, IFuid *dataNames, int dataType, runDesc **plotPtr);
int OUTpData(runDesc *plotPtr, IFvalue *refValue, IFvalue *valuePtr);
int OUTendPlot(runDesc *plotPtr);
void OUTendFromOutside(bool yes);
int OUTattributes(runDesc *plotPtr, IFuid varName, int param, IFvalue *value);
int OUTstopnow(void);
void OUTstopForget(void);
void OUTsaveMissClear(void);
struct plot *OUTmeasPlot(void);
void OUTerror(int flags, char *format, IFuid *names);

#ifdef __GNUC__
void OUTerrorf(int, const char *fmt, ...)  __attribute__ ((format (__printf__, 2, 3)));
#else
void OUTerrorf(int, const char *fmt, ...);
#endif

void AddRealValueToVector(struct dvec *v, double value);
#endif
