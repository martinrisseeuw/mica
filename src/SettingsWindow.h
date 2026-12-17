#import <Cocoa/Cocoa.h>

@interface SLSettingsWindow : NSWindowController
- (instancetype)initWithAutosaveEnabled:(BOOL)autosave onChange:(void (^)(NSArray<NSDictionary *> *rules))onChange;
- (void)updateSpaces:(NSArray<NSDictionary *> *)spaces activeSpaceID:(NSString *)activeSpaceID rules:(NSArray<NSDictionary *> *)rules;
- (BOOL)commitEdits;
@end
