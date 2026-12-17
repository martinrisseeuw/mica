#import "SettingsWindow.h"
#import "Model.h"

static NSPasteboardType const SLRulePasteboardType = @"nl.martnr.mica.link-rule-id";
static const CGFloat SLSearchEnginePopupWidth = 176;
static const CGFloat SLModeColumnWidth = 112;
static const CGFloat SLSpaceColumnWidth = 148;
static const CGFloat SLActionButtonSize = 24;
static const CGFloat SLRowHeight = 40;

static NSArray<NSArray<NSString *> *> *SLRuleModes(void) {
    return @[
        @[@"contains", @"Contains", @"e.g. DPG-Media"],
        @[@"domain", @"Domain", @"e.g. dpgmedia.nl"],
        @[@"prefix", @"Starts with", @"e.g. github.com/DPG-Media"]
    ];
}

static NSString *SLPlaceholderForMode(NSString *mode) {
    for (NSArray<NSString *> *entry in SLRuleModes()) {
        if ([entry[0] isEqual:mode]) return entry[2];
    }
    return @"e.g. DPG-Media";
}

static NSString *SLSearchEngineTemplate(NSString *engineID) {
    for (NSDictionary<NSString *, NSString *> *engine in SLSearchEngines()) {
        if ([engine[@"id"] isEqual:engineID]) return engine[@"url"];
    }
    return nil;
}

static void SLPopulateSearchEnginePopup(NSPopUpButton *popup, NSString *selectedID) {
    [popup.menu removeAllItems];
    NSInteger selectedIndex = 0;
    NSArray<NSDictionary<NSString *, NSString *> *> *engines = SLSearchEngines();
    for (NSUInteger i = 0; i < engines.count; i++) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:engines[i][@"name"] action:nil keyEquivalent:@""];
        item.representedObject = engines[i][@"id"];
        [popup.menu addItem:item];
        if ([engines[i][@"id"] isEqual:selectedID]) selectedIndex = (NSInteger)i;
    }
    [popup.menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *custom = [[NSMenuItem alloc] initWithTitle:@"Custom…" action:nil keyEquivalent:@""];
    custom.representedObject = SLCustomSearchEngineID;
    [popup.menu addItem:custom];
    if ([selectedID isEqual:SLCustomSearchEngineID]) selectedIndex = popup.numberOfItems - 1;
    if (popup.numberOfItems) [popup selectItemAtIndex:selectedIndex];
}

static void SLPopulateModePopup(NSPopUpButton *popup, NSString *selectedMode) {
    [popup.menu removeAllItems];
    NSInteger selectedIndex = 0;
    NSArray<NSArray<NSString *> *> *modes = SLRuleModes();
    for (NSUInteger i = 0; i < modes.count; i++) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:modes[i][1] action:nil keyEquivalent:@""];
        item.representedObject = modes[i][0];
        [popup.menu addItem:item];
        if ([modes[i][0] isEqual:selectedMode]) selectedIndex = (NSInteger)i;
    }
    if (popup.numberOfItems) [popup selectItemAtIndex:selectedIndex];
}

static void SLPopulateSpacePopup(NSPopUpButton *popup, NSArray<NSDictionary *> *spaces, NSString *selectedID) {
    [popup.menu removeAllItems];
    NSInteger selectedIndex = -1;
    for (NSUInteger i = 0; i < spaces.count; i++) {
        NSString *name = spaces[i][@"name"] ?: @"Space";
        NSString *uid = spaces[i][@"id"] ?: @"";
        // Build items directly so duplicate space names are never collapsed by NSPopUpButton.
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:name action:nil keyEquivalent:@""];
        item.representedObject = uid;
        [popup.menu addItem:item];
        if (selectedIndex < 0 && [uid isEqual:selectedID]) selectedIndex = (NSInteger)i;
    }
    if (popup.numberOfItems) [popup selectItemAtIndex:selectedIndex >= 0 ? selectedIndex : 0];
}

static NSButton *SLRowIconButton(NSString *symbol, NSString *label, NSString *identifier, id target, SEL action) {
    NSImage *image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:label];
    NSButton *button = [NSButton buttonWithImage:image target:target action:action];
    button.bordered = NO;
    button.bezelStyle = NSBezelStyleRegularSquare;
    button.imagePosition = NSImageOnly;
    button.contentTintColor = NSColor.secondaryLabelColor;
    button.toolTip = label;
    button.accessibilityLabel = label;
    button.identifier = identifier;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [button.widthAnchor constraintEqualToConstant:SLActionButtonSize],
        [button.heightAnchor constraintEqualToConstant:SLActionButtonSize]
    ]];
    return button;
}

@interface SLSettingsContentView : NSView
@end
@implementation SLSettingsContentView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty { [NSColor.windowBackgroundColor setFill]; NSRectFill(dirty); }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; self.needsDisplay = YES; }
@end

@interface SLLinkRuleRowView : NSTableCellView
@property (copy) NSString *ruleID;
@property NSImageView *grip;
@property NSButton *enabledButton;
@property NSPopUpButton *modePopup;
@property NSTextField *patternField;
@property NSPopUpButton *spacePopup;
@property NSButton *moveUpButton;
@property NSButton *moveDownButton;
@property NSButton *deleteButton;
- (instancetype)initWithTarget:(id)target textDelegate:(id<NSTextFieldDelegate>)delegate;
@end

