/*
 * The run log: lines on the standard output that start with "Run: ".
 *
 * They say where and with what a run was made and what it took: at the
 * start the version, the executable, the host and its load, the time, the
 * directory and the command line; for every analysis the settings it is
 * run with and, when it has returned, its counters and times, and before
 * them what a transient has kept at the times of infotimes; at the end
 * the time and the peak memory of the run and the rawfile it wrote.
 *
 * A batch run prints the log unless the variable norunlog is set. Every
 * other mode prints it only when the variable runlog is set, and prints
 * nothing else than before when it is not.
 *
 * A line is "Run: " and items "name value" that are joined by ", ", in a
 * fixed order. An item that this platform has no source for is left out.
 * No line has " = " in it. doc/claude/specs/run-log.md
 */

#include "ngspice/ngspice.h"
#include "ngspice/const.h"
#include "ngspice/cpdefs.h"
#include "ngspice/ftedefs.h"
#include "ngspice/cktdefs.h"
#include "ngspice/tskdefs.h"
#include "ngspice/trandefs.h"
#include "ngspice/sperror.h"
#include "ngspice/dstring.h"
#include "ngspice/features.h"

#include "inpcom.h"
#include "resource.h"
#include "../misc/misc_time.h"
#include "../misc/util.h"

#include <errno.h>
#include <signal.h>
#include <time.h>

#if defined(_WIN32)
#include <windows.h>
#else
#ifdef HAVE_GETRUSAGE_CPUTIME
#include <sys/time.h>
#include <sys/resource.h>
#endif
#ifdef HAVE_SYS_STATVFS_H
#include <sys/statvfs.h>
#endif
#if defined(__APPLE__) && defined(__MACH__)
#include <limits.h>
#include <mach-o/dyld.h>
#endif
#endif

#ifdef USE_OMP
#include <omp.h>
#endif

/* A batch run outlives the reader of its standard output, see
   line_out_batch(). Where there is a SIGPIPE to be ended by. */
#if defined(SIGPIPE) && defined(HAVE_UNISTD_H) && defined(HAVE_FCNTL_H) \
 && !defined(SHARED_MODULE)
#define BATCH_OUTLIVES_READER
#endif

/* seconds() of misc_time.c is the wall clock in every build but one whose
   only clock is times() or getrusage(): there it is the processor time,
   and the log has no elapsed time. */
#if defined(USE_OMP) || defined(HAVE_QUERYPERFORMANCECOUNTER) \
 || defined(HAVE_CLOCK_GETTIME) || defined(HAVE_GETTIMEOFDAY) \
 || defined(HAVE_FTIME)
#define SECONDS_ARE_ELAPSED
#endif

#define PREFIX "Run: "
#define MEGA 1048576.0
#define GIGA 1073741824.0

static bool batch_run = FALSE;      /* the log is on unless norunlog is set */
static bool server_run = FALSE;     /* the standard output is the rawfile */
static char *command_line = NULL;   /* the words of argv, as they were given */
static bool started = FALSE;        /* the start has been printed */
static long started_pid;
/* The processor time the process had used when main() began, where the
   clock of seconds() starts too: loading the program is not the run. In
   the shared library, which has no main(), it stays 0. */
static double cpu_before = 0;

/* The analysis that is running: what was counted and used before it. */
static struct {
    bool open;
    bool tran;
    char name[16];
    int iterations, accepted, rejected;
    double elapsed, cpu;
} now;

/* The end line of an analysis that failed. It waits until the front end
   has printed the message of the failure, which it does when the task has
   returned. */
static char *held = NULL;

/* The rawfile that was written last. */
static char *rawfile_name = NULL;
static long long rawfile_size;
static double rawfile_free;         /* bytes, negative: not known */


static bool
log_on(void)
{
    return !server_run && !ft_norunlog && (ft_runlog || batch_run);
}


/* ---- a line */

static void
line_start(DSTRING *ds, const char *prefix)
{
    ds_clear(ds);
    ds_cat_str(ds, prefix);
}


