#import <Cocoa/Cocoa.h>

@interface SLSettingsWindow : NSWindowController
- (instancetype)initWithAutosaveEnabled:(BOOL)autosave
                               onChange:(void (^)(NSArray<NSDictionary *> *rules))onChange
                   onSearchEngineChange:(void (^)(NSString *engineID, NSString *customURL))onSearchEngineChange;
- (void)updateSpaces:(NSArray<NSDictionary *> *)spaces
       activeSpaceID:(NSString *)activeSpaceID
               rules:(NSArray<NSDictionary *> *)rules
        searchEngine:(NSString *)searchEngine
     customSearchURL:(NSString *)customSearchURL;
- (BOOL)commitEdits;
@end
