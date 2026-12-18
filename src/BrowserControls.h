#import <Cocoa/Cocoa.h>

@interface SLSidebarResizeHandle : NSView
@property (copy) void (^resizeBy)(CGFloat delta, BOOL finished);
@property CGFloat sidebarWidth;
@end

FOUNDATION_EXPORT const CGFloat SLToolsDividerSize;

@interface SLToolsResizeHandle : NSView
@property (copy) void (^resizeBy)(CGFloat delta, BOOL finished);
@property (nonatomic) BOOL horizontal;
@property BOOL inverted;
@property CGFloat panelSize;
@property CGFloat minPanelSize;
@property CGFloat maxPanelSize;
- (void)cancelDrag;
@end

@protocol SLAddressActions <NSObject>
- (void)openAddress:(id)sender;
- (void)copyPageAddress:(id)sender;
- (void)dismissAddress:(id)sender;
@end

@interface SLAddressPanel : NSPanel
@property (readonly) NSButton *linkCopyButton;
- (void)setIncognito:(BOOL)incognito;
- (instancetype)initWithAddress:(NSTextField *)address target:(id<SLAddressActions>)target;
@end
