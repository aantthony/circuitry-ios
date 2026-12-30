//
//  CircuitListControllerViewController.m
//  Circuitry
//
//  Created by Anthony Foster on 7/02/2014.
//  Copyright (c) 2014 Circuitry. All rights reserved.
//

#import "CircuitListViewController.h"
#import "StyleManager.h"
#import "CircuitSounds.h"
#import "Viewport.h"

#import "CircuitDocument.h"
#import "ProblemSet.h"
#import "AppDelegate.h"
#import "CircuitCollectionViewCell.h"

//#import "OpenDocumentFromDocumentsListSegue.h"

#import "TransitionFromDocumentListToDocument.h"

#import "CircuitDocumentViewController.h"
#import "ViewController.h"

#import <MessageUI/MFMailComposeViewController.h>

@interface DocumentListItem : NSObject
@property (nonatomic) NSURL *url;
@property (nonatomic) NSString *title;
@property (nonatomic) NSDate *lastModified;
@property (nonatomic) NSDate *created;
@property (nonatomic) UIImage *image;

@end
@implementation DocumentListItem
- (id) initWithURL: (NSURL *)url; {
    self = [super init];
    _url = url;
    NSInputStream *stream = [[NSInputStream alloc] initWithURL:[url URLByAppendingPathComponent:@"package.json"]];
    [stream open];
    NSDictionary *package = [NSJSONSerialization JSONObjectWithStream:stream options:0 error:NULL];
    _title = package[@"title"];
    
    NSDictionary* properties = [[NSFileManager defaultManager]
                                attributesOfItemAtPath:url.path
                                error:NULL];
    
    _lastModified = [properties objectForKey:NSFileModificationDate];
    _created      = [properties objectForKey:NSFileCreationDate];

    return self;
}

- (UIImage *) image {
    if (!_image) {
        _image = [UIImage imageWithContentsOfFile:[_url URLByAppendingPathComponent:@"screenshot.png"].path];
    }
    return _image;
}

@end

static CGFloat LibraryMargin(CGFloat width) {
    return width < 600 ? 16 : 36;
}

@interface CircuitLibraryHeader : UICollectionReusableView
@property (nonatomic) UILabel *title;
@property (nonatomic) UILabel *detail;
@property (nonatomic) UIProgressView *progress;
@end

@implementation CircuitLibraryHeader
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _title = [[UILabel alloc] init];
        _title.textColor = StyleManager.ink;
        _title.accessibilityTraits = UIAccessibilityTraitHeader;
        _detail = [[UILabel alloc] init];
        _detail.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
        _detail.textColor = StyleManager.secondaryInk;
        _progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _progress.progressTintColor = StyleManager.signal;
        _progress.trackTintColor = [StyleManager rgb:0xDCE5EE];
        _progress.isAccessibilityElement = NO;
        [self addSubview:_title];
        [self addSubview:_detail];
        [self addSubview:_progress];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    CGFloat margin = LibraryMargin(width);
    BOOL compact = width < 500;
    self.title.font = [UIFont systemFontOfSize:compact ? 26 : 34 weight:UIFontWeightBold];
    self.title.frame = CGRectMake(margin, compact ? 10 : 28, width - 2 * margin, 44);
    self.detail.textAlignment = compact ? NSTextAlignmentLeft : NSTextAlignmentRight;
    self.detail.frame = CGRectMake(margin, compact ? 54 : (self.progress.hidden ? 39 : 31), width - 2 * margin, 22);
    self.progress.frame = CGRectMake(width - margin - 140, compact ? 64 : 62, 140, 4);
}
@end

@interface CircuitListViewController () <UIViewControllerTransitioningDelegate, UINavigationControllerDelegate, MFMailComposeViewControllerDelegate, CircuitDocumentViewControllerDelegate>
@property (nonatomic) NSMutableArray *circuits;
@property (nonatomic) ProblemSet *problemSet;
@property (nonatomic) ViewController *documentViewController;
@property (nonatomic) NSIndexPath *actionSheetIndexPath;
@property (nonatomic) CGRect selectionRect;
@property (strong, nonatomic) IBOutlet UIBarButtonItem *createButton;
@property (nonatomic) BOOL openDocumentAnimationShouldFadeIn;
@property (weak, nonatomic) IBOutlet UISegmentedControl *segmentControl;
@property (nonatomic) CircuitDocument *presentingDocument;
@property (nonatomic) BOOL displayingProblems;
@end

