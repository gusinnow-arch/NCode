#import "NCodeWindow.h"
#import "NCodeEngine.h"
#import "NCodeHistory.h"
#import "NCodeSettings.h"
#import "NCodeMarkdown.h"
#import <QuartzCore/QuartzCore.h>

static NSString *str(id value) { return [value isKindOfClass:NSString.class] ? value : @""; }
static NSDictionary *dict(id v) { return [v isKindOfClass:NSDictionary.class] ? v : @{}; }
static NSArray *arr(id v) { return [v isKindOfClass:NSArray.class] ? v : @[]; }
static NSColor *gray(CGFloat w) { return [NSColor colorWithCalibratedWhite:w alpha:1]; }
static NSTextField *label(NSString *s, CGFloat size, BOOL bold) {
  NSTextField *v = [NSTextField labelWithString:s];
  v.font = bold ? [NSFont boldSystemFontOfSize:size] : [NSFont systemFontOfSize:size];
  v.lineBreakMode = NSLineBreakByTruncatingTail;
  return v;
}
static void paint(NSView *v, NSColor *color, CGFloat radius) {
  v.wantsLayer = YES;
  v.layer.backgroundColor = color.CGColor;
  v.layer.cornerRadius = radius;
}
static NSButton *btn(NSString *s, id target, SEL action) {
  NSButton *b = [NSButton buttonWithTitle:s target:target action:action];
  b.bordered = NO;
  b.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
  return b;
}
static void colorButton(NSButton *b, NSColor *c) {
  NSString *s = b.title;
  NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
  ps.alignment = NSTextAlignmentCenter;
  b.attributedTitle =
      [[NSAttributedString alloc] initWithString:s
                                      attributes:@{
                                        NSForegroundColorAttributeName : c,
                                        NSFontAttributeName : b.font ?: [NSFont systemFontOfSize:13],
                                        NSParagraphStyleAttributeName : ps
                                      }];
}
static NSColor *rgb(unsigned int value) {
  return [NSColor colorWithCalibratedRed:((value >> 16) & 255) / 255.0
                                   green:((value >> 8) & 255) / 255.0
                                    blue:(value & 255) / 255.0
                                   alpha:1];
}
@interface NCMark : NSView
@property BOOL dark;
@end
@implementation NCMark
- (BOOL)isFlipped {
  return YES;
}
- (void)drawRect:(NSRect)dirty {
  CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds);
  NSRect tile = NSInsetRect(self.bounds, 1, 1);
  NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:tile xRadius:w * .28 yRadius:w * .28];
  NSGradient *gradient = [[NSGradient alloc] initWithStartingColor:self.dark ? rgb(0x303E59) : rgb(0xDFE8FA)
                                                       endingColor:self.dark ? rgb(0x202B3F) : rgb(0xC6D9F8)];
  [gradient drawInBezierPath:path angle:65];
  [(self.dark ? rgb(0x657894) : rgb(0xA9BDDF)) setStroke];
  path.lineWidth = 1;
  [path stroke];
  NSBezierPath *glyph = [NSBezierPath bezierPath];
  glyph.lineCapStyle = NSRoundLineCapStyle;
  glyph.lineJoinStyle = NSRoundLineJoinStyle;
  glyph.lineWidth = MAX(1.7, w * .045);
  [glyph moveToPoint:NSMakePoint(w * .38, h * .30)];
  [glyph lineToPoint:NSMakePoint(w * .23, h * .50)];
  [glyph lineToPoint:NSMakePoint(w * .38, h * .70)];
  [glyph moveToPoint:NSMakePoint(w * .62, h * .30)];
  [glyph lineToPoint:NSMakePoint(w * .77, h * .50)];
  [glyph lineToPoint:NSMakePoint(w * .62, h * .70)];
  [glyph moveToPoint:NSMakePoint(w * .55, h * .29)];
  [glyph lineToPoint:NSMakePoint(w * .45, h * .71)];
  [(self.dark ? rgb(0xD6E4FF) : rgb(0x32568A)) setStroke];
  [glyph stroke];
}
@end
static NSString *const NCPanelRole = @"NCodePanelRole";
@interface NCTranscript : NSTextView
@property BOOL dark;
- (NSColor *)panelColorForRole:(NSString *)role;
- (NSRect)panelRectForRange:(NSRange)range;
@end
@implementation NCTranscript
- (NSColor *)panelColorForRole:(NSString *)role {
  if ([role isEqual:@"user"])
    return self.dark ? rgb(0x00A8EF) : rgb(0x087FC5);
  if ([role isEqual:@"assistant"])
    return self.dark ? rgb(0x252525) : rgb(0xFFFFFF);
  return self.dark ? rgb(0x1B1E24) : rgb(0xEDF2F9);
}
- (NSRect)panelRectForRange:(NSRange)range {
  NSLayoutManager *lm = self.layoutManager;
  NSTextContainer *tc = self.textContainer;
  if (!range.length || NSMaxRange(range) > self.textStorage.length)
    return NSZeroRect;
  if (range.length > 1 &&
      [[self.textStorage.string substringWithRange:NSMakeRange(NSMaxRange(range) - 1, 1)] isEqual:@"\n"])
    range.length--;
  NSRange glyphs = [lm glyphRangeForCharacterRange:range actualCharacterRange:NULL];
  if (!glyphs.length)
    return NSZeroRect;
  [lm ensureLayoutForGlyphRange:glyphs];
  __block NSRect used = NSZeroRect;
  [lm enumerateLineFragmentsForGlyphRange:glyphs
                               usingBlock:^(NSRect line, NSRect lineUsed, NSTextContainer *container,
                                            NSRange lineGlyphs, BOOL *stop) {
                                 NSRange actual = NSIntersectionRange(glyphs, lineGlyphs);
                                 if (!actual.length)
                                   return;
                                 NSRect glyphBounds = [lm boundingRectForGlyphRange:actual
                                                                    inTextContainer:tc];
                                 // For right-aligned wrapped text, line fragment's usable area can
                                 // include the left indent; exact glyph bounds prevent wide capsules.
                                 if (!NSIsEmptyRect(glyphBounds))
                                   used = NSIsEmptyRect(used) ? glyphBounds : NSUnionRect(used, glyphBounds);
                               }];
  if (NSIsEmptyRect(used))
    return NSZeroRect;
  NSPoint origin = self.textContainerOrigin;
  NSRect panel = NSOffsetRect(NSInsetRect(used, -14, -9), origin.x, origin.y);
  return NSIntersectionRect(panel, NSInsetRect(self.bounds, 3, 0));
}
- (void)drawRect:(NSRect)rect {
  NSLayoutManager *lm = self.layoutManager;
  NSTextContainer *tc = self.textContainer;
  NSPoint origin = self.textContainerOrigin;
  NSRange chars =
      [lm characterRangeForGlyphRange:[lm glyphRangeForBoundingRect:NSInsetRect(NSOffsetRect(rect, -origin.x,
                                                                                             -origin.y),
                                                                                0, -20)
                                                    inTextContainer:tc]
                     actualGlyphRange:NULL];
  if (chars.length) {
    [self.textStorage enumerateAttribute:NCPanelRole
                                 inRange:chars
                                 options:0
                              usingBlock:^(id role, NSRange range, BOOL *stop) {
                                if (!role)
                                  return;
                                NSRange entire;
                                [self.textStorage attribute:NCPanelRole
                                                    atIndex:range.location
                                      longestEffectiveRange:&entire
                                                    inRange:NSMakeRange(0, self.textStorage.length)];
                                NSRect panel = [self panelRectForRange:entire];
                                if (NSIsEmptyRect(panel))
                                  return;
                                NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:panel
                                                                                     xRadius:20
                                                                                     yRadius:20];
                                [[self panelColorForRole:role] setFill];
                                [path fill];
                                if (![role isEqual:@"user"] && ![role isEqual:@"assistant"]) {
                                  [(self.dark ? rgb(0x373D46) : rgb(0xD4DEEC)) setStroke];
                                  path.lineWidth = .75;
                                  [path stroke];
                                }
                              }];
  }
  [super drawRect:rect];
}
@end
@interface NCRow : NSTableRowView
@property BOOL dark;
@end
@implementation NCRow
- (void)drawSelectionInRect:(NSRect)dirtyRect {
  NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 2, 2)
                                                    xRadius:8
                                                    yRadius:8];
  [(self.dark ? rgb(0x303B50) : rgb(0xDAE6F9)) setFill];
  [p fill];
}
@end
@interface NCLayout : NSView
@property(copy) void (^didLayout)(void);
@end
@implementation NCLayout
- (BOOL)isFlipped {
  return YES;
}
- (void)layout {
  [super layout];
  if (self.didLayout)
    self.didLayout();
}
@end
@interface NCHint : NSTextField
@end
@implementation NCHint
- (NSView *)hitTest:(NSPoint)point {
  return nil;
}
@end
@interface NCComposer : NSTextView
@property(copy) void (^sendText)(void);
@end
@implementation NCComposer
- (void)keyDown:(NSEvent *)e {
  if (!self.hasMarkedText && (e.keyCode == 36 || e.keyCode == 76) &&
      !(e.modifierFlags & (NSEventModifierFlagShift | NSEventModifierFlagOption | NSEventModifierFlagControl |
                           NSEventModifierFlagCommand))) {
    if (self.sendText)
      self.sendText();
    return;
  }
  if (!self.hasMarkedText && (e.keyCode == 36 || e.keyCode == 76) &&
      (e.modifierFlags & NSEventModifierFlagShift)) {
    [self insertNewline:nil];
    return;
  }
  [super keyDown:e];
}
@end

