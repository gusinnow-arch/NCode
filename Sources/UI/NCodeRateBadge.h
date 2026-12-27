#import <Cocoa/Cocoa.h>
@interface NCodeRateBadge : NSView
@property(nonatomic) BOOL dark;
@property(nonatomic,copy) NSString *language;
@property(nonatomic,copy) NSString *preferredName;
@property(nonatomic,readonly) NSString *shortName;
@property(nonatomic,readonly) NSString *accountName;
@property(nonatomic,readonly) NSNumber *fiveHourRemaining;
@property(nonatomic,readonly) NSNumber *weeklyRemaining;
@property(nonatomic,readonly) NSColor *progressStrokeColor;
- (void)updateAccount:(NSDictionary *)accountResponse;
- (void)updateLimits:(NSDictionary *)rateLimitResponse;
@end
