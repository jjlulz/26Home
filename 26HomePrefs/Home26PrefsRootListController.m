#import <Foundation/Foundation.h>
#import "Home26PrefsRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <notify.h>
#import <spawn.h>

#import "Headers.h"
#import "../H26Compat.h"

@implementation Home26PrefsRootListController

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];

    BOOL hasSnowBoard = NO;
    if (([[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/Library/MobileSubstrate/DynamicLibraries/SnowBoard.dylib"] || [[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/Library/MobileSubstrate/DynamicLibraries/Snowboard.dylib"] || [[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/Library/MobileSubstrate/DynamicLibraries/AAASnowBoardStub.dylib"])) {
        hasSnowBoard = YES;
    } else if (([[NSFileManager defaultManager] fileExistsAtPath:@"/Library/MobileSubstrate/DynamicLibraries/SnowBoard.dylib"] || [[NSFileManager defaultManager] fileExistsAtPath:@"/Library/MobileSubstrate/DynamicLibraries/Snowboard.dylib"] || [[NSFileManager defaultManager] fileExistsAtPath:@"/Library/MobileSubstrate/DynamicLibraries/AAASnowBoardStub.dylib"])) {
        hasSnowBoard = YES;
    }

    // If the crash-loop breaker (or the exception limiter) switched the tweak off, say so.
    CFPropertyListRef trippedRef = CFPreferencesCopyAppValue(CFSTR("ngkhoi.26home.guardTripped"), CFSTR("com.ngkhoi.26home"));
    if (trippedRef) {
        NSString *reason = [(__bridge id)trippedRef isKindOfClass:[NSString class]] ? [(__bridge NSString *)trippedRef copy] : @"";
        CFRelease(trippedRef);
        CFPreferencesSetAppValue(CFSTR("ngkhoi.26home.guardTripped"), NULL, CFSTR("com.ngkhoi.26home"));
        CFPreferencesAppSynchronize(CFSTR("com.ngkhoi.26home"));

        NSString *why = [reason isEqualToString:@"exceptions"]
            ? @"26Home hit repeated internal errors while running, so it switched itself off for safety."
            : @"SpringBoard failed to start properly several times in a row with 26Home loaded, so 26Home switched itself off to avoid a respring loop.";
        UIAlertController *guardAlert = [UIAlertController alertControllerWithTitle:@"26Home was disabled automatically"
                                                                            message:[why stringByAppendingString:@"\n\nTip: set Performance Mode to \"On\" and use the Default icon style before re-enabling."]
                                                                     preferredStyle:UIAlertControllerStyleAlert];
        [guardAlert addAction:[UIAlertAction actionWithTitle:@"Keep Disabled" style:UIAlertActionStyleCancel handler:nil]];
        [guardAlert addAction:[UIAlertAction actionWithTitle:@"Re-enable" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            CFPreferencesSetAppValue(CFSTR("ngkhoi.26home.enabled"), kCFBooleanTrue, CFSTR("com.ngkhoi.26home"));
            CFPreferencesAppSynchronize(CFSTR("com.ngkhoi.26home"));
            [self reloadSpecifiers];
        }]];
        [self presentViewController:guardAlert animated:YES completion:nil];
        return;
    }

    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.ngkhoi.26home"];
    BOOL hasWarned = [defaults boolForKey:@"HasWarnedAboutSnowBoard"];

    if (hasSnowBoard && !hasWarned) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"⚠️ SnowBoard Detected"
                                                                       message:@"Using SnowBoard (even with themes disabled) can harm performance, drain battery, and cause unexpected visual bugs with 26Home.\n\nFor the absolute best, lag-free experience, it is highly recommended to completely UNINSTALL SnowBoard."
                                                                preferredStyle:UIAlertControllerStyleAlert];

        [alert addAction:[UIAlertAction actionWithTitle:@"I Understand" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [defaults setBool:YES forKey:@"HasWarnedAboutSnowBoard"];
            [defaults synchronize];
        }]];

        [self presentViewController:alert animated:YES completion:nil];
    }
}

