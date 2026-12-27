#import <AppKit/AppKit.h>

/// Decorative, noninteractive snow; respects system Reduce Motion and window visibility.
@interface NCodeSnowView : NSView
@property (nonatomic, getter=isSnowEnabled) BOOL snowEnabled;
@end
