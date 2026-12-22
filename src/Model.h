#import <Foundation/Foundation.h>

static NSString *const SLDefaultSearchEngineID = @"duckduckgo";
static NSString *const SLCustomSearchEngineID = @"custom";
// Ordered built-in search engines, each with "id", "name", and "url" (containing %s).
NSArray<NSDictionary<NSString *, NSString *> *> *SLSearchEngines(void);
// Validates and normalizes a custom http/https search URL template containing %s outside the authority.
NSString *SLValidateCustomSearchURL(id value, NSString *__autoreleasing *errorOut);
// Returns a valid built-in engine ID, "custom" when validCustomURL is valid, or the default engine ID.
NSString *SLSanitizeSearchEngine(id engineID, id validCustomURL);
// Returns the display label for the active search engine (preset name or concise custom host).
NSString *SLSearchEngineName(NSString *engineID, NSString *customURL);
// Builds a search URL for query using the configured engine (falling back to the default).
NSString *SLSearchURL(NSString *query, NSString *engineID, NSString *customURL);
// An empty string represents the native start page; nil rejects an unsafe URL.
NSString *SLResolveAddress(NSString *input);
// Like SLResolveAddress, using the configured search engine and optionally reporting whether input resolved to a search.
NSString *SLResolveAddressWithSearch(NSString *input, NSString *engineID, NSString *customURL, BOOL *isSearchOut);
// External app/Launch Services requests accept web URLs only, never internal pages or scripts.
NSString *SLExternalWebURL(NSString *input);
// Returns YES when both inputs are valid http/https URLs with the same scheme, host, and effective port.
BOOL SLSameWebOrigin(NSString *first, NSString *second);
// Candidate for an explicitly confirmed app handoff, never ordinary navigation.
NSURL *SLExternalAppURL(NSString *input);
BOOL SLAllowedNavigation(NSString *url);
BOOL SLTrustedExtensionURL(NSString *url);
BOOL SLIsExtensionsPage(NSString *url);
NSString *SLBrowserURL(NSString *url);
NSString *SLPublicURL(NSString *url);
BOOL SLExtensionDownload(NSString *mimeType, NSString *filename);
NSString *SLNewID(void);
NSDictionary *SLDefaultSession(void);
NSDictionary *SLReadSession(NSString *path);
BOOL SLWriteSession(NSDictionary *state, NSString *path, NSError **error);
// Shared bounds for persisted sidebar and docked DevTools geometry.
double SLSidebarWidth(id value);
double SLDevToolsWidth(id value);
double SLDevToolsHeight(id value);
double SLDevToolsSplit(double preferred, double available, BOOL sideDock, double *minOut, double *maxOut);
NSString *SLSanitizePinName(id value);
NSArray<NSString *> *SLReorderPinnedTabIDs(NSArray<NSDictionary *> *tabs, NSString *tabID, NSString *targetFolderID, NSInteger targetIndex);
NSString *SLNextTabAfterClose(NSArray<NSString *> *recentIDs, NSArray<NSString *> *eligibleIDs, NSString *closingID);
static const NSUInteger SLExternalLinkRuleLimit = 200;
// Validates and normalizes an external link rule pattern for mode ("contains", "domain", or "prefix").
NSString *SLValidateExternalLinkPattern(id pattern, id mode, NSString *__autoreleasing *errorOut);
// Filters and normalizes external link rules against valid space IDs and optional reserved UUIDs.
NSArray<NSDictionary *> *SLSanitizeExternalLinkRules(id rawRules, NSSet<NSString *> *validSpaceIDs, NSSet<NSString *> *reservedIDs);
// Returns the first enabled matching rule's spaceID for an external http/https URL, or nil.
NSString *SLMatchExternalLinkSpaceID(NSArray<NSDictionary *> *rules, NSString *url);
// Moves ruleID to insertion slot targetIndex (0..rules.count, pre-removal); returns nil if invalid or unchanged.
NSArray<NSDictionary *> *SLMoveExternalLinkRule(NSArray<NSDictionary *> *rules, NSString *ruleID, NSInteger targetIndex);
