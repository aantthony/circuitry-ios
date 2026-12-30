//
//  ToolbeltItemTableViewCell.m
//  Circuitry
//
//  Created by Anthony Foster on 7/07/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "ToolbeltItemTableViewCell.h"
#import "StyleManager.h"
#import "Viewport.h"
@interface ToolbeltItemTableViewCell() 
@property (weak, nonatomic) IBOutlet UIImageView *image;
@property (weak, nonatomic) IBOutlet UILabel *label;
@property (weak, nonatomic) IBOutlet UILabel *subtitle;
@end

@implementation ToolbeltItemTableViewCell

- (void)awakeFromNib {
    [super awakeFromNib];
    self.backgroundColor = UIColor.clearColor;
    self.selectedBackgroundView = [[UIView alloc] init];
    self.selectedBackgroundView.backgroundColor = [StyleManager rgb:0xEAF1FF];
    self.label.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.label.adjustsFontSizeToFitWidth = YES;
    self.label.minimumScaleFactor = 0.8;
    self.subtitle.font = [UIFont systemFontOfSize:12];
    self.subtitle.textColor = StyleManager.secondaryInk;
    self.subtitle.numberOfLines = 2;
    self.image.contentMode = UIViewContentModeScaleAspectFit;
    self.image.tintColor = StyleManager.accent;
    self.image.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:24];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width - (self.image.hidden ? 24 : 108);
    self.label.frame = CGRectMake(16, 11, width, 22);
    self.subtitle.frame = CGRectMake(16, 32, width, 30);
}

- (void)configureForToolbeltItem:(ToolbeltItem *)item {
    self.label.text = item.name;
    self.label.textColor = item.isAvailable ? StyleManager.ink : self.subtitle.textColor;
    self.subtitle.text = item.isAvailable ? item.subtitle :
        [NSString stringWithFormat:@"Solve problem %lu", (unsigned long)item.level];
    self.image.hidden = !item.isAvailable;
    self.accessoryView = item.isAvailable ? nil : [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.fill"]];
    self.accessoryView.tintColor = self.subtitle.textColor;
    self.selectionStyle = item.isAvailable ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    self.image.image = item.isAvailable ? ([Viewport componentPreview:item.type] ?: item.image) : nil;
}
@end
