/**********
Copyright 1992 Regents of the University of California.  All rights
reserved.
Author: 1992 Charles Hough
**********/


#include "ngspice/ngspice.h"
#include "ngspice/fteext.h"
#include "ngspice/cktdefs.h"
#include "txldefs.h"
#include "ngspice/sperror.h"
#include "ngspice/suffix.h"


int
TXLaccept(CKTcircuit *ckt, GENmodel *inModel)
        /* a transient analysis begins with a line that has no history
         */
{
    TXLmodel *model = (TXLmodel *)inModel;
    TXLinstance *here;
    TXLine *tx, *tx2;
    VI_list_txl *vi, *next;

    /* The first accept of a transient analysis: it stands on the
     * breakpoint at time 0 of the table that the analysis has made
     * (see VSRCaccept() for the three parts of the condition).
     * The line keeps what stood at its ends as a list from the start of
     * the analysis to the point it has come to, and TXLload() begins
     * that list, from the operating point, where it finds none. What
     * the analysis before has left, where no setup lies between the two
     * (a deck with several .tran cards), is not the history of this
     * one: its last time stands at the end of that analysis, and with
     * it the load would add no point and read the far end from the old
     * ones until this analysis comes to that time. */
    if (!((ckt->CKTmode & MODEINITTRAN) && ckt->CKTbreak &&
            ckt->CKTtime == 0.0))
        return(OK);

    /*  loop through all the models */
    for( ; model != NULL; model = TXLnextModel(model)) {

        /* loop through all the instances of the model */
        for (here = TXLinstances(model); here != NULL ;
                here=TXLnextInstance(here)) {

            tx = here->txline;
            tx2 = here->txline2;

            /* Only a list that has gone past its first point is that of
             * a transient analysis before this one. One that stands at
             * time 0 may be the work of the ac load, or of the
             * transient that has looked for the operating point of
             * another analysis: the transient analysis behind them has
             * always gone on from it, and does. */
            if (!tx->vi_tail || tx->vi_tail->time <= 0)
                continue;

            /* The two hold one list, each from the point it has come
             * to: the one that is further back has all of it. It goes
             * to the pool that TXLload() takes its points from. */
            vi = tx->vi_head;
            if (tx2->vi_head && (!vi || tx2->vi_head->time < vi->time))
                vi = tx2->vi_head;
            for ( ; vi; vi = next) {
                next = vi->next;
                vi->pool = pool_vi_txl;
                pool_vi_txl = vi;
            }
            tx->vi_head = tx->vi_tail = NULL;
            tx2->vi_head = tx2->vi_tail = NULL;

            /* as the setup leaves them */
            tx->ext = 0;
            tx->ratio = 0.0;
            here->TXLdcGiven = 0;
        }
    }

    return(OK);
}
