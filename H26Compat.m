#import "H26Compat.h"
#import <objc/message.h>

#pragma mark - Version / device capability

NSInteger H26OSMajorVersion(void) {
    static NSInteger version = 0;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        version = [NSProcessInfo processInfo].operatingSystemVersion.majorVersion;
        // If detection ever fails, assume the *most restrictive* OS.
        if (version <= 0) version = 12;
    });
    return version;
}

BOOL H26HasiOS13APIs(void) {
    return H26OSMajorVersion() >= 13;
}

BOOL H26LiveGlassSupported(void) {
    return H26OSMajorVersion() >= 15;
}

BOOL H26IsLowEndDevice(void) {
    static BOOL low = NO;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        unsigned long long mem = [NSProcessInfo processInfo].physicalMemory;
        // iPod touch 6 / iPhone 6 report ~1 GB. Anything <= 1.5 GB is "low end".
        low = (mem > 0 && mem <= (1536ULL * 1024ULL * 1024ULL));
    });
    return low;
}

// 0 = auto, 1 = on, 2 = off
static volatile int s_performanceMode = 0;

void H26ReloadPerformanceMode(void) {
    int mode = 0;
    CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("ngkhoi.26home.performanceMode"),
                                                    CFSTR("com.ngkhoi.26home"));
    if (v) {
        if (CFGetTypeID(v) == CFStringGetTypeID()) {
            NSString *s = [(__bridge NSString *)v lowercaseString];
            if ([s isEqualToString:@"on"]) mode = 1;
            else if ([s isEqualToString:@"off"]) mode = 2;
        }
        CFRelease(v);
    }
    s_performanceMode = mode;
}

BOOL H26IsLiteMode(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ H26ReloadPerformanceMode(); });
    int mode = s_performanceMode;
    if (mode == 1) return YES;
    if (mode == 2) return NO;
    return (!H26HasiOS13APIs()) || H26IsLowEndDevice();
}

#pragma mark - Safe runtime helpers

void H26SetCornerCurve(CALayer *layer, BOOL continuous) {
    if (!layer) return;
    SEL sel = NSSelectorFromString(@"setCornerCurve:");
    if (![layer respondsToSelector:sel]) return; // iOS 12: property does not exist
    // kCACornerCurveContinuous / kCACornerCurveCircular are just these strings.
    ((void (*)(id, SEL, NSString *))objc_msgSend)(layer, sel, continuous ? @"continuous" : @"circular");
}

static BOOL H26MethodReturnsObject(id obj, SEL sel) {
    Method m = class_getInstanceMethod(object_getClass(obj), sel);
    if (!m) return NO;
    char *rt = method_copyReturnType(m);
    BOOL isObj = (rt && rt[0] == '@');
    if (rt) free(rt);
    return isObj;
}

id H26SafeValueForKey(id obj, NSString *key) {
    if (!obj || key.length == 0) return nil;
    @try {
        if ([key hasPrefix:@"_"]) {
            Ivar iv = class_getInstanceVariable(object_getClass(obj), key.UTF8String);
            if (iv) {
                const char *enc = ivar_getTypeEncoding(iv);
                if (enc && enc[0] == '@') return object_getIvar(obj, iv);
                return nil; // non-object ivar: do not box, do not guess
            }
            // Fall back to a public getter of the same base name ("_text" -> "text").
            SEL getter = NSSelectorFromString([key substringFromIndex:1]);
            if (getter && [obj respondsToSelector:getter] && H26MethodReturnsObject(obj, getter)) {
                return ((id (*)(id, SEL))objc_msgSend)(obj, getter);
            }
            return nil;
        }
        SEL getter = NSSelectorFromString(key);
        if (getter && [obj respondsToSelector:getter] && H26MethodReturnsObject(obj, getter)) {
            return ((id (*)(id, SEL))objc_msgSend)(obj, getter);
        }
    } @catch (NSException *e) {
        // swallow: callers treat nil as "not available"
    }
    return nil;
}

UIBlurEffectStyle H26SafeBlurStyle(NSInteger style) {
    // iOS 13 introduced the *System*Material styles with raw values >= 1000.
    if (!H26HasiOS13APIs() && style >= 1000) return UIBlurEffectStyleDark;
    return (UIBlurEffectStyle)style;
}

UITableViewStyle H26InsetGroupedStyle(void) {
    // UITableViewStyleInsetGrouped == 2 on iOS 13+.
    return H26HasiOS13APIs() ? (UITableViewStyle)2 : UITableViewStyleGrouped;
}

#pragma mark - Fallback SF Symbol glyphs (iOS 12)

