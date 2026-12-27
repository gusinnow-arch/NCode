#import <Cocoa/Cocoa.h>
#import "NCodeWindow.h"
#import "NCodeSettings.h"
#import "NCodeHistory.h"
#import <stdlib.h>
#import <math.h>

// Observe actual AppKit controls; send clicks through their wired targets/actions.
// No app-server calls are made by this test: those must come from the production UI.
static BOOL Wait(BOOL (^predicate)(void)) {
    NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:8];
    while(!predicate() && [deadline timeIntervalSinceNow]>0)
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.015]];
    return predicate();
}
static BOOL Mark(NSURL *dir,NSString *name) {
    return [[NSData data] writeToURL:[dir URLByAppendingPathComponent:name] options:0 error:NULL];
}
static void Snapshot(NSView *view, NSString *name) {
    NSString *dir=[NSProcessInfo processInfo].environment[@"NCODE_TEST_SCREENSHOTS"];
    if(!dir.length)return;
    @try {
        [view layoutSubtreeIfNeeded];[view displayIfNeeded];NSRect bounds=view.bounds;
        NSBitmapImageRep *rep=[view bitmapImageRepForCachingDisplayInRect:bounds];if(!rep)return;
        [view cacheDisplayInRect:bounds toBitmapImageRep:rep];
        NSData *data=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        [data writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES];
    } @catch(NSException *e) { NSLog(@"Optional snapshot skipped: %@",e.reason); }
}

// These metrics are produced by the visible transcript renderer itself, not a second model.
@interface NSTextView (NCodePanelMetrics)
- (NSRect)panelRectForRange:(NSRange)range;
- (NSColor *)panelColorForRole:(NSString *)role;
@end

