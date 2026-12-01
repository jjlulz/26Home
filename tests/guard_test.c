#include "../H26GuardCore.h"
#include <assert.h>
#define P "/tmp/h26_guard_test"
int main(void){
    unlink(P);
    long t=1000;
    // 1st launch: clean -> RUN
    assert(h26g_begin(P,2,t,600)==H26GuardRun);
    // crash (no mark_stable). 2nd launch: strike 1 -> RUN
    assert(h26g_begin(P,2,t+30,600)==H26GuardRun);
    // crash again. 3rd launch: strike 2 -> TRIPPED
    assert(h26g_begin(P,2,t+60,600)==H26GuardTripped);
    // after trip state reset: next launch runs
    assert(h26g_begin(P,2,t+90,600)==H26GuardRun);
    // survives -> stable resets
    h26g_mark_stable(P,t+120);
    assert(h26g_begin(P,2,t+200,600)==H26GuardRun);
    h26g_mark_stable(P,t+230);
    // stale leftover (device died hours ago) not counted
    assert(h26g_begin(P,2,t+300,600)==H26GuardRun);      // leaves launching=1
    assert(h26g_begin(P,2,t+300+7200,600)==H26GuardRun); // stale -> strikes reset, no strike
    assert(h26g_begin(P,2,t+300+7230,600)==H26GuardRun); // strike 1 only
    // corrupt file -> fail open
    FILE*f=fopen(P,"w"); fputs("garbage",f); fclose(f);
    assert(h26g_begin(P,2,t+9000,600)==H26GuardRun);
    // maxStrikes=1 trips after one crash
    unlink(P);
    assert(h26g_begin(P,1,t,600)==H26GuardRun);
    assert(h26g_begin(P,1,t+10,600)==H26GuardTripped);
    // unwritable path -> fail open
    assert(h26g_begin("/nonexistent_dir/x",2,t,600)==H26GuardRun);
    unlink(P);
    puts("guard tests passed");
    return 0;
}
