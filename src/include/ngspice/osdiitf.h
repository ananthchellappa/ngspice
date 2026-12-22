/*
 * This file is part of the OSDI component of NGSPICE.
 * Copyright© 2022 SemiMod GmbH.
 * 
 * This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. 
 *
 * Author: Pascal Kuthe <pascal.kuthe@semimod.de>
 */

#pragma once

#include "ngspice/config.h"
#include "ngspice/devdefs.h"
#include <stdint.h>

typedef struct OsdiRegistryEntry {
  const void *descriptor;
  uint32_t inst_offset;
  uint32_t noise_offset;
  uint32_t dt;
  uint32_t temp;

  bool has_m;

#ifdef KLU
  uint32_t matrix_ptr_offset;
#endif
  
  int experimental;

  /* size of one descriptor in the object file this entry came from: an
   * OSDI 0.5 descriptor has grown at its end more than once, so this is
   * what says which of the later fields the file really has */
  uint32_t descriptor_size;
} OsdiRegistryEntry;

typedef struct OsdiObjectFile {
  OsdiRegistryEntry *entrys;
  int num_entries;
} OsdiObjectFile;

extern OsdiObjectFile load_object_file(const char *path);
extern SPICEdev *osdi_create_spicedev(const OsdiRegistryEntry *entry);

/* For spice_destroy_devices(), which a shared library calls when it is
 * reset: a device that osdi_create_spicedev() made is released, and the
 * registry forgets the files it has loaded, so that a file which is given
 * again makes its devices again. */
extern void osdi_free_spicedev(SPICEdev *dev);
extern void osdi_forget_object_files(void);

