#import "NCodeRateBadge.h"
#import <math.h>
#import <CoreFoundation/CoreFoundation.h>
static NSDictionary *Dict(id x){return [x isKindOfClass:NSDictionary.class]?x:nil;}
static NSString *String(id x){return [x isKindOfClass:NSString.class]?x:nil;}
static NSNumber *Number(id x){return [x isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)x)!=CFBooleanGetTypeID()?x:nil;}
static NSString *CleanName(id x){NSString *s=String(x); if(!s.length)return nil;
    s=[[s componentsSeparatedByCharactersInSet:[NSCharacterSet controlCharacterSet]] componentsJoinedByString:@""];s=[s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    // Never display a full email address, even if supplied as a workspace label.
    s=[s componentsSeparatedByString:@"@"].firstObject;
    if(s.length>32)s=[s substringToIndex:NSMaxRange([s rangeOfComposedCharacterSequenceAtIndex:30])];return s.length?s:nil;
}
@interface NCodeRateBadge () {
    NSString *_name;
    NSNumber *_fiveHourRemaining,*_weeklyRemaining;
    BOOL _loggedIn;
}
@end
@implementation NCodeRateBadge
@synthesize fiveHourRemaining=_fiveHourRemaining,weeklyRemaining=_weeklyRemaining;
- (instancetype)initWithFrame:(NSRect)f {if((self=[super initWithFrame:f])){_dark=YES;_language=@"ru";[self setAccessibilityElement:YES];[self setAccessibilityRole:NSAccessibilityGroupRole];[self refresh];}return self;}
- (BOOL)isRu {return !_language.length||[_language hasPrefix:@"ru"];}
- (NSString *)accountName {return [_name isEqual:@"API key"]?nil:_name;}
- (NSString *)shortName {return _preferredName.length?_preferredName:_name?:(_loggedIn?([self isRu]?@"Аккаунт":@"Account"):([self isRu]?@"Нет аккаунта":@"No account"));}
- (NSSize)intrinsicContentSize {return NSMakeSize(220,52);}
- (void)setPreferredName:(NSString *)v {_preferredName=[CleanName(v) copy];[self refresh];}
- (void)setDark:(BOOL)v {_dark=v;[self refresh];}
- (void)setLanguage:(NSString *)v {_language=[v copy];[self refresh];}
- (void)updateAccount:(NSDictionary *)response {
    NSDictionary *a=Dict(Dict(response)[@"account"]);NSString *type=String(a[@"type"]);BOOL logged=type.length>0;
    NSString *name=CleanName(a[@"workspaceName"]);if(!name)name=CleanName(a[@"email"]);if(!name&&[type isEqual:@"apiKey"])name=@"API key";
    if(!logged||logged!=_loggedIn||(_name!=name&&![_name isEqualToString:name])){_fiveHourRemaining=nil;_weeklyRemaining=nil;}
    _loggedIn=logged;_name=[name copy];[self refresh];
}
- (void)updateLimits:(NSDictionary *)response {
    NSDictionary *r=Dict(response),*b=Dict(r[@"rateLimitsByLimitId"]),*s=Dict(b[@"codex"]);
    if(!s){NSDictionary *fallback=Dict(r[@"rateLimits"]);NSString *bucket=String(fallback[@"limitId"]);if(!bucket.length||[bucket isEqual:@"codex"])s=fallback;}
    NSNumber *hour=nil,*week=nil;
    for(NSString *key in @[@"primary",@"secondary"]){NSDictionary *w=Dict(s[key]);NSNumber *duration=Number(w[@"windowDurationMins"]),*used=Number(w[@"usedPercent"]);double u=used.doubleValue;
        if(!used||!isfinite(u)||u<0||u>100||!duration)continue;
        NSNumber *remaining=@(100.0-u);
        if([duration isEqualToNumber:@300])hour=remaining;else if([duration isEqualToNumber:@10080])week=remaining;
    }
    _fiveHourRemaining=hour;_weeklyRemaining=week;[self refresh];
}
- (NSString *)label:(NSNumber *)n {return n?[NSString stringWithFormat:@"%.0f%%",n.doubleValue]:@"—";}
- (void)refresh {NSString *title=[NSString stringWithFormat:@"%@, %@ %@, %@ %@",self.shortName,[self isRu]?@"5 часов осталось":@"5 hours remaining",[self label:_fiveHourRemaining],[self isRu]?@"неделя осталось":@"week remaining",[self label:_weeklyRemaining]];[self setAccessibilityLabel:title];self.toolTip=title;[self setNeedsDisplay:YES];}
- (void)arcAt:(NSPoint)c radius:(CGFloat)r start:(CGFloat)a end:(CGFloat)b color:(NSColor *)color dashed:(BOOL)dashed {
    if(b<=a)return;NSBezierPath *path=[NSBezierPath bezierPath];[path appendBezierPathWithArcWithCenter:c radius:r startAngle:a endAngle:b];path.lineWidth=3.5;path.lineCapStyle=NSRoundLineCapStyle;if(dashed){CGFloat lengths[]={2,4};[path setLineDash:lengths count:2 phase:0];}[color setStroke];[path stroke];
}
- (NSColor *)progressStrokeColor {
    // Both halves intentionally use the same monochrome foreground.
    return [NSColor colorWithSRGBRed:_dark?1:.13 green:_dark?1:.13 blue:_dark?1:.13 alpha:1];
}
- (void)drawRect:(NSRect)dirty {
    [super drawRect:dirty];if(self.bounds.size.width<60)return;
    CGFloat h=NSHeight(self.bounds),w=NSWidth(self.bounds);NSPoint c=NSMakePoint(23,h/2);CGFloat r=17;
    NSColor *muted=[NSColor colorWithCalibratedWhite:_dark?.28:.78 alpha:1],*progress=self.progressStrokeColor;
    [self arcAt:c radius:r start:7 end:173 color:muted dashed:!_fiveHourRemaining];[self arcAt:c radius:r start:187 end:353 color:muted dashed:!_weeklyRemaining];
    [self arcAt:c radius:r start:7 end:7+166*_fiveHourRemaining.doubleValue/100 color:progress dashed:NO];[self arcAt:c radius:r start:187 end:187+166*_weeklyRemaining.doubleValue/100 color:progress dashed:NO];
    NSMutableParagraphStyle *para=[NSMutableParagraphStyle new];para.lineBreakMode=NSLineBreakByTruncatingTail;
    NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:[NSColor colorWithCalibratedWhite:_dark?.91:.16 alpha:1],NSParagraphStyleAttributeName:para};
    [self.shortName drawInRect:NSMakeRect(49,h/2+1,MAX(0,w-52),16) withAttributes:attrs];
    NSString *l=[NSString stringWithFormat:@"%@ %@  ·  %@ %@",[self isRu]?@"5ч":@"5h",[self label:_fiveHourRemaining],[self isRu]?@"7д":@"7d",[self label:_weeklyRemaining]];
    attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:11 weight:NSFontWeightMedium],NSForegroundColorAttributeName:[NSColor colorWithCalibratedWhite:_dark?.72:.32 alpha:1],NSParagraphStyleAttributeName:para};[l drawInRect:NSMakeRect(49,h/2-15,MAX(0,w-52),14) withAttributes:attrs];
}
@end
