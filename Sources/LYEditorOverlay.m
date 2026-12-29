#import "LYEditorOverlay.h"
#import "LYConstants.h"
#import "LYPrefs.h"

typedef NS_ENUM(NSInteger, LYEditorKind) {
    LYEditorKindLayout,      // stored in layout[target][key]
    LYEditorKindTopLevel,    // stored in domain[key]
};

typedef NS_ENUM(NSInteger, LYGlyphType) {
    LYGlyphRows,
    LYGlyphCols,
    LYGlyphScale,
    LYGlyphAlpha,
    LYGlyphTop,
    LYGlyphBottom,
    LYGlyphSide,
    LYGlyphGapX,
    LYGlyphGapY,
    LYGlyphOffX,
    LYGlyphOffY,
    LYGlyphLabel,
    LYGlyphCard,
    LYGlyphRadius,
    LYGlyphResetAll,
};

@interface LYEditorItem : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *shortTitle;
@property (nonatomic, copy) NSString *key;
@property (nonatomic, assign) LYEditorKind kind;
@property (nonatomic, assign) LYGlyphType glyph;
@property (nonatomic, assign) double minVal;
@property (nonatomic, assign) double maxVal;
@property (nonatomic, assign) double defaultVal;
@property (nonatomic, assign) BOOL integerOnly;
@property (nonatomic, assign) BOOL needsRespring;
@end

@implementation LYEditorItem
+ (instancetype)itemWithTitle:(NSString *)title
                        short:(NSString *)shortTitle
                          key:(NSString *)key
                         kind:(LYEditorKind)kind
                        glyph:(LYGlyphType)glyph
                          min:(double)minVal
                          max:(double)maxVal
                          def:(double)defVal
                      integer:(BOOL)isInt
                     respring:(BOOL)needsRespring {
    LYEditorItem *it = [LYEditorItem new];
    it.title = title;
    it.shortTitle = shortTitle;
    it.key = key;
    it.kind = kind;
    it.glyph = glyph;
    it.minVal = minVal;
    it.maxVal = maxVal;
    it.defaultVal = defVal;
    it.integerOnly = isInt;
    it.needsRespring = needsRespring;
    return it;
}
@end

