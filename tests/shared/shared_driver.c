/*
 * shared_driver.c -- a caller of libngspice that plays a script.
 *
 * 'make check' builds it in a tree that was configured --with-ngshared and
 * runs it through tests/bin/check_shared.sh, once for every script of this
 * directory. README says what each script asserts.
 *
 * Usage:   shared_driver [-e] [-n N] script
 *
 * The script is read line by line. An empty line and a line that starts
 * with '#' are skipped. A line that starts with '!' is for the driver:
 *
 *   !repeat N        the lines up to the next "!end" are played N times
 *   !end
 *   !reset           ngSpice_Reset(), then ngSpice_Init(): a library that
 *                    was reset takes no command until it is initialized
 *                    again
 *   !bg COMMAND      send "bg_COMMAND" and wait until the background thread
 *                    of the library has started and has ended
 *   !watch TEXT      from here on, count the lines the library prints that
 *                    contain TEXT
 *
 * and these lines are the checks:
 *
 *   !vec TAG NAME    read the vector NAME with ngGet_Vec_Info() and print
 *                    its length, its first and its last value and a hash of
 *                    its bytes. The first reading with a TAG and a NAME is
 *                    kept. Every later one has to be the same numbers, bit
 *                    for bit, and an analysis has to have begun a plot
 *                    since the reading before it: the numbers of a run that
 *                    did not happen are not those of the run before.
 *   !novec NAME      the vector NAME is not there
 *   !lines N TEXT    the library has printed N lines with TEXT since the
 *                    "!watch TEXT", or since the last "!lines" for TEXT
 *   !fails CHECK     CHECK, one of the three lines above, does not hold.
 *                    For the script that tests the driver.
 *
 * Every other line is sent with ngSpice_Command().
 *
 * -e echoes all that the library prints; without it only the lines with
 * "rror" or "arning" are shown. -n N plays the lines of every "!repeat" N
 * times, whatever its line says: two valgrind logs of different N show
 * what grows with a cycle (tests/tools/README).
 *
 * Exit status: 0 if every check held, 1 if one did not, 2 for a usage error
 * and for a line of the script that cannot be read, 3 if the library could
 * not be initialized or asked to be unloaded, 4 if a run of the background
 * thread did not end within BG_WAIT seconds.
 *
 * The library reads the file .spiceinit of the current directory and, if
 * there is none, the one in the home directory of the account. It asks
 * getpwuid() for that directory, not HOME, and where there is a pwd.h
 * ngSpice_nospiceinit() does not keep it from the file. So the driver does
 * not start in a directory without a .spiceinit: what it finds must not
 * hang on the account it runs under.
 */

#define _GNU_SOURCE
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "ngspice/sharedspice.h"

#define MAX_LINES 4096
#define MAX_WATCH 16
#define MAX_SAVED 256

/* how long a run of the background thread may take, in seconds */
#define BG_WAIT 120

static char *lines[MAX_LINES];
static int num_lines = 0;

static char *watch[MAX_WATCH];
static int watch_count[MAX_WATCH];
static int num_watch = 0;

/* the first reading of a vector, and the number of plots that had been
 * begun when it was last read */
typedef struct Saved {
    char *key;
    int length;
    size_t bytes;
    double *data;
    int plots;
} Saved;
static Saved saved[MAX_SAVED];
static int num_saved = 0;

static bool echo_all = false;
static pthread_mutex_t out_mutex = PTHREAD_MUTEX_INITIALIZER;

/* written by the callbacks, which may run in the background thread */
static volatile int bg_started = 0;
static volatile int bg_ended = 0;
static volatile int exit_asked = 0;
static volatile int plots_begun = 0;

static int checks = 0;
static int failures = 0;

