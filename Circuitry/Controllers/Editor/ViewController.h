@class ImageAtlas;
@class CircuitDocument;
@class ToolbeltItem;
@class Viewport;
@protocol ViewControllerTutorialProtocol;
#import <UIKit/UIKit.h>
@interface ViewController : UIViewController <UIGestureRecognizerDelegate>

+ (ImageAtlas *) atlas;

@property (nonatomic) Viewport *viewport;
@property (nonatomic) CircuitDocument *document;
@property (nonatomic, readonly) UIBarButtonItem *undoBarButtonItem;
@property (nonatomic, readonly) UIBarButtonItem *redoBarButtonItem;
@property (nonatomic, readonly) NSArray<UIBarButtonItem *> *selectionBarButtonItems;
@property (nonatomic, weak) id <ViewControllerTutorialProtocol> tutorialDelegate;

// Gesture events:
- (IBAction) handlePanGesture:(UIPanGestureRecognizer *) recognizer;
- (IBAction) handleDragGateGesture:(UIPanGestureRecognizer *)sender;
- (IBAction) handleCreateGateGesture:(UIPanGestureRecognizer *)sender;
- (IBAction) handleCreateLinkGesture:(UILongPressGestureRecognizer *)sender;
- (IBAction) handlePinchGesture:(UIPinchGestureRecognizer *) recognizer;
- (IBAction) handleTapGesture:(UITapGestureRecognizer *)sender;
- (IBAction) handleLongPressObject:(UILongPressGestureRecognizer *)sender;

- (void) update;

- (void)addItem:(ToolbeltItem *)item;

- (void)placeItem:(ToolbeltItem *)item atPoint:(CGPoint)point;
- (UIImage *) snapshot;

@end




@protocol ViewControllerTutorialProtocol <NSObject>
- (CGRect)visibleCanvasRect;

- (void) viewControllerTutorial:(ViewController *)viewController didChange:(id)sender;
- (void) viewControllerTutorial:(ViewController *)viewController didTapBackground:(id)sender;

@optional
- (void)viewControllerSelectionDidChange:(ViewController *)viewController;

@end
