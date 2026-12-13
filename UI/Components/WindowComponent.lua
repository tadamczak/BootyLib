local Booty = BootyLib
local Window = {}
local projectBackdrop = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12, insets = { left = 4, right = 4, top = 4, bottom = 4 } }
local projectBorder = { edgeFile = projectBackdrop.edgeFile, edgeSize = projectBackdrop.edgeSize, insets = projectBackdrop.insets }
local projectBorderColor = { 0.68, 0.54, 0.27, 1 }
Booty.UI.Internal.Window = Window
Window.MinimizedHeight = Booty.UI.Internal.MinimizedWindowHeight or 30

function Window.ApplyPanelSurface(frame, opacity, skinned)
    opacity = opacity or 1
    frame:SetBackdrop(projectBackdrop)
    frame:SetBackdropColor(0.02, 0.02, 0.02, opacity)
    frame:SetBackdropBorderColor(unpack(projectBorderColor))
    if skinned then
        Booty.UI.Internal.RegisterSkinnedSurface(frame, "panel", projectBackdrop, { 0.02, 0.02, 0.02, opacity }, projectBorderColor)
    end
end

function Window.ApplyProjectBorder(frame)
    frame:SetBackdrop(projectBorder)
    frame:SetBackdropBorderColor(unpack(projectBorderColor))
end

local function ApplyProjectSurfaceOpacity(frame)
    frame:SetBackdropColor(0.015, 0.015, 0.015, frame.bootyProjectBackgroundOpacity or 1)
    frame:SetBackdropBorderColor(projectBorderColor[1], projectBorderColor[2], projectBorderColor[3], frame.bootyProjectBorderOpacity or projectBorderColor[4])
end

function Window.SetProjectSurfaceOpacity(frame, backgroundOpacity, borderOpacity)
    frame.bootyProjectBackgroundOpacity, frame.bootyProjectBorderOpacity = backgroundOpacity, borderOpacity
    ApplyProjectSurfaceOpacity(frame)
end

function Window.ApplyProjectSurface(frame, scale, centeredOwner, backgroundOpacity, borderOpacity)
    -- Registered dropdowns may already own a skinned nine-slice. Hide it before
    -- applying the native project border, including after a skin change.
    frame.bootyUseNativeSurface = true
    if Booty.UI.Internal.SetSurfaceCompact then Booty.UI.Internal.SetSurfaceCompact(frame, false) end
    local backdrop=projectBackdrop
    if scale and scale~=1 then
        backdrop=frame.bootyScaledProjectBackdrop
        if not backdrop then backdrop={};for key,value in pairs(projectBackdrop) do backdrop[key]=value end;frame.bootyScaledProjectBackdrop=backdrop end
        backdrop.edgeSize=projectBackdrop.edgeSize*scale
    end
    frame:SetBackdrop(backdrop)
    if centeredOwner then
        -- A native backdrop grows inward from its outer bounds. Offset those
        -- bounds by half its actual edge size to keep the rail axes stationary.
        local offset=backdrop.edgeSize/2
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT",centeredOwner,"TOPLEFT",-offset,offset)
        frame:SetPoint("BOTTOMRIGHT",centeredOwner,"BOTTOMRIGHT",offset,-offset)
    end
    if backgroundOpacity ~= nil or borderOpacity ~= nil then
        Window.SetProjectSurfaceOpacity(frame, backgroundOpacity, borderOpacity)
    else
        ApplyProjectSurfaceOpacity(frame)
    end
end

