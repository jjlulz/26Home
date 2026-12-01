#!/bin/sh
# Off-device unit test for the crash-loop breaker (pure C). Run from anywhere.
cd "$(dirname "$0")" && gcc -Wall -Wextra -o /tmp/h26_guard_test guard_test.c && /tmp/h26_guard_test