@implementation CircuitListViewController

-(NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return 1;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    if (_displayingProblems) {
        return _problemSet.problems.count;
    } else {
        return _circuits.count + 1;
    }
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
    CircuitLibraryHeader *header = [collectionView dequeueReusableSupplementaryViewOfKind:kind
        withReuseIdentifier:@"CircuitListHeader" forIndexPath:indexPath];
    header.title.text = self.displayingProblems ? @"Logic problems" : @"My circuits";
    if (self.displayingProblems) {
        NSInteger completed = 0;
        for (ProblemSetProblemInfo *problem in self.problemSet.problems) {
            if (problem.isCompleted) completed++;
        }
        NSUInteger count = self.problemSet.problems.count;
        header.detail.text = [NSString stringWithFormat:@"%ld of %lu solved", (long)completed, (unsigned long)count];
        header.progress.progress = count ? (float)completed / count : 0;
    } else {
        header.detail.text = self.circuits.count == 1 ? @"1 circuit" :
            [NSString stringWithFormat:@"%lu circuits", (unsigned long)self.circuits.count];
    }
    header.progress.hidden = !self.displayingProblems;
    return header;
}

- (void) createAndOpenNewDocumentWithURL:(NSURL *)url {
    
    NSURL *path = [[NSBundle mainBundle] URLForResource:@"blank" withExtension:@"json"];
    NSInputStream *stream = [NSInputStream inputStreamWithURL:path];
    [stream open];
    Circuit *circuit = [[Circuit alloc] initWithPackage:[NSJSONSerialization JSONObjectWithStream:stream options:0 error:nil] items:@[]];
    
    CircuitDocument *doc = [[CircuitDocument alloc] initWithFileURL:url];
    doc.circuit = circuit;
    // Give our new document a name:
    
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    
    static NSString *kLastBlankName = @"LastBlankName";
    
    NSInteger lastBlankNameIndex = [defaults integerForKey:kLastBlankName];
    lastBlankNameIndex++;
    doc.circuit.title = [NSString stringWithFormat:@"Blank %li", (long)lastBlankNameIndex];
    [defaults setInteger:lastBlankNameIndex forKey:kLastBlankName];
    
    self.presentingDocument = doc;
    [doc saveToURL:doc.fileURL forSaveOperation:UIDocumentSaveForCreating completionHandler:^(BOOL success) {
        [self performSegueWithIdentifier:@"presentDocument" sender:self];
    }];
}

- (void)showDocumentOpenErrorForDocument:(CircuitDocument *)document {
    NSString *message = document.loadError.localizedDescription ?: @"This circuit could not be opened.";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Could Not Open Circuit" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void) openProblem: (ProblemSetProblemInfo *) problemInfo {
    self.presentingDocument = [[CircuitDocument alloc] initWithFileURL:problemInfo.documentURL];
    self.presentingDocument.problemInfo = problemInfo;
    [self.presentingDocument openWithCompletionHandler:^(BOOL success){
        if (!success || !self.presentingDocument.circuit) {
            [self showDocumentOpenErrorForDocument:self.presentingDocument];
            self.presentingDocument = nil;
            return;
        }
        [self performSegueWithIdentifier:@"presentDocument" sender:self];
    }];
}

- (CircuitDocument *) circuitDocumentViewController:(CircuitDocumentViewController *)viewController nextDocumentAfterDocument:(CircuitDocument *)document {
    ProblemSetProblemInfo *info = document.problemInfo;
    [document.problemInfo.set didCompleteProblem:info];
    [self.collectionView reloadData];
    ProblemSetProblemInfo *nextInfo = [info.set problemAfterProblem:info];
    if (!nextInfo) return nil;
    CircuitDocument *next = [[CircuitDocument alloc] initWithFileURL:nextInfo.documentURL];
    next.problemInfo = nextInfo;
    
    [next openWithCompletionHandler:nil];
    
    return next;
}