// Crisp vector icons drawn in CoreGraphics (no external assets)
static UIImage *LYDrawGlyph(LYGlyphType glyph, CGSize size, UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setFill];
    [color setStroke];
    CGFloat w = size.width, h = size.height;
    CGFloat p = 3.0;

    switch (glyph) {
        case LYGlyphRows: {
            for (int i = 0; i < 4; i++) {
                CGRect r = CGRectMake(p, p + i * ((h - 2 * p) / 4.0) + 1.0, w - 2 * p, 3.0);
                [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:1.2] fill];
            }
            break;
        }
        case LYGlyphCols: {
            for (int i = 0; i < 4; i++) {
                CGRect r = CGRectMake(p + i * ((w - 2 * p) / 4.0) + 1.0, p, 3.0, h - 2 * p);
                [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:1.2] fill];
            }
            break;
        }
        case LYGlyphScale: {
            CGRect r = CGRectInset(CGRectMake(0, 0, w, h), p + 2, p + 2);
            [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:4.0] fill];
            break;
        }
        case LYGlyphAlpha: {
            CGContextSetLineWidth(ctx, 2.0);
            CGRect r = CGRectInset(CGRectMake(0, 0, w, h), p + 2, p + 2);
            UIBezierPath *bp = [UIBezierPath bezierPathWithOvalInRect:r];
            [bp stroke];
            CGContextSaveGState(ctx);
            [bp addClip];
            UIRectFill(CGRectMake(0, 0, w * 0.5, h));
            CGContextRestoreGState(ctx);
            break;
        }
        case LYGlyphTop: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(p, p, w - 2 * p, 3.0) cornerRadius:1.2] fill];
            CGContextSetLineWidth(ctx, 2.0);
            CGContextMoveToPoint(ctx, w * 0.5, h - p);
            CGContextAddLineToPoint(ctx, w * 0.5, p + 6);
            CGContextMoveToPoint(ctx, w * 0.5 - 4.5, p + 10.5);
            CGContextAddLineToPoint(ctx, w * 0.5, p + 6);
            CGContextAddLineToPoint(ctx, w * 0.5 + 4.5, p + 10.5);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphBottom: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(p, h - p - 3.0, w - 2 * p, 3.0) cornerRadius:1.2] fill];
            CGContextSetLineWidth(ctx, 2.0);
            CGContextMoveToPoint(ctx, w * 0.5, p);
            CGContextAddLineToPoint(ctx, w * 0.5, h - p - 6);
            CGContextMoveToPoint(ctx, w * 0.5 - 4.5, h - p - 10.5);
            CGContextAddLineToPoint(ctx, w * 0.5, h - p - 6);
            CGContextAddLineToPoint(ctx, w * 0.5 + 4.5, h - p - 10.5);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphSide: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(p, p, 3.0, h - 2 * p) cornerRadius:1.2] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w - p - 3.0, p, 3.0, h - 2 * p) cornerRadius:1.2] fill];
            CGContextSetLineWidth(ctx, 2.0);
            CGContextMoveToPoint(ctx, p + 6, h * 0.5);
            CGContextAddLineToPoint(ctx, w - p - 6, h * 0.5);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphGapX: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(p, p + 2, 6, h - 2 * p - 4) cornerRadius:2.0] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w - p - 6, p + 2, 6, h - 2 * p - 4) cornerRadius:2.0] fill];
            CGContextSetLineWidth(ctx, 1.8);
            CGContextMoveToPoint(ctx, p + 8, h * 0.5);
            CGContextAddLineToPoint(ctx, w - p - 8, h * 0.5);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphGapY: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(p + 2, p, w - 2 * p - 4, 6) cornerRadius:2.0] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(p + 2, h - p - 6, w - 2 * p - 4, 6) cornerRadius:2.0] fill];
            CGContextSetLineWidth(ctx, 1.8);
            CGContextMoveToPoint(ctx, w * 0.5, p + 8);
            CGContextAddLineToPoint(ctx, w * 0.5, h - p - 8);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphOffX: {
            CGContextSetLineWidth(ctx, 2.0);
            CGContextMoveToPoint(ctx, p, h * 0.5);
            CGContextAddLineToPoint(ctx, w - p, h * 0.5);
            CGContextMoveToPoint(ctx, p + 4, h * 0.5 - 4);
            CGContextAddLineToPoint(ctx, p, h * 0.5);
            CGContextAddLineToPoint(ctx, p + 4, h * 0.5 + 4);
            CGContextMoveToPoint(ctx, w - p - 4, h * 0.5 - 4);
            CGContextAddLineToPoint(ctx, w - p, h * 0.5);
            CGContextAddLineToPoint(ctx, w - p - 4, h * 0.5 + 4);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphOffY: {
            CGContextSetLineWidth(ctx, 2.0);
            CGContextMoveToPoint(ctx, w * 0.5, p);
            CGContextAddLineToPoint(ctx, w * 0.5, h - p);
            CGContextMoveToPoint(ctx, w * 0.5 - 4, p + 4);
            CGContextAddLineToPoint(ctx, w * 0.5, p);
            CGContextAddLineToPoint(ctx, w * 0.5 + 4, p + 4);
            CGContextMoveToPoint(ctx, w * 0.5 - 4, h - p - 4);
            CGContextAddLineToPoint(ctx, w * 0.5, h - p);
            CGContextAddLineToPoint(ctx, w * 0.5 + 4, h - p - 4);
            CGContextStrokePath(ctx);
            break;
        }
        case LYGlyphLabel: {
            NSDictionary *attrs = @{
                NSFontAttributeName: [UIFont systemFontOfSize:17 weight:UIFontWeightBold],
                NSForegroundColorAttributeName: color
            };
            CGSize ts = [@"T" sizeWithAttributes:attrs];
            [@"T" drawAtPoint:CGPointMake((w - ts.width) * 0.5, (h - ts.height) * 0.5) withAttributes:attrs];
            break;
        }
        case LYGlyphCard: {
            CGContextSetLineWidth(ctx, 2.0);
            CGRect r = CGRectInset(CGRectMake(0, 0, w, h), p + 1, p + 3);
            [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:4.0] stroke];
            [[color colorWithAlphaComponent:0.35] setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 2, 2) cornerRadius:2.5] fill];
            break;
        }
        case LYGlyphRadius: {
            CGContextSetLineWidth(ctx, 2.2);
            UIBezierPath *bp = [UIBezierPath bezierPath];
            [bp moveToPoint:CGPointMake(p + 1, h - p - 1)];
            [bp addLineToPoint:CGPointMake(p + 1, p + 9)];
            [bp addQuadCurveToPoint:CGPointMake(p + 9, p + 1) controlPoint:CGPointMake(p + 1, p + 1)];
            [bp addLineToPoint:CGPointMake(w - p - 1, p + 1)];
            [bp stroke];
            break;
        }
        case LYGlyphResetAll: {
            CGContextSetLineWidth(ctx, 2.0);
            CGPoint c = CGPointMake(w * 0.5, h * 0.5);
            CGFloat r = MIN(w, h) * 0.5 - p - 2.0;
            UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:c
                                                              radius:r
                                                          startAngle:(CGFloat)(M_PI * 0.75)
                                                            endAngle:(CGFloat)(M_PI * 2.35)
                                                           clockwise:YES];
            [arc stroke];
            CGPoint tip = CGPointMake(c.x + r * cos(M_PI * 0.75), c.y + r * sin(M_PI * 0.75));
            CGContextMoveToPoint(ctx, tip.x, tip.y - 5.0);
            CGContextAddLineToPoint(ctx, tip.x, tip.y);
            CGContextAddLineToPoint(ctx, tip.x + 5.0, tip.y);
            CGContextStrokePath(ctx);
            break;
        }
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@interface LYEditorOverlay () <UIGestureRecognizerDelegate>
@end

