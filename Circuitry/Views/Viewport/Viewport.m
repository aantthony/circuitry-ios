#import "Viewport.h"
#import "StyleManager.h"
#import <SpriteKit/SpriteKit.h>

#import "CircuitDocument.h"

@interface Viewport()
@property (nonatomic) ImageAtlas *atlas;
@property (nonatomic) float highlightProgress;
@property (nonatomic) float highlightOutProgress;
@property (nonatomic) CGPoint highlightLinkLocation;
@property (nonatomic) CGPoint highlightOutLinkLocation;
@property (nonatomic, weak) SKScene *scene;
@property (nonatomic) SKSpriteNode *sceneBackground;
@property (nonatomic) SKShapeNode *sceneGrid;
@property (nonatomic) SKNode *sceneWorld;
@property (nonatomic) SKNode *sceneNotesLayer;
@property (nonatomic) SKNode *sceneLinksLayer;
@property (nonatomic) SKNode *sceneEditingLinkLayer;
@property (nonatomic) SKNode *sceneObjectsLayer;
@property (nonatomic) SKNode *sceneOverlayLayer;
@property (nonatomic) NSMutableDictionary<NSValue *, SKNode *> *sceneObjectNodes;
@property (nonatomic) NSMutableDictionary<NSValue *, SKNode *> *sceneLinkNodes;
@property (nonatomic) NSMutableDictionary<NSString *, SKNode *> *sceneNoteNodes;
@property (nonatomic) NSMutableDictionary<NSValue *, SKTexture *> *sceneTextures;
@property (nonatomic) NSMutableDictionary<NSString *, SKTexture *> *componentTextures;
@property (nonatomic) BOOL sceneContentNeedsUpdate;
@end

@implementation Viewport {
    // Group node that the addScene… builders emit into, with a monotonically
    // increasing local z so each group keeps painter's-order internally.
    SKNode *_sceneBuildTarget;
    CGFloat _sceneBuildZ;
}

// Preserve the world-space geometry used by saved circuits and gesture hit testing.
static SpriteTexturePos sevenSegment;
static const CGFloat gateWidth = 308;
static const CGFloat radius = 14.5;
static const CGFloat vSpacing = 33.0;

static CGFloat terminalHitRadius(void) {
    return radius + 36.0;
}

- (id)initWithAtlas:(ImageAtlas *)atlas {
    self = [super init];
    if (!self) return nil;

    _atlas = atlas;
    _highlightProgress = 10000.0;
    _highlightOutProgress = 10000.0;
    _sceneTextures = [NSMutableDictionary dictionary];
    _sceneObjectNodes = [NSMutableDictionary dictionary];
    _sceneLinkNodes = [NSMutableDictionary dictionary];
    _sceneNoteNodes = [NSMutableDictionary dictionary];
    _sceneContentNeedsUpdate = YES;

    CGFloat initialScale = 0.5;
    _translation = CGPointZero;
    _zoomScale = initialScale;

    sevenSegment = [atlas positionForSprite:@"7seg"];
    _componentTextures = [NSMutableDictionary dictionary];
    return self;
}

- (int)update:(NSTimeInterval)dt {
    BOOL changing = _highlightProgress <= 1 || _highlightOutProgress <= 1;
    if (changing) {
        _highlightProgress += 1.5 * dt;
        _highlightOutProgress += 2.0 * dt;
        return 1;
    }
    return 0;
}

static CGVector offsetForOutlet(CircuitProcess *process, int index) {
    CGVector result;
    result.dx = gateWidth - 45.0;
    if (process->numOutputs == 1) {
        result.dy = 30.0 + vSpacing + index * vSpacing * 2.0;
    } else {
        result.dy = 30.0 + index * vSpacing * 2.0;
    }
    return result;
}

static CGVector offsetForInlet(CircuitProcess *process, int index) {
    CGVector result;
    result.dx = 15.0;
    if (process->numInputs == 1) {
        result.dy = 30.0 + vSpacing + index * vSpacing * 2.0;
    } else {
        result.dy = 30.0 + index * vSpacing * 2.0;
    }
    return result;
}

static CGFloat distanceBetweenVectors(CGVector a, CGVector b) {
    return hypot(a.dx - b.dx, a.dy - b.dy);
}

- (void)didAttachLink:(CircuitLink *)link {
    _highlightProgress = 0.0;
    CGVector offset = offsetForInlet(link->target->type, link->targetIndex);
    _highlightLinkLocation = CGPointMake(link->target->pos.x + offset.dx + radius,
                                         link->target->pos.y + offset.dy + radius);
}

- (void)didDetachEditingLink {
    _highlightProgress = 10.0;
}

- (void)didBeginCreatingLink:(CircuitObject *)object outletIndex:(int)outletIndex {
    _highlightOutProgress = 0.0;
    CGVector offset = offsetForOutlet(object->type, outletIndex);
    _highlightOutLinkLocation = CGPointMake(object->pos.x + offset.dx + radius,
                                            object->pos.y + offset.dy + radius);
}

- (void)setSelectedObjectIDs:(NSSet<NSString *> *)selectedObjectIDs {
    _selectedObjectIDs = [selectedObjectIDs copy];
    [self setSceneContentNeedsUpdate];
}

- (void)setDocument:(CircuitDocument *)document {
    _document = document;
    self.translation = CGPointMake(document.circuit.viewCenterX, document.circuit.viewCenterY);
    self.sceneContentNeedsUpdate = YES;
}

- (CGPoint)unproject:(CGPoint)screenPosition {
    return CGPointMake((screenPosition.x - _translation.x) / _zoomScale,
                       (screenPosition.y - _translation.y) / _zoomScale);
}

- (int)findInletIndexAtOffset:(CGVector)offset attachedToObject:(CircuitObject *)object {
    if (object->type->numInputs == 0) return -1;

    int closest = -1;
    float dist = FLT_MAX;
    for(int i = 0; i < object->type->numInputs; i++) {
        CGFloat d = distanceBetweenVectors(offsetForInlet(object->type, i), offset);
        if (d < dist) {
            dist = d;
            closest = i;
        }
    }
    return closest;
}

