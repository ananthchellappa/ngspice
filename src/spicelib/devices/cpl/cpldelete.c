/**********
Copyright 2021 The ngspice team  All rights
reserved.
Author: 2021 Holger Vogt
3-clause BSD license
**********/

#include "ngspice/ngspice.h"
#include "cpldefs.h"
#include "ngspice/sperror.h"
#include "ngspice/suffix.h"
#include "cplhash.h"

int
CPLDelete(GENinstance *gen_inst)
{
    CPLinstance *here = (CPLinstance *) gen_inst;

    /* The blocks of the lines are in one table per process, the table of
     * the circuit that was set up last, and mem_delete() gives back all
     * of it. An instance has blocks there from its setup to its unsetup.
     * For a line with conductors CPLposNodes is the first that CPLsetup()
     * makes, and CPLunsetup() puts the pointer back to NULL. A line
     * without a conductor has no such vector, a request for 0 bytes is
     * answered with NULL: its first block is made by ReadCpL(), behind
     * the place where CPLsetup() sets CPLibr1Given for every line, and
     * CPLunsetup() puts that back as well. An instance with neither has
     * no block, and the blocks of the table are of other instances: of
     * the circuit that stays, where a 'reset' began the circuit of this
     * one and could not finish it, or where this one is of a deck that
     * could not be built, or that is removed without a run. They are
     * left alone, and go when an instance that has blocks is deleted. A
     * table without a block is nobody's, that of a setup that ended
     * before its first instance, and goes here. */
    if (here->CPLposNodes || here->CPLibr1Given || mem_held() == 0)
        mem_delete();
    return OK;
}
