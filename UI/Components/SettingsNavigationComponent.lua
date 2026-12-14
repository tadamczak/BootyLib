local UI = BootyLib.UI.Internal
local serial = 0
local rowPadding, rowIndent, toggleWidth, toggleGap = 10, 10, 14, 4
local wallBackdrop = {
    bgFile = "Interface\\AddOns\\BootyLib\\Textures\\SettingsStoneWall.tga",
    tile = true,
    tileSize = 384,
}
local wallTint, wallSideOpacity, wallEndOpacity = 0.82, 0.65, 0.45
local graphitePath = "Interface\\AddOns\\BootyLib\\Textures\\GraphiteBackground.tga"

local function CreateWallShade(frame, axis, firstCorner, secondCorner, startAlpha, endAlpha)
    local shade = UI.CreateTexture(frame, nil, "ARTWORK")
    shade:SetTexture("Interface\\Buttons\\WHITE8X8")
    shade:SetGradientAlpha(axis, 0, 0, 0, startAlpha, 0, 0, 0, endAlpha)
    shade:SetPoint(firstCorner, frame, firstCorner, 0, 0)
    shade:SetPoint(secondCorner, frame, secondCorner, 0, 0)
    return shade
end

function UI.CreateStoneWall(parent)
    local wall = UI.CreateContainer(nil, parent)
    if UI.WindowStack then UI.WindowStack.SetRelativeLevel(wall, 0)
    else wall:SetFrameLevel(parent:GetFrameLevel()) end
    wall:SetBackdrop(wallBackdrop)
    wall:SetBackdropColor(wallTint, wallTint, wallTint, 1)
    local left = CreateWallShade(wall, "HORIZONTAL", "TOPLEFT", "BOTTOMLEFT", wallSideOpacity, 0)
    local right = CreateWallShade(wall, "HORIZONTAL", "TOPRIGHT", "BOTTOMRIGHT", 0, wallSideOpacity)
    local top = CreateWallShade(wall, "VERTICAL", "TOPLEFT", "TOPRIGHT", 0, wallEndOpacity)
    local bottom = CreateWallShade(wall, "VERTICAL", "BOTTOMLEFT", "BOTTOMRIGHT", wallEndOpacity, 0)
    local function LayoutShades()
        local width, height = UI.GetFrameSpan(wall)
        local sideDepth = math.min(64, math.max(0, width or 0) / 6)
        local endDepth = math.min(90, math.max(0, height or 0) / 4)
        left:SetWidth(sideDepth); right:SetWidth(sideDepth)
        top:SetHeight(endDepth); bottom:SetHeight(endDepth)
    end
    wall:SetScript("OnSizeChanged", LayoutShades)
    return wall, LayoutShades
end

function UI.CreateSettingsSection(parent,text,onToggle)
    local row=UI.CreateControl(nil,parent);row:SetHeight(26)
    row.label=UI.CreateHeading(row,text,3,"gold")
    row.label:SetPoint("LEFT",row,"LEFT",8,0);row.label:SetJustifyH("LEFT")
    local fill=UI.CreateTexture(row,nil,"BACKGROUND");fill:SetAllPoints(row)
    fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    fill:SetGradientAlpha("HORIZONTAL",0,0,0,0.42,0,0,0,0)
    row.indicator=UI.CreateComponentLabel(row,"-","gold")
    row.indicator:SetPoint("RIGHT",row,"RIGHT",-6,0);row.indicator:SetWidth(16)
    function row:SetExpanded(expanded) self.indicator:SetText(expanded and "-" or "+") end
    row:SetScript("OnClick",onToggle)
    return row
end

