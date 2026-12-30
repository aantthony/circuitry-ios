//
//  StyleManager.h
//  Circuitry
//
//  Created by Anthony Foster on 20/12/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

@interface StyleManager : NSObject
@property (class, nonatomic, readonly) UIColor *ink;
@property (class, nonatomic, readonly) UIColor *secondaryInk;
@property (class, nonatomic, readonly) UIColor *accent;
@property (class, nonatomic, readonly) UIColor *paper;
@property (class, nonatomic, readonly) UIColor *gridLine;
@property (class, nonatomic, readonly) UIColor *signal;
+ (instancetype) shared;
+ (UIColor *) rgb:(NSInteger) color;
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions;
@end
