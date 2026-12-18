#import <Cocoa/Cocoa.h>

// Native, renderer-free new-tab surface. The controller owns navigation and
// history completion; this view only owns presentation and responsive layout.
@interface SLStartPage : NSView
@property (readonly) NSTextField *address;
@property (readonly) BOOL incognito;
- (void)setPinnedItems:(NSArray<NSDictionary *> *)items;
- (void)setSearchEngineName:(NSString *)name;
- (instancetype)initWithFrame:(NSRect)frame target:(id)target;
- (instancetype)initWithFrame:(NSRect)frame target:(id)target incognito:(BOOL)incognito;
@end
