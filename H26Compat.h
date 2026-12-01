#pragma once

// H26Compat — iOS 12 compatibility + low-end-device helpers for 26Home.
//
// Everything here is *self-contained* (no dependency on the tweak's g_* globals)
// because this file is also compiled into the 26HomePrefs bundle.
//
// Design rule: never reference an iOS 13+ symbol or selector directly. Look it
// up at runtime and degrade gracefully, so the same binary loads and runs on
// iOS 12 (where e.g. -[CALayer setCornerCurve:] throws "unrecognized selector").

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Major iOS version (e.g. 12, 15, 16). Cached.
NSInteger H26OSMajorVersion(void);

/// YES on iOS 13+. NO on iOS 12 and older ("legacy").
BOOL H26HasiOS13APIs(void);

/// YES only where the Liquid Glass backdrop renderer (a separate backboardd
/// tweak) can exist: iOS 15+. On iOS 12 the glass/blur backdrop layers are
/// disabled because nothing renders the custom filter and live backdrops are
/// far too expensive for old hardware.
BOOL H26LiveGlassSupported(void);

/// YES on devices with <= ~1.5 GB RAM (iPod touch 6, iPhone 5s/6/6 Plus...).
BOOL H26IsLowEndDevice(void);

/// Effective "Lite mode". Pref `ngkhoi.26home.performanceMode` = auto|on|off.
/// auto => on for legacy iOS or low-RAM devices.
BOOL H26IsLiteMode(void);
/// Re-read the performance mode preference.
void H26ReloadPerformanceMode(void);

/// Safe replacement for `layer.cornerCurve = kCACornerCurveX` (iOS 13+ only).
void H26SetCornerCurve(CALayer *layer, BOOL continuous);

/// KVC-like read that NEVER throws. For keys starting with "_" the ivar is read
/// directly (object-typed ivars only). Otherwise a zero-arg object-returning
/// getter is used. Returns nil when unavailable.
id H26SafeValueForKey(id obj, NSString *key);

/// Maps iOS 13+ UIBlurEffectStyleSystem* values to UIBlurEffectStyleDark on iOS 12.
UIBlurEffectStyle H26SafeBlurStyle(NSInteger style);

/// UITableViewStyleInsetGrouped on iOS 13+, UITableViewStyleGrouped otherwise.
UITableViewStyle H26InsetGroupedStyle(void);

#ifdef __cplusplus
}
#endif

/// Drop-in receivers for APIs that only exist on newer iOS. Call sites were
/// rewritten from e.g. `[UIImage systemImageNamed:x]` to `[H26Compat systemImageNamed:x]`.
@interface H26Compat : NSObject

// SF Symbols (iOS 13+). On iOS 12 a small set of glyphs is drawn as a template
// image; unknown names return nil (callers already tolerate nil).
+ (UIImage *)systemImageNamed:(NSString *)name;
+ (UIImage *)systemImageNamed:(NSString *)name withConfiguration:(id)configuration;
+ (id)symbolConfigurationWithPointSize:(CGFloat)pointSize weight:(CGFloat)weight;

// Dynamic system colors (iOS 13+). Light-mode constants on iOS 12.
+ (UIColor *)labelColor;
+ (UIColor *)secondaryLabelColor;
+ (UIColor *)tertiaryLabelColor;
+ (UIColor *)separatorColor;
+ (UIColor *)systemBackgroundColor;
+ (UIColor *)systemGroupedBackgroundColor;
+ (UIColor *)secondarySystemGroupedBackgroundColor;
+ (UIColor *)secondarySystemFillColor;
+ (UIColor *)systemGray5Color;

@end
