/*************
* Header file for the endreply command, which is in control.c beside the
* count of the commands that failed
************/

#ifndef ngspice_COM_ENDREPLY_H
#define ngspice_COM_ENDREPLY_H

#include "ngspice/wordlist.h"

void com_endreply(wordlist *wl);

#endif