static int cb_char(char *text, int id, void *user)
{
    (void) id;
    (void) user;
    pthread_mutex_lock(&out_mutex);
    for (int i = 0; i < num_watch; i++)
        if (strstr(text, watch[i]))
            watch_count[i]++;
    if (echo_all || strstr(text, "rror") || strstr(text, "arning"))
        printf("    NG| %s\n", text);
    pthread_mutex_unlock(&out_mutex);
    return 0;
}

static int cb_exit(int status, NG_BOOL immediate, NG_BOOL on_quit, int id,
        void *user)
{
    (void) id;
    (void) user;
    pthread_mutex_lock(&out_mutex);
    printf("    ControlledExit: status %d, immediate %d, on quit %d\n",
            status, (int) immediate, (int) on_quit);
    pthread_mutex_unlock(&out_mutex);
    if (!on_quit)
        exit_asked = 1;
    return 0;
}

/* The library calls this when an analysis has made the vectors of its
 * plot, before the first point. */
static int cb_plot(pvecinfoall info, int id, void *user)
{
    (void) info;
    (void) id;
    (void) user;
    plots_begun++;
    return 0;
}

static int cb_bg(NG_BOOL not_running, int id, void *user)
{
    (void) id;
    (void) user;
    if (not_running)
        bg_ended++;
    else
        bg_started++;
    return 0;
}

static void init_library(void)
{
    int rc = ngSpice_Init(cb_char, NULL, cb_exit, NULL, cb_plot, cb_bg, NULL);
    if (rc != 0) {
        printf("RESULT: ngSpice_Init returned %d\n", rc);
        exit(3);
    }
}

static void check_exit(const char *text)
{
    if (exit_asked) {
        printf("RESULT: the library asked to be unloaded during \"%s\"\n",
                text);
        fflush(stdout);
        _exit(3);
    }
}

static void bad_line(const char *line)
{
    printf("RESULT: the script has a line that cannot be read: %s\n", line);
    exit(2);
}

static void command(const char *text)
{
    char buf[2048];
    snprintf(buf, sizeof buf, "%s", text);
    int rc = ngSpice_Command(buf);
    if (rc != 0)
        printf("    ngSpice_Command(\"%s\") returned %d\n", text, rc);
    check_exit(text);
}

/* Send a command to the background thread of the library and wait for it
 * to end. ngSpice_running() is false until the thread has started, so the
 * start is taken from the BGThreadRunning callback first. */
static void command_bg(const char *text)
{
    char buf[2048];
    int started = bg_started;
    int waited = 0;

    snprintf(buf, sizeof buf, "bg_%s", text);
    int rc = ngSpice_Command(buf);
    if (rc != 0)
        printf("    ngSpice_Command(\"%s\") returned %d\n", buf, rc);
    while (bg_started == started && waited < 20000) {
        usleep(500);
        waited++;
    }
    if (bg_started == started)
        printf("    the background thread did not report its start\n");

    waited = 0;
    while (ngSpice_running() && waited < 2000 * BG_WAIT) {
        usleep(500);
        waited++;
    }
    if (ngSpice_running()) {
        printf("RESULT: the background thread is still running %d seconds "
                "after \"%s\"\n", BG_WAIT, buf);
        fflush(stdout);
        _exit(4);
    }
    /* the callback that reports the end runs just behind the flag */
    waited = 0;
    while (bg_ended < bg_started && waited < 20000) {
        usleep(500);
        waited++;
    }
    check_exit(buf);
}

static uint64_t hash_bytes(const void *p, size_t n)
{
    const unsigned char *c = p;
    uint64_t h = 1469598103934665603ull;
    for (size_t i = 0; i < n; i++) {
        h ^= c[i];
        h *= 1099511628211ull;
    }
    return h;
}

/* The checks. Each prints what it found and returns whether it held. */

