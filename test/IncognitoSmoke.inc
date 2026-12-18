// Real-app incognito tab integration checks, included inside SLController.
- (void)smokeIncognitoTick {
    switch (_smokeIncognitoStage) {
        case 0: {
            if (cef_id_for_command_id_name("IDC_NEW_INCOGNITO_WINDOW")<=0) {
                [self smokeFinish:@"CEF IDC_NEW_INCOGNITO_WINDOW command ID is unavailable"]; return;
            }
            NSMenu *fileMenu=nil;
            for (NSMenuItem *top in NSApp.mainMenu.itemArray) if ([top.submenu.title isEqual:@"File"]) fileMenu=top.submenu;
            BOOL foundIncognito=NO, foundSpace=NO;
            NSEventModifierFlags shiftCmd=NSEventModifierFlagCommand|NSEventModifierFlagShift;
            NSEventModifierFlags altCmd=NSEventModifierFlagCommand|NSEventModifierFlagOption;
            for (NSMenuItem *item in fileMenu.itemArray) {
                if (item.action==@selector(newIncognitoTab:) && [item.keyEquivalent isEqual:@"n"] && item.keyEquivalentModifierMask==shiftCmd) foundIncognito=YES;
                if (item.action==@selector(addSpace:) && [item.keyEquivalent isEqual:@"n"] && item.keyEquivalentModifierMask==altCmd) foundSpace=YES;
            }
            if (!foundIncognito || !foundSpace) {
                [self smokeFinish:@"File menu shortcuts for New Incognito Tab (⇧⌘N) or New Space (⌥⌘N) are misconfigured"]; return;
            }
            // Open an incognito tab using the real Shift+Command+N shortcut.
            _smokeIncognitoOriginID=_activeTab.uid;
            NSUInteger tabsBefore=_activeSpace.tabs.count;
            NSEvent *shortcut=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:shiftCmd timestamp:0 windowNumber:_window.windowNumber context:nil characters:@"N" charactersIgnoringModifiers:@"n" isARepeat:NO keyCode:45];
            if (![NSApp.mainMenu performKeyEquivalent:shortcut] || !_activeTab.incognito || _activeSpace.tabs.count!=tabsBefore+1) {
                [self smokeFinish:@"Shift+Command+N did not open a new incognito tab"]; return;
            }
            if (![_home isKindOfClass:SLStartPage.class] || !((SLStartPage *)_home).incognito || ![_window.title hasSuffix:@" — Dora (Incognito)"]) {
                [self smokeFinish:@"New incognito tab did not render the incognito start page and window title"]; return;
            }
            for (NSView *view in _home.subviews) {
                if ([view isKindOfClass:NSButton.class] && [self tabWithID:view.identifier].pinned) {
                    [self smokeFinish:@"Incognito start page leaked pinned space shortcuts"]; return;
                }
            }
            if (!_homeAddress.currentEditor || ![_homeAddress.placeholderAttributedString.string containsString:@"privately"]) {
                [self smokeFinish:@"Incognito start page did not focus the private search field"]; return;
            }
            // Capture the incognito start page screenshot.
            [self captureView:_root filename:@"incognito-start-page.png"];
            // Repeating Shift+Command+N reuses the empty incognito tab; Command-T opens a normal empty tab instead.
            SLTab *incog1=_activeTab;
            [NSApp.mainMenu performKeyEquivalent:shortcut];
            if (_activeTab!=incog1 || _activeSpace.tabs.count!=tabsBefore+1) {
                [self smokeFinish:@"Repeated Shift+Command+N duplicated the empty incognito tab"]; return;
            }
            [self newTab:nil];
            SLTab *normalEmpty=_activeTab;
            if (normalEmpty.incognito || normalEmpty==incog1) {
                [self smokeFinish:@"New Tab reused an empty incognito tab"]; return;
            }
            [self closeTab:normalEmpty sleep:NO];
            [self selectTab:incog1];
            _smokeIncognitoTab1=incog1.uid;
            // Remove Space 0's cached favicon for 127.0.0.1 so we can prove incognito never writes favicons to disk.
            NSString *favPath=[self faviconPath:_smokeURL space:_activeSpace];
            if (favPath) [NSFileManager.defaultManager removeItemAtPath:favPath error:nil];
            [self navigate:[_smokeURL stringByAppendingString:@"check-cookie"]];
            _smokeIncognitoStage=1; return;
        }
        case 1: {
            SLTab *incog1=[self tabWithID:_smokeIncognitoTab1];
            if (!incog1 || incog1.loading || ![incog1.title isEqual:@"Cookie absent"]) return;
            if (!incog1->chrome || !incog1->chrome->IsPageOnly()) {
                [self smokeFinish:@"Incognito tab exposed Chrome's browser toolbar or tab strip"]; return;
            }
            [_smokeChecks addObject:@"Incognito tabs open via ⇧⌘N (moving New Space to ⌥⌘N), show private start page, and cannot read normal space cookies"];
            [self navigate:[_smokeURL stringByAppendingString:@"set-incognito-cookie"]];
            _smokeIncognitoStage=2; return;
        }
        case 2: {
            SLTab *incog1=[self tabWithID:_smokeIncognitoTab1];
            if (!incog1 || incog1.loading || ![incog1.title isEqual:@"Incognito cookie set"]) return;
            // Open a second incognito tab and verify it shares the ephemeral incognito cookie.
            [self addIncognitoTabURL:[_smokeURL stringByAppendingString:@"check-incognito-cookie"]];
            _smokeIncognitoTab2=_activeTab.uid;
            _smokeIncognitoStage=3; return;
        }
        case 3: {
            SLTab *incog2=[self tabWithID:_smokeIncognitoTab2];
            if (!incog2 || incog2.loading || ![incog2.title isEqual:@"Incognito cookie present"]) return;
            [_smokeChecks addObject:@"Multiple open incognito tabs share one ephemeral in-memory session"];
            // Verify incognito URLs, history, disk favicons, pinning, site-shield pause, suggestions, and session snapshot are isolated.
            [self navigate:[_smokeURL stringByAppendingString:@"incognito-secret"]];
            _smokeIncognitoStage=4; return;
        }
        case 4: {
            SLTab *incog2=[self tabWithID:_smokeIncognitoTab2];
            if (!incog2 || incog2.loading || ![incog2.title isEqual:@"Incognito secret page"] || !incog2.favicon) return;
            for (NSDictionary *entry in _activeSpace.history.entries) {
                if ([entry[@"url"] containsString:@"incognito-secret"] || [entry[@"url"] containsString:@"incognito-cookie"]) {
                    [self smokeFinish:@"Incognito visit leaked into space history"]; return;
                }
            }
            NSString *favPath=[self faviconPath:incog2.url space:_activeSpace];
            if (favPath && [NSFileManager.defaultManager fileExistsAtPath:favPath]) {
                [self smokeFinish:@"Incognito tab wrote a favicon to the space disk cache"]; return;
            }
            // Pinning and per-site ad-block pause must be blocked in incognito.
            NSUInteger pausedBefore=_pausedHosts.count;
            [self togglePin:nil];
            [self toggleSiteShield:nil];
            if (incog2.pinned || _pausedHosts.count!=pausedBefore) {
                [self smokeFinish:@"Incognito tab allowed pinning or persisting a per-site ad-block exception"]; return;
            }
            NSMenu *incogMenu=[self tabMenu:incog2];
            for (NSMenuItem *item in incogMenu.itemArray) {
                if (item.action==@selector(pinFromMenu:) || item.action==@selector(sleepFromMenu:)) {
                    [self smokeFinish:@"Incognito tab context menu exposed Pin or Unload"]; return;
                }
            }
            // Snapshot must exclude incognito tabs and never record an incognito UUID as activeTab.
            NSDictionary *snap=[self snapshot];
            for (NSDictionary *sp in snap[@"spaces"]) {
                if ([sp[@"activeTab"] isEqual:incog2.uid] || [sp[@"activeTab"] isEqual:_smokeIncognitoTab1]) {
                    [self smokeFinish:@"Session snapshot stored an incognito tab as activeTab"]; return;
                }
                for (NSDictionary *t in sp[@"tabs"]) {
                    if ([t[@"id"] isEqual:incog2.uid] || [t[@"id"] isEqual:_smokeIncognitoTab1] || [t[@"url"] containsString:@"incognito-secret"]) {
                        [self smokeFinish:@"Session snapshot persisted an incognito tab"]; return;
                    }
                }
            }
            // Verify address editor styling, suggestions isolation, and sidebar visuals for incognito.
            [self focusAddress:nil];
            if (![_addressPanel.title isEqual:@"Incognito address"]) {
                [self smokeFinish:@"Address editor did not switch to incognito styling"]; return;
            }
            [self captureView:_addressPanel.contentView filename:@"incognito-address-editor.png"];
            NSTextView *editor=(NSTextView *)_address.currentEditor;
            [editor insertText:@"second" replacementRange:NSMakeRange(0,editor.string.length)];
            for (NSDictionary *s in _suggestions) {
                if (![s[@"direct"] boolValue]) {
                    [self smokeFinish:@"Incognito address suggestions leaked normal space history"]; return;
                }
            }
            [editor insertText:@"set-incognito-cookie" replacementRange:NSMakeRange(0,editor.string.length)];
            BOOL suggestedOtherIncog=NO;
            for (NSDictionary *s in _suggestions) if ([s[@"tabID"] isEqual:_smokeIncognitoTab1]) suggestedOtherIncog=YES;
            if (!suggestedOtherIncog) {
                [self smokeFinish:@"Incognito suggestions did not include other open incognito tabs"]; return;
            }
            [self hideAddressEditor];
            [self captureView:_root filename:@"incognito-sidebar.png"];
            // Hidden sidebar shows the incognito pill without breaking window chrome alignment.
            CGFloat prevReveal=_sidebarReveal; _sidebarReveal=0; [self layout];
            if (_incognitoBadge.hidden || ![self smokeWindowChromeAligned]) {
                _sidebarReveal=prevReveal; [self layout];
                [self smokeFinish:@"Hidden sidebar did not show the incognito indicator or broke chrome alignment"]; return;
            }
            [self captureView:_root filename:@"incognito-sidebar-hidden.png"];
            _sidebarReveal=prevReveal; [self layout];
            // Normal tab suggestions must not leak open incognito tabs, and normal space must not see incognito cookies.
            SLTab *normalTab=[self tabWithID:_smokeIncognitoOriginID];
            [self selectTab:normalTab];
            [self focusAddress:nil];
            editor=(NSTextView *)_address.currentEditor;
            [editor insertText:@"incognito-secret" replacementRange:NSMakeRange(0,editor.string.length)];
            for (NSDictionary *s in _suggestions) {
                if (![s[@"direct"] boolValue]) {
                    [self smokeFinish:@"Normal address suggestions leaked an open incognito tab"]; return;
                }
            }
            [self hideAddressEditor];
            [self addTabURL:[_smokeURL stringByAppendingString:@"check-incognito-cookie"]];
            _smokeIncognitoNormalCheck=_activeTab.uid;
            _smokeIncognitoStage=5; return;
        }
        case 5: {
            SLTab *normalCheck=[self tabWithID:_smokeIncognitoNormalCheck];
            if (!normalCheck || normalCheck.loading || ![normalCheck.title isEqual:@"Incognito cookie absent"]) return;
            [self closeTab:normalCheck sleep:NO];
            [_smokeChecks addObject:@"Incognito tabs never record history, disk favicons, closed-tab stack, pins, or session data, and stay isolated from normal suggestions and cookies"];
            _smokeIncognitoStage=6; return;
        }
        case 6: {
            if (_closingTabs.count || [self tabWithID:_smokeIncognitoNormalCheck]) return;
            // Close Incognito Tab 1 while Tab 2 stays open; verify Tab 1 is not added to _closedTabs and session stays alive.
            _smokeIncognitoClosedBefore=_closedTabs.count;
            [self closeTab:[self tabWithID:_smokeIncognitoTab1] sleep:NO];
            _smokeIncognitoStage=7; return;
        }
        case 7: {
            if (_closingTabs.count || [self tabWithID:_smokeIncognitoTab1]) return;
            if (_closedTabs.count!=_smokeIncognitoClosedBefore) {
                [self smokeFinish:@"Closing an incognito tab added it to Reopen Closed Tab history"]; return;
            }
            for (NSDictionary *entry in _closedTabs) {
                if ([entry[@"url"] containsString:@"set-incognito-cookie"] || [entry[@"url"] containsString:@"incognito-secret"]) {
                    [self smokeFinish:@"Incognito URL appeared in Reopen Closed Tab history"]; return;
                }
            }
            SLTab *incog2=[self tabWithID:_smokeIncognitoTab2];
            [self selectTab:incog2];
            [self navigate:[_smokeURL stringByAppendingString:@"check-incognito-cookie"]];
            _smokeIncognitoStage=8; return;
        }
        case 8: {
            SLTab *incog2=[self tabWithID:_smokeIncognitoTab2];
            if (!incog2 || incog2.loading || ![incog2.title isEqual:@"Incognito cookie present"]) return;
            // Now close the LAST incognito tab via Close All Incognito Tabs and confirm context is released.
            [self closeAllIncognitoTabs:nil];
            _smokeIncognitoStage=9; return;
        }
        case 9: {
            if (_closingTabs.count || [self hasOpenIncognitoTabs]) return;
            if (_incognitoContext!=nullptr) {
                [self smokeFinish:@"Closing the last incognito tab did not release the incognito request context"]; return;
            }
            // Open a brand new incognito tab and verify the earlier cookie is completely wiped!
            [self addIncognitoTabURL:[_smokeURL stringByAppendingString:@"check-incognito-cookie"]];
            _smokeIncognitoTab3=_activeTab.uid;
            _smokeIncognitoStage=10; return;
        }
        case 10: {
            SLTab *incog3=[self tabWithID:_smokeIncognitoTab3];
            if (!incog3 || incog3.loading || ![incog3.title isEqual:@"Incognito cookie absent"]) return;
            [_smokeChecks addObject:@"Closing the last incognito tab wipes cookies and site storage before a new incognito session starts"];
            // Restore Space 0's cached favicon on disk (for the existing restore-phase pin favicon check)
            // and keep incog3 open through quit so restore phase verifies incognito tabs are never persisted.
            SLTab *normalOrigin=[self tabWithID:_smokeIncognitoOriginID];
            if (normalOrigin) [self selectTab:normalOrigin];
            NSString *favPath=[self faviconPath:_smokeURL space:_activeSpace];
            if (favPath && normalOrigin.favicon) {
                NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithData:normalOrigin.favicon.TIFFRepresentation];
                NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
                [NSFileManager.defaultManager createDirectoryAtPath:favPath.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
                [png writeToFile:favPath options:NSDataWritingAtomic error:nil];
            }
            _smokeIncognitoStage=11; return;
        }
    }
}