@implementation LYEditorOverlay {
    UIView *_grabber;
    UIButton *_targetButton;
    UILabel *_titleLabel;
    UIButton *_respringButton;
    UIButton *_closeButton;

    UIScrollView *_tileScroll;
    UIView *_sliderContainer;
    UIButton *_backButton;
    UILabel *_valueLabel;
    UISlider *_slider;
    UIButton *_resetButton;

    NSArray<LYEditorItem *> *_items;
    NSArray<NSString *> *_targets;
    NSInteger _targetIndex;
    NSInteger _currentPageIndex;
    LYEditorItem *_activeItem;
    BOOL _needsRespring;
    BOOL _visible;
    BOOL _hasCustomPosition;
    CGPoint _savedCenter;
    CGPoint _panStartCenter;
}

+ (instancetype)shared {
    static LYEditorOverlay *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        shared = [[self alloc] initWithFrame:CGRectZero];
    });
    return shared;
}

- (BOOL)isVisible { return _visible; }

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.alpha = 0.0;
        self.hidden = YES;
        // Solid translucent fill — NO UIVisualEffectView blur for lightweight rendering on iPhone 5s
        self.backgroundColor = [UIColor colorWithWhite:0.09 alpha:0.92];
        self.layer.cornerRadius = 16.0;
        self.layer.borderWidth = 0.5;
        self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.45;
        self.layer.shadowRadius = 12.0;
        self.layer.shadowOffset = CGSizeMake(0, 6);

        [self buildItems];
        [self buildUI];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        pan.delegate = self;
        [self addGestureRecognizer:pan];
    }
    return self;
}