/* One more item. The prefix of a line ends with a blank, an item never. */
static void
item(DSTRING *ds, const char *fmt, ...)
{
    va_list args;
    size_t n = ds_get_length(ds);

    if (n > 0 && ds_get_buf(ds)[n - 1] != ' ')
        ds_cat_str(ds, ", ");
    va_start(args, fmt);
    ds_cat_vprintf(ds, fmt, args);
    va_end(args);
}


#ifdef BATCH_OUTLIVES_READER
/* A line of a batch run, whose reader may have gone: ngspice -b -r file
   deck | head -3. A write into a pipe that nobody reads raises SIGPIPE,
   which ends the process. Before the log the first write of a batch run
   was the flush in front of its analysis and mostly the only one before
   its end, so that the reader was still there and the run was made. The
   log writes a line at once, five of them before the deck is read; a
   reader that takes three and goes would end the run at the next write,
   before anything is simulated.

   So the signal is ignored while the line is written, and when the write
   fails for want of a reader the standard output is given up: it becomes
   /dev/null, what the run prints from here on is lost, as it was going to
   be, and the run goes on to its end and writes its files. Only a batch
   run does so, whose log is on without being asked for; in the other
   modes a line of the log is written as any other. */
static void
line_out_batch(const char *line)
{
    void (*was)(int) = signal(SIGPIPE, SIG_IGN);
    bool gone = FALSE;

    if (fflush(stdout) == EOF && errno == EPIPE)
        gone = TRUE;
    fputs(line, stdout);
    if (fflush(stdout) == EOF && errno == EPIPE)
        gone = TRUE;

    if (gone) {
        int fd = open("/dev/null", O_WRONLY);

        if (fd >= 0) {
            dup2(fd, fileno(stdout));
            close(fd);
            clearerr(stdout);
        }
    }
    if (was != SIG_ERR)
        signal(SIGPIPE, was);
}
#endif


/* The line goes out whole and at once: first what the standard output
   still holds, then the line by itself. In batch mode the standard output
   is a file or a pipe and is not written line by line; a program that
   reads it together with the standard error has to find the line where it
   belongs. A line without an item is not printed. */
static void
line_out(DSTRING *ds)
{
    size_t n = ds_get_length(ds);

    if (n == 0 || ds_get_buf(ds)[n - 1] == ' ')
        return;
    ds_cat_char(ds, '\n');
#ifdef BATCH_OUTLIVES_READER
    if (batch_run) {
        line_out_batch(ds_get_buf(ds));
        return;
    }
#endif
    fflush(stdout);
    fputs(ds_get_buf(ds), stdout);
    fflush(stdout);
}


/* A setting of an analysis: "name value", marked when the value is not
   written as the default is: "reltol 1e-04 (default 1e-03)". */
static void
item_set(DSTRING *ds, const char *name, const char *value, const char *def)
{
    char text[128];

    /* case-lint: neither - two values as this file writes them, no names */
    if (strcmp(value, def) == 0)
        snprintf(text, sizeof(text), "%s %s", name, value);
    else
        snprintf(text, sizeof(text), "%s %s (default %s)", name, value, def);
    item(ds, "%s", text);
}


/* ---- numbers */

/* A tolerance or a step: 1e-03, 2.5e-04, six digits at most. */
static char *
exp_text(char *buf, size_t size, double value)
{
    char *e, *p;

    snprintf(buf, size, "%.5e", value);
    e = strchr(buf, 'e');
    if (e) {
        for (p = e; p > buf && p[-1] == '0'; p--)
            ;
        if (p > buf && p[-1] == '.')
            p--;
        memmove(p, e, strlen(e) + 1);
    }
    return buf;
}


static char *
num_text(char *buf, size_t size, double value)
{
    snprintf(buf, size, "%g", value);
    return buf;
}


static const char *
method_word(int method)
{
    return method == GEAR ? "gear" : "trap";
}


/* Seconds of wall clock since the process started; negative: not known. */
static double
elapsed_seconds(void)
{
#ifdef SECONDS_ARE_ELAPSED
    return seconds();
#else
    return -1;
#endif
}


/* Seconds of processor time of the process, all its threads, user and
   system; negative: not known. */