- (void) circuitDocumentViewController:(CircuitDocumentViewController *)viewController didFinish:(CircuitDocument *)sender {
    CircuitDocument *doc = viewController.document;
    self.presentingDocument = doc;
    NSLog(@"Unsaved changes: %@", doc.hasUnsavedChanges ? @"YES" : @"NO");
    
    
    if (!doc.isProblem && doc.needsScreenshotUpdate) {
        [doc useScreenshot: viewController.snapshot];
    }
    
    [doc closeWithCompletionHandler:^(BOOL success) {
        [self reloadCircuitListData];
        [self.collectionView reloadData];
    }];
}

- (void) openDocumentItem:(DocumentListItem *)documentListItem {
    self.presentingDocument = [[CircuitDocument alloc] initWithFileURL:documentListItem.url];
    [self.presentingDocument openWithCompletionHandler:^(BOOL success){
        if (!success || !self.presentingDocument.circuit) {
            [self showDocumentOpenErrorForDocument:self.presentingDocument];
            self.presentingDocument = nil;
            return;
        }
        [self performSegueWithIdentifier:@"presentDocument" sender:self];
    }];
}

- (void) prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender {
    if ([segue.identifier isEqualToString:@"presentDocument"]) {
        
        CircuitDocumentViewController *controller = [segue destinationViewController];
        controller.delegate = self;
        controller.document = _presentingDocument;
    }
}


- (IBAction) createDocument:(id)sender {
    if (_displayingProblems) return;
    
    NSString *_id = [MongoID stringWithId:[MongoID id]];
    NSURL *url = [[(AppDelegate *)[UIApplication sharedApplication].delegate documentsDirectory] URLByAppendingPathComponent:[NSString stringWithFormat:@"%@.circuit", _id]];
    
    int index = 0;
    
    NSIndexPath *indexPath = [NSIndexPath indexPathForRow:index + 1 inSection:0];
    
    [self.collectionView performBatchUpdates:^{
        
        NSArray *selectedItemsIndexPaths = @[indexPath];
        
        DocumentListItem *item = [[DocumentListItem alloc] initWithURL:url];
        [self.circuits insertObject:item atIndex:index];
        [self.collectionView insertItemsAtIndexPaths:selectedItemsIndexPaths];

    } completion:^(BOOL finished) {
        CircuitCollectionViewCell *cell = (CircuitCollectionViewCell *) [self.collectionView cellForItemAtIndexPath:indexPath];
        self.selectionRect = [self.view convertRect:cell.imageView.frame fromView:cell];
        [self createAndOpenNewDocumentWithURL:url];
    }];
}

- (void) collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
//    [collectionView deselectItemAtIndexPath:indexPath animated:YES];
    if (!_displayingProblems) {
        if (indexPath.row) {
            DocumentListItem *item = [_circuits objectAtIndex:indexPath.row - 1];
            CircuitCollectionViewCell *cell = (CircuitCollectionViewCell *) [collectionView cellForItemAtIndexPath:indexPath];
            _selectionRect = [self.view convertRect:cell.imageView.frame fromView:cell];
            _openDocumentAnimationShouldFadeIn = NO;
            [self openDocumentItem:item];
        } else {
            CircuitCollectionViewCell *cell = (CircuitCollectionViewCell *) [collectionView cellForItemAtIndexPath:indexPath];
            _selectionRect = [self.view convertRect:cell.imageView.frame fromView:cell];
            _openDocumentAnimationShouldFadeIn = YES;
            [self createDocument:collectionView];
        }
    } else {
        ProblemSetProblemInfo *item = [_problemSet.problems objectAtIndex:indexPath.row];
        CircuitCollectionViewCell *cell = (CircuitCollectionViewCell *) [collectionView cellForItemAtIndexPath:indexPath];
        if (!item.isAccessible) {
            return;
        }
        _selectionRect = [self.view convertRect:cell.imageView.frame fromView:cell];
        _openDocumentAnimationShouldFadeIn = NO;
        [self openProblem:item];
    }
}

- (void) setDisplayingProblems:(BOOL)displayingProblems {
    _displayingProblems = displayingProblems;
    self.segmentControl.selectedSegmentIndex = displayingProblems ? 0 : 1;
    self.createButton.enabled = !displayingProblems;
    self.navigationItem.leftBarButtonItem = displayingProblems ? nil : self.createButton;
    self.title = displayingProblems ? @"Problems" : @"Playground";
    [self.collectionView reloadData];
}