- (void)buildItems {
    _items = @[
        [LYEditorItem itemWithTitle:@"Rows"        short:@"Rows"    key:LYLRows              kind:LYEditorKindLayout   glyph:LYGlyphRows   min:2   max:8    def:5    integer:YES respring:YES],
        [LYEditorItem itemWithTitle:@"Columns"     short:@"Columns" key:LYLColumns           kind:LYEditorKindLayout   glyph:LYGlyphCols   min:2   max:7    def:4    integer:YES respring:YES],
        [LYEditorItem itemWithTitle:@"Icon Scale"  short:@"Scale"   key:LYLIconScale         kind:LYEditorKindLayout   glyph:LYGlyphScale  min:0.5 max:1.4  def:1.0  integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Icon Alpha"  short:@"Alpha"   key:LYLIconAlpha         kind:LYEditorKindLayout   glyph:LYGlyphAlpha  min:0.1 max:1.0  def:1.0  integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Top Inset"   short:@"Top"     key:LYLInsetTop          kind:LYEditorKindLayout   glyph:LYGlyphTop    min:-40 max:160  def:7    integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Bottom Inset" short:@"Bottom" key:LYLInsetBottom       kind:LYEditorKindLayout   glyph:LYGlyphBottom min:-40 max:160  def:3    integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Side Inset"  short:@"Side"    key:LYLInsetLeft         kind:LYEditorKindLayout   glyph:LYGlyphSide   min:0   max:80   def:16   integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Spacing X"   short:@"Gap X"   key:LYLSpacingX          kind:LYEditorKindLayout   glyph:LYGlyphGapX   min:-10 max:60   def:16   integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Spacing Y"   short:@"Gap Y"   key:LYLSpacingY          kind:LYEditorKindLayout   glyph:LYGlyphGapY   min:-10 max:80   def:38   integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Offset X"    short:@"Off X"   key:LYLOffsetX           kind:LYEditorKindLayout   glyph:LYGlyphOffX   min:-80 max:80   def:0    integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Offset Y"    short:@"Off Y"   key:LYLOffsetY           kind:LYEditorKindLayout   glyph:LYGlyphOffY   min:-80 max:80   def:0    integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Label Size"  short:@"Label"   key:LYKeyLabelFontSize   kind:LYEditorKindTopLevel glyph:LYGlyphLabel  min:12  max:32   def:18   integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Card Alpha"  short:@"Card"    key:LYKeyGridCardAlpha   kind:LYEditorKindTopLevel glyph:LYGlyphCard   min:0.0 max:0.85 def:0.32 integer:NO  respring:NO],
        [LYEditorItem itemWithTitle:@"Card Radius" short:@"Radius"  key:LYKeyGridCardRadius  kind:LYEditorKindTopLevel glyph:LYGlyphRadius min:0   max:36   def:18   integer:NO  respring:NO],
    ];
}

