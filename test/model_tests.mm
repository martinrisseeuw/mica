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
    assert(SLSameWebOrigin(@"https://workspace.slack.com/ssb/signin_redirect",@"HTTPS://WORKSPACE.SLACK.COM:443/other"));
    assert(SLSameWebOrigin(@"http://127.0.0.1:80/a",@"http://127.0.0.1/b"));
    assert(SLSameWebOrigin(@"http://[::1]:8080/a",@"http://[::1]:8080/b"));
    assert(!SLSameWebOrigin(@"http://127.0.0.1:8080/a",@"http://127.0.0.1:8081/a"));
    assert(!SLSameWebOrigin(@"https://workspace.slack.com/",@"http://workspace.slack.com/"));
    assert(!SLSameWebOrigin(@"https://a.slack.com/",@"https://b.slack.com/"));
    assert(!SLSameWebOrigin(@"https://example.com./",@"https://example.com/"));
    assert(!SLSameWebOrigin(@"about:blank",@"https://example.com/"));
    assert(!SLSameWebOrigin(@"about:srcdoc",@"https://example.com/"));
    assert(!SLSameWebOrigin(@"data:text/html,hi",@"https://example.com/"));
    assert(!SLSameWebOrigin(nil,@"https://example.com/"));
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
    assert([SLResolveAddress(@"CSS grid layout") isEqual:@"https://duckduckgo.com/?q=CSS%20grid%20layout"]);
    // Search engines, custom URL validation, encoding, and resolution flag.
    NSArray<NSDictionary<NSString *, NSString *> *> *engines=SLSearchEngines();
    NSMutableSet<NSString *> *engineIDs=[NSMutableSet set];
    for (NSDictionary<NSString *, NSString *> *engine in engines) {
        assert(engine[@"id"].length && ![engineIDs containsObject:engine[@"id"]]);
        assert(engine[@"name"].length);
        assert(SLValidateCustomSearchURL(engine[@"url"],nil)!=nil);
        [engineIDs addObject:engine[@"id"]];
    }
    for (NSString *expectedID in @[@"duckduckgo",@"google",@"kagi",@"brave",@"ecosia",@"startpage",@"qwant",@"bing"]) assert([engineIDs containsObject:expectedID]);
    BOOL isSearch=NO;
    assert([SLResolveAddressWithSearch(@"CSS grid layout",@"google",nil,&isSearch) isEqual:@"https://www.google.com/search?q=CSS%20grid%20layout"] && isSearch);
    assert([SLResolveAddressWithSearch(@"CSS grid layout",@"startpage",nil,&isSearch) isEqual:@"https://www.startpage.com/sp/search?query=CSS%20grid%20layout"] && isSearch);
    assert([SLResolveAddressWithSearch(@"c++ & a=b/c?d#e 100%",@"kagi",nil,&isSearch) isEqual:@"https://kagi.com/search?q=c%2B%2B%20%26%20a%3Db%2Fc%3Fd%23e%20100%25"] && isSearch);
    assert([SLResolveAddressWithSearch(@"https://duckduckgo.com/?q=CSS",@"duckduckgo",nil,&isSearch) isEqual:@"https://duckduckgo.com/?q=CSS"] && !isSearch);
    assert([SLResolveAddressWithSearch(@"https://www.google.com/search?q=CSS",@"google",nil,&isSearch) isEqual:@"https://www.google.com/search?q=CSS"] && !isSearch);
    assert([SLResolveAddressWithSearch(@"localhost:3000",@"google",nil,&isSearch) isEqual:@"http://localhost:3000"] && !isSearch);
    assert([SLResolveAddressWithSearch(@"example.com",@"google",nil,&isSearch) isEqual:@"https://example.com"] && !isSearch);
    assert([SLResolveAddressWithSearch(@"dora://newtab",@"google",nil,&isSearch) isEqual:@""] && !isSearch);
    assert(SLResolveAddressWithSearch(@"javascript:alert(1)",@"google",nil,&isSearch)==nil && !isSearch);
    assert([SLResolveAddressWithSearch(@"hello world",@"custom",@"https://searx.example.com/search?q=%s&lang=en",&isSearch) isEqual:@"https://searx.example.com/search?q=hello%20world&lang=en"] && isSearch);
    assert([SLResolveAddressWithSearch(@"a/b?c#d",@"custom",@"https://en.wikipedia.org/wiki/Special:Search/%s",&isSearch) isEqual:@"https://en.wikipedia.org/wiki/Special:Search/a%2Fb%3Fc%23d"] && isSearch);
    assert([SLResolveAddressWithSearch(@"hi",@"custom",@"https://example.com/#q=%s",&isSearch) isEqual:@"https://example.com/#q=hi"] && isSearch);
    assert([SLResolveAddressWithSearch(@"hi",@"custom",@"https://example.com/?a=%s&b=%s",&isSearch) isEqual:@"https://example.com/?a=hi&b=hi"] && isSearch);
    assert([SLResolveAddressWithSearch(@"hi",@"custom",nil,&isSearch) isEqual:@"https://duckduckgo.com/?q=hi"] && isSearch);
    assert([SLResolveAddressWithSearch(@"hi",@"unknown",nil,&isSearch) isEqual:@"https://duckduckgo.com/?q=hi"] && isSearch);
    assert(SLSearchURL(@"   ",@"google",nil)==nil && SLSearchURL(nil,@"google",nil)==nil);
    NSString *searchErr=nil;
    assert([SLValidateCustomSearchURL(@"  HTTPS://Example.com/search?q=%s  ",&searchErr) isEqual:@"https://Example.com/search?q=%s"] && searchErr==nil);
    assert([SLValidateCustomSearchURL(@"HTTP://localhost:8080/search?q=%s",&searchErr) isEqual:@"http://localhost:8080/search?q=%s"] && searchErr==nil);
    assert([SLValidateCustomSearchURL(@"http://[::1]:8080/search?q=%s",&searchErr) isEqual:@"http://[::1]:8080/search?q=%s"] && searchErr==nil);
    assert([SLValidateCustomSearchURL(@"https://example.com?q=%s",&searchErr) isEqual:@"https://example.com?q=%s"] && searchErr==nil);
    NSString *longSearch=[@"https://example.com/search?q=%s&p=" stringByPaddingToLength:2049 withString:@"a" startingAtIndex:0];
    for (id bad in @[NSNull.null,@"",@"   ",@"https://example.com/",@"https://example.com/?q=%S",@"https://example.com/?q=%%s",@"https://%s.example.com/",@"https://example.com:%s/",@"https://user:pass@example.com/?q=%s",@"https://user@example.com/?q=%s",@"https:///?q=%s",@"https://?q=%s",@"javascript:alert('%s')",@"file:///tmp/%s",@"data:text/html,%s",@"ftp://example.com/?q=%s",@"dora://extensions/?q=%s",@"https://example.com/?q=a %s",@"https://example.com/?q=a\n%s",@"https://example.com/%ZZ?q=%s",@"https://example.com:99999/?q=%s",@"https://example.com:0/?q=%s",@"https://example.com\\@evil.com/?q=%s",@"https://example.com\\evil.com/?q=%s",@"https://exa%20mple.com/?q=%s",longSearch]) {
        searchErr=nil;
        assert(SLValidateCustomSearchURL(bad==NSNull.null?nil:bad,&searchErr)==nil && searchErr.length>0);
    }
    assert([SLSearchEngineName(@"duckduckgo",nil) isEqual:@"DuckDuckGo"]);
    assert([SLSearchEngineName(@"brave",nil) isEqual:@"Brave Search"]);
    assert([SLSearchEngineName(@"custom",@"https://www.searx.example/search?q=%s") isEqual:@"searx.example"]);
    assert([SLSearchEngineName(@"custom",@"http://localhost:8080/search?q=%s") isEqual:@"localhost:8080"]);
    assert([SLSearchEngineName(@"custom",@"https://example.com:443/search?q=%s") isEqual:@"example.com"]);
    assert([SLSearchEngineName(@"custom",@"https://a-very-long-subdomain-name.example.com/search?q=%s") isEqual:@"Custom search"]);
    assert([SLSearchEngineName(@"custom",@"invalid") isEqual:@"DuckDuckGo"]);
    assert([SLSearchEngineName(@"missing",nil) isEqual:@"DuckDuckGo"]);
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
    // External link rule validation, matching, reordering, and persistence.
    NSString *ruleErr=nil;
    assert([SLValidateExternalLinkPattern(@"  DPG-Media  ",@"contains",&ruleErr) isEqual:@"DPG-Media"] && ruleErr==nil);
    assert([SLValidateExternalLinkPattern(@"HTTPS://DPGMedia.nl/",@"domain",&ruleErr) isEqual:@"dpgmedia.nl"] && ruleErr==nil);
    assert([SLValidateExternalLinkPattern(@"http://sub.dpgmedia.nl.",@"domain",&ruleErr) isEqual:@"sub.dpgmedia.nl"] && ruleErr==nil);
    assert([SLValidateExternalLinkPattern(@"  github.com/DPG-Media ",@"prefix",&ruleErr) isEqual:@"github.com/DPG-Media"] && ruleErr==nil);
    assert([SLValidateExternalLinkPattern(@"https://github.com/DPG-Media",@"prefix",&ruleErr) isEqual:@"https://github.com/DPG-Media"] && ruleErr==nil);
    NSString *longPattern=[@"a" stringByPaddingToLength:513 withString:@"a" startingAtIndex:0];
    for (NSArray *bad in @[
        @[@"",@"contains"],@[@"   ",@"contains"],@[NSNull.null,@"contains"],@[@"a\nb",@"contains"],
        @[@"a b",@"contains"],@[@"dpg?x=1",@"contains"],@[@"dpg#top",@"contains"],@[longPattern,@"contains"],
        @[@"dpg",@"regex"],@[@"dpg",@""],@[@"*.dpgmedia.nl",@"domain"],@[@"github.com/DPG-Media",@"domain"],
        @[@"user@dpgmedia.nl",@"domain"],@[@"dpgmedia.nl:8080",@"domain"],@[@"ftp://dpgmedia.nl",@"domain"],
        @[@".dpgmedia.nl",@"domain"],@[@"dpg..media.nl",@"domain"],@[@"dpg%20media.nl",@"domain"],
        @[@"bad!host.nl",@"domain"],@[@"https://",@"domain"],@[@"https://",@"prefix"],@[@"http://",@"prefix"],
        @[@"a b",@"prefix"],@[@"github.com/DPG?tab=1",@"prefix"]
    ]) {
        id value=bad[0]==NSNull.null?nil:bad[0];
        ruleErr=nil;
        assert(SLValidateExternalLinkPattern(value,bad[1],&ruleErr)==nil && ruleErr.length>0);
    }
    NSString *spDPG=SLNewID(), *spPersonal=SLNewID(), *spOther=SLNewID();
    NSDictionary *rOverride=@{@"id":@"r1",@"enabled":@YES,@"mode":@"prefix",@"pattern":@"https://github.com/DPG-Media/public",@"spaceID":spPersonal};
    NSDictionary *rPrefix=@{@"id":@"r2",@"enabled":@YES,@"mode":@"prefix",@"pattern":@"github.com/DPG-Media/",@"spaceID":spDPG};
    NSDictionary *rDomain=@{@"id":@"r3",@"enabled":@YES,@"mode":@"domain",@"pattern":@"dpgmedia.nl",@"spaceID":spDPG};
    NSDictionary *rContains=@{@"id":@"r4",@"enabled":@YES,@"mode":@"contains",@"pattern":@"DPG-Media",@"spaceID":spDPG};
    NSDictionary *rDisabled=@{@"id":@"r5",@"enabled":@NO,@"mode":@"domain",@"pattern":@"example.com",@"spaceID":spOther};
    NSDictionary *rLocal=@{@"id":@"r6",@"enabled":@YES,@"mode":@"contains",@"pattern":@"localhost:3000",@"spaceID":spOther};
    NSDictionary *rDefaultPort=@{@"id":@"r7",@"enabled":@YES,@"mode":@"contains",@"pattern":@"example.org:443",@"spaceID":spOther};
    NSDictionary *rIPv6=@{@"id":@"r8",@"enabled":@YES,@"mode":@"prefix",@"pattern":@"[::1]:8080/dpg",@"spaceID":spDPG};
    NSDictionary *rBareSlash=@{@"id":@"r9",@"enabled":@YES,@"mode":@"prefix",@"pattern":@"bare.example/",@"spaceID":spOther};
    NSArray *matchRules=@[rOverride,rPrefix,rDomain,rContains,rDisabled,rLocal,rDefaultPort,rIPv6,rBareSlash];
    assert([SLMatchExternalLinkSpaceID(matchRules,@"https://github.com/dpg-media/public/issues") isEqual:spPersonal]);
    assert([SLMatchExternalLinkSpaceID(matchRules,@"http://github.com/DPG-Media/public/issues") isEqual:spDPG]); // scheme mismatch skips rOverride
    assert([SLMatchExternalLinkSpaceID(@[rPrefix],@"https://github.com/DPG-Media/web") isEqual:spDPG]);
    assert(SLMatchExternalLinkSpaceID(@[rPrefix],@"https://github.com/DPG-Media%2Ffake")==nil); // encoded slash preserved
    assert([SLMatchExternalLinkSpaceID(matchRules,@"https://dpgmedia.nl") isEqual:spDPG]);
    assert([SLMatchExternalLinkSpaceID(matchRules,@"https://AUTH.DPGMEDIA.NL./login") isEqual:spDPG]);
    assert(SLMatchExternalLinkSpaceID(@[rDomain],@"https://notdpgmedia.nl")==nil);
    assert(SLMatchExternalLinkSpaceID(@[rDomain],@"https://dpgmedia.nl.evil.com")==nil);
    assert(SLMatchExternalLinkSpaceID(@[rDomain],@"https://evil.com/dpgmedia.nl")==nil);
    assert([SLMatchExternalLinkSpaceID(matchRules,@"https://intranet.test/dpg-media/docs") isEqual:spDPG]);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"https://DPG-Media@evil.com/home")==nil);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"https://google.com/search?q=DPG-Media")==nil);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"https://evil.com/#DPG-Media")==nil);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"javascript:alert('DPG-Media')")==nil);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"file:///tmp/DPG-Media")==nil);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"https://example.com/")==nil); // disabled
    assert([SLMatchExternalLinkSpaceID(matchRules,@"http://localhost:3000/app") isEqual:spOther]);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"http://localhost:80/app")==nil);
    assert(SLMatchExternalLinkSpaceID(matchRules,@"https://example.org:443/app")==nil); // default port omitted
    assert([SLMatchExternalLinkSpaceID(matchRules,@"http://[::1]:8080/DPG/home") isEqual:spDPG]);
    assert([SLMatchExternalLinkSpaceID(matchRules,@"https://bare.example") isEqual:spOther]);
    assert([SLMatchExternalLinkSpaceID(matchRules,@"https://bare.example/") isEqual:spOther]);
    // Reordering helper.
    NSArray *abc=@[@{@"id":@"a"},@{@"id":@"b"},@{@"id":@"c"}];
    assert(SLMoveExternalLinkRule(abc,@"a",0)==nil && SLMoveExternalLinkRule(abc,@"a",1)==nil);
    assert(SLMoveExternalLinkRule(abc,@"c",2)==nil && SLMoveExternalLinkRule(abc,@"c",3)==nil);
    assert(SLMoveExternalLinkRule(abc,@"missing",0)==nil);
    assert([[SLMoveExternalLinkRule(abc,@"a",2) valueForKey:@"id"] isEqual:(@[@"b",@"a",@"c"])]);
    assert([[SLMoveExternalLinkRule(abc,@"a",3) valueForKey:@"id"] isEqual:(@[@"b",@"c",@"a"])]);
    assert([[SLMoveExternalLinkRule(abc,@"c",0) valueForKey:@"id"] isEqual:(@[@"c",@"a",@"b"])]);
    assert([[SLMoveExternalLinkRule(abc,@"c",1) valueForKey:@"id"] isEqual:(@[@"a",@"c",@"b"])]);
    // Persistence and sanitization in SLReadSession.
    NSMutableDictionary *ruleSession=[initial mutableCopy];
    NSString *validSpaceID=ruleSession[@"spaces"][0][@"id"];
    NSString *tabID=ruleSession[@"spaces"][0][@"tabs"][0][@"id"];
    NSString *keepID1=SLNewID(), *keepID2=SLNewID();
    ruleSession[@"externalLinkRules"]=@[
        @{@"id":keepID1,@"enabled":@YES,@"mode":@"contains",@"pattern":@" DPG-Media ",@"spaceID":validSpaceID},
        @{@"id":keepID1,@"enabled":@YES,@"mode":@"contains",@"pattern":@"dup",@"spaceID":validSpaceID},
        @{@"id":validSpaceID,@"enabled":@YES,@"mode":@"contains",@"pattern":@"collides",@"spaceID":validSpaceID},
        @{@"id":SLNewID(),@"enabled":@YES,@"mode":@"contains",@"pattern":@"tab-target",@"spaceID":tabID},
        @{@"id":SLNewID(),@"enabled":@YES,@"mode":@"contains",@"pattern":@"orphan",@"spaceID":SLNewID()},
        @{@"id":@"not-a-uuid",@"enabled":@YES,@"mode":@"contains",@"pattern":@"bad-id",@"spaceID":validSpaceID},
        @{@"id":SLNewID(),@"enabled":@YES,@"mode":@"regex",@"pattern":@"bad-mode",@"spaceID":validSpaceID},
        @{@"id":SLNewID(),@"enabled":@YES,@"mode":@"contains",@"pattern":@"bad?query",@"spaceID":validSpaceID},
        @{@"id":keepID2,@"mode":@"domain",@"pattern":@"HTTPS://DPGMedia.nl/",@"spaceID":validSpaceID}
    ];
    assert(SLWriteSession(ruleSession,path,nil));
    NSArray *loadedRules=SLReadSession(path)[@"externalLinkRules"];
    assert(loadedRules.count==2);
    assert([loadedRules[0][@"id"] isEqual:keepID1] && [loadedRules[0][@"pattern"] isEqual:@"DPG-Media"] && [loadedRules[0][@"enabled"] boolValue]);
    assert([loadedRules[1][@"id"] isEqual:keepID2] && [loadedRules[1][@"pattern"] isEqual:@"dpgmedia.nl"] && [loadedRules[1][@"enabled"] boolValue]);
    NSMutableArray *manyRules=[NSMutableArray array];
    for (NSUInteger i=0;i<SLExternalLinkRuleLimit+25;i++) [manyRules addObject:@{@"id":SLNewID(),@"enabled":@NO,@"mode":@"contains",@"pattern":[NSString stringWithFormat:@"rule-%lu",(unsigned long)i],@"spaceID":validSpaceID}];
    ruleSession[@"externalLinkRules"]=manyRules;
    assert(SLWriteSession(ruleSession,path,nil));
    assert([SLReadSession(path)[@"externalLinkRules"] count]==SLExternalLinkRuleLimit);
    [ruleSession removeObjectForKey:@"externalLinkRules"];
    assert(SLWriteSession(ruleSession,path,nil));
    assert([SLReadSession(path)[@"externalLinkRules"] isEqual:@[]]);
    // Search engine persistence and sanitization in SLReadSession.
    NSMutableDictionary *searchSession=[initial mutableCopy];
    assert([searchSession[@"searchEngine"] isEqual:@"duckduckgo"] && [searchSession[@"customSearchURL"] isEqual:@""]);
    searchSession[@"searchEngine"]=@"google";
    assert(SLWriteSession(searchSession,path,nil));
    assert([SLReadSession(path)[@"searchEngine"] isEqual:@"google"]);
    searchSession[@"searchEngine"]=@"custom";
    searchSession[@"customSearchURL"]=@"HTTPS://searx.example/search?q=%s";
    assert(SLWriteSession(searchSession,path,nil));
    NSDictionary *loadedSearch=SLReadSession(path);
    assert([loadedSearch[@"searchEngine"] isEqual:@"custom"] && [loadedSearch[@"customSearchURL"] isEqual:@"https://searx.example/search?q=%s"]);
    searchSession[@"searchEngine"]=@"kagi";
    assert(SLWriteSession(searchSession,path,nil));
    loadedSearch=SLReadSession(path);
    assert([loadedSearch[@"searchEngine"] isEqual:@"kagi"] && [loadedSearch[@"customSearchURL"] isEqual:@"https://searx.example/search?q=%s"]);
    searchSession[@"searchEngine"]=@"custom";
    searchSession[@"customSearchURL"]=@"javascript:alert('%s')";
    assert(SLWriteSession(searchSession,path,nil));
    loadedSearch=SLReadSession(path);
    assert([loadedSearch[@"searchEngine"] isEqual:@"duckduckgo"] && [loadedSearch[@"customSearchURL"] isEqual:@""]);
    searchSession[@"searchEngine"]=@"kagi";
    searchSession[@"customSearchURL"]=@"https://no-placeholder.example/";
    assert(SLWriteSession(searchSession,path,nil));
    loadedSearch=SLReadSession(path);
    assert([loadedSearch[@"searchEngine"] isEqual:@"kagi"] && [loadedSearch[@"customSearchURL"] isEqual:@""]);
    for (id badEngine in @[@"unknown",@"",@123,NSNull.null]) {
        searchSession[@"searchEngine"]=badEngine;
        assert(SLWriteSession(searchSession,path,nil));
        assert([SLReadSession(path)[@"searchEngine"] isEqual:@"duckduckgo"]);
    }
    [searchSession removeObjectForKey:@"searchEngine"];
    [searchSession removeObjectForKey:@"customSearchURL"];
    assert(SLWriteSession(searchSession,path,nil));
    loadedSearch=SLReadSession(path);
    assert([loadedSearch[@"searchEngine"] isEqual:@"duckduckgo"] && [loadedSearch[@"customSearchURL"] isEqual:@""]);
    [@"broken json" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    assert([SLReadSession(path)[@"spaces"] count]==1);
    NSDictionary *malformed=@{@"spaces":@[@{@"id":@"../../escape",@"tabs":@[]}]};
    SLWriteSession(malformed,path,nil); assert([SLReadSession(path)[@"spaces"] count]==1);
    NSMutableDictionary *state=[initial mutableCopy];
    NSMutableDictionary *space=[state[@"spaces"][0] mutableCopy];
    NSMutableDictionary *tab=[space[@"tabs"][0] mutableCopy];
    tab[@"url"]=@"file:///etc/passwd"; space[@"tabs"]=@[tab]; state[@"spaces"]=@[space];
    SLWriteSession(state,path,nil); assert([SLReadSession(path)[@"spaces"][0][@"tabs"][0][@"url"] isEqual:@""]);
    // Incognito tabs are never persisted or restored even if injected into session.json.
    NSMutableDictionary *incognitoSession=[initial mutableCopy];
    NSMutableDictionary *incognitoSpace=[incognitoSession[@"spaces"][0] mutableCopy];
    NSMutableDictionary *normalTab=[incognitoSpace[@"tabs"][0] mutableCopy];
    normalTab[@"url"]=@"https://example.com/";
    NSDictionary *injectedIncognito=@{@"id":SLNewID(),@"title":@"Secret",@"url":@"https://private.example/",@"pinned":@NO,@"incognito":@YES};
    incognitoSpace[@"tabs"]=@[normalTab,injectedIncognito];
    incognitoSpace[@"activeTab"]=injectedIncognito[@"id"];
    incognitoSession[@"spaces"]=@[incognitoSpace];
    assert(SLWriteSession(incognitoSession,path,nil));
    NSDictionary *cleanedIncognito=SLReadSession(path)[@"spaces"][0];
    assert([cleanedIncognito[@"tabs"] count]==1);
    assert([cleanedIncognito[@"tabs"][0][@"id"] isEqual:normalTab[@"id"]]);
    assert([cleanedIncognito[@"activeTab"] isEqual:normalTab[@"id"]]);
    incognitoSpace[@"tabs"]=@[injectedIncognito];
    incognitoSession[@"spaces"]=@[incognitoSpace];
    assert(SLWriteSession(incognitoSession,path,nil));
    cleanedIncognito=SLReadSession(path)[@"spaces"][0];
    assert([cleanedIncognito[@"tabs"] count]==1 && [cleanedIncognito[@"tabs"][0][@"url"] isEqual:@""]);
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
    // Incognito tab-only suggestions exclude persisted space history.
    NSArray *incogTabs=@[@{@"id":@"incog-1",@"url":@"https://private.example/app",@"title":@"Private App"}];
    NSArray *incognitoMatches=[SLHistory suggestions:@"example" tabs:incogTabs];
    assert(incognitoMatches.count==1 && [incognitoMatches.firstObject[@"tabID"] isEqual:@"incog-1"]);
    assert([SLHistory suggestions:@"updated" tabs:incogTabs].count==0);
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
