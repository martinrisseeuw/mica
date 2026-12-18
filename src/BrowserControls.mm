#import "BrowserControls.h"
#import "Appearance.h"

@interface SLSidebarResizeHandle ()
@property BOOL hovered;
@property BOOL dragging;
@property CGFloat startX;
@end
@implementation SLSidebarResizeHandle
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (void)resetCursorRects { [self addCursorRect:self.bounds cursor:NSCursor.resizeLeftRightCursor]; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *area in self.trackingAreas.copy) [self removeTrackingArea:area];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInActiveApp|NSTrackingInVisibleRect owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { _hovered=YES; self.needsDisplay=YES; }
- (void)mouseExited:(NSEvent *)event { _hovered=NO; self.needsDisplay=YES; }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; self.needsDisplay=YES; }
- (void)drawRect:(NSRect)rect {
    [SLThemeColor(_hovered || _dragging?SLAccent:SLBorder) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect((NSWidth(self.bounds)-4)/2,(NSHeight(self.bounds)-34)/2,4,34) xRadius:2 yRadius:2] fill];
}
- (void)mouseDown:(NSEvent *)event {
    _startX=[self.window convertPointToScreen:event.locationInWindow].x;
    _dragging=YES; self.needsDisplay=YES;
    if (_resizeBy) _resizeBy(0,NO);
}
- (void)mouseDragged:(NSEvent *)event {
    if (_dragging && _resizeBy) _resizeBy([self.window convertPointToScreen:event.locationInWindow].x-_startX,NO);
}
- (void)mouseUp:(NSEvent *)event {
    if (!_dragging) return;
    _dragging=NO; self.needsDisplay=YES;
    if (_resizeBy) _resizeBy([self.window convertPointToScreen:event.locationInWindow].x-_startX,YES);
}
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilitySplitterRole; }
- (NSString *)accessibilityLabel { return @"Sidebar width"; }
- (id)accessibilityValue { return @(_sidebarWidth); }
- (id)accessibilityMinValue { return @160; }
- (id)accessibilityMaxValue { return @360; }
- (BOOL)accessibilityPerformIncrement { if (_resizeBy) { _resizeBy(0,NO); _resizeBy(16,YES); } return YES; }
- (BOOL)accessibilityPerformDecrement { if (_resizeBy) { _resizeBy(0,NO); _resizeBy(-16,YES); } return YES; }
@end

const CGFloat SLToolsDividerSize=7;

