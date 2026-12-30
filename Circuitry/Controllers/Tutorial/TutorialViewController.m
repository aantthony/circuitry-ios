//
//  TutorialViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 9/09/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "TutorialViewController.h"
#import "StyleManager.h"

@interface TutorialViewController () <UIScrollViewDelegate>
@property (weak, nonatomic) IBOutlet UIButton *button;
@property (weak, nonatomic) IBOutlet UIScrollView *scrollView;
@property (weak, nonatomic) IBOutlet UIPageControl *pageControl;
@property (nonatomic) CAGradientLayer *shade;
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

    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    _scrollView.contentSize = CGSizeMake(pageCount * width, height);
    
    for(int i = 0; i < pageCount; i++) {
        UIViewController *v1 = [self viewControllerAtIndex:i storyboard:self.storyboard];
        [self addChildViewController:v1];
        v1.view.backgroundColor = [UIColor clearColor];
        v1.view.frame = CGRectMake(i * width, 0, width, height);
        [_scrollView addSubview:v1.view];
        [v1 didMoveToParentViewController:self];
    }
    
    [self updateButtonTitle];
}

- (void)updateButtonTitle {
    CGFloat width = self.view.bounds.size.width;
    if (width <= 0) return;
    CGFloat position = MIN(pageCount - 1, MAX(0, self.scrollView.contentOffset.x / width));
    NSString *title = round(position) == pageCount - 1 ? @"Get Started" : @"Next";
    if (![self.button.currentTitle isEqualToString:title]) {
        [self.button setTitle:title forState:UIControlStateNormal];
    }
}

- (IBAction)changePageControl:(id)sender {
    [UIView animateWithDuration:0.4 animations:^{
        CGFloat x = self.pageControl.currentPage * self.view.bounds.size.width;
        self.scrollView.contentOffset = CGPointMake(x, 0);
    }];
}

- (void) configureSubviewLayouts {
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    self.shade.frame = self.view.bounds;
    
    _scrollView.frame = CGRectMake(0, 0, width, height);
    _scrollView.contentSize = CGSizeMake(pageCount * width, height);
    
    for(int i = 0; i < pageCount; i++) {
        UIView *v = self.childViewControllers[i].view;
        v.frame = CGRectMake(i * width, 0, width, MAX(0, height - 120 - self.view.safeAreaInsets.bottom));
    }
    
    CGFloat x = _pageControl.currentPage * self.view.bounds.size.width;
    _scrollView.contentOffset = CGPointMake(x, 0);
}

- (void) scrollViewDidEndScrollingAnimation:(UIScrollView *)scrollView {
    _pageControl.currentPage = _scrollView.contentOffset.x / self.view.bounds.size.width;
}

- (void) scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    _pageControl.currentPage = _scrollView.contentOffset.x / self.view.bounds.size.width;
}

- (void) scrollViewDidScroll:(UIScrollView *)scrollView {
    [self updateButtonTitle];
}

- (void) viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    [self configureSubviewLayouts];
}
- (void) viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self configureSubviewLayouts];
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