- (IBAction)didChangeCircuitsProblemsSegment:(UISegmentedControl *)sender {
    if (sender.selectedSegmentIndex == 0) {
        self.displayingProblems = YES;
    } else {
        self.displayingProblems = NO;
    }
}

- (IBAction) didLongPress:(UILongPressGestureRecognizer *)sender {
    if (sender.state == UIGestureRecognizerStateBegan) {
        if (!_displayingProblems) {
            _actionSheetIndexPath = [self.collectionView indexPathForItemAtPoint: [sender locationInView:self.collectionView]];
            if (_actionSheetIndexPath == nil) return;
            CircuitCollectionViewCell *cell = (CircuitCollectionViewCell *) [self.collectionView cellForItemAtIndexPath:_actionSheetIndexPath];
            CGRect rect = [self.view convertRect:cell.imageView.frame fromView:cell];
            UIAlertController *actionSheet = [UIAlertController alertControllerWithTitle:cell.textLabel.text message:nil preferredStyle:UIAlertControllerStyleActionSheet];
            [actionSheet addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
                [self confirmDeleteSelectedCircuit];
            }]];
            [actionSheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            actionSheet.popoverPresentationController.sourceView = self.view;
            actionSheet.popoverPresentationController.sourceRect = rect;
            [self presentViewController:actionSheet animated:YES completion:nil];
        }
    }
}

- (void)confirmDeleteSelectedCircuit {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Delete Circuit" message:@"Are you sure you want to delete this circuit?" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self.collectionView performBatchUpdates:^{
            NSArray *selectedItemsIndexPaths = @[self.actionSheetIndexPath];
            [self deleteItemsFromDataSourceAtIndexPaths:selectedItemsIndexPaths];
            [self.collectionView deleteItemsAtIndexPaths:selectedItemsIndexPaths];
        } completion:nil];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void) deleteURL:(NSURL *)fileURL {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(void) {
        NSFileCoordinator* fileCoordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
        [fileCoordinator coordinateWritingItemAtURL:fileURL options:NSFileCoordinatorWritingForDeleting
                                              error:nil byAccessor:^(NSURL* writingURL) {
                                                  NSFileManager* fileManager = [NSFileManager defaultManager];
                                                  NSLog(@"Delete %@", writingURL);
                                                  [fileManager removeItemAtURL:writingURL error:nil];
                                              }];
    });
}

-(void)deleteItemsFromDataSourceAtIndexPaths:(NSArray  *)itemPaths {
    NSMutableIndexSet *indexSet = [NSMutableIndexSet indexSet];
    for (NSIndexPath *itemPath  in itemPaths) {
        if (itemPath.row == 0) {
            [[NSException exceptionWithName:@"Could not remove \"Create Circuit\" item from list" reason:nil userInfo:nil] raise];
        }
        long index = itemPath.row - 1;
        DocumentListItem *item = [_circuits objectAtIndex:index];
        [self deleteURL:item.url];
        [indexSet addIndex:index];
    }
    [_circuits removeObjectsAtIndexes:indexSet];
}

- (NSString *) versionString {
    return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
}

- (void) showSendFeedback {
    MFMailComposeViewController* controller = [[MFMailComposeViewController alloc] init];
    controller.mailComposeDelegate = self;
    [controller setSubject:[NSString stringWithFormat:@"Circuitry v%@: Feedback", self.versionString]];
    [controller setToRecipients:@[@"feedback@circuitry.io"]];
    
    if (controller) {
        [self presentViewController:controller animated:YES completion:nil];
    }
    
}