- (void)buildUI {
    // Subtle drag handle pill at top center
    _grabber = [UIView new];
    _grabber.userInteractionEnabled = NO;
    _grabber.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.32];
    _grabber.layer.cornerRadius = 2.0;
    [self addSubview:_grabber];

    // Header
    _targetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _targetButton.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    [_targetButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _targetButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    _targetButton.layer.cornerRadius = 8.0;
    [_targetButton addTarget:self action:@selector(cycleTarget) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_targetButton];

    _titleLabel = [UILabel new];
    _titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.text = @"Lyra";
    [self addSubview:_titleLabel];

    _respringButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_respringButton setTitle:@"↻" forState:UIControlStateNormal];
    _respringButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    [_respringButton setTitleColor:[UIColor colorWithRed:0.35 green:0.78 blue:1.0 alpha:1.0] forState:UIControlStateNormal];
    _respringButton.hidden = YES;
    [_respringButton addTarget:self action:@selector(didTapRespring) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_respringButton];

    _closeButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_closeButton setTitle:@"✕" forState:UIControlStateNormal];
    _closeButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    [_closeButton setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.85] forState:UIControlStateNormal];
    [_closeButton addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_closeButton];

    // Tile strip
    _tileScroll = [UIScrollView new];
    _tileScroll.showsHorizontalScrollIndicator = NO;
    _tileScroll.alwaysBounceHorizontal = YES;
    [self addSubview:_tileScroll];

    CGFloat x = 10.0;
    CGFloat tileW = 54.0;
    for (NSUInteger i = 0; i < _items.count; i++) {
        LYEditorItem *item = _items[i];
        UIButton *tile = [UIButton buttonWithType:UIButtonTypeCustom];
        tile.frame = CGRectMake(x, 2, tileW, 66);
        tile.tag = (NSInteger)i;
        [tile addTarget:self action:@selector(didTapTile:) forControlEvents:UIControlEventTouchUpInside];

        UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(6, 0, 42, 42)];
        badge.userInteractionEnabled = NO;
        badge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        badge.layer.cornerRadius = 11.0;
        [tile addSubview:badge];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(9, 9, 24, 24)];
        iv.image = LYDrawGlyph(item.glyph, CGSizeMake(24, 24), [UIColor whiteColor]);
        iv.contentMode = UIViewContentModeScaleAspectFit;
        [badge addSubview:iv];

        UILabel *cap = [[UILabel alloc] initWithFrame:CGRectMake(-2, 45, tileW + 4, 15)];
        cap.text = item.shortTitle;
        cap.font = [UIFont systemFontOfSize:10 weight:UIFontWeightMedium];
        cap.textColor = [UIColor colorWithWhite:1.0 alpha:0.88];
        cap.textAlignment = NSTextAlignmentCenter;
        [tile addSubview:cap];

        [_tileScroll addSubview:tile];
        x += tileW + 6.0;
    }

    // Dedicated "Reset All" action tile at the end of the strip
    UIButton *resetAllTile = [UIButton buttonWithType:UIButtonTypeCustom];
    resetAllTile.frame = CGRectMake(x, 2, tileW, 66);
    [resetAllTile addTarget:self action:@selector(didTapResetAll) forControlEvents:UIControlEventTouchUpInside];

    UIView *resetBadge = [[UIView alloc] initWithFrame:CGRectMake(6, 0, 42, 42)];
    resetBadge.userInteractionEnabled = NO;
    resetBadge.backgroundColor = [UIColor colorWithRed:1.0 green:0.27 blue:0.23 alpha:0.24];
    resetBadge.layer.cornerRadius = 11.0;
    resetBadge.layer.borderWidth = 0.5;
    resetBadge.layer.borderColor = [UIColor colorWithRed:1.0 green:0.35 blue:0.30 alpha:0.55].CGColor;
    [resetAllTile addSubview:resetBadge];

    UIImageView *resetIV = [[UIImageView alloc] initWithFrame:CGRectMake(9, 9, 24, 24)];
    resetIV.image = LYDrawGlyph(LYGlyphResetAll, CGSizeMake(24, 24), [UIColor colorWithRed:1.0 green:0.42 blue:0.38 alpha:1.0]);
    resetIV.contentMode = UIViewContentModeScaleAspectFit;
    [resetBadge addSubview:resetIV];

    UILabel *resetCap = [[UILabel alloc] initWithFrame:CGRectMake(-2, 45, tileW + 4, 15)];
    resetCap.text = @"Reset All";
    resetCap.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
    resetCap.textColor = [UIColor colorWithRed:1.0 green:0.45 blue:0.42 alpha:1.0];
    resetCap.textAlignment = NSTextAlignmentCenter;
    [resetAllTile addSubview:resetCap];

    [_tileScroll addSubview:resetAllTile];
    x += tileW + 6.0;

    _tileScroll.contentSize = CGSizeMake(x + 4.0, 68.0);

    // Slider panel
    _sliderContainer = [UIView new];
    _sliderContainer.hidden = YES;
    [self addSubview:_sliderContainer];

    _backButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_backButton setTitle:@"‹" forState:UIControlStateNormal];
    _backButton.titleLabel.font = [UIFont systemFontOfSize:26 weight:UIFontWeightLight];
    [_backButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_backButton addTarget:self action:@selector(showTiles) forControlEvents:UIControlEventTouchUpInside];
    [_sliderContainer addSubview:_backButton];

    _valueLabel = [UILabel new];
    _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];
    _valueLabel.textColor = [UIColor whiteColor];
    _valueLabel.textAlignment = NSTextAlignmentCenter;
    [_sliderContainer addSubview:_valueLabel];

    _slider = [UISlider new];
    _slider.minimumTrackTintColor = [UIColor whiteColor];
    _slider.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    [_slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sliderFinished:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [_sliderContainer addSubview:_slider];

    _resetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_resetButton setTitle:@"Reset" forState:UIControlStateNormal];
    _resetButton.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    [_resetButton setTitleColor:[UIColor colorWithRed:1.0 green:0.45 blue:0.45 alpha:1.0] forState:UIControlStateNormal];
    [_resetButton addTarget:self action:@selector(didTapResetItem) forControlEvents:UIControlEventTouchUpInside];
    [_sliderContainer addSubview:_resetButton];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    _grabber.frame        = CGRectMake((w - 32.0) * 0.5, 4.0, 32.0, 3.5);
    _targetButton.frame   = CGRectMake(10, 12, 56, 24);
    _closeButton.frame    = CGRectMake(w - 36, 8, 30, 32);
    _respringButton.frame = CGRectMake(w - 66, 8, 28, 32);
    _titleLabel.frame     = CGRectMake(72, 12, w - 144, 24);

    _tileScroll.frame      = CGRectMake(0, 42, w, 70);
    _sliderContainer.frame = CGRectMake(0, 42, w, 70);

    _backButton.frame  = CGRectMake(6, 15, 28, 36);
    _resetButton.frame = CGRectMake(w - 50, 19, 44, 28);
    _valueLabel.frame  = CGRectMake(36, 4, w - 90, 18);
    _slider.frame      = CGRectMake(38, 26, w - 92, 30);
}

