//
//  TutorialPage2ViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 19/11/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "TutorialPage2ViewController.h"
#import "TutorialViewController.h"
#import "CircuitDocument.h"
#import "Viewport.h"
#import <SpriteKit/SpriteKit.h>

// Fixed world coordinates keep the demonstration identical at every window size.
static const CGSize demoSize = {2112, 1188};
enum { InputA, InputB, InputC, FirstAND, SecondAND, Lamp };
static const struct {
    int source, target, inlet;
} wires[] = {
    { InputA, FirstAND, 0 },
    { InputB, FirstAND, 1 },
    { FirstAND, SecondAND, 0 },
    { InputC, SecondAND, 1 }
};
static const int wireCount = sizeof(wires) / sizeof(wires[0]);
static const NSTimeInterval dragDuration = 1.65;
static const NSTimeInterval tapDuration = 0.85;
static const NSTimeInterval leadIn = 0.65;
static const NSTimeInterval switchStart = leadIn + wireCount * dragDuration;
static const NSTimeInterval finishTime = switchStart + 3 * tapDuration;

@interface TutorialWiringScene : SKScene
@property (nonatomic) Viewport *viewport;
@property (nonatomic) SKShapeNode *touchMarker;
@property (nonatomic) NSTimeInterval previousTime;
@property (nonatomic) NSTimeInterval elapsed;
@end

@implementation TutorialWiringScene

- (instancetype)initWithSize:(CGSize)size {
    if (!(self = [super initWithSize:size])) return nil;
    self.scaleMode = SKSceneScaleModeAspectFit;
    _viewport = [[Viewport alloc] initWithAtlas:ImageAtlas.circuitAtlas];
    [_viewport attachToScene:self backgroundImage:[UIImage imageNamed:@"background.jpg"]];
    // The document is never opened or saved. Only the renderer sees this circuit.
    NSURL *url = [NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    _viewport.document = [[CircuitDocument alloc] initWithFileURL:[url URLByAppendingPathComponent:@"tutorial.circuit"]];
    _viewport.translation = CGPointMake(102, 124);
    _viewport.zoomScale = 1;

    _touchMarker = [SKShapeNode shapeNodeWithCircleOfRadius:48];
    _touchMarker.fillColor = [UIColor.whiteColor colorWithAlphaComponent:0.42];
    _touchMarker.strokeColor = UIColor.whiteColor;
    _touchMarker.lineWidth = 6;
    _touchMarker.zPosition = 500;
    [self addChild:_touchMarker];
    [self resetCircuit];
    return self;
}

- (void)resetCircuit {
    self.elapsed = 0;
    self.touchMarker.hidden = YES;
    self.viewport.currentEditingLinkSource = NULL;
    self.viewport.document.circuit = [[Circuit alloc] initWithPackage:@{} items:@[]];
    [self.viewport.document.circuit performWriteBlock:^(CircuitInternal *c) {
        // Create all objects before taking pointers, since growing the array can move it.
        CircuitProcess *types[] = { &CircuitProcessIn, &CircuitProcessIn, &CircuitProcessIn,
                                    &CircuitProcessAnd, &CircuitProcessAnd, &CircuitProcessLightGreen };
        CGPoint positions[] = { {0,0}, {0,390}, {0,780}, {530,195}, {1060,520}, {1590,520} };
        for (int i = InputA; i <= Lamp; i++) {
            CircuitObject *object = CircuitObjectCreate(c, types[i]);
            object->id = [MongoID id];
            object->pos.x = positions[i].x;
            object->pos.y = positions[i].y;
            if (i <= InputC) {
                object->name[0] = 'A' + i;
                object->name[1] = 0;
            }
        }
        CircuitLinkCreate(c, &c->objects[SecondAND], 0, &c->objects[Lamp], 0);
    }];
    [self.viewport setSceneContentNeedsUpdate];
    [self.viewport updateSceneForViewSize:self.size allowContentRebuild:YES];
}

- (void)showTouchAt:(CGPoint)point progress:(CGFloat)progress {
    self.touchMarker.hidden = NO;
    self.touchMarker.position = CGPointMake(point.x, self.size.height - point.y);
    self.touchMarker.alpha = MIN(1, MIN(progress, 1 - progress) * 6);
    [self.touchMarker setScale:1.15 - 0.24 * self.touchMarker.alpha];
}

- (void)advanceBy:(NSTimeInterval)delta {
    NSTimeInterval previous = self.elapsed;
    self.elapsed += delta;
    if (self.elapsed >= finishTime + 2.0) {
        [self resetCircuit];
        return;
    }
    if (self.elapsed < leadIn || previous >= finishTime) return;
    Viewport *viewport = self.viewport;
    [viewport update:delta];
    NSTimeInterval time = self.elapsed;
    self.touchMarker.hidden = YES;
    [viewport.document.circuit performWriteBlock:^(CircuitInternal *c) {
        for (int i = 0; i < wireCount; i++) {
            CircuitObject *source = &c->objects[wires[i].source];
            CircuitObject *target = &c->objects[wires[i].target];
            int inlet = wires[i].inlet;
            CGFloat phase = (time - leadIn) / dragDuration - i;
            if (phase < 0) break;
            if (target->inputs[inlet]) continue;
            if (phase >= 0.8) {
                CircuitLink *link = CircuitLinkCreate(c, source, 0, target, inlet);
                viewport.currentEditingLinkSource = NULL;
                if (phase < 1) [viewport didAttachLink:link];
                continue;
            }
            if (!viewport.currentEditingLinkSource) {
                viewport.currentEditingLinkSource = source;
                [viewport didBeginCreatingLink:source outletIndex:0];
            }
            // Hold over the output, then ease to the input and release.
            CGFloat t = MAX(0, MIN(1, (phase - 0.22) / 0.56));
            CGPoint tip = [viewport moveEditingLinkToward:target inletIndex:inlet progress:t*t*(3-2*t)];
            [self showTouchAt:tip progress:phase / 0.8];
        }
        for (int i = InputA; i <= InputC; i++) {
            CGFloat phase = (time - switchStart) / tapDuration - i;
            if (phase < 0) break;
            CircuitObject *button = &c->objects[i];
            if (phase < 0.75) {
                CGPoint center = CGPointMake(button->pos.x + 139, button->pos.y + 78);
                [self showTouchAt:[viewport screenPointForWorldPoint:center] progress:phase / 0.75];
            }
            if (phase >= 0.35 && !button->out) CircuitObjectSetOutput(c, button, 1);
        }
    }];
    [viewport.document.circuit simulate:8];
    [viewport setSceneContentNeedsUpdate];
    [viewport updateSceneForViewSize:self.size allowContentRebuild:YES];
}

- (void)update:(NSTimeInterval)currentTime {
    if (self.paused) return;
    if (self.previousTime) [self advanceBy:MIN(0.1, currentTime - self.previousTime)];
    self.previousTime = currentTime;
}
@end

@interface TutorialPage2ViewController ()
@property (nonatomic, weak) IBOutlet UILabel *descriptionLabel;
@property (nonatomic) SKView *canvas;
@property (nonatomic) UIButton *playback;
@end

@implementation TutorialPage2ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.canvas = [[SKView alloc] initWithFrame:CGRectZero];
    self.canvas.preferredFramesPerSecond = 30;
    self.canvas.userInteractionEnabled = NO;
    self.canvas.isAccessibilityElement = YES;
    self.canvas.accessibilityLabel = @"Wiring demonstration";
    self.canvas.accessibilityValue = @"A and B connect to the first AND gate. Its output and C connect to the second. Turning on all three switches lights the LED.";
    [self.view addSubview:self.canvas];

    self.playback = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playback.tintColor = UIColor.whiteColor;
    self.playback.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.3];
    self.playback.layer.cornerRadius = 22;
    [self.playback addTarget:self action:@selector(togglePlayback) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playback];
}