- (int)findOutletIndexAtOffset:(CGVector)offset attachedToObject:(CircuitObject *)object {
    if (object->type->numOutputs == 0) return -1;

    int closest = -1;
    float dist = FLT_MAX;
    for(int i = 0; i < object->type->numOutputs; i++) {
        CGVector outletCenter = offsetForOutlet(object->type, i);
        outletCenter.dx += radius;
        outletCenter.dy += radius;
        CGFloat d = distanceBetweenVectors(outletCenter, offset);
        if (d < dist) {
            dist = d;
            closest = i;
        }
    }

    // The terminal sprite is deliberately given a larger touch target, but
    // empty space elsewhere on the gate must remain available for dragging.
    return dist <= terminalHitRadius() ? closest : -1;
}

- (CircuitLink *)findCircuitLinkAtOffset:(CGVector)offset attachedToObject:(CircuitObject *)object {
    int index = [self findInletIndexAtOffset:offset attachedToObject:object];
    if (index == -1) return NULL;
    CircuitLink *link = object->inputs[index];
    if (!link) return NULL;

    CGVector inletCenter = offsetForInlet(object->type, index);
    inletCenter.dx += radius;
    inletCenter.dy += radius;
    return distanceBetweenVectors(inletCenter, offset) <= terminalHitRadius() ? link : NULL;
}

static CGSize sizeOfObject(CircuitObject *object) {
    return [Viewport sizeForProcess:object->type];
}

+ (CGSize)sizeForProcess:(CircuitProcess *)process {
    int ports = MAX(process->numInputs, process->numOutputs);
    if (ports > 2) {
        int middleHeight = vSpacing * 2 * ports;
        return CGSizeMake(gateWidth, 40 + middleHeight);
    }
    return CGSizeMake(gateWidth, 159);
}

static CGRect momentaryButtonCapRect(CircuitObject *object) {
    CGSize objectSize = sizeOfObject(object);
    static const CGFloat hitDiameter = 132.0;
    static const CGFloat trailingTerminalArea = 70.0;
    static const CGFloat verticalOpticalOffset = -6.0;
    CGFloat usableWidth = objectSize.width - trailingTerminalArea;
    return CGRectMake(object->pos.x + (usableWidth - hitDiameter) * 0.5,
                      object->pos.y + (objectSize.height - hitDiameter) * 0.5 + verticalOpticalOffset,
                      hitDiameter,
                      hitDiameter);
}

- (CircuitObject *)findCircuitObjectAtPosition:(CGPoint)position {
    __block CircuitObject *o = NULL;
    Circuit *_circuit = self.document.circuit;
    [_circuit enumerateObjectsInReverseUsingBlock:^(CircuitObject *object, BOOL *stop) {
        CGSize size = sizeOfObject(object);
        CGRect frame = CGRectMake(object->pos.x, object->pos.y, size.width, size.height);
        if (CGRectContainsPoint(frame, position)) {
            o = object;
            *stop = YES;
        }
    }];
    return o;
}

- (BOOL)isPosition:(CGPoint)position onMomentaryButtonCap:(CircuitObject *)object {
    if (!object || object->type != &CircuitProcessPushButton) return NO;
    CGRect rect = momentaryButtonCapRect(object);
    CGFloat dx = (position.x - CGRectGetMidX(rect)) / (CGRectGetWidth(rect) * 0.5);
    CGFloat dy = (position.y - CGRectGetMidY(rect)) / (CGRectGetHeight(rect) * 0.5);
    return dx * dx + dy * dy <= 1.0;
}

- (CircuitObject *)findCircuitObjectNearPosition:(CGPoint)position {
    CircuitObject *a = [self findCircuitObjectAtPosition:position];
    if (a) return a;

    __block CircuitObject *o = NULL;
    float v = 60;
    Circuit *_circuit = self.document.circuit;
    [_circuit enumerateObjectsInReverseUsingBlock:^(CircuitObject *object, BOOL *stop) {
        CGSize size = sizeOfObject(object);
        CGRect expandedFrame = CGRectInset(CGRectMake(object->pos.x, object->pos.y, size.width, size.height), -v, -v);
        if (CGRectContainsPoint(expandedFrame, position)) {
            o = object;
            *stop = YES;
        }
    }];
    return o;
}

- (CircuitNote *)findNoteAtPosition:(CGPoint)position {
    for (CircuitNote *note in self.document.circuit.notes.reverseObjectEnumerator) {
        if (CGRectContainsPoint(note.frame, position)) {
            return note;
        }
    }
    return nil;
}

- (CGRect)resizeHandleRectForNote:(CircuitNote *)note {
    // Keep the interactive target a comfortable, predictable size on screen,
    // regardless of the current canvas zoom.
    CGFloat worldSize = 56.0 / MAX(_zoomScale, 0.001);
    worldSize = MIN(worldSize, MIN(note.frame.size.width, note.frame.size.height));
    return CGRectMake(CGRectGetMaxX(note.frame) - worldSize,
                      CGRectGetMaxY(note.frame) - worldSize,
                      worldSize, worldSize);
}

- (CircuitNote *)findNoteResizeHandleAtPosition:(CGPoint)position {
    for (CircuitNote *note in self.document.circuit.notes.reverseObjectEnumerator) {
        if (CGRectContainsPoint([self resizeHandleRectForNote:note], position)) {
            return note;
        }
    }
    return nil;
}

- (CGRect)rectForObject:(CircuitObject *)object inView:(UIView *)view {
    CGSize size = sizeOfObject(object);
    CGPoint origin = [self screenPointForWorldPoint:CGPointMake(object->pos.x, object->pos.y)];
    return CGRectMake(origin.x, origin.y, size.width * _zoomScale, size.height * _zoomScale);
}

- (CGRect)rectForNote:(CircuitNote *)note inView:(UIView *)view {
    return [self screenRectForWorldRect:note.frame];
}

- (void)translateBy:(CGVector)translation {
    _translation.x += translation.dx;
    _translation.y += translation.dy;
}

- (CGPoint)screenPointForWorldPoint:(CGPoint)point {
    return CGPointMake(point.x * _zoomScale + _translation.x,
                       point.y * _zoomScale + _translation.y);
}

- (CGRect)screenRectForWorldRect:(CGRect)rect {
    CGPoint origin = [self screenPointForWorldPoint:rect.origin];
    return CGRectMake(origin.x, origin.y, rect.size.width * _zoomScale, rect.size.height * _zoomScale);
}