- (void)viewDidLoad {
    [super viewDidLoad];
    notify_post("ngkhoi.26home.ExportWallpaper");

    UIView *headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.frame.size.width, 220)];
    headerView.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    NSBundle *bundle = [NSBundle bundleForClass:[self class]];
    NSString *iconPath = [bundle pathForResource:@"header_icon@3x" ofType:@"png"];
    UIImage *icon = [UIImage imageWithContentsOfFile:iconPath];

    UIView *shadowContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 86, 86)];
    shadowContainer.center = CGPointMake(headerView.frame.size.width / 2.0, 90);
    shadowContainer.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    shadowContainer.layer.shadowColor = [UIColor blackColor].CGColor;
    shadowContainer.layer.shadowOpacity = 0.25;
    shadowContainer.layer.shadowOffset = CGSizeMake(0, 8);
    shadowContainer.layer.shadowRadius = 14;
    [headerView addSubview:shadowContainer];

    UIImageView *iconView = [[UIImageView alloc] initWithImage:icon];
    iconView.frame = shadowContainer.bounds;
    iconView.layer.cornerRadius = 19;
    if ((H26OSMajorVersion() >= 13)) {
        H26SetCornerCurve(iconView.layer, YES);
    }
    iconView.clipsToBounds = YES;
    [shadowContainer addSubview:iconView];

    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 150, headerView.frame.size.width, 36)];
    titleLabel.text = @"26Home";
    titleLabel.font = [UIFont systemFontOfSize:34 weight:UIFontWeightHeavy];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [headerView addSubview:titleLabel];

    UILabel *subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 186, headerView.frame.size.width, 20)];
    subtitleLabel.text = @"iOS 26 Home screen customization tweak";
    subtitleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    subtitleLabel.textColor = [UIColor systemGrayColor];
    subtitleLabel.textAlignment = NSTextAlignmentCenter;
    subtitleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [headerView addSubview:subtitleLabel];

    UITableView *tableView = H26SafeValueForKey(self, @"_table");
    if (!tableView && [self respondsToSelector:@selector(table)]) {
        tableView = [self performSelector:@selector(table)];
    }
    if (tableView) {
        tableView.tableHeaderView = headerView;
    }
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (id)readSpecifierValue:(PSSpecifier *)specifier {
    return [specifier propertyForKey:@"sublabel"] ?: @"";
}

- (void)openDiscord:(id)sender {
    NSURL *url = [NSURL URLWithString:@"https://discord.gg/cP9aFXHV9h"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    [super setPreferenceValue:value specifier:specifier];
}

- (void)clearCache:(PSSpecifier *)specifier {
    NSArray *caches = @[
        @"/var/mobile/Library/Caches/ngkhoi.26home.icons",
        @"/var/mobile/Library/Caches/ngkhoi.26home.icons3",
        @"/var/mobile/Library/Caches/com.apple.IconsCache",
        @"/var/mobile/Library/Caches/com.apple.springboard",
        @"/var/mobile/Library/Caches/26Home_IconCache"
    ];

    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *path in caches) {
        [fm removeItemAtPath:path error:nil];
    }

    NSArray *userCaches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    if (userCaches.count > 0) {
        NSString *userIconCache = [userCaches.firstObject stringByAppendingPathComponent:@"ngkhoi.26home.icons"];
        [fm removeItemAtPath:userIconCache error:nil];
        NSString *userIconCache3 = [userCaches.firstObject stringByAppendingPathComponent:@"ngkhoi.26home.icons3"];
        [fm removeItemAtPath:userIconCache3 error:nil];
    }

    notify_post("ngkhoi.26home.clearCache");

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Cache Cleared"
                                                                   message:@"The icon cache has been completely cleared. You can respring now to apply."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Respring Now" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self respring:nil];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)respring:(id)sender {
    pid_t pid;
    NSString *sbreload = jbroot(@"/usr/bin/sbreload");
    if ([[NSFileManager defaultManager] isExecutableFileAtPath:sbreload]) {
        const char *args[] = {"sbreload", NULL};
        posix_spawn(&pid, sbreload.UTF8String, NULL, NULL, (char *const *)args, NULL);
    } else {
        const char *args[] = {"killall", "-9", "SpringBoard", NULL};
        posix_spawn(&pid, jbroot(@"/usr/bin/killall").UTF8String, NULL, NULL, (char *const *)args, NULL);
    }
}

@end