- (void)setDemoVisible:(BOOL)visible {
    if (_demoVisible == visible) return;
    _demoVisible = visible;
    if (visible) {
        TutorialWiringScene *scene = [TutorialWiringScene sceneWithSize:demoSize];
        BOOL reducedMotion = UIAccessibilityIsReduceMotionEnabled();
        if (reducedMotion) [scene advanceBy:finishTime];
        [self.canvas presentScene:scene];
        // The view must still draw the first frame, even when the scene is paused.
        scene.paused = reducedMotion;
        [self updatePlaybackButton];
    } else {
        [self.canvas presentScene:nil];
    }
}

- (void)togglePlayback {
    TutorialWiringScene *scene = (TutorialWiringScene *)self.canvas.scene;
    if (scene.paused && scene.elapsed >= finishTime) [scene resetCircuit];
    scene.previousTime = 0;
    scene.paused = !scene.paused;
    [self updatePlaybackButton];
}

- (void)updatePlaybackButton {
    BOOL paused = self.canvas.scene.paused;
    self.playback.accessibilityLabel = paused ? @"Play demonstration" : @"Pause demonstration";
    [self.playback setImage:[UIImage systemImageNamed:paused ? @"play.fill" : @"pause.fill"] forState:UIControlStateNormal];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    LayoutTutorialPage(self.view, self.canvas, self.descriptionLabel);
    CGRect frame = self.canvas.frame;
    self.playback.frame = CGRectMake(CGRectGetMaxX(frame) - 54, CGRectGetMinY(frame) + 10, 44, 44);
}
@end