#pragma mark - SpriteKit rendering

- (CGFloat)nextSceneContentZPosition {
    _sceneBuildZ += 0.0001;
    return _sceneBuildZ;
}

- (SKTexture *)sceneTextureForSprite:(SpriteTexturePos)position {
    if (position.twidth <= 0.0 || position.theight <= 0.0) return nil;

    CGRect cropRect = CGRectMake(position.u, position.v, position.twidth, position.theight);
    NSValue *key = [NSValue valueWithCGRect:cropRect];
    SKTexture *texture = self.sceneTextures[key];
    if (!texture) {
        UIImage *image = [self.atlas imageForSprite:position];
        if (!image) return nil;
        texture = [SKTexture textureWithImage:image];
        texture.filteringMode = SKTextureFilteringLinear;
        self.sceneTextures[key] = texture;
    }
    return texture;
}

- (void)addSceneSprite:(SpriteTexturePos)texturePosition atWorldPoint:(CGPoint)point {
    SKTexture *texture = [self sceneTextureForSprite:texturePosition];
    if (!texture) return;
    SKSpriteNode *sprite = [SKSpriteNode spriteNodeWithTexture:texture];
    sprite.size = CGSizeMake(texturePosition.width, texturePosition.height);
    sprite.position = CGPointMake(point.x + texturePosition.width * 0.5,
                                  point.y + texturePosition.height * 0.5);
    // sceneWorld flips UIKit's downward Y axis; flip bitmap content back.
    sprite.yScale = -1.0;
    sprite.zPosition = [self nextSceneContentZPosition];
    [_sceneBuildTarget addChild:sprite];
}

- (void)addSceneLinkFrom:(CGPoint)start to:(CGPoint)end active:(BOOL)isActive {
    CGFloat dx = (end.x - start.x) * 0.5;
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, start.x, start.y);
    CGPathAddCurveToPoint(path, NULL, start.x + dx, start.y,
                          end.x - dx, end.y, end.x, end.y);

    CGFloat width = MAX(3.5 / MAX(_zoomScale, 0.001), 8.0);
    NSArray<UIColor *> *colors = @[UIColor.whiteColor, isActive ? StyleManager.signal : StyleManager.secondaryInk];
    CGFloat widths[] = {width + 6, width};
    for (NSUInteger index = 0; index < colors.count; index++) {
        SKShapeNode *line = [SKShapeNode shapeNodeWithPath:path];
        line.strokeColor = colors[index];
        line.lineWidth = widths[index];
        line.lineCap = kCGLineCapRound;
        line.lineJoin = kCGLineJoinRound;
        line.zPosition = index;
        [_sceneBuildTarget addChild:line];
    }
    CGPathRelease(path);
}

- (void)addSceneNote:(CircuitNote *)note {
    CGRect frame = note.frame;
    CGPathRef path = CGPathCreateWithRoundedRect(CGRectMake(0.0, 0.0, frame.size.width, frame.size.height),
                                                 18.0, 18.0, NULL);
    SKShapeNode *card = [SKShapeNode shapeNodeWithPath:path];
    CGPathRelease(path);
    card.position = frame.origin;
    card.fillColor = [StyleManager rgb:0xFFF5CA];
    card.strokeColor = [StyleManager rgb:0xE7C968];
    card.lineWidth = 4.0;
    card.zPosition = 0.0;
    [_sceneBuildTarget addChild:card];

    CGMutablePathRef handlePath = CGPathCreateMutable();
    CGPathMoveToPoint(handlePath, NULL, CGRectGetMaxX(frame) - 44.0, CGRectGetMaxY(frame));
    CGPathAddLineToPoint(handlePath, NULL, CGRectGetMaxX(frame), CGRectGetMaxY(frame) - 44.0);
    SKShapeNode *handle = [SKShapeNode shapeNodeWithPath:handlePath];
    CGPathRelease(handlePath);
    handle.strokeColor = [StyleManager rgb:0xA07921];
    handle.lineWidth = 5.0;
    handle.lineCap = kCGLineCapRound;
    handle.zPosition = 2.0;
    [_sceneBuildTarget addChild:handle];

    SKLabelNode *label = [SKLabelNode labelNodeWithFontNamed:@"HelveticaNeue-Medium"];
    label.text = note.text.length ? note.text : @"Note";
    label.fontSize = 28.0;
    label.fontColor = StyleManager.ink;
    label.horizontalAlignmentMode = SKLabelHorizontalAlignmentModeLeft;
    label.verticalAlignmentMode = SKLabelVerticalAlignmentModeTop;
    label.numberOfLines = 0;
    label.preferredMaxLayoutWidth = MAX(40.0, frame.size.width - 40.0);
    label.position = CGPointMake(CGRectGetMinX(frame) + 20.0, CGRectGetMinY(frame) + 20.0);
    label.yScale = -1.0;
    label.zPosition = 1.0;
    [_sceneBuildTarget addChild:label];
}

// Draw in circuit coordinates so canvas, palette and problem previews use the same symbols.
static void fillShape(UIBezierPath *path, UIColor *fill, UIColor *stroke, CGFloat width) {
    [fill setFill];
    [path fill];
    if (!stroke) return;
    [stroke setStroke];
    path.lineWidth = width;
    path.lineJoinStyle = kCGLineJoinRound;
    path.lineCapStyle = kCGLineCapRound;
    [path stroke];
}

static UIBezierPath *disc(CGFloat x, CGFloat y, CGFloat r) {
    return [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x-r, y-r, 2*r, 2*r)];
}

static void drawLabel(NSString *text, CGPoint center, CGFloat size, CGFloat maxWidth, UIColor *color) {
    UIFont *font = [UIFont systemFontOfSize:size weight:UIFontWeightBold];
    CGFloat width = [text sizeWithAttributes:@{NSFontAttributeName:font}].width;
    if (width > maxWidth) font = [font fontWithSize:size * maxWidth / width];
    NSDictionary *attributes = @{NSFontAttributeName:font, NSForegroundColorAttributeName:color};
    CGSize bounds = [text sizeWithAttributes:attributes];
    [text drawAtPoint:CGPointMake(center.x - bounds.width / 2, center.y - bounds.height / 2) withAttributes:attributes];
}

