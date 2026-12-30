//
//  CircuitObjectListTableViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 6/07/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "CircuitObjectListTableViewController.h"
#import "StyleManager.h"
#import "ToolbeltItem.h"
#import "ToolbeltItemTableViewCell.h"
#import "CircuitDocument.h"
#import "ProblemSet.h"
#import "ProblemSetProblemInfo.h"

@interface CircuitObjectListTableViewController () <UISearchBarDelegate, UITableViewDragDelegate, UIGestureRecognizerDelegate>
@property (nonatomic) ToolbeltItem *dragItem;
@property (weak, nonatomic) IBOutlet UISearchBar *searchBar;
@property (nonatomic) CircuitDocument *document;

@property (nonatomic) BOOL isProblem;
@property (nonatomic) NSArray *items;
@property (nonatomic) NSArray *results;
@property (nonatomic) ProblemSet *set;
@end

@implementation CircuitObjectListTableViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.dragDelegate = self;
    self.tableView.dragInteractionEnabled = YES;
    // A quick pull toward the canvas should work before UIKit's drag lift delay.
    UIPanGestureRecognizer *placement = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragComponent:)];
    placement.maximumNumberOfTouches = 1;
    placement.delegate = self;
    [self.tableView addGestureRecognizer:placement];
    [self.tableView.panGestureRecognizer requireGestureRecognizerToFail:placement];
    self.tableView.backgroundColor = [UIColor whiteColor];
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 16, 0, 16);
    self.tableView.separatorColor = [StyleManager rgb:0xE0E7EF];
    self.tableView.rowHeight = 68;
    self.tableView.indicatorStyle = UIScrollViewIndicatorStyleBlack;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 76)];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 14, 210, 26)];
    title.text = @"Components";
    title.font = [UIFont systemFontOfSize:21 weight:UIFontWeightBold];
    title.textColor = StyleManager.ink;
    title.accessibilityTraits = UIAccessibilityTraitHeader;
    [header addSubview:title];
    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(16, 42, 210, 20)];
    hint.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    hint.textColor = StyleManager.accent;
    hint.text = @"Tap to add or drag to place";
    [header addSubview:hint];
    self.tableView.tableHeaderView = header;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    NSIndexPath *path = [self.tableView indexPathForRowAtPoint:[touch locationInView:self.tableView]];
    self.dragItem = path ? self.items[path.row] : nil;
    return self.dragItem.isAvailable;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    CGPoint velocity = [(UIPanGestureRecognizer *)gesture velocityInView:self.tableView];
    return velocity.x > fabs(velocity.y);
}

- (void)dragComponent:(UIPanGestureRecognizer *)pan {
    [self.delegate tableViewController:self dragItem:self.dragItem withPan:pan];
}

- (NSArray<UIDragItem *> *)tableView:(UITableView *)tableView itemsForBeginningDragSession:(id<UIDragSession>)session atIndexPath:(NSIndexPath *)indexPath {
    ToolbeltItem *item = self.items[indexPath.row];
    if (!item.isAvailable) return @[];
    session.localContext = self;
    UIDragItem *drag = [[UIDragItem alloc] initWithItemProvider:[[NSItemProvider alloc] init]];
    drag.localObject = item;
    return @[drag];
}

- (BOOL)tableView:(UITableView *)tableView dragSessionIsRestrictedToDraggingApplication:(id<UIDragSession>)session {
    return YES;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.tableView reloadData];
}

- (void) searchThroughData {
    self.results = nil;
    NSPredicate *predicate = [NSPredicate predicateWithFormat:@"name contains [search] %@", self.searchBar.text];
    self.results = [[self.items filteredArrayUsingPredicate:predicate] mutableCopy];
}

- (void) searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    [self searchThroughData];
}

- (NSArray *) allItems {
    return [ToolbeltItem all];
}

- (BOOL) hasCompletedProblemNumber:(NSUInteger) problemNumber {
    if (problemNumber == 0) return YES;
    
    if (problemNumber > _set.problems.count) {
        return NO;
    }
    ProblemSetProblemInfo *info = _set.problems[problemNumber - 1];
    return info.isCompleted;
}

- (void) configureItems {
    NSArray *allowedTypes = self.document.circuit.meta[@"toolbelt"];
    if (allowedTypes && [allowedTypes isKindOfClass:[NSArray class]]) {
        self.items = [self.allItems filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"type IN %@", allowedTypes]];
    } else {
        self.items = self.allItems;
    }

    // Notes are canvas annotations for free-form playground documents, not
    // components that can be used to solve a problem.
    if (self.isProblem) {
        self.items = [self.items filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"type != %@", @"note"]];
    }
    
    [self.items enumerateObjectsUsingBlock:^(ToolbeltItem *item, NSUInteger idx, BOOL *stop) {
        if (self.isProblem) {
            item.isAvailable = YES;
        } else {
            item.isAvailable = [self hasCompletedProblemNumber:item.level];
            if (!item.isAvailable) {
//                NSLog(@"%@ not available until completed level: %lu", item.type, (unsigned long)item.level);
            }
        }
    }];
    
    self.results = self.items;
    if (self.isViewLoaded && self.tableView.window) {
        [self.tableView reloadData];
    }
}

- (void) setDocument: (CircuitDocument *) document {
    _document = document;
    _isProblem = document.isProblem;
    if (!_isProblem) _set = [ProblemSet mainSet];
    [self configureItems];
}

#pragma mark - Table view data source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (tableView == self.tableView) {
        return _items.count;
    } else {
        [self searchThroughData];
        return _results.count;
    }
}


- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier = @"CircuitObjectItemIdentifier";
    ToolbeltItemTableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier forIndexPath:indexPath];

    if (!cell) {
        cell = (ToolbeltItemTableViewCell *)[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
    }
    
    if (tableView == self.tableView) {
        [cell configureForToolbeltItem: _items[indexPath.row]];
    } else {
        [cell configureForToolbeltItem: _results[indexPath.row]];
    }
    
    return cell;
}

- (void) tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    
    ToolbeltItem *item;
    
    if (tableView == self.tableView) {
        item = _items[indexPath.row];
    } else {
        item = _results[indexPath.row];
    }
    
    if (!item.isAvailable) {
        [self.tableView deselectRowAtIndexPath:indexPath animated:NO];
        return;
    }
    
    [self.tableView deselectRowAtIndexPath:indexPath animated:YES];
    
    [self.delegate tableViewController:self didStartCreatingObject:item];
}

@end
