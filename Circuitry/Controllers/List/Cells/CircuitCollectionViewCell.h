//
//  CircuitCollectionViewCell.h
//  Circuitry
//
//  Created by Anthony Foster on 8/02/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "CircuitListImageView.h"

@interface CircuitCollectionViewCell : UICollectionViewCell
@property (nonatomic) IBOutlet UILabel *textLabel;
@property (nonatomic) IBOutlet CircuitListImageView *imageView;
@property (nonatomic) IBOutlet UIImageView *tickView;
- (void)configureProblemNumber:(NSInteger)number completed:(BOOL)completed enabled:(BOOL)enabled;
@property (nonatomic, getter=isEnabled) BOOL enabled;
@end