static void drawTerminal(BOOL active, BOOL connected) {
    UIColor *color = active ? StyleManager.signal : StyleManager.secondaryInk;
    fillShape(disc(14.5, 15, 12), connected ? color : UIColor.whiteColor, color, 5);
    if (connected || active) fillShape(disc(14.5, 15, 5), connected ? UIColor.whiteColor : color, nil, 0);
}

static void drawComponent(CircuitProcess *process, NSString *name, BOOL active, BOOL preview) {
    CGSize size = [Viewport sizeForProcess:process];
    NSString *type = @(process->id);
    CGFloat mid = size.height / 2;
    UIColor *ink = StyleManager.ink;
    UIColor *gray = StyleManager.secondaryInk;
    UIColor *white = UIColor.whiteColor;
    BOOL isAnd = process == &CircuitProcessAnd || process == &CircuitProcessNand;
    BOOL isOr = process == &CircuitProcessOr || process == &CircuitProcessNor || process == &CircuitProcessXor || process == &CircuitProcessXnor;
    BOOL isNot = process == &CircuitProcessNot;
    BOOL inverted = isNot || process == &CircuitProcessNand || process == &CircuitProcessNor || process == &CircuitProcessXnor;
    BOOL exclusive = process == &CircuitProcessXor || process == &CircuitProcessXnor;
    BOOL toggle = process == &CircuitProcessIn || process == &CircuitProcessButton;
    BOOL lamp = [type hasPrefix:@"light"] || process == &CircuitProcessOut;

    UIBezierPath *leads = [UIBezierPath bezierPath];
    for (int side = 0; side < 2; side++) {
        int count = side ? process->numOutputs : process->numInputs;
        for (int i = 0; i < count; i++) {
            CGVector offset = side ? offsetForOutlet(process, i) : offsetForInlet(process, i);
            CGPoint pin = CGPointMake(offset.dx + radius, offset.dy + radius);
            [leads moveToPoint:CGPointMake(pin.x + (side ? -12 : 12), pin.y)];
            [leads addLineToPoint:CGPointMake(side ? size.width - 92 : 102, pin.y)];
            if (preview) {
                CGContextRef ctx = UIGraphicsGetCurrentContext();
                CGContextSaveGState(ctx);
                CGContextTranslateCTM(ctx, offset.dx, offset.dy);
                drawTerminal(NO, NO);
                CGContextRestoreGState(ctx);
            }
        }
    }
    fillShape(leads, UIColor.clearColor, gray, 7);

    if (isAnd || isOr || isNot) {
        CGFloat end = inverted ? 217 : 240;
        UIColor *color = isAnd ? StyleManager.accent : (exclusive ? [StyleManager rgb:0xAD397B] : [StyleManager rgb:0x7048C9]);
        UIBezierPath *body = [UIBezierPath bezierPath];
        if (isAnd) {
            [body moveToPoint:CGPointMake(76, 16)];
            [body addArcWithCenter:CGPointMake(end-62, 78) radius:62 startAngle:-M_PI_2 endAngle:M_PI_2 clockwise:YES];
            [body addLineToPoint:CGPointMake(76, 140)];
        } else if (isNot) {
            color = [StyleManager rgb:0xB9540A];
            [body moveToPoint:CGPointMake(75, 10)];
            [body addLineToPoint:CGPointMake(end, 78)];
            [body addLineToPoint:CGPointMake(75, 146)];
        } else {
            CGFloat left = exclusive ? 80 : 64;
            [body moveToPoint:CGPointMake(left, 16)];
            [body addQuadCurveToPoint:CGPointMake(end, 78) controlPoint:CGPointMake(end-54, 8)];
            [body addQuadCurveToPoint:CGPointMake(left, 140) controlPoint:CGPointMake(end-54, 148)];
            [body addQuadCurveToPoint:CGPointMake(left, 16) controlPoint:CGPointMake(left+51, 78)];
            if (exclusive) {
                UIBezierPath *arc = [UIBezierPath bezierPath];
                [arc moveToPoint:CGPointMake(59, 16)];
                [arc addQuadCurveToPoint:CGPointMake(59, 140) controlPoint:CGPointMake(110, 78)];
                fillShape(arc, UIColor.clearColor, color, 8);
            }
        }
        [body closePath];
        fillShape(body, color, color, 8);
        if (inverted) fillShape(disc(end+15, 78, 13), white, color, 7);
        CGFloat x = isNot ? 121 : (isOr ? (end + (exclusive ? 99 : 83)) / 2 : (end + 62) / 2);
        drawLabel(type.uppercaseString, CGPointMake(x, 78), 38, isNot ? 75 : (isOr ? (exclusive && inverted ? 84 : 94) : 116), white);
    } else if (toggle || lamp) {
        UIColor *edge = active ? StyleManager.signal : [StyleManager rgb:0xB7C7D9];
        CGRect rect = CGRectMake(toggle ? 40 : 66, 20, toggle ? 202 : 230, 116);
        fillShape([UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:32], white, edge, 4);
        NSString *label = name.length ? name : (active ? @"1" : @"0");
        drawLabel(label, CGPointMake(toggle ? 81 : 126, 78), 48, toggle ? 58 : 78, ink);
        if (toggle) {
            CGRect track = CGRectMake(117, 46, 106, 64);
            fillShape([UIBezierPath bezierPathWithRoundedRect:track cornerRadius:32], active ? StyleManager.signal : [StyleManager rgb:0x8192A9], nil, 0);
            fillShape(disc(active ? 191 : 149, 78, 24), white, nil, 0);
        } else {
            UIColor *lit = process == &CircuitProcessLight ? [StyleManager rgb:0xF13754] :
                process == &CircuitProcessLightBlue ? StyleManager.accent :
                process == &CircuitProcessLightWhite ? white : [StyleManager rgb:0x00C883];
            fillShape(disc(224, 78, 40), active ? [lit colorWithAlphaComponent:0.22] : StyleManager.paper, nil, 0);
            fillShape(disc(224, 78, 29), active ? lit : [StyleManager rgb:0xDFE7F0], active ? ink : gray, 5);
        }
    } else if (process == &CircuitProcessPushButton) {
        fillShape(disc(119, 74, 64), white, StyleManager.accent, 5);
        fillShape(disc(119, 74, active ? 42 : 53), active ? StyleManager.signal : StyleManager.accent, nil, 0);
        drawLabel(name.length ? name : @"PUSH", CGPointMake(119, 74), 31, 74, white);
    } else {
        BOOL display = process == &CircuitProcess7Seg || process == &CircuitProcess7SegBin;
        CGRect rect = CGRectMake(display ? 39 : 62, 10, display ? 244 : 184, size.height - 20);
        fillShape([UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:24], display ? ink : [StyleManager rgb:0xE5F5F6], [StyleManager rgb:0x11757E], 5);
        if (!display || preview) {
            NSString *label = name.length ? name : type.uppercaseString;
            if (process == &CircuitProcessSlowClock) label = @"1 Hz";
            if (process == &CircuitProcessClock) label = @"100 Hz";
            UIColor *teal = [StyleManager rgb:0x095962];
            // Pin order follows the process input and output bit indices.
            NSArray *inputs = @{@"jk": @[@"J", @"▷", @"K"], @"sr": @[@"S", @"R"],
                                @"ser": @[@"S", @"E", @"R"], @"d": @[@"D", @"▷"], @"t": @[@"T", @"▷"],
                                @"fa": @[@"A", @"B", @"C"], @"ha": @[@"A", @"B"],
                                @"mux": @[@"A", @"B", @"S"], @"counter4": @[@"▷", @"R", @"L"]}[type];
            NSArray *outputs = nil;
            if (process == &CircuitProcessHA || process == &CircuitProcessFA) outputs = @[@"Σ", @"C"];
            else if (inputs && process->numOutputs == 2) outputs = @[@"Q", @"Q̅"];
            if (process == &CircuitProcessD4 || process == &CircuitProcessD8 || process == &CircuitProcessD16) inputs = @[@"▷"];
            for (int i = 0; i < inputs.count; i++) {
                drawLabel(inputs[i], CGPointMake(85, offsetForInlet(process, i).dy + radius), 26, 31, teal);
            }
            for (int i = 0; i < outputs.count; i++) {
                drawLabel(outputs[i], CGPointMake(222, offsetForOutlet(process, i).dy + radius), 26, 31, teal);
            }
            drawLabel(display ? @"0" : label, CGPointMake(154, mid), 39, inputs ? 100 : 158, display ? white : teal);
        }
    }
}

