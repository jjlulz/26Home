#import "H26Safety.h"
#import "H26GuardCore.h"
#import <stdatomic.h>
#import <sys/stat.h>
#import <CoreFoundation/CoreFoundation.h>

#define H26_GUARD_FILE   "/var/mobile/Library/Preferences/ngkhoi.26home.guard"
#define H26_KILL_FILE    "/var/mobile/Library/26Home/DISABLE"
#define H26_MAX_STRIKES  2      // abnormal early exits tolerated before disabling
#define H26_STABLE_SECS  20     // SpringBoard must live this long to count as a good launch
#define H26_STALE_SECS   600
#define H26_EXC_LIMIT    8      // caught exceptions per session before self-disable

static atomic_int s_exceptionCount = 0;
static volatile BOOL s_panic = NO;

static void H26PersistDisabled(const char *reason) {
    CFStringRef domain = CFSTR("com.ngkhoi.26home");
    CFPreferencesSetAppValue(CFSTR("ngkhoi.26home.enabled"), kCFBooleanFalse, domain);
    CFStringRef r = CFStringCreateWithCString(NULL, reason, kCFStringEncodingUTF8);
    if (r) {
        CFPreferencesSetAppValue(CFSTR("ngkhoi.26home.guardTripped"), r, domain);
        CFRelease(r);
    }
    CFPreferencesAppSynchronize(domain);
}

BOOL H26SafetyShouldInstallHooks(void) {
    struct stat sb;
    if (stat(H26_KILL_FILE, &sb) == 0) {
        NSLog(@"[26Home] kill-switch file present (%s): not installing hooks", H26_KILL_FILE);
        return NO;
    }

    H26GuardVerdict v = h26g_begin(H26_GUARD_FILE, H26_MAX_STRIKES, (long)time(NULL), H26_STALE_SECS);
    if (v == H26GuardTripped) {
        NSLog(@"[26Home] SpringBoard failed to reach a stable state %d times in a row: disabling 26Home.", H26_MAX_STRIKES);
        H26PersistDisabled("crashloop");
        return NO;
    }

    // Independent of any hook: if the main queue is still running N seconds from now,
    // this launch was good.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)H26_STABLE_SECS * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        if (!s_panic) h26g_mark_stable(H26_GUARD_FILE, (long)time(NULL));
    });
    return YES;
}

BOOL H26HooksActive(void) {
    return !s_panic;
}

void H26NoteException(NSException *e, const char *where) {
    int n = atomic_fetch_add(&s_exceptionCount, 1) + 1;
    if (n <= 3) {
        NSLog(@"[26Home] swallowed %@ in %s: %@", e.name, where ? where : "?", e.reason);
    }
    if (n >= H26_EXC_LIMIT && !s_panic) {
        s_panic = YES;
        NSLog(@"[26Home] too many exceptions (%d): hooks disabled for this session", n);
        H26PersistDisabled("exceptions");
    }
}