@interface SLToolsResizeHandle ()
@property BOOL hovered;
@property BOOL dragging;
@property BOOL cursorPushed;
@property CGFloat startPosition;
@end
@implementation SLToolsResizeHandle
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self=[super initWithFrame:frame])) self.clipsToBounds=YES;
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (NSCursor *)resizeCursor { return _horizontal?NSCursor.resizeUpDownCursor:NSCursor.resizeLeftRightCursor; }
- (void)popCursor {
    if (!_cursorPushed) return;
    _cursorPushed=NO;
    [NSCursor pop];
}
- (void)cancelDrag {
    BOOL changed=_dragging || _hovered;
    _dragging=NO; _hovered=NO; [self popCursor];
    if (changed) self.needsDisplay=YES;
}
- (void)setHidden:(BOOL)hidden {
    if (hidden) [self cancelDrag];
    [super setHidden:hidden];
}
- (void)setHorizontal:(BOOL)horizontal {
    if (_horizontal==horizontal) return;
    [self cancelDrag];
    _horizontal=horizontal;
    self.needsDisplay=YES;
    [self.window invalidateCursorRectsForView:self];
}
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if (!self.window) [self cancelDrag];
}
- (void)dealloc { [self popCursor]; }
- (void)resetCursorRects { [self addCursorRect:self.bounds cursor:[self resizeCursor]]; }
- (void)cursorUpdate:(NSEvent *)event { [[self resizeCursor] set]; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *area in self.trackingAreas.copy) [self removeTrackingArea:area];
    // Use ActiveInActiveApp because the inspected page sits in a separate key child window.
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited|NSTrackingCursorUpdate|NSTrackingActiveInActiveApp|NSTrackingInVisibleRect owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { _hovered=YES; self.needsDisplay=YES; }
- (void)mouseExited:(NSEvent *)event { _hovered=NO; self.needsDisplay=YES; }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; self.needsDisplay=YES; }
- (void)drawRect:(NSRect)rect {
    [SLThemeColor(SLSurface) setFill];
    NSRectFill(NSIntersectionRect(rect,self.bounds));
    [SLThemeColor(_hovered || _dragging?SLAccent:SLBorder) setFill];
    CGFloat width=NSWidth(self.bounds), height=NSHeight(self.bounds);
    if (_horizontal) {
        NSRectFill(NSMakeRect(0,floor((height-1)/2),width,1));
        CGFloat pill=MIN(34,MAX(0,width-16));
        if (pill>=8) [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect((width-pill)/2,(height-3)/2,pill,3) xRadius:1.5 yRadius:1.5] fill];
    } else {
        NSRectFill(NSMakeRect(floor((width-1)/2),0,1,height));
        CGFloat pill=MIN(34,MAX(0,height-16));
        if (pill>=8) [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect((width-3)/2,(height-pill)/2,3,pill) xRadius:1.5 yRadius:1.5] fill];
    }
}
- (CGFloat)axisPosition:(NSEvent *)event {
    NSWindow *window=event.window ?: self.window;
    NSPoint point=window?[window convertPointToScreen:event.locationInWindow]:event.locationInWindow;
    return _horizontal?point.y:point.x;
}
- (CGFloat)deltaForEvent:(NSEvent *)event {
    CGFloat delta=[self axisPosition:event]-_startPosition;
    return _inverted?-delta:delta;
}
- (void)mouseDown:(NSEvent *)event {
    _startPosition=[self axisPosition:event];
    _dragging=YES;
    if (!_cursorPushed) { [[self resizeCursor] push]; _cursorPushed=YES; }
    self.needsDisplay=YES;
    if (_resizeBy) _resizeBy(0,NO);
}
- (void)mouseDragged:(NSEvent *)event {
    if (!_dragging) return;
    [[self resizeCursor] set];
    if (_resizeBy) _resizeBy([self deltaForEvent:event],NO);
}
- (void)mouseUp:(NSEvent *)event {
    if (!_dragging) return;
    CGFloat delta=[self deltaForEvent:event];
    _dragging=NO; [self popCursor]; self.needsDisplay=YES;
    if (_resizeBy) _resizeBy(delta,YES);
}
- (BOOL)isAccessibilityElement { return YES; }
- (NSString *)accessibilityRole { return NSAccessibilitySplitterRole; }
- (NSAccessibilityOrientation)accessibilityOrientation {
    return _horizontal?NSAccessibilityOrientationHorizontal:NSAccessibilityOrientationVertical;
}
- (id)accessibilityValue { return @(_panelSize); }
- (id)accessibilityMinValue { return @(_minPanelSize); }
- (id)accessibilityMaxValue { return @(_maxPanelSize); }
- (BOOL)accessibilityPerformIncrement { if (_resizeBy) { _resizeBy(0,NO); _resizeBy(16,YES); } return YES; }
- (BOOL)accessibilityPerformDecrement { if (_resizeBy) { _resizeBy(0,NO); _resizeBy(-16,YES); } return YES; }
@end

@interface SLAddressSurface : NSView
@property (nonatomic) BOOL incognito;
@property NSTextField *address;
@property NSTextField *heading;
@property NSTextField *shortcut;
@property NSTextField *hint;
@property NSTextField *escape;
@property NSButton *openButton;
@property NSButton *closeButton;
@property NSButton *linkCopyButton;
@end
@implementation SLAddressSurface
- (BOOL)isFlipped { return YES; }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; self.needsDisplay=YES; }
- (void)drawRect:(NSRect)rect {
    NSBezierPath *surface=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,0.5,0.5) xRadius:12 yRadius:12];
    [SLThemeColor(_incognito?SLIncognitoSurface:SLSurface) setFill]; [surface fill];
    [SLThemeColor(_incognito?SLIncognitoBorder:SLPopoverBorder) setStroke]; [surface stroke];
    NSBezierPath *input=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(15,47,NSWidth(self.bounds)-30,44) xRadius:8 yRadius:8];
    if (_incognito) { [SLThemeColor(SLSurface) setFill]; [input fill]; }
    input.lineWidth=2; [SLThemeColor(_incognito?SLIncognitoAccent:SLAccent) setStroke]; [input stroke];
}
- (void)layout {
    [super layout]; CGFloat width=NSWidth(self.bounds);
    _heading.frame=NSMakeRect(14,14,width-100,20);
    _shortcut.frame=NSMakeRect(width-66,15,25,18);
    _closeButton.frame=NSMakeRect(width-37,11,26,26);
    _address.frame=NSMakeRect(26,59,width-84,22);
    _openButton.frame=NSMakeRect(width-53,55,28,28);
    _linkCopyButton.frame=NSMakeRect(14,104,104,30);
    _hint.frame=NSMakeRect(132,110,MAX(0,width-240),18);
    _escape.frame=NSMakeRect(width-94,110,80,18);
}
@end