static double
cpu_seconds(void)
{
#if defined(_WIN32)
    FILETIME created, ended, kernel, user;
    ULARGE_INTEGER k, u;

    if (!GetProcessTimes(GetCurrentProcess(), &created, &ended, &kernel, &user))
        return -1;
    k.LowPart = kernel.dwLowDateTime;
    k.HighPart = kernel.dwHighDateTime;
    u.LowPart = user.dwLowDateTime;
    u.HighPart = user.dwHighDateTime;
    return (double) (k.QuadPart + u.QuadPart) / 1e7;
#elif defined(HAVE_GETRUSAGE_CPUTIME)
    struct rusage ru;

    if (getrusage(RUSAGE_SELF, &ru) != 0)
        return -1;
    return (double) ru.ru_utime.tv_sec + (double) ru.ru_stime.tv_sec
        + ((double) ru.ru_utime.tv_usec + (double) ru.ru_stime.tv_usec) / 1e6;
#else
    return -1;
#endif
}


static void
item_times(DSTRING *ds, double elapsed, double cpu)
{
    if (elapsed >= 0)
        item(ds, "elapsed %.3f s", elapsed);
    if (cpu >= 0)
        item(ds, "cpu %.3f s", cpu);
}


/* ---- the machine */

/* The resolved path of the executable, to be freed; NULL: not known. */
static char *
executable(void)
{
#if defined(_WIN32)
    char buf[MAX_PATH];
    DWORD n = GetModuleFileNameA(NULL, buf, sizeof(buf));

    if (n > 0 && n < sizeof(buf))
        return copy(buf);
#elif defined(__APPLE__) && defined(__MACH__)
    char buf[PATH_MAX], resolved[PATH_MAX];
    uint32_t size = sizeof(buf);

    if (_NSGetExecutablePath(buf, &size) == 0 && realpath(buf, resolved))
        return copy(resolved);
#elif defined(HAVE_READLINK)
    /* Linux, and Cygwin */
    char buf[4096];
    ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);

    if (n > 0) {
        buf[n] = '\0';
        return copy(buf);
    }
#endif
    return NULL;
}


static void
item_host(DSTRING *ds)
{
#if defined(_WIN32)
    char buf[MAX_COMPUTERNAME_LENGTH + 1];
    DWORD size = sizeof(buf);

    if (GetComputerNameA(buf, &size) && *buf)
        item(ds, "host %s", buf);
#elif defined(HAVE_GETHOSTNAME)
    char buf[256];

    if (gethostname(buf, sizeof(buf) - 1) == 0) {
        buf[sizeof(buf) - 1] = '\0';
        if (*buf)
            item(ds, "host %s", buf);
    }
#else
    NG_IGNORE(ds);
#endif
}


static void
item_cpus(DSTRING *ds)
{
#if defined(_WIN32)
    SYSTEM_INFO info;

    GetSystemInfo(&info);
    if (info.dwNumberOfProcessors > 0)
        item(ds, "cpus %lu", (unsigned long) info.dwNumberOfProcessors);
#elif defined(_SC_NPROCESSORS_ONLN)
    long n = sysconf(_SC_NPROCESSORS_ONLN);

    if (n > 0)
        item(ds, "cpus %ld", n);
#else
    NG_IGNORE(ds);
#endif
}


/* The load averages of 1, 5 and 15 minutes. Windows has none. */
static void
item_load(DSTRING *ds)
{
#if defined(HAVE_GETLOADAVG) && !defined(_WIN32)
    double load[3];

    if (getloadavg(load, 3) == 3)
        item(ds, "load %.2f %.2f %.2f", load[0], load[1], load[2]);
#else
    NG_IGNORE(ds);
#endif
}


/* The memory that a program can still have: on Linux "MemAvailable",
   which counts what the kernel would give up of its caches, and which
   getAvailableMemorySize() ("MemFree") leaves out. */
static unsigned long long
memory_available(void)
{
#if defined(HAVE__PROC_MEMINFO)
    FILE *fp = fopen("/proc/meminfo", "r");
    char line[256];
    unsigned long long kb = 0;
    bool found = FALSE;

    if (fp) {
        while (!found && fgets(line, sizeof(line), fp))
            found = (sscanf(line, "MemAvailable: %llu", &kb) == 1);
        fclose(fp);
    }
    if (found)
        return kb * 1024;
#endif
    return getAvailableMemorySize();
}