local contentBackdrop = {
    bgFile = projectBackdrop.bgFile, edgeFile = projectBackdrop.edgeFile,
    tile = true, tileSize = 8, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local footerBackdrop = { bgFile = projectBackdrop.bgFile, edgeFile = projectBackdrop.edgeFile, edgeSize = 12 }
local contentColor = { 0.025, 0.022, 0.018, 0.99 }
local contentBorderColor = { 0.36, 0.36, 0.34, 1 }

function Window.ApplyContentSurface(frame, footer)
    local backdrop = footer and footerBackdrop or contentBackdrop
    Booty.UI.Internal.RegisterSkinnedSurface(frame, "content", backdrop, contentColor, contentBorderColor)
end

function Window.ApplyFittedContentSurface(frame, owner)
    -- Blank host pages can return zero values. Pass explicit nil in that case.
    local backdrop = owner:GetBackdrop()
    frame:SetBackdrop(backdrop)
    frame:SetBackdropColor(unpack(contentColor))
    frame:SetBackdropBorderColor(unpack(contentBorderColor))
end

function Window.ApplyResizableProjectSurface(frame, edgeSize, artworkSuppliesBorder, color)
    local backdrop = frame.bootyResizableProjectBackdrop
    if not backdrop then
        backdrop = { tile = projectBackdrop.tile, tileSize = projectBackdrop.tileSize, insets = projectBackdrop.insets }
        frame.bootyResizableProjectBackdrop = backdrop
    end
    backdrop.edgeSize = edgeSize
    backdrop.edgeFile = not artworkSuppliesBorder and edgeSize ~= 0 and projectBackdrop.edgeFile or nil
    backdrop.bgFile = not artworkSuppliesBorder and projectBackdrop.bgFile or nil
    frame:SetBackdrop(backdrop)
    frame:SetBackdropColor(0.015, 0.015, 0.015, 1)
    frame:SetBackdropBorderColor(unpack(color or projectBorderColor))
end

local function CreateHeaderArtwork(window, titleBar, content, source)
    local UI = Booty.UI.Internal
    local bounds = UI.CreateContainer(nil, content)
    -- The artwork is a child of content, so window chrome needs the next level.
    if UI.WindowStack then UI.WindowStack.SetRelativeLevel(titleBar, 3)
    else titleBar:SetFrameLevel(bounds:GetFrameLevel() + 1) end

    local artwork = UI.CreateTexture(bounds, nil, "BACKGROUND")
    artwork:SetAllPoints(bounds)
    local layoutFade = UI.CreateArtworkFade(bounds, artwork, true)

    local current, lastWidth, lastHeight
    local function UpdateLayout()
        local width, height = UI.GetFrameSpan(bounds)
        if not current or not width or not height or width <= 0 or height <= 0
            or width == lastWidth and height == lastHeight then return end
        if current.cover then
            UI.SetAspectCoverTexCoord(artwork, width, height, 0, current.uvRight or 1, 0, current.uvBottom or 1)
        end
        if current.fade == false then layoutFade(0, 0) else layoutFade(width, height) end
        lastWidth, lastHeight = width, height
    end
    window.RefreshHeaderArtwork = function()
        local selected = source.resolve and source.resolve() or source
        if selected ~= current then
            current = selected
            if selected.color then
                UI.SetTextureFill(artwork, unpack(selected.color))
                artwork:SetTexCoord(0, 1, 0, 1)
            else
                UI.SetTextureSource(artwork, selected.path, 0, selected.uvRight or 1, 0, selected.uvBottom or 1)
            end
            local tint = selected.tint or 1
            artwork:SetVertexColor(tint, tint, tint, 1)
            artwork.bootyImageAspect = selected.aspect
            lastWidth, lastHeight = nil, nil
        end
        UpdateLayout()
    end
    bounds:SetScript("OnSizeChanged", UpdateLayout)
    bounds:SetScript("OnShow", UpdateLayout)
    window.BindHeaderArtwork = function(separatorOwner)
        bounds:ClearAllPoints()
        bounds:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -4)
        bounds:SetPoint("BOTTOMRIGHT", separatorOwner, "BOTTOMRIGHT", 0, 0)
        window.RefreshHeaderArtwork()
    end
    window.headerArtwork = artwork
    return UpdateLayout
end

function Window.SetCompactTitleFont(title)
    local font, _, flags = title:GetFont()
    local size = Booty.UI.Internal.HeadingSizes[3] - 1
    title:SetFont(font, size, flags)
    return size
