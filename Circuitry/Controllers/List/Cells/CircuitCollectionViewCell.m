//
//  CircuitCollectionViewCell.m
//  Circuitry
//
//  Created by Anthony Foster on 8/02/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "CircuitCollectionViewCell.h"

@interface CircuitCollectionViewCell ()
@property (nonatomic) UILabel *numberLabel;
@end

@implementation CircuitCollectionViewCell

- (void)awakeFromNib {
    [super awakeFromNib];
    self.contentView.layer.cornerRadius = 18;
    self.contentView.layer.cornerCurve = kCACornerCurveContinuous;
    self.contentView.clipsToBounds = YES;
    self.imageView.contentMode = UIViewContentModeScaleAspectFill;
    self.imageView.clipsToBounds = YES;
    self.textLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    self.textLabel.numberOfLines = 2;
    self.textLabel.textAlignment = NSTextAlignmentLeft;
    self.textLabel.adjustsFontSizeToFitWidth = YES;
    self.textLabel.minimumScaleFactor = 0.82;

    self.numberLabel = [[UILabel alloc] init];
    self.numberLabel.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightBold];
    self.numberLabel.isAccessibilityElement = NO;
    [self.contentView addSubview:self.numberLabel];
    self.tickView.contentMode = UIViewContentModeCenter;
    self.tickView.layer.cornerRadius = 16;
    [self configureProblemNumber:0 completed:NO enabled:YES];
}

- (void)configureProblemNumber:(NSInteger)number completed:(BOOL)completed enabled:(BOOL)enabled {
    self.enabled = enabled;
    UIColor *cyan = [UIColor colorWithRed:0.35 green:0.86 blue:1 alpha:1];
    UIColor *muted = [UIColor colorWithRed:0.62 green:0.73 blue:0.84 alpha:1];
    UIColor *mint = [UIColor colorWithRed:0.39 green:0.94 blue:0.74 alpha:1];
    UIColor *ink = [UIColor colorWithRed:0.05 green:0.11 blue:0.18 alpha:1];
    self.contentView.backgroundColor = [UIColor colorWithRed:0.095 green:0.17 blue:0.255 alpha:1];
    BOOL current = number && enabled && !completed;
    self.contentView.layer.borderWidth = current ? 2 : 1;
    self.contentView.layer.borderColor = current ? cyan.CGColor : [muted colorWithAlphaComponent:0.18].CGColor;
    self.numberLabel.text = number ? [NSString stringWithFormat:@"%02ld", (long)number] : nil;
    self.numberLabel.textColor = completed ? mint : (enabled ? cyan : muted);
    self.textLabel.textColor = enabled ? UIColor.whiteColor : [UIColor colorWithWhite:0.84 alpha:1];
    self.textLabel.accessibilityValue = completed ? @"Completed" : (enabled ? nil : @"Locked");
    self.textLabel.accessibilityTraits = enabled ? UIAccessibilityTraitStaticText :
        UIAccessibilityTraitNotEnabled | UIAccessibilityTraitStaticText;
    self.imageView.alpha = enabled ? 1 : 0.28;
    self.tickView.hidden = !number;
    NSString *icon = completed ? @"checkmark" : (enabled ? @"arrow.right" : @"lock.fill");
    self.tickView.image = [UIImage systemImageNamed:icon withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightBold]];
    self.tickView.backgroundColor = completed ? mint : (enabled ? cyan : ink);
    self.tickView.tintColor = enabled ? ink : muted;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat previewHeight = self.contentView.bounds.size.height - 64;
    self.imageView.frame = CGRectMake(0, 0, width, previewHeight);
    self.tickView.frame = CGRectMake(width - 44, 12, 32, 32);
    self.numberLabel.frame = CGRectMake(16, previewHeight, 26, 64);
    CGFloat inset = self.numberLabel.text ? 44 : 16;
    self.textLabel.frame = CGRectMake(inset, previewHeight, width - inset - 14, 64);
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.contentView.alpha = highlighted && self.enabled ? 0.7 : 1;
}

@end
