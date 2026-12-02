# Changes for iOS 12 / iPod touch 6

> **Not compiled or run on a device by the author of this port** (no iOS SDK/Theos was
> available). Only the crash-loop logic has an automated test (`tests/run.sh`). Follow the
> checklist at the bottom on first install.

## 1. Would have crashed SpringBoard on iOS 12 (fixed)
| Problem | Fix |
|---|---|
| `layer.cornerCurve` / `kCACornerCurve*` (iOS 13+) set in every `SBIconView`/`SBIconImageView` layout (+78 more sites) -> `unrecognized selector` | `H26SetCornerCurve()` (runtime-checked) |
| `valueForKey:@"_privateIvar"` in layout hooks (icon label/image view, badges, clock) -> `NSUndefinedKeyException` | `H26SafeValueForKey()` never throws |
| `systemImageNamed:`, `UIImageSymbolConfiguration`, 9 dynamic `UIColor`s, `UIBlurEffectStyleSystem*`, `InsetGrouped` | `H26Compat` receivers/helpers; small drawn-glyph fallback for symbols on iOS 12 |
| Built with deployment target 16.0 + rootless: dylib refuses to load on iOS 12 | target 12.0, arm64, rootful, `Architecture: iphoneos-arm` |
| `dispatch_sync(main)` from background threads in the notification-icon hook | fast-cache only off-main |

## 2. Safety net
* **Crash-loop breaker** (`H26Safety.*`, `H26GuardCore.h`): marks a launch "unstable" at load and "stable" after 20 s. Two unstable launches in a row => hooks are not installed, `enabled=NO`, and Settings explains why.
* **Kill switch**: `/var/mobile/Library/26Home/DISABLE`.
* **Exception limiter**: risky hook bodies are `@try`-wrapped; 8 swallowed exceptions disables hooks for the session.
* Hooks that never existed on iOS 12 (`SBHIconManager`, widget/edit-button classes, Spotlight classes) are inert.

## 3. Low-end device behaviour
* Glass/blur backdrop layers are **not created below iOS 15** (the renderer is a separate backboardd tweak that does not exist on iOS 12; live backdrops would also be too heavy for an A8).
* Performance Mode (Settings > 26Home): Auto = on for iOS 12 / <=1.5 GB RAM. Smaller caches, no icon fade animations.
* Removed a `CFPreferencesAppSynchronize` (cfprefsd IPC) per icon lookup (now cached, 3 s), per-icon `NSUserDefaults` allocation, unbounded `originalImages` dictionary (now `NSCache`), unbounded log file (now opt-in + 512 KB cap).
* Memory-warning handlers purge regenerable caches. Unused Metal link removed.
* Stops forcing icon `alpha = 1` / label visibility on every layout (it fought system animations); only undoes what it changed.

## 3b. Second pass (iOS 13+ API audit)
* Re-scanned every source for iOS 13+ classes/selectors/constants. The only ones left are inside runtime version checks, and those checks no longer use `@available` (which needs a compiler runtime symbol); they use `H26OSMajorVersion()`.
* Hook groups for classes that do not exist on iOS 12 are no longer installed at all: widgets (iOS 14+), edit-mode buttons/page management (iOS 14+), `SBHIconManager` (iOS 13+), Spotlight image classes (iOS 13+).
* Clock-icon hand recolouring (called from 12 hooks, some every second, for every icon view) is now throttled per view (2 s in Lite mode).

## 4. Known limits on iOS 12
* No on-home-screen customization menu (its entry buttons are iOS 14+ classes). Use Settings > 26Home.
* No live glass icons / Liquid Glass menu effects. Clear/Tinted icons still use the generated artwork.
* iOS 12 icon replacement uses `-[SBIcon getIconImage:]` (best-effort, unverified on a device). If icons stay stock, nothing breaks; tell me what class dump shows and it is a one-method change.

## 5. First-install checklist (iPod touch 6)
1. Back up; install; Sileo/Cydia respring.
2. Keep SSH open. If anything looks wrong: `touch /var/mobile/Library/26Home/DISABLE; killall -9 SpringBoard`.
3. Leave Performance Mode on Auto, icon style Default first; then try Clear/Tinted.
4. Enable Debug Logging only if debugging; check `/var/tmp/26home_dump.txt` and `grep 26Home` in syslog.
