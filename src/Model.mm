#import "Model.h"
#include <cmath>

NSString *SLExternalWebURL(NSString *input) {
    if (![input isKindOfClass:NSString.class] || !input.length || [input rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound) return nil;
    NSURLComponents *parts=[NSURLComponents componentsWithString:input];
    if (![@[@"http",@"https"] containsObject:parts.scheme.lowercaseString ?: @""] || !parts.host.length) return nil;
    return parts.URL.absoluteString;
}
static BOOL ParseWebOrigin(NSString *input, NSString *__autoreleasing *schemeOut, NSString *__autoreleasing *hostOut, NSInteger *portOut) {
    NSString *clean=SLExternalWebURL(input);
    if (!clean) return NO;
    NSURLComponents *parts=[NSURLComponents componentsWithString:clean];
    NSString *scheme=parts.scheme.lowercaseString;
    NSString *host=parts.host.lowercaseString;
    if (!scheme.length || !host.length) return NO;
    NSInteger port=parts.port ? parts.port.integerValue : ([scheme isEqual:@"https"] ? 443 : 80);
    if (port<1 || port>65535) return NO;
    *schemeOut=scheme; *hostOut=host; *portOut=port;
    return YES;
}
BOOL SLSameWebOrigin(NSString *first, NSString *second) {
    NSString *s1=nil, *h1=nil, *s2=nil, *h2=nil;
    NSInteger p1=0, p2=0;
    if (!ParseWebOrigin(first,&s1,&h1,&p1) || !ParseWebOrigin(second,&s2,&h2,&p2)) return NO;
    return [s1 isEqual:s2] && [h1 isEqual:h2] && p1==p2;
}
NSURL *SLExternalAppURL(NSString *input) {
    if (![input isKindOfClass:NSString.class] || !input.length || input.length>32768 ||
        [input rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location!=NSNotFound ||
        [input rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound) return nil;
    NSURLComponents *parts=[NSURLComponents componentsWithString:input];
    NSString *scheme=parts.scheme.lowercaseString;
    if (!scheme.length || parts.user || parts.password) return nil;
    // Never send browser-internal, script, or local-resource URLs to Launch Services.
    if ([@[@"http",@"https",@"about",@"javascript",@"data",@"file",@"filesystem",@"blob",
          @"chrome",@"chrome-extension",@"chrome-native",@"chrome-search",@"chrome-untrusted",
          @"devtools",@"view-source",@"dora",@"mica",@"searchlight"] containsObject:scheme]) return nil;
    return parts.URL;
}
NSString *SLNewID(void) { return NSUUID.UUID.UUIDString.lowercaseString; }
BOOL SLIsExtensionsPage(NSString *url) {
    NSURLComponents *parts=[NSURLComponents componentsWithString:url];
    return !parts.user && !parts.password && !parts.port && [parts.host.lowercaseString isEqual:@"extensions"] && [@[@"dora",@"mica",@"searchlight"] containsObject:parts.scheme.lowercaseString ?: @""];
}
NSString *SLBrowserURL(NSString *url) {
    if (!SLIsExtensionsPage(url)) return url;
    NSURLComponents *parts=[NSURLComponents componentsWithString:url]; parts.scheme=@"chrome"; parts.host=@"extensions";
    if (!parts.path.length) parts.path=@"/";
    return parts.string;
}
NSString *SLPublicURL(NSString *url) {
    NSURLComponents *parts=[NSURLComponents componentsWithString:url];
    BOOL manager=[parts.scheme.lowercaseString isEqual:@"chrome"] && [parts.host.lowercaseString isEqual:@"extensions"] && !parts.user && !parts.password && !parts.port;
    if (!manager && !SLIsExtensionsPage(url)) return url;
    parts.scheme=@"dora"; parts.host=@"extensions"; if (!parts.path.length) parts.path=@"/";
    return parts.string;
}
BOOL SLExtensionDownload(NSString *mimeType, NSString *filename) {
    NSString *mime=[[mimeType componentsSeparatedByString:@";"].firstObject stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString;
    return [mime isEqual:@"application/x-chrome-extension"] || [filename.pathExtension.lowercaseString isEqual:@"crx"];
}
BOOL SLTrustedExtensionURL(NSString *url) {
    NSURLComponents *parts=[NSURLComponents componentsWithString:url];
    if (parts.user || parts.password || parts.port) return NO;
    if ([parts.scheme isEqual:@"chrome"] && [parts.host isEqual:@"extensions"]) return YES;
    if (![parts.scheme isEqual:@"chrome-extension"] || parts.host.length!=32) return NO;
    return [parts.host rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnop"] invertedSet]].location==NSNotFound;
}
BOOL SLAllowedNavigation(NSString *url) {
    NSString *scheme = [NSURLComponents componentsWithString:url].scheme.lowercaseString;
    return [scheme isEqual:@"http"] || [scheme isEqual:@"https"] || [url isEqual:@"about:blank"];
}
static NSString *FailRule(NSString *__autoreleasing *errorOut, NSString *message) {
    if (errorOut) *errorOut = message;
    return nil;
}
NSArray<NSDictionary<NSString *, NSString *> *> *SLSearchEngines(void) {
    static NSArray<NSDictionary<NSString *, NSString *> *> *engines;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        engines = @[
            @{@"id": @"duckduckgo", @"name": @"DuckDuckGo", @"url": @"https://duckduckgo.com/?q=%s"},
            @{@"id": @"google", @"name": @"Google", @"url": @"https://www.google.com/search?q=%s"},
            @{@"id": @"kagi", @"name": @"Kagi", @"url": @"https://kagi.com/search?q=%s"},
            @{@"id": @"brave", @"name": @"Brave Search", @"url": @"https://search.brave.com/search?q=%s"},
            @{@"id": @"ecosia", @"name": @"Ecosia", @"url": @"https://www.ecosia.org/search?q=%s"},
            @{@"id": @"startpage", @"name": @"Startpage", @"url": @"https://www.startpage.com/sp/search?query=%s"},
            @{@"id": @"qwant", @"name": @"Qwant", @"url": @"https://www.qwant.com/?q=%s"},
            @{@"id": @"bing", @"name": @"Bing", @"url": @"https://www.bing.com/search?q=%s"}
        ];
    });
    return engines;
}
NSString *SLValidateCustomSearchURL(id value, NSString *__autoreleasing *errorOut) {
    if (errorOut) *errorOut = nil;
    if (![value isKindOfClass:NSString.class]) return FailRule(errorOut, @"Enter a search URL containing %s.");
    NSString *trimmed = [(NSString *)value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) return FailRule(errorOut, @"Enter a search URL containing %s.");
    if (trimmed.length > 2048) return FailRule(errorOut, @"Search URLs must be 2048 characters or fewer.");
    if ([trimmed rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) {
        return FailRule(errorOut, @"Search URLs can’t contain control characters.");
    }
    if ([trimmed rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location != NSNotFound) {
        return FailRule(errorOut, @"Search URLs can’t contain spaces.");
    }
    if (![trimmed containsString:@"%s"]) return FailRule(errorOut, @"Include %s where the search query should go.");
    NSString *lower = trimmed.lowercaseString;
    NSString *schemePrefix = nil;
    if ([lower hasPrefix:@"https://"]) schemePrefix = @"https://";
    else if ([lower hasPrefix:@"http://"]) schemePrefix = @"http://";
    else return FailRule(errorOut, @"Search URLs must start with http:// or https://.");
    NSString *normalized = [schemePrefix stringByAppendingString:[trimmed substringFromIndex:schemePrefix.length]];
    static NSCharacterSet *authorityEnd;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ authorityEnd = [NSCharacterSet characterSetWithCharactersInString:@"/?#"]; });
    NSRange tail = [normalized rangeOfCharacterFromSet:authorityEnd options:0 range:NSMakeRange(schemePrefix.length, normalized.length - schemePrefix.length)];
    NSUInteger authorityLimit = tail.location == NSNotFound ? normalized.length : tail.location;
    NSString *authority = [normalized substringWithRange:NSMakeRange(schemePrefix.length, authorityLimit - schemePrefix.length)];
    if ([authority containsString:@"%s"]) return FailRule(errorOut, @"Put %s in the path or query, not the host name.");
    if ([authority containsString:@"@"]) return FailRule(errorOut, @"Search URLs can’t include a username or password.");
    if ([authority containsString:@"\x5c"] || [authority containsString:@"%"]) return FailRule(errorOut, @"Enter a valid http or https search URL.");
    NSString *sample = [normalized stringByReplacingOccurrencesOfString:@"%s" withString:@"searchlightquery"];
    NSRange search = NSMakeRange(0, sample.length);
    while (search.length) {
        NSRange pct = [sample rangeOfString:@"%" options:0 range:search];
        if (pct.location == NSNotFound) break;
        if (pct.location + 2 >= sample.length) return FailRule(errorOut, @"Enter a valid http or https search URL.");
        unichar h1 = [sample characterAtIndex:pct.location + 1], h2 = [sample characterAtIndex:pct.location + 2];
        BOOL hex1 = (h1 >= '0' && h1 <= '9') || (h1 >= 'a' && h1 <= 'f') || (h1 >= 'A' && h1 <= 'F');
        BOOL hex2 = (h2 >= '0' && h2 <= '9') || (h2 >= 'a' && h2 <= 'f') || (h2 >= 'A' && h2 <= 'F');
        if (!hex1 || !hex2) return FailRule(errorOut, @"Enter a valid http or https search URL.");
        search = NSMakeRange(pct.location + 3, sample.length - (pct.location + 3));
    }
    NSURLComponents *parts = [NSURLComponents componentsWithString:sample];
    if (!parts || !parts.URL || !parts.host.length) return FailRule(errorOut, @"Enter a valid http or https search URL.");
    if (parts.user || parts.password) return FailRule(errorOut, @"Search URLs can’t include a username or password.");
    if (parts.port && (parts.port.integerValue < 1 || parts.port.integerValue > 65535)) {
        return FailRule(errorOut, @"Enter a valid http or https search URL.");
    }
    if (![@[@"http", @"https"] containsObject:parts.scheme.lowercaseString ?: @""]) {
        return FailRule(errorOut, @"Search URLs must start with http:// or https://.");
    }
    return normalized;
}
NSString *SLSanitizeSearchEngine(id engineID, id validCustomURL) {
    if (![engineID isKindOfClass:NSString.class]) return SLDefaultSearchEngineID;
    NSString *candidate = (NSString *)engineID;
    for (NSDictionary<NSString *, NSString *> *engine in SLSearchEngines()) {
        if ([engine[@"id"] isEqual:candidate]) return engine[@"id"];
    }
    if ([candidate isEqual:SLCustomSearchEngineID] && SLValidateCustomSearchURL(validCustomURL, nil).length) {
        return SLCustomSearchEngineID;
    }
    return SLDefaultSearchEngineID;
}
static NSString *SLSearchTemplate(NSString *engineID, NSString *customURL) {
    NSString *validCustom = SLValidateCustomSearchURL(customURL, nil) ?: @"";
    NSString *cleanID = SLSanitizeSearchEngine(engineID, validCustom);
    if ([cleanID isEqual:SLCustomSearchEngineID]) return validCustom;
    for (NSDictionary<NSString *, NSString *> *engine in SLSearchEngines()) {
        if ([engine[@"id"] isEqual:cleanID]) return engine[@"url"];
    }
    return @"https://duckduckgo.com/?q=%s";
}
NSString *SLSearchEngineName(NSString *engineID, NSString *customURL) {
    NSString *validCustom = SLValidateCustomSearchURL(customURL, nil) ?: @"";
    NSString *cleanID = SLSanitizeSearchEngine(engineID, validCustom);
    for (NSDictionary<NSString *, NSString *> *engine in SLSearchEngines()) {
        if ([engine[@"id"] isEqual:cleanID]) return engine[@"name"];
    }
    NSURLComponents *parts = [NSURLComponents componentsWithString:[validCustom stringByReplacingOccurrencesOfString:@"%s" withString:@"query"]];
    NSString *host = parts.host.lowercaseString ?: @"";
    if ([host hasPrefix:@"www."] && host.length > 4) host = [host substringFromIndex:4];
    if (parts.port) {
        NSString *scheme = parts.scheme.lowercaseString;
        NSInteger port = parts.port.integerValue;
        BOOL defaultPort = ([scheme isEqual:@"http"] && port == 80) || ([scheme isEqual:@"https"] && port == 443);
        if (!defaultPort) {
            BOOL bracketed = [host hasPrefix:@"["] && [host hasSuffix:@"]"];
            NSString *formatted = ([host containsString:@":"] && !bracketed) ? [NSString stringWithFormat:@"[%@]", host] : host;
            host = [NSString stringWithFormat:@"%@:%ld", formatted, (long)port];
        }
    }
    return (host.length && host.length <= 32) ? host : @"Custom search";
}
NSString *SLSearchURL(NSString *query, NSString *engineID, NSString *customURL) {
    if (![query isKindOfClass:NSString.class]) return nil;
    NSString *trimmed = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) return nil;
    static NSCharacterSet *unreserved;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        unreserved = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"];
    });
    NSString *encoded = [trimmed stringByAddingPercentEncodingWithAllowedCharacters:unreserved];
    if (!encoded) return nil;
    NSString *expanded = [SLSearchTemplate(engineID, customURL) stringByReplacingOccurrencesOfString:@"%s" withString:encoded];
    return [NSURLComponents componentsWithString:expanded].URL.absoluteString ?: expanded;
}
NSString *SLResolveAddress(NSString *input) {
    return SLResolveAddressWithSearch(input, SLDefaultSearchEngineID, nil, nil);
}
NSString *SLResolveAddressWithSearch(NSString *input, NSString *engineID, NSString *customURL, BOOL *isSearchOut) {
    if (isSearchOut) *isSearchOut = NO;
    if (![input isKindOfClass:NSString.class]) return nil;
    NSString *value = [input stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (SLIsExtensionsPage(SLPublicURL(value))) return SLPublicURL(value);
    if (!value.length || [value isEqual:@"dora://newtab"] || [value isEqual:@"mica://newtab"] || [value isEqual:@"searchlight://newtab"]) return @"";
    if ([value isEqual:@"about:blank"]) return value;
    NSRegularExpression *local = [NSRegularExpression regularExpressionWithPattern:@"^(localhost|[a-zA-Z0-9_-]+|\\[[0-9a-fA-F:]+\\]):[0-9]+(?:[/?#].*)?$" options:0 error:nil];
    BOOL hostPort = [local firstMatchInString:value options:0 range:NSMakeRange(0, value.length)] != nil;
    NSRegularExpression *scheme = [NSRegularExpression regularExpressionWithPattern:@"^[a-zA-Z][a-zA-Z0-9+.-]*:" options:0 error:nil];
    if (!hostPort && [scheme firstMatchInString:value options:0 range:NSMakeRange(0, value.length)]) {
        if (!SLAllowedNavigation(value)) return nil;
        NSURLComponents *parts = [NSURLComponents componentsWithString:value];
        return parts.host.length ? parts.URL.absoluteString : nil;
    }
    BOOL noSpaces = [value rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location == NSNotFound;
    NSString *host = [[value componentsSeparatedByString:@"/"] firstObject];
    BOOL looksLocal = [host isEqual:@"localhost"] || [host hasPrefix:@"localhost:"] || [host hasPrefix:@"127."] || [host hasPrefix:@"0.0.0.0"] || [host hasPrefix:@"[::1]"] || hostPort;
    if (noSpaces && (looksLocal || [host containsString:@"."])) {
        NSString *url = [NSString stringWithFormat:@"%@://%@", looksLocal ? @"http" : @"https", value];
        NSURLComponents *parts = [NSURLComponents componentsWithString:url];
        if (parts.host.length) return parts.URL.absoluteString;
    }
    if (isSearchOut) *isSearchOut = YES;
    return SLSearchURL(value, engineID, customURL);
}
static double ClampedDimension(id value, double fallback, double minimum, double maximum) {
    if (![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID()) return fallback;
    double size=[value doubleValue];
    return std::isfinite(size)?round(MAX(minimum,MIN(maximum,size))):fallback;
}
double SLSidebarWidth(id value) { return ClampedDimension(value,216,160,360); }
double SLDevToolsWidth(id value) { return ClampedDimension(value,420,240,3200); }
double SLDevToolsHeight(id value) { return ClampedDimension(value,340,160,3200); }
double SLDevToolsSplit(double preferred, double available, BOOL sideDock, double *minOut, double *maxOut) {
    double space=std::isfinite(available)?MAX(0,available):0;
    double minPanel=sideDock?240:160, minPage=sideDock?240:160;
    double minimum=MIN(minPanel,floor(space/2));
    double maximum=MAX(minimum,space-minPage);
    if (minOut) *minOut=minimum;
    if (maxOut) *maxOut=maximum;
    double target=std::isfinite(preferred)?preferred:(sideDock?420:340);
    return MIN(space,round(MAX(minimum,MIN(maximum,target))));
}
NSString *SLSanitizePinName(id value) {
    if (![value isKindOfClass:NSString.class]) return nil;
    NSString *joined=[[(NSString *)value componentsSeparatedByCharactersInSet:NSCharacterSet.controlCharacterSet] componentsJoinedByString:@" "];
    NSString *trimmed=[joined stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) return nil;
    if (trimmed.length>100) trimmed=[[trimmed substringToIndex:[trimmed rangeOfComposedCharacterSequenceAtIndex:100].location] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return trimmed.length?trimmed:nil;
}
NSArray<NSString *> *SLReorderPinnedTabIDs(NSArray<NSDictionary *> *tabs, NSString *tabID, NSString *targetFolderID, NSInteger targetIndex) {
    if (!tabID.length) return nil;
    NSDictionary *moving=nil;
    for (NSDictionary *entry in tabs) if ([entry[@"id"] isEqual:tabID]) { moving=entry; break; }
    if (!moving || ![moving[@"pinned"] boolValue]) return nil;
    NSString *sourceFolder=[moving[@"folderID"] isKindOfClass:NSString.class]?moving[@"folderID"]:@"";
    NSString *destFolder=targetFolderID ?: @"";
    BOOL sameFolder=[sourceFolder isEqual:destFolder];
    NSMutableArray<NSDictionary *> *group=[NSMutableArray array];
    for (NSDictionary *entry in tabs) {
        NSString *folder=[entry[@"folderID"] isKindOfClass:NSString.class]?entry[@"folderID"]:@"";
        if ([entry[@"pinned"] boolValue] && [folder isEqual:destFolder]) [group addObject:entry];
    }
    NSInteger insertAt=MAX(0,MIN((NSInteger)group.count,targetIndex));
    if (sameFolder) {
        NSUInteger sourceIndex=[group indexOfObjectIdenticalTo:moving];
        if (sourceIndex==NSNotFound) return nil;
        if ((NSInteger)sourceIndex<insertAt) insertAt--;
        if (insertAt==(NSInteger)sourceIndex) return nil;
    }
    NSMutableArray<NSString *> *remaining=[NSMutableArray array];
    for (NSDictionary *entry in group) if (entry!=moving) [remaining addObject:entry[@"id"]];
    NSMutableArray<NSString *> *ids=[NSMutableArray arrayWithCapacity:tabs.count];
    for (NSDictionary *entry in tabs) if (entry!=moving) [ids addObject:entry[@"id"]];
    NSInteger clamped=MAX(0,MIN((NSInteger)remaining.count,insertAt));
    if (clamped<(NSInteger)remaining.count) {
        NSUInteger anchor=[ids indexOfObject:remaining[(NSUInteger)clamped]];
        [ids insertObject:tabID atIndex:anchor==NSNotFound?ids.count:anchor];
    } else if (remaining.count) {
        NSUInteger anchor=[ids indexOfObject:remaining.lastObject];
        [ids insertObject:tabID atIndex:anchor==NSNotFound?ids.count:anchor+1];
    } else if (!destFolder.length) {
        [ids insertObject:tabID atIndex:0];
    } else {
        NSUInteger insertPos=0;
        for (NSDictionary *entry in tabs) {
            if (entry==moving) continue;
            if ([entry[@"pinned"] boolValue]) {
                NSUInteger pos=[ids indexOfObject:entry[@"id"]];
                if (pos!=NSNotFound) insertPos=pos+1;
            }
        }
        [ids insertObject:tabID atIndex:insertPos];
    }
    return ids;
}
NSString *SLNextTabAfterClose(NSArray<NSString *> *recentIDs, NSArray<NSString *> *eligibleIDs, NSString *closingID) {
    NSSet<NSString *> *eligible=[NSSet setWithArray:eligibleIDs ?: @[]];
    for (NSString *uid in [recentIDs reverseObjectEnumerator]) {
        if (![uid isEqual:closingID] && [eligible containsObject:uid]) return uid;
    }
    for (NSString *uid in eligibleIDs) if (![uid isEqual:closingID]) return uid;
    return nil;
}
static BOOL ValidID(id value) {
    return [value isKindOfClass:NSString.class] && [[NSUUID alloc] initWithUUIDString:value] != nil;
}
NSString *SLValidateExternalLinkPattern(id pattern, id mode, NSString *__autoreleasing *errorOut) {
    if (errorOut) *errorOut = nil;
    if (![mode isKindOfClass:NSString.class] || ![@[@"contains",@"domain",@"prefix"] containsObject:mode]) {
        return FailRule(errorOut, @"Choose Contains, Domain, or Starts with.");
    }
    if (![pattern isKindOfClass:NSString.class]) return FailRule(errorOut, @"Enter a URL pattern.");
    NSString *trimmed = [(NSString *)pattern stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) return FailRule(errorOut, @"Enter a URL pattern.");
    if ([trimmed rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) {
        return FailRule(errorOut, @"Patterns can’t contain control characters.");
    }
    if (trimmed.length > 512) return FailRule(errorOut, @"Patterns must be 512 characters or fewer.");
    if ([trimmed containsString:@"?"] || [trimmed containsString:@"#"]) {
        return FailRule(errorOut, @"Query strings and fragments aren’t matched.");
    }
    if ([trimmed rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location != NSNotFound) {
        return FailRule(errorOut, @"Patterns can’t contain spaces.");
    }
    if ([mode isEqual:@"domain"]) {
        NSString *value = trimmed.lowercaseString;
        if ([value hasPrefix:@"https://"]) value = [value substringFromIndex:8];
        else if ([value hasPrefix:@"http://"]) value = [value substringFromIndex:7];
        while ([value hasSuffix:@"/"]) value = [value substringToIndex:value.length - 1];
        if ([value containsString:@"*"]) return FailRule(errorOut, @"Enter a domain without * (subdomains match automatically).");
        if ([value containsString:@"/"]) return FailRule(errorOut, @"Domain rules only match a host name. Use Contains or Starts with for paths.");
        if ([value containsString:@"@"]) return FailRule(errorOut, @"Domain rules can’t include a username or @.");
        if ([value containsString:@":"]) return FailRule(errorOut, @"Domain rules only match a host name without a scheme or port.");
        if ([value hasSuffix:@"."]) value = [value substringToIndex:value.length - 1];
        static NSCharacterSet *invalidHost;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            invalidHost = [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789.-_"] invertedSet];
        });
        if (!value.length || value.length > 253 || [value hasPrefix:@"."] || [value containsString:@".."] ||
            [value rangeOfCharacterFromSet:invalidHost].location != NSNotFound) {
            return FailRule(errorOut, @"Enter a valid domain like dpgmedia.nl.");
        }
        NSURLComponents *parts = [NSURLComponents componentsWithString:[@"https://" stringByAppendingString:value]];
        if (!parts || parts.user || parts.password || parts.port || parts.path.length || parts.query || parts.fragment ||
            ![parts.host.lowercaseString isEqual:value]) {
            return FailRule(errorOut, @"Enter a valid domain like dpgmedia.nl.");
        }
        return value;
    }
    if ([mode isEqual:@"prefix"]) {
        NSString *lower = trimmed.lowercaseString;
        if ([lower isEqual:@"http://"] || [lower isEqual:@"https://"]) {
            return FailRule(errorOut, @"Enter a domain or path after the scheme.");
        }
        return trimmed;
    }
    return trimmed;
}
NSArray<NSDictionary *> *SLSanitizeExternalLinkRules(id rawRules, NSSet<NSString *> *validSpaceIDs, NSSet<NSString *> *reservedIDs) {
    NSMutableArray<NSDictionary *> *rules = [NSMutableArray array];
    if (![rawRules isKindOfClass:NSArray.class] || !validSpaceIDs.count) return rules;
    NSMutableSet<NSString *> *seen = reservedIDs ? [reservedIDs mutableCopy] : [NSMutableSet set];
    for (id raw in (NSArray *)rawRules) {
        if (rules.count >= SLExternalLinkRuleLimit) break;
        if (![raw isKindOfClass:NSDictionary.class] || !ValidID(raw[@"id"]) || [seen containsObject:raw[@"id"]]) continue;
        NSString *spaceID = raw[@"spaceID"];
        if (![spaceID isKindOfClass:NSString.class] || ![validSpaceIDs containsObject:spaceID]) continue;
        NSString *normalized = SLValidateExternalLinkPattern(raw[@"pattern"], raw[@"mode"], nil);
        if (!normalized.length) continue;
        BOOL enabled = ![raw[@"enabled"] isKindOfClass:NSNumber.class] || [raw[@"enabled"] boolValue];
        [seen addObject:raw[@"id"]];
        [rules addObject:@{@"id": raw[@"id"], @"enabled": @(enabled), @"mode": raw[@"mode"], @"pattern": normalized, @"spaceID": spaceID}];
    }
    return rules;
}
NSString *SLMatchExternalLinkSpaceID(NSArray<NSDictionary *> *rules, NSString *url) {
    if (![rules isKindOfClass:NSArray.class] || !rules.count) return nil;
    NSString *clean = SLExternalWebURL(url);
    if (!clean) return nil;
    NSURLComponents *parts = [NSURLComponents componentsWithString:clean];
    NSString *scheme = parts.scheme.lowercaseString;
    NSString *host = parts.host.lowercaseString;
    if (!scheme.length || !host.length) return nil;
    if ([host hasSuffix:@"."]) host = [host substringToIndex:host.length - 1];
    if (!host.length) return nil;
    BOOL bracketed = [host hasPrefix:@"["] && [host hasSuffix:@"]"];
    NSString *hostPort = ([host containsString:@":"] && !bracketed) ? [NSString stringWithFormat:@"[%@]", host] : host;
    if (parts.port) {
        NSInteger port = parts.port.integerValue;
        BOOL defaultPort = ([scheme isEqual:@"http"] && port == 80) || ([scheme isEqual:@"https"] && port == 443);
        if (!defaultPort) hostPort = [NSString stringWithFormat:@"%@:%ld", hostPort, (long)port];
    }
    NSString *path = parts.percentEncodedPath;
    if (!path.length) path = @"/";
    NSString *hostPath = [hostPort stringByAppendingString:path].lowercaseString;
    NSString *schemeHostPath = nil;
    for (id entry in rules) {
        if (![entry isKindOfClass:NSDictionary.class]) continue;
        if (![entry[@"enabled"] isKindOfClass:NSNumber.class] || ![entry[@"enabled"] boolValue]) continue;
        NSString *spaceID = entry[@"spaceID"];
        NSString *mode = entry[@"mode"];
        if (![spaceID isKindOfClass:NSString.class] || !spaceID.length) continue;
        NSString *normalized = SLValidateExternalLinkPattern(entry[@"pattern"], mode, nil);
        if (!normalized.length) continue;
        NSString *pat = normalized.lowercaseString;
        BOOL matched = NO;
        if ([mode isEqual:@"domain"]) {
            matched = [host isEqual:pat] || [host hasSuffix:[@"." stringByAppendingString:pat]];
        } else if ([mode isEqual:@"prefix"]) {
            if ([pat hasPrefix:@"http://"] || [pat hasPrefix:@"https://"]) {
                if (!schemeHostPath) schemeHostPath = [NSString stringWithFormat:@"%@://%@", scheme, hostPath];
                matched = [schemeHostPath hasPrefix:pat];
            } else {
                matched = [hostPath hasPrefix:pat];
            }
        } else {
            matched = [hostPath containsString:pat];
        }
        if (matched) return spaceID;
    }
    return nil;
}
NSArray<NSDictionary *> *SLMoveExternalLinkRule(NSArray<NSDictionary *> *rules, NSString *ruleID, NSInteger targetIndex) {
    if (![rules isKindOfClass:NSArray.class] || !ruleID.length) return nil;
    NSUInteger sourceIndex = NSNotFound;
    for (NSUInteger i = 0; i < rules.count; i++) {
        if ([rules[i] isKindOfClass:NSDictionary.class] && [rules[i][@"id"] isEqual:ruleID]) { sourceIndex = i; break; }
    }
    if (sourceIndex == NSNotFound) return nil;
    NSInteger insertAt = MAX(0, MIN((NSInteger)rules.count, targetIndex));
    if ((NSInteger)sourceIndex < insertAt) insertAt--;
    if (insertAt == (NSInteger)sourceIndex) return nil;
    NSMutableArray<NSDictionary *> *updated = [rules mutableCopy];
    NSDictionary *moving = updated[sourceIndex];
    [updated removeObjectAtIndex:sourceIndex];
    [updated insertObject:moving atIndex:(NSUInteger)insertAt];
    return updated;
}
NSDictionary *SLDefaultSession(void) {
    NSString *space = SLNewID(), *tab = SLNewID();
    return @{@"version": @1, @"activeSpace": space, @"sidebarVisible": @YES, @"sidebarWidth":@216, @"adblockEnabled": @YES, @"adblockPausedHosts": @[], @"searchEngine": SLDefaultSearchEngineID, @"customSearchURL": @"", @"externalLinkRules": @[], @"devToolsPosition": @"bottom", @"devToolsWidth": @420, @"devToolsHeight": @340,
      @"spaces": @[@{@"id": space, @"name": @"Development", @"activeTab": tab, @"folders":@[],
        @"tabs": @[@{@"id": tab, @"title": @"New tab", @"url": @"", @"pinned": @NO}]}]};
}
NSDictionary *SLReadSession(NSString *path) {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data || data.length > 4 * 1024 * 1024) return SLDefaultSession();
    id state = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![state isKindOfClass:NSDictionary.class] || ![state[@"spaces"] isKindOfClass:NSArray.class]) return SLDefaultSession();
    NSMutableArray *spaces = [NSMutableArray array];
    NSMutableSet *ids = [NSMutableSet set];
    NSMutableSet *spaceIDs = [NSMutableSet set];
    for (id raw in state[@"spaces"]) {
        if (spaces.count >= 24) break;
        if (![raw isKindOfClass:NSDictionary.class] || !ValidID(raw[@"id"]) || [ids containsObject:raw[@"id"]] || ![raw[@"tabs"] isKindOfClass:NSArray.class]) continue;
        [ids addObject:raw[@"id"]];
        [spaceIDs addObject:raw[@"id"]];
        NSMutableArray *folders=[NSMutableArray array]; NSMutableSet *folderIDs=[NSMutableSet set];
        if ([raw[@"folders"] isKindOfClass:NSArray.class]) for (id folder in raw[@"folders"]) {
            if (folders.count>=100) break;
            if (![folder isKindOfClass:NSDictionary.class] || !ValidID(folder[@"id"]) || [ids containsObject:folder[@"id"]] || ![folder[@"name"] isKindOfClass:NSString.class]) continue;
            NSString *name=[folder[@"name"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (!name.length) continue;
            [folderIDs addObject:folder[@"id"]]; [ids addObject:folder[@"id"]];
            [folders addObject:@{@"id":folder[@"id"],@"name":[name substringToIndex:MIN(name.length,48UL)],@"collapsed":@([folder[@"collapsed"] isKindOfClass:NSNumber.class] && [folder[@"collapsed"] boolValue])}];
        }
        NSMutableArray *tabs = [NSMutableArray array];
        NSString *emptyTabID=nil; BOOL activeWasEmpty=NO;
        for (id tab in raw[@"tabs"]) {
            if (tabs.count >= 200) break;
            if (![tab isKindOfClass:NSDictionary.class] || !ValidID(tab[@"id"]) || [ids containsObject:tab[@"id"]]) continue;
            if ([tab[@"incognito"] isKindOfClass:NSNumber.class] && [tab[@"incognito"] boolValue]) continue;
            NSString *url = tab[@"url"];
            if (![url isKindOfClass:NSString.class] || url.length > 32768 || (url.length && !SLIsExtensionsPage(url) && !SLTrustedExtensionURL(url) && !SLAllowedNavigation(url))) continue;
            url=SLPublicURL(url);
            if (!url.length) {
                if ([tab[@"id"] isEqual:raw[@"activeTab"]]) activeWasEmpty=YES;
                if (emptyTabID) continue;
                emptyTabID=tab[@"id"];
            }
            [ids addObject:tab[@"id"]];
            NSString *title = [tab[@"title"] isKindOfClass:NSString.class] ? tab[@"title"] : @"New tab";
            BOOL pinned=url.length && [tab[@"pinned"] isKindOfClass:NSNumber.class] && [tab[@"pinned"] boolValue];
            NSMutableDictionary *clean=[@{@"id": tab[@"id"], @"title": [title substringToIndex:MIN(title.length, 500UL)], @"url": url, @"pinned": @(pinned)} mutableCopy];
            if (pinned) {
                NSString *pinURL=tab[@"pinURL"];
                if (![pinURL isKindOfClass:NSString.class] || !pinURL.length || pinURL.length>32768 || !(SLAllowedNavigation(pinURL) || SLTrustedExtensionURL(pinURL) || SLIsExtensionsPage(pinURL))) pinURL=url;
                NSString *pinTitle=[tab[@"pinTitle"] isKindOfClass:NSString.class]?tab[@"pinTitle"]:title;
                clean[@"pinURL"]=SLPublicURL(pinURL); clean[@"pinTitle"]=[pinTitle substringToIndex:MIN(pinTitle.length,500UL)];
                NSString *pinName=SLSanitizePinName(tab[@"pinName"]);
                if (pinName.length) clean[@"pinName"]=pinName;
                if ([tab[@"folderID"] isKindOfClass:NSString.class] && [folderIDs containsObject:tab[@"folderID"]]) clean[@"folderID"]=tab[@"folderID"];
            }
            [tabs addObject:clean];
        }
        if (!tabs.count) [tabs addObject:@{@"id":SLNewID(), @"title":@"New tab", @"url":@"", @"pinned":@NO}];
        NSString *active = activeWasEmpty?emptyTabID:raw[@"activeTab"];
        if (![[tabs valueForKey:@"id"] containsObject:active ?: @""]) active = tabs[0][@"id"];
        NSString *name = [raw[@"name"] isKindOfClass:NSString.class] ? raw[@"name"] : @"Space";
        [spaces addObject:@{@"id":raw[@"id"], @"name":[name substringToIndex:MIN(name.length, 48UL)], @"tabs":tabs, @"activeTab":active, @"folders":folders}];
    }
    if (!spaces.count) return SLDefaultSession();
    NSString *active = state[@"activeSpace"];
    if (![[spaces valueForKey:@"id"] containsObject:active ?: @""]) active = spaces[0][@"id"];
    BOOL sidebar = ![state[@"sidebarVisible"] isKindOfClass:NSNumber.class] || [state[@"sidebarVisible"] boolValue];
    NSString *position=[@[@"bottom",@"right",@"left",@"window"] containsObject:state[@"devToolsPosition"] ?: @""] ? state[@"devToolsPosition"] : @"bottom";
    BOOL shield=![state[@"adblockEnabled"] isKindOfClass:NSNumber.class] || [state[@"adblockEnabled"] boolValue];
    NSMutableArray *hosts=[NSMutableArray array];
    if ([state[@"adblockPausedHosts"] isKindOfClass:NSArray.class]) for (id host in state[@"adblockPausedHosts"]) {
        if (hosts.count>=1000) break;
        if ([host isKindOfClass:NSString.class] && [host length]<254 && [host length]>0 && [[NSURLComponents componentsWithString:[@"https://" stringByAppendingString:host]].host.lowercaseString isEqual:host]) [hosts addObject:host];
    }
    NSString *customSearchURL = SLValidateCustomSearchURL(state[@"customSearchURL"], nil) ?: @"";
    NSString *searchEngine = SLSanitizeSearchEngine(state[@"searchEngine"], customSearchURL);
    NSArray *externalLinkRules = SLSanitizeExternalLinkRules(state[@"externalLinkRules"], spaceIDs, ids);
    return @{@"version":@1, @"spaces":spaces, @"activeSpace":active, @"sidebarVisible":@(sidebar), @"sidebarWidth":@(SLSidebarWidth(state[@"sidebarWidth"])), @"adblockEnabled":@(shield), @"adblockPausedHosts":hosts, @"searchEngine":searchEngine, @"customSearchURL":customSearchURL, @"externalLinkRules":externalLinkRules, @"devToolsPosition":position, @"devToolsWidth":@(SLDevToolsWidth(state[@"devToolsWidth"])), @"devToolsHeight":@(SLDevToolsHeight(state[@"devToolsHeight"]))};
}
BOOL SLWriteSession(NSDictionary *state, NSString *path, NSError **error) {
    if (![[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]) return NO;
    NSData *data = [NSJSONSerialization dataWithJSONObject:state options:NSJSONWritingPrettyPrinted error:error];
    return data && [data writeToFile:path options:NSDataWritingAtomic error:error];
}