+ (UIImage *)componentPreview:(NSString *)type {
    CircuitProcess *process = [Circuit.processesById[type] pointerValue];
    if (!process) return nil;
    static NSCache *images;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ images = [NSCache new]; });
    UIImage *image = [images objectForKey:type];
    if (image) return image;
    CGSize size = [self sizeForProcess:process];
    CGFloat scale = MIN(1, 320 / size.height);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size.width * scale, size.height * scale)];
    image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextScaleCTM(context.CGContext, scale, scale);
        drawComponent(process, @"", [type hasPrefix:@"light"], YES);
    }];
    [images setObject:image forKey:type];
    return image;
}

+ (UIImage *)emptyCircuitPreview {
    static UIImage *image;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        CGFloat side = 188;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
        image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
            [StyleManager.paper setFill];
            UIRectFill(CGRectMake(0, 0, side, side));
            UIBezierPath *lines = [UIBezierPath bezierPath];
            for (CGFloat offset = 14; offset < side; offset += 16) {
                [lines moveToPoint:CGPointMake(offset, 0)];
                [lines addLineToPoint:CGPointMake(offset, side)];
                [lines moveToPoint:CGPointMake(0, offset)];
                [lines addLineToPoint:CGPointMake(side, offset)];
            }
            [StyleManager.gridLine setStroke];
            lines.lineWidth = 0.5;
            [lines stroke];
        }];
    });
    return image;
}

+ (UIImage *)problemPreview:(NSURL *)directory {
    static NSCache *images;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        images = [NSCache new];
        images.countLimit = 24;
    });
    UIImage *image = [images objectForKey:directory];
    if (image) return image;
    NSData *data = [NSData dataWithContentsOfURL:[directory URLByAppendingPathComponent:@"package.json"]];
    NSDictionary *package = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    if (!package) return nil;
    Circuit *circuit = [[Circuit alloc] initWithPackage:package items:package[@"items"]];
    __block CGRect bounds = CGRectNull;
    [circuit enumerateObjectsUsingBlock:^(CircuitObject *object, BOOL *stop) {
        bounds = CGRectUnion(bounds, (CGRect){CGPointMake(object->pos.x, object->pos.y), sizeOfObject(object)});
    }];
    if (CGRectIsEmpty(bounds)) return nil;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(260, 260)];
    image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [[StyleManager rgb:0xEDF3FB] setFill];
        UIRectFill(CGRectMake(0, 0, 260, 260));
        [[StyleManager rgb:0xCDDAEA] setFill];
        for (int x = 10; x < 260; x += 20) {
            for (int y = 10; y < 260; y += 20) [disc(x, y, 1) fill];
        }
        CGContextRef ctx = context.CGContext;
        CGFloat scale = MIN(224 / bounds.size.width, 178 / bounds.size.height);
        CGContextTranslateCTM(ctx, 130, 145);
        CGContextScaleCTM(ctx, scale, scale);
        CGContextTranslateCTM(ctx, -CGRectGetMidX(bounds), -CGRectGetMidY(bounds));
        [circuit enumerateObjectsUsingBlock:^(CircuitObject *object, BOOL *stop) {
            for (int i = 0; i < object->type->numOutputs; i++) {
                CGVector a = offsetForOutlet(object->type, i);
                for (CircuitLink *link = object->outputs[i]; link; link = link->nextSibling) {
                    CGVector b = offsetForInlet(link->target->type, link->targetIndex);
                    CGPoint start = CGPointMake(object->pos.x + a.dx + radius, object->pos.y + a.dy + radius);
                    CGPoint end = CGPointMake(link->target->pos.x + b.dx + radius, link->target->pos.y + b.dy + radius);
                    CGFloat mid = (start.x + end.x) / 2;
                    UIBezierPath *wire = [UIBezierPath bezierPath];
                    [wire moveToPoint:start];
                    [wire addCurveToPoint:end controlPoint1:CGPointMake(mid, start.y) controlPoint2:CGPointMake(mid, end.y)];
                    fillShape(wire, UIColor.clearColor, StyleManager.secondaryInk, 8);
                }
            }
        }];
        [circuit enumerateObjectsUsingBlock:^(CircuitObject *object, BOOL *stop) {
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, object->pos.x, object->pos.y);
            drawComponent(object->type, [NSString stringWithUTF8String:object->name], NO, YES);
            CGContextRestoreGState(ctx);
        }];
    }];
    [images setObject:image forKey:directory];
    return image;
}

