//
//  StyleManager.m
//  Circuitry
//
//  Created by Anthony Foster on 20/12/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "StyleManager.h"

@implementation StyleManager

+ (UIColor *)ink { return [self rgb:0x192E48]; }
+ (UIColor *)secondaryInk { return [self rgb:0x53677E]; }
+ (UIColor *)accent { return [self rgb:0x245CD9]; }
+ (UIColor *)paper { return [self rgb:0xF5F8FC]; }
+ (UIColor *)gridLine { return [self rgb:0xDBE4EF]; }
+ (UIColor *)signal { return [self rgb:0x008560]; }

+ (instancetype) shared {
    static id shared = nil;
    if (!shared) shared = [self new];
    return shared;
}

+ (UIColor *) rgb:(NSInteger) color {
    NSInteger blue  = color % 0x100;
    color >>= 8;
    NSInteger green = color % 0x100;
    color >>= 8;
    NSInteger red   = color % 0x100;
    
    return [UIColor colorWithRed:red/255.0 green:green/255.0 blue:blue/255.0 alpha:1.0];
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    UINavigationBar *prototype = [UINavigationBar appearance];
    UIColor *barColor = UIColor.whiteColor;
    UIColor *textColor = StyleManager.ink;
    NSDictionary *titleAttributes = @{
        NSForegroundColorAttributeName:textColor
    };

    prototype.tintColor = StyleManager.accent;
    prototype.barTintColor = barColor;
    prototype.translucent = NO;
    prototype.titleTextAttributes = titleAttributes;

    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *appearance = [UINavigationBarAppearance new];
        [appearance configureWithOpaqueBackground];
        appearance.backgroundColor = barColor;
        appearance.titleTextAttributes = titleAttributes;
        appearance.largeTitleTextAttributes = titleAttributes;

        prototype.standardAppearance = appearance;
        prototype.compactAppearance = appearance;
        prototype.scrollEdgeAppearance = appearance;
    }

    return YES;
}
@end
