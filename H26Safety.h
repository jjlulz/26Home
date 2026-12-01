#pragma once
#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Call first thing in the SpringBoard %ctor. Returns NO if hooks must NOT be installed
/// (kill-switch file present, or a SpringBoard crash loop was detected).
/// On YES it also schedules the "survived N seconds" stability mark.
BOOL H26SafetyShouldInstallHooks(void);

/// YES while hooks may do work. Becomes NO for the rest of the session after too many
/// caught exceptions (hooks then just call %orig).
BOOL H26HooksActive(void);

/// Record an exception swallowed by a hook wrapper. After a burst the tweak self-disables.
void H26NoteException(NSException *e, const char *where);

#ifdef __cplusplus
}
#endif

/// Wrap risky hook bodies. Usage:  H26_GUARDED({ ...work... });
#define H26_GUARDED(...) \
    do { if (H26HooksActive()) { @try { __VA_ARGS__ } @catch (NSException *_h26e) { H26NoteException(_h26e, __func__); } } } while (0)
