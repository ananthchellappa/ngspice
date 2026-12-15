#include "ngspice/devdefs.h"
#include "osdidefs.h"

void osdi_log(void *handle_, char *msg, uint32_t lvl) {
  OsdiNgspiceHandle *handle = handle_;
  FILE *dst = stdout;

  /* A call that looks ahead says nothing: the call for which the user
   * asked prints the message. It is freed as below. */
  if (handle->quiet) {
#if !defined(_WIN32) && !defined(__CYGWIN__)
    if (!(lvl & LOG_FMT_ERR)) {
      free(msg);
    }
#endif
    return;
  }
  switch (lvl & LOG_LVL_MASK) {
  case LOG_LVL_DEBUG:
    printf("OSDI(debug) %s: ", handle->name);
    break;
  case LOG_LVL_DISPLAY:
    printf("OSDI %s: ", handle->name);
    break;
  case LOG_LVL_INFO:
    printf("OSDI(info) %s: ", handle->name);
    break;
  case LOG_LVL_WARN:
    fprintf(stderr, "OSDI(warn) %s: ", handle->name);
    dst = stderr;
    break;
  case LOG_LVL_ERR:
    fprintf(stderr, "OSDI(err) %s: ", handle->name);
    dst = stderr;
    break;
  case LOG_LVL_FATAL:
    fprintf(stderr, "OSDI(fatal) %s: ", handle->name);
    dst = stderr;
    break;
  default:
    fprintf(stderr, "OSDI(unknown) %s", handle->name);
    break;
  }

  if (lvl & LOG_FMT_ERR) {
    fprintf(dst, "failed to format\"%s\"\n", msg);
  } else {
    fprintf(dst, "%s", msg);
    /* A message without LOG_FMT_ERR was allocated by the module with
     * malloc(), for the simulator, and nobody else frees it. A string
     * without arguments is one too: it comes as a copy. With LOG_FMT_ERR
     * msg is the format string of the module itself and must stay.
     *
     * It is the free() of the C library and not tfree(): the block is not
     * from tmalloc(), and in a build with a garbage collector (HAVE_LIBGC)
     * tfree() does nothing. Several threads may be in this function at
     * once, which free() allows.
     *
     * Not on Windows and Cygwin. A module built for Windows is linked
     * against the UCRT. An ngspice that is linked against another C
     * runtime, or a static one, has another heap and cannot free what the
     * module allocated, so there the message is left alone as before. */
#if !defined(_WIN32) && !defined(__CYGWIN__)
    free(msg);
#endif
  }
}

double osdi_pnjlim(bool init, bool *check, double vnew, double vold, double vt,
                   double vcrit) {
  if (init) {
    *check = true;
    return vcrit;
  }
  int icheck = 0;
  double res = DEVpnjlim(vnew, vold, vt, vcrit, &icheck);
  *check = icheck != 0;
  return res;
}

double osdi_limvds(bool init, bool *check, double vnew, double vold) {
  if (init) {
    *check = true;
    return 0.1;
  }
  double res = DEVlimvds(vnew, vold);
  if (res != vnew) {
    *check = true;
  }
  return res;
}

double osdi_fetlim(bool init, bool *check, double vnew, double vold,
                   double vto) {
  if (init) {
    *check = true;
    return vto + 0.1;
  }
  double res = DEVfetlim(vnew, vold, vto);
  if (res != vnew) {
    *check = true;
  }
  return res;
}

double osdi_limitlog(bool init, bool *check, double vnew, double vold,
                     double LIM_TOL) {
  if (init) {
    *check = true;
    return 0.0;
  }
  int icheck = 0;
  double res = DEVlimitlog(vnew, vold, LIM_TOL, &icheck);
  *check = icheck != 0;
  return res;
}