-- Settings-only navigation. The host supplies commit/cleanup and field rendering;
-- this owner retains transient selection, expansion and the menu viewport.
function UI.CreateSettingsNavigation(parent, roots, options)
    serial = serial + 1
    local api, selected, query, saved = {}, nil, "", nil
    local initialRoot = options.initialRoot
    local expanded, offsets, rows, parents = {}, {}, {}, {}
    local viewport = UI.CreateScrollFrame("BootySettingsNavigation" .. serial, parent, "UIPanelScrollFrameTemplate")
    local bar = getglobal(viewport:GetName() .. "ScrollBar")
    if bar then UI.ConfigureSettingsScrollBar(bar) end
    local page = UI.CreateContainer(nil, viewport)
    page.bootyTextSizeDelta = -2; page:SetWidth(1); page:SetHeight(1)
    viewport:SetScrollChild(page)
    local backgroundParent = options.backgroundParent or parent
    local menuFill, LayoutWallShade = UI.CreateStoneWall(backgroundParent)
    menuFill:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    menuFill:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    local contentBounds = UI.CreateContainer(nil, backgroundParent)
    contentBounds:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    local graphite = {path = graphitePath, aspect = 16 / 9, uvRight = 896 / 1024, uvBottom = 504 / 512,
        cover = true, fade = "graphite"}
    local setContentArtwork = UI.CreateBoundArtwork(backgroundParent, contentBounds)
    local contentArtwork = graphite
    function api.SetContentArtwork(style)
        contentArtwork = style or graphite
        setContentArtwork(contentArtwork)
    end
    local backgroundMenuWidth
    local divider = UI.CreateTexture(parent, nil, "ARTWORK")
    divider:SetTexture(0.35, 0.35, 0.32, 0.55); divider:SetWidth(1)
    local maximum = 0
    local function Index(nodes, prefix, owner)
        for _, node in ipairs(nodes) do
            local key = tostring(node.productId or node.key)
            node.navigationId = prefix .. string.len(key) .. ":" .. key
            parents[node] = owner
            if node.children then Index(node.children, node.navigationId, node) end
        end
    end
    Index(roots, options.identityPrefix or "")
    local function Enabled(node) return options.isEnabled(node) end
    local function HasChildren(node)
        for _, child in ipairs(node.children) do
            if child.children and child.visible ~= false then return true end
        end
        return false
    end
    local function HasPage(node)
        if options.selectBranch or table.getn(node.children) == 0 then return true end
        for _, child in ipairs(node.children) do
            if not child.children and child.visible ~= false then return true end
        end
        return false
    end
    local function First(nodes)
        local fallback
        for _, node in ipairs(nodes) do
            if node.children and node.visible ~= false and Enabled(node) then
                local page = HasPage(node) and node or First(node.children)
                if page then
                    if node.key ~= "Profile" then return page end
                    fallback = page
                end
            end
        end
        return fallback
    end
    local function Expanded(node) return expanded[node.navigationId] == true end
    local function OpenAncestors(node)
        local changed = false
        local owner = parents[node]
        while owner do
            if not Expanded(owner) then
                expanded[owner.navigationId] = true
                changed = true
            end
            owner = parents[owner]
        end
        return changed
    end
    local function BeforeChange()
        local ok, reason = options.beforeChange()
        if ok == false then error(reason or "Settings cleanup refused.", 0) end
    end
    function api.GetSelected() return selected end
    function api.GetRoots() return roots end
    function api.GetQuery() return query end
    function api.IsExpanded(node) return Expanded(node) end
    local function SelectPage(node, toggle)
        local changed = selected ~= node
        if changed then
            BeforeChange()
            local previousOffset = selected and options.getOffset()
            if options.select then
                local ok, reason = options.select(node)
                if ok == false then return false, reason end
            end
            if selected then offsets[selected.navigationId] = previousOffset end
            selected = node
            options.setOffset(offsets[node.navigationId] or 0)
        end
        local opened = OpenAncestors(node)
        if toggle then expanded[node.navigationId] = not Expanded(node) end
        if changed or opened or toggle then options.refresh() end
        return true
    end
    function api.Select(node)
        if not node or not node.children or not node.navigationId or node.visible == false or not Enabled(node) then return false end
        local page = HasPage(node) and node or First(node.children)
        if not page then return false end
        return SelectPage(page)
    end
    function api.Toggle(node)
        if not Enabled(node) or not HasChildren(node) then return false end
        expanded[node.navigationId] = not Expanded(node)
        options.refresh(); return true
    end
    function api.Expand(node)
        if not Enabled(node) or not HasChildren(node) then return false end
        expanded[node.navigationId]=true;options.refresh();return true
    end
    local function RefreshRow(row)
        local enabled=Enabled(row.node)
        if enabled then row:Enable();row.toggle:Enable() else row:Disable();row.toggle:Disable() end
        row:SetAlpha(enabled and 1 or 0.42)
        local color=enabled and (row.depth==0 or HasChildren(row.node)) and UI.TextColors.gold or enabled and UI.TextColors.white or UI.TextColors.gray
        row.label:SetTextColor(unpack(color))
    end
    function api.RefreshEnabled() for _,row in pairs(rows) do RefreshRow(row) end end
    function api.SetQuery(value)
        local search = BootyLib.UI.ResolveSettingsSearch()
        value = search.Normalize(value)
        if value == query then return true end
        BeforeChange()
        if query == "" and value ~= "" then
            saved = {selected=selected, expanded=expanded, offsets=offsets, menu=viewport:GetVerticalScroll(), content=options.getOffset()}
            expanded, offsets = {}, {}
        end
        search.Apply(options.searchRoots or roots, value)
        query = value
        if query == "" and saved then
            selected, expanded, offsets = saved.selected, saved.expanded, saved.offsets
            viewport:SetVerticalScroll(saved.menu); options.setOffset(saved.content); saved = nil
        else
            local function Expand(nodes)
                for _, node in ipairs(nodes) do
                    if node.children and node.visible ~= false then
                        expanded[node.navigationId] = true
                        Expand(node.children)
                    end
                end
            end
            Expand(roots)
            if not selected or selected.visible == false or not HasPage(selected) then
                selected = First(roots)
                options.setOffset(0)
            end
            viewport:SetVerticalScroll(0)
        end
        options.refresh(); return true
    end
    local function SelectRow()
        local node = this.node
        if node.visible == false or not Enabled(node) then return false end
        if not HasPage(node) then return api.Toggle(node) end
        return SelectPage(node, HasChildren(node))
    end
    local function ToggleRow() return api.Toggle(this.node) end
    local function CreateRowAccent(row, alpha)
        local texture = UI.CreateTexture(row, nil, "ARTWORK")
        texture:SetAllPoints(row)
        texture:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        local tint = UI.NavigationRowAccent
        texture:SetVertexColor(tint[1], tint[2], tint[3])
        texture:SetBlendMode("ADD")
        texture:SetAlpha(alpha)
        return texture
    end
    local function CreateRow(node)
        local row=UI.CreateControl(nil,page)
        row.node=node
        row.label=UI.CreateComponentLabel(row,node.navigationText or node.text,"gold")
        row.label:SetJustifyH("LEFT");row.label:SetJustifyV("MIDDLE")
        local font,size=row.label:GetFont();row.label:SetFont(font,size,"")
        row.fill=UI.CreateTexture(row,nil,"BACKGROUND");row.fill:SetAllPoints(row)
        -- Compare the two states using the same artwork, tint and blending.
        row.selection = CreateRowAccent(row, 0.46)
        row:SetHighlightTexture(CreateRowAccent(row, UI.NavigationRowAccent[4]), "ADD")
        row.toggle=UI.CreateControl(nil,row);row.toggle:SetWidth(toggleWidth)
        row.toggle.node=node
        row.toggle:SetPoint("TOPRIGHT",row,"TOPRIGHT",-rowPadding,0)
        row.toggle:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",-rowPadding,0)
        row.indicator=UI.CreateComponentLabel(row.toggle,"","gold");row.indicator:SetAllPoints(row.toggle)
        row.indicator:SetJustifyH("CENTER")
        row:SetScript("OnClick",SelectRow)
        row.toggle:SetScript("OnClick",ToggleRow)
        rows[node.navigationId]=row;node.menuControl=row
        return row
    end
    local textProbe = UI.CreateComponentLabel(page, "", "gold")
    local font, size = textProbe:GetFont()
    textProbe:SetFont(font, size, "")
    textProbe:SetWidth(0)
    textProbe:Hide()
    local measuredWidth, measuredFont, measuredSize, measuredFlags
    local function Longest(nodes, depth)
        local result = 1
        for _, node in ipairs(nodes) do
            if node.children then
                textProbe:SetText(node.navigationText or node.text)
                local width = rowPadding * 2 + depth * rowIndent + math.ceil(textProbe:GetStringWidth()) + 2
                -- Reserve the arrow beside a branch even when search hides its children.
                for _, child in ipairs(node.children) do
                    if child.children then width = width + toggleWidth + toggleGap; break end
                end
                result = math.max(result, width, Longest(node.children, depth + 1))
            end
        end
        return result
    end
    local function NaturalWidth()
        local font, size, flags = textProbe:GetFont()
        if not measuredWidth or font ~= measuredFont or size ~= measuredSize or flags ~= measuredFlags then
            measuredWidth = Longest(roots, 0)
            measuredFont, measuredSize, measuredFlags = font, size, flags
        end
        return measuredWidth
    end
    local preferredWidth
    local function Measure(width)
        width = math.min(width, preferredWidth)
        local y=0
        for _,row in pairs(rows) do row:Hide() end
        local function Walk(nodes,depth)
            for _,node in ipairs(nodes) do
                if node.children and node.visible~=false then
                    local row=rows[node.navigationId] or CreateRow(node)
                    local children=HasChildren(node)
                    local inset = rowPadding + depth * rowIndent
                    local trailing = rowPadding + (children and toggleWidth + toggleGap or 0)
                    local labelWidth = math.max(1, width - inset - trailing)
                    row.label:SetWidth(labelWidth)
                    local height=math.max(26,UI.MeasureSettingsLabelHeight(row.label,labelWidth)+8)
                    row:ClearAllPoints();row:SetPoint("TOPLEFT",page,"TOPLEFT",0,-y)
                    row:SetWidth(width);row:SetHeight(height)
                    row.label:ClearAllPoints();row.label:SetPoint("LEFT",row,"LEFT",inset,0);row.label:SetHeight(height)
                    row.fill:SetTexture(0,0,0,depth==0 and 0.22 or 0)
                    row.depth=depth;RefreshRow(row)
                    if selected==node then row.selection:Show() else row.selection:Hide() end
                    if children then row.toggle:Show();row.indicator:SetText(Expanded(node) and "-" or "+") else row.toggle:Hide() end
                    row:Show();y=y+height
                    if Expanded(node) and children then Walk(node.children,depth+1) end
                end
            end
        end
        Walk(roots,0);return math.max(1,y)
    end
    function api.Layout(width,height)
        if not selected or selected.visible == false or not Enabled(selected) or not HasPage(selected) then
            BeforeChange()
            if initialRoot and initialRoot.visible ~= false and Enabled(initialRoot) then
                selected = HasPage(initialRoot) and initialRoot or First(initialRoot.children)
            else
                selected = nil
            end
            selected = selected or First(roots)
            if selected then OpenAncestors(selected) end
            options.setOffset(0)
        end
        initialRoot = nil
        local gutter = UI.SettingsScrollGutter
        local maxWidth = math.max(1, math.min(math.floor(width * 0.42), math.max(80, width - 210)))
        preferredWidth = math.min(NaturalWidth(), maxWidth)
        -- Use space beside the natural text for a bar when available, without
        -- widening a menu that fits vertically. A narrow window wraps instead.
        local fullWidth = math.min(maxWidth, preferredWidth + gutter)
        local resolvedWidth, contentHeight, overflow, limit = UI.ResolveScrollLayout(fullWidth, height, gutter, Measure)
        local contentWidth = math.min(preferredWidth, resolvedWidth)
        local menuWidth = contentWidth + (overflow and gutter or 0)
        maximum=limit
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
        viewport:SetWidth(contentWidth);viewport:SetHeight(height)
        page:SetWidth(contentWidth);page:SetHeight(contentHeight)
        if bar then UI.LayoutSettingsScrollBar(bar, parent, contentWidth + 3, -12, math.max(1, height - 24)) end
        UI.ApplyScrollRange(viewport,bar,maximum)
        divider:ClearAllPoints();divider:SetPoint("TOPLEFT",parent,"TOPLEFT",menuWidth,0);divider:SetHeight(height)
        -- The window stack assigns levels on show, before the first layout.
        local backgroundLevel = backgroundParent:GetFrameLevel()
        if menuFill:GetFrameLevel() ~= backgroundLevel then menuFill:SetFrameLevel(backgroundLevel) end
        if backgroundMenuWidth ~= menuWidth then
            backgroundMenuWidth = menuWidth
            menuFill:SetWidth(menuWidth + 1)
            contentBounds:ClearAllPoints()
            contentBounds:SetPoint("TOPLEFT", parent, "TOPLEFT", menuWidth + 1, 0)
            contentBounds:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
        end
        LayoutWallShade()
        setContentArtwork(contentArtwork)
        return menuWidth+12,math.max(1,width-menuWidth-20),selected
    end
    viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel",function()
        viewport:SetVerticalScroll(viewport:GetVerticalScroll()-(arg1 or 0)*32)
        UI.ApplyScrollRange(viewport,bar,maximum)
    end)
    return api
end
