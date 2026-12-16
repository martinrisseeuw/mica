#import <Foundation/Foundation.h>

// An empty string represents the native start page; nil rejects an unsafe URL.
NSString *SLResolveAddress(NSString *input);
// External app/Launch Services requests accept web URLs only, never internal pages or scripts.
NSString *SLExternalWebURL(NSString *input);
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