- (void) showSourceCode {
    NSURL *url = [NSURL URLWithString:@"https://github.com/aantthony/circuitry-ios"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

- (void)mailComposeController:(MFMailComposeViewController *)controller didFinishWithResult:(MFMailComposeResult)result error:(NSError *)error {
    [controller dismissViewControllerAnimated:YES completion:nil];
}

- (UIMenu *)optionsMenu {
    __weak typeof(self) weakSelf = self;
    UIImage *speaker = [UIImage systemImageNamed:CircuitSounds.enabled ? @"speaker.wave.2" : @"speaker.slash"];
    UIAction *sounds = [UIAction actionWithTitle:@"Sound Effects" image:speaker identifier:nil handler:^(UIAction *action) {
        CircuitSounds.enabled = !CircuitSounds.enabled;
        weakSelf.navigationItem.rightBarButtonItem.menu = [weakSelf optionsMenu];
    }];
    sounds.state = CircuitSounds.enabled ? UIMenuElementStateOn : UIMenuElementStateOff;
    return [UIMenu menuWithChildren:@[
        [UIAction actionWithTitle:@"About Circuitry" image:[UIImage systemImageNamed:@"info.circle"] identifier:nil handler:^(UIAction *action) {
            [weakSelf performSegueWithIdentifier:@"ShowTutorialAgain" sender:action];
        }],
        sounds,
        [UIAction actionWithTitle:@"Send Feedback" image:[UIImage systemImageNamed:@"envelope"] identifier:nil handler:^(UIAction *action) {
            [weakSelf showSendFeedback];
        }],
        [UIAction actionWithTitle:@"Source Code on GitHub" image:[UIImage systemImageNamed:@"chevron.left.forwardslash.chevron.right"] identifier:nil handler:^(UIAction *action) {
            [weakSelf showSourceCode];
        }],
        [UIAction actionWithTitle:@"Legal & Attributions" image:[UIImage systemImageNamed:@"doc.text"] identifier:nil handler:^(UIAction *action) {
            [weakSelf performSegueWithIdentifier:@"ShowBoringInfo" sender:action];
        }]
    ]];
}

#pragma mark -
#pragma mark UICollectionViewDataSource methods

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    if (!_displayingProblems) {
        if (indexPath.row == 0) {
            CircuitCollectionViewCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"CircuitCreatePrototypeCell" forIndexPath:indexPath];
            cell.imageView.contentMode = UIViewContentModeCenter;
            cell.imageView.backgroundColor = [StyleManager rgb:0xEAF1FF];
            cell.imageView.tintColor = StyleManager.accent;
            cell.imageView.image = [UIImage systemImageNamed:@"plus.circle" withConfiguration:
                [UIImageSymbolConfiguration configurationWithPointSize:48 weight:UIImageSymbolWeightMedium]];
            return cell;
        }
        
        CircuitCollectionViewCell *cell = [self.collectionView dequeueReusableCellWithReuseIdentifier:@"CircuitListPrototypeCell" forIndexPath:indexPath];
        
        DocumentListItem *item = [_circuits objectAtIndex:indexPath.row - 1];
        
        cell.textLabel.text = item.title;
        if (!cell.textLabel.text.length) {
            cell.textLabel.text = @"Untitled";
        }
        [cell configureProblemNumber:0 completed:NO enabled:YES];
        cell.imageView.image = item.image ?: [UIImage imageNamed:@"blank"];
        return cell;
    } else {
        CircuitCollectionViewCell *cell = [self.collectionView dequeueReusableCellWithReuseIdentifier:@"CircuitListPrototypeCell" forIndexPath:indexPath];
        
        ProblemSetProblemInfo *item = [_problemSet.problems objectAtIndex:indexPath.row];
        cell.textLabel.text = item.title;
        cell.imageView.image = [UIImage imageNamed:item.imageName] ?: [Viewport problemPreview:item.documentURL];
        [cell configureProblemNumber:indexPath.item + 1 completed:item.isCompleted enabled:item.isAccessible];
        return cell;
    }
    
}

- (BOOL) collectionView:(UICollectionView *)collectionView shouldSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    if (_displayingProblems) {
        ProblemSetProblemInfo *item = _problemSet.problems[indexPath.row];
        if (!item.isAccessible) return NO;
    }
    return YES;
}
- (IBAction)didSwipe:(UISwipeGestureRecognizer *)sender {
    // Disabled, as it is a bit confusing. It would need animation, which means not using a UICollectionViewControler...
    return;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.transitioningDelegate = self;
    self.navigationItem.rightBarButtonItem.menu = [self optionsMenu];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = @"More options";
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.collectionView.backgroundColor = StyleManager.paper;
    [self.collectionView registerClass:CircuitLibraryHeader.class
           forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"CircuitListHeader"];
    self.segmentControl.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.segmentControl.selectedSegmentTintColor = UIColor.whiteColor;
    [self.segmentControl setTitleTextAttributes:@{NSForegroundColorAttributeName: StyleManager.accent} forState:UIControlStateSelected];
    [self.segmentControl setTitleTextAttributes:@{NSForegroundColorAttributeName: StyleManager.secondaryInk} forState:UIControlStateNormal];
    self.displayingProblems = YES;
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    UICollectionViewFlowLayout *layout = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
    UIEdgeInsets insets = self.collectionView.adjustedContentInset;
    CGFloat width = self.collectionView.bounds.size.width - insets.left - insets.right;
    CGFloat margin = LibraryMargin(width);
    CGFloat gap = width < 600 ? 12 : 20;
    CGFloat available = width - 2 * margin;
    NSInteger columns = MAX(1, floor((available + gap) / (200 + gap)));
    CGFloat itemWidth = floor((available + gap) / columns) - gap;
    if (itemWidth <= 0) return;
    layout.minimumInteritemSpacing = gap;
    layout.minimumLineSpacing = gap;
    layout.sectionInset = UIEdgeInsetsMake(0, margin, 32, margin);
    layout.headerReferenceSize = CGSizeMake(width, 100);
    layout.itemSize = CGSizeMake(itemWidth, itemWidth + 64);
}