- (void)spriteWithKey:(NSString *)key size:(CGSize)size atPoint:(CGPoint)point drawing:(void (^)(void))draw {
    SKTexture *texture = self.componentTextures[key];
    if (!texture) {
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
        format.scale = 2;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
        UIImage *image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) { draw(); }];
        texture = [SKTexture textureWithImage:image];
        self.componentTextures[key] = texture;
    }
    SKSpriteNode *sprite = [SKSpriteNode spriteNodeWithTexture:texture];
    sprite.size = size;
    sprite.position = CGPointMake(point.x + size.width / 2, point.y + size.height / 2);
    sprite.yScale = -1;
    sprite.zPosition = [self nextSceneContentZPosition];
    [_sceneBuildTarget addChild:sprite];
}

- (void)addTerminalAt:(CGPoint)point high:(BOOL)high connected:(BOOL)connected {
    NSString *pinKey = high ? (connected ? @"high-full" : @"high") : (connected ? @"low-full" : @"low");
    [self spriteWithKey:pinKey size:CGSizeMake(29, 30) atPoint:point drawing:^{
        drawTerminal(high, connected);
    }];
}

- (void)addSceneObject:(CircuitObject *)object {
    CGPoint pos = CGPointMake(object->pos.x, object->pos.y);
    CircuitProcess *process = object->type;
    NSString *name = [NSString stringWithUTF8String:object->name];
    BOOL active = process->numOutputs == 0 ? object->in != 0 : process->numInputs == 0 && object->out != 0;
    NSString *key = [NSString stringWithFormat:@"%s:%@:%d", process->id, name, active];
    [self spriteWithKey:key size:sizeOfObject(object) atPoint:pos drawing:^{
        drawComponent(process, name, active, NO);
    }];

    for (int index = 0; index < object->type->numOutputs; index++) {
        CGVector offset = offsetForOutlet(object->type, index);
        BOOL connected = object->outputs[index] != NULL || (object == _currentEditingLinkSource && index == _currentEditingLinkSourceIndex);
        BOOL high = (object->out & (1u << index)) != 0;
        [self addTerminalAt:CGPointMake(pos.x + offset.dx, pos.y + offset.dy) high:high connected:connected];
    }
    for (int index = 0; index < object->type->numInputs; index++) {
        CGVector offset = offsetForInlet(object->type, index);
        BOOL connected = object->inputs[index] != NULL || (object == _currentEditingLinkTarget && index == _currentEditingLinkTargetIndex);
        BOOL high = (object->in & (1u << index)) != 0;
        [self addTerminalAt:CGPointMake(pos.x + offset.dx, pos.y + offset.dy) high:high connected:connected];
        BOOL attached = object == _currentEditingLinkTarget && index == _currentEditingLinkTargetIndex;
        if (_currentEditingLinkSource && (!connected || attached)) {
            SKShapeNode *ring = [SKShapeNode shapeNodeWithCircleOfRadius:radius + 7];
            ring.position = CGPointMake(pos.x + offset.dx + radius, pos.y + offset.dy + radius);
            ring.strokeColor = attached ? StyleManager.signal : StyleManager.accent;
            ring.lineWidth = 5;
            ring.zPosition = [self nextSceneContentZPosition];
            [_sceneBuildTarget addChild:ring];
        }
    }

    if (object->type == &CircuitProcess7Seg || object->type == &CircuitProcess7SegBin) {
        BOOL compact = object->type == &CircuitProcess7SegBin;
        static const unsigned char digitSegments[] = {
            0b0111111, 0b0000110, 0b1011011, 0b1001111, 0b1100110, 0b1101101, 0b1111101, 0b0000111,
            0b1111111, 0b1101111, 0b1110111, 0b1111100, 0b1011000, 0b1011110, 0b1111001, 0b1110001
        };
        int segments = compact ? digitSegments[object->in & 0xf] : object->in & 0xff;
        SpriteTexturePos texture = sevenSegment;
        texture.twidth /= 16.0;
        texture.theight /= 8.0;
        texture.u += (segments % 16) * texture.twidth;
        texture.v += (segments / 16) * texture.theight;
        texture.width = compact ? 120.0 : 240.0;
        texture.height = compact ? 200.0 : 400.0;
        CGPoint displayPos = compact ? CGPointMake(pos.x + 100.0, pos.y + 40.0) : CGPointMake(pos.x + 40.0, pos.y + 40.0);
        [self addSceneSprite:texture atWorldPoint:displayPos];
    }
}

- (void)addSceneHighlightAt:(CGPoint)position progress:(CGFloat)progress {
    if (progress > 1.0) return;
    CGFloat radius = 24.0 + 60.0 * progress;
    SKShapeNode *highlight = [SKShapeNode shapeNodeWithCircleOfRadius:radius];
    highlight.position = CGPointMake(position.x, position.y);
    highlight.strokeColor = [StyleManager.accent colorWithAlphaComponent:MAX(0.0, 1.0 - progress)];
    highlight.lineWidth = MAX(2.0 / MAX(_zoomScale, 0.001), 4.0);
    highlight.zPosition = [self nextSceneContentZPosition];
    [_sceneBuildTarget addChild:highlight];
}

// Compact per-item fingerprints of everything the builders read, so a scene
// update only rebuilds the nodes whose appearance actually changed.
typedef struct {
    float x, y;
    const CircuitProcess *type;
    int32_t in, out;
    char name[4];
    uint32_t connectedOutputs;
    uint32_t connectedInputs;
    BOOL wiring;
    int32_t editingSourceIndex;
    int32_t editingTargetIndex;
} SceneObjectState;

