// Exercise the real application keyboard path, including Chromium child focus.
- (void)findSmokeKey:(NSString *)characters code:(unsigned short)code flags:(NSEventModifierFlags)flags {
    NSWindow *target=NSApp.keyWindow;
    NSString *text=(flags & NSEventModifierFlagShift)?characters.uppercaseString:characters;
    for (NSNumber *type in @[@(NSEventTypeKeyDown),@(NSEventTypeKeyUp)]) {
        NSEvent *event=[NSEvent keyEventWithType:(NSEventType)type.integerValue location:NSZeroPoint
            modifierFlags:flags timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:target.windowNumber context:nil characters:text
            charactersIgnoringModifiers:text isARepeat:NO keyCode:code];
        [NSApp postEvent:event atStart:NO];
    }
}
- (void)findSmokeTick {
    // Other applications can activate while a native test is running. Resume
    // only after macOS restores this app's existing key window.
    if (!NSApp.active) { [NSApp activateIgnoringOtherApps:YES]; return; }
    static NSInteger lastStep=-1, waiting=0;
    if (lastStep!=_smokeStep) { lastStep=_smokeStep; waiting=0; }
    if (++waiting>30) { [self smokeFinish:[NSString stringWithFormat:@"Find step %ld stalled (query %@, result %@, title %@)",(long)_smokeStep,_findField.stringValue,_findCount.stringValue,_activeTab.title]]; return; }
    if (_smokeTicks%10==0) fprintf(stderr,"find: step=%ld query=%s count=%s key=%s\n",(long)_smokeStep,
        _findField.stringValue.UTF8String,_findCount.stringValue.UTF8String,NSStringFromClass(NSApp.keyWindow.class).UTF8String);
    switch (_smokeStep) {
        case 0:
            [self navigate:_smokeURL]; _smokeStep=1; break;
        case 1:
            if (_activeTab.loading || ![_activeTab.title isEqual:@"Find fixture"]) return;
            _activeTab->chrome->Focus(); _smokeStep=2; break;
        case 2:
            if (NSApp.keyWindow!=_activeTab->chrome->NativeWindow()) return;
            [self findSmokeKey:@"f" code:3 flags:NSEventModifierFlagCommand];
            // Queue typing immediately, before either event has been dispatched.
            [self findSmokeKey:@"m" code:46 flags:0]; _smokeStep=3; break;
        case 3:
            if (!_finding || _findBar.hidden) { [self smokeFinish:@"Command-F from the page did not open Find"]; return; }
            if (NSApp.keyWindow!=_window || !_findField.currentEditor || _window.firstResponder!=_findField.currentEditor) {
                fprintf(stderr,"find focus: key=%ld expected=%ld editor=%s responder=%s\n",(long)NSApp.keyWindow.windowNumber,
                    (long)_window.windowNumber,NSStringFromClass(_findField.currentEditor.class).UTF8String,NSStringFromClass(_window.firstResponder.class).UTF8String);
                [self smokeFinish:@"Command-F opened Find without moving keyboard focus out of Chromium"]; return;
            }
            [_smokeChecks addObject:@"Command-F opens and focuses Find from the Chromium page"];
            if (![_findField.stringValue isEqual:@"m"]) { [self smokeFinish:@"Typing immediately after Command-F missed the search field"]; return; }
            [_smokeChecks addObject:@"A character queued immediately after Command-F reaches the search field"];
            _smokeStep=4; break;
        case 4:
            if (![_findField.stringValue isEqual:@"m"]) { [self smokeFinish:@"Typing after Command-F missed the search field"]; return; }
            if (![_findCount.stringValue isEqual:@"1 of 3"]) return;
            [_smokeChecks addObject:@"Typing searches the page and reports the matching result count"];
            _smokeStep=5; break;
        case 5:
            if (![_findCount.stringValue isEqual:@"1 of 3"]) { [self smokeFinish:@"Typing advanced the match without a navigation key"]; return; }
            [self findSmokeKey:@"\r" code:36 flags:0]; _smokeStep=6; break;
        case 6:
            if (![_findCount.stringValue isEqual:@"2 of 3"]) return;
            [_smokeChecks addObject:@"Return advances to the next match"];
            [self findSmokeKey:@"\r" code:36 flags:NSEventModifierFlagShift]; _smokeStep=7; break;
        case 7:
            if (![_findCount.stringValue isEqual:@"1 of 3"]) return;
            [_smokeChecks addObject:@"Shift-Return moves to the previous match"];
            [self findSmokeKey:@"g" code:5 flags:NSEventModifierFlagCommand]; _smokeStep=14; break;
        case 14:
            if (![_findCount.stringValue isEqual:@"2 of 3"]) return;
            for (NSMenuItem *top in NSApp.mainMenu.itemArray) for (NSMenuItem *item in top.submenu.itemArray)
                if (item.action==@selector(findPrevious:) || item.action==@selector(findNext:)) fprintf(stderr,"find menu: %s key=%s flags=%lu enabled=%d\n",item.title.UTF8String,item.keyEquivalent.UTF8String,(unsigned long)item.keyEquivalentModifierMask,item.enabled);
            [self findSmokeKey:@"g" code:5 flags:NSEventModifierFlagCommand|NSEventModifierFlagShift]; _smokeStep=15; break;
        case 15:
            if (![_findCount.stringValue isEqual:@"1 of 3"]) return;
            [_smokeChecks addObject:@"Command-G and Shift-Command-G navigate search results"];
            _activeTab->chrome->Focus(); _smokeStep=16; break;
        case 16:
            if (NSApp.keyWindow!=_activeTab->chrome->NativeWindow()) return;
            [self findSmokeKey:@"g" code:5 flags:NSEventModifierFlagCommand]; _smokeStep=17; break;
        case 17:
            if (![_findCount.stringValue isEqual:@"2 of 3"]) return;
            [_smokeChecks addObject:@"Command-G also works while the Chromium page has focus"];
            [self findSmokeKey:@"f" code:3 flags:NSEventModifierFlagCommand]; _smokeStep=8; break;
        case 8:
            if (!NSEqualRanges(((NSTextView *)_findField.currentEditor).selectedRange,NSMakeRange(0,1))) {
                [self smokeFinish:@"Command-F did not select the existing search"]; return;
            }
            [self findSmokeKey:@"z" code:6 flags:0]; _smokeStep=9; break;
        case 9:
            if (![_findField.stringValue isEqual:@"z"] || ![_findCount.stringValue isEqual:@"0 of 0"]) return;
            [_smokeChecks addObject:@"Command-F selects the query; replacing it updates the no-match state"];
            [self findSmokeKey:@"\x1b" code:53 flags:0]; _smokeStep=10; break;
        case 10:
            if (_finding || !_findBar.hidden || NSApp.keyWindow!=_activeTab->chrome->NativeWindow()) {
                [self smokeFinish:@"Escape did not close Find and return keyboard focus to the page"]; return;
            }
            [_smokeChecks addObject:@"Escape dismisses Find and restores page keyboard focus"];
            [self navigate:[_smokeURL stringByAppendingString:@"scroll"]]; _smokeStep=22; break;
        case 22:
            if (_activeTab.loading || ![_activeTab.title isEqual:@"Find scroll fixture"]) return;
            _activeTab->chrome->Focus(); _smokeStep=23; break;
        case 23:
            if (NSApp.keyWindow!=_activeTab->chrome->NativeWindow()) return;
            [self findSmokeKey:@"f" code:3 flags:NSEventModifierFlagCommand]; _smokeStep=24; break;
        case 24:
            if (!_finding || !_findField.currentEditor) return;
            [(NSTextView *)_findField.currentEditor insertText:@"visibleanchor" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=25; break;
        case 25:
            if (![_findCount.stringValue isEqual:@"1 of 1"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('near').getBoundingClientRect();const ok=window.scrollY===0&&r.top>=0&&r.bottom<=innerHeight&&!getSelection().toString();document.title=(ok?'ok:25':'wait:25')+' y='+Math.round(scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom);})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:25"]) return;
            [_smokeChecks addObject:@"Already-visible matches do not trigger unnecessary scrolling or mutate selection"];
            [(NSTextView *)_findField.currentEditor insertText:@"farneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=26; break;
        case 26:
            if (![_findCount.stringValue isEqual:@"1 of 2"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('mid').getBoundingClientRect();const ok=scrollY>1000&&r.top>=0&&r.bottom<=innerHeight&&!getSelection().toString();document.title=(ok?'ok:26':'wait:26')+' y='+Math.round(scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom)+' h='+innerHeight;})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:26"]) return;
            [_smokeChecks addObject:@"Typing an offscreen query scrolls the first match into view despite smooth scroll CSS"];
            [self findSmokeKey:@"\r" code:36 flags:0]; _smokeStep=27; break;
        case 27:
            if (![_findCount.stringValue isEqual:@"2 of 2"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('far').getBoundingClientRect();const ok=scrollY>3000&&r.top>=0&&r.bottom<=innerHeight;document.title=(ok?'ok:27':'wait:27')+' y='+Math.round(scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom);})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:27"]) return;
            [self findSmokeKey:@"\r" code:36 flags:NSEventModifierFlagShift]; _smokeStep=28; break;
        case 28:
            if (![_findCount.stringValue isEqual:@"1 of 2"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('mid').getBoundingClientRect();const ok=scrollY>1000&&scrollY<2500&&r.top>=0&&r.bottom<=innerHeight;document.title=(ok?'ok:28':'wait:28')+' y='+Math.round(scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom);})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:28"]) return;
            [_smokeChecks addObject:@"Return and Shift-Return scroll forward and backward between offscreen matches"];
            [(NSTextView *)_findField.currentEditor insertText:@"wideneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=29; break;
        case 29:
            if (![_findCount.stringValue isEqual:@"1 of 1"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('wide').getBoundingClientRect();const ok=scrollX>1000&&r.left>=0&&r.right<=innerWidth&&r.top>=0&&r.bottom<=innerHeight;document.title=(ok?'ok:29':'wait:29')+' x='+Math.round(scrollX)+' l='+Math.round(r.left)+' r='+Math.round(r.right)+' w='+innerWidth;})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:29"]) return;
            [_smokeChecks addObject:@"Horizontally offscreen matches scroll into view"];
            [(NSTextView *)_findField.currentEditor insertText:@"paneneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=30; break;
        case 30:
            if (![_findCount.stringValue isEqual:@"1 of 1"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const p=document.getElementById('pane'),pr=p.getBoundingClientRect(),r=document.getElementById('pane-hit').getBoundingClientRect();const ok=p.scrollTop>500&&r.top>=pr.top&&r.bottom<=pr.bottom&&r.top>=0&&r.bottom<=innerHeight&&r.left>=0&&r.right<=innerWidth;document.title=(ok?'ok:30':'wait:30')+' st='+Math.round(p.scrollTop)+' t='+Math.round(r.top)+' pt='+Math.round(pr.top)+' pb='+Math.round(pr.bottom);})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:30"]) return;
            [_smokeChecks addObject:@"Matches inside nested scrollable containers scroll both the container and page into view"];
            [(NSTextView *)_findField.currentEditor insertText:@"splitneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=31; break;
        case 31:
            if (![_findCount.stringValue isEqual:@"1 of 1"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const p=document.getElementById('pane'),pr=p.getBoundingClientRect(),r=document.getElementById('pane-split').getBoundingClientRect();const ok=p.scrollTop>900&&r.top>=pr.top&&r.bottom<=pr.bottom;document.title=(ok?'ok:31':'wait:31')+' st='+Math.round(p.scrollTop)+' t='+Math.round(r.top)+' pt='+Math.round(pr.top)+' pb='+Math.round(pr.bottom);})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:31"]) return;
            [_smokeChecks addObject:@"Matches split across inline tags inside scrollable containers scroll into view"];
            [(NSTextView *)_findField.currentEditor insertText:@"frameneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=32; break;
        case 32:
            if (![_findCount.stringValue isEqual:@"1 of 1"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const f=document.getElementById('frame'),cw=f.contentWindow,r=f.contentDocument.getElementById('inner').getBoundingClientRect();const ok=cw.scrollY>500&&r.top>=0&&r.bottom<=cw.innerHeight;document.title=(ok?'ok:32':'wait:32')+' fy='+Math.round(cw.scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom)+' fh='+cw.innerHeight;})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:32"]) return;
            [_smokeChecks addObject:@"Matches inside same-origin iframes scroll into view"];
            _activeTab->browser->GetHost()->SetZoomLevel(2.0);
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("window.scrollTo({left:0,top:0,behavior:'instant'});document.title='zoom-ready';","",0);
            _smokeStep=33; break;
        case 33:
            if (![_activeTab.title isEqual:@"zoom-ready"]) return;
            [(NSTextView *)_findField.currentEditor insertText:@"zoomneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=34; break;
        case 34:
            if (![_findCount.stringValue isEqual:@"1 of 1"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('zoomhit').getBoundingClientRect();const ok=scrollY>2000&&r.top>=0&&r.bottom<=innerHeight;document.title=(ok?'ok:34':'wait:34')+' y='+Math.round(scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom)+' h='+innerHeight;})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:34"]) return;
            [_smokeChecks addObject:@"Offscreen matches scroll accurately while page zoom is active"];
            _activeTab->browser->GetHost()->SetZoomLevel(0.0);
            [self closeFind:nil];
            // Also verify the very first find request (identifier 0) on a fresh tab scrolls.
            [self addTabURL:[_smokeURL stringByAppendingString:@"scroll"]]; _smokeStep=36; break;
        case 36:
            if (_activeTab.loading || !_activeTab->browser || ![_activeTab.title isEqual:@"Find scroll fixture"]) return;
            [self find:nil];
            if (!_findField.currentEditor) return;
            [(NSTextView *)_findField.currentEditor insertText:@"farneedle" replacementRange:NSMakeRange(0,_findField.stringValue.length)];
            _smokeStep=37; break;
        case 37:
            if (![_findCount.stringValue isEqual:@"1 of 2"]) return;
            _activeTab->browser->GetMainFrame()->ExecuteJavaScript("(()=>{const r=document.getElementById('mid').getBoundingClientRect();const ok=scrollY>1000&&r.top>=0&&r.bottom<=innerHeight;document.title=(ok?'ok:37':'wait:37')+' y='+Math.round(scrollY)+' t='+Math.round(r.top)+' b='+Math.round(r.bottom);})()","",0);
            if (![_activeTab.title hasPrefix:@"ok:37"]) return;
            [_smokeChecks addObject:@"The very first search in a new tab (request ID 0) scrolls to an offscreen match"];
            [self closeFind:nil];
            [self closeActiveTab:nil]; _smokeStep=38; break;
        case 38:
            if (_closingTabs.count || !_activeTab->browser) return;
            [self navigate:_smokeURL]; _smokeStep=35; break;
        case 35:
            if (_activeTab.loading || ![_activeTab.title isEqual:@"Find fixture"]) return;
            _sidebarVisible=NO; _sidebarReveal=0; [self layout];
            [self focusAddress:nil];
            [self findSmokeKey:@"f" code:3 flags:NSEventModifierFlagCommand]; _smokeStep=11; break;
        case 11:
            if (_addressPanel.visible || !_finding || _findBar.hidden || NSApp.keyWindow!=_window || !_findField.currentEditor) {
                [self smokeFinish:@"Command-F from the address editor did not focus Find with the sidebar hidden"]; return;
            }
            [_smokeChecks addObject:@"Command-F works from the address editor with the sidebar hidden"];
            [self findSmokeKey:@"m" code:46 flags:0]; _smokeStep=12; break;
        case 12:
            if (![_findCount.stringValue isEqual:@"1 of 3"]) return;
            for (NSView *view in _findBar.subviews) if ([view.identifier isEqual:@"closeFind"]) [(NSButton *)view performClick:nil];
            _smokeStep=13; break;
        case 13:
            if (_finding || NSApp.keyWindow!=_activeTab->chrome->NativeWindow()) { [self smokeFinish:@"Close Find did not return keyboard focus to the page"]; return; }
            [_smokeChecks addObject:@"The close button dismisses Find and restores page keyboard focus"];
            [self showToolsForTab:_activeTab point:CefPoint()]; _smokeStep=18; break;
        case 18:
            if (!_activeTab.toolsReady || !_activeTab->toolsBrowser) return;
            [_window makeKeyAndOrderFront:nil]; _activeTab->toolsBrowser->GetHost()->SetFocus(true);
            _smokeStep=19; break;
        case 19: {
            NSResponder *responder=_window.firstResponder;
            if (![responder isKindOfClass:NSView.class] || ![(NSView *)responder isDescendantOf:_toolsPanel]) return;
            NSEvent *key=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagCommand
                timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:_window.windowNumber context:nil
                characters:@"f" charactersIgnoringModifiers:@"f" isARepeat:NO keyCode:3];
            if ([self handleFindShortcut:key] || _finding || _window.firstResponder!=responder) {
                [self smokeFinish:@"The page Find shortcut intercepted docked DevTools"]; return;
            }
            [_smokeChecks addObject:@"The page Find shortcut leaves docked DevTools keyboard routing intact"];
            [self applyToolsPosition:@"window"]; _smokeStep=20; break;
        }
        case 20:
            if (!_activeTab.toolsReady || !_activeTab.toolsWindow || !_activeTab->toolsBrowser) return;
            [_activeTab.toolsWindow makeKeyAndOrderFront:nil]; _activeTab->toolsBrowser->GetHost()->SetFocus(true);
            _smokeStep=21; break;
        case 21: {
            if (NSApp.keyWindow!=_activeTab.toolsWindow) return;
            NSResponder *responder=_activeTab.toolsWindow.firstResponder;
            NSEvent *key=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagCommand
                timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:_activeTab.toolsWindow.windowNumber context:nil
                characters:@"f" charactersIgnoringModifiers:@"f" isARepeat:NO keyCode:3];
            if ([self handleFindShortcut:key] || _finding || _activeTab.toolsWindow.firstResponder!=responder) {
                [self smokeFinish:@"The page Find shortcut intercepted the DevTools window"]; return;
            }
            [_smokeChecks addObject:@"The page Find shortcut leaves separate DevTools windows alone"];
            [self smokeFinish:nil]; break;
        }
    }
}
