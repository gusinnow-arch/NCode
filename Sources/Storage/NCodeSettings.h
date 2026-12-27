#import <Foundation/Foundation.h>
@interface NCodeSettings : NSObject
@property(copy) NSString *theme, *language, *cliPath, *defaultFolder, *modelID, *displayName;
@property CGFloat fontSize;
@property BOOL snowEnabled;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
@end
