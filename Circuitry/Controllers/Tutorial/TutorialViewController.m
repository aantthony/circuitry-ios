//
//  TutorialViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 9/09/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "TutorialViewController.h"
#import "TutorialPage2ViewController.h"
#import "StyleManager.h"

void LayoutTutorialPage(UIView *page, UIView *illustration, UILabel *caption) {
    illustration.layer.cornerRadius = 22;
    illustration.layer.cornerCurve = kCACornerCurveContinuous;
    illustration.clipsToBounds = YES;
    CGRect bounds = page.safeAreaLayoutGuide.layoutFrame;
    CGFloat width = bounds.size.width, height = bounds.size.height;
    CGFloat fontSize = height < 600 ? 20 : 24;
    caption.font = [UIFont fontWithName:@"Avenir-Book" size:fontSize] ?: [UIFont systemFontOfSize:fontSize];
    CGFloat textWidth = MAX(1, MIN(width - 48, 520));
    CGFloat textHeight = ceil([caption sizeThatFits:CGSizeMake(textWidth, CGFLOAT_MAX)].height);
    CGFloat gap = height < 600 ? 20 : 40;
    CGFloat aspect = 16.0 / 9.0;
    CGFloat w = MAX(1, MIN(MIN(width - 64, 900), (height - textHeight - gap - 36) * aspect));
    CGFloat h = w / aspect;
    CGFloat top = CGRectGetMidY(bounds) - (h + gap + textHeight) / 2;
    illustration.frame = CGRectMake(CGRectGetMidX(bounds) - w / 2, top, w, h);
    caption.frame = CGRectMake(CGRectGetMidX(bounds) - textWidth / 2, top + h + gap, textWidth, textHeight);
}

@interface TutorialViewController () <UIScrollViewDelegate>
@property (weak, nonatomic) IBOutlet UIButton *button;
@property (weak, nonatomic) IBOutlet UIScrollView *scrollView;
@property (weak, nonatomic) IBOutlet UIPageControl *pageControl;
@property (nonatomic) CAGradientLayer *shade;
@property (nonatomic, weak) TutorialPage2ViewController *wiringPage;
@end

@implementation TutorialViewController

static int pageCount = 3;

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.shade = [CAGradientLayer layer];
    self.shade.colors = @[(id)[StyleManager rgb:0xE1EDFF].CGColor, (id)UIColor.whiteColor.CGColor];
    [self.view.layer insertSublayer:self.shade below:self.scrollView.layer];
    self.button.backgroundColor = StyleManager.accent;
    self.button.layer.cornerRadius = 27;
    self.button.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    [self.button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.pageControl.currentPageIndicatorTintColor = StyleManager.accent;
    self.pageControl.pageIndicatorTintColor = [StyleManager rgb:0xBECDE1];
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;

    for(int i = 0; i < pageCount; i++) {
        UIViewController *v1 = [self viewControllerAtIndex:i storyboard:self.storyboard];
        if ([v1 isKindOfClass:TutorialPage2ViewController.class]) self.wiringPage = (TutorialPage2ViewController *)v1;
        [self addChildViewController:v1];
        v1.view.backgroundColor = [UIColor clearColor];
        [_scrollView addSubview:v1.view];
        [v1 didMoveToParentViewController:self];
    }
    
    [self updateButtonTitle];
}

- (void)updateButtonTitle {
    NSString *title = self.pageControl.currentPage == pageCount - 1 ? @"Get Started" : @"Next";
    if (![self.button.currentTitle isEqualToString:title]) {
        [self.button setTitle:title forState:UIControlStateNormal];
    }
}

- (IBAction)changePageControl:(id)sender {
    [self updateButtonTitle];
    CGFloat x = self.pageControl.currentPage * self.scrollView.bounds.size.width;
    [self.scrollView setContentOffset:CGPointMake(x, 0) animated:YES];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    self.shade.frame = self.view.bounds;

    // Changing the button title can trigger layout in the middle of a swipe.
    // Only realign the pages when the viewport width actually changes.
    BOOL widthChanged = self.scrollView.contentSize.width != pageCount * width;
    NSInteger page = self.pageControl.currentPage;
    self.scrollView.frame = self.view.bounds;
    self.scrollView.contentSize = CGSizeMake(pageCount * width, height);
    CGFloat pageHeight = MAX(0, height - 120 - self.view.safeAreaInsets.bottom);
    for (NSInteger i = 0; i < pageCount; i++) {
        self.childViewControllers[i].view.frame = CGRectMake(i * width, 0, width, pageHeight);
    }
    if (widthChanged) {
        self.scrollView.contentOffset = CGPointMake(page * width, 0);
    }
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    CGFloat width = scrollView.bounds.size.width;
    if (width <= 0) return;
    self.wiringPage.demoVisible = fabs(scrollView.contentOffset.x / width - 1) < 0.99;
    if (!scrollView.dragging && !scrollView.decelerating) return;
    NSInteger page = lround(scrollView.contentOffset.x / width);
    self.pageControl.currentPage = MAX(0, MIN(pageCount - 1, page));
    [self updateButtonTitle];
}

- (UIStatusBarStyle) preferredStatusBarStyle {
    return UIStatusBarStyleDarkContent;
}

- (IBAction)continue:(id)sender {
    if (self.pageControl.currentPage < pageCount - 1) {
        self.pageControl.currentPage++;
        [self changePageControl:self.pageControl];
        return;
    }
    [self.delegate tutorialViewController:self didFinishWithResult:YES];
    
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (UIViewController *)viewControllerAtIndex:(NSUInteger)index storyboard:(UIStoryboard *)storyboard {
    
    if (index == 0) {
        return [storyboard instantiateViewControllerWithIdentifier:@"Tutorial-Page-1"];
    } else if (index == 1) {
        return [storyboard instantiateViewControllerWithIdentifier:@"Tutorial-Page-2"];
    } else if (index == 2) {
        return [storyboard instantiateViewControllerWithIdentifier:@"Tutorial-Page-3"];
    }
    return nil;
}

/*
#pragma mark - Navigation

// In a storyboard-based application, you will often want to do a little preparation before navigation
- (void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender
{
    // Get the new view controller using [segue destinationViewController].
    // Pass the selected object to the new view controller.
}
*/

@end