typedef struct {
    float startX, startY, endX, endY;
    int32_t active;
    float zoomScale; // link stroke widths depend on the zoom level
} SceneLinkState;

static BOOL nodeMatchesState(SKNode *node, const void *state, size_t length) {
    NSData *stored = node.userData[@"state"];
    return stored.length == length && memcmp(stored.bytes, state, length) == 0;
}

static void nodeStoreState(SKNode *node, const void *state, size_t length) {
    if (!node.userData) node.userData = [NSMutableDictionary dictionary];
    node.userData[@"state"] = [NSData dataWithBytes:state length:length];
}

- (SKNode *)groupNodeForKey:(id<NSCopying>)key in:(NSMutableDictionary *)nodes layer:(SKNode *)layer {
    SKNode *group = nodes[key];
    if (!group) {
        group = [SKNode node];
        [layer addChild:group];
        nodes[key] = group;
    } else {
        [group removeAllChildren];
    }
    _sceneBuildTarget = group;
    _sceneBuildZ = 0.0;
    return group;
}

- (void)pruneSceneNodes:(NSMutableDictionary *)nodes keeping:(NSSet *)liveKeys {
    // Every live key is (re)inserted during the update pass, so equal counts
    // mean nothing was removed.
    if (nodes.count == liveKeys.count) return;
    NSMutableArray *staleKeys = [NSMutableArray array];
    for (id key in nodes) {
        if (![liveKeys containsObject:key]) [staleKeys addObject:key];
    }
    for (id key in staleKeys) {
        [nodes[key] removeFromParent];
        [nodes removeObjectForKey:key];
    }
}

- (void)updateSceneContent {
    Circuit *circuit = self.document.circuit;

    NSMutableSet<NSString *> *liveNoteKeys = [NSMutableSet set];
    for (CircuitNote *note in circuit.notes) {
        NSString *key = note.identifier ?: @"";
        [liveNoteKeys addObject:key];
        SKNode *existing = self.sceneNoteNodes[key];
        if (existing
            && [existing.userData[@"text"] isEqual:(note.text ?: @"")]
            && CGRectEqualToRect([existing.userData[@"frame"] CGRectValue], note.frame)) {
            continue;
        }
        SKNode *group = [self groupNodeForKey:key in:self.sceneNoteNodes layer:self.sceneNotesLayer];
        [self addSceneNote:note];
        _sceneBuildTarget = nil;
        if (!group.userData) group.userData = [NSMutableDictionary dictionary];
        group.userData[@"text"] = note.text ?: @"";
        group.userData[@"frame"] = [NSValue valueWithCGRect:note.frame];
    }
    [self pruneSceneNodes:self.sceneNoteNodes keeping:liveNoteKeys];

    NSMutableSet<NSValue *> *liveLinkKeys = [NSMutableSet set];
    [circuit enumerateObjectsUsingBlock:^(CircuitObject *object, BOOL *stop) {
        for (int sourceIndex = 0; sourceIndex < object->type->numOutputs; sourceIndex++) {
            CircuitLink *link = object->outputs[sourceIndex];
            if (!link) continue;
            CGVector sourceOffset = offsetForOutlet(object->type, sourceIndex);
            CGPoint start = CGPointMake(object->pos.x + sourceOffset.dx + radius,
                                        object->pos.y + sourceOffset.dy + radius);
            BOOL active = !!(object->out & 1 << sourceIndex);
            while (link) {
                CGVector targetOffset = offsetForInlet(link->target->type, link->targetIndex);
                CGPoint end = CGPointMake(link->target->pos.x + targetOffset.dx + radius,
                                          link->target->pos.y + targetOffset.dy + radius);
                SceneLinkState state;
                memset(&state, 0, sizeof(state));
                state.startX = start.x;
                state.startY = start.y;
                state.endX = end.x;
                state.endY = end.y;
                state.active = active;
                state.zoomScale = self->_zoomScale;

                NSValue *key = [NSValue valueWithPointer:link];
                [liveLinkKeys addObject:key];
                SKNode *existing = self.sceneLinkNodes[key];
                if (!existing || !nodeMatchesState(existing, &state, sizeof(state))) {
                    SKNode *group = [self groupNodeForKey:key in:self.sceneLinkNodes layer:self.sceneLinksLayer];
                    [self addSceneLinkFrom:start to:end active:active];
                    self->_sceneBuildTarget = nil;
                    nodeStoreState(group, &state, sizeof(state));
                }
                link = link->nextSibling;
            }
        }
    }];
    [self pruneSceneNodes:self.sceneLinkNodes keeping:liveLinkKeys];

    [self.sceneEditingLinkLayer removeAllChildren];
    if (_currentEditingLinkSource && !_currentEditingLink) {
        CircuitObject *object = _currentEditingLinkSource;
        CGVector offset = offsetForOutlet(object->type, _currentEditingLinkSourceIndex);
        CGPoint start = CGPointMake(object->pos.x + offset.dx + radius,
                                    object->pos.y + offset.dy + radius);
        CGPoint end = CGPointMake(_currentEditingLinkTargetPosition.x + radius,
                                  _currentEditingLinkTargetPosition.y + radius);
        _sceneBuildTarget = self.sceneEditingLinkLayer;
        _sceneBuildZ = 0.0;
        [self addSceneLinkFrom:start to:end active:!!(object->out & 1 << _currentEditingLinkSourceIndex)];
        _sceneBuildTarget = nil;
    }

    NSMutableSet<NSValue *> *liveObjectKeys = [NSMutableSet set];
    __block NSUInteger objectIndex = 0;
    [circuit enumerateObjectsUsingBlock:^(CircuitObject *object, BOOL *stop) {
        SceneObjectState state;
        memset(&state, 0, sizeof(state));
        state.x = object->pos.x;
        state.y = object->pos.y;
        state.type = object->type;
        state.in = object->in;
        state.out = object->out;
        memcpy(state.name, object->name, sizeof(state.name));
        for (int i = 0; i < object->type->numOutputs && i < 32; i++) {
            if (object->outputs[i]) state.connectedOutputs |= 1u << i;
        }
        for (int i = 0; i < object->type->numInputs && i < 32; i++) {
            if (object->inputs[i]) state.connectedInputs |= 1u << i;
        }
        state.wiring = self->_currentEditingLinkSource != NULL;
        state.editingSourceIndex = (object == self->_currentEditingLinkSource) ? self->_currentEditingLinkSourceIndex : -1;
        state.editingTargetIndex = (object == self->_currentEditingLinkTarget) ? self->_currentEditingLinkTargetIndex : -1;

        NSValue *key = [NSValue valueWithPointer:object];
        [liveObjectKeys addObject:key];
        SKNode *group = self.sceneObjectNodes[key];
        if (!group || !nodeMatchesState(group, &state, sizeof(state))) {
            group = [self groupNodeForKey:key in:self.sceneObjectNodes layer:self.sceneObjectsLayer];
            [self addSceneObject:object];
            self->_sceneBuildTarget = nil;
            nodeStoreState(group, &state, sizeof(state));
        }
        // Painter's order must follow enumeration order even for groups that
        // were built on an earlier pass, so refresh it unconditionally.
        group.zPosition = objectIndex * 0.001;
        objectIndex++;
    }];
    [self pruneSceneNodes:self.sceneObjectNodes keeping:liveObjectKeys];

    [self.sceneOverlayLayer removeAllChildren];
    _sceneBuildTarget = self.sceneOverlayLayer;
    _sceneBuildZ = 0.0;
    [circuit enumerateObjectsUsingBlock:^(CircuitObject *object, BOOL *stop) {
        if (![self.selectedObjectIDs containsObject:[MongoID stringWithId:object->id]]) return;
        CGSize size = sizeOfObject(object);
        CGRect rect = CGRectInset(CGRectMake(object->pos.x, object->pos.y, size.width, size.height), -12.0, -12.0);
        SKShapeNode *outline = [SKShapeNode shapeNodeWithRect:rect cornerRadius:18.0];
        outline.strokeColor = StyleManager.accent;
        outline.fillColor = UIColor.clearColor;
        outline.lineWidth = 3.0 / MAX(self.zoomScale, 0.001);
        outline.zPosition = [self nextSceneContentZPosition];
        [self->_sceneBuildTarget addChild:outline];
    }];
    [self addSceneHighlightAt:_highlightLinkLocation progress:_highlightProgress];
    [self addSceneHighlightAt:_highlightOutLinkLocation progress:_highlightOutProgress];
    _sceneBuildTarget = nil;

    self.sceneContentNeedsUpdate = NO;
}

