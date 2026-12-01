# 26Home — iOS 12 / low-memory port

Original tweak by ngkhoi and dylv. This fork targets **iOS 12 (rootful, arm64)** and
is tuned for 1 GB devices such as the **iPod touch 6th generation**.

See `CHANGES-iOS12.md` for exactly what changed and why, and the testing checklist.

## Build
```
export THEOS=~/theos
make package FINALPACKAGE=1        # rootful, arm64, deployment target 12.0
```
Modern rootless build: `make package THEOS_PACKAGE_SCHEME=rootless ARCHS="arm64 arm64e" TARGET=iphone:clang:latest:15.0`

## If SpringBoard ever misbehaves
* The tweak disables itself after 2 failed startups in a row (and tells you in Settings > 26Home).
* Manual kill-switch over SSH: `touch /var/mobile/Library/26Home/DISABLE && killall -9 SpringBoard`
* Remove it: `rm /var/mobile/Library/26Home/DISABLE`
* Debug log (opt-in): Settings > 26Home > Debug Logging, then read `/var/tmp/26home_dump.txt`.
