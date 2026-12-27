#import "NCodeSnowView.h"
#import <QuartzCore/QuartzCore.h>
#import <CoreGraphics/CoreGraphics.h>
#import <math.h>
#import <dispatch/dispatch.h>

@interface NCodeSnowView ()
@property (nonatomic, strong) CAEmitterLayer *snowEmitter;
@property (nonatomic, weak) NSWindow *observedWindow;
@end

@implementation NCodeSnowView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) [self configureSnow];
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super initWithCoder:coder];
    if (self) [self configureSnow];
    return self;
}

- (void)configureSnow {
    _snowEnabled = YES;
    self.wantsLayer = YES;
    self.layer.masksToBounds = YES;
    self.layer.backgroundColor = NULL;
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver:self
                                                          selector:@selector(snowVisibilityChanged:)
                                                              name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification
                                                            object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [[[NSWorkspace sharedWorkspace] notificationCenter] removeObserver:self];
}

- (NSView *)hitTest:(NSPoint)point {
    (void)point;
    return nil;
}

- (BOOL)isAccessibilityElement { return NO; }
- (BOOL)isOpaque { return NO; }

- (void)setSnowEnabled:(BOOL)snowEnabled {
    _snowEnabled = snowEnabled;
    [self refreshSnow];
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    if (self.observedWindow) {
        [center removeObserver:self name:nil object:self.observedWindow];
    }
    self.observedWindow = self.window;
    if (self.window) {
        for (NSNotificationName name in @[NSWindowDidChangeOcclusionStateNotification,
                                          NSWindowDidMiniaturizeNotification,
                                          NSWindowDidDeminiaturizeNotification]) {
            [center addObserver:self selector:@selector(snowVisibilityChanged:)
                           name:name object:self.window];
        }
    }
    [self refreshSnow];
}

- (void)viewDidHide {
    [super viewDidHide];
    [self refreshSnow];
}

- (void)viewDidUnhide {
    [super viewDidUnhide];
    [self refreshSnow];
}

- (void)snowVisibilityChanged:(NSNotification *)notification {
    (void)notification;
    [self refreshSnow];
}

// Procedural texture: a single softly antialiased dot; retained by the emitter cells.
- (CGImageRef)newSnowImage CF_RETURNS_RETAINED {
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(NULL, 16, 16, 8, 64, space,
                          (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    if (!ctx) {
        CGColorSpaceRelease(space);
        return NULL;
    }
    CGFloat colors[] = {1, 1, 1, 1, 1, 1, 1, 0};
    CGFloat locations[] = {0, 1};
    CGGradientRef gradient = CGGradientCreateWithColorComponents(space, colors, locations, 2);
    if (gradient) {
        CGContextDrawRadialGradient(ctx, gradient, CGPointMake(8, 8), 1.8,
                                    CGPointMake(8, 8), 8, 0);
        CGGradientRelease(gradient);
    }
    CGImageRef image = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(space);
    return image;
}

- (CAEmitterCell *)snowCellWithImage:(CGImageRef)image large:(BOOL)large {
    CAEmitterCell *cell = [CAEmitterCell emitterCell];
    cell.contents = (__bridge id)image;
    cell.birthRate = large ? 0.85 : 2.4;
    cell.lifetime = large ? 22.0 : 19.0;
    cell.lifetimeRange = 2.0;
    cell.velocity = large ? 35.0 : 43.0;
    cell.velocityRange = 7.0;
    cell.emissionLongitude = -(CGFloat)M_PI_2;
    cell.emissionRange = 0.25;
    cell.xAcceleration = large ? 0.4 : 0.8;
    cell.yAcceleration = -0.75;
    cell.scale = large ? 0.38 : 0.19;
    cell.scaleRange = large ? 0.11 : 0.08;
    cell.alphaRange = 0.08;
    cell.alphaSpeed = -0.007;
    // Low opacity remains legible over both text and cards.
    cell.color = [[NSColor colorWithSRGBRed:0.72 green:0.86 blue:1.0
                                      alpha:(large ? 0.30 : 0.22)] CGColor];
    return cell;
}

- (void)refreshSnow {
    if (![NSThread isMainThread]) {
        __weak NCodeSnowView *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf refreshSnow]; });
        return;
    }
    NSWindow *window = self.window;
    BOOL reduced = [[NSWorkspace sharedWorkspace] accessibilityDisplayShouldReduceMotion];
    BOOL visible = window && window.isVisible && !window.isMiniaturized &&
                   (window.occlusionState & NSWindowOcclusionStateVisible) &&
                   !self.isHiddenOrHasHiddenAncestor && self.bounds.size.width > 0 &&
                   self.bounds.size.height > 0;
    if (!self.snowEnabled || reduced || !visible) {
        [self.snowEmitter removeFromSuperlayer];
        self.snowEmitter = nil;
        return;
    }
    if (!self.snowEmitter) {
        CGImageRef texture = [self newSnowImage];
        if (!texture) return;
        CAEmitterLayer *emitter = [CAEmitterLayer layer];
        emitter.frame = self.bounds;
        emitter.emitterShape = kCAEmitterLayerLine;
        emitter.emitterMode = kCAEmitterLayerOutline;
        emitter.renderMode = kCAEmitterLayerUnordered;
        emitter.emitterCells = @[[self snowCellWithImage:texture large:NO],
                                 [self snowCellWithImage:texture large:YES]];
        CGImageRelease(texture);
        self.snowEmitter = emitter;
        [self updateEmitterGeometry];
        [self.layer addSublayer:emitter];
    }
}

- (void)updateEmitterGeometry {
    CAEmitterLayer *emitter = self.snowEmitter;
    if (!emitter) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    emitter.frame = self.bounds;
    emitter.emitterSize = CGSizeMake(NSWidth(self.bounds) + 60.0, 1.0);
    emitter.emitterPosition = CGPointMake(NSMidX(self.bounds), NSMaxY(self.bounds) + 10.0);
    [CATransaction commit];
}

- (void)layout {
    [super layout];
    [self refreshSnow];
    [self updateEmitterGeometry];
}

@end