#pragma mark - Dragging

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    UIView *v = touch.view;
    while (v && v != self) {
        if ([v isKindOfClass:[UISlider class]] || [v isKindOfClass:[UIButton class]]) {
            return NO;
        }
        if (v == _tileScroll) {
            return NO;
        }
        v = v.superview;
    }
    return YES;
}

- (CGPoint)clampedCenter:(CGPoint)proposed inHost:(UIView *)host {
    CGRect bounds = host.bounds;
    CGFloat halfW = CGRectGetWidth(self.bounds) * 0.5;
    CGFloat halfH = CGRectGetHeight(self.bounds) * 0.5;
    CGFloat topSafe = 22.0;
    CGFloat botSafe = 6.0;
    if (@available(iOS 11.0, *)) {
        topSafe = MAX(22.0, host.safeAreaInsets.top + 2.0);
        botSafe = MAX(6.0, host.safeAreaInsets.bottom + 4.0);
    }
    CGFloat minX = halfW + 4.0;
    CGFloat maxX = CGRectGetWidth(bounds) - halfW - 4.0;
    CGFloat minY = topSafe + halfH;
    CGFloat maxY = CGRectGetHeight(bounds) - botSafe - halfH;
    CGFloat x = (minX <= maxX) ? MIN(MAX(proposed.x, minX), maxX) : CGRectGetMidX(bounds);
    CGFloat y = (minY <= maxY) ? MIN(MAX(proposed.y, minY), maxY) : CGRectGetMidY(bounds);
    return CGPointMake(x, y);
}

- (void)handlePan:(UIPanGestureRecognizer *)gr {
    UIView *host = self.superview;
    if (!host) return;

    if (gr.state == UIGestureRecognizerStateBegan) {
        _panStartCenter = self.center;
    } else if (gr.state == UIGestureRecognizerStateChanged) {
        CGPoint t = [gr translationInView:host];
        CGPoint next = CGPointMake(_panStartCenter.x + t.x, _panStartCenter.y + t.y);
        self.center = [self clampedCenter:next inHost:host];
    } else if (gr.state == UIGestureRecognizerStateEnded || gr.state == UIGestureRecognizerStateCancelled) {
        _hasCustomPosition = YES;
        _savedCenter = self.center;
    }
}

#pragma mark - Target selection

- (NSString *)currentTargetKey {
    if (_targetIndex < 0 || _targetIndex >= (NSInteger)_targets.count) return LYTargetGlobal;
    return _targets[_targetIndex];
}

- (void)updateTargetTitle {
    NSString *t = [self currentTargetKey];
    NSString *label = @"Global";
    if ([t isEqualToString:LYTargetDock]) label = @"Dock";
    else if ([t isEqualToString:LYTargetFolder]) label = @"Folder";
    else if ([t hasPrefix:@"page."]) label = [NSString stringWithFormat:@"Page %ld", (long)(_currentPageIndex + 1)];
    [_targetButton setTitle:label forState:UIControlStateNormal];
}