/* The free space of the file system of a file, in bytes; negative: not
   known. */
static double
free_space(const char *name)
{
#if defined(_WIN32)
    ULARGE_INTEGER avail;
    char *dir = ngdirname(name);
    BOOL ok = GetDiskFreeSpaceExA(dir, &avail, NULL, NULL);

    tfree(dir);
    if (ok)
        return (double) avail.QuadPart;
#elif defined(HAVE_STATVFS) && defined(HAVE_SYS_STATVFS_H)
    struct statvfs vfs;

    if (statvfs(name, &vfs) == 0)
        return (double) vfs.f_bavail * (double) vfs.f_frsize;
#else
    NG_IGNORE(name);
#endif
    return -1;
}


/* ---- the end of the run */

/* The end line of an analysis that failed is printed now. */
void
runlog_release(void)
{
    if (held) {
        fflush(stdout);
        fputs(held, stdout);
        fflush(stdout);
        tfree(held);
    }
}


/* The last lines: the time and the peak memory of the run, and the
   rawfile. Called when the process ends. */
void
runlog_finish(void)
{
    DS_CREATE(ds, 200);
    unsigned long long peak;
    double cpu;

    /* not a child that was forked and has ended without a program */
    if (!started || !log_on() || (long) getpid() != started_pid) {
        ds_free(&ds);
        return;
    }

    runlog_release();

    line_start(&ds, PREFIX);
    item(&ds, "end run");
    cpu = cpu_seconds();
    item_times(&ds, elapsed_seconds(), cpu >= 0 ? cpu - cpu_before : -1);
    peak = getPeakRSS();
    if (peak > 0)
        item(&ds, "peak %.1f MB", (double) peak / MEGA);
    line_out(&ds);

    if (rawfile_name) {
        line_start(&ds, PREFIX);
        item(&ds, "rawfile %lld bytes", rawfile_size);
        if (rawfile_free >= 0)
            item(&ds, "free %.1f GB", rawfile_free / GIGA);
        item(&ds, "name %s", rawfile_name);
        line_out(&ds);
    }

    ds_free(&ds);
}


/* A rawfile has been written and closed. */
void
runlog_rawfile(const char *name)
{
    struct deck_file f;

    if (!log_on() || !name || !inp_stat_file(name, &f))
        return;

    tfree(rawfile_name);
    rawfile_name = copy(name);
    rawfile_size = f.size;
    rawfile_free = free_space(name);
}


/* ---- the start of the run */

/* Called first in main(), before the options are taken from argv. */
void
runlog_command_line(int argc, char **argv)
{
    DS_CREATE(ds, 200);
    double cpu = cpu_seconds();
    int i;

    if (cpu > 0)
        cpu_before = cpu;

    for (i = 0; i < argc; i++) {
        if (i > 0)
            ds_cat_char(&ds, ' ');
        ds_cat_str(&ds, argv[i]);
    }
    tfree(command_line);
    command_line = copy(ds_get_buf(&ds));
    ds_free(&ds);
}


/* Server mode (-s): the standard output is the rawfile, and no line of
   the log goes there, whatever the variable runlog says. */
void
runlog_server(void)
{
    server_run = TRUE;
}


/* A batch run: the log is on from here unless norunlog is set. Called
   when the init files have been read and before the deck is. */
void
runlog_batch(void)
{
    batch_run = TRUE;
    runlog_start();
}


/* The start of the log, once in the life of the process and five lines at
   most. In the modes that are not batch mode it is printed when the first
   circuit is loaded or the first analysis starts with the log on. */
