//
//  TutorialPage1ViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 19/11/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "TutorialPage1ViewController.h"
#import "StyleManager.h"

@interface TutorialPage1ViewController ()
@property (weak, nonatomic) IBOutlet UIImageView *logo;
@property (weak, nonatomic) IBOutlet UILabel *descriptionText;

@end

@implementation TutorialPage1ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.logo.image = [self.logo.image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    self.logo.tintColor = StyleManager.accent;
    self.descriptionText.textColor = StyleManager.secondaryInk;
}
@end
