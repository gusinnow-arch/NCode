#import <Cocoa/Cocoa.h>
#import "NCodeRateBadge.h"
#import <math.h>
#define CHECK(x) do {if(!(x)){NSLog(@"Failed %s line %d",#x,__LINE__);return 1;}}while(0)
int main(void){@autoreleasepool{
NCodeRateBadge *b=[[NCodeRateBadge alloc]initWithFrame:NSMakeRect(0,0,220,52)];
CHECK(!b.fiveHourRemaining&&!b.weeklyRemaining);
NSColor *white=[b.progressStrokeColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]; CHECK(white && white.redComponent>.99 && white.greenComponent>.99 && white.blueComponent>.99);
b.dark=NO; NSColor *ink=[b.progressStrokeColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]; CHECK(ink && ink.redComponent<.2 && fabs(ink.redComponent-ink.greenComponent)<.001 && fabs(ink.redComponent-ink.blueComponent)<.001); b.dark=YES;
[b updateAccount:@{@"account":@{@"type":@"chatgpt",@"email":@"example@example.com"}}];CHECK([b.shortName isEqual:@"example"]);
[b updateLimits:@{@"rateLimitsByLimitId":@{@"codex":@{@"primary":@{@"windowDurationMins":@300,@"usedPercent":@100},@"secondary":@{@"windowDurationMins":@10080,@"usedPercent":@0}}}}];CHECK([b.fiveHourRemaining isEqual:@0]&&[b.weeklyRemaining isEqual:@100]);
[b updateLimits:@{@"rateLimits":@{@"primary":@{@"windowDurationMins":@10080,@"usedPercent":@25},@"secondary":@{@"windowDurationMins":@300,@"usedPercent":@55}}}];CHECK([b.fiveHourRemaining isEqual:@45]&&[b.weeklyRemaining isEqual:@75]);
[b updateLimits:@{@"rateLimits":@{@"primary":@{@"windowDurationMins":@299,@"usedPercent":@5},@"secondary":@{@"windowDurationMins":@10080,@"usedPercent":@101}}}];CHECK(!b.fiveHourRemaining&&!b.weeklyRemaining);
[b updateLimits:@{@"rateLimits":@{@"limitId":@"other",@"primary":@{@"windowDurationMins":@300,@"usedPercent":@1}}}];CHECK(!b.fiveHourRemaining);
[b updateLimits:@{@"rateLimits":@{@"primary":@{@"windowDurationMins":@300,@"usedPercent":@YES}}}];CHECK(!b.fiveHourRemaining);
[b updateAccount:nil];CHECK(!b.fiveHourRemaining&&!b.weeklyRemaining);puts("PASS account short label + actual 5h/week remaining, absent/out of range/wrong bucket");return 0;
}}
