// Exercise the docked DevTools resize divider with real window-space drag events.
- (void)smokeDragToolsBy:(NSPoint)delta {
    NSPoint start=[_toolsResizeHandle convertPoint:NSMakePoint(NSMidX(_toolsResizeHandle.bounds),NSMidY(_toolsResizeHandle.bounds)) toView:nil];
    NSPoint end=NSMakePoint(start.x+delta.x,start.y+delta.y);
    NSEvent *(^event)(NSEventType,NSPoint)=^NSEvent *(NSEventType type,NSPoint point) {
        return [NSEvent mouseEventWithType:type location:point modifierFlags:0 timestamp:0 windowNumber:self.window.windowNumber context:nil eventNumber:2 clickCount:1 pressure:1];
    };
    [_toolsResizeHandle mouseDown:event(NSEventTypeLeftMouseDown,start)];
    [_toolsResizeHandle mouseDragged:event(NSEventTypeLeftMouseDragged,end)];
    [_toolsResizeHandle mouseUp:event(NSEventTypeLeftMouseUp,end)];
}
- (BOOL)smokeToolsHandleReady:(BOOL)horizontal inverted:(BOOL)inverted label:(NSString *)label {
    if (_toolsResizeHandle.hidden || _toolsResizeHandle.horizontal!=horizontal || _toolsResizeHandle.inverted!=inverted ||
        ![_toolsResizeHandle.accessibilityRole isEqual:NSAccessibilitySplitterRole] ||
        ![_toolsResizeHandle.accessibilityLabel isEqual:label]) {
        [self smokeFinish:@"DevTools resize handle state or accessibility metadata is incorrect"]; return NO;
    }
    NSRect pageInRoot=[_viewportContainer convertRect:_pageHost.frame toView:_root];
    NSRect toolsInRoot=[_viewportContainer convertRect:_toolsPanel.frame toView:_root];
    NSRect expectedPage=[_window convertRectToScreen:[_root convertRect:pageInRoot toView:nil]];
    NSWindow *page=_activeTab->chrome?_activeTab->chrome->NativeWindow():nil;
    if (!NSEqualRects(_activeTab.toolsContainer.frame,_toolsPanel.bounds) ||
        !NSEqualRects(_viewportContainer.frame,NSInsetRect(_viewportBackdrop.frame,16,16)) ||
        !NSEqualRects(_viewportContainer.frame,NSUnionRect(pageInRoot,toolsInRoot)) ||
        (page && !NSEqualRects(page.frame,expectedPage))) {
        [self smokeFinish:@"DevTools resize handle broke viewport geometry or page child-window alignment"]; return NO;
    }
    NSPoint center=NSMakePoint(NSMidX(_toolsResizeHandle.bounds),NSMidY(_toolsResizeHandle.bounds));
    NSPoint rootPoint=[_toolsResizeHandle convertPoint:center toView:_root];
    NSPoint screenPoint=[_window convertPointToScreen:[_toolsResizeHandle convertPoint:center toView:nil]];
    NSView *hit=[_root.superview hitTest:[_toolsResizeHandle convertPoint:center toView:_root.superview.superview]];
    if (hit!=_toolsResizeHandle || NSPointInRect(rootPoint,pageInRoot) || NSPointInRect(rootPoint,toolsInRoot) ||
        (page && NSPointInRect(screenPoint,page.frame))) {
        [self smokeFinish:@"DevTools resize handle is occluded or not hit-testable"]; return NO;
    }
    NSView *cefView=_activeTab.toolsContainer.subviews.firstObject;
    if (!_activeTab.toolsContainer.wantsLayer || !_activeTab.toolsContainer.layer.masksToBounds) {
        [self smokeFinish:@"Docked DevTools container is not clipped"]; return NO;
    }
    if (cefView && !NSEqualRects(cefView.frame,_activeTab.toolsContainer.bounds)) {
        [self smokeFinish:@"DevTools child view did not resize with its panel"]; return NO;
    }
    CACornerMask all=kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner|kCALayerMinXMaxYCorner|kCALayerMaxXMaxYCorner;
    if (_viewportContainer.layer.cornerRadius!=8 || _viewportContainer.layer.maskedCorners!=all || !_viewportContainer.layer.masksToBounds ||
        _pageHost.layer.cornerRadius!=0 || _toolsPanel.layer.cornerRadius!=0) {
        [self smokeFinish:@"Docked viewport container or inner panes have unexpected corner rounding"]; return NO;
    }
    if (page) {
        BOOL flipped=page.contentView.layer.contentsAreFlipped;
        CACornerMask expectedMask=all;
        if ([_toolsPosition isEqual:@"right"]) expectedMask=kCALayerMinXMinYCorner|kCALayerMinXMaxYCorner;
        else if ([_toolsPosition isEqual:@"left"]) expectedMask=kCALayerMaxXMinYCorner|kCALayerMaxXMaxYCorner;
        else expectedMask=flipped?(kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner):(kCALayerMinXMaxYCorner|kCALayerMaxXMaxYCorner);
        if (page.contentView.layer.cornerRadius!=8 || page.contentView.layer.maskedCorners!=expectedMask || !page.contentView.layer.masksToBounds ||
            page.styleMask!=NSWindowStyleMaskBorderless) {
            [self smokeFinish:@"Page child window corners do not match the docked DevTools position"]; return NO;
        }
    }
    return YES;
}
- (BOOL)smokeResizeBottomDevTools {
    if (![self smokeToolsHandleReady:YES inverted:NO label:@"DevTools height"]) return NO;
    double minH=0, maxH=0;
    CGFloat available=MAX(0,NSHeight([self viewportContentRect])-SLToolsDividerSize);
    SLDevToolsSplit(_toolsHeight,available,NO,&minH,&maxH);
    CGFloat start=NSHeight(_toolsPanel.frame);
    [self smokeDragToolsBy:NSMakePoint(0,120)];
    if (NSHeight(_toolsPanel.frame)!=MIN(maxH,start+120) || ![self smokeToolsHandleReady:YES inverted:NO label:@"DevTools height"]) {
        [self smokeFinish:@"Dragging the bottom DevTools divider upward did not grow DevTools"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(0,5000)];
    if (NSHeight(_toolsPanel.frame)!=maxH || NSHeight(_pageHost.frame)!=available-maxH) {
        [self smokeFinish:@"Bottom DevTools maximum height bound was not enforced"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(0,-5000)];
    if (NSHeight(_toolsPanel.frame)!=minH) {
        [self smokeFinish:@"Bottom DevTools minimum height bound was not enforced"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(0,280-minH)];
    [self smokeDragToolsBy:NSZeroPoint];
    if (NSHeight(_toolsPanel.frame)!=280 || _toolsHeight!=280 || ![self smokeToolsHandleReady:YES inverted:NO label:@"DevTools height"]) {
        [self smokeFinish:@"Bottom DevTools did not retain its resized height"]; return NO;
    }
    [self captureView:_root filename:@"docked-devtools-bottom.png"];
    return YES;
}
- (BOOL)smokeResizeRightDevTools {
    if (![self smokeToolsHandleReady:NO inverted:YES label:@"DevTools width"]) return NO;
    double minW=0, maxW=0;
    CGFloat available=MAX(0,NSWidth([self viewportContentRect])-SLToolsDividerSize);
    SLDevToolsSplit(_toolsWidth,available,YES,&minW,&maxW);
    [self smokeDragToolsBy:NSMakePoint(-180,0)];
    if (NSWidth(_toolsPanel.frame)!=MIN(maxW,600) || ![self smokeToolsHandleReady:NO inverted:YES label:@"DevTools width"]) {
        [self smokeFinish:@"Dragging the right DevTools divider left did not grow DevTools"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(-5000,0)];
    if (NSWidth(_toolsPanel.frame)!=maxW || NSWidth(_pageHost.frame)!=available-maxW) {
        [self smokeFinish:@"Right DevTools maximum width bound was not enforced"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(5000,0)];
    if (NSWidth(_toolsPanel.frame)!=minW) {
        [self smokeFinish:@"Right DevTools minimum width bound was not enforced"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(-(580-minW),0)];
    if (NSWidth(_toolsPanel.frame)!=580 || _toolsWidth!=580) {
        [self smokeFinish:@"Right DevTools did not land on the requested width"]; return NO;
    }
    [_toolsResizeHandle accessibilityPerformIncrement];
    if (NSWidth(_toolsPanel.frame)!=596) { [self smokeFinish:@"Right DevTools splitter increment moved the wrong way"]; return NO; }
    [_toolsResizeHandle accessibilityPerformDecrement];
    if (NSWidth(_toolsPanel.frame)!=580) { [self smokeFinish:@"Right DevTools splitter decrement moved the wrong way"]; return NO; }
    NSRect original=_window.frame;
    [_window setFrame:NSMakeRect(original.origin.x,original.origin.y,760,500) display:YES]; [self layout];
    double smallMin=0, smallMax=0;
    SLDevToolsSplit(_toolsWidth,MAX(0,NSWidth([self viewportContentRect])-SLToolsDividerSize),YES,&smallMin,&smallMax);
    if (NSWidth(_toolsPanel.frame)!=smallMax || _toolsWidth!=580) {
        [_window setFrame:original display:YES]; [self layout];
        [self smokeFinish:@"Shrinking the window did not clamp DevTools while preserving its preferred width"]; return NO;
    }
    [self smokeDragToolsBy:NSZeroPoint];
    if (_toolsWidth!=580) {
        [_window setFrame:original display:YES]; [self layout];
        [self smokeFinish:@"Clicking a clamped DevTools divider overwrote the preferred width"]; return NO;
    }
    [_window setFrame:original display:YES]; [self layout];
    if (NSWidth(_toolsPanel.frame)!=580) {
        [self smokeFinish:@"Restoring the window did not restore the preferred DevTools width"]; return NO;
    }
    [_window setFrame:NSMakeRect(original.origin.x,original.origin.y,760,500) display:YES]; [self layout];
    [self smokeDragToolsBy:NSMakePoint(20,0)];
    CGFloat shrunk=NSWidth(_toolsPanel.frame);
    [_window setFrame:original display:YES]; [self layout];
    if (shrunk!=MAX(smallMin,smallMax-20)) {
        [self smokeFinish:@"Dragging a clamped DevTools divider did not start from its displayed size"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(-(580-NSWidth(_toolsPanel.frame)),0)];
    if (NSWidth(_toolsPanel.frame)!=580 || _toolsWidth!=580) {
        [self smokeFinish:@"Restoring right DevTools width to 580 failed"]; return NO;
    }
    [self captureView:_root filename:@"docked-devtools-right.png"];
    return YES;
}
- (BOOL)smokeResizeLeftDevTools {
    if (![self smokeToolsHandleReady:NO inverted:NO label:@"DevTools width"]) return NO;
    if (NSWidth(_toolsPanel.frame)!=580) { [self smokeFinish:@"Left dock did not preserve the resized side DevTools width"]; return NO; }
    [self smokeDragToolsBy:NSMakePoint(40,0)];
    if (NSWidth(_toolsPanel.frame)!=620 || _toolsWidth!=620) {
        [self smokeFinish:@"Dragging the left DevTools divider right did not grow DevTools"]; return NO;
    }
    [self smokeDragToolsBy:NSMakePoint(-40,0)];
    if (NSWidth(_toolsPanel.frame)!=580 || _toolsWidth!=580 || ![self smokeToolsHandleReady:NO inverted:NO label:@"DevTools width"]) {
        [self smokeFinish:@"Dragging the left DevTools divider back failed"]; return NO;
    }
    [self captureView:_root filename:@"docked-devtools-left.png"];
    return YES;
}