static bool check_vec(const char *args)
{
    char tag[128], name[128];
    char buf[256];
    char key[512];
    bool held = true;

    if (sscanf(args, "%127s %127s", tag, name) != 2)
        bad_line(args);
    snprintf(buf, sizeof buf, "%s", name);
    snprintf(key, sizeof key, "%s %s", tag, name);
    pvector_info v = ngGet_Vec_Info(buf);
    if (!v || v->v_length <= 0 || (!v->v_realdata && !v->v_compdata)) {
        printf("  %s: the vector is not there\n", key);
        return false;
    }
    bool is_complex = v->v_realdata == NULL;
    int n = v->v_length;
    size_t width = is_complex ? 2 : 1;
    size_t bytes = (size_t) n * width * sizeof(double);
    double *data = malloc(bytes);
    if (is_complex) {
        for (int k = 0; k < n; k++) {
            data[2 * k] = v->v_compdata[k].cx_real;
            data[2 * k + 1] = v->v_compdata[k].cx_imag;
        }
    } else {
        memcpy(data, v->v_realdata, bytes);
    }
    printf("  %-22s n=%-6d first=% .17g last=% .17g hash=%016llx\n", key, n,
            data[0], data[(size_t) n * width - 1],
            (unsigned long long) hash_bytes(data, bytes));

    for (int i = 0; i < num_saved; i++) {
        if (strcmp(saved[i].key, key) == 0) {
            if (saved[i].plots == plots_begun) {
                printf("  %s: no analysis has begun a plot since the "
                        "reading before, these are the numbers of an "
                        "earlier run\n", key);
                held = false;
            }
            saved[i].plots = plots_begun;
            if (saved[i].bytes != bytes) {
                printf("  %s: differs, the first reading had %d values\n",
                        key, saved[i].length);
                held = false;
            } else if (memcmp(saved[i].data, data, bytes) != 0) {
                size_t k = 0;
                while (memcmp(&saved[i].data[k], &data[k], sizeof(double)) == 0)
                    k++;
                printf("  %s: differs at value %zu: % .17g, the first "
                        "reading had % .17g\n", key, k / width, data[k],
                        saved[i].data[k]);
                held = false;
            }
            free(data);
            return held;
        }
    }
    if (num_saved == MAX_SAVED) {
        printf("RESULT: the script reads more than %d vectors\n", MAX_SAVED);
        exit(2);
    }
    saved[num_saved].key = strdup(key);
    saved[num_saved].length = n;
    saved[num_saved].bytes = bytes;
    saved[num_saved].data = data;
    saved[num_saved].plots = plots_begun;
    num_saved++;
    return true;
}

static bool check_novec(const char *name)
{
    char buf[256];
    snprintf(buf, sizeof buf, "%s", name);
    pvector_info v = ngGet_Vec_Info(buf);
    if (v && v->v_length > 0) {
        printf("  the vector %s is there, with %d values\n", name,
                v->v_length);
        return false;
    }
    printf("  the vector %s is not there\n", name);
    return true;
}

static bool check_lines(const char *args)
{
    char *text;
    long want = strtol(args, &text, 10);

    if (text == args || *text != ' ')
        bad_line(args);
    text++;
    for (int i = 0; i < num_watch; i++) {
        if (strcmp(watch[i], text) == 0) {
            pthread_mutex_lock(&out_mutex);
            int found = watch_count[i];
            watch_count[i] = 0;
            pthread_mutex_unlock(&out_mutex);
            printf("  %d line(s) with \"%s\"\n", found, text);
            return found == want;
        }
    }
    printf("RESULT: the script has no \"!watch %s\"\n", text);
    exit(2);
}

/* Whether the check of a line held: 1 or 0, and -1 if the line is no
 * check. */
static int check(const char *line)
{
    if (strncmp(line, "!vec ", 5) == 0)
        return check_vec(line + 5);
    if (strncmp(line, "!novec ", 7) == 0)
        return check_novec(line + 7);
    if (strncmp(line, "!lines ", 7) == 0)
        return check_lines(line + 7);
    return -1;
}