void
runlog_start(void)
{
    const struct build_feature *f;
    DS_CREATE(ds, 300);
    char buf[1025];
    char *s;
    unsigned long long mem;
    time_t t;
    double elapsed;
#ifdef HAVE_LOCALTIME
    struct tm *tm;
#endif

    if (started || !log_on()) {
        ds_free(&ds);
        return;
    }
    started = TRUE;
    started_pid = (long) getpid();

    /* the simulator */
    line_start(&ds, PREFIX);
    item(&ds, "version %s-%s", ft_sim->simulator, ft_sim->version);
    snprintf(buf, sizeof(buf), "%s", Spice_Build_Date);
    for (s = buf + strlen(buf); s > buf && isspace_c(s[-1]); s--)
        s[-1] = '\0';
    if (*buf)
        item(&ds, "built %s", buf);
    /* what was compiled in: the words of the table of features.c */
    buf[0] = '\0';
    for (f = build_features; f->name; f++)
        if (f->present && f->label)
            snprintf(buf + strlen(buf), sizeof(buf) - strlen(buf),
                     " %s", f->label);
    if (*buf)
        item(&ds, "features%s", buf);
    line_out(&ds);

    line_start(&ds, PREFIX);
    s = executable();
    if (s) {
        item(&ds, "exe %s", s);
        tfree(s);
    }
    line_out(&ds);

    /* the machine */
    line_start(&ds, PREFIX);
    item_host(&ds);
    item_cpus(&ds);
    item_load(&ds);
    mem = getMemorySize();
    if (mem > 0)
        item(&ds, "memory %.1f GB", (double) mem / GIGA);
    mem = memory_available();
    if (mem > 0)
        item(&ds, "available %.1f GB", (double) mem / GIGA);
    line_out(&ds);

    /* the run: when the process started, not when this is printed */
    line_start(&ds, PREFIX);
    t = time(NULL);
    elapsed = elapsed_seconds();
    if (elapsed > 0)
        t -= (time_t) (elapsed + 0.5);
#ifdef HAVE_LOCALTIME
    tm = localtime(&t);
    if (tm && strftime(buf, sizeof(buf), "%Y-%m-%d %H:%M:%S", tm) > 0)
        item(&ds, "start %s", buf);
#endif
    item(&ds, "pid %ld", started_pid);
#ifdef HAVE_GETCWD
    if (getcwd(buf, sizeof(buf)))
        item(&ds, "cwd %s", buf);
#endif
    line_out(&ds);

    line_start(&ds, PREFIX);
    if (command_line)
        item(&ds, "cmd %s", command_line);
    line_out(&ds);

    ds_free(&ds);

#ifndef SHARED_MODULE
    /* The library does not end the process; its 'quit' prints the end. */
    atexit(runlog_finish);
#endif
}


/* ---- an analysis */

/* The settings that were last printed for each kind of analysis of a
   circuit. An analysis in a loop has the settings of the turn before it,
   and prints them once. */
#define KINDS 16
static struct {
    char name[sizeof(now.name)];
    char *text;
} shown[KINDS];
static CKTcircuit *shown_ckt = NULL;    /* compared, never looked into */


/* Are these settings other than those last printed for this kind of
   analysis? They are remembered if so. */
static bool
settings_differ(CKTcircuit *ckt, const char *name, const char *text)
{
    int i;

    if (ckt != shown_ckt) {
        for (i = 0; i < KINDS; i++)
            tfree(shown[i].text);
        shown_ckt = ckt;
    }

    for (i = 0; i < KINDS && shown[i].text; i++)
        /* case-lint: neither - the name of an analysis as this file wrote it */
        if (strcmp(shown[i].name, name) == 0)
            break;
    if (i == KINDS)
        return TRUE;        /* more kinds than there are: printed each time */

    /* case-lint: neither - two lines as this file writes them, no names */
    if (shown[i].text && strcmp(shown[i].text, text) == 0)
        return FALSE;

    tfree(shown[i].text);
    shown[i].text = copy(text);
    snprintf(shown[i].name, sizeof(shown[i].name), "%s", name);
    return TRUE;
}


/* An analysis is about to run: the values it is run with, read from the
   circuit, where CKTdoJob() has put the options, the preset of the option
   accuracy and the TRTOL of a circuit with a code model. One line, and for
   a transient a second with its five items more, and a third when it has
   a schedule of the temperature, read from its job. Nothing when they are
   the settings that were last printed for an analysis of this kind. */