- (void)attachToScene:(SKScene *)scene backgroundImage:(UIImage *)backgroundImage {
    self.scene = scene;
    [scene removeAllChildren];
    self.sceneBackground = backgroundImage ? [SKSpriteNode spriteNodeWithTexture:[SKTexture textureWithImage:backgroundImage]]
                                           : [SKSpriteNode spriteNodeWithColor:StyleManager.paper size:scene.size];
    self.sceneBackground.zPosition = 0;
    [scene addChild:self.sceneBackground];
    self.sceneGrid = [SKShapeNode node];
    self.sceneGrid.strokeColor = StyleManager.gridLine;
    self.sceneGrid.lineWidth = 1.0;
    self.sceneGrid.zPosition = 1;
    [scene addChild:self.sceneGrid];
    self.sceneWorld = [SKNode node];
    self.sceneWorld.zPosition = 2;
    [scene addChild:self.sceneWorld];

    self.sceneNotesLayer = [SKNode node];
    self.sceneNotesLayer.zPosition = 10.0;
    [self.sceneWorld addChild:self.sceneNotesLayer];
    self.sceneLinksLayer = [SKNode node];
    self.sceneLinksLayer.zPosition = 20.0;
    [self.sceneWorld addChild:self.sceneLinksLayer];
    self.sceneEditingLinkLayer = [SKNode node];
    self.sceneEditingLinkLayer.zPosition = 24.0;
    [self.sceneWorld addChild:self.sceneEditingLinkLayer];
    self.sceneObjectsLayer = [SKNode node];
    self.sceneObjectsLayer.zPosition = 100.0;
    [self.sceneWorld addChild:self.sceneObjectsLayer];
    self.sceneOverlayLayer = [SKNode node];
    self.sceneOverlayLayer.zPosition = 200.0;
    [self.sceneWorld addChild:self.sceneOverlayLayer];

    [self.sceneObjectNodes removeAllObjects];
    [self.sceneLinkNodes removeAllObjects];
    [self.sceneNoteNodes removeAllObjects];
    self.sceneContentNeedsUpdate = YES;
}

- (void)setSceneContentNeedsUpdate {
    self.sceneContentNeedsUpdate = YES;
}

- (void)updateSceneForViewSize:(CGSize)viewSize allowContentRebuild:(BOOL)allowContentRebuild {
    if (!self.scene) return;
    self.sceneBackground.position = CGPointMake(viewSize.width * 0.5, viewSize.height * 0.5);
    self.sceneBackground.size = viewSize;

    self.sceneWorld.position = CGPointMake(_translation.x, viewSize.height - _translation.y);
    self.sceneWorld.xScale = _zoomScale;
    self.sceneWorld.yScale = -_zoomScale;

    CGFloat scale = _zoomScale ?: 1.0;
    CGFloat factor = round(log2f(scale));
    CGFloat grid = (2 * vSpacing / exp2f(factor)) * scale;
    CGFloat startX = fmod(_translation.x, grid);
    CGFloat startY = fmod(_translation.y, grid);
    if (startX > 0.0) startX -= grid;
    if (startY > 0.0) startY -= grid;
    CGMutablePathRef gridPath = CGPathCreateMutable();
    for (CGFloat x = startX; x < viewSize.width; x += grid) {
        CGPathMoveToPoint(gridPath, NULL, x, 0.0);
        CGPathAddLineToPoint(gridPath, NULL, x, viewSize.height);
    }
    for (CGFloat y = startY; y < viewSize.height; y += grid) {
        CGFloat sceneY = viewSize.height - y;
        CGPathMoveToPoint(gridPath, NULL, 0.0, sceneY);
        CGPathAddLineToPoint(gridPath, NULL, viewSize.width, sceneY);
    }
    self.sceneGrid.path = gridPath;
    CGPathRelease(gridPath);

    if (allowContentRebuild && self.sceneContentNeedsUpdate) {
        [self updateSceneContent];
    }
}

@end