/* What the analyses tell the OSDI modules of a circuit outside the device
 * functions. An operating point and a point of a DC sweep are never
 * accepted the way a timepoint is, so what a Verilog-A module does there
 * hangs on these.
 *
 * osdievent.c, for CKTop() and CKTopEvents(): an operating point is about
 * to be sought; and one has been solved, or a point of a DC sweep. The
 * second returns the number of @(above()) events and named events that
 * occur at the solved point and whose statements are not in its solution
 * yet: the point is to be solved again, and asked about again.
 *
 * osdiaccept.c, for DCtrCurv(): a sweep starts, or the inner one of two
 * starts over; and one of its points has been solved, with its events, and
 * is where the next one starts from.
 *
 * osdiaccept.c, for CKTop(): the search that OSDIopBegin() was told of is
 * over. `firstmode` is the mode that it began in and `converged` what it
 * returned, 0 for an operating point. What the display tasks of the
 * modules ($strobe, $display, $write, $monitor) said at that point is
 * printed here, unless the analysis accepts the point itself: a transient
 * with CKTaccept() at time 0 and a DC sweep with OSDIsweepAccept().
 *
 * osdiaccept.c, for EVTop(): the operating point of a circuit with XSPICE
 * event-driven instances is about to be sought, by event-driven and
 * analog passes in turn; and EVTop() returns, with `firstmode` the mode
 * that it was given and `converged` what it returns. Between the two an
 * end of CKTop() prints nothing: it is the end of one analog pass, and
 * only the last is the operating point. The second call prints what the
 * display tasks said in that one, as the end of CKTop() does elsewhere,
 * and takes what the statements of its events asked for, $finish or
 * $stop, which OSDIopEvents() leaves alone between the two.
 * EVTop() makes the two calls around all it does, whichever way it ends.
 *
 * osdievent.c, for EVTop(): an analog pass is about to be solved by an
 * iteration from the solution of the pass before. For the events it is a
 * point of its own, as the pass that CKTop() solves is: none has occurred
 * where it begins, and CKTopEvents() behind it lets those occur that
 * occur in its solution. An event of an earlier pass is not one of the
 * operating point, and nor is what its statement assigned: where a pass
 * before has had timepoints accepted, in the transient that looks for an
 * operating point, the instances of the modules with events start this
 * one with what they kept where EVTop() began.
 *
 * osdisetup.c, for CKTdoJob(): an analysis starts, on a setup that may have
 * served another one before. And a sweep of the temperature is about to
 * start; *again says that the circuit has to be set up once more ahead of
 * it, for a module that joins two of its nodes at some temperatures of
 * the sweep and not at others. And an analysis that was stopped goes on:
 * the modules are told what 'alter' has given their instances since, and
 * the analysis ends if one of them now joins two nodes otherwise than the
 * circuit was set up for. And a transient analysis with a schedule of the
 * temperature is about to start: `next` hands out the temperatures that
 * the schedule will give the circuit, in K, one at a call for `walk`, and
 * returns 0 behind the last; *again is as for a sweep.
 *
 * osdisetup.c, for DCtran(): the temperature of the circuit has changed
 * in a transient analysis and the devices have been told. An error if a
 * module now joins two nodes otherwise than the circuit was set up for.
 * `hand` is not 0 where 'option temp' in the stopped run has changed the
 * temperature: the error then says that a schedule is followed.
 *
 * osdisetup.c, for sens_sens(), of the one instance that is in the lists
 * of `model`, of any device. OSDIsensKeep(): the analysis has loaded it
 * with the values of the deck; what a Verilog-A instance has in the
 * entries of its Jacobian then, for the caller to free, or NULL where
 * no parameter can take two of its nets apart. The other two: the
 * analysis has moved a parameter and has had it told. Whether that takes
 * two nets of a Verilog-A module apart which the circuit holds together,
 * as one node or with a branch of 0 V, a resistance that is 0 in the
 * deck; and then, in the place of a load of the instance, what the new
 * value does to the circuit: into the right-hand side of the analysis,
 * which has cleared it and its matrix. `jac` is what OSDIsensKeep() gave,
 * `sol` and `isol` are the solution that the analysis works on, its real
 * and its imaginary part: `sol` is read at DC as well, where it is the
 * operating point. OSDIsensLoad() returns 1 where it has no number for
 * the parameter and has loaded nothing, so that the parameter has 0 and
 * the analysis can say so, and 0 otherwise.
 *
 * osdicallbacks.c, for CKTdoJob(): the files that the modules write ($fopen,
 * $fclose and the file tasks) are those of a run. A run begins, with
 * `reset` not 0, and no name of the run before is known: the first open
 * of a name makes its file anew. Or a run that was stopped goes on, with
 * the names and the descriptors that it stopped with, and appends. And
 * the run ends or stops, whichever way CKTdoJob() returns behind the
 * first call: every file is written out and closed. */
extern void OSDIopBegin(CKTcircuit *ckt);
extern int OSDIopEvents(CKTcircuit *ckt);
extern void OSDIopEnd(CKTcircuit *ckt, long firstmode, int converged);
extern void OSDIevtopBegin(CKTcircuit *ckt);
extern void OSDIevtopPass(CKTcircuit *ckt);
extern void OSDIevtopEnd(CKTcircuit *ckt, long firstmode, int converged);
extern int OSDIsweepStart(CKTcircuit *ckt);
extern int OSDIsweepAccept(CKTcircuit *ckt);
extern int OSDIanalysisStart(CKTcircuit *ckt);
extern int OSDItempSweep(CKTcircuit *ckt, double start, double stop,
                         double step, int *again);
extern int OSDIresume(CKTcircuit *ckt);
extern int OSDItempAhead(CKTcircuit *ckt,
                         int (*next)(void *walk, double *temp), void *walk,
                         int *again);
extern int OSDIoffSetup(CKTcircuit *ckt, int hand);
extern void OSDIrunBegin(CKTcircuit *ckt, int reset);
extern void OSDIrunEnd(CKTcircuit *ckt);
extern double *OSDIsensKeep(GENmodel *model);
extern int OSDIsensApart(GENmodel *model);
extern int OSDIsensLoad(GENmodel *model, CKTcircuit *ckt, const double *jac,
                        const double *sol, const double *isol, int is_dc);

extern char *inputdir;