@implementation SLLinkRuleRowView
- (instancetype)initWithTarget:(id)target textDelegate:(id<NSTextFieldDelegate>)delegate {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    self.identifier = @"ruleRow";

    NSImage *gripImage = [[NSImage imageWithSystemSymbolName:@"line.3.horizontal" accessibilityDescription:nil]
        imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:12 weight:NSFontWeightRegular]];
    _grip = [NSImageView imageViewWithImage:gripImage];
    _grip.contentTintColor = NSColor.tertiaryLabelColor;
    _grip.toolTip = @"Drag to reorder";
    _grip.translatesAutoresizingMaskIntoConstraints = NO;

    _enabledButton = [NSButton checkboxWithTitle:@"" target:target action:@selector(toggleRule:)];
    _enabledButton.accessibilityLabel = @"Enable rule";
    _enabledButton.identifier = @"enabled";
    _enabledButton.translatesAutoresizingMaskIntoConstraints = NO;

    _modePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _modePopup.target = target;
    _modePopup.action = @selector(changeRuleMode:);
    _modePopup.controlSize = NSControlSizeRegular;
    _modePopup.accessibilityLabel = @"Match mode";
    _modePopup.identifier = @"mode";
    _modePopup.translatesAutoresizingMaskIntoConstraints = NO;

    _patternField = [[NSTextField alloc] initWithFrame:NSZeroRect];
    _patternField.editable = YES;
    _patternField.selectable = YES;
    _patternField.bezeled = YES;
    _patternField.bezelStyle = NSTextFieldRoundedBezel;
    _patternField.font = [NSFont systemFontOfSize:13];
    _patternField.lineBreakMode = NSLineBreakByTruncatingTail;
    _patternField.usesSingleLineMode = YES;
    _patternField.delegate = delegate;
    _patternField.accessibilityLabel = @"URL pattern";
    _patternField.identifier = @"pattern";
    _patternField.translatesAutoresizingMaskIntoConstraints = NO;
    [_patternField setContentHuggingPriority:200 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_patternField setContentCompressionResistancePriority:250 forOrientation:NSLayoutConstraintOrientationHorizontal];

    _spacePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _spacePopup.target = target;
    _spacePopup.action = @selector(changeRuleSpace:);
    _spacePopup.controlSize = NSControlSizeRegular;
    _spacePopup.accessibilityLabel = @"Target space";
    _spacePopup.identifier = @"space";
    _spacePopup.translatesAutoresizingMaskIntoConstraints = NO;

    _moveUpButton = SLRowIconButton(@"chevron.up", @"Move rule up", @"moveUp", target, @selector(moveRuleUp:));
    _moveDownButton = SLRowIconButton(@"chevron.down", @"Move rule down", @"moveDown", target, @selector(moveRuleDown:));
    _deleteButton = SLRowIconButton(@"trash", @"Remove rule", @"delete", target, @selector(deleteRule:));

    NSBox *divider = [NSBox new];
    divider.boxType = NSBoxSeparator;
    divider.translatesAutoresizingMaskIntoConstraints = NO;

    for (NSView *view in @[_grip, _enabledButton, _modePopup, _patternField, _spacePopup, _moveUpButton, _moveDownButton, _deleteButton, divider]) {
        [self addSubview:view];
    }

    [NSLayoutConstraint activateConstraints:@[
        [divider.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
        [divider.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10],
        [divider.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [divider.heightAnchor constraintEqualToConstant:1],
        [_grip.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
        [_grip.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_grip.widthAnchor constraintEqualToConstant:14],
        [_grip.heightAnchor constraintEqualToConstant:14],

        [_enabledButton.leadingAnchor constraintEqualToAnchor:_grip.trailingAnchor constant:8],
        [_enabledButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_enabledButton.widthAnchor constraintEqualToConstant:18],

        [_modePopup.leadingAnchor constraintEqualToAnchor:_enabledButton.trailingAnchor constant:8],
        [_modePopup.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_modePopup.widthAnchor constraintEqualToConstant:SLModeColumnWidth],

        [_patternField.leadingAnchor constraintEqualToAnchor:_modePopup.trailingAnchor constant:8],
        [_patternField.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],

        [_spacePopup.leadingAnchor constraintEqualToAnchor:_patternField.trailingAnchor constant:8],
        [_spacePopup.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_spacePopup.widthAnchor constraintEqualToConstant:SLSpaceColumnWidth],

        [_moveUpButton.leadingAnchor constraintEqualToAnchor:_spacePopup.trailingAnchor constant:6],
        [_moveUpButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],

        [_moveDownButton.leadingAnchor constraintEqualToAnchor:_moveUpButton.trailingAnchor constant:2],
        [_moveDownButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],

        [_deleteButton.leadingAnchor constraintEqualToAnchor:_moveDownButton.trailingAnchor constant:2],
        [_deleteButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_deleteButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10]
    ]];
    return self;
}
@end

@interface SLSettingsWindow () <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSWindowDelegate>
@property (copy) void (^onChange)(NSArray<NSDictionary *> *rules);
@property (copy) void (^onSearchEngineChange)(NSString *engineID, NSString *customURL);
@property (copy) NSString *searchEngine;
@property (copy) NSString *customSearchURL;
@property BOOL editingCustomSearch;
@property BOOL hasSearchError;
@property NSPopUpButton *searchEnginePopup;
@property NSTextField *searchTemplateLabel;
@property NSTextField *customSearchField;
@property NSButton *saveCustomSearchButton;
@property NSTextField *searchErrorLabel;
@property NSLayoutConstraint *sectionDividerTop;
@property (copy) NSArray<NSDictionary *> *spaces;
@property (copy) NSString *activeSpaceID;
@property (strong) NSMutableArray<NSDictionary *> *rules;
@property NSPopUpButton *addMode;
@property NSTextField *addPattern;
@property NSPopUpButton *addSpace;
@property NSButton *addButton;
@property NSTextField *errorLabel;
@property NSScrollView *scrollView;
@property NSTableView *tableView;
@property NSStackView *emptyState;
@property NSTextField *summaryLabel;
@property BOOL suppressCommit;
@property BOOL lastCommitValid;
@property BOOL hasSelectedAddSpace;
@end

@implementation SLSettingsWindow
- (instancetype)initWithAutosaveEnabled:(BOOL)autosave
                               onChange:(void (^)(NSArray<NSDictionary *> *))onChange
                   onSearchEngineChange:(void (^)(NSString *, NSString *))onSearchEngineChange {
    NSWindowStyleMask mask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 700, 560) styleMask:mask backing:NSBackingStoreBuffered defer:NO];
    if (!(self = [super initWithWindow:window])) return nil;
    _onChange = [onChange copy];
    _onSearchEngineChange = [onSearchEngineChange copy];
    _searchEngine = SLDefaultSearchEngineID;
    _customSearchURL = @"";
    _spaces = @[];
    _rules = [NSMutableArray array];
    _lastCommitValid = YES;

    window.title = @"Settings";
    window.identifier = @"settingsWindow";
    window.minSize = NSMakeSize(620, 440);
    window.releasedWhenClosed = NO;
    window.delegate = self;
    [window center];
    if (autosave) [window setFrameAutosaveName:@"SettingsWindow"];

    SLSettingsContentView *content = [[SLSettingsContentView alloc] initWithFrame:window.contentView.bounds];
    content.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    window.contentView = content;

    NSTextField *searchTitle = [NSTextField labelWithString:@"Search Engine"];
    searchTitle.font = [NSFont systemFontOfSize:18 weight:NSFontWeightSemibold];
    searchTitle.textColor = NSColor.labelColor;
    searchTitle.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *searchSubtitle = [NSTextField wrappingLabelWithString:@"Choose the search engine used for searches from the new tab page, address bar, and context menu."];
    searchSubtitle.font = [NSFont systemFontOfSize:12];
    searchSubtitle.textColor = NSColor.secondaryLabelColor;
    searchSubtitle.translatesAutoresizingMaskIntoConstraints = NO;

    _searchEnginePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _searchEnginePopup.target = self;
    _searchEnginePopup.action = @selector(changeSearchEngine:);
    _searchEnginePopup.accessibilityLabel = @"Search engine";
    _searchEnginePopup.identifier = @"searchEngine";
    _searchEnginePopup.translatesAutoresizingMaskIntoConstraints = NO;
    SLPopulateSearchEnginePopup(_searchEnginePopup, _searchEngine);

    _searchTemplateLabel = [NSTextField labelWithString:@""];
    _searchTemplateLabel.font = [NSFont systemFontOfSize:12];
    _searchTemplateLabel.textColor = NSColor.tertiaryLabelColor;
    _searchTemplateLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    _searchTemplateLabel.identifier = @"searchTemplate";
    _searchTemplateLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [_searchTemplateLabel setContentCompressionResistancePriority:250 forOrientation:NSLayoutConstraintOrientationHorizontal];

    _customSearchField = [[NSTextField alloc] initWithFrame:NSZeroRect];
    _customSearchField.bezelStyle = NSTextFieldRoundedBezel;
    _customSearchField.font = [NSFont systemFontOfSize:13];
    _customSearchField.usesSingleLineMode = YES;
    _customSearchField.cell.scrollable = YES;
    _customSearchField.lineBreakMode = NSLineBreakByTruncatingTail;
    _customSearchField.placeholderString = @"https://example.com/search?q=%s";
    _customSearchField.delegate = self;
    _customSearchField.accessibilityLabel = @"Custom search URL";
    _customSearchField.identifier = @"customSearchURL";
    _customSearchField.translatesAutoresizingMaskIntoConstraints = NO;
    [_customSearchField setContentHuggingPriority:200 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_customSearchField setContentCompressionResistancePriority:250 forOrientation:NSLayoutConstraintOrientationHorizontal];

    _saveCustomSearchButton = [NSButton buttonWithTitle:@"Save" target:self action:@selector(saveCustomSearch:)];
    _saveCustomSearchButton.bezelStyle = NSBezelStyleRounded;
    _saveCustomSearchButton.identifier = @"saveCustomSearch";
    _saveCustomSearchButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_saveCustomSearchButton setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    _searchErrorLabel = [NSTextField labelWithString:@""];
    _searchErrorLabel.font = [NSFont systemFontOfSize:11];
    _searchErrorLabel.textColor = NSColor.secondaryLabelColor;
    _searchErrorLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _searchErrorLabel.identifier = @"searchError";
    _searchErrorLabel.translatesAutoresizingMaskIntoConstraints = NO;

    NSBox *sectionDivider = [NSBox new];
    sectionDivider.boxType = NSBoxSeparator;
    sectionDivider.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *title = [NSTextField labelWithString:@"Link Rules"];
    title.font = [NSFont systemFontOfSize:18 weight:NSFontWeightSemibold];
    title.textColor = NSColor.labelColor;
    title.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *subtitle = [NSTextField wrappingLabelWithString:@"Open links from other apps in a specific space. Rules are checked top to bottom against host and path (ignoring query strings and fragments). Unmatched links open in the active space."];
    subtitle.font = [NSFont systemFontOfSize:12];
    subtitle.textColor = NSColor.secondaryLabelColor;
    subtitle.translatesAutoresizingMaskIntoConstraints = NO;

    _addMode = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _addMode.target = self;
    _addMode.action = @selector(addModeChanged:);
    _addMode.accessibilityLabel = @"New rule match mode";
    _addMode.identifier = @"addMode";
    _addMode.translatesAutoresizingMaskIntoConstraints = NO;
    SLPopulateModePopup(_addMode, @"contains");

    _addPattern = [[NSTextField alloc] initWithFrame:NSZeroRect];
    _addPattern.bezelStyle = NSTextFieldRoundedBezel;
    _addPattern.font = [NSFont systemFontOfSize:13];
    _addPattern.usesSingleLineMode = YES;
    _addPattern.placeholderString = SLPlaceholderForMode(@"contains");
    _addPattern.delegate = self;
    _addPattern.accessibilityLabel = @"New rule URL pattern";
    _addPattern.identifier = @"addPattern";
    _addPattern.translatesAutoresizingMaskIntoConstraints = NO;
    [_addPattern setContentHuggingPriority:200 forOrientation:NSLayoutConstraintOrientationHorizontal];
    [_addPattern setContentCompressionResistancePriority:250 forOrientation:NSLayoutConstraintOrientationHorizontal];

    _addSpace = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    _addSpace.target = self;
    _addSpace.action = @selector(addSpaceChanged:);
    _addSpace.accessibilityLabel = @"New rule target space";
    _addSpace.identifier = @"addSpace";
    _addSpace.translatesAutoresizingMaskIntoConstraints = NO;

    _addButton = [NSButton buttonWithTitle:@"Add Rule" target:self action:@selector(addRule:)];
    _addButton.bezelStyle = NSBezelStyleRounded;
    _addButton.identifier = @"addRule";
    _addButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_addButton setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];

    _errorLabel = [NSTextField labelWithString:@""];
    _errorLabel.font = [NSFont systemFontOfSize:11];
    _errorLabel.textColor = NSColor.systemRedColor;
    _errorLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _errorLabel.identifier = @"rulesError";
    _errorLabel.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *matchHeader = [self columnHeader:@"Match"];
    NSTextField *patternHeader = [self columnHeader:@"Pattern"];
    NSTextField *spaceHeader = [self columnHeader:@"Space"];

    _tableView = [[NSTableView alloc] initWithFrame:NSZeroRect];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.headerView = nil;
    _tableView.rowHeight = SLRowHeight;
    _tableView.intercellSpacing = NSMakeSize(0, 0);
    _tableView.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone;
    _tableView.gridStyleMask = NSTableViewGridNone;
    _tableView.usesAlternatingRowBackgroundColors = NO;
    _tableView.style = NSTableViewStylePlain;
    _tableView.allowsColumnReordering = NO;
    _tableView.allowsColumnResizing = NO;
    _tableView.columnAutoresizingStyle = NSTableViewFirstColumnOnlyAutoresizingStyle;
    _tableView.verticalMotionCanBeginDrag = YES;
    _tableView.identifier = @"rulesTable";
    _tableView.accessibilityLabel = @"External link rules";
    [_tableView registerForDraggedTypes:@[SLRulePasteboardType]];
    [_tableView setDraggingSourceOperationMask:NSDragOperationMove forLocal:YES];
    [_tableView setDraggingSourceOperationMask:NSDragOperationNone forLocal:NO];
    NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:@"rule"];
    column.resizingMask = NSTableColumnAutoresizingMask;
    column.minWidth = 540;
    column.width = 650;
    [_tableView addTableColumn:column];

    _scrollView = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    _scrollView.documentView = _tableView;
    _scrollView.hasVerticalScroller = YES;
    _scrollView.autohidesScrollers = YES;
    _scrollView.borderType = NSBezelBorder;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *emptyTitle = [NSTextField labelWithString:@"No link rules yet"];
    emptyTitle.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    emptyTitle.textColor = NSColor.secondaryLabelColor;
    NSTextField *emptyBody = [NSTextField labelWithString:@"Add a rule above, or drag rows to change their priority."];
    emptyBody.font = [NSFont systemFontOfSize:12];
    emptyBody.textColor = NSColor.tertiaryLabelColor;
    _emptyState = [NSStackView stackViewWithViews:@[emptyTitle, emptyBody]];
    _emptyState.orientation = NSUserInterfaceLayoutOrientationVertical;
    _emptyState.alignment = NSLayoutAttributeCenterX;
    _emptyState.spacing = 4;
    _emptyState.identifier = @"emptyState";
    _emptyState.translatesAutoresizingMaskIntoConstraints = NO;

    _summaryLabel = [NSTextField labelWithString:@""];
    _summaryLabel.font = [NSFont systemFontOfSize:11];
    _summaryLabel.textColor = NSColor.secondaryLabelColor;
    _summaryLabel.identifier = @"rulesSummary";
    _summaryLabel.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *autosaveNote = [NSTextField labelWithString:@"Changes apply immediately."];
    autosaveNote.font = [NSFont systemFontOfSize:11];
    autosaveNote.textColor = NSColor.tertiaryLabelColor;
    autosaveNote.translatesAutoresizingMaskIntoConstraints = NO;

    for (NSView *view in @[searchTitle, searchSubtitle, _searchEnginePopup, _searchTemplateLabel, _customSearchField, _saveCustomSearchButton, _searchErrorLabel, sectionDivider, title, subtitle, _addMode, _addPattern, _addSpace, _addButton, _errorLabel, matchHeader, patternHeader, spaceHeader, _scrollView, _emptyState, _summaryLabel, autosaveNote]) {
        [content addSubview:view];
    }

    const CGFloat margin = 24;
    const CGFloat actionsWidth = SLActionButtonSize * 3 + 4 + 10;
    _sectionDividerTop = [sectionDivider.topAnchor constraintEqualToAnchor:_searchEnginePopup.bottomAnchor constant:20];
    [NSLayoutConstraint activateConstraints:@[
        [searchTitle.topAnchor constraintEqualToAnchor:content.topAnchor constant:20],
        [searchTitle.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [searchTitle.trailingAnchor constraintLessThanOrEqualToAnchor:content.trailingAnchor constant:-margin],

        [searchSubtitle.topAnchor constraintEqualToAnchor:searchTitle.bottomAnchor constant:6],
        [searchSubtitle.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [searchSubtitle.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],

        [_searchEnginePopup.topAnchor constraintEqualToAnchor:searchSubtitle.bottomAnchor constant:12],
        [_searchEnginePopup.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [_searchEnginePopup.widthAnchor constraintEqualToConstant:SLSearchEnginePopupWidth],

        [_searchTemplateLabel.leadingAnchor constraintEqualToAnchor:_searchEnginePopup.trailingAnchor constant:12],
        [_searchTemplateLabel.trailingAnchor constraintLessThanOrEqualToAnchor:content.trailingAnchor constant:-margin],
        [_searchTemplateLabel.centerYAnchor constraintEqualToAnchor:_searchEnginePopup.centerYAnchor],

        [_customSearchField.leadingAnchor constraintEqualToAnchor:_searchEnginePopup.trailingAnchor constant:8],
        [_customSearchField.centerYAnchor constraintEqualToAnchor:_searchEnginePopup.centerYAnchor],

        [_saveCustomSearchButton.leadingAnchor constraintEqualToAnchor:_customSearchField.trailingAnchor constant:8],
        [_saveCustomSearchButton.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],
        [_saveCustomSearchButton.centerYAnchor constraintEqualToAnchor:_searchEnginePopup.centerYAnchor],
        [_saveCustomSearchButton.widthAnchor constraintGreaterThanOrEqualToConstant:64],

        [_searchErrorLabel.topAnchor constraintEqualToAnchor:_searchEnginePopup.bottomAnchor constant:6],
        [_searchErrorLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [_searchErrorLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],
        [_searchErrorLabel.heightAnchor constraintEqualToConstant:16],

        _sectionDividerTop,
        [sectionDivider.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [sectionDivider.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],
        [sectionDivider.heightAnchor constraintEqualToConstant:1],

        [title.topAnchor constraintEqualToAnchor:sectionDivider.bottomAnchor constant:18],
        [title.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [title.trailingAnchor constraintLessThanOrEqualToAnchor:content.trailingAnchor constant:-margin],

        [subtitle.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:6],
        [subtitle.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [subtitle.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],

        [_addMode.topAnchor constraintEqualToAnchor:subtitle.bottomAnchor constant:16],
        [_addMode.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [_addMode.widthAnchor constraintEqualToConstant:SLModeColumnWidth],

        [_addPattern.leadingAnchor constraintEqualToAnchor:_addMode.trailingAnchor constant:8],
        [_addPattern.centerYAnchor constraintEqualToAnchor:_addMode.centerYAnchor],

        [_addSpace.leadingAnchor constraintEqualToAnchor:_addPattern.trailingAnchor constant:8],
        [_addSpace.centerYAnchor constraintEqualToAnchor:_addMode.centerYAnchor],
        [_addSpace.widthAnchor constraintEqualToConstant:SLSpaceColumnWidth],

        [_addButton.leadingAnchor constraintEqualToAnchor:_addSpace.trailingAnchor constant:8],
        [_addButton.centerYAnchor constraintEqualToAnchor:_addMode.centerYAnchor],
        [_addButton.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],
        [_addButton.widthAnchor constraintGreaterThanOrEqualToConstant:80],

        [_errorLabel.topAnchor constraintEqualToAnchor:_addMode.bottomAnchor constant:6],
        [_errorLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [_errorLabel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],
        [_errorLabel.heightAnchor constraintEqualToConstant:16],

        [matchHeader.topAnchor constraintEqualToAnchor:_errorLabel.bottomAnchor constant:10],
        [matchHeader.leadingAnchor constraintEqualToAnchor:_scrollView.leadingAnchor constant:59],
        [patternHeader.centerYAnchor constraintEqualToAnchor:matchHeader.centerYAnchor],
        [patternHeader.leadingAnchor constraintEqualToAnchor:matchHeader.leadingAnchor constant:SLModeColumnWidth + 8],
        [spaceHeader.centerYAnchor constraintEqualToAnchor:matchHeader.centerYAnchor],
        [spaceHeader.leadingAnchor constraintEqualToAnchor:_scrollView.trailingAnchor constant:-(actionsWidth + 6 + SLSpaceColumnWidth) + 1],

        [_scrollView.topAnchor constraintEqualToAnchor:matchHeader.bottomAnchor constant:4],
        [_scrollView.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [_scrollView.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin],

        [_emptyState.centerXAnchor constraintEqualToAnchor:_scrollView.centerXAnchor],
        [_emptyState.centerYAnchor constraintEqualToAnchor:_scrollView.centerYAnchor],
        [_emptyState.leadingAnchor constraintGreaterThanOrEqualToAnchor:_scrollView.leadingAnchor constant:20],
        [_emptyState.trailingAnchor constraintLessThanOrEqualToAnchor:_scrollView.trailingAnchor constant:-20],

        [_summaryLabel.topAnchor constraintEqualToAnchor:_scrollView.bottomAnchor constant:10],
        [_summaryLabel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:margin],
        [_summaryLabel.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-16],

        [autosaveNote.centerYAnchor constraintEqualToAnchor:_summaryLabel.centerYAnchor],
        [autosaveNote.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-margin]
    ]];

    [self refreshSearchUI];
    [self refreshChrome];
    return self;
}

- (NSTextField *)columnHeader:(NSString *)text {
    NSTextField *label = [NSTextField labelWithString:text];
    label.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    label.textColor = NSColor.secondaryLabelColor;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}

- (void)showWindow:(id)sender {
    BOOL wasVisible = self.window.visible;
    [super showWindow:sender];
    [_tableView sizeLastColumnToFit];
    if (!wasVisible) [self.window makeFirstResponder:nil];
}

- (void)windowDidResize:(NSNotification *)notification {
    [_tableView sizeLastColumnToFit];
}

- (void)windowWillClose:(NSNotification *)notification {
    [self commitEdits];
}

- (void)updateSpaces:(NSArray<NSDictionary *> *)spaces
       activeSpaceID:(NSString *)activeSpaceID
               rules:(NSArray<NSDictionary *> *)rules
        searchEngine:(NSString *)searchEngine
     customSearchURL:(NSString *)customSearchURL {
    NSString *nextCustom = SLValidateCustomSearchURL(customSearchURL, nil) ?: @"";
    NSString *nextEngine = SLSanitizeSearchEngine(searchEngine, nextCustom);
    BOOL searchChanged = ![_searchEngine isEqual:nextEngine] || ![_customSearchURL isEqual:nextCustom];
    if (searchChanged) {
        _searchEngine = [nextEngine copy];
        _customSearchURL = [nextCustom copy];
        NSResponder *responder = self.window.firstResponder;
        BOOL editingField = [responder isKindOfClass:NSTextView.class] && (id)((NSTextView *)responder).delegate == (id)_customSearchField;
        if (!editingField) {
            _editingCustomSearch = [_searchEngine isEqual:SLCustomSearchEngineID];
            _customSearchField.stringValue = _customSearchURL;
            SLPopulateSearchEnginePopup(_searchEnginePopup, _searchEngine);
            [self setSearchError:nil];
        } else {
            [self refreshSearchUI];
        }
    }
    NSArray<NSDictionary *> *nextSpaces = spaces ?: @[];
    NSArray<NSDictionary *> *nextRules = rules ?: @[];
    BOOL spacesChanged = ![_spaces isEqual:nextSpaces];
    BOOL rulesChanged = ![_rules isEqual:nextRules];
    _activeSpaceID = [activeSpaceID copy];
    if (spacesChanged) {
        NSString *previousID = _hasSelectedAddSpace ? _addSpace.selectedItem.representedObject : nil;
        _spaces = [nextSpaces copy];
        NSString *preferred = previousID;
        BOOL stillExists = NO;
        for (NSDictionary *space in _spaces) if ([space[@"id"] isEqual:preferred]) { stillExists = YES; break; }
        if (!stillExists) { preferred = _activeSpaceID; _hasSelectedAddSpace = NO; }
        SLPopulateSpacePopup(_addSpace, _spaces, preferred);
    } else if (!_hasSelectedAddSpace && _activeSpaceID.length) {
        for (NSInteger i = 0; i < _addSpace.numberOfItems; i++) {
            if ([[_addSpace itemAtIndex:i].representedObject isEqual:_activeSpaceID]) { [_addSpace selectItemAtIndex:i]; break; }
        }
    }
    if (rulesChanged) _rules = [nextRules mutableCopy];
    if (spacesChanged || rulesChanged) [self reloadTable];
    else [self refreshChrome];
}

- (void)reloadTable {
    BOOL previous = _suppressCommit;
    _suppressCommit = YES;
    NSResponder *responder = self.window.firstResponder;
    if ([responder isKindOfClass:NSTextView.class] &&
        (id)((NSTextView *)responder).delegate != (id)_addPattern &&
        (id)((NSTextView *)responder).delegate != (id)_customSearchField) {
        [self.window makeFirstResponder:nil];
    }
    [_tableView reloadData];
    [_tableView sizeLastColumnToFit];
    _suppressCommit = previous;
    [self refreshChrome];
}

- (void)refreshChrome {
    BOOL hasSpaces = _spaces.count > 0;
    BOOL atLimit = _rules.count >= SLExternalLinkRuleLimit;
    _addMode.enabled = hasSpaces && !atLimit;
    _addPattern.enabled = hasSpaces && !atLimit;
    _addSpace.enabled = hasSpaces && !atLimit;
    _addButton.enabled = hasSpaces && !atLimit;
    _emptyState.hidden = _rules.count > 0;
    if (atLimit) {
        _summaryLabel.stringValue = [NSString stringWithFormat:@"%lu of %lu rules (limit reached)", (unsigned long)_rules.count, (unsigned long)SLExternalLinkRuleLimit];
    } else if (_rules.count == 0) {
        _summaryLabel.stringValue = [NSString stringWithFormat:@"0 rules · Up to %lu rules", (unsigned long)SLExternalLinkRuleLimit];
    } else {
        NSUInteger enabled = 0;
        for (NSDictionary *rule in _rules) if ([rule[@"enabled"] boolValue]) enabled++;
        _summaryLabel.stringValue = [NSString stringWithFormat:@"%lu %@ (%lu enabled) · First enabled match wins", (unsigned long)_rules.count, _rules.count == 1 ? @"rule" : @"rules", (unsigned long)enabled];
    }
}

- (void)refreshSearchUI {
    BOOL showCustom = _editingCustomSearch;
    _searchTemplateLabel.hidden = showCustom;
    _customSearchField.hidden = !showCustom;
    _saveCustomSearchButton.hidden = !showCustom;
    _searchErrorLabel.hidden = !showCustom;
    _sectionDividerTop.constant = showCustom ? 40 : 20;
    if (showCustom) {
        NSString *draft = [_customSearchField.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        BOOL alreadySaved = [_searchEngine isEqual:SLCustomSearchEngineID] && [draft isEqual:_customSearchURL];
        _saveCustomSearchButton.enabled = !alreadySaved;
        if (!_hasSearchError) {
            _searchErrorLabel.textColor = NSColor.secondaryLabelColor;
            _searchErrorLabel.stringValue = @"Use %s where the search query goes.";
        }
    } else {
        _searchTemplateLabel.stringValue = SLSearchEngineTemplate(_searchEngine) ?: @"";
        _hasSearchError = NO;
        _searchErrorLabel.stringValue = @"";
    }
}

- (void)setSearchError:(NSString *)message {
    if (message.length) {
        _hasSearchError = YES;
        _searchErrorLabel.textColor = NSColor.systemRedColor;
        _searchErrorLabel.stringValue = message;
    } else {
        _hasSearchError = NO;
        [self refreshSearchUI];
    }
}

- (void)emitSearchEngineChange {
    [self refreshSearchUI];
    if (_onSearchEngineChange) _onSearchEngineChange([_searchEngine copy], [_customSearchURL copy]);
}

- (void)endCustomSearchEditing {
    BOOL previous = _suppressCommit;
    _suppressCommit = YES;
    NSResponder *responder = self.window.firstResponder;
    if ([responder isKindOfClass:NSTextView.class] && (id)((NSTextView *)responder).delegate == (id)_customSearchField) {
        [self.window makeFirstResponder:nil];
    }
    _suppressCommit = previous;
}

- (void)restoreSavedSearchUI {
    _customSearchField.stringValue = _customSearchURL ?: @"";
    _editingCustomSearch = [_searchEngine isEqual:SLCustomSearchEngineID];
    SLPopulateSearchEnginePopup(_searchEnginePopup, _searchEngine);
    [self setSearchError:nil];
    [self refreshSearchUI];
}

- (BOOL)applyCustomSearchURL:(BOOL)interactive {
    NSString *error = nil;
    NSString *normalized = SLValidateCustomSearchURL(_customSearchField.stringValue, &error);
    if (!normalized) {
        if (interactive) {
            [self setSearchError:error];
            [self.window makeFirstResponder:_customSearchField];
            NSBeep();
        } else {
            NSString *trimmed = [_customSearchField.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (trimmed.length || [_searchEngine isEqual:SLCustomSearchEngineID]) [self setSearchError:error];
            else [self setSearchError:nil];
        }
        return NO;
    }
    if (interactive) [self endCustomSearchEditing];
    _customSearchField.stringValue = normalized;
    BOOL changed = ![_searchEngine isEqual:SLCustomSearchEngineID] || ![_customSearchURL isEqual:normalized];
    _searchEngine = SLCustomSearchEngineID;
    _customSearchURL = [normalized copy];
    _editingCustomSearch = YES;
    [self setSearchError:nil];
    [self refreshSearchUI];
    if (changed) [self emitSearchEngineChange];
    return YES;
}

- (void)changeSearchEngine:(NSPopUpButton *)sender {
    NSString *selected = sender.selectedItem.representedObject ?: SLDefaultSearchEngineID;
    if ([selected isEqual:SLCustomSearchEngineID]) {
        _editingCustomSearch = YES;
        if (![_searchEngine isEqual:SLCustomSearchEngineID]) {
            _customSearchField.stringValue = _customSearchURL ?: @"";
        }
        [self setSearchError:nil];
        [self refreshSearchUI];
        if (_customSearchURL.length) {
            if (![_searchEngine isEqual:SLCustomSearchEngineID]) {
                _searchEngine = SLCustomSearchEngineID;
                [self emitSearchEngineChange];
            }
        } else {
            [self.window makeFirstResponder:_customSearchField];
        }
        return;
    }
    [self endCustomSearchEditing];
    _editingCustomSearch = NO;
    _customSearchField.stringValue = _customSearchURL ?: @"";
    BOOL changed = ![_searchEngine isEqual:selected];
    _searchEngine = [selected copy];
    [self setSearchError:nil];
    [self refreshSearchUI];
    if (changed) [self emitSearchEngineChange];
}

- (void)saveCustomSearch:(id)sender {
    [self applyCustomSearchURL:YES];
}

- (void)emitChange {
    [self refreshChrome];
    if (_onChange) _onChange([_rules copy]);
}

- (void)setError:(NSString *)message {
    _errorLabel.stringValue = message ?: @"";
}

- (BOOL)commitRuleEdits {
    _lastCommitValid = YES;
    NSResponder *responder = self.window.firstResponder;
    if ([responder isKindOfClass:NSTextView.class]) {
        NSTextView *editor = (NSTextView *)responder;
        if ((id)editor.delegate != (id)_addPattern && (id)editor.delegate != (id)_customSearchField) {
            [self.window makeFirstResponder:nil];
        }
    }
    return _lastCommitValid;
}

- (BOOL)commitEdits {
    BOOL rulesValid = [self commitRuleEdits];
    BOOL searchValid = YES;
    if (_editingCustomSearch) {
        searchValid = [self applyCustomSearchURL:NO];
        if (!searchValid) [self restoreSavedSearchUI];
    }
    [self endCustomSearchEditing];
    return rulesValid && searchValid;
}

- (void)addModeChanged:(id)sender {
    NSString *mode = _addMode.selectedItem.representedObject ?: @"contains";
    _addPattern.placeholderString = SLPlaceholderForMode(mode);
    [self setError:nil];
}

- (void)addSpaceChanged:(id)sender {
    _hasSelectedAddSpace = YES;
}

- (void)addRule:(id)sender {
    if (![self commitRuleEdits]) return;
    if (_rules.count >= SLExternalLinkRuleLimit) {
        [self setError:[NSString stringWithFormat:@"You can save up to %lu link rules.", (unsigned long)SLExternalLinkRuleLimit]];
        NSBeep();
        return;
    }
    NSString *mode = _addMode.selectedItem.representedObject ?: @"contains";
    NSString *spaceID = _addSpace.selectedItem.representedObject;
    if (!spaceID.length) return;
    NSString *error = nil;
    NSString *normalized = SLValidateExternalLinkPattern(_addPattern.stringValue, mode, &error);
    if (!normalized) {
        [self setError:error];
        [self.window makeFirstResponder:_addPattern];
        NSBeep();
        return;
    }
    NSDictionary *rule = @{@"id": SLNewID(), @"enabled": @YES, @"mode": mode, @"pattern": normalized, @"spaceID": spaceID};
    [_rules addObject:rule];
    _addPattern.stringValue = @"";
    [self setError:nil];
    [self reloadTable];
    [_tableView scrollRowToVisible:(NSInteger)_rules.count - 1];
    [self emitChange];
    [self.window makeFirstResponder:_addPattern];
}

- (NSInteger)rowForControl:(id)sender {
    if (![sender isKindOfClass:NSView.class]) return -1;
    NSInteger row = [_tableView rowForView:(NSView *)sender];
    return (row >= 0 && (NSUInteger)row < _rules.count) ? row : -1;
}

- (void)applyVisualEnabled:(BOOL)enabled toRow:(SLLinkRuleRowView *)rowView {
    CGFloat alpha = enabled ? 1.0 : 0.55;
    rowView.modePopup.alphaValue = alpha;
    rowView.patternField.alphaValue = alpha;
    rowView.spacePopup.alphaValue = alpha;
}

- (void)toggleRule:(NSButton *)sender {
    NSInteger row = [self rowForControl:sender];
    if (row < 0) return;
    if (![self commitRuleEdits]) {
        sender.state = sender.state == NSControlStateValueOn ? NSControlStateValueOff : NSControlStateValueOn;
        return;
    }
    row = [self rowForControl:sender];
    if (row < 0) return;
    NSMutableDictionary *rule = [_rules[(NSUInteger)row] mutableCopy];
    BOOL enabled = sender.state == NSControlStateValueOn;
    rule[@"enabled"] = @(enabled);
    _rules[(NSUInteger)row] = [rule copy];
    if ([sender.superview isKindOfClass:SLLinkRuleRowView.class]) [self applyVisualEnabled:enabled toRow:(SLLinkRuleRowView *)sender.superview];
    [self setError:nil];
    [self emitChange];
}

- (void)changeRuleMode:(NSPopUpButton *)sender {
    NSInteger row = [self rowForControl:sender];
    if (row < 0) return;
    NSString *previousMode = _rules[(NSUInteger)row][@"mode"];
    if (![self commitRuleEdits]) {
        SLPopulateModePopup(sender, previousMode);
        return;
    }
    row = [self rowForControl:sender];
    if (row < 0) return;
    NSDictionary *existing = _rules[(NSUInteger)row];
    NSString *newMode = sender.selectedItem.representedObject ?: @"contains";
    if ([newMode isEqual:existing[@"mode"]]) return;
    NSString *error = nil;
    NSString *normalized = SLValidateExternalLinkPattern(existing[@"pattern"], newMode, &error);
    if (!normalized) {
        SLPopulateModePopup(sender, existing[@"mode"]);
        [self setError:error];
        NSBeep();
        return;
    }
    NSMutableDictionary *updated = [existing mutableCopy];
    updated[@"mode"] = newMode;
    updated[@"pattern"] = normalized;
    _rules[(NSUInteger)row] = [updated copy];
    if ([sender.superview isKindOfClass:SLLinkRuleRowView.class]) {
        SLLinkRuleRowView *rowView = (SLLinkRuleRowView *)sender.superview;
        rowView.patternField.stringValue = normalized;
        rowView.patternField.placeholderString = SLPlaceholderForMode(newMode);
    }
    [self setError:nil];
    [self emitChange];
}

- (void)changeRuleSpace:(NSPopUpButton *)sender {
    NSInteger row = [self rowForControl:sender];
    if (row < 0) return;
    NSString *previousSpaceID = _rules[(NSUInteger)row][@"spaceID"];
    if (![self commitRuleEdits]) {
        SLPopulateSpacePopup(sender, _spaces, previousSpaceID);
        return;
    }
    row = [self rowForControl:sender];
    if (row < 0) return;
    NSString *spaceID = sender.selectedItem.representedObject;
    if (!spaceID.length || [spaceID isEqual:_rules[(NSUInteger)row][@"spaceID"]]) return;
    NSMutableDictionary *updated = [_rules[(NSUInteger)row] mutableCopy];
    updated[@"spaceID"] = spaceID;
    _rules[(NSUInteger)row] = [updated copy];
    [self setError:nil];
    [self emitChange];
}

- (void)moveRuleAtRow:(NSInteger)row toIndex:(NSInteger)targetIndex {
    if (row < 0 || (NSUInteger)row >= _rules.count) return;
    NSString *ruleID = _rules[(NSUInteger)row][@"id"];
    if (![self commitRuleEdits]) return;
    NSArray<NSDictionary *> *reordered = SLMoveExternalLinkRule(_rules, ruleID, targetIndex);
    if (!reordered) return;
    _rules = [reordered mutableCopy];
    [self setError:nil];
    [self reloadTable];
    [self emitChange];
}

- (void)moveRuleUp:(NSButton *)sender {
    NSInteger row = [self rowForControl:sender];
    if (row > 0) [self moveRuleAtRow:row toIndex:row - 1];
}

- (void)moveRuleDown:(NSButton *)sender {
    NSInteger row = [self rowForControl:sender];
    if (row >= 0 && (NSUInteger)row + 1 < _rules.count) [self moveRuleAtRow:row toIndex:row + 2];
}

- (void)deleteRule:(NSButton *)sender {
    NSInteger row = [self rowForControl:sender];
    if (row < 0) return;
    [_rules removeObjectAtIndex:(NSUInteger)row];
    [self reloadTable];
    [self setError:nil];
    [self emitChange];
}

- (void)controlTextDidChange:(NSNotification *)notification {
    if (notification.object == _customSearchField) {
        if (_hasSearchError) [self setSearchError:nil];
        else [self refreshSearchUI];
        return;
    }
    if (_errorLabel.stringValue.length) [self setError:nil];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification {
    if (_suppressCommit) return;
    NSTextField *field = notification.object;
    if (![field isKindOfClass:NSTextField.class] || field == _addPattern) return;
    if (field == _customSearchField) {
        [self applyCustomSearchURL:NO];
        return;
    }
    NSInteger row = [self rowForControl:field];
    if (row < 0) return;
    NSDictionary *existing = _rules[(NSUInteger)row];
    if ([field.stringValue isEqual:existing[@"pattern"]]) {
        _lastCommitValid = YES;
        return;
    }
    NSString *error = nil;
    NSString *normalized = SLValidateExternalLinkPattern(field.stringValue, existing[@"mode"], &error);
    if (!normalized) {
        field.stringValue = existing[@"pattern"];
        [self setError:error];
        _lastCommitValid = NO;
        NSBeep();
        return;
    }
    field.stringValue = normalized;
    _lastCommitValid = YES;
    if ([normalized isEqual:existing[@"pattern"]]) {
        [self setError:nil];
        return;
    }
    NSMutableDictionary *updated = [existing mutableCopy];
    updated[@"pattern"] = normalized;
    _rules[(NSUInteger)row] = [updated copy];
    [self setError:nil];
    [self emitChange];
}

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)command {
    if (command == @selector(insertNewline:) || command == @selector(insertNewlineIgnoringFieldEditor:)) {
        if (control == _customSearchField) {
            [self saveCustomSearch:nil];
            return YES;
        }
        if (control == _addPattern) {
            [self addRule:nil];
            return YES;
        }
        [self.window makeFirstResponder:nil];
        return YES;
    }
    if (command == @selector(cancelOperation:)) {
        if (control == _customSearchField) {
            [self endCustomSearchEditing];
            [self restoreSavedSearchUI];
            return YES;
        }
        if (control == _addPattern) {
            _addPattern.stringValue = @"";
            [self setError:nil];
            [self.window makeFirstResponder:nil];
            return YES;
        }
        NSInteger row = [self rowForControl:control];
        if (row >= 0) ((NSTextField *)control).stringValue = _rules[(NSUInteger)row][@"pattern"];
        [self setError:nil];
        BOOL previous = _suppressCommit;
        _suppressCommit = YES;
        [self.window makeFirstResponder:nil];
        _suppressCommit = previous;
        return YES;
    }
    return NO;
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)_rules.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    if (row < 0 || (NSUInteger)row >= _rules.count) return nil;
    SLLinkRuleRowView *view = [tableView makeViewWithIdentifier:@"ruleRow" owner:self];
    if (!view) view = [[SLLinkRuleRowView alloc] initWithTarget:self textDelegate:self];
    NSDictionary *rule = _rules[(NSUInteger)row];
    BOOL enabled = [rule[@"enabled"] boolValue];
    view.ruleID = rule[@"id"];
    view.enabledButton.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
    SLPopulateModePopup(view.modePopup, rule[@"mode"]);
    view.patternField.stringValue = rule[@"pattern"] ?: @"";
    view.patternField.placeholderString = SLPlaceholderForMode(rule[@"mode"]);
    SLPopulateSpacePopup(view.spacePopup, _spaces, rule[@"spaceID"]);
    view.moveUpButton.enabled = row > 0;
    view.moveDownButton.enabled = (NSUInteger)row + 1 < _rules.count;
    [self applyVisualEnabled:enabled toRow:view];
    return view;
}

- (id<NSPasteboardWriting>)tableView:(NSTableView *)tableView pasteboardWriterForRow:(NSInteger)row {
    if (row < 0 || (NSUInteger)row >= _rules.count) return nil;
    NSPasteboardItem *item = [NSPasteboardItem new];
    [item setString:_rules[(NSUInteger)row][@"id"] forType:SLRulePasteboardType];
    return item;
}

- (NSDragOperation)tableView:(NSTableView *)tableView validateDrop:(id<NSDraggingInfo>)info proposedRow:(NSInteger)row proposedDropOperation:(NSTableViewDropOperation)dropOperation {
    if (info.draggingSource != tableView) return NSDragOperationNone;
    if (dropOperation == NSTableViewDropOn) {
        [tableView setDropRow:row dropOperation:NSTableViewDropAbove];
    }
    return NSDragOperationMove;
}

- (BOOL)tableView:(NSTableView *)tableView acceptDrop:(id<NSDraggingInfo>)info row:(NSInteger)row dropOperation:(NSTableViewDropOperation)dropOperation {
    if (info.draggingSource != tableView) return NO;
    NSString *ruleID = [info.draggingPasteboard stringForType:SLRulePasteboardType];
    if (!ruleID.length || ![self commitRuleEdits]) return NO;
    NSArray<NSDictionary *> *reordered = SLMoveExternalLinkRule(_rules, ruleID, row);
    if (!reordered) return NO;
    _rules = [reordered mutableCopy];
    [self setError:nil];
    [self reloadTable];
    [self emitChange];
    return YES;
}
@end