end

function Window.Create(options)
    local view
    local window = Booty.UI.Internal.CreateContainer(options.name, UIParent)
    window:SetWidth(780); window:SetHeight(620)
    window:SetPoint("CENTER", UIParent, "CENTER", 40, 10)
    window:SetFrameStrata("FULLSCREEN_DIALOG"); window:SetFrameLevel(200); window:SetMovable(true); window:SetResizable(true)
    if window.SetClampedToScreen then window:SetClampedToScreen(true) end
    window:SetMinResize(350, 420); window:SetMaxResize(1100, 760)
    window:EnableMouse(true); window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function() this:StartMoving() end)
    window:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
    local windowBackdrop = projectBackdrop
    Window.ApplyProjectSurface(window)

    local titleBar = Booty.UI.Internal.CreateContainer(nil, window)
    titleBar:SetFrameLevel(window:GetFrameLevel() + 1)
    local titleBarHeight = options.titleBarHeight or (options.plainHeader and 26 or (options.compact and 28 or 36))
    local function ApplyTitleBarGeometry(minimized)
        local inset = (minimized or options.plainHeader) and -4 or -8
        titleBar:ClearAllPoints(); titleBar:SetPoint("TOPLEFT", window, "TOPLEFT", 4, inset); titleBar:SetPoint("TOPRIGHT", window, "TOPRIGHT", -4, inset)
        titleBar:SetHeight(minimized and (Window.MinimizedHeight - 8) or titleBarHeight)
    end
    ApplyTitleBarGeometry(false)
    if not options.plainHeader then
        Booty.UI.Internal.RegisterSkinnedSurface(titleBar, "title", { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }, { 0.025, 0.022, 0.018, 0.98 }, { 0.42, 0.42, 0.40, 1 })
    end
    local title = Booty.UI.Internal.CreateHeading(titleBar, "", options.compact and 3 or 1, "gold", options.icon or "settings")
    if options.titleFontDelta then
        local font, size, flags = title:GetFont()
        title:SetFont(font, size + options.titleFontDelta, flags)
    elseif options.compact then Window.SetCompactTitleFont(title) end
    title:SetPoint("LEFT", titleBar, "LEFT", options.plainHeader and 4 or 8, 0)
    title:SetText(options.title)
    local close = Booty.UI.Internal.CreateWindowButton(titleBar, nil, "close")
    close:SetPoint("RIGHT", titleBar, "RIGHT", -4, 0)
    local minimize = Booty.UI.Internal.CreateWindowButton(titleBar, nil, "minimize")
    minimize:SetPoint("RIGHT", close, "LEFT", -4, 0)
    if options.windowButtonSize then
        close:SetWidth(options.windowButtonSize); close:SetHeight(options.windowButtonSize)
        minimize:SetWidth(options.windowButtonSize); minimize:SetHeight(options.windowButtonSize)
    end
    local settings
    if options.onSettings then
        settings = Booty.UI.Internal.CreateSettingsButton(titleBar)
        settings:SetPoint("RIGHT", minimize, "LEFT", -4, 0)
        settings:SetScript("OnClick", function() return options.onSettings(window) end)
        Booty.UI.Internal.AttachTooltip(settings, "Settings", "Open settings for this addon.")
        title:SetPoint("RIGHT", settings, "LEFT", -6, 0)
    end
    local content = Booty.UI.Internal.CreateContainer(nil, window)
    content:SetFrameLevel(window:GetFrameLevel() + 1)
    content:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0); content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, options.compact and 4 or 14)
    content.bootyUseNativeSurface = false
    Booty.UI.Internal.RegisterSkinnedSurface(content, "content", options.plainHeader and windowBackdrop or { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } }, { 0.02, 0.02, 0.02, 1 }, options.plainHeader and {0.68,0.54,0.27,1} or { 0.36, 0.36, 0.34, 1 })
    if options.plainHeader then Booty.UI.Internal.JoinSurfaceEdges(content, true, false) end
    local resizeHeaderArtwork
    if options.headerArtwork then resizeHeaderArtwork = CreateHeaderArtwork(window, titleBar, content, options.headerArtwork) end
    local resize = Booty.UI.Internal.CreateResizeGrip(window)
    if options.compact then
        resize.texture:Hide(); resize:ClearAllPoints(); resize:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 0)
    end
    resize:SetFrameLevel(window:GetFrameLevel() + 1); resize:EnableMouse(true)
    Booty.UI.Internal.AttachTooltip(resize, "Resize Settings", "Drag to change the window size.")
    resize:SetScript("OnMouseDown", function() window:StartSizing("BOTTOMRIGHT") end)
    resize:SetScript("OnMouseUp", function() window:StopMovingOrSizing(); if view then options.update(view) end end)

    resize:SetScript("OnHide", function() window:StopMovingOrSizing() end)

    local function RememberTop()
        if options.minimizedWidth then
            local left = window.GetLeft and window:GetLeft()
            local top = window.GetTop and window:GetTop()
            if left and top then window.bootyCompactLeft, window.bootyCompactTop = left, top end
        end
    end
    local function ResizeKeepingTop(width, height)
        RememberTop()
        if options.minimizedWidth then
            if window.bootyCompactLeft and window.bootyCompactTop then
                window:ClearAllPoints(); window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", window.bootyCompactLeft, window.bootyCompactTop)
            end
        end
        window:SetWidth(width); window:SetHeight(height)
    end
    local function ApplyResizeBounds(desiredWidth, desiredHeight)
        local screenWidth = (UIParent.GetWidth and UIParent:GetWidth()) or 1100
        local screenHeight = (UIParent.GetHeight and UIParent:GetHeight()) or 760
        local maximumWidth = math.max(320, math.min(1100, screenWidth - 32))
        local maximumHeight = math.max(260, math.min(760, screenHeight - 32))
        local minimumWidth = math.min(350, maximumWidth)
        local minimumHeight = math.min(420, maximumHeight)
        window:SetMinResize(minimumWidth, minimumHeight); window:SetMaxResize(maximumWidth, maximumHeight)
        local width = math.max(minimumWidth, math.min(maximumWidth, desiredWidth or window:GetWidth()))
        local height = math.max(minimumHeight, math.min(maximumHeight, desiredHeight or window:GetHeight()))
        if width ~= window:GetWidth() or height ~= window:GetHeight() then ResizeKeepingTop(width, height) end
    end
    window:SetScript("OnSizeChanged", function()
        if window.minimized or not window:IsVisible() then return end
        if resizeHeaderArtwork then resizeHeaderArtwork() end
        if view then options.update(view) end
    end)

    local function CloseWindow() RememberTop(); window:Hide() end
    close:SetScript("OnClick", CloseWindow)
    minimize:SetScript("OnClick", function()
        if not view then return end
        if window.minimized then
            window.minimized = false
            ApplyTitleBarGeometry(false)
            if options.minimizedWidth then ApplyResizeBounds(window.expandedWidth, window.expandedHeight)
            else window:SetHeight(window.expandedHeight or 620) end
            content:Show(); resize:Show(); view.viewport:Show(); Booty.UI.Internal.SetWindowButtonAction(minimize, "minimize")
            options.update(view)
        else
            window.minimized = true; window.expandedHeight = window:GetHeight(); window.expandedWidth = window:GetWidth()
            window:SetScript("OnUpdate", nil)
            view.viewport:Hide(); content:Hide(); resize:Hide()
            local height = Window.MinimizedHeight
            ApplyTitleBarGeometry(true)
            if options.minimizedWidth then
                local width = math.min(options.minimizedWidth, UIParent:GetWidth() - 16)
                window:SetMinResize(width, height); window:SetMaxResize(width, height)
                ResizeKeepingTop(width, height)
            else window:SetHeight(height) end
            Booty.UI.Internal.SetWindowButtonAction(minimize, "maximize")
        end
    end)
    local function FinishOpen()
        window:SetScript("OnUpdate", nil)
        if not window:IsVisible() or not view or window.minimized then return end
        view.viewport:SetScrollChild(view.page)
        view.page:Show()
        options.update(view)
        if view.viewport.UpdateScrollChildRect then view.viewport:UpdateScrollChildRect() end
    end
    window:SetScript("OnHide", function() window:SetScript("OnUpdate", nil) end)
    window.Open = function()
        ApplyTitleBarGeometry(false)
        if not view then return end
        if window:IsVisible() then
            if window.minimized then minimize:GetScript("OnClick")() end
            window:Raise()
            return
        end
        local minimized = window.minimized
        window.minimized = false
        ApplyResizeBounds(minimized and window.expandedWidth or nil, minimized and window.expandedHeight or nil)
        content:Show(); resize:Show(); Booty.UI.Internal.SetWindowButtonAction(minimize, "minimize")
        window:Show(); view.viewport:SetVerticalScroll(0); view.viewport:Show()
        if view.scrollBar then view.scrollBar:SetValue(0) end
        if options.refresh then options.refresh(view) end
        options.update(view)
        window:SetScript("OnUpdate", FinishOpen)
    end
    window.Toggle = function() if window:IsVisible() then CloseWindow() else window.Open() end end
    window.AttachView = function(settingsView)
        view = settingsView
        view.viewport.bootyWidthOwner = window
        view.viewport.bootyWidthInset = options.viewportWidthInset
        view.viewport.bootyHeightOwner = window
        view.viewport.bootyHeightInset = options.viewportHeightInset
        options.attach(view, content)
        view.viewport:Hide()
    end
    window.titleBar = titleBar
    window.title = title
    window.closeButton = close
    window.minimizeButton = minimize
    window.settingsButton = settings
    window.content = content
    window.resizeGrip = resize
    window.ApplyResizeBounds = ApplyResizeBounds
    window:Hide()
    if Booty.UI.Internal.WindowStack then Booty.UI.Internal.WindowStack.Register(window, {owner = options.owner}) end
    return window