static UIImage *H26FallbackSymbol(NSString *name, CGFloat pt) {
    if (name.length == 0) return nil;
    if (pt <= 0) pt = 17;

    CGFloat s = ceil(pt * 1.25);
    CGFloat lw = MAX(1.5, pt / 9.0);

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) {
        UIGraphicsEndImageContext();
        return nil;
    }
    [[UIColor blackColor] setStroke];
    [[UIColor blackColor] setFill];
    CGContextSetLineWidth(ctx, lw);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);

    BOOL drawn = YES;

    if ([name isEqualToString:@"xmark"]) {
        CGContextMoveToPoint(ctx, s * 0.25, s * 0.25);
        CGContextAddLineToPoint(ctx, s * 0.75, s * 0.75);
        CGContextMoveToPoint(ctx, s * 0.75, s * 0.25);
        CGContextAddLineToPoint(ctx, s * 0.25, s * 0.75);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"minus"]) {
        CGContextMoveToPoint(ctx, s * 0.2, s * 0.5);
        CGContextAddLineToPoint(ctx, s * 0.8, s * 0.5);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"plus"]) {
        CGContextMoveToPoint(ctx, s * 0.2, s * 0.5);
        CGContextAddLineToPoint(ctx, s * 0.8, s * 0.5);
        CGContextMoveToPoint(ctx, s * 0.5, s * 0.2);
        CGContextAddLineToPoint(ctx, s * 0.5, s * 0.8);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"checkmark"]) {
        CGContextMoveToPoint(ctx, s * 0.2, s * 0.55);
        CGContextAddLineToPoint(ctx, s * 0.42, s * 0.76);
        CGContextAddLineToPoint(ctx, s * 0.8, s * 0.28);
        CGContextStrokePath(ctx);
    } else if ([name hasPrefix:@"chevron."]) {
        BOOL circled = [name containsString:@".circle"];
        NSString *dir = [[name substringFromIndex:8] componentsSeparatedByString:@"."].firstObject;
        if (circled) {
            CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.05, s * 0.05, s * 0.9, s * 0.9));
            CGContextSetBlendMode(ctx, kCGBlendModeClear); // punch the chevron out of the disc
        }
        if ([dir isEqualToString:@"up"]) {
            CGContextMoveToPoint(ctx, s * 0.3, s * 0.6);
            CGContextAddLineToPoint(ctx, s * 0.5, s * 0.4);
            CGContextAddLineToPoint(ctx, s * 0.7, s * 0.6);
        } else if ([dir isEqualToString:@"down"]) {
            CGContextMoveToPoint(ctx, s * 0.3, s * 0.4);
            CGContextAddLineToPoint(ctx, s * 0.5, s * 0.6);
            CGContextAddLineToPoint(ctx, s * 0.7, s * 0.4);
        } else if ([dir isEqualToString:@"left"]) {
            CGContextMoveToPoint(ctx, s * 0.62, s * 0.25);
            CGContextAddLineToPoint(ctx, s * 0.38, s * 0.5);
            CGContextAddLineToPoint(ctx, s * 0.62, s * 0.75);
        } else { // right
            CGContextMoveToPoint(ctx, s * 0.38, s * 0.25);
            CGContextAddLineToPoint(ctx, s * 0.62, s * 0.5);
            CGContextAddLineToPoint(ctx, s * 0.38, s * 0.75);
        }
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"app"] || [name isEqualToString:@"app.fill"]) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.12, s * 0.12, s * 0.76, s * 0.76)
                                                     cornerRadius:s * 0.2];
        if ([name hasSuffix:@".fill"]) [p fill]; else { p.lineWidth = lw; [p stroke]; }
    } else if ([name hasPrefix:@"sun.max"]) {
        CGContextStrokeEllipseInRect(ctx, CGRectMake(s * 0.3, s * 0.3, s * 0.4, s * 0.4));
        for (int i = 0; i < 8; i++) {
            CGFloat a = (M_PI / 4.0) * i;
            CGContextMoveToPoint(ctx, s * (0.5 + 0.30 * cos(a)), s * (0.5 + 0.30 * sin(a)));
            CGContextAddLineToPoint(ctx, s * (0.5 + 0.43 * cos(a)), s * (0.5 + 0.43 * sin(a)));
        }
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"arrow.counterclockwise"]) {
        CGContextAddArc(ctx, s * 0.5, s * 0.52, s * 0.30, -M_PI * 0.25, M_PI * 1.45, 0);
        CGContextStrokePath(ctx);
        CGContextMoveToPoint(ctx, s * 0.62, s * 0.12);
        CGContextAddLineToPoint(ctx, s * 0.72, s * 0.30);
        CGContextAddLineToPoint(ctx, s * 0.52, s * 0.30);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"crop"]) {
        CGContextMoveToPoint(ctx, s * 0.3, s * 0.1);
        CGContextAddLineToPoint(ctx, s * 0.3, s * 0.7);
        CGContextAddLineToPoint(ctx, s * 0.9, s * 0.7);
        CGContextMoveToPoint(ctx, s * 0.1, s * 0.3);
        CGContextAddLineToPoint(ctx, s * 0.7, s * 0.3);
        CGContextAddLineToPoint(ctx, s * 0.7, s * 0.9);
        CGContextStrokePath(ctx);
    } else if ([name isEqualToString:@"eyedropper"]) {
        CGContextSetLineWidth(ctx, lw * 1.6);
        CGContextMoveToPoint(ctx, s * 0.22, s * 0.78);
        CGContextAddLineToPoint(ctx, s * 0.62, s * 0.38);
        CGContextStrokePath(ctx);
        CGContextFillEllipseInRect(ctx, CGRectMake(s * 0.58, s * 0.12, s * 0.28, s * 0.28));
    } else if ([name hasPrefix:@"iphone"]) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.3, s * 0.08, s * 0.4, s * 0.84)
                                                     cornerRadius:s * 0.08];
        p.lineWidth = lw;
        [p stroke];
        CGContextMoveToPoint(ctx, s * 0.44, s * 0.82);
        CGContextAddLineToPoint(ctx, s * 0.56, s * 0.82);
        CGContextStrokePath(ctx);
    } else {
        drawn = NO;
    }

    UIImage *img = drawn ? UIGraphicsGetImageFromCurrentImageContext() : nil;
    UIGraphicsEndImageContext();
    return [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

#pragma mark - H26Compat

static UIColor *H26DynamicColor(NSString *selectorName, UIColor *fallback) {
    if (H26HasiOS13APIs()) {
        SEL sel = NSSelectorFromString(selectorName);
        if ([UIColor respondsToSelector:sel]) {
            UIColor *c = ((UIColor *(*)(id, SEL))objc_msgSend)([UIColor class], sel);
            if (c) return c;
        }
    }
    return fallback;
}

@implementation H26Compat

+ (UIImage *)systemImageNamed:(NSString *)name {
    return [self systemImageNamed:name withConfiguration:nil];
}

+ (UIImage *)systemImageNamed:(NSString *)name withConfiguration:(id)configuration {
    if (name.length == 0) return nil;

    if (H26HasiOS13APIs()) {
        Class imageCfgCls = NSClassFromString(@"UIImageConfiguration");
        SEL withCfg = NSSelectorFromString(@"systemImageNamed:withConfiguration:");
        SEL plain = NSSelectorFromString(@"systemImageNamed:");
        if (configuration && imageCfgCls && [configuration isKindOfClass:imageCfgCls] &&
            [UIImage respondsToSelector:withCfg]) {
            return ((UIImage *(*)(id, SEL, NSString *, id))objc_msgSend)([UIImage class], withCfg, name, configuration);
        }
        if ([UIImage respondsToSelector:plain]) {
            return ((UIImage *(*)(id, SEL, NSString *))objc_msgSend)([UIImage class], plain, name);
        }
        return nil;
    }

    CGFloat pt = 17.0;
    if ([configuration isKindOfClass:[NSDictionary class]]) {
        CGFloat v = [((NSDictionary *)configuration)[@"pt"] doubleValue];
        if (v > 0) pt = v;
    }
    return H26FallbackSymbol(name, pt);
}

+ (id)symbolConfigurationWithPointSize:(CGFloat)pointSize weight:(CGFloat)weight {
    if (H26HasiOS13APIs()) {
        Class cls = NSClassFromString(@"UIImageSymbolConfiguration");
        SEL sel = NSSelectorFromString(@"configurationWithPointSize:weight:");
        if (cls && [cls respondsToSelector:sel]) {
            // Matches the original call exactly: the enum param is NSInteger.
            return ((id (*)(id, SEL, CGFloat, NSInteger))objc_msgSend)(cls, sel, pointSize, (NSInteger)weight);
        }
    }
    return @{ @"pt": @(pointSize), @"w": @(weight) };
}

+ (UIColor *)labelColor {
    return H26DynamicColor(@"labelColor", [UIColor blackColor]);
}
+ (UIColor *)secondaryLabelColor {
    return H26DynamicColor(@"secondaryLabelColor", [UIColor colorWithRed:60/255.0 green:60/255.0 blue:67/255.0 alpha:0.6]);
}
+ (UIColor *)tertiaryLabelColor {
    return H26DynamicColor(@"tertiaryLabelColor", [UIColor colorWithRed:60/255.0 green:60/255.0 blue:67/255.0 alpha:0.3]);
}
+ (UIColor *)separatorColor {
    return H26DynamicColor(@"separatorColor", [UIColor colorWithRed:60/255.0 green:60/255.0 blue:67/255.0 alpha:0.29]);
}
+ (UIColor *)systemBackgroundColor {
    return H26DynamicColor(@"systemBackgroundColor", [UIColor whiteColor]);
}
+ (UIColor *)systemGroupedBackgroundColor {
    return H26DynamicColor(@"systemGroupedBackgroundColor", [UIColor colorWithRed:242/255.0 green:242/255.0 blue:247/255.0 alpha:1.0]);
}
+ (UIColor *)secondarySystemGroupedBackgroundColor {
    return H26DynamicColor(@"secondarySystemGroupedBackgroundColor", [UIColor whiteColor]);
}
+ (UIColor *)secondarySystemFillColor {
    return H26DynamicColor(@"secondarySystemFillColor", [UIColor colorWithRed:120/255.0 green:120/255.0 blue:128/255.0 alpha:0.16]);
}
+ (UIColor *)systemGray5Color {
    return H26DynamicColor(@"systemGray5Color", [UIColor colorWithRed:229/255.0 green:229/255.0 blue:234/255.0 alpha:1.0]);
}

@end