- (void) viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.navigationController.delegate = self;
}

#pragma mark - Navigation Controller Delegate

- (id<UIViewControllerAnimatedTransitioning>)navigationController:(UINavigationController *)navigationController
                                  animationControllerForOperation:(UINavigationControllerOperation)operation
                                               fromViewController:(UIViewController *)fromVC
                                                 toViewController:(UIViewController *)toVC {
    // Check if we're transitioning from this view controller to a DSLSecondViewController
    if (fromVC == self && [toVC isKindOfClass:[ViewController class]]) {
        TransitionFromDocumentListToDocument *delegate = [[TransitionFromDocumentListToDocument alloc] init];
        delegate.originatingRect = _selectionRect;
        delegate.fadeIn = _openDocumentAnimationShouldFadeIn;
        return delegate;
    }
    
    if ([fromVC isKindOfClass:[ViewController class]]) {
        TransitionFromDocumentListToDocument *delegate = [[TransitionFromDocumentListToDocument alloc] init];
        delegate.reverse = YES;
        delegate.originatingRect = _selectionRect;
        if (_openDocumentAnimationShouldFadeIn) {
//            ViewController * controller = (ViewController *) fromVC;
//            NSURL *url = controller.document.fileURL;
//            NSString *urlPath = url.path;
            
            CircuitCollectionViewCell * cell = nil;
            delegate.originatingRect = [self.view convertRect:cell.imageView.frame fromView:cell];
            
        }
        return delegate;
    }

    return nil;
}

//
//#pragma mark - Transitioning Delegate (Modal)
//-(id<UIViewControllerAnimatedTransitioning>)animationControllerForPresentedController:(UIViewController *)presented presentingController:(UIViewController *)presenting sourceController:(UIViewController *)source {
//    _modalAnimationController.type = AnimationTypePresent;
//    return _modalAnimationController;
//}
//
//-(id<UIViewControllerAnimatedTransitioning>)animationControllerForDismissedController:(UIViewController *)dismissed {
//    _modalAnimationController.type = AnimationTypeDismiss;
//    return _modalAnimationController;
//}


- (void) viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadProblemListData];
    [self reloadCircuitListData];
    
    if (_segmentControl && _segmentControl.selectedSegmentIndex == 1) {
        self.displayingProblems = NO;
    } else {
        self.displayingProblems = YES;
    }
    // TODO: This only needs to be called when the data is reloaded (on initial launch, it loads automatically, making this call unecessary)
    [self.collectionView reloadData];
}

- (void) reloadProblemListData {
    self.problemSet = [ProblemSet mainSet];
}

- (void) reloadCircuitListData {
    __weak AppDelegate *delegate = (AppDelegate*) [UIApplication sharedApplication].delegate;
    NSURL *documentsDirectory = delegate.documentsDirectory;
    NSArray *localDocuments = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:documentsDirectory includingPropertiesForKeys:@[] options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    
    
    
    NSMutableArray *items = [NSMutableArray array];
    
    for (NSURL* fileURL in localDocuments) {
        DocumentListItem *item = [[DocumentListItem alloc] initWithURL:fileURL];
        [items addObject:item];
    }
    _circuits = [[items sortedArrayUsingComparator:^NSComparisonResult(DocumentListItem *obj1, DocumentListItem *obj2) {
        return [obj2.created compare: obj1.created];
    }] mutableCopy];
}


@end