- (void)cycleTarget {
    _targetIndex = (_targetIndex + 1) % MAX(1, (NSInteger)_targets.count);
    [self updateTargetTitle];
    if (_activeItem) [self loadSliderForItem:_activeItem];
}

#pragma mark - Show / Hide

- (void)toggleInView:(UIView *)hostView currentPageIndex:(NSInteger)pageIndex {
    if (_visible) [self dismiss];
    else [self showInView:hostView currentPageIndex:pageIndex];
}

- (void)showInView:(UIView *)hostView currentPageIndex:(NSInteger)pageIndex {
    if (!hostView) return;
    _currentPageIndex = MAX(0, pageIndex);
    _targets = @[ LYTargetGlobal, LYTargetPage(_currentPageIndex), LYTargetDock, LYTargetFolder ];
    _targetIndex = 0;
    [self updateTargetTitle];
    [self showTiles];

    CGFloat hostW = CGRectGetWidth(hostView.bounds);
    CGFloat margin = 8.0;
    CGFloat topY = 26.0;
    if (@available(iOS 11.0, *)) {
        topY = MAX(26.0, hostView.safeAreaInsets.top + 4.0);
    }
    CGFloat panelH = 116.0;
    self.bounds = CGRectMake(0, 0, hostW - margin * 2.0, panelH);
    if (_hasCustomPosition) {
        self.center = [self clampedCenter:_savedCenter inHost:hostView];
    } else {
        self.center = CGPointMake(hostW * 0.5, topY + panelH * 0.5);
    }

    if (self.superview != hostView) {
        [hostView addSubview:self];
    } else {
        [hostView bringSubviewToFront:self];
    }

    _visible = YES;
    self.hidden = NO;
    self.transform = CGAffineTransformMakeTranslation(0, -16);
    self.alpha = 0.0;
    [UIView animateWithDuration:0.22 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0.6 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.transform = CGAffineTransformIdentity;
        self.alpha = 1.0;
    } completion:nil];
}

- (void)dismiss {
    if (!_visible) return;
    _visible = NO;
    [UIView animateWithDuration:0.16 animations:^{
        self.alpha = 0.0;
        self.transform = CGAffineTransformMakeTranslation(0, -12);
    } completion:^(BOOL finished) {
        if (!self->_visible) {
            self.hidden = YES;
            self.transform = CGAffineTransformIdentity;
        }
    }];
}

#pragma mark - Navigation

- (void)showTiles {
    _activeItem = nil;
    _titleLabel.text = _needsRespring ? @"Tap ↻ to apply" : @"Lyra";
    _tileScroll.hidden = NO;
    _sliderContainer.hidden = YES;
}

- (void)didTapTile:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)_items.count) return;
    _activeItem = _items[idx];
    [self loadSliderForItem:_activeItem];
    _tileScroll.hidden = YES;
    _sliderContainer.hidden = NO;
}

- (void)loadSliderForItem:(LYEditorItem *)item {
    _titleLabel.text = item.title;
    _slider.minimumValue = (float)item.minVal;
    _slider.maximumValue = (float)item.maxVal;

    LYPrefs *prefs = [LYPrefs shared];
    double val = item.defaultVal;
    if (item.kind == LYEditorKindLayout) {
        NSNumber *n = [prefs layoutValueForKey:item.key target:[self currentTargetKey]];
        if (n) val = [n doubleValue];
    } else {
        val = [prefs doubleForKey:item.key fallback:item.defaultVal];
    }
    _slider.value = (float)val;
    [self updateValueLabel:val forItem:item];
}

- (void)updateValueLabel:(double)val forItem:(LYEditorItem *)item {
    if (item.integerOnly) {
        _valueLabel.text = [NSString stringWithFormat:@"%ld", (long)llround(val)];
    } else if (item.maxVal <= 2.0) {
        _valueLabel.text = [NSString stringWithFormat:@"%.2f", val];
    } else {
        _valueLabel.text = [NSString stringWithFormat:@"%.1f", val];
    }
}