static void play(const char *line)
{
    if (line[0] != '!') {
        command(line);
        return;
    }

    int held = check(line);
    if (held >= 0) {
        checks++;
        if (!held) {
            printf("  FAILED: %s\n", line);
            failures++;
        }
        return;
    }

    if (strncmp(line, "!fails ", 7) == 0) {
        held = check(line + 7);
        if (held < 0)
            bad_line(line);
        checks++;
        if (held) {
            printf("  FAILED: %s: the check held\n", line);
            failures++;
        } else {
            printf("  that check does not hold, as the script says\n");
        }
    } else if (strcmp(line, "!reset") == 0) {
        int rc = ngSpice_Reset();
        if (rc != 0)
            printf("    ngSpice_Reset returned %d\n", rc);
        init_library();
    } else if (strncmp(line, "!bg ", 4) == 0) {
        command_bg(line + 4);
    } else if (strncmp(line, "!watch ", 7) == 0) {
        if (num_watch == MAX_WATCH) {
            printf("RESULT: the script has more than %d \"!watch\"\n",
                    MAX_WATCH);
            exit(2);
        }
        pthread_mutex_lock(&out_mutex);
        watch[num_watch] = strdup(line + 7);
        watch_count[num_watch] = 0;
        num_watch++;
        pthread_mutex_unlock(&out_mutex);
    } else {
        bad_line(line);
    }
}

int main(int argc, char **argv)
{
    int every_repeat = 0;
    int opt;

    while ((opt = getopt(argc, argv, "en:")) != -1) {
        switch (opt) {
        case 'e':
            echo_all = true;
            break;
        case 'n':
            every_repeat = atoi(optarg);
            break;
        default:
            every_repeat = -1;
        }
    }
    if (optind + 1 != argc || every_repeat < 0) {
        fprintf(stderr, "usage: shared_driver [-e] [-n N] script\n");
        return 2;
    }
    const char *script = argv[optind];

    if (access(".spiceinit", F_OK) != 0) {
        fprintf(stderr, "shared_driver: there is no .spiceinit in the "
                "current directory; the library would read the one of the "
                "account.\n");
        return 2;
    }

    FILE *f = fopen(script, "r");
    if (!f) {
        perror(script);
        return 2;
    }
    char buf[2048];
    while (fgets(buf, sizeof buf, f)) {
        buf[strcspn(buf, "\r\n")] = '\0';
        if (buf[0] == '\0' || buf[0] == '#')
            continue;
        if (num_lines == MAX_LINES) {
            fprintf(stderr, "shared_driver: the script has more than %d "
                    "lines\n", MAX_LINES);
            return 2;
        }
        lines[num_lines++] = strdup(buf);
    }
    fclose(f);

    setvbuf(stdout, NULL, _IOLBF, 0);
    printf("shared_driver: %s\n", script);
    init_library();

    for (int i = 0; i < num_lines; i++) {
        if (strncmp(lines[i], "!repeat ", 8) == 0) {
            int n = every_repeat > 0 ? every_repeat : atoi(lines[i] + 8);
            int end = i + 1;
            while (end < num_lines && strcmp(lines[end], "!end") != 0)
                end++;
            if (end == num_lines) {
                printf("RESULT: the script has a \"!repeat\" without "
                        "\"!end\"\n");
                return 2;
            }
            for (int round = 1; round <= n; round++) {
                printf(" round %d of %d\n", round, n);
                for (int k = i + 1; k < end; k++)
                    play(lines[k]);
            }
            i = end;
        } else {
            play(lines[i]);
        }
    }

    for (int i = 0; i < num_saved; i++) {
        free(saved[i].key);
        free(saved[i].data);
    }
    for (int i = 0; i < num_lines; i++)
        free(lines[i]);
    for (int i = 0; i < num_watch; i++)
        free(watch[i]);

    if (failures > 0) {
        printf("RESULT: %d of %d checks FAILED\n", failures, checks);
        return 1;
    }
    printf("RESULT: all %d checks held\n", checks);
    return 0;
}
