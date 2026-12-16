#import <Foundation/Foundation.h>
#import "Model.h"
#import "History.h"
#import "Shield.h"
#import "NativeMessaging.h"
#import "Profile.h"
#include <cassert>
int main(int argc, char **argv) { @autoreleasepool {
    for (NSString *link in @[@"claude://login/callback?code=synthetic%2Bvalue&state=a%2Fb#done",@"slack://open?team=test",@"mailto:person@example.com",@"zoommtg://zoom.us/join?confno=123",@"CLAUDE://open"]) {
        assert([SLExternalAppURL(link).absoluteString isEqual:link]);
        assert(!SLAllowedNavigation(link));
        assert(SLExternalWebURL(link)==nil);
    }
    for (NSString *link in @[@"",@"not a url",@"https://example.com/",@"http://localhost/",@"about:blank",@"file:///tmp/a",@"FILE:///tmp/a",@"javascript:alert(1)",@"data:text/html,a",@"blob:https://example.com/a",@"filesystem:https://example.com/a",@"chrome://settings",@"chrome-untrusted://a",@"chrome-extension://aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/a",@"devtools://a",@"view-source:https://example.com",@"dora://extensions/",@"mica://extensions/",@"searchlight://extensions/",@"claude://user:password@open/",@"claude://open/\n",@" claude://open",@"1invalid:open",[@"claude:" stringByPaddingToLength:32769 withString:@"x" startingAtIndex:0]]) assert(SLExternalAppURL(link)==nil);
    assert(SLExternalAppURL(nil)==nil);
    assert([SLExternalWebURL(@"https://example.com/path?q=hello#section") isEqual:@"https://example.com/path?q=hello#section"]);
    assert([SLExternalWebURL(@"http://localhost:3000/") isEqual:@"http://localhost:3000/"]);
    for (NSString *rejected in @[@"javascript:alert(1)",@"file:///etc/passwd",@"chrome://extensions/",@"dora://extensions/",@"mica://extensions/",@"https://",@"example.com",@"--remote-debugging-port=9222",@"https://example.com/\n"]) assert(SLExternalWebURL(rejected)==nil);
    NSString *support=[NSTemporaryDirectory() stringByAppendingPathComponent:SLNewID()];
    NSString *mica=[support stringByAppendingPathComponent:@"Mica"], *legacy=[support stringByAppendingPathComponent:@"Searchlight"];
    NSDictionary *profile=SLProfileConfiguration(support,@{});
    assert([profile[@"path"] isEqual:mica] && ![profile[@"legacy"] boolValue] && ![profile[@"needsChoice"] boolValue]);
    [NSFileManager.defaultManager createDirectoryAtPath:legacy withIntermediateDirectories:YES attributes:nil error:nil];
    profile=SLProfileConfiguration(support,@{});
    assert([profile[@"path"] isEqual:mica] && [profile[@"needsChoice"] boolValue]);
    assert(SLSaveProfileChoice(support,YES,nil));
    profile=SLProfileConfiguration(support,@{});
    assert([profile[@"path"] isEqual:legacy] && [profile[@"legacy"] boolValue] && ![profile[@"needsChoice"] boolValue]);
    assert(SLSaveProfileChoice(support,NO,nil));
    profile=SLProfileConfiguration(support,@{});
    assert([profile[@"path"] isEqual:mica] && ![profile[@"legacy"] boolValue] && ![profile[@"needsChoice"] boolValue]);
    assert([NSFileManager.defaultManager fileExistsAtPath:legacy]);
    profile=SLProfileConfiguration(support,@{@"MICA_PROFILE":@"/tmp/isolated",@"SEARCHLIGHT_PROFILE":legacy});
    assert([profile[@"path"] isEqual:@"/tmp/isolated"] && ![profile[@"legacy"] boolValue]);
    [@"[]" writeToFile:[mica stringByAppendingPathComponent:@"profile-choice.json"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    assert(![SLProfileConfiguration(support,@{})[@"legacy"] boolValue]);
    [NSFileManager.defaultManager removeItemAtPath:support error:nil];
    assert([SLResolveAddress(@"localhost:3000") isEqual:@"http://localhost:3000"]);
    assert([SLResolveAddress(@"localhost:5173/path?q=hello") isEqual:@"http://localhost:5173/path?q=hello"]);
    assert([SLResolveAddress(@"127.0.0.1:8080") isEqual:@"http://127.0.0.1:8080"]);
    assert([SLResolveAddress(@"[::1]:8080") isEqual:@"http://[::1]:8080"]);
    assert([SLResolveAddress(@"example.com") isEqual:@"https://example.com"]);
    assert([SLResolveAddress(@" https://example.com/a ") isEqual:@"https://example.com/a"]);
    assert([SLResolveAddress(@"CSS grid layout") hasPrefix:@"https://duckduckgo.com/?q=CSS%20grid%20layout"]);
    assert(SLResolveAddress(@"javascript:alert(1)")==nil);
    assert(SLResolveAddress(@"file:///etc/passwd")==nil);
    assert(SLResolveAddress(@"data:text/html,test")==nil);
    assert(SLResolveAddress(@"https://")==nil);
    assert(SLTrustedExtensionURL(@"chrome://extensions/"));
    assert([SLResolveAddress(@"dora://extensions") isEqual:@"dora://extensions/"]);
    assert([SLResolveAddress(@"mica://extensions") isEqual:@"dora://extensions/"]);
    assert([SLResolveAddress(@" mica://extensions/ ") isEqual:@"dora://extensions/"]);
    assert([SLBrowserURL(@"dora://extensions/shortcuts") isEqual:@"chrome://extensions/shortcuts"]);
    assert([SLBrowserURL(@"mica://extensions/shortcuts") isEqual:@"chrome://extensions/shortcuts"]);
    assert([SLPublicURL(@"chrome://extensions/?id=abcd") isEqual:@"dora://extensions/?id=abcd"]);
    assert([SLPublicURL(@"mica://extensions") isEqual:@"dora://extensions/"]);
    assert([SLPublicURL(@"searchlight://extensions") isEqual:@"dora://extensions/"]);
    assert([SLResolveAddress(@"dora://newtab") isEqual:@""]);
    assert([SLResolveAddress(@"mica://newtab") isEqual:@""]);
    assert([SLResolveAddress(@"searchlight://newtab") isEqual:@""]);
    assert(!SLIsExtensionsPage(@"dora://extensions.evil/"));
    assert(!SLIsExtensionsPage(@"mica://extensions.evil/"));
    assert(!SLIsExtensionsPage(@"mica://user@extensions/"));
    assert(!SLIsExtensionsPage(@"mica://extensions:123/"));
    assert(SLExtensionDownload(@"application/x-chrome-extension",@"download"));
    assert(SLExtensionDownload(@"application/octet-stream",@"extension.CRX"));
    assert(!SLExtensionDownload(@"application/zip",@"archive.zip"));
    assert(!SLExtensionDownload(@"text/plain",@"notes.crx.txt"));
    assert(SLTrustedExtensionURL(@"chrome-extension://aeblfdkhhhdcdjpifhhbdiojplfjncoa/popup/index.html"));
    assert(!SLTrustedExtensionURL(@"chrome://extensions.evil/"));
    assert(!SLTrustedExtensionURL(@"chrome-extension://invalid/"));
    assert(!SLTrustedExtensionURL(@"chrome://extensions@evil/"));
    assert([SLResolveAddress(@"") isEqual:@""]);
    NSString *connectorProfile=[NSTemporaryDirectory() stringByAppendingPathComponent:SLNewID()];
    assert(!SLInstallOnePasswordConnector(connectorProfile,@"/System/Applications/Calculator.app"));
    assert(![[NSFileManager defaultManager] fileExistsAtPath:connectorProfile]);
    assert(!SLInstallOnePasswordConnector(@"relative",@"/Applications/1Password.app"));
    if ([[NSFileManager defaultManager] fileExistsAtPath:@"/Applications/1Password.app"]) {
        assert(SLInstallOnePasswordConnector(connectorProfile,@"/Applications/1Password.app"));
        NSString *manifestPath=[connectorProfile stringByAppendingPathComponent:@"NativeMessagingHosts/com.1password.1password.json"];
        NSDictionary *manifest=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:manifestPath] options:0 error:nil];
        assert([manifest[@"allowed_origins"] isEqual:@[@"chrome-extension://aeblfdkhhhdcdjpifhhbdiojplfjncoa/"]]);
        assert([[[NSFileManager defaultManager] attributesOfItemAtPath:manifestPath error:nil][NSFilePosixPermissions] unsignedIntValue]==0600);
        [[NSFileManager defaultManager] removeItemAtPath:connectorProfile error:nil];
    }
    NSString *path=[NSTemporaryDirectory() stringByAppendingPathComponent:[SLNewID() stringByAppendingString:@".json"]];
    NSDictionary *initial=SLDefaultSession();
    assert(SLWriteSession(initial,path,nil));
    assert([SLReadSession(path) isEqual:initial]);
    NSMutableDictionary *geometry=[initial mutableCopy];
    for (NSArray *sample in @[@[@320,@320],@[@160,@160],@[@360,@360],@[@(-10),@160],@[@9999,@360],@[@"320",@216],@[NSNull.null,@216],@[@YES,@216]]) {
        geometry[@"sidebarWidth"]=sample[0]; assert(SLWriteSession(geometry,path,nil));
        assert([SLReadSession(path)[@"sidebarWidth"] isEqual:sample[1]]);
    }
    [geometry removeObjectForKey:@"sidebarWidth"]; assert(SLWriteSession(geometry,path,nil));
    assert([SLReadSession(path)[@"sidebarWidth"] isEqual:@216]);
    for (NSArray *sample in @[@[@600,@600],@[@240,@240],@[@3200,@3200],@[@(-10),@240],@[@99999,@3200],@[@"600",@420],@[NSNull.null,@420],@[@YES,@420]]) {
        geometry[@"devToolsWidth"]=sample[0]; assert(SLWriteSession(geometry,path,nil));
        assert([SLReadSession(path)[@"devToolsWidth"] isEqual:sample[1]]);
    }
    [geometry removeObjectForKey:@"devToolsWidth"]; assert(SLWriteSession(geometry,path,nil));
    assert([SLReadSession(path)[@"devToolsWidth"] isEqual:@420]);
    for (NSArray *sample in @[@[@450,@450],@[@160,@160],@[@3200,@3200],@[@(-10),@160],@[@99999,@3200],@[@"450",@340],@[NSNull.null,@340],@[@YES,@340]]) {
        geometry[@"devToolsHeight"]=sample[0]; assert(SLWriteSession(geometry,path,nil));
        assert([SLReadSession(path)[@"devToolsHeight"] isEqual:sample[1]]);
    }
    [geometry removeObjectForKey:@"devToolsHeight"]; assert(SLWriteSession(geometry,path,nil));
    assert([SLReadSession(path)[@"devToolsHeight"] isEqual:@340]);
    double minSplit=0, maxSplit=0;
    assert(SLDevToolsSplit(420,1049,YES,&minSplit,&maxSplit)==420 && minSplit==240 && maxSplit==809);
    assert(SLDevToolsSplit(9999,1049,YES,nil,nil)==809);
    assert(SLDevToolsSplit(10,1049,YES,nil,nil)==240);
    assert(SLDevToolsSplit(420,385,YES,&minSplit,&maxSplit)==192 && minSplit==192 && maxSplit==192);
    assert(SLDevToolsSplit(340,797,NO,&minSplit,&maxSplit)==340 && minSplit==160 && maxSplit==637);
    assert(SLDevToolsSplit(9999,797,NO,nil,nil)==637);
    assert(SLDevToolsSplit(10,797,NO,nil,nil)==160);
    assert(SLDevToolsSplit(340,0,NO,&minSplit,&maxSplit)==0 && minSplit==0 && maxSplit==0);
    NSMutableDictionary *duplicates=[initial mutableCopy];
    NSMutableDictionary *duplicateSpace=[initial[@"spaces"][0] mutableCopy];
    NSDictionary *firstBlank=duplicateSpace[@"tabs"][0];
    NSMutableDictionary *secondBlank=[firstBlank mutableCopy]; secondBlank[@"id"]=SLNewID();
    NSMutableDictionary *manager=[firstBlank mutableCopy]; manager[@"id"]=SLNewID(); manager[@"url"]=@"chrome://extensions/";
    duplicateSpace[@"tabs"]=@[firstBlank,manager,secondBlank]; duplicateSpace[@"activeTab"]=secondBlank[@"id"];
    duplicates[@"spaces"]=@[duplicateSpace]; SLWriteSession(duplicates,path,nil);
    NSDictionary *restoredSpace=SLReadSession(path)[@"spaces"][0];
    assert([restoredSpace[@"tabs"] count]==2);
    assert([restoredSpace[@"activeTab"] isEqual:firstBlank[@"id"]]);
    assert([restoredSpace[@"tabs"][1][@"url"] isEqual:@"dora://extensions/"]);
    duplicateSpace[@"activeTab"]=manager[@"id"]; SLWriteSession(duplicates,path,nil);
    assert([SLReadSession(path)[@"spaces"][0][@"activeTab"] isEqual:manager[@"id"]]);
    NSString *folderID=SLNewID();
    duplicateSpace[@"folders"]=@[@{@"id":folderID,@"name":@"Development",@"collapsed":@YES},@{@"id":@"invalid",@"name":@"Broken"}];
    manager[@"pinned"]=@YES; manager[@"folderID"]=folderID; manager[@"pinURL"]=@"https://example.com"; manager[@"pinTitle"]=@"Saved page"; manager[@"pinName"]=@"  My Pin\nLine  ";
    duplicates[@"devToolsPosition"]=@"left"; SLWriteSession(duplicates,path,nil);
    NSDictionary *folderState=SLReadSession(path); NSDictionary *savedPin=folderState[@"spaces"][0][@"tabs"][1];
    assert([folderState[@"devToolsPosition"] isEqual:@"left"]);
    assert([folderState[@"spaces"][0][@"folders"] count]==1);
    assert([savedPin[@"folderID"] isEqual:folderID] && [savedPin[@"pinURL"] isEqual:@"https://example.com"]);
    assert([savedPin[@"pinName"] isEqual:@"My Pin Line"]);
    manager[@"pinName"]=@"   "; manager[@"folderID"]=SLNewID(); manager[@"pinURL"]=@"file:///etc/passwd"; SLWriteSession(duplicates,path,nil);
    savedPin=SLReadSession(path)[@"spaces"][0][@"tabs"][1];
    assert(!savedPin[@"folderID"] && !savedPin[@"pinName"] && [savedPin[@"pinURL"] isEqual:@"dora://extensions/"]);
    // Pin name sanitization, pinned tab reordering, and MRU tab-close helpers.
    assert(SLSanitizePinName(nil)==nil && SLSanitizePinName(@123)==nil && SLSanitizePinName(@" \t\n ")==nil);
    assert([SLSanitizePinName(@"  Docs\r\nPortal ") isEqual:@"Docs  Portal"]);
    NSString *longName=[@"a" stringByPaddingToLength:120 withString:@"a" startingAtIndex:0];
    assert([SLSanitizePinName(longName) length]==100);
    NSArray *sampleTabs=@[
        @{@"id":@"p1",@"pinned":@YES,@"folderID":@""},
        @{@"id":@"p2",@"pinned":@YES,@"folderID":@""},
        @{@"id":@"u1",@"pinned":@NO,@"folderID":@""},
        @{@"id":@"f1",@"pinned":@YES,@"folderID":@"fold"},
        @{@"id":@"f2",@"pinned":@YES,@"folderID":@"fold"}
    ];
    assert(SLReorderPinnedTabIDs(sampleTabs,@"u1",@"",0)==nil);
    assert(SLReorderPinnedTabIDs(sampleTabs,@"missing",@"",0)==nil);
    assert(SLReorderPinnedTabIDs(sampleTabs,@"p1",@"",0)==nil);
    assert(SLReorderPinnedTabIDs(sampleTabs,@"p1",@"",1)==nil);
    assert([SLReorderPinnedTabIDs(sampleTabs,@"p1",@"",2) isEqual:(@[@"p2",@"p1",@"u1",@"f1",@"f2"])]);
    assert([SLReorderPinnedTabIDs(sampleTabs,@"p2",@"",0) isEqual:(@[@"p2",@"p1",@"u1",@"f1",@"f2"])]);
    assert([SLReorderPinnedTabIDs(sampleTabs,@"f2",@"fold",0) isEqual:(@[@"p1",@"p2",@"u1",@"f2",@"f1"])]);
    assert([SLReorderPinnedTabIDs(sampleTabs,@"p1",@"fold",1) isEqual:(@[@"p2",@"u1",@"f1",@"p1",@"f2"])]);
    assert([SLReorderPinnedTabIDs(sampleTabs,@"f2",@"",2) isEqual:(@[@"p1",@"p2",@"f2",@"u1",@"f1"])]);
    assert([SLReorderPinnedTabIDs(sampleTabs,@"p1",@"empty",0) isEqual:(@[@"p2",@"u1",@"f1",@"f2",@"p1"])]);
    assert([SLReorderPinnedTabIDs(@[@{@"id":@"u1",@"pinned":@NO},@{@"id":@"f1",@"pinned":@YES,@"folderID":@"fold"}],@"f1",@"",0) isEqual:(@[@"f1",@"u1"])]);
    assert([SLNextTabAfterClose(@[@"a",@"c",@"b"],@[@"a",@"b",@"c"],@"b") isEqual:@"c"]);
    assert([SLNextTabAfterClose(@[@"a",@"c",@"b"],@[@"a",@"b"],@"b") isEqual:@"a"]);
    assert([SLNextTabAfterClose(@[@"x",@"y"],@[@"a",@"b"],@"a") isEqual:@"b"]);
    assert(SLNextTabAfterClose(@[@"a"],@[@"a"],@"a")==nil);
    [@"broken json" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    assert([SLReadSession(path)[@"spaces"] count]==1);
    NSDictionary *malformed=@{@"spaces":@[@{@"id":@"../../escape",@"tabs":@[]}]};
    SLWriteSession(malformed,path,nil); assert([SLReadSession(path)[@"spaces"] count]==1);
    NSMutableDictionary *state=[initial mutableCopy];
    NSMutableDictionary *space=[state[@"spaces"][0] mutableCopy];
    NSMutableDictionary *tab=[space[@"tabs"][0] mutableCopy];
    tab[@"url"]=@"file:///etc/passwd"; space[@"tabs"]=@[tab]; state[@"spaces"]=@[space];
    SLWriteSession(state,path,nil); assert([SLReadSession(path)[@"spaces"][0][@"tabs"][0][@"url"] isEqual:@""]);
    state=[initial mutableCopy]; state[@"devToolsPosition"]=@"right"; state[@"adblockEnabled"]=@NO; state[@"adblockPausedHosts"]=@[@"example.com"];
    SLWriteSession(state,path,nil); assert([SLReadSession(path) isEqual:state]);
    state[@"devToolsPosition"]=@"invalid"; state[@"adblockPausedHosts"]=@[@123,@"example.com",@"https://broken"];
    SLWriteSession(state,path,nil); assert([SLReadSession(path)[@"devToolsPosition"] isEqual:@"bottom"]);
    assert([SLReadSession(path)[@"adblockPausedHosts"] isEqual:@[@"example.com"]]);
    [state removeObjectForKey:@"adblockEnabled"]; [state removeObjectForKey:@"devToolsPosition"];
    SLWriteSession(state,path,nil); assert([SLReadSession(path)[@"adblockEnabled"] boolValue]);
    assert(argc==2 && SLShieldLoad([NSString stringWithUTF8String:argv[1]]));
    SLShieldConfigure(YES,@[]);
    assert(SLShieldShouldBlock(@"https://ads.doubleclick.net/ad.js",@"https://example.com/"));
    assert(!SLShieldShouldBlock(@"https://doubleclick.net.evil.com/ad.js",@"https://example.com/"));
    assert(!SLShieldShouldBlock(@"https://notdoubleclick.net/ad.js",@"https://example.com/"));
    assert(!SLShieldShouldBlock(@"https://example.com/ads.js",@"https://example.com/"));
    assert(!SLShieldShouldBlock(@"https://adservice.google.com/ad.js",@"https://www.google.com/"));
    assert(SLShieldShouldBlock(@"https://youtube.com/api/stats/ads",@"https://youtube.com/"));
    assert(!SLShieldShouldBlock(@"https://static.doubleclick.net/instream/ad_status.js",@"https://youtube.com/"));
    assert(SLShieldShouldBlock(@"https://static.doubleclick.net/instream/ad_status.js",@"https://example.com/"));
    assert([SLShieldCosmeticScript(@"https://example.com",@"https://reddit.com") containsString:@"shreddit-ad-post"]);
    SLShieldConfigure(YES,@[@"example.com"]);
    assert(!SLShieldShouldBlock(@"https://doubleclick.net/ad.js",@"https://example.com/"));
    assert(SLShieldShouldBlock(@"https://doubleclick.net/ad.js",@"https://another.com/"));
    SLShieldConfigure(NO,@[]);
    assert(!SLShieldShouldBlock(@"https://doubleclick.net/ad.js",@"https://another.com/"));
    [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    SLHistory *history=[[SLHistory alloc] initWithPath:path];
    [history visit:@"https://example.com/docs" title:@"Documentation"];
    [history visit:@"https://user:password@example.com/" title:@"Example"];
    [history visit:@"https://example.com/docs" title:@"Updated docs"];
    [history visit:@"file:///etc/passwd" title:@"Forbidden"];
    assert(history.entries.count==2);
    assert([[history suggestions:@"updated" tabs:@[]].firstObject[@"url"] isEqual:@"https://example.com/docs"]);
    assert([[history suggestions:@"example" tabs:@[]].firstObject[@"visits"] integerValue]==2);
    NSArray *suggestions=[history suggestions:@"example" tabs:@[@{@"id":@"open-tab",@"url":@"https://example.com/docs",@"title":@"Open docs"}]];
    assert(suggestions.count==2 && [suggestions.firstObject[@"tabID"] isEqual:@"open-tab"]);
    assert([SLCompletion(@"exa",@"https://example.com/docs") isEqual:@"example.com/docs"]);
    assert([SLCompletion(@"EXA",@"https://www.example.com/") isEqual:@"example.com/"]);
    assert(SLCompletion(@"docs",@"https://example.com/docs")==nil);
    assert([SLHistoryURL(@"https://user:secret@example.com") isEqual:@"https://example.com/"]);
    assert([history save]);
    SLHistory *restored=[[SLHistory alloc] initWithPath:path]; assert(restored.entries.count==2);
    [restored clear]; assert([[[SLHistory alloc] initWithPath:path] entries].count==0);
    [@"[null, 7, {}]" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    assert([[[SLHistory alloc] initWithPath:path] entries].count==0);
    [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
    puts("Model tests passed: URLs, localhost, search, unsafe schemes, persistence, malformed state.");
} }