#pragma mark - Slider actions

- (void)sliderChanged:(UISlider *)sender {
    if (!_activeItem) return;
    double val = _activeItem.integerOnly ? llround(sender.value) : sender.value;
    if (_activeItem.integerOnly) sender.value = (float)val;
    [self updateValueLabel:val forItem:_activeItem];

    LYPrefs *prefs = [LYPrefs shared];
    if (_activeItem.kind == LYEditorKindLayout) {
        [prefs setLayoutValue:@(val) forKey:_activeItem.key target:[self currentTargetKey] persist:NO];
    } else {
        if ([_activeItem.key isEqualToString:LYKeyGridCardAlpha]) {
            [prefs setObject:@(val > 0.01) forKey:LYKeyShowGridCard persist:NO];
        }
        [prefs setObject:@(val) forKey:_activeItem.key persist:NO];
    }

    if (_activeItem.needsRespring) {
        _needsRespring = YES;
        _respringButton.hidden = NO;
    } else if (self.onLiveUpdate) {
        self.onLiveUpdate();
    }
}

- (void)sliderFinished:(UISlider *)sender {
    if (!_activeItem) return;
    LYPrefs *prefs = [LYPrefs shared];
    if (_activeItem.kind == LYEditorKindLayout) {
        [prefs persistKey:LYKeyLayout];
    } else {
        if ([_activeItem.key isEqualToString:LYKeyGridCardAlpha]) {
            [prefs persistKey:LYKeyShowGridCard];
        }
        [prefs persistKey:_activeItem.key];
    }
}

- (void)didTapResetItem {
    if (!_activeItem) return;
    LYPrefs *prefs = [LYPrefs shared];
    if (_activeItem.kind == LYEditorKindLayout) {
        [prefs setLayoutValue:nil forKey:_activeItem.key target:[self currentTargetKey] persist:YES];
    } else {
        [prefs setObject:nil forKey:_activeItem.key persist:YES];
    }
    [self loadSliderForItem:_activeItem];
    if (!_activeItem.needsRespring && self.onLiveUpdate) {
        self.onLiveUpdate();
    }
}

- (void)didTapResetAll {
    UIResponder *r = self;
    UIViewController *presenter = nil;
    while (r) {
        if ([r isKindOfClass:[UIViewController class]]) {
            presenter = (UIViewController *)r;
            while (presenter.presentedViewController) presenter = presenter.presentedViewController;
            break;
        }
        r = [r nextResponder];
    }
    if (!presenter) {
        UIWindow *win = self.window ?: [UIApplication sharedApplication].keyWindow;
        presenter = win.rootViewController;
        while (presenter.presentedViewController) presenter = presenter.presentedViewController;
    }

    void (^performReset)(void) = ^{
        LYPrefs *prefs = [LYPrefs shared];
        [prefs setObject:nil forKey:LYKeyLayout persist:YES];
        [prefs setObject:nil forKey:LYKeyShowGridCard persist:YES];
        [prefs setObject:nil forKey:LYKeyGridCardAlpha persist:YES];
        [prefs setObject:nil forKey:LYKeyGridCardRadius persist:YES];
        [prefs setObject:nil forKey:LYKeyGridCardPadding persist:YES];
        [prefs setObject:nil forKey:LYKeyLabelFontSize persist:YES];
        [prefs setObject:nil forKey:LYKeyLabelOffsetX persist:YES];
        [prefs setObject:nil forKey:LYKeyLabelOffsetY persist:YES];
        [prefs setObject:nil forKey:LYKeyWelcomeText persist:YES];
        self->_needsRespring = YES;
        self->_respringButton.hidden = NO;
        [self showTiles];
        if (self.onLiveUpdate) self.onLiveUpdate();
    };

    if (!presenter) {
        performReset();
        return;
    }

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Reset All?"
                                                                   message:@"Reset all layout, card, and label tweaks back to default?"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Reset All" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        performReset();
    }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)didTapRespring {
    if (self.onRespringRequest) self.onRespringRequest();
}

@end