@interface NCodeWindow ()
@property(strong) NCodeEngine *engine;
@property(strong) NCodeSettings *prefs;
@property(strong) NCodeHistory *history;
@property(strong) NCLayout *root, *side, *main, *composerBox;
@property(strong) NSTextField *brand, *welcome, *subhead, *status, *sessionLabel, *hint, *historyHeading,
    *sideEmpty, *keyHint, *contextHint;
@property(strong) NCMark *brandMark, *welcomeMark;
@property(strong) NSView *headerLine, *sideLine, *composerShadow, *stateDot;
@property(strong) NSButton *modelButton;
@property(strong) NSArray<NSButton *> *suggestions;
@property(strong) NSSearchField *search;
@property(strong, getter=sessionCreationButton) NSButton *newButton;
@property(strong, getter=codeCopyButton) NSButton *copyButton;
@property(strong) NSButton *renameButton, *settingsButton, *toggleButton, *folderButton, *sendButton;
@property(strong) NSScrollView *listScroll, *chatScroll, *inputScroll;
@property(strong) NSTableView *table;
@property(strong) NSTextView *chat;
@property(strong) NCComposer *input;
@property(strong) NSProgressIndicator *spinner;
@property(copy) NSString *sid, *tid, *cwd, *draftTitle, *phase, *lastCLIError, *completedTurn;
@property(strong) NSMutableArray *models;
@property BOOL resumed;
@property(strong) NSMutableArray<NSMutableDictionary *> *messages;
@property(strong) NSArray *rows;
@property(strong) NSMutableArray *pendingApprovals;
@property(strong) NSMutableSet *listedCursors;
@property BOOL busy, ready, loading, collapsed, approvalShowing, stopPending, renderPending;
@property NSUInteger revision, connection;
@property(strong) NSLayoutConstraint *sideWidth;
@end

