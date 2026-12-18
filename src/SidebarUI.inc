// Included inside SLController. Pins are saved rows; a live page is optional.
- (NSString *)displayTitleForTab:(SLTab *)tab {
    if (tab.pinned && tab.pinName.length) return tab.pinName;
    return tab.title.length?tab.title:(tab.incognito?@"Incognito tab":@"New tab");
}
- (void)renderTabRow:(SLTab *)tab y:(CGFloat)y indent:(CGFloat)indent {
    CGFloat width=_tabScroll.contentSize.width;
    SLTabButton *button=[[SLTabButton alloc] initWithFrame:NSMakeRect(0,y,width,36)];
    button.autoresizingMask=NSViewWidthSizable;
    NSString *title=[self displayTitleForTab:tab];
    button.title=title; button.indent=indent; button.incognito=tab.incognito;
    button.font=[NSFont systemFontOfSize:13 weight:tab==_activeTab?NSFontWeightSemibold:NSFontWeightRegular];
    button.image=tab.favicon ?: Icon(tab.incognito?@"eye.slash":(SLIsExtensionsPage(tab.url)?@"puzzlepiece.extension":(tab.url.length?@"globe":@"plus")));
    button.imagePosition=NSImageOnly; button.bordered=NO;
    button.target=self; button.action=@selector(tabClicked:); button.identifier=tab.uid;
    if (tab.pinned) {
        NSString *destination=tab.pinURL ?: tab.url;
        button.toolTip=(tab.pinName.length && tab.title.length && ![tab.title isEqual:tab.pinName])
            ? [NSString stringWithFormat:@"%@\n%@\n%@",title,tab.title,destination]
            : [NSString stringWithFormat:@"%@\n%@",title,destination];
        button.draggable=YES;
        __weak SLController *owner=self;
        button.dragHandler=^(SLTabButton *row, NSPoint point, SLPinDragPhase phase) { [owner handlePinDrag:row windowPoint:point phase:phase]; };
    } else if (tab.incognito) button.toolTip=tab.url.length?[NSString stringWithFormat:@"Incognito\n%@",tab.url]:@"Incognito tab";
    else button.toolTip=tab.url;
    button.selectedTab=tab==_activeTab; button.accessibilityLabel=tab.incognito?[NSString stringWithFormat:@"%@, Incognito",title]:title;
    button.menu=[self tabMenu:tab]; [_tabList addSubview:button];
    if (!tab.pinned || tab->browser || tab.creating) {
        NSButton *close=[self button:@"xmark" label:[NSString stringWithFormat:tab.pinned?@"Close %@ (keep pin)":@"Close %@",title] action:@selector(closeTabButton:)];
        close.identifier=tab.uid; close.frame=NSMakeRect(width-28,6,22,24); close.hidden=tab!=_activeTab;
        close.autoresizingMask=NSViewMinXMargin;
        button.closeButton=close; [button addSubview:close];
    }
}
- (void)clearPinDropFeedback {
    [_pinDropIndicator removeFromSuperview]; _pinDropIndicator=nil;
    if (_highlightedFolderRow) { _highlightedFolderRow.dropHighlighted=NO; _highlightedFolderRow.needsDisplay=YES; _highlightedFolderRow=nil; }
}
- (NSArray<NSDictionary *> *)pinnedTabDescriptors {
    NSMutableArray<NSDictionary *> *items=[NSMutableArray arrayWithCapacity:_activeSpace.tabs.count];
    for (SLTab *tab in _activeSpace.tabs) [items addObject:@{@"id":tab.uid,@"pinned":@(tab.pinned),@"folderID":tab.folderID ?: @""}];
    return items;
}
- (NSDictionary *)pinDropTargetForPoint:(NSPoint)point {
    if (!_pinDropTargets.count) return nil;
    CGFloat y=point.y;
    for (NSDictionary *entry in _pinDropTargets) {
        CGFloat minY=[entry[@"minY"] doubleValue], maxY=[entry[@"maxY"] doubleValue];
        if (y>maxY+2) continue;
        if ([entry[@"type"] isEqual:@"pin"]) {
            BOOL before=y<(minY+maxY)/2;
            return @{@"folder":entry[@"folder"],@"index":@([entry[@"index"] integerValue]+(before?0:1)),@"lineY":@(before?MAX(0,minY-2):maxY+1),@"indent":entry[@"indent"]};
        }
        if ([entry[@"first"] boolValue] && y<minY+8) {
            return @{@"folder":@"",@"index":entry[@"topCount"],@"lineY":@(MAX(0,minY-2)),@"indent":@0};
        }
        BOOL collapsed=[entry[@"collapsed"] boolValue];
        return @{@"folder":entry[@"folder"],@"index":collapsed?entry[@"count"]:@0,@"folderView":entry[@"view"]};
    }
    NSDictionary *last=_pinDropTargets.lastObject;
    if ([last[@"type"] isEqual:@"pin"]) {
        return @{@"folder":last[@"folder"],@"index":@([last[@"index"] integerValue]+1),@"lineY":@([last[@"maxY"] doubleValue]+1),@"indent":last[@"indent"]};
    }
    return @{@"folder":last[@"folder"],@"index":last[@"count"],@"folderView":last[@"view"]};
}
- (BOOL)movePinnedTabWithID:(NSString *)tabID toFolder:(NSString *)folderID index:(NSInteger)index {
    SLTab *tab=[self tabWithID:tabID];
    if (!tab || !tab.pinned || [self spaceForTab:tab]!=_activeSpace) return NO;
    if (folderID.length && ![self folderWithID:folderID]) return NO;
    NSArray<NSString *> *ordered=SLReorderPinnedTabIDs([self pinnedTabDescriptors],tabID,folderID,index);
    if (!ordered) return NO;
    NSMutableDictionary<NSString *, SLTab *> *byID=[NSMutableDictionary dictionaryWithCapacity:_activeSpace.tabs.count];
    for (SLTab *candidate in _activeSpace.tabs) byID[candidate.uid]=candidate;
    NSMutableArray<SLTab *> *reordered=[NSMutableArray arrayWithCapacity:ordered.count];
    for (NSString *uid in ordered) if (byID[uid]) [reordered addObject:byID[uid]];
    if (reordered.count!=_activeSpace.tabs.count) return NO;
    _activeSpace.tabs=reordered;
    tab.folderID=folderID.length?folderID:nil;
    NSMutableDictionary *folder=[self folderWithID:folderID]; if (folder) folder[@"collapsed"]=@NO;
    [self refresh];
    return YES;
}
- (void)handlePinDrag:(SLTabButton *)button windowPoint:(NSPoint)windowPoint phase:(SLPinDragPhase)phase {
    if (phase==SLPinDragCancel) {
        [self clearPinDropFeedback];
        button.closeButton.hidden=!button.selectedTab && !button.hovered;
        return;
    }
    NSPoint point=[_tabList convertPoint:windowPoint fromView:nil];
    NSDictionary *target=[self pinDropTargetForPoint:point];
    if (phase==SLPinDragDrop) {
        [self clearPinDropFeedback];
        if (!target || ![self movePinnedTabWithID:button.identifier toFolder:target[@"folder"] index:[target[@"index"] integerValue]]) {
            button.closeButton.hidden=!button.selectedTab && !button.hovered;
        }
        return;
    }
    if (!_pinDropIndicator && !_highlightedFolderRow) { [self hideAddressEditor]; [self hideExtensionMenu]; [self hideSuggestions]; }
    BOOL actionable=target && SLReorderPinnedTabIDs([self pinnedTabDescriptors],button.identifier,target[@"folder"],[target[@"index"] integerValue])!=nil;
    if (!actionable) { [self clearPinDropFeedback]; return; }
    SLTabButton *folderView=target[@"folderView"];
    if (_highlightedFolderRow!=folderView) {
        _highlightedFolderRow.dropHighlighted=NO; _highlightedFolderRow.needsDisplay=YES;
        _highlightedFolderRow=folderView;
    }
    if (folderView) {
        [_pinDropIndicator removeFromSuperview]; _pinDropIndicator=nil;
        if (!folderView.dropHighlighted) { folderView.dropHighlighted=YES; folderView.needsDisplay=YES; }
    } else {
        if (!_pinDropIndicator) {
            _pinDropIndicator=[[NSView alloc] initWithFrame:NSZeroRect];
            _pinDropIndicator.wantsLayer=YES; _pinDropIndicator.layer.cornerRadius=1;
            [_tabList addSubview:_pinDropIndicator];
        }
        [_tabList.effectiveAppearance performAsCurrentDrawingAppearance:^{ self.pinDropIndicator.layer.backgroundColor=SLThemeColor(SLAccent).CGColor; }];
        CGFloat indent=[target[@"indent"] doubleValue], lineY=[target[@"lineY"] doubleValue];
        _pinDropIndicator.frame=NSMakeRect(8+indent,lineY,MAX(8,NSWidth(_tabList.bounds)-16-indent),2);
    }
}
- (void)renderSidebar {
    [self clearPinDropFeedback];
    _pinDropTargets=[NSMutableArray array];
    for (NSView *view in [_tabList.subviews copy]) [view removeFromSuperview];
    CGFloat y=0, width=_tabScroll.contentSize.width; BOOL hasPins=NO;
    NSInteger topIndex=0;
    for (SLTab *tab in _activeSpace.tabs) if (tab.pinned && !tab.folderID.length) {
        [self renderTabRow:tab y:y indent:0];
        [_pinDropTargets addObject:@{@"type":@"pin",@"folder":@"",@"index":@(topIndex++),@"minY":@(y),@"maxY":@(y+36),@"indent":@0}];
        y+=40; hasPins=YES;
    }
    BOOL firstFolder=YES;
    for (NSDictionary *folder in _activeSpace.folders) {
        BOOL collapsed=[folder[@"collapsed"] boolValue];
        SLTabButton *row=[[SLTabButton alloc] initWithFrame:NSMakeRect(0,y,width,36)];
        row.autoresizingMask=NSViewWidthSizable;
        row.title=folder[@"name"]; row.image=Icon(@"folder");
        row.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium]; row.bordered=NO;
        row.target=self; row.action=@selector(toggleFolder:); row.identifier=folder[@"id"];
        row.accessibilityLabel=[NSString stringWithFormat:@"%@, %@ folder",row.title,collapsed?@"collapsed":@"expanded"];
        NSImageView *chevron=[NSImageView imageViewWithImage:Icon(collapsed?@"chevron.right":@"chevron.down")];
        chevron.contentTintColor=SLThemeColor(SLSecondaryText); chevron.frame=NSMakeRect(width-21,12,9,12); chevron.autoresizingMask=NSViewMinXMargin; [row addSubview:chevron];
        NSMenu *menu=[NSMenu new];
        for (NSArray *action in @[@[@"Rename Folder…",@"renameFolder:"],@[@"Remove Folder (Keep Pins)",@"removeFolder:"]]) {
            NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:action[0] action:NSSelectorFromString(action[1]) keyEquivalent:@""];
            item.target=self; item.representedObject=folder[@"id"]; [menu addItem:item];
        }
        row.menu=menu; [_tabList addSubview:row];
        NSInteger folderCount=0;
        for (SLTab *tab in _activeSpace.tabs) if (tab.pinned && [tab.folderID isEqual:folder[@"id"]]) folderCount++;
        [_pinDropTargets addObject:@{@"type":@"folder",@"folder":folder[@"id"],@"collapsed":@(collapsed),@"count":@(folderCount),@"first":@(firstFolder),@"topCount":@(topIndex),@"minY":@(y),@"maxY":@(y+36),@"view":row}];
        firstFolder=NO; y+=40; hasPins=YES;
        NSInteger folderIndex=0;
        if (!collapsed) for (SLTab *tab in _activeSpace.tabs) if (tab.pinned && [tab.folderID isEqual:folder[@"id"]]) {
            [self renderTabRow:tab y:y indent:16];
            [_pinDropTargets addObject:@{@"type":@"pin",@"folder":folder[@"id"],@"index":@(folderIndex++),@"minY":@(y),@"maxY":@(y+36),@"indent":@16}];
            y+=40;
        }
    }
    if (hasPins) {
        NSBox *line=[[NSBox alloc] initWithFrame:NSMakeRect(10,y+8,width-20,1)]; line.boxType=NSBoxSeparator; line.autoresizingMask=NSViewWidthSizable;
        [_tabList addSubview:line]; y+=24;
    }
    NSButton *newTab=[NSButton buttonWithTitle:@"  New tab" image:Icon(@"plus") target:self action:@selector(newTab:)];
    newTab.frame=NSMakeRect(8,y,MAX(40,width-44),36); newTab.autoresizingMask=NSViewWidthSizable; newTab.bordered=NO; newTab.alignment=NSTextAlignmentLeft;
    newTab.font=[NSFont systemFontOfSize:13]; newTab.contentTintColor=SLThemeColor(SLSecondaryText);
    newTab.toolTip=@"New tab (⌘T)"; newTab.accessibilityLabel=@"New tab"; [_tabList addSubview:newTab];
    NSButton *newIncognito=[self button:@"eye.slash" label:@"New incognito tab (⇧⌘N)" action:@selector(newIncognitoTab:)];
    newIncognito.identifier=@"newIncognitoTab";
    newIncognito.frame=NSMakeRect(width-34,y+4,28,28); newIncognito.autoresizingMask=NSViewMinXMargin;
    newIncognito.contentTintColor=SLThemeColor(SLIncognitoAccent);
    [_tabList addSubview:newIncognito]; y+=44;
    for (SLTab *tab in _activeSpace.tabs) if (!tab.pinned) { [self renderTabRow:tab y:y indent:0]; y+=40; }
    _tabList.frame=NSMakeRect(0,0,width,MAX(y+8,_tabScroll.contentView.bounds.size.height));
}
- (NSMutableDictionary *)folderWithID:(NSString *)uid {
    for (NSMutableDictionary *folder in _activeSpace.folders) if ([folder[@"id"] isEqual:uid]) return folder;
    return nil;
}
- (void)toggleFolder:(NSButton *)sender {
    NSMutableDictionary *folder=[self folderWithID:sender.identifier];
    if (folder) { folder[@"collapsed"]=@(![folder[@"collapsed"] boolValue]); [self refresh]; }
}
- (void)addFolderMenuTo:(NSMenu *)menu tab:(SLTab *)tab {
    if (!tab.url.length || tab.incognito) return;
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *move=[[NSMenuItem alloc] initWithTitle:@"Move to Folder" action:nil keyEquivalent:@""];
    move.submenu=[NSMenu new]; [menu addItem:move];
    for (NSDictionary *folder in _activeSpace.folders) {
        NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:folder[@"name"] action:@selector(movePinToFolder:) keyEquivalent:@""];
        item.target=self; item.representedObject=@{@"tab":tab.uid,@"folder":folder[@"id"]};
        item.state=[tab.folderID isEqual:folder[@"id"]]?NSControlStateValueOn:NSControlStateValueOff; [move.submenu addItem:item];
    }
    if (tab.folderID.length) {
        NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:@"Outside Folder" action:@selector(movePinToFolder:) keyEquivalent:@""];
        item.target=self; item.representedObject=@{@"tab":tab.uid,@"folder":@""}; [move.submenu addItem:item];
    }
    if (move.submenu.numberOfItems) [move.submenu addItem:NSMenuItem.separatorItem];
    NSMenuItem *create=[[NSMenuItem alloc] initWithTitle:@"New Folder…" action:@selector(newFolder:) keyEquivalent:@""];
    create.target=self; create.representedObject=tab.uid; [move.submenu addItem:create];
    if (tab.pinned) {
        NSMenuItem *rename=[[NSMenuItem alloc] initWithTitle:@"Rename Pin…" action:@selector(renamePin:) keyEquivalent:@""];
        rename.target=self; rename.representedObject=tab.uid; [menu addItem:rename];
        NSMenuItem *update=[[NSMenuItem alloc] initWithTitle:@"Save Current URL to Pin" action:@selector(updatePin:) keyEquivalent:@""];
        update.target=self; update.representedObject=tab.uid; [menu addItem:update];
    }
}
- (void)movePinToFolder:(NSMenuItem *)sender {
    SLTab *tab=[self tabWithID:sender.representedObject[@"tab"]];
    NSString *uid=sender.representedObject[@"folder"];
    if (!tab || tab.incognito || [self spaceForTab:tab]!=_activeSpace || (uid.length && ![self folderWithID:uid])) return;
    if (!tab.pinned) [self setPinned:YES tab:tab];
    tab.folderID=uid.length?uid:nil;
    NSMutableDictionary *folder=[self folderWithID:uid]; if (folder) folder[@"collapsed"]=@NO;
    [self refresh];
}
- (void)renamePin:(id)sender {
    SLTab *tab=[sender isKindOfClass:NSMenuItem.class]?[self tabWithID:[sender representedObject]]:_activeTab;
    if (!tab || !tab.pinned || ![self spaceForTab:tab] || _quitting || _window.attachedSheet) return;
    NSString *fallback=tab.pinTitle.length?tab.pinTitle:(tab.title.length?tab.title:tab.url);
    NSAlert *alert=[NSAlert new]; alert.messageText=@"Rename pin";
    alert.informativeText=@"Leave blank to use the page title.";
    NSTextField *field=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,280,26)];
    field.stringValue=tab.pinName.length?tab.pinName:(fallback ?: @"");
    field.placeholderString=fallback ?: @"";
    alert.accessoryView=field;
    [alert addButtonWithTitle:@"Save"]; [alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:_window completionHandler:^(NSModalResponse result) {
        if (result!=NSAlertFirstButtonReturn || !tab.pinned || ![self spaceForTab:tab]) return;
        tab.pinName=SLSanitizePinName(field.stringValue);
        [self refresh];
    }];
    [alert.window makeFirstResponder:field]; [field selectText:nil];
}
- (void)updatePin:(NSMenuItem *)sender {
    SLTab *tab=[self tabWithID:sender.representedObject];
    if (tab.pinned) { tab.pinURL=tab.url; tab.pinTitle=tab.title; [self refresh]; }
}
- (void)newFolder:(id)sender {
    if (_activeSpace.folders.count>=100) return;
    SLSpace *space=_activeSpace;
    SLTab *tab=[sender isKindOfClass:NSMenuItem.class]?[self tabWithID:[sender representedObject]]:nil;
    NSAlert *alert=[NSAlert new]; alert.messageText=@"New folder";
    NSTextField *field=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,280,26)]; field.stringValue=@"New folder"; alert.accessoryView=field;
    [alert addButtonWithTitle:@"Create"]; [alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:_window completionHandler:^(NSModalResponse result) {
        NSString *name=[field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (result!=NSAlertFirstButtonReturn || !name.length) return;
        NSMutableDictionary *folder=[@{@"id":SLNewID(),@"name":[name substringToIndex:MIN(name.length,48UL)],@"collapsed":@NO} mutableCopy];
        [space.folders addObject:folder];
        if (tab && !tab.incognito && [space.tabs containsObject:tab]) { if (!tab.pinned) [self setPinned:YES tab:tab]; tab.folderID=folder[@"id"]; }
        [self refresh];
    }];
    [alert.window makeFirstResponder:field]; [field selectText:nil];
}
- (void)renameFolder:(NSMenuItem *)sender {
    NSMutableDictionary *folder=[self folderWithID:sender.representedObject]; if (!folder) return;
    NSAlert *alert=[NSAlert new]; alert.messageText=@"Rename folder";
    NSTextField *field=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,280,26)]; field.stringValue=folder[@"name"]; alert.accessoryView=field;
    [alert addButtonWithTitle:@"Save"]; [alert addButtonWithTitle:@"Cancel"];
    [alert beginSheetModalForWindow:_window completionHandler:^(NSModalResponse result) {
        NSString *name=[field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (result==NSAlertFirstButtonReturn && name.length) { folder[@"name"]=[name substringToIndex:MIN(name.length,48UL)]; [self refresh]; }
    }];
    [alert.window makeFirstResponder:field]; [field selectText:nil];
}
- (void)removeFolder:(NSMenuItem *)sender {
    NSMutableDictionary *folder=[self folderWithID:sender.representedObject]; if (!folder) return;
    for (SLTab *tab in _activeSpace.tabs) if ([tab.folderID isEqual:folder[@"id"]]) tab.folderID=nil;
    [_activeSpace.folders removeObject:folder]; [self refresh];
}
