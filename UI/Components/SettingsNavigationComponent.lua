local UI = BootyLib.UI.Internal
local serial = 0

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
    local expanded, offsets, rows = {}, {}, {}
    local viewport = UI.CreateScrollFrame("BootySettingsNavigation" .. serial, parent, "UIPanelScrollFrameTemplate")
    local bar = getglobal(viewport:GetName() .. "ScrollBar")
    if bar then UI.RegisterSkinnedScrollBar(bar) end
    local page = UI.CreateContainer(nil, viewport)
    page.bootyTextSizeDelta = -2; page:SetWidth(1); page:SetHeight(1)
    viewport:SetScrollChild(page)
    local divider = UI.CreateTexture(parent, nil, "ARTWORK")
    divider:SetTexture(0.35, 0.35, 0.32, 0.55); divider:SetWidth(1)
    local maximum = 0
    local function Index(nodes, prefix)
        for _, node in ipairs(nodes) do
            local key = tostring(node.productId or node.key)
            node.navigationId = prefix .. string.len(key) .. ":" .. key
            if node.children then Index(node.children, node.navigationId) end
        end
    end
    Index(roots, options.identityPrefix or "")
    local function Enabled(node) return options.isEnabled(node) end
    local function ContentSections(node)
        if options.inlineSections==false then return false end
        local count=0
        for _,child in ipairs(node.children or {}) do
            if not child.children then return false end
            count=count+1
            for _,item in ipairs(child.children) do
                if item.children or item.profileControls then return false end
            end
        end
        return count>0
    end
    local function HasChildren(node)
        if ContentSections(node) then return false end
        for _, child in ipairs(node.children or {}) do if child.children and child.visible ~= false then return true end end
        return false
    end
    local function First(nodes)
        local fallback
        for _, node in ipairs(nodes) do
            if node.children and node.visible ~= false and Enabled(node) then
                if node.key~="Profile" then return node end
                fallback=node
            end
        end
        return fallback
    end
    local function Expanded(node) return expanded[node.navigationId] == true end
    local function BeforeChange()
        local ok, reason = options.beforeChange()
        if ok == false then error(reason or "Settings cleanup refused.", 0) end
    end
    function api.GetSelected() return selected end
    function api.GetRoots() return roots end
    function api.GetQuery() return query end
    function api.Select(node)
        if not node or not node.navigationId or node.visible == false or not Enabled(node) then return false end
        if selected == node then return true end
        BeforeChange()
        local previousOffset=selected and options.getOffset()
        if options.select then
            local ok,reason=options.select(node)
            if ok==false then return false,reason end
        end
        if selected then offsets[selected.navigationId] = previousOffset end
        selected = node
        options.setOffset(offsets[node.navigationId] or 0)
        options.refresh()
        return true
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
        value = BootyLib.Core.SettingsSearch.Normalize(value)
        if value == query then return true end
        BeforeChange()
        if query == "" and value ~= "" then
            saved = {selected=selected, expanded=expanded, offsets=offsets, menu=viewport:GetVerticalScroll(), content=options.getOffset()}
            expanded, offsets = {}, {}
        end
        BootyLib.Core.SettingsSearch.Apply(options.searchRoots or roots, value)
        query = value
        if query == "" and saved then
            selected, expanded, offsets = saved.selected, saved.expanded, saved.offsets
            viewport:SetVerticalScroll(saved.menu); options.setOffset(saved.content); saved = nil
        else
            local function Expand(nodes)
                for _, node in ipairs(nodes) do if node.children then expanded[node.navigationId]=true;Expand(node.children) end end
            end
            Expand(roots)
            if not selected or selected.visible == false then selected=First(roots);options.setOffset(0) end
            viewport:SetVerticalScroll(0)
        end
        options.refresh(); return true
    end
    local function SelectRow() return api.Select(this.node) end
    local function ToggleRow() return api.Toggle(this.node) end
    local function CreateRow(node)
        local row=UI.CreateControl(nil,page)
        row.node=node
        row.label=UI.CreateComponentLabel(row,node.navigationText or node.text,"gold")
        row.label:SetJustifyH("LEFT");row.label:SetJustifyV("MIDDLE")
        local font,size=row.label:GetFont();row.label:SetFont(font,size,"")
        row.fill=UI.CreateTexture(row,nil,"BACKGROUND");row.fill:SetAllPoints(row)
        row.selection=UI.CreateTexture(row,nil,"ARTWORK");row.selection:SetAllPoints(row)
        row.selection:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.selection:SetVertexColor(0.5,0.42,0.22);row.selection:SetAlpha(0.18)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        local highlight=row.GetHighlightTexture and row:GetHighlightTexture()
        if highlight then highlight:SetAlpha(0.10) end
        row.toggle=UI.CreateControl(nil,row);row.toggle:SetWidth(20)
        row.toggle.node=node
        row.toggle:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,0);row.toggle:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",0,0)
        row.indicator=UI.CreateComponentLabel(row.toggle,"","gold");row.indicator:SetAllPoints(row.toggle)
        row.indicator:SetJustifyH("CENTER")
        row:SetScript("OnClick",SelectRow)
        row.toggle:SetScript("OnClick",ToggleRow)
        rows[node.navigationId]=row;node.menuControl=row
        return row
    end
    local function Measure(width)
        local y=0
        for _,row in pairs(rows) do row:Hide() end
        local function Walk(nodes,depth)
            for _,node in ipairs(nodes) do
                if node.children and node.visible~=false then
                    local row=rows[node.navigationId] or CreateRow(node)
                    local children=HasChildren(node)
                    local inset=10+depth*10
                    row.label:SetWidth(math.max(1,width-inset-24))
                    local height=math.max(26,UI.MeasureSettingsLabelHeight(row.label,math.max(1,width-inset-24))+8)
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
        if not selected or selected.visible==false or not Enabled(selected) then
            BeforeChange();selected=First(roots);options.setOffset(0)
        end
        local menuWidth=math.max(130,math.min(250,math.floor(width*0.26)))
        menuWidth=math.min(menuWidth,math.max(80,width-160))
        local contentWidth,contentHeight,overflow,limit=UI.ResolveScrollLayout(menuWidth,height,20,Measure)
        maximum=limit
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
        viewport:SetWidth(contentWidth);viewport:SetHeight(height)
        page:SetWidth(contentWidth);page:SetHeight(contentHeight)
        if bar then
            bar:ClearAllPoints();bar:SetPoint("TOPLEFT",parent,"TOPLEFT",contentWidth+4,-16)
            bar:SetWidth(16);bar:SetHeight(math.max(1,height-32))
        end
        UI.ApplyScrollRange(viewport,bar,maximum)
        divider:ClearAllPoints();divider:SetPoint("TOPLEFT",parent,"TOPLEFT",menuWidth,0);divider:SetHeight(height)
        return menuWidth+12,math.max(1,width-menuWidth-20),selected
    end
    viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel",function()
        viewport:SetVerticalScroll(viewport:GetVerticalScroll()-(arg1 or 0)*32)
        UI.ApplyScrollRange(viewport,bar,maximum)
    end)
    return api
end
