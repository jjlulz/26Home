#pragma once

// H26GuardCore — pure C/POSIX crash-loop detector. No Objective-C, so it can be
// unit-tested off-device (see tests/guard_test.c).
//
// Model:
//   * At tweak load ("begin") we write launching=1.
//   * If SpringBoard survives the stability window, we write launching=0 and
//     reset strikes ("mark stable").
//   * If at the next load launching is still 1, the previous SpringBoard died
//     (or was killed) before becoming stable => one strike.
//   * Reaching `maxStrikes` => TRIPPED: the caller must NOT install hooks.
//     The counter is reset so the user can re-enable and try again.
//
// State file (text, one line):  "v1 launching=<0|1> strikes=<n> t=<epoch>\n"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>

typedef struct {
    int launching;
    int strikes;
    long stamp;
} H26GuardState;

typedef enum {
    H26GuardRun = 0,      // safe to install hooks
    H26GuardTripped = 1   // crash loop detected: do NOT install hooks
} H26GuardVerdict;

// Returns 0 on success; on any failure/corruption the state is zeroed and -1 is returned.
static inline int h26g_read(const char *path, H26GuardState *out) {
    out->launching = 0;
    out->strikes = 0;
    out->stamp = 0;
    FILE *f = fopen(path, "r");
    if (!f) return -1;
    char line[128];
    int ok = 0;
    if (fgets(line, sizeof(line), f)) {
        int l = 0, s = 0;
        long t = 0;
        if (sscanf(line, "v1 launching=%d strikes=%d t=%ld", &l, &s, &t) == 3) {
            if ((l == 0 || l == 1) && s >= 0 && s < 1000) {
                out->launching = l;
                out->strikes = s;
                out->stamp = t;
                ok = 1;
            }
        }
    }
    fclose(f);
    return ok ? 0 : -1;
}

// Atomic write (temp file + rename) so a crash mid-write cannot corrupt the state.
static inline int h26g_write(const char *path, const H26GuardState *s) {
    char tmp[1024];
    if (snprintf(tmp, sizeof(tmp), "%s.tmp", path) >= (int)sizeof(tmp)) return -1;
    FILE *f = fopen(tmp, "w");
    if (!f) return -1;
    int n = fprintf(f, "v1 launching=%d strikes=%d t=%ld\n", s->launching, s->strikes, s->stamp);
    int rc = fclose(f);
    if (n < 0 || rc != 0) {
        unlink(tmp);
        return -1;
    }
    if (rename(tmp, path) != 0) {
        unlink(tmp);
        return -1;
    }
    return 0;
}

// Call once at load, before installing any hook.
//   maxStrikes : strikes needed to trip (>= 1)
//   now        : current epoch seconds
//   staleSecs  : a leftover launching=1 older than this is NOT counted (e.g. the
//                device lost power long ago) — it is not evidence of a crash loop.
static inline H26GuardVerdict h26g_begin(const char *path, int maxStrikes, long now, long staleSecs) {
    H26GuardState st;
    h26g_read(path, &st);

    if (st.launching == 1) {
        if (st.stamp > 0 && (now - st.stamp) > staleSecs) {
            st.strikes = 0;
        } else {
            st.strikes += 1;
        }
    }

    if (maxStrikes < 1) maxStrikes = 1;
    if (st.strikes >= maxStrikes) {
        st.launching = 0;
        st.strikes = 0;
        st.stamp = now;
        h26g_write(path, &st);
        return H26GuardTripped;
    }

    st.launching = 1;
    st.stamp = now;
    // If we cannot persist the marker we cannot detect a loop; still run (fail-open),
    // because refusing to run when the disk is read-only would disable the tweak forever.
    h26g_write(path, &st);
    return H26GuardRun;
}

// Call after SpringBoard has stayed alive for the stability window.
static inline void h26g_mark_stable(const char *path, long now) {
    H26GuardState st;
    h26g_read(path, &st);
    st.launching = 0;
    st.strikes = 0;
    st.stamp = now;
    h26g_write(path, &st);
}