static NSRange PanelRange(NSTextView *chat, NSString *role, NSString *fragment) {
    NSRange hit=[chat.string rangeOfString:fragment];
    if(hit.location==NSNotFound || !chat.textStorage.length){ NSLog(@"PanelRange: missing synthetic fragment for role %@, length %lu",role,(unsigned long)chat.textStorage.length); return NSMakeRange(NSNotFound,0); }
    NSRange range=NSMakeRange(0,0);
    id stored=[chat.textStorage attribute:@"NCodePanelRole" atIndex:hit.location longestEffectiveRange:&range inRange:NSMakeRange(0,chat.textStorage.length)];
    if(![stored isEqual:role] || NSMaxRange(hit)>NSMaxRange(range)){ NSLog(@"PanelRange: role expected %@, got %@, text span %@, full role span %@",role,stored,NSStringFromRange(hit),NSStringFromRange(range)); return NSMakeRange(NSNotFound,0); }
    return range;
}
static BOOL NearRGB(NSColor *color, CGFloat r,CGFloat g,CGFloat b,CGFloat tolerance) {
    color=[color colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    return color && fabs(color.redComponent-r)<=tolerance && fabs(color.greenComponent-g)<=tolerance &&
        fabs(color.blueComponent-b)<=tolerance && color.alphaComponent>.95;
}
static NSString *RGBDescription(NSColor *c) {
    c=[c colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    return c?[NSString stringWithFormat:@"sRGB %.3f,%.3f,%.3f a=%.3f",c.redComponent,c.greenComponent,c.blueComponent,c.alphaComponent]:@"no convertible color";
}
static BOOL Panels(NSTextView *chat, NSString *assistantFragment, BOOL requireOnScreen) {
    if(![chat respondsToSelector:@selector(panelRectForRange:)] || ![chat respondsToSelector:@selector(panelColorForRole:)] ||
       !chat.window || chat.isHiddenOrHasHiddenAncestor){
        NSLog(@"Panel renderer not visible: class %@ methods %d/%d window %d hidden %d",NSStringFromClass(chat.class),[chat respondsToSelector:@selector(panelRectForRange:)],[chat respondsToSelector:@selector(panelColorForRole:)],chat.window!=nil,chat.isHiddenOrHasHiddenAncestor); return NO;
    }
    [chat.window.contentView layoutSubtreeIfNeeded];
    [chat.layoutManager ensureLayoutForTextContainer:chat.textContainer];
    NSRange u=PanelRange(chat,@"user",@"Проверка:"),a=PanelRange(chat,@"assistant",assistantFragment);
    if(u.location==NSNotFound || a.location==NSNotFound)return NO;
    NSRect user=[chat panelRectForRange:u], assistant=[chat panelRectForRange:a];
    const CGFloat edge=10;
    BOOL geometry=NSWidth(user)>35 && NSHeight(user)>22 && NSWidth(assistant)>35 && NSHeight(assistant)>22 &&
      NSMinX(user)>NSMinX(assistant)+edge && NSMaxX(user)>NSMaxX(assistant)+edge &&
      NSMinY(user)<NSMinY(assistant) && NSMaxY(user)<=NSMinY(assistant)+1 &&
      NSMinX(assistant)>=NSMinX(chat.bounds)-1 && NSMaxX(user)<=NSMaxX(chat.bounds)+1 &&
      NSMaxX(assistant)<=NSMaxX(chat.bounds)+1 && NSMinX(user)>=NSMinX(chat.bounds)-1;
    NSColor *userColor=[chat panelColorForRole:@"user"], *assistantColor=[chat panelColorForRole:@"assistant"];
    BOOL color=NearRGB(userColor,0,168./255.,239./255.,.05) && NearRGB(assistantColor,36./255.,36./255.,36./255.,.045);
    NSRange textHit=[chat.string rangeOfString:assistantFragment];
    NSColor *ink=[chat.textStorage attribute:NSForegroundColorAttributeName atIndex:textHit.location effectiveRange:NULL];
    ink=[ink colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    BOOL contrast=ink && MIN(ink.redComponent,MIN(ink.greenComponent,ink.blueComponent))>=.83 && ink.alphaComponent>.95;
    // Do not test a hidden shadow view; scroll the real transcript into view when
    // later command/diff panels fill the viewport.
    if(requireOnScreen && !(NSIntersectsRect(user,chat.visibleRect)&&NSIntersectsRect(assistant,chat.visibleRect)))
        [chat scrollRectToVisible:NSUnionRect(user,assistant)];
    BOOL visible=!requireOnScreen || (NSIntersectsRect(user,chat.visibleRect)&&NSIntersectsRect(assistant,chat.visibleRect));
    NSLog(@"Panel geometry/color: user %@; assistant %@; document %@; visible %@; user intersection %@; assistant intersection %@; geometry %d color %d contrast %d visible %d; user %@; assistant %@; ink %@",
          NSStringFromRect(user),NSStringFromRect(assistant),NSStringFromRect(chat.bounds),NSStringFromRect(chat.visibleRect),NSStringFromRect(NSIntersectionRect(user,chat.visibleRect)),NSStringFromRect(NSIntersectionRect(assistant,chat.visibleRect)),geometry,color,contrast,visible,RGBDescription(userColor),RGBDescription(assistantColor),RGBDescription(ink));
    return geometry && color && contrast && visible;
}

#define REQUIRE(expr,note) do { if(!(expr)) { NSLog(@"FAIL: %@ (UI status: %@)",note,[[w valueForKey:@"status"] stringValue]); return 1; } } while(0)

int main(int argc, const char **argv) { @autoreleasepool {
    if(argc!=2) { fprintf(stderr,"usage: WindowTests temporary-root\n");return 2; }
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    [NSApp finishLaunching];
    NSString *suite=[@"NCode.WindowTest." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];
    NSURL *tmp=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]] isDirectory:YES];
    NSURL *proj=[tmp URLByAppendingPathComponent:@"Пробел в пути" isDirectory:YES];
    NSURL *store=[tmp URLByAppendingPathComponent:@"Storage" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:proj withIntermediateDirectories:YES attributes:nil error:NULL];
    if(!Mark(proj,@".ncode-test-directory"))return 2;
    NCodeSettings *prefs=[[NCodeSettings alloc] initWithDefaults:ud];
    prefs.defaultFolder=proj.path;prefs.language=@"ru";prefs.theme=@"dark";
    prefs.cliPath=[NSFileManager.defaultManager.currentDirectoryPath stringByAppendingPathComponent:@"Tests/UI/fake-app-server"];
    NCodeHistory *history=[[NCodeHistory alloc] initWithDirectory:store];
    NCodeWindow *w=[[NCodeWindow alloc] initWithSettings:prefs history:history connectOnOpen:YES];
    @try {
        [w showWindow:nil];[w.window.contentView layoutSubtreeIfNeeded];
        NSTextView *input=[w valueForKey:@"input"],*chat=[w valueForKey:@"chat"];
        NSButton *send=[w valueForKey:@"sendButton"],*fresh=[w valueForKey:@"newButton"];
        NSTableView *table=[w valueForKey:@"table"];
        REQUIRE(Wait(^BOOL{return send.enabled;}),@"Initialize and enable Send");
        Snapshot(w.window.contentView,@"start.png");
        input.string=@"Проверка: \"$HOME\"\n2+2?";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Часть первая"];}),@"First partial delta renders before final reply");
        Snapshot(w.window.contentView,@"partial.png");
        REQUIRE(Panels(chat,@"Часть первая",YES),@"Visible delta in left graphite bubble; user right cyan bubble");
        REQUIRE(![chat.string containsString:@": четыре."] && [send.title isEqual:@"■"],@"Still generating");
        REQUIRE(Mark(proj,@".saw-first-delta"),@"Acknowledge rendered delta");
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Часть первая: четыре."] && [send.title isEqual:@"↑"];}),@"Completed streamed reply");
        REQUIRE([chat.string containsString:@"+четыре"] && [chat.string containsString:@"fixture output"],@"Diff and command output");
        NSArray *saved=[[[[NCodeHistory alloc] initWithDirectory:store] sessionForID:@"ncode-e2e-session"] objectForKey:@"messages"];
        REQUIRE([saved count]>=3,@"Saved transcript reopened from disk");

        REQUIRE(Panels(chat,@"Часть первая: четыре.",YES),@"Final bubbles have correct text, alignment, colors and bounds");
        Snapshot(w.window.contentView,@"transcript.png");
        NSRect wide=w.window.frame;
        [w.window setContentSize:NSMakeSize(680,460)];
        REQUIRE(Wait(^BOOL{return Panels(chat,@"Часть первая: четыре.",NO);}),@"Narrow window keeps bubble bounds and alignment");
        Snapshot(w.window.contentView,@"transcript-compact.png");
        [w.window setFrame:wide display:YES];
        [w.window.contentView layoutSubtreeIfNeeded];
        [fresh performClick:nil]; REQUIRE([[w valueForKey:@"welcome"] isHidden]==NO,@"New session returns to welcome");
        NSArray *rows=[w valueForKey:@"rows"];NSUInteger row=[rows indexOfObjectPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){return [r[@"id"] isEqual:@"ncode-e2e-session"];}];
        REQUIRE(row!=NSNotFound,@"History shows original session");
        [table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
        REQUIRE(Wait(^BOOL{return [NSFileManager.defaultManager fileExistsAtPath:[[proj URLByAppendingPathComponent:@".read-after-resume"] path]] && send.enabled && [chat.string containsString:@"Часть первая: четыре."];}),@"Reopen row → resume/read");
        input.string=@"Длинный вопрос";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Ожидаю остановку"] && [send.title isEqual:@"■"] && send.enabled;}),@"Second request streaming");
        [send performClick:nil]; REQUIRE(Wait(^BOOL{return [[[w valueForKey:@"status"] stringValue] containsString:@"остановлен"] && send.enabled;}),@"Stop interrupts active request");
        input.string=@"Ещё один";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"После остановки"] && [send.title isEqual:@"↑"];}),@"Can send after interrupt");
        NSLog(@"PASS UI: send, incremental render, command/diff, persist/reopen, resume, stop, send again.");
    } @finally { [w shutdown]; [w.window orderOut:nil]; [ud removePersistentDomainForName:suite]; }
    return 0;
} }
