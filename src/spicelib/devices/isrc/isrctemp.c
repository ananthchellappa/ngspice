/**********
Copyright 1990 Regents of the University of California.  All rights reserved.
Author: 1985 Thomas L. Quarles
**********/

#include "ngspice/ngspice.h"
#include "ngspice/smpdefs.h"
#include "ngspice/cktdefs.h"
#include "isrcdefs.h"
#include "ngspice/sperror.h"
#include "ngspice/suffix.h"

/*ARGSUSED*/
int
ISRCtemp(GENmodel *inModel, CKTcircuit *ckt)
        /* Pre-process voltage source parameters
         */
{
    ISRCmodel *model = (ISRCmodel *) inModel;
    ISRCinstance *here;
    double radians;

    /*  loop through all the voltage source models */
    for( ; model != NULL; model = ISRCnextModel(model)) {

        /* loop through all the instances of the model */
        for (here = ISRCinstances(model); here != NULL ;
                here=ISRCnextInstance(here)) {

            /* The word ac alone is an amplitude of 1, which the pass
             * of an analysis has taken. Not in a pass of the
             * sensitivity analysis, which perturbs the parameters of
             * the source: a phase that is given only there is the
             * phase of a source that has no amplitude. */
            if(here->ISRCacGiven && !here->ISRCacMGiven && !ckt->CKTsensTemp) {
                here->ISRCacMag = 1;
            }
            if(here->ISRCacGiven && !here->ISRCacPGiven) {
                here->ISRCacPhase = 0;
            }
            if (!here->ISRCdcGiven && !here->ISRCfuncTGiven) {
                /* no DC value, no transient value */
                if (!ckt->CKTsensTemp) {
                    /* Keep quiet in a pass of the sensitivity
                     * analysis: it comes here three times for every
                     * parameter, and once more for every frequency.
                     * The job of the circuit is not asked, which may
                     * be one that has ended and is freed. */
                    SPfrontEnd->IFerrorf(ERR_INFO,
                        "%s: has no value, DC 0 assumed",
                        here->ISRCname);
                }
            }
            else if (here->ISRCdcGiven && here->ISRCfuncTGiven
                    && here->ISRCfunctionType != TRNOISE
                    && here->ISRCfunctionType != TRRANDOM
                    && here->ISRCfunctionType != EXTERNAL) {
                /* DC value and transient time 0 values given */
                double time0value;
                /* determine transient time 0 value */
                if (here->ISRCfunctionType == AM || here->ISRCfunctionType == PWL)
                    time0value = here->ISRCcoeffs[1];
                else
                    time0value = here->ISRCcoeffs[0];
                /* No warning issued if DC value and transient time 0 value are the same */
                if (!AlmostEqualUlps(time0value, here->ISRCdcValue, 3)) {
                    SPfrontEnd->IFerrorf(ERR_INFO,
                        "%s: dc value used for op instead of transient time=0 value.",
                        here->ISRCname);
                }
            }
            if(!here->ISRCmGiven)
                here->ISRCmValue = 1;
            radians = here->ISRCacPhase * M_PI / 180.0;
            here->ISRCacReal = here->ISRCacMag * cos(radians);
            here->ISRCacImag = here->ISRCacMag * sin(radians);
        }
    }

    return(OK);
}