@interface SLAddressPanel ()
@property (weak) id<SLAddressActions> actionTarget;
@end
@implementation SLAddressPanel
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return NO; }
- (void)cancelOperation:(id)sender { [_actionTarget dismissAddress:sender]; }
- (NSButton *)linkCopyButton { return ((SLAddressSurface *)self.contentView).linkCopyButton; }
- (void)setIncognito:(BOOL)incognito {
    SLAddressSurface *surface=(SLAddressSurface *)self.contentView;
    surface.incognito=incognito;
    surface.heading.stringValue=incognito?@"Incognito address":@"Page address";
    surface.heading.textColor=SLThemeColor(incognito?SLIncognitoAccent:SLText);
    surface.hint.stringValue=incognito?@"Return to open privately in this tab":@"Return to open in this tab";
    self.title=surface.heading.stringValue;
    surface.needsDisplay=YES;
}
- (instancetype)initWithAddress:(NSTextField *)address target:(id<SLAddressActions>)target {
    if ((self=[super initWithContentRect:NSMakeRect(0,0,680,148) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO])) {
        _actionTarget=target; self.releasedWhenClosed=NO; self.opaque=NO;
        self.backgroundColor=NSColor.clearColor; self.hasShadow=YES; self.hidesOnDeactivate=YES;
        self.becomesKeyOnlyIfNeeded=NO; self.floatingPanel=NO;
        self.collectionBehavior=NSWindowCollectionBehaviorFullScreenAuxiliary;
        SLAddressSurface *surface=[[SLAddressSurface alloc] initWithFrame:NSMakeRect(0,0,680,148)];
        surface.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
        surface.address=address; [surface addSubview:address];
        NSTextField *(^label)(NSString *,CGFloat)=^NSTextField *(NSString *text,CGFloat size) {
            NSTextField *field=[NSTextField labelWithString:text]; field.font=[NSFont systemFontOfSize:size];
            field.textColor=SLThemeColor(SLSecondaryText); [surface addSubview:field]; return field;
        };
        surface.heading=label(@"Page address",13); surface.heading.font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold]; surface.heading.textColor=SLThemeColor(SLText);
        surface.shortcut=label(@"⌘L",12);
        surface.hint=label(@"Return to open in this tab",12);
        surface.escape=label(@"Esc to close",12); surface.escape.alignment=NSTextAlignmentRight;
        NSButton *(^button)(NSString *,NSString *,SEL)=^NSButton *(NSString *symbol,NSString *name,SEL action) {
            NSButton *control=[NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil] target:target action:action];
            control.bordered=NO; control.toolTip=name; control.accessibilityLabel=name; control.contentTintColor=SLThemeColor(SLText);
            [surface addSubview:control]; return control;
        };
        surface.closeButton=button(@"xmark",@"Close address editor",@selector(dismissAddress:));
        surface.openButton=button(@"arrow.right",@"Open address in this tab",@selector(openAddress:));
        surface.linkCopyButton=button(@"doc.on.doc",@"Copy current page link",@selector(copyPageAddress:));
        surface.linkCopyButton.title=@"Copy link"; surface.linkCopyButton.imagePosition=NSImageLeft;
        surface.linkCopyButton.font=[NSFont systemFontOfSize:13]; surface.linkCopyButton.bordered=YES; surface.linkCopyButton.bezelStyle=NSBezelStyleRounded;
        self.title=@"Page address";
        self.contentView=surface; surface.needsLayout=YES; [surface layoutSubtreeIfNeeded];
    }
    return self;
}
@end