@implementation NCodeWindow
- (NSString *)L:(NSString *)ru en:(NSString *)en {
  return [self.prefs.language isEqual:@"en"] ? en : ru;
}
- (BOOL)dark {
  return ![self.prefs.theme isEqual:@"light"];
}
- (NSColor *)fg {
  return self.dark ? rgb(0xF5F5F7) : rgb(0x22334E);
}
- (NSColor *)muted {
  return self.dark ? rgb(0xA1A7B0) : rgb(0x61758E);
}
- (instancetype)init {
  return [self initWithSettings:[NCodeSettings new]
                        history:[NCodeHistory new]
                  connectOnOpen:![NSProcessInfo.processInfo.arguments containsObject:@"--ui-smoke"]];
}
- (instancetype)initWithSettings:(NCodeSettings *)settings
                         history:(NCodeHistory *)history
                   connectOnOpen:(BOOL)connect {
  NSWindow *w =
      [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1080, 704)
                                  styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                            NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
                                    backing:NSBackingStoreBuffered
                                      defer:NO];
  if ((self = [super initWithWindow:w])) {
    _prefs = settings;
    _history = history;
    _models = [NSMutableArray new];
    _messages = [NSMutableArray new];
    _pendingApprovals = [NSMutableArray new];
    _listedCursors = [NSMutableSet new];
    _cwd = _prefs.defaultFolder.length ? _prefs.defaultFolder : NSHomeDirectory();
    w.title = @"Codex NCode";
    w.minSize = NSMakeSize(680, 460);
    [w center];
    [self build];
    [self restyle];
    [self rowsRefresh];
    if (connect)
      [self connect];
  }
  return self;
}
- (void)shutdown {
  [self save];
  self.connection++;
  [self.engine stop];
}
- (NSScrollView *)scroll:(NSView *)doc {
  NSScrollView *sv = [NSScrollView new];
  sv.hasVerticalScroller = YES;
  sv.autohidesScrollers = YES;
  sv.drawsBackground = NO;
  sv.borderType = NSNoBorder;
  sv.documentView = doc;
  return sv;
}
- (void)setupText:(NSTextView *)tv editable:(BOOL)ed {
  tv.editable = ed;
  tv.selectable = YES;
  tv.richText = !ed;
  tv.drawsBackground = NO;
  tv.verticallyResizable = YES;
  tv.horizontallyResizable = NO;
  tv.minSize = NSMakeSize(0, 0);
  tv.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
  tv.autoresizingMask = NSViewWidthSizable;
  tv.textContainer.containerSize = NSMakeSize(10, CGFLOAT_MAX);
  tv.textContainer.widthTracksTextView = YES;
  tv.textContainer.lineFragmentPadding = 0;
  tv.textContainerInset = NSMakeSize(4, 5);
  if (ed) {
    tv.allowsUndo = YES;
    tv.automaticQuoteSubstitutionEnabled = NO;
    tv.automaticDashSubstitutionEnabled = NO;
    tv.automaticTextReplacementEnabled = NO;
  }
}
- (void)build {
  __weak typeof(self) weak = self;
  self.root = [NCLayout new];
  self.window.contentView = self.root;
  self.side = [NCLayout new];
  self.main = [NCLayout new];
  [self.root addSubview:self.side];
  [self.root addSubview:self.main];
  self.side.translatesAutoresizingMaskIntoConstraints = self.main.translatesAutoresizingMaskIntoConstraints =
      NO;
  self.sideWidth = [self.side.widthAnchor constraintEqualToConstant:246];
  [NSLayoutConstraint activateConstraints:@[
    self.sideWidth, [self.side.leadingAnchor constraintEqualToAnchor:self.root.leadingAnchor],
    [self.side.topAnchor constraintEqualToAnchor:self.root.topAnchor],
    [self.side.bottomAnchor constraintEqualToAnchor:self.root.bottomAnchor],
    [self.main.leadingAnchor constraintEqualToAnchor:self.side.trailingAnchor],
    [self.main.trailingAnchor constraintEqualToAnchor:self.root.trailingAnchor],
    [self.main.topAnchor constraintEqualToAnchor:self.root.topAnchor],
    [self.main.bottomAnchor constraintEqualToAnchor:self.root.bottomAnchor]
  ]];
  self.root.didLayout = ^{
    [weak frames];
  };
  self.brand = label(@"Codex NCode", 17, YES);
  self.brandMark = [NCMark new];
  self.historyHeading = label(@"", 11, YES);
  self.sideEmpty = label(@"", 12, NO);
  self.sideLine = [NSView new];
  [self.root addSubview:self.sideLine];
  self.newButton = btn(@"", self, @selector(createSession:));
  self.renameButton = btn(@"", self, @selector(rename:));
  self.settingsButton = btn(@"", self, @selector(settings:));
  self.search = [NSSearchField new];
  self.search.delegate = self;
  self.search.font = [NSFont systemFontOfSize:13];
  self.table = [NSTableView new];
  self.table.headerView = nil;
  self.table.backgroundColor = NSColor.clearColor;
  self.table.rowHeight = 38;
  self.table.intercellSpacing = NSMakeSize(0, 2);
  self.table.dataSource = self;
  self.table.delegate = self;
  self.table.selectionHighlightStyle = NSTableViewSelectionHighlightStyleRegular;
  NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"item"];
  [self.table addTableColumn:col];
  self.table.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle;
  self.listScroll = [self scroll:self.table];
  for (NSView *v in @[
         self.brandMark, self.brand, self.newButton, self.search, self.historyHeading, self.listScroll,
         self.sideEmpty, self.renameButton, self.settingsButton
       ])
    [self.side addSubview:v];
  self.toggleButton = btn(@"◫", self, @selector(toggle:));
  self.folderButton = btn(@"", self, @selector(folder:));
  self.sessionLabel = label(@"", 14, YES);
  self.headerLine = [NSView new];
  self.welcomeMark = [NCMark new];
  self.welcome = label(@"", 34, NO);
  self.welcome.font = [NSFont systemFontOfSize:34 weight:NSFontWeightSemibold];
  self.subhead = label(@"", 15, NO);
  self.contextHint = label(@"", 11, NO);
  self.contextHint.alignment = NSTextAlignmentCenter;
  self.keyHint = label(@"", 11, NO);
  self.keyHint.alignment = NSTextAlignmentRight;
  self.modelButton = btn(@"", self, @selector(settings:));
  self.modelButton.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
  self.suggestions = @[
    btn(@"", self, @selector(suggest:)), btn(@"", self, @selector(suggest:)),
    btn(@"", self, @selector(suggest:))
  ];
  for (NSUInteger i = 0; i < self.suggestions.count; i++)
    self.suggestions[i].tag = 1000 + i;
  self.stateDot = [NSView new];
  self.composerShadow = [NSView new];
  self.welcome.alignment = self.subhead.alignment = NSTextAlignmentCenter;
  self.chat = [[NCTranscript alloc] initWithFrame:NSMakeRect(0, 0, 400, 40)];
  [self setupText:self.chat editable:NO];
  self.chat.textContainerInset = NSMakeSize(18, 18);
  self.chatScroll = [self scroll:self.chat];
  self.copyButton = btn(@"", self, @selector(chooseCodeForCopy:));
  self.status = label(@"", 11, NO);
  self.spinner = [NSProgressIndicator new];
  self.spinner.style = NSProgressIndicatorSpinningStyle;
  self.spinner.controlSize = NSControlSizeSmall;
  self.spinner.displayedWhenStopped = NO;
  self.composerBox = [NCLayout new];
  self.input = [[NCComposer alloc] initWithFrame:NSMakeRect(0, 0, 350, 48)];
  [self setupText:self.input editable:YES];
  self.input.sendText = ^{
    if (!weak.busy)
      [weak send:nil];
  };
  self.inputScroll = [self scroll:self.input];
  self.sendButton = btn(@"↑", self, @selector(send:));
  self.sendButton.font = [NSFont systemFontOfSize:23 weight:NSFontWeightSemibold];
  [self.composerBox addSubview:self.inputScroll];
  self.hint = [NCHint labelWithString:@""];
  [self.composerBox addSubview:self.hint];
  [self.composerBox addSubview:self.sendButton];
  [self.composerBox addSubview:self.modelButton];
  [self.composerBox addSubview:self.keyHint];
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(composerChanged:)
                                             name:NSTextDidChangeNotification
                                           object:self.input];
  for (NSView *v in @[
         self.headerLine, self.toggleButton, self.sessionLabel, self.folderButton, self.chatScroll,
         self.welcomeMark, self.welcome, self.subhead, self.contextHint, self.copyButton, self.composerShadow,
         self.composerBox, self.stateDot, self.status, self.spinner
       ])
    [self.main addSubview:v];
  for (NSButton *b in self.suggestions)
    [self.main addSubview:b];
  [self.window makeFirstResponder:self.input];
}
- (void)frames {
  CGFloat W = self.root.bounds.size.width, H = self.root.bounds.size.height;
  CGFloat S = self.collapsed ? 0 : 246, M = W - S;
  self.side.hidden = self.collapsed;
  self.sideLine.hidden = self.collapsed;
  self.sideLine.frame = NSMakeRect(S - 1, 0, 1, H);
  self.brandMark.frame = NSMakeRect(18, 16, 31, 31);
  self.brand.frame = NSMakeRect(58, 18, 176, 27);
  self.newButton.frame = NSMakeRect(14, 68, 218, 40);
  self.search.frame = NSMakeRect(16, 123, 214, 29);
  self.historyHeading.frame = NSMakeRect(19, 174, 208, 20);
  self.listScroll.frame = NSMakeRect(10, 203, 226, MAX(20, H - 320));
  self.sideEmpty.frame = NSMakeRect(20, 206, 206, 24);
  self.renameButton.frame = NSMakeRect(14, H - 89, 218, 33);
  self.settingsButton.frame = NSMakeRect(14, H - 49, 218, 36);
  CGFloat G = MAX(24, (M - 760) / 2), CW = M - 2 * G;
  self.headerLine.frame = NSMakeRect(0, 62, M, 1);
  self.toggleButton.frame = NSMakeRect(16, 14, 34, 32);
  self.sessionLabel.frame = NSMakeRect(64, 18, MAX(86, M - 278), 27);
  self.folderButton.frame = NSMakeRect(M - 199, 13, 181, 35);
  CGFloat center = MAX(86, H * .31 - 22);
  self.welcomeMark.frame = NSMakeRect((M - 62) / 2, center, 62, 62);
  self.welcome.frame = NSMakeRect(0, center + 81, M, 51);
  self.subhead.frame = NSMakeRect(12, center + 136, M - 24, 28);
  self.contextHint.frame = NSMakeRect(12, center + 170, M - 24, 22);
  CGFloat total = MIN(CW, 560), gap = 10, tile = (total - gap * 2) / 3;
  for (NSUInteger i = 0; i < self.suggestions.count; i++)
    self.suggestions[i].frame = NSMakeRect((M - total) / 2 + i * (tile + gap), center + 211, tile, 38);
  self.chatScroll.frame = NSMakeRect(G, 78, CW, MAX(24, H - 268));
  self.copyButton.frame = NSMakeRect(G, H - 184, MIN(160, CW), 26);
  CGFloat composerY = H - 151;
  self.composerShadow.frame = NSMakeRect(G - 2, composerY + 3, CW + 4, 116);
  self.composerBox.frame = NSMakeRect(G, composerY, CW, 116);
  self.inputScroll.frame = NSMakeRect(18, 13, CW - 36, 57);
  self.hint.frame = NSMakeRect(22, 18, CW - 44, 29);
  self.modelButton.frame = NSMakeRect(14, 76, MIN(205, CW - 82), 29);
  self.sendButton.frame = NSMakeRect(CW - 54, 70, 42, 38);
  self.keyHint.frame = NSMakeRect(MAX(15, CW - 250), 80, 190, 20);
  self.keyHint.hidden = CW < 510;
  self.spinner.frame = NSMakeRect(G, H - 23, 13, 13);
  self.stateDot.frame = NSMakeRect(G + 4, H - 21, 8, 8);
  self.status.frame = NSMakeRect(G + 22, H - 27, CW - 22, 20);
  [self updateEmptyState];
  if (self.messages.count)
    [self scheduleRender];
}
- (void)updateEmptyState {
  BOOL filled = self.messages.count > 0;
  self.welcomeMark.hidden = self.welcome.hidden = self.subhead.hidden = self.contextHint.hidden = filled;
  for (NSButton *b in self.suggestions)
    b.hidden = filled || self.main.bounds.size.height < 660 || self.main.bounds.size.width < 530;
  self.chatScroll.hidden = !filled;
}
- (void)suggest:(NSButton *)sender {
  NSArray *templates = @[
    [self L:@"Изучи структуру моего проекта и кратко опиши, как он устроен."
         en:@"Explore my project and briefly explain how it works."],
    [self L:@"Найди потенциальные ошибки в проекте и предложи исправления."
         en:@"Review the project for potential bugs and suggest fixes."],
    [self L:@"Предложи план для следующего улучшения проекта."
         en:@"Suggest a plan for the next project improvement."]
  ];
  if (sender.tag >= 1000 && sender.tag < 1003) {
    self.input.string = templates[sender.tag - 1000];
    [self composerChanged:nil];
    [self.window makeFirstResponder:self.input];
  }
}
- (void)restyle {
  BOOL d = self.dark;
  self.window.appearance =
      [NSAppearance appearanceNamed:d ? NSAppearanceNameVibrantDark : NSAppearanceNameAqua];
  paint(self.root, d ? rgb(0x101010) : rgb(0xF7F9FD), 0);
  paint(self.side, d ? rgb(0x171717) : rgb(0xEDF1F8), 0);
  paint(self.main, d ? rgb(0x101010) : rgb(0xF7F9FD), 0);
  paint(self.sideLine, d ? rgb(0x2E3034) : rgb(0xDCE4EF), 0);
  paint(self.headerLine, d ? rgb(0x2E3034) : rgb(0xE0E7F1), 0);
  paint(self.composerShadow, d ? rgb(0x11151D) : rgb(0xE9EEF7), 22);
  paint(self.composerBox, d ? rgb(0x242629) : rgb(0xFFFFFF), 21);
  self.composerBox.layer.borderColor = (d ? rgb(0x45484D) : rgb(0xCDD9EB)).CGColor;
  self.composerBox.layer.borderWidth = 1;
  paint(self.newButton, d ? rgb(0x2D3035) : rgb(0xD9E7FB), 10);
  self.newButton.layer.borderWidth = 1;
  self.newButton.layer.borderColor = (d ? rgb(0x41454B) : rgb(0xBECFE8)).CGColor;
  paint(self.sendButton, d ? rgb(0x00A8EF) : rgb(0x375E9B), 13);
  paint(self.folderButton, d ? rgb(0x25272B) : rgb(0xE5ECF7), 10);
  paint(self.modelButton, d ? rgb(0x32353A) : rgb(0xEDF2F9), 9);
  paint(self.settingsButton, d ? rgb(0x24262A) : rgb(0xE1E9F6), 10);
  self.brandMark.dark = self.welcomeMark.dark = d;
  [self.brandMark setNeedsDisplay:YES];
  [self.welcomeMark setNeedsDisplay:YES];
  ((NCTranscript *)self.chat).dark = d;
  self.historyHeading.textColor = self.sideEmpty.textColor = self.contextHint.textColor =
      self.keyHint.textColor = self.muted;
  self.historyHeading.stringValue = [self L:@"ИСТОРИЯ" en:@"HISTORY"];
  self.sideEmpty.stringValue = [self L:@"Здесь появятся твои сессии" en:@"Your sessions will appear here"];
  self.keyHint.stringValue = @"Shift + ↵";
  NSArray *names = @[
    [self L:@"⌘  Изучить проект" en:@"⌘  Explore project"], [self L:@"◇  Найти ошибки" en:@"◇  Review code"],
    [self L:@"↗  Составить план" en:@"↗  Make a plan"]
  ];
  for (NSUInteger i = 0; i < self.suggestions.count; i++) {
    NSButton *b = self.suggestions[i];
    b.title = names[i];
    b.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    paint(b, d ? rgb(0x202226) : rgb(0xEEF3FA), 10);
    b.layer.borderWidth = 1;
    b.layer.borderColor = (d ? rgb(0x3A3D42) : rgb(0xD7E1F0)).CGColor;
    colorButton(b, self.fg);
  }
  self.brand.textColor = self.welcome.textColor = self.sessionLabel.textColor = self.fg;
  self.status.textColor = self.subhead.textColor = self.muted;
  self.chat.textColor = self.input.textColor = self.fg;
  self.input.insertionPointColor = self.fg;
  self.input.font = [NSFont systemFontOfSize:self.prefs.fontSize];
  self.hint.font = self.input.font;
  self.hint.textColor = self.muted;
  self.hint.stringValue = [self L:@"Сообщение для Codex…" en:@"Message Codex…"];
  self.input.toolTip = [self L:@"Enter: отправить. Shift+Enter: новая строка."
                            en:@"Enter to send. Shift+Enter for a new line."];
  self.welcome.stringValue = [self L:@"Можем начинать" en:@"Ready when you are"];
  self.subhead.stringValue = [self L:@"Что будем создавать сегодня?" en:@"What shall we build today?"];
  self.search.placeholderString = [self L:@"Поиск по истории" en:@"Search history"];
  self.newButton.title = [self L:@"＋    Новая сессия" en:@"＋    New session"];
  self.renameButton.title = [self L:@"Переименовать" en:@"Rename"];
  self.settingsButton.title = [self L:@"⚙   Настройки" en:@"⚙   Settings"];
  self.copyButton.title = [self L:@"Копировать код" en:@"Copy code"];
  self.toggleButton.toolTip = [self L:@"Свернуть или раскрыть историю" en:@"Show or hide history"];
  for (NSButton *b in
       @[ self.newButton, self.renameButton, self.settingsButton, self.toggleButton, self.copyButton ])
    colorButton(b, self.fg);
  [self sync];
  [self render];
}
- (void)sync {
  self.hint.hidden = self.input.string.length > 0;
  self.sendButton.title = self.busy ? @"■" : @"↑";
  self.sendButton.toolTip =
      self.busy ? [self L:@"Остановить запрос" en:@"Stop request"] : [self L:@"Отправить" en:@"Send"];
  colorButton(self.sendButton, self.dark ? rgb(0xFFFFFF) : NSColor.whiteColor);
  self.newButton.enabled = self.renameButton.enabled = self.folderButton.enabled =
      !self.busy && !self.loading;
  self.renameButton.enabled = self.renameButton.enabled && self.sid.length;
  self.sendButton.enabled =
      self.ready && !self.loading && !self.stopPending && (!self.sid.length || self.resumed);
  self.settingsButton.enabled = !self.busy && !self.loading;
  self.modelButton.enabled = self.settingsButton.enabled;
  self.modelButton.title = [NSString
      stringWithFormat:@"%@  ⌄", self.prefs.modelID.length && [self.models containsObject:self.prefs.modelID]
                                     ? self.prefs.modelID
                                     : @"Codex"];
  colorButton(self.modelButton, self.fg);
  self.contextHint.stringValue =
      [NSString stringWithFormat:@"%@: %@", [self L:@"Рабочая папка" en:@"Workspace"],
                                 self.cwd.lastPathComponent.length ? self.cwd.lastPathComponent : @"/"];
  paint(self.stateDot, self.ready ? rgb(0x75C6A0) : rgb(0x8B99AF), 4);
  self.stateDot.hidden = self.busy || self.loading;
  self.folderButton.title = [NSString
      stringWithFormat:@"▱  %@", self.cwd.lastPathComponent.length ? self.cwd.lastPathComponent : @"/"];
  self.folderButton.toolTip = self.cwd;
  colorButton(self.folderButton, self.muted);
  self.sessionLabel.stringValue =
      self.draftTitle.length ? self.draftTitle : [self L:@"Новая сессия" en:@"New session"];
  [self updateEmptyState];
  if (self.busy || self.loading)
    [self.spinner startAnimation:nil];
  else
    [self.spinner stopAnimation:nil];
  self.status.stringValue = self.phase ?: @"";
  self.status.toolTip = self.status.stringValue;
}
- (void)state:(NSString *)s {
  self.phase = s;
  [self sync];
}
- (void)save {
  if (!self.sid.length)
    return;
  NSError *e = nil;
  [self.history upsertSession:@{
    @"id" : self.sid,
    @"title" : self.draftTitle ?: @"",
    @"cwd" : self.cwd ?: @"",
    @"updatedAt" : @((NSInteger)NSDate.date.timeIntervalSince1970),
    @"messages" : self.messages ?: @[]
  }
                        error:&e];
  if (e)
    [self state:e.localizedDescription];
  [self rowsRefresh];
}
- (void)rowsRefresh {
  NSMutableArray *r = [NSMutableArray new];
  for (NSDictionary *g in [self.history groupsMatching:self.search.stringValue ?: @""
                                              language:self.prefs.language]) {
    [r addObject:@{@"group" : str(g[@"title"])}];
    [r addObjectsFromArray:arr(g[@"sessions"])];
  }
  self.rows = r;
  self.sideEmpty.hidden = r.count > 0;
  [self.table reloadData];
}
- (void)composerChanged:(NSNotification *)n {
  self.hint.hidden = self.input.string.length > 0;
}
- (void)controlTextDidChange:(NSNotification *)n {
  if (n.object == self.search)
    [self rowsRefresh];
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t {
  return (NSInteger)self.rows.count;
}
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)col row:(NSInteger)i {
  NSDictionary *r = self.rows[i];
  BOOL group = r[@"group"] != nil;
  NSView *row = [NSView new];
  NSTextField *f = label(str(group ? r[@"group"] : r[@"title"]), group ? 11 : 13, group);
  f.textColor = group ? self.muted : self.fg;
  f.toolTip = str(r[@"title"]);
  f.translatesAutoresizingMaskIntoConstraints = NO;
  [row addSubview:f];
  [NSLayoutConstraint activateConstraints:@[
    [f.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:group ? 9 : 18],
    [f.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-9],
    [f.centerYAnchor constraintEqualToAnchor:row.centerYAnchor]
  ]];
  return row;
}
- (NSTableRowView *)tableView:(NSTableView *)t rowViewForRow:(NSInteger)i {
  NCRow *row = [NCRow new];
  row.dark = self.dark;
  return row;
}
- (BOOL)tableView:(NSTableView *)t shouldSelectRow:(NSInteger)i {
  return !self.busy && !self.loading && i >= 0 && [self.rows[i] objectForKey:@"id"] != nil;
}
- (void)tableViewSelectionDidChange:(NSNotification *)n {
  NSInteger i = self.table.selectedRow;
  if (i < 0 || i >= (NSInteger)self.rows.count || self.busy || self.loading)
    return;
  NSDictionary *r = self.rows[i];
  if (str(r[@"id"]).length && ![r[@"id"] isEqual:self.sid])
    [self openSession:r];
}
- (void)toggle:(id)sender {
  self.collapsed = !self.collapsed;
  self.sideWidth.constant = self.collapsed ? 0 : 246;
  [NSAnimationContext
      runAnimationGroup:^(NSAnimationContext *c) {
        c.duration = .15;
        self.main.animator.alphaValue = .83;
      }
      completionHandler:^{
        [self frames];
        [NSAnimationContext
            runAnimationGroup:^(NSAnimationContext *c) {
              c.duration = .12;
              self.main.animator.alphaValue = 1;
            }
            completionHandler:nil];
      }];
}
- (void)createSession:(id)sender {
  if (self.busy || self.loading)
    return;
  self.revision++;
  self.sid = nil;
  self.tid = nil;
  self.completedTurn = nil;
  self.resumed = NO;
  self.draftTitle = nil;
  self.cwd = self.prefs.defaultFolder.length ? self.prefs.defaultFolder : NSHomeDirectory();
  [self.messages removeAllObjects];
  [self.table deselectAll:nil];
  self.input.string = @"";
  [self render];
  [self sync];
  [self.window makeFirstResponder:self.input];
}
- (void)folder:(id)sender {
  if (self.sid.length) {
    NSAlert *a = [NSAlert new];
    a.messageText = [self L:@"Сменить проект в новой сессии?" en:@"Switch project in a new session?"];
    [a addButtonWithTitle:[self L:@"Выбрать папку" en:@"Choose folder"]];
    [a addButtonWithTitle:[self L:@"Отмена" en:@"Cancel"]];
    if ([a runModal] != NSAlertFirstButtonReturn)
      return;
  }
  NSOpenPanel *p = [NSOpenPanel openPanel];
  p.canChooseFiles = NO;
  p.canChooseDirectories = YES;
  p.directoryURL = [NSURL fileURLWithPath:self.cwd];
  if ([p runModal] == NSModalResponseOK) {
    if (self.sid.length)
      [self createSession:nil];
    self.cwd = p.URL.path;
    [self sync];
  }
}
- (void)rename:(id)sender {
  if (!self.sid.length)
    return;
  NSAlert *a = [NSAlert new];
  a.messageText = [self L:@"Название сессии" en:@"Session title"];
  NSTextField *f = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 320, 26)];
  f.stringValue = self.draftTitle ?: @"";
  a.accessoryView = f;
  [a addButtonWithTitle:[self L:@"Сохранить" en:@"Save"]];
  [a addButtonWithTitle:[self L:@"Отмена" en:@"Cancel"]];
  if ([a runModal] != NSAlertFirstButtonReturn)
    return;
  NSString *title =
      [f.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  if (!title.length)
    return;
  NSError *e = nil;
  if ([self.history renameSession:self.sid title:title error:&e]) {
    self.draftTitle = title;
    [self rowsRefresh];
    [self sync];
    if (self.ready) {
      [self.engine request:@"thread/name/set"
                    params:@{@"threadId" : self.sid, @"name" : title}
                completion:^(NSDictionary *r, NSError *error) {
                  if (error)
                    [self state:[NSString stringWithFormat:@"%@: %@",
                                                           [self L:@"Название сохранено только в NCode"
                                                                en:@"Renamed locally only"],
                                                           error.localizedDescription]];
                }];
    }
  } else
    [self state:e.localizedDescription];
}
- (void)connect {
  NSUInteger cn = ++self.connection;
  [self.engine stop];
  self.engine = [NCodeEngine new];
  self.ready = NO;
  self.lastCLIError = nil;
  [self.models removeAllObjects];
  self.busy = self.loading = self.stopPending = NO;
  [self.listedCursors removeAllObjects];
  [self.pendingApprovals removeAllObjects];
  __weak typeof(self) weak = self;
  self.engine.eventHandler = ^(NSDictionary *event) {
    if (weak.connection == cn)
      [weak event:event];
  };
  self.engine.errorHandler = ^(NSString *err) {
    if (weak.connection == cn)
      [weak state:err];
  };
  NSString *path = self.prefs.cliPath.length ? self.prefs.cliPath : [NCodeEngine discoverCodex];
  if (!path.length) {
    [self state:[self L:@"Codex CLI не найден. Укажи исполняемый файл в настройках."
                     en:@"Codex CLI not found. Choose the executable in Settings."]];
    return;
  }
  NSError *e = nil;
  [self state:[self L:@"Подключение к Codex…" en:@"Connecting to Codex…"]];
  if (![self.engine launchAtPath:path error:&e])
    [self state:e.localizedDescription ?: [self L:@"Не удалось открыть CLI" en:@"CLI did not launch"]];
}
- (void)listPage:(NSString *)cursor {
  NSMutableDictionary *p = [@{@"limit" : @50} mutableCopy];
  if (cursor.length) {
    if ([self.listedCursors containsObject:cursor])
      return;
    [self.listedCursors addObject:cursor];
    p[@"cursor"] = cursor;
  }
  NSUInteger cn = self.connection;
  [self.engine request:@"thread/list"
                params:p
            completion:^(NSDictionary *r, NSError *e) {
              if (cn != self.connection)
                return;
              if (e) {
                [self state:e.localizedDescription];
                return;
              }
              NSMutableArray *batch = [NSMutableArray new];
              for (NSDictionary *t in arr(r[@"data"])) {
                NSString *i = str(t[@"id"]);
                if (!i.length)
                  continue;
                NSDictionary *old = [self.history sessionForID:i];
                NSString *name = str(old[@"title"]);
                if (!name.length)
                  name = str(t[@"name"]);
                if (!name.length)
                  name = str(t[@"preview"]);
                if (!name.length)
                  name = i;
                [batch addObject:@{
                  @"id" : i,
                  @"title" : name,
                  @"cwd" : str(t[@"cwd"]),
                  @"updatedAt" : ([t[@"updatedAt"] isKindOfClass:NSNumber.class] ? t[@"updatedAt"] : @0)
                }];
              }
              NSError *writeErr = nil;
              if (![self.history upsertSessions:batch error:&writeErr]) {
                [self state:writeErr.localizedDescription];
                return;
              }
              [self rowsRefresh];
              NSString *next = str(r[@"nextCursor"]);
              if (next.length)
                [self listPage:next];
            }];
}
- (void)loadModels:(NSString *)cursor visited:(NSMutableSet *)visited {
  NSMutableDictionary *p = [@{@"limit" : @100} mutableCopy];
  if (cursor.length) {
    if ([visited containsObject:cursor])
      return;
    [visited addObject:cursor];
    p[@"cursor"] = cursor;
  }
  NSUInteger gen = self.connection;
  [self.engine request:@"model/list"
                params:p
            completion:^(NSDictionary *r, NSError *err) {
              if (gen != self.connection || err)
                return;
              for (NSDictionary *entry in arr(r[@"data"])) {
                if (![entry isKindOfClass:NSDictionary.class] || [entry[@"hidden"] boolValue])
                  continue;
                NSString *i = str(entry[@"model"]);
                if (!i.length)
                  i = str(entry[@"id"]);
                if (!i.length)
                  continue;
                if (![self.models containsObject:i])
                  [self.models addObject:i];
              }
              NSString *next = str(r[@"nextCursor"]);
              if (next.length)
                [self loadModels:next visited:visited];
            }];
}
- (void)openSession:(NSDictionary *)r {
  NSString *i = str(r[@"id"]);
  NSUInteger rev = ++self.revision;
  self.sid = i;
  self.tid = nil;
  self.resumed = NO;
  self.completedTurn = nil;
  self.draftTitle = str(r[@"title"]);
  if (str(r[@"cwd"]).length)
    self.cwd = str(r[@"cwd"]);
  self.messages = [NSMutableArray new];
  for (id m in arr(r[@"messages"]))
    if ([m isKindOfClass:NSDictionary.class])
      [self.messages addObject:[m mutableCopy]];
  [self render];
  [self sync];
  if (!self.ready) {
    [self state:[self L:@"Локальная история · CLI не подключён" en:@"Local history · CLI not connected"]];
    return;
  }
  self.loading = YES;
  [self state:[self L:@"Загрузка сессии…" en:@"Loading session…"]];
  [self.engine request:@"thread/resume"
                params:@{@"threadId" : i}
            completion:^(NSDictionary *res, NSError *e) {
              if (rev != self.revision)
                return;
              if (e) {
                self.loading = NO;
                [self state:[NSString stringWithFormat:@"%@: %@", [self L:@"Только чтение" en:@"Read-only"],
                                                       e.localizedDescription]];
                return;
              }
              self.resumed = YES;
              [self.engine request:@"thread/read"
                  params:@{
                    @"threadId" : i,
                    @"includeTurns" : @YES
                  }
                  completion:^(NSDictionary *read, NSError *err) {
                    if (rev != self.revision)
                      return;
                    self.loading = NO;
                    NSDictionary *t = dict(read[@"thread"] ?: res[@"thread"]);
                    if ([t[@"turns"] isKindOfClass:NSArray.class]) {
                      [self.messages removeAllObjects];
                      for (NSDictionary *turn in arr(t[@"turns"])) {
                        for (NSDictionary *item in arr(turn[@"items"]))
                          [self applyItem:item finished:YES];
                        if ([str(turn[@"status"]) isEqual:@"inProgress"]) {
                          self.busy = YES;
                          self.tid = str(turn[@"id"]);
                        }
                      }
                    }
                    [self render];
                    [self state:err.localizedDescription ?: [self L:@"Сессия открыта" en:@"Session opened"]];
                  }];
            }];
}
- (void)send:(id)sender {
  if (self.busy) {
    [self interrupt];
    return;
  }
  if (!self.ready || self.loading || (self.sid.length && !self.resumed))
    return;
  // NSTextView.string can be a live mutable view of the text storage.
  // Snapshot it before clearing the composer or waiting on thread/start.
  NSString *text = [self.input.string copy];
  if (![text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)
    return;
  BOOL isDir = NO;
  if (![NSFileManager.defaultManager fileExistsAtPath:self.cwd isDirectory:&isDir] || !isDir) {
    [self state:[self L:@"Рабочая папка недоступна. Выбери другую."
                     en:@"Working folder is unavailable. Choose another."]];
    return;
  }
  NSUInteger rev = self.revision;
  void (^start)(void) = ^{
    if (rev != self.revision)
      return;
    self.loading = YES;
    [self state:[self L:@"Отправка…" en:@"Sending…"]];
    NSString *uid = NSUUID.UUID.UUIDString;
    [self.messages addObject:[@{@"itemId" : uid, @"role" : @"user", @"text" : text} mutableCopy]];
    self.input.string = @"";
    [self composerChanged:nil];
    [self render];
    if (!self.draftTitle.length) {
      NSRange range = [text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, MIN(text.length, 70))];
      self.draftTitle = [text substringWithRange:range];
    }
    NSMutableDictionary *params = [@{
      @"threadId" : self.sid,
      @"input" : @[ @{@"type" : @"text", @"text" : text, @"text_elements" : @[]} ]
    } mutableCopy];
    if (self.prefs.modelID.length && [self.models containsObject:self.prefs.modelID])
      params[@"model"] = self.prefs.modelID;
    [self.engine request:@"turn/start"
                  params:params
              completion:^(NSDictionary *r, NSError *e) {
                if (rev != self.revision)
                  return;
                self.loading = NO;
                if (e) {
                  if (!self.input.string.length)
                    self.input.string = text;
                  NSUInteger idx = [self.messages
                      indexOfObjectPassingTest:^BOOL(NSDictionary *m, NSUInteger x, BOOL *stop) {
                        return [m[@"itemId"] isEqual:uid];
                      }];
                  if (idx != NSNotFound)
                    [self.messages removeObjectAtIndex:idx];
                  [self addError:e.localizedDescription];
                  return;
                }
                NSDictionary *t = dict(r[@"turn"]);
                NSString *newID = str(t[@"id"]);
                self.busy = newID.length && ![newID isEqual:self.completedTurn] &&
                            ![str(t[@"status"]) isEqual:@"completed"];
                self.tid = self.busy ? newID : nil;
                [self save];
                [self state:self.busy ? [self L:@"Codex отвечает…" en:@"Codex is responding…"]
                                      : [self L:@"Готово" en:@"Done"]];
              }];
  };
  if (self.sid.length) {
    start();
    return;
  }
  self.loading = YES;
  [self state:[self L:@"Создание сессии…" en:@"Creating session…"]];
  [self.engine request:@"thread/start"
                params:@{@"cwd" : self.cwd}
            completion:^(NSDictionary *r, NSError *e) {
              if (rev != self.revision)
                return;
              NSDictionary *thread = dict(r[@"thread"]);
              NSString *i = str(thread[@"id"]);
              if (e || !i.length) {
                self.loading = NO;
                [self state:e.localizedDescription
                                ?: [self L:@"CLI не вернул идентификатор сессии"
                                        en:@"CLI returned no session ID"]];
                return;
              }
              self.sid = i;
              self.resumed = YES;
              start();
            }];
}
- (void)interrupt {
  if (!self.tid.length || !self.sid.length || self.stopPending)
    return;
  self.stopPending = YES;
  [self state:[self L:@"Остановка…" en:@"Stopping…"]];
  [self.engine request:@"turn/interrupt"
                params:@{@"threadId" : self.sid, @"turnId" : self.tid}
            completion:^(NSDictionary *r, NSError *e) {
              if (e) {
                self.stopPending = NO;
                [self state:e.localizedDescription];
              }
            }];
}
- (void)addError:(NSString *)error {
  if (!error.length)
    return;
  [self.messages addObject:[@{@"role" : @"error", @"text" : error} mutableCopy]];
  [self render];
  [self save];
  [self state:error];
}
- (void)upsert:(NSString *)itemID role:(NSString *)role text:(NSString *)s append:(BOOL)append {
  if (!s.length)
    return;
  NSMutableDictionary *m = nil;
  if (itemID.length)
    for (NSMutableDictionary *cand in self.messages.reverseObjectEnumerator) {
      if ([cand[@"itemId"] isEqual:itemID]) {
        m = cand;
        break;
      }
    }
  if (!m) {
    m = [@{@"role" : role, @"itemId" : itemID ?: @"", @"text" : @""} mutableCopy];
    [self.messages addObject:m];
  }
  m[@"text"] = append ? [str(m[@"text"]) stringByAppendingString:s] : s;
}
- (void)applyItem:(NSDictionary *)item finished:(BOOL)done {
  NSString *type = str(item[@"type"]), *i = str(item[@"id"]);
  if ([type isEqual:@"agentMessage"]) {
    [self upsert:i role:@"assistant" text:str(item[@"text"]) append:NO];
  } else if ([type isEqual:@"userMessage"]) {
    NSMutableArray *parts = [NSMutableArray new];
    for (NSDictionary *part in arr(item[@"content"])) {
      if ([str(part[@"type"]) isEqual:@"text"])
        [parts addObject:str(part[@"text"])];
    }
    NSString *s = [parts componentsJoinedByString:@"\n"];
    NSDictionary *last = self.messages.lastObject;
    if ([last[@"role"] isEqual:@"user"] && [last[@"text"] isEqual:s] && ![last[@"itemId"] isEqual:i]) {
      self.messages.lastObject[@"itemId"] = i;
      return;
    }
    [self upsert:i role:@"user" text:s append:NO];
  } else if ([type isEqual:@"commandExecution"]) {
    NSMutableString *s = [NSMutableString stringWithFormat:@"$ %@", str(item[@"command"])];
    if (str(item[@"cwd"]).length)
      [s appendFormat:@"\n%@", str(item[@"cwd"])];
    if (str(item[@"aggregatedOutput"]).length)
      [s appendFormat:@"\n%@", str(item[@"aggregatedOutput"])];
    if (done && [item[@"exitCode"] isKindOfClass:NSNumber.class])
      [s appendFormat:@"\nexit %@", item[@"exitCode"]];
    [self upsert:i role:@"command" text:s append:NO];
  } else if ([type isEqual:@"fileChange"]) {
    NSMutableString *s = [NSMutableString new];
    for (NSDictionary *c in arr(item[@"changes"]))
      [s appendFormat:@"%@ %@\n%@\n", str(dict(c[@"kind"])[@"type"]), str(c[@"path"]), str(c[@"diff"])];
    [self upsert:i role:@"diff" text:s append:NO];
  }
}
- (void)event:(NSDictionary *)ev {
  NSString *m = str(ev[@"method"]);
  NSDictionary *p = dict(ev[@"params"]);
  if (ev[@"id"]) {
    [self askApproval:ev];
    return;
  }
  if ([m isEqual:@"ncode/ready"]) {
    self.ready = YES;
    [self state:[self L:@"Codex подключён" en:@"Codex connected"]];
    [self listPage:nil];
    [self loadModels:nil visited:[NSMutableSet set]];
    NSUInteger gen = self.connection;
    [self.engine request:@"account/read"
                  params:@{@"refreshToken" : @NO}
              completion:^(NSDictionary *r, NSError *e) {
                if (self.connection == gen && !e && [r[@"requiresOpenaiAuth"] boolValue] &&
                    (!r[@"account"] || r[@"account"] == NSNull.null) && !self.busy)
                  [self state:[self L:@"Вход не выполнен. В терминале запусти codex login, затем проверь CLI."
                                   en:@"Not signed in. Run codex login in Terminal, then check CLI."]];
              }];
    return;
  }
  if ([m isEqual:@"ncode/closed"]) {
    self.ready = self.busy = self.loading = self.stopPending = self.resumed = NO;
    self.revision++;
    self.connection++;
    self.tid = nil;
    [self.pendingApprovals removeAllObjects];
    NSString *reason =
        str(p[@"reason"]).length ? str(p[@"reason"]) : [self L:@"CLI завершил работу" en:@"CLI disconnected"];
    [self state:self.lastCLIError.length ? [NSString stringWithFormat:@"%@ · %@", reason, self.lastCLIError]
                                         : reason];
    return;
  }
  if ([m isEqual:@"ncode/stderr"]) {
    NSString *e = str(p[@"text"]);
    if (e.length > 2048)
      e = [e substringFromIndex:e.length - 2048];
    self.lastCLIError = [e stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return;
  }
  if ([m isEqual:@"ncode/unsupported"]) {
    [self state:[NSString stringWithFormat:@"%@: %@",
                                           [self L:@"Неподдерживаемый запрос отклонён"
                                                en:@"Unsupported request declined"],
                                           str(p[@"method"])]];
    return;
  }
  NSString *s = str(p[@"threadId"]);
  if (s.length && ![s isEqual:self.sid])
    return;
  if ([m isEqual:@"item/agentMessage/delta"]) {
    [self upsert:str(p[@"itemId"]) role:@"assistant" text:str(p[@"delta"]) append:YES];
    [self scheduleRender];
  } else if ([m isEqual:@"item/commandExecution/outputDelta"]) {
    [self upsert:str(p[@"itemId"]) role:@"command" text:str(p[@"delta"]) append:YES];
    [self scheduleRender];
  } else if ([m isEqual:@"turn/diff/updated"]) {
    [self upsert:[@"diff-" stringByAppendingString:str(p[@"turnId"])]
            role:@"diff"
            text:str(p[@"diff"])
          append:NO];
    [self scheduleRender];
  } else if ([m isEqual:@"item/started"] || [m isEqual:@"item/completed"]) {
    [self applyItem:dict(p[@"item"]) finished:[m isEqual:@"item/completed"]];
    [self scheduleRender];
  } else if ([m isEqual:@"turn/started"]) {
    self.busy = YES;
    self.tid = str(dict(p[@"turn"])[@"id"]);
    [self state:[self L:@"Codex отвечает…" en:@"Codex is responding…"]];
  } else if ([m isEqual:@"turn/completed"]) {
    NSDictionary *t = dict(p[@"turn"]);
    self.completedTurn = str(t[@"id"]);
    self.busy = self.loading = self.stopPending = NO;
    self.tid = nil;
    NSString *err = str(dict(t[@"error"])[@"message"]);
    if (err.length)
      [self addError:err];
    else {
      [self render];
      [self save];
      [self state:[str(t[@"status"]) isEqual:@"interrupted"] ? [self L:@"Запрос остановлен"
                                                                    en:@"Request stopped"]
                                                             : [self L:@"Готово" en:@"Done"]];
    }
  } else if ([m isEqual:@"error"]) {
    NSString *e = str(dict(p[@"error"])[@"message"]);
    if (e.length)
      [self addError:e];
  }
}
- (void)askApproval:(NSDictionary *)ev {
  NSString *m = str(ev[@"method"]), *s = str(dict(ev[@"params"])[@"threadId"]);
  if ((s.length && ![s isEqual:self.sid]) || (![m isEqual:@"item/commandExecution/requestApproval"] &&
                                              ![m isEqual:@"item/fileChange/requestApproval"])) {
    [self.engine rejectRequest:ev[@"id"] reason:@"Unsupported request; permission not granted."];
    return;
  }
  [self.pendingApprovals addObject:ev];
  [self nextApproval];
}
- (void)nextApproval {
  if (self.approvalShowing || !self.pendingApprovals.count)
    return;
  self.approvalShowing = YES;
  NSDictionary *ev = self.pendingApprovals.firstObject;
  [self.pendingApprovals removeObjectAtIndex:0];
  NSDictionary *p = dict(ev[@"params"]);
  NSString *detail = [[NSString alloc]
      initWithData:[NSJSONSerialization dataWithJSONObject:p options:NSJSONWritingPrettyPrinted error:nil]
          encoding:NSUTF8StringEncoding];
  BOOL command = [str(ev[@"method"]) isEqual:@"item/commandExecution/requestApproval"];
  BOOL actionable = command ? (str(p[@"command"]).length > 0 || dict(p[@"commandAction"]).count > 0)
                            : (str(p[@"grantRoot"]).length > 0);
  for (NSDictionary *entry in self.messages.reverseObjectEnumerator) {
    if ([str(entry[@"itemId"]) isEqual:str(p[@"itemId"])] && str(p[@"itemId"]).length) {
      actionable = actionable || str(entry[@"text"]).length > 2;
      detail = [NSString stringWithFormat:@"%@\n\n%@", str(entry[@"text"]), detail ?: @""];
      break;
    }
  }
  NSAlert *a = [NSAlert new];
  a.messageText = [str(ev[@"method"]) containsString:@"commandExecution"]
                      ? [self L:@"Разрешить выполнение команды?" en:@"Allow this command?"]
                      : [self L:@"Разрешить изменение файлов?" en:@"Allow this file change?"];
  a.informativeText = [self L:@"Разрешение действует один раз. Подробности запроса Codex:"
                           en:@"Permission applies once. Codex request details:"];
  NSTextView *details = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 0, 500, 130)];
  [self setupText:details editable:NO];
  details.font = [NSFont userFixedPitchFontOfSize:12];
  details.string = detail ?: @"";
  NSScrollView *box = [self scroll:details];
  box.frame = NSMakeRect(0, 0, 500, 145);
  a.accessoryView = box;
  [a addButtonWithTitle:[self L:@"Отклонить" en:@"Decline"]];
  [a addButtonWithTitle:[self L:@"Разрешить один раз" en:@"Allow once"]];
  if (!actionable || ([p[@"availableDecisions"] isKindOfClass:NSArray.class] &&
                      ![p[@"availableDecisions"] containsObject:@"accept"]))
    a.buttons.lastObject.enabled = NO;
  NSUInteger cn = self.connection;
  [a beginSheetModalForWindow:self.window
            completionHandler:^(NSModalResponse result) {
              if (cn == self.connection)
                [self.engine
                    respondToRequest:ev[@"id"]
                              result:@{
                                @"decision" : (result == NSAlertSecondButtonReturn && actionable &&
                                               (!p[@"availableDecisions"] ||
                                                p[@"availableDecisions"] == NSNull.null ||
                                                [arr(p[@"availableDecisions"]) containsObject:@"accept"]))
                                    ? @"accept"
                                    : @"decline"
                              }];
              self.approvalShowing = NO;
              [self nextApproval];
            }];
}
- (void)scheduleRender {
  if (self.renderPending)
    return;
  self.renderPending = YES;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
    self.renderPending = NO;
    [self render];
  });
}
- (NSArray *)blocks {
  NSMutableArray *all = [NSMutableArray new];
  for (NSDictionary *m in self.messages)
    if ([m[@"role"] isEqual:@"assistant"])
      [all addObjectsFromArray:[NCodeMarkdown codeBlocksInText:str(m[@"text"])]];
  return all;
}
- (void)render {
  if (!self.chat)
    return;
  CGFloat fs = MAX(11, self.prefs.fontSize);
  NSRect visible = self.chatScroll.documentVisibleRect;
  BOOL tail = NSMaxY(visible) + 60 >= NSHeight(self.chat.bounds);
  NSMutableAttributedString *out = [[NSMutableAttributedString alloc] initWithString:@""];
  for (NSDictionary *m in self.messages) {
    NSString *role = str(m[@"role"]), *s = str(m[@"text"]);
    BOOL user = [role isEqual:@"user"], assistant = [role isEqual:@"assistant"];
    NSString *who = assistant                 ? @"CODEX"
                    : user                    ? [self L:@"ВЫ" en:@"YOU"]
                    : [role isEqual:@"diff"]  ? [self L:@"ИЗМЕНЕНИЯ ФАЙЛОВ" en:@"FILE CHANGES"]
                    : [role isEqual:@"error"] ? [self L:@"ОШИБКА" en:@"ERROR"]
                                              : [self L:@"ТЕРМИНАЛ" en:@"TERMINAL"];
    NSMutableParagraphStyle *head = [NSMutableParagraphStyle new];
    head.alignment = user ? NSTextAlignmentRight : NSTextAlignmentLeft;
    head.firstLineHeadIndent = head.headIndent = 3;
    head.tailIndent = -3;
    head.paragraphSpacing = 14;
    head.paragraphSpacingBefore = 8;
    [out appendAttributedString:[[NSAttributedString alloc] initWithString:[who stringByAppendingString:@"\n"]
                                                                attributes:@{
                                                                  NSFontAttributeName : [NSFont
                                                                      systemFontOfSize:11
                                                                                weight:NSFontWeightSemibold],
                                                                  NSForegroundColorAttributeName : self.muted,
                                                                  NSParagraphStyleAttributeName : head
                                                                }]];
    NSMutableAttributedString *body;
    if (assistant)
      body = [[NCodeMarkdown renderText:s fontSize:fs dark:self.dark] mutableCopy];
    else if ([role isEqual:@"diff"])
      body = [[NCodeMarkdown renderDiff:s fontSize:fs dark:self.dark] mutableCopy];
    else {
      NSColor *color = user ? NSColor.whiteColor : ([role isEqual:@"error"] ? rgb(0xFF9695) : self.fg);
      body = [[NSMutableAttributedString alloc] initWithString:s
                                                    attributes:@{
                                                      NSForegroundColorAttributeName : color,
                                                      NSFontAttributeName : [role isEqual:@"command"]
                                                          ? [NSFont userFixedPitchFontOfSize:MAX(11, fs - 1)]
                                                          : [NSFont systemFontOfSize:fs]
                                                    }];
    }
    // Preserve Markdown run formatting, only add conversation geometry. Right aligned
    // body lines create a content-sized user capsule; assistant cards grow from the left.
    CGFloat width = MAX(280, self.chat.textContainer.containerSize.width == 0
                                 ? NSWidth(self.chat.bounds)
                                 : self.chat.textContainer.containerSize.width);
    CGFloat margin = MAX(32, width - MIN(width * .70, 490));
    CGFloat assistantMargin = MAX(10, width - MIN(width * .84, 600));
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.alignment = user ? NSTextAlignmentRight : NSTextAlignmentLeft;
    style.lineSpacing = 4;
    style.paragraphSpacing = 3;
    style.firstLineHeadIndent = style.headIndent = user ? margin : 5;
    style.tailIndent = user ? -5 : -assistantMargin;
    if (body.length) {
      [body addAttribute:NSParagraphStyleAttributeName value:style range:NSMakeRange(0, body.length)];
      [body addAttribute:NCPanelRole value:role range:NSMakeRange(0, body.length)];
      [out appendAttributedString:body];
    }
    [out appendAttributedString:[[NSAttributedString alloc]
                                    initWithString:@"\n"
                                        attributes:@{
                                          NSParagraphStyleAttributeName : style,
                                          NSFontAttributeName : [NSFont systemFontOfSize:fs]
                                        }]];
    NSMutableParagraphStyle *space = [NSMutableParagraphStyle new];
    space.paragraphSpacing = 16;
    [out appendAttributedString:[[NSAttributedString alloc]
                                    initWithString:@"\n"
                                        attributes:@{
                                          NSParagraphStyleAttributeName : space,
                                          NSFontAttributeName : [NSFont systemFontOfSize:9]
                                        }]];
  }
  NSRange selected = self.chat.selectedRange;
  [self.chat.textStorage setAttributedString:out];
  if (selected.location != NSNotFound && NSMaxRange(selected) <= out.length)
    self.chat.selectedRange = selected;
  if (tail && out.length)
    [self.chat scrollRangeToVisible:NSMakeRange(out.length, 0)];
  self.copyButton.hidden = ![self blocks].count;
  [self updateEmptyState];
}
- (void)chooseCodeForCopy:(id)sender {
  NSArray *blocks = [self blocks];
  if (!blocks.count)
    return;
  NSUInteger index = blocks.count - 1;
  if (blocks.count > 1) {
    NSAlert *a = [NSAlert new];
    a.messageText = [self L:@"Какой блок скопировать?" en:@"Which block should be copied?"];
    NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0, 0, 350, 28) pullsDown:NO];
    for (NSUInteger i = 0; i < blocks.count; i++) {
      NSDictionary *b = blocks[i];
      [p addItemWithTitle:[NSString stringWithFormat:@"%lu. %@  %@", (unsigned long)(i + 1),
                                                     str(b[@"language"]),
                                                     [[str(b[@"code"]) componentsSeparatedByString:@"\n"]
                                                         firstObject]
                                                         ?: @""]];
    }
    [p selectItemAtIndex:index];
    a.accessoryView = p;
    [a addButtonWithTitle:[self L:@"Копировать" en:@"Copy"]];
    [a addButtonWithTitle:[self L:@"Отмена" en:@"Cancel"]];
    if ([a runModal] != NSAlertFirstButtonReturn)
      return;
    index = p.indexOfSelectedItem;
  }
  [NSPasteboard.generalPasteboard clearContents];
  [NSPasteboard.generalPasteboard setString:str(blocks[index][@"code"]) forType:NSPasteboardTypeString];
  [self state:[self L:@"Код скопирован" en:@"Code copied"]];
}
- (void)pickPath:(NSButton *)button {
  NSOpenPanel *p = [NSOpenPanel openPanel];
  BOOL folder = button.tag == 2;
  p.canChooseDirectories = folder;
  p.canChooseFiles = !folder;
  p.allowsMultipleSelection = NO;
  if ([p runModal] == NSModalResponseOK) {
    NSTextField *field = [button.superview viewWithTag:folder ? 102 : 101];
    field.stringValue = p.URL.path;
  }
}
- (void)testCLI:(NSButton *)b {
  NSTextField *field = [b.superview viewWithTag:101], *diagnosis = [b.superview viewWithTag:104];
  NSString *path = field.stringValue.length ? field.stringValue : [NCodeEngine discoverCodex];
  if (!path.length || ![path isAbsolutePath] || ![NSFileManager.defaultManager isExecutableFileAtPath:path]) {
    diagnosis.stringValue = [self L:@"Файл codex не найден или не исполняемый."
                                 en:@"File missing, not executable, or path not absolute."];
    return;
  }
  diagnosis.stringValue = [self L:@"Проверка…" en:@"Checking…"];
  b.enabled = NO;
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
    NSTask *task = [NSTask new];
    task.executableURL = [NSURL fileURLWithPath:path];
    task.arguments = @[ @"--version" ];
    NSPipe *pipe = [NSPipe pipe];
    task.standardOutput = pipe;
    task.standardError = pipe;
    NSError *e = nil;
    BOOL ok = [task launchAndReturnError:&e];
    NSString *result = nil;
    if (ok) {
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC),
                     dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                       if (task.running)
                         [task terminate];
                     });
      NSData *d = [pipe.fileHandleForReading readDataToEndOfFile];
      [task waitUntilExit];
      NSString *output = [[[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]
          stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
      result = [NSString stringWithFormat:@"exit %d · %@", task.terminationStatus, output ?: @""];
    } else
      result = e.localizedDescription;
    dispatch_async(dispatch_get_main_queue(), ^{
      diagnosis.stringValue = result ?: @"";
      diagnosis.toolTip = result;
      b.enabled = YES;
    });
  });
}
- (void)settings:(id)sender {
  NSAlert *a = [NSAlert new];
  a.messageText = [self L:@"Настройки NCode" en:@"NCode settings"];
  NSView *panel = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 488, 300)];
  NSArray *labels = @[
    [self L:@"Исполняемый файл Codex" en:@"Codex executable"],
    [self L:@"Папка по умолчанию" en:@"Default folder"], [self L:@"Тема" en:@"Appearance"],
    [self L:@"Размер текста" en:@"Text size"], [self L:@"Язык интерфейса" en:@"Interface language"],
    [self L:@"Модель" en:@"Model"]
  ];
  for (NSUInteger i = 0; i < labels.count; i++) {
    NSTextField *l = label(labels[i], 12, NO);
    l.frame = NSMakeRect(0, 265 - i * 40, 158, 22);
    [panel addSubview:l];
  }
  NSMutableArray *fields = [NSMutableArray new];
  for (int i = 0; i < 2; i++) {
    NSTextField *f = [[NSTextField alloc] initWithFrame:NSMakeRect(162, 266 - i * 40, 267, 24)];
    f.tag = 101 + i;
    f.stringValue = i ? self.prefs.defaultFolder : self.prefs.cliPath;
    if (!i)
      f.placeholderString = [NCodeEngine discoverCodex] ?: @"codex";
    [panel addSubview:f];
    [fields addObject:f];
    NSButton *b = [NSButton buttonWithTitle:@"…" target:self action:@selector(pickPath:)];
    b.frame = NSMakeRect(435, 263 - i * 40, 44, 28);
    b.tag = i + 1;
    [panel addSubview:b];
  }
  NSPopUpButton *theme = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(162, 182, 192, 28) pullsDown:NO];
  [theme addItemsWithTitles:@[ [self L:@"Тёмная" en:@"Dark"], [self L:@"Светлая" en:@"Light"] ]];
  [theme selectItemAtIndex:self.dark ? 0 : 1];
  [panel addSubview:theme];
  NSPopUpButton *font = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(162, 142, 192, 28) pullsDown:NO];
  for (int i = 11; i <= 28; i++)
    [font addItemWithTitle:[NSString stringWithFormat:@"%d", i]];
  [font selectItemWithTitle:[NSString stringWithFormat:@"%.0f", self.prefs.fontSize]];
  [panel addSubview:font];
  NSPopUpButton *lang = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(162, 102, 192, 28) pullsDown:NO];
  [lang addItemsWithTitles:@[ @"Русский", @"English" ]];
  [lang selectItemAtIndex:[self.prefs.language isEqual:@"en"] ? 1 : 0];
  [panel addSubview:lang];
  NSPopUpButton *model = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(162, 62, 267, 28) pullsDown:NO];
  [model addItemWithTitle:[self L:@"По умолчанию Codex" en:@"Codex default"]];
  [model addItemsWithTitles:self.models];
  if ([self.models containsObject:self.prefs.modelID])
    [model selectItemWithTitle:self.prefs.modelID];
  [panel addSubview:model];
  NSButton *check = [NSButton buttonWithTitle:[self L:@"Проверить CLI" en:@"Check CLI"]
                                       target:self
                                       action:@selector(testCLI:)];
  check.frame = NSMakeRect(0, 12, 135, 30);
  [panel addSubview:check];
  NSTextField *diag = label(@"", 11, NO);
  diag.tag = 104;
  diag.frame = NSMakeRect(141, 15, 345, 24);
  [panel addSubview:diag];
  a.accessoryView = panel;
  [a addButtonWithTitle:[self L:@"Сохранить" en:@"Save"]];
  [a addButtonWithTitle:[self L:@"Отмена" en:@"Cancel"]];
  if ([a runModal] != NSAlertFirstButtonReturn)
    return;
  NSString *path = [[fields[0] stringValue] stringByExpandingTildeInPath],
           *folder = [[fields[1] stringValue] stringByExpandingTildeInPath];
  BOOL dir = NO;
  if (folder.length && (!folder.isAbsolutePath ||
                        ![NSFileManager.defaultManager fileExistsAtPath:folder isDirectory:&dir] || !dir)) {
    [self state:[self L:@"Настройки не сохранены: папка не существует."
                     en:@"Settings not saved: choose an existing folder."]];
    return;
  }
  if (path.length && !path.isAbsolutePath) {
    [self state:[self L:@"Нужен абсолютный путь к codex." en:@"Use an absolute path to codex."]];
    return;
  }
  BOOL oldReady = self.ready;
  NSString *old = self.prefs.cliPath;
  self.prefs.theme = theme.indexOfSelectedItem ? @"light" : @"dark";
  self.prefs.language = lang.indexOfSelectedItem ? @"en" : @"ru";
  self.prefs.fontSize = font.titleOfSelectedItem.doubleValue;
  self.prefs.modelID = model.indexOfSelectedItem > 0 ? model.titleOfSelectedItem : @"";
  self.prefs.defaultFolder = folder.length ? folder : NSHomeDirectory();
  self.prefs.cliPath = path;
  if (!self.sid.length)
    self.cwd = self.prefs.defaultFolder;
  [self restyle];
  [self rowsRefresh];
  if (![path isEqual:old] || !oldReady) {
    [self createSession:nil];
    [self connect];
  } else
    [self state:[self L:@"Настройки сохранены" en:@"Settings saved"]];
}
- (BOOL)smoke {
  [self.window.contentView layoutSubtreeIfNeeded];
  [self frames];
  BOOL ok = self.window && self.root.subviews.count == 3 && !self.welcome.hidden &&
            self.sendButton.action == @selector(send:) &&
            self.settingsButton.action == @selector(settings:) &&
            self.newButton.action == @selector(createSession:) && self.input.sendText &&
            self.chat.textStorage && NSWidth(self.composerBox.bounds) > 200;
  return ok;
}
@end
