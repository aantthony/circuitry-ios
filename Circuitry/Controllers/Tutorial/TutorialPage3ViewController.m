//
//  TutorialPage3ViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 19/11/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "TutorialPage3ViewController.h"
#import "TutorialViewController.h"

@interface TutorialPage3ViewController ()
@property (weak, nonatomic) IBOutlet UIImageView *illustration;
@property (weak, nonatomic) IBOutlet UILabel *descriptionText;

@end

@implementation TutorialPage3ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.illustration.isAccessibilityElement = YES;
    self.illustration.accessibilityLabel = @"The 1 and 4 switches are on, lighting up the number 5 on a seven-segment display.";
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    LayoutTutorialPage(self.view, self.illustration, self.descriptionText);
}

@end
