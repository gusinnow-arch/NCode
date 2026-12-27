#import <Cocoa/Cocoa.h>
#import "NCodeWindow.h"
#import "NCodeSnowView.h"
#import "NCodeRateBadge.h"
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
@interface NSTableRowView (NCodeActiveRowMetrics)
- (NSColor *)selectedFillColor;
@end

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


@interface NCodeWindow (NCodeModelMenu)
- (NSMenu *)modelMenu;
@end

// Read the actual menu shared by the visible composer and header controls. Invoke
// the same represented menu item action AppKit uses, without entering its blocking
// menu-tracking event loop or inventing a model identifier in the application.
static NSMenuItem *ModelItem(NCodeWindow *w, NSString *model) {
    if(![w respondsToSelector:@selector(modelMenu)])return nil;
    NSMenu *menu=[w modelMenu];
    for(NSMenuItem *item in menu.itemArray)
        if(item.enabled && [item.representedObject isEqual:model] && item.action)return item;
    return nil;
}
static BOOL PickModel(NCodeWindow *w, NSButton *button, NSString *model, NCodeSettings *settings) {
    if(!button.window || button.isHiddenOrHasHiddenAncestor || !button.enabled ||
       button.target!=w || button.action!=@selector(chooseModel:))return NO;
    NSMenu *menu=[w modelMenu];
    NSInteger index=[menu indexOfItemWithRepresentedObject:model];
    if(index<0)return NO;
    NSMenuItem *item=[menu itemAtIndex:index];
    if(!item.enabled || item.target!=w || item.action!=@selector(applyModel:))return NO;
    [menu performActionForItemAtIndex:index];
    if(![settings.modelID isEqual:model])return NO;
    return model.length ? [button.title containsString:model] : ![button.title containsString:@"fixture-code-"];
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
    prefs.snowEnabled=NO; // deterministic visible snapshots; user default remains unchanged
    prefs.cliPath=[NSFileManager.defaultManager.currentDirectoryPath stringByAppendingPathComponent:@"Tests/UI/fake-app-server"];
    NCodeHistory *history=[[NCodeHistory alloc] initWithDirectory:store];
    NCodeWindow *w=[[NCodeWindow alloc] initWithSettings:prefs history:history connectOnOpen:YES];
    @try {
        NCodeWindow *offline=[[NCodeWindow alloc] initWithSettings:prefs history:history connectOnOpen:NO];
        NCodeRateBadge *offlineBadge=[offline valueForKey:@"rateBadge"];
        REQUIRE(offlineBadge && !offlineBadge.fiveHourRemaining && !offlineBadge.weeklyRemaining &&
                ![offlineBadge.toolTip containsString:@"%"],@"Disconnected sidebar does not invent usage numbers");
        [offline shutdown];
        [w showWindow:nil];[w.window.contentView layoutSubtreeIfNeeded];
        NSTextView *input=[w valueForKey:@"input"],*chat=[w valueForKey:@"chat"];
        NSButton *send=[w valueForKey:@"sendButton"],*fresh=[w valueForKey:@"newButton"];
        NSTableView *table=[w valueForKey:@"table"];
        REQUIRE(Wait(^BOOL{return send.enabled;}),@"Initialize and enable Send");
        NCodeRateBadge *rateBadge=[w valueForKey:@"rateBadge"];
        NSTextField *welcome=[w valueForKey:@"welcome"];
        REQUIRE(rateBadge.window!=nil && !rateBadge.isHiddenOrHasHiddenAncestor && rateBadge.bounds.size.width>80 && rateBadge.bounds.size.height>30,@"Real rate badge is visible in sidebar");
        REQUIRE(Wait(^BOOL{return [rateBadge.fiveHourRemaining isEqual:@75] && [rateBadge.weeklyRemaining isEqual:@40];}),@"Live rate-limit snapshot gives 75% for five hours and 40% for week");
        REQUIRE([rateBadge.shortName isEqual:@"Никита"] && [rateBadge.toolTip containsString:@"75%"] && [rateBadge.toolTip containsString:@"40%"],@"Visible badge displays synthetic name and real snapshot, never email");
        REQUIRE(![rateBadge.toolTip containsString:@"example.invalid"] && ![rateBadge.toolTip containsString:@"@nikita"],@"Badge must not expose full email");
        REQUIRE(Wait(^BOOL{return [welcome.stringValue isEqual:@"Доброго, Никита!"] && welcome.window!=nil && !welcome.isHiddenOrHasHiddenAncestor;}),@"Visible personalized greeting comes from account data");
        NSButton *modelButton=[w valueForKey:@"modelButton"],*headerModel=[w valueForKey:@"headerModel"];
        REQUIRE(Wait(^BOOL{return ModelItem(w,@"fixture-code-fast") && ModelItem(w,@"fixture-code-deep") && ModelItem(w,@"");}),@"Visible model menu populated from backend catalogue and default choice");
        REQUIRE(!ModelItem(w,@"fixture-hidden"),@"Backend-hidden model must not be selectable");
        REQUIRE(modelButton.window!=nil && !modelButton.isHiddenOrHasHiddenAncestor && headerModel.window!=nil && !headerModel.isHiddenOrHasHiddenAncestor,@"Composer and header expose model selector");
        NCodeSnowView *snow=[w valueForKey:@"snow"];
        REQUIRE(snow!=nil && snow.window!=nil && !snow.isSnowEnabled && [snow hitTest:NSMakePoint(0,0)]==nil,@"Snow preference restored; disabled overlay never intercepts input");
        REQUIRE([[[NCodeSettings alloc] initWithDefaults:ud] snowEnabled]==NO,@"Snow choice persists");
        REQUIRE(PickModel(w,headerModel,@"fixture-code-deep",prefs),@"Selecting model from header menu applies the reported model");
        NSButton *chatsToggle=[w valueForKey:@"toggleButton"],*headerSearch=[w valueForKey:@"searchButton"];
        NSColor *navInk=[[w valueForKey:@"toggleIcon"] valueForKey:@"ink"];
        NSColor *searchInk=[[w valueForKey:@"headerSearchIcon"] valueForKey:@"ink"];
        REQUIRE(NearRGB(navInk,.96,.96,.97,.025) && NearRGB(searchInk,.96,.96,.97,.025),@"Both header icons use matching near-white ink in dark theme");
        NSView *sidebar=[w valueForKey:@"side"];
        NSSearchField *search=[w valueForKey:@"search"];
        REQUIRE(chatsToggle.window && headerSearch.window && !chatsToggle.isHiddenOrHasHiddenAncestor && !headerSearch.isHiddenOrHasHiddenAncestor && [chatsToggle.title containsString:@"Чаты"],@"Visible header has separate Chats and search controls");
        [chatsToggle performClick:nil];
        REQUIRE(Wait(^BOOL{return sidebar.hidden && NSWidth(sidebar.frame)<1 && !chatsToggle.isHiddenOrHasHiddenAncestor;}),@"Chats button hides actual sidebar and stays accessible");
        REQUIRE(NearRGB([[w valueForKey:@"toggleIcon"] valueForKey:@"ink"],.96,.96,.97,.025),@"Collapsed sidebar keeps white navigation icon");
        [chatsToggle performClick:nil];
        REQUIRE(Wait(^BOOL{return !sidebar.hidden && NSWidth(sidebar.frame)>200 && !chatsToggle.isHiddenOrHasHiddenAncestor && ![[w valueForKey:@"toggleInFlight"] boolValue];}),@"Same Chats button restores actual sidebar");
        [chatsToggle performClick:nil];
        REQUIRE(Wait(^BOOL{return sidebar.hidden && ![[w valueForKey:@"toggleInFlight"] boolValue];}),@"Sidebar can be collapsed again");
        [headerSearch performClick:nil];
        REQUIRE(Wait(^BOOL{return !sidebar.hidden && NSWidth(sidebar.frame)>200 && search.currentEditor!=nil && w.window.firstResponder==search.currentEditor;}),@"Header search restores sidebar and focuses actual search field");
        [w.window makeFirstResponder:input];
        Snapshot(w.window.contentView,@"header-controls.png");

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
        NSView *historyCell=[table viewAtColumn:0 row:(NSInteger)row makeIfNecessary:YES];
        [historyCell layoutSubtreeIfNeeded];
        NSTextField *rowTitle=nil,*rowMetadata=nil;
        for(NSView *sub in historyCell.subviews){
            if([sub.identifier isEqual:@"NCodeChatRowTitle"])rowTitle=(NSTextField *)sub;
            if([sub.identifier isEqual:@"NCodeChatRowMetadata"])rowMetadata=(NSTextField *)sub;
        }
        REQUIRE(rowTitle && rowMetadata && ![rowTitle.stringValue containsString:@"\n"] &&
          rowMetadata.stringValue.length && NSContainsRect(NSInsetRect(historyCell.bounds,-1,-1),rowTitle.frame) &&
          NSContainsRect(NSInsetRect(historyCell.bounds,-1,-1),rowMetadata.frame),@"Multiline prompt does not clip sidebar metadata");
        [table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
        REQUIRE(Wait(^BOOL{return [NSFileManager.defaultManager fileExistsAtPath:[[proj URLByAppendingPathComponent:@".read-after-resume"] path]] && send.enabled && [chat.string containsString:@"Часть первая: четыре."];}),@"Reopen row → resume/read");
        [w.window makeFirstResponder:input];
        REQUIRE(Wait(^BOOL{
            NSTableRowView *selected=[table rowViewAtRow:table.selectedRow makeIfNecessary:NO];
            if(!selected || !selected.selected || ![selected respondsToSelector:@selector(selectedFillColor)])return NO;
            NSView *activeCell=[table viewAtColumn:0 row:table.selectedRow makeIfNecessary:YES];
            NSTextField *activeTitle=nil,*activeMetadata=nil;
            for(NSView *sub in activeCell.subviews){
                if([sub.identifier isEqual:@"NCodeChatRowTitle"])activeTitle=(NSTextField *)sub;
                if([sub.identifier isEqual:@"NCodeChatRowMetadata"])activeMetadata=(NSTextField *)sub;
            }
            return activeTitle && activeMetadata && NearRGB([selected selectedFillColor],0,168./255.,239./255.,.015) &&
                NearRGB(activeTitle.textColor,7./255.,26./255.,37./255.,.03) &&
                NearRGB(activeMetadata.textColor,16./255.,59./255.,80./255.,.03);
        }),@"Selected row uses exact cyan and accessible dark ink even when composer is focused");
        Snapshot(w.window.contentView,@"sidebar-selected.png");

        REQUIRE(PickModel(w,modelButton,@"",prefs),@"Select CLI default using composer menu");
        input.string=@"Длинный вопрос";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"Ожидаю остановку"] && [send.title isEqual:@"■"] && send.enabled;}),@"Second request streaming");
        [send performClick:nil]; REQUIRE(Wait(^BOOL{return [[[w valueForKey:@"status"] stringValue] containsString:@"остановлен"] && send.enabled;}),@"Stop interrupts active request");
        REQUIRE(PickModel(w,modelButton,@"fixture-code-fast",prefs),@"Choose another catalogue model after interrupt");
        REQUIRE([[[[NCodeSettings alloc] initWithDefaults:ud] modelID] isEqual:@"fixture-code-fast"],@"Selected model persists");
        input.string=@"Ещё один";[send performClick:nil];
        REQUIRE(Wait(^BOOL{return [chat.string containsString:@"После остановки"] && [send.title isEqual:@"↑"];}),@"Can send after interrupt");
        NSLog(@"PASS UI: send, incremental render, command/diff, persist/reopen, resume, model menu/deep/default/fast, snow preference, stop, send again.");
    } @finally { [w shutdown]; [w.window orderOut:nil]; [ud removePersistentDomainForName:suite]; }
    return 0;
} }