void
runlog_begin(CKTcircuit *ckt, const char *analysis, bool tran)
{
    DS_CREATE(ds, 300);
    DS_CREATE(more, 200);
    DS_CREATE(sched, 100);
    DS_CREATE(both, 500);
    char value[32], def[32];
    TSKtask *task = NULL;
    int threads = 1, def_threads = 1;
    const char *solver = "sparse", *def_solver = "sparse";
    size_t i;

    now.open = FALSE;
    runlog_start();
    /* the defaults: a task as it is made when no option is given */
    if (!started || !log_on() ||
            CKTnewTask(ckt, &task, "runlog", NULL) != OK) {
        ds_free(&ds);
        ds_free(&more);
        ds_free(&sched);
        ds_free(&both);
        return;
    }

    /* the end of the analysis before this one, if it failed */
    runlog_release();

    for (i = 0; analysis[i] && i < sizeof(now.name) - 1; i++)
        now.name[i] = tolower_c(analysis[i]);
    now.name[i] = '\0';
    now.tran = tran;
    now.iterations = ckt->CKTstat->STATnumIter;
    now.accepted = ckt->CKTstat->STATaccepted;
    now.rejected = ckt->CKTstat->STATrejected;
    now.elapsed = elapsed_seconds();
    now.cpu = cpu_seconds();
    now.open = TRUE;

#ifdef KLU
    if (ckt->CKTkluMODE)
        solver = "klu";
    if (task->TSKkluMODE)
        def_solver = "klu";
#endif
#ifdef USE_OMP
    /* what CKTsetup() has asked OpenMP for, and what it asks for when the
       variable num_threads is not set */
    threads = omp_get_max_threads();
    def_threads = 2;
#endif

    line_start(&ds, PREFIX);
    item(&ds, "begin %s", now.name);
    item_set(&ds, "temp",
        num_text(value, sizeof(value), ckt->CKTtemp - CONSTCtoK),
        num_text(def, sizeof(def), task->TSKtemp - CONSTCtoK));
    item_set(&ds, "tnom",
        num_text(value, sizeof(value), ckt->CKTnomTemp - CONSTCtoK),
        num_text(def, sizeof(def), task->TSKnomTemp - CONSTCtoK));
    item_set(&ds, "reltol",
        exp_text(value, sizeof(value), ckt->CKTreltol),
        exp_text(def, sizeof(def), task->TSKreltol));
    item_set(&ds, "abstol",
        exp_text(value, sizeof(value), ckt->CKTabstol),
        exp_text(def, sizeof(def), task->TSKabstol));
    item_set(&ds, "vntol",
        exp_text(value, sizeof(value), ckt->CKTvoltTol),
        exp_text(def, sizeof(def), task->TSKvoltTol));
    item_set(&ds, "gmin",
        exp_text(value, sizeof(value), ckt->CKTgmin),
        exp_text(def, sizeof(def), task->TSKgmin));
    item_set(&ds, "solver", solver, def_solver);
    item_set(&ds, "threads",
        num_text(value, sizeof(value), threads),
        num_text(def, sizeof(def), def_threads));

    /* what every analysis has is one line; what a transient has beside
       is a second one, which begins with "+" */
    if (tran) {
        line_start(&more, PREFIX "+ ");
        item_set(&more, "accuracy", CKTaccuracyWord(ckt->CKTaccuracy),
            CKTaccuracyWord(task->TSKaccuracy));
        item_set(&more, "method", method_word(ckt->CKTintegrateMethod),
            method_word(task->TSKintegrateMethod));
        item_set(&more, "trtol",
            num_text(value, sizeof(value), ckt->CKTtrtol),
            num_text(def, sizeof(def), task->TSKtrtol));
        item_set(&more, "chgtol",
            exp_text(value, sizeof(value), ckt->CKTchgtol),
            exp_text(def, sizeof(def), task->TSKchgtol));
        /* the largest step is worked out for each transient: no default */
        exp_text(value, sizeof(value), ckt->CKTmaxStep);
        item_set(&more, "maxstep", value, value);
    }

    /* The temperature of the first line is the one the analysis starts
       with. A transient with a schedule changes it: a third line has the
       number of pairs, the lowest and the highest temperature of the
       pairs, and the step if the temperature follows the line between
       them. The job of a transient is a TRANan. */
    if (tran && ckt->CKTcurJob &&
            ((TRANan *) ckt->CKTcurJob)->TRANtempPairs > 0) {
        TRANan *job = (TRANan *) ckt->CKTcurJob;
        double low = job->TRANtempVec[1], high = low;
        int k;

        for (k = 1; k < job->TRANtempPairs; k++) {
            low = MIN(low, job->TRANtempVec[2 * k + 1]);
            high = MAX(high, job->TRANtempVec[2 * k + 1]);
        }
        line_start(&sched, PREFIX "+ ");
        item(&sched, "schedule temp");
        item(&sched, "pairs %d", job->TRANtempPairs);
        item(&sched, "lowest %s", num_text(value, sizeof(value), low));
        item(&sched, "highest %s", num_text(value, sizeof(value), high));
        if (job->TRANtempStep > 0)
            item(&sched, "step %s",
                exp_text(value, sizeof(value), job->TRANtempStep));
    }

    /* all lines or none: they are the settings of one analysis */
    ds_cat_str(&both, ds_get_buf(&ds));
    ds_cat_char(&both, '\n');
    ds_cat_str(&both, ds_get_buf(&more));
    ds_cat_char(&both, '\n');
    ds_cat_str(&both, ds_get_buf(&sched));
    if (settings_differ(ckt, now.name, ds_get_buf(&both))) {
        line_out(&ds);
        if (tran)
            line_out(&more);
        line_out(&sched);
    }

    tfree(task);
    ds_free(&ds);
    ds_free(&more);
    ds_free(&sched);
    ds_free(&both);
}