end

-- Attached panels inherit visibility from their feature page and follow the owner's anchors.
function Window.CreateAttached(parent, owner, width, height, onClose)
    local C = Booty.UI.Internal
    local frame = C.CreateContainer(nil, parent)
    frame:SetWidth(width); frame:SetHeight(height)
    frame:SetPoint("TOPLEFT", owner, "TOPRIGHT", 0, 0)
    frame:SetBackdrop(projectBackdrop)
    frame:SetBackdropColor(0.015, 0.015, 0.015, 1)
    frame:SetBackdropBorderColor(0.68, 0.54, 0.27, 1)
    frame:SetFrameStrata(owner:GetFrameStrata()); frame:SetFrameLevel(owner:GetFrameLevel() + 30)
    frame:EnableMouse(true)
    frame.close = C.CreateWindowButton(frame, nil, "close")
    frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
    frame.close:SetScript("OnClick", function() frame:Hide(); if onClose then onClose() end end)
    frame:Hide()
    if C.WindowStack then C.WindowStack.Register(frame, {owner = owner}) end
    return frame
end

-- Compact project dialog chrome shared by feature dialogs.
function Window.StyleProjectDialog(frame, iconKey, compactHeader)
    local UI = Booty.UI.Internal
    Window.ApplyProjectSurface(frame)
    UI.RegisterSkinCallback(function() Window.ApplyProjectSurface(frame) end)
    frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    local dividerTop = compactHeader and 26 or 24
    local titleCenter = -(4 + dividerTop) / 2
    if frame.title then
        UI.SetHeadingIcon(frame.title, iconKey or frame.title.bootyHeadingIconKey or "info")
        local titleSize = Window.SetCompactTitleFont(frame.title)
        frame.title:SetTextColor(unpack(UI.Theme.colors.goldText))
        -- Center the caption and icon between the outer inset and separator.
        if frame.title.bootyHeadingIcon then frame.title.bootyHeadingIconInset = compactHeader and UI.HeadingSizes[3] + 6 or 19 end
        frame.title:ClearAllPoints(); frame.title:SetPoint("LEFT", frame, "TOPLEFT", 8, titleCenter)
        frame.title:SetPoint("RIGHT", frame, "TOPRIGHT", -42, titleCenter)
        frame.title:SetHeight(titleSize); frame.title:SetJustifyH("LEFT"); frame.title:SetJustifyV("MIDDLE")
    end
    frame.projectDivider = UI.CreateContainer(nil, frame)
    frame.projectDivider:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -dividerTop)
    frame.projectDivider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -dividerTop); frame.projectDivider:SetHeight(4)
    UI.RegisterSkinnedSurface(frame.projectDivider, "content", nil, {0,0,0,0}, {0.68,0.54,0.27,1})
    UI.JoinSurfaceEdges(frame.projectDivider, true, false)
    if frame.close then
        frame.close:ClearAllPoints(); frame.close:SetPoint("RIGHT", frame, "TOPRIGHT", compactHeader and -8 or -6, titleCenter)
        if compactHeader then frame.close:SetWidth(16); frame.close:SetHeight(16) end
    end
    if UI.WindowStack then UI.WindowStack.Register(frame) end
