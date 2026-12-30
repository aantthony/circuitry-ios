//
//  TutorialPage3ViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 19/11/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "TutorialPage3ViewController.h"
#import "Viewport.h"

@interface TutorialPage3ViewController ()
@property (weak, nonatomic) IBOutlet UIImageView *illustration;
@property (weak, nonatomic) IBOutlet UILabel *descriptionText;

@end

@implementation TutorialPage3ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    NSURL *example = [NSBundle.mainBundle URLForResource:@"015" withExtension:nil subdirectory:@"Problems"];
    self.illustration.image = [Viewport problemPreview:example];
}
@end