/* The analysis has returned: what it counted and what it took. The
   counters of the circuit run on from one analysis to the next, so the
   line has what was added since runlog_begin(). A transient has its time
   points, every analysis its Newton iterations and its times. The line of
   an analysis that failed is held until runlog_release().

   A transient with a list of times, infotimes=[...], that has made its
   second plot (doc/claude/specs/tran-infotimes.md) has a line of its own
   directly before that one, read from its job: the times of the list
   that the run has reached, of those that the list has; the vectors of
   the plot; the instances whose values are among them; and the name by
   which 'setplot' takes the plot, where it is in memory. A run that is
   stopped has the line with what it has reached, and again when it has
   been resumed and returns. The line is held with the end line. */
void
runlog_end(CKTcircuit *ckt, int error)
{
    DS_CREATE(ds, 200);
    DS_CREATE(info, 100);
    double elapsed, cpu;

    if (!now.open) {
        ds_free(&ds);
        ds_free(&info);
        return;
    }
    now.open = FALSE;

    elapsed = elapsed_seconds();
    cpu = cpu_seconds();

    /* the job of a transient is a TRANan */
    if (now.tran && ckt->CKTcurJob &&
            ((TRANan *) ckt->CKTcurJob)->TRANinfoCount > 0 &&
            ((TRANan *) ckt->CKTcurJob)->TRANinfoVecs > 0) {
        TRANan *job = (TRANan *) ckt->CKTcurJob;

        line_start(&info, PREFIX);
        item(&info, "infotimes %d of %d times", job->TRANinfoNext,
            job->TRANinfoCount);
        item(&info, "vectors %d", job->TRANinfoVecs);
        item(&info, "devices %d", job->TRANinfoInsts);
        if (job->TRANinfoName[0])
            item(&info, "plot %s", job->TRANinfoName);
    }

    line_start(&ds, PREFIX);
    item(&ds, "end %s", now.name);
    if (now.tran) {
        item(&ds, "accepted %d", ckt->CKTstat->STATaccepted - now.accepted);
        item(&ds, "rejected %d", ckt->CKTstat->STATrejected - now.rejected);
    }
    item(&ds, "iterations %d", ckt->CKTstat->STATnumIter - now.iterations);
    item_times(&ds,
        (elapsed >= 0 && now.elapsed >= 0) ? elapsed - now.elapsed : -1,
        (cpu >= 0 && now.cpu >= 0) ? cpu - now.cpu : -1);

    if (error) {
        ds_cat_char(&ds, '\n');
        tfree(held);
        if (ds_get_length(&info) > 0)
            held = tprintf("%s\n%s", ds_get_buf(&info), ds_get_buf(&ds));
        else
            held = copy(ds_get_buf(&ds));
    }
    else {
        line_out(&info);
        line_out(&ds);
    }

    ds_free(&ds);
    ds_free(&info);
}