end

function Window.CreateProjectConfirmation(name, title, action, iconKey, options)
    local UI = Booty.UI.Internal
    local frame = UI.CreateConfirmation(name, options)
    frame.title:SetText(title); Window.StyleProjectDialog(frame, iconKey or "info")
    frame:SetWidth(320); frame:SetHeight(118)
    frame.label:ClearAllPoints(); frame.label:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -38)
    frame.label:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -38); frame.label:SetHeight(36)
    frame.label:SetJustifyH("CENTER"); frame.label:SetJustifyV("MIDDLE")
    frame.no:SetText("Cancel"); frame.yes:SetText(action)
    frame.no:ClearAllPoints(); frame.no:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -116, 12)
    frame.yes:ClearAllPoints(); frame.yes:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    frame.no:SetWidth(96); frame.yes:SetWidth(96)
    UI.AttachGoldHoverBorder(frame.no, 0.35, 0.35, 0.35, 1)
    UI.AttachGoldHoverBorder(frame.yes, 0.35, 0.35, 0.35, 1)
    frame.no:ClearAllPoints(); frame.no:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -112, 8)
    frame.yes:ClearAllPoints(); frame.yes:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 8)
    local open = frame.Open
    frame.Open = function(self, message, onYes, onNo)
        open(self, message, onYes, onNo)
        self.label:SetText(message)
        local textHeight = math.max(32, UI.MeasureTextHeight(self.label, self:GetWidth() - 16))
        self.label:SetHeight(textHeight)
        self:SetHeight(textHeight + 78)
    end
    return frame
end

-- The caller owns persistence and content layout; resizing never scales fonts.
function Window.MakeResizable(frame, options)
    frame:SetResizable(true);frame:SetMinResize(options.minWidth,options.minHeight)
    local grip=Booty.UI.Internal.CreateResizeGrip(frame);frame.resizeGrip=grip
    local busy
    local function Layout()
        if busy then return end;busy=true
        if frame.LayoutContent then frame:LayoutContent(frame:GetWidth(),frame:GetHeight()) end
        busy=nil
    end
    frame:SetScript("OnSizeChanged",Layout)
    grip:SetScript("OnMouseDown",function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp",function()
        frame:StopMovingOrSizing();Layout()
        if options.save then options.save(frame:GetWidth(),frame:GetHeight()) end
    end)
    grip:SetScript("OnHide",function() frame:StopMovingOrSizing() end)
    if options.width and options.height then frame:SetWidth(math.max(options.minWidth,options.width));frame:SetHeight(math.max(options.minHeight,options.height)) end
end
