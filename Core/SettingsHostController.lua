local Lib, UI = BootyLib, BootyLib.UI.ComponentsAPI
local SettingsHost = { windows = {} }
Lib.Core.SettingsHost = SettingsHost
local serial = 0
local defaultColor = {1, 1, 1}

local function AddPath(roots, path, provider)
    local children, current = roots, nil
    for _, caption in ipairs(path or {}) do
        local parent=current
        current = nil
        for _, node in ipairs(children) do if node.text == caption and not node.field and (parent or node.productId==provider.id) then current = node; break end end
        if not current then current = {text = caption, key = caption, children = {}, expanded = false, parent=parent,productId=not parent and provider.id or nil}; table.insert(children, current) end
        children = current.children
    end
    return children,current
end
function SettingsHost.IsNodeEnabled(node)
    while node do
        local enabled=node.enabled
        if node.field then enabled=node.field.enabled end
        if type(enabled)=="function" then
            enabled=enabled(node.db)
            -- A native capability predicate can return nil for unavailable.
            if enabled==nil then return false end
        end
        if enabled==false or enabled==0 then return false end
        node=node.parent
    end
    return true
end
function SettingsHost.BuildTree(providers, integrated, product, includeViewSettings)
    local roots={}
    for _,provider in ipairs(providers) do
        local schema=provider.GetSettings and provider.GetSettings()
        if schema and (includeViewSettings or not provider.settingsInView) then
            -- A provider can share a menu root while retaining its own bindings and profile data.
            local rootProvider = provider.settingsRoot or provider
            local first=provider.views and provider.views[1]
            local caption=rootProvider.id=="lib" and "General" or rootProvider.name or rootProvider.title or rootProvider.id
            for _,field in ipairs(schema.fields or {}) do
                if not field.profileOnly and not (field.standaloneOnly and integrated) then
                    local path,source={caption},field.path or {}
                    local skip=source[1]==caption or source[1]==provider.settingsLabel or first and source[1]==first.label
                    for index=skip and 2 or 1,table.getn(source) do table.insert(path,source[index]) end
                    local children,parent=AddPath(roots,path,rootProvider)
                    table.insert(children,{text=field.label or field.key,key=field.key,field=field,db=schema.db,provider=provider,parent=parent})
                end
            end
            for _,group in ipairs(schema.groups or {}) do
                local path={caption}
                for _,part in ipairs(group.path) do table.insert(path,part) end
                local _,node=AddPath(roots,path,rootProvider)
                node.enabled,node.db=group.enabled,schema.db
            end
            for _,page in ipairs(schema.pages or {}) do
                if not page.integratedOnly or integrated then
                    assert(type(schema.CreatePageView) == "function", "Settings pages require CreatePageView.")
                    local path = {caption}
                    for _,part in ipairs(page.path) do table.insert(path, part) end
                    local _,node = AddPath(roots,path,rootProvider)
                    node.contentPage = {provider = provider, create = schema.CreatePageView, value = page.value}
                    node.enabled,node.db = page.enabled,schema.db
                end
            end
            for _,root in ipairs(roots) do
                if root.productId == rootProvider.id then
                    local rootView = rootProvider.views and rootProvider.views[1]
                    root.icon = UI.GetProductIcon and UI.GetProductIcon(rootProvider) or rootView and rootView.icon or "settings"
                end
            end
        end
    end
    if integrated then
        table.sort(roots, function(left, right)
            local leftName, rightName = string.lower(left.text), string.lower(right.text)
            if leftName == rightName then return left.productId < right.productId end
            return leftName < rightName
        end)
    end
    Lib.Core.SettingsSearch.Index(roots)
    return roots
end

local function GetValue(node)
    local field = node.field
    local value
    if field.get then value = field.get(node.db) else value = node.db[field.key] end
    if value == nil then
        if field.default ~= nil then value = field.default end
        if value==nil and field.type == "slider" then return field.min or 0 end
        if value==nil and field.type == "color" then return defaultColor end
    end
    if field.displayScale and type(value)=="number" then return value*field.displayScale end
    return value
end
local Synchronize
local function RefreshDependents(nodes, owner)
    for _, node in ipairs(nodes) do
        if node.provider == owner.provider and node.control and owner.field.refreshKeys[node.key] then Synchronize(node) end
        if node.children then RefreshDependents(node.children, owner) end
    end
end
local function SetValue(node, value, state)
    -- Finish an edit begun while enabled when dependency refresh releases focus.
    local pendingText=node.control and node.control.bootyEditing and node.control.bootyCommitting
    if not pendingText and not SettingsHost.IsNodeEnabled(node) then return end
    local field = node.field
    if field.displayScale then
        value=tonumber(value)
        assert(value,"Enter a numeric value.")
        value=value/field.displayScale
    end
    if field.set then field.set(value, node.db) else node.db[field.key] = value end
    if field.onChange then field.onChange(value) end
    if node.provider.OnSettingChanged then node.provider.OnSettingChanged(field.key) end
    if node.provider.OnSettingsChanged then node.provider.OnSettingsChanged(field.key) end
    if state and state.host.ApplySettings then state.host.ApplySettings() end
    if state and state.RefreshArtwork then state.RefreshArtwork() end
    if state and field.refreshKeys then RefreshDependents(state.tree, node);state.Reflow() end
end
local function CommitPending(nodes)
    for _, node in ipairs(nodes) do
        if node.field and node.control and node.control.CommitValue and node.control.bootyEditing then
            local ok,reason=node.control:CommitValue()
            if ok==false then error(reason or "Settings edit was not committed.",0) end
            node.control:ClearFocus()
        end
        if node.children then CommitPending(node.children) end
    end
end
local function Confirm(state, title, message, action, yes, no)
    if not state.profileConfirm then
        state.profileConfirm = UI.Window.CreateProjectConfirmation(state.ownerName .. "ProfileConfirmation", title, action, "archive")
    end
    if UI.WindowStack then UI.WindowStack.SetOwner(state.profileConfirm, state.window) end
    state.profileConfirm.title:SetText(title); state.profileConfirm.yes:SetText(action)
    state.profileConfirm.no:SetText(no and "Discard" or "Cancel")
    state.profileConfirm:Open(message, yes, no)
end
local NaturalLabelWidth, NaturalLabelHeight
local function RefreshPreview(node, state)
    local drafts = state.previewDrafts and state.previewDrafts[node.db]
    local caption = node.field.preview(node.db, drafts) or ""
    if node.preview:GetText() == caption then return false end
    node.preview:SetText(caption)
    node.bootyPreviewVersion = (node.bootyPreviewVersion or 0) + 1
    return true
end
local function RefreshVisiblePreviews(state)
    local changed = false
    for _, node in ipairs(state.previewNodes or {}) do
        if node.layoutVisible and RefreshPreview(node, state) then changed = true end
    end
    return changed
end

local function AttachPreview(node, page, state)
    node.preview = UI.CreateComponentLabel(page, nil, "gray")
    node.preview:SetJustifyH("LEFT"); node.preview:SetJustifyV("TOP")
    state.previewNodes = state.previewNodes or {}; table.insert(state.previewNodes, node)
    node.previewState = state
    RefreshPreview(node, state)
    local control = node.control
    local changed = control:GetScript("OnTextChanged")
    control:SetScript("OnTextChanged", function()
        if changed then changed() end
        if not control.bootyEditing or state.previewBusy or state.reflowBusy or not state.window:IsVisible() then return end
        state.previewDrafts = state.previewDrafts or {}
        local drafts = state.previewDrafts[node.db]
        if not drafts then drafts = {}; state.previewDrafts[node.db] = drafts end
        drafts[node.field.key] = control:GetText()
        state.RefreshPreviews()
    end)
    local function AfterEdit(script)
        local previous = control:GetScript(script)
        control:SetScript(script, function()
            if previous then previous() end
            if not control.bootyEditing then
                local drafts = state.previewDrafts and state.previewDrafts[node.db]
                if drafts then drafts[node.field.key] = nil end
                state.RefreshPreviews()
            end
        end)
    end
    AfterEdit("OnEnterPressed"); AfterEdit("OnEscapePressed"); AfterEdit("OnEditFocusLost"); AfterEdit("OnHide")
end

local function CloseProfiles(state)
    for _,view in ipairs(state.profileViews or {}) do view.Close();view.name:ClearFocus() end
end
local function CreateProfileControls(node, page, state)
    local api, view = node.profileContext or state.ProfileContext, {rows = {}, first = 1}
    view.frame = UI.CreateContainer(nil, page)
    node.control, node.profileView = view.frame, view
    state.profileViews=state.profileViews or {};table.insert(state.profileViews,view)
    if api==state.ProfileContext then state.profiles=view end
    view.api = api
    local function Label(text, color)
        local label = UI.CreateComponentLabel(view.frame, nil, color or "white")
        label:SetText(text); label:SetHeight(16); return label
    end
    local function Action(text, width)
        local button = UI.CreateButton(view.frame, nil, text, width or 58, 20)
        button.bootyProfileActionWidth = width or 58
        UI.StyleActionButton(button); UI.SizeClassicButton(button,width or 58,20,1); return button
    end
    view.currentLabel, view.current = Label("Current profile:"), Label("", "gold")
    view.Save, view.Load, view.Delete, view.Export, view.Add = Action("Save"), Action("Load"), Action("Delete"), Action("Export"), Action("Add")
    view.Import, view.ResetAll = Action("Import"), Action("Reset All Settings", 128)
    view.loadLabel, view.newLabel = Label("Load profile:"), Label("New profile:")
    view.select = UI.CreateDropdownButton(view.frame, nil, "Select profile", 180)
    view.name = UI.CreateFramedEditBox(view.frame, nil, 180); view.name:SetMaxLetters(64)
    view.status = Label("", "gold")
    view.flows = {{view.currentLabel, view.current, view.Save}, {view.loadLabel, view.select, view.Load, view.Delete, view.Export, view.Import},
        {view.newLabel, view.name, view.Add}, {view.ResetAll}}
    view.panel = UI.CreateDropdownPanel(view.frame, view.select, 180, 154, 20)
    view.frame.panel = view.panel
    local function Message(text) view.status:SetText(text or ""); state.Reflow() end
    view.Refresh = function()
        local current = api.GetCurrent()
        local dirty = api.IsDirty()
        view.current:SetText(current .. (dirty and " *" or ""))
        if view.selected and not api.Exists(view.selected) then view.selected = nil end
        view.select:SetText(view.selected or "Select profile")
        UI.SetButtonEnabled(view.Save,dirty and not (api.IsProtected and api.IsProtected(current)))
        UI.SetButtonEnabled(view.Load, view.selected ~= nil)
        UI.SetButtonEnabled(view.Delete, view.selected ~= nil and not (api.IsProtected and api.IsProtected(view.selected)))
        UI.SetButtonEnabled(view.Export, view.selected ~= nil)
    end
    local function RefreshMenu()
        view.names = api.List(); view.first = math.max(1, math.min(view.first, math.max(1, table.getn(view.names) - 5)))
        for index = 1, 6 do
            local row, name = view.rows[index], view.names[view.first + index - 1]
            row.profileName = name
            if name then row:SetText(name); row:Show() else row:Hide() end
        end
    end
    for index = 1, 6 do
        local row = UI.CreateButton(view.panel, nil, "", 166, 22)
        UI.StyleDropdownChoice(row); row:SetPoint("TOPLEFT", view.panel, "TOPLEFT", 7, -7 - (index - 1) * 23)
        row:SetScript("OnClick", function() view.selected = this.profileName; view.Refresh(); view.panel:Hide() end)
        view.rows[index] = row; table.insert(view.panel.options, row)
    end
    view.panel:EnableMouseWheel(true)
    view.panel:SetScript("OnMouseWheel", function() view.first = view.first - (arg1 or 0); RefreshMenu() end)
    view.select:SetScript("OnClick", function() if view.panel:IsVisible() then view.panel:Hide() else RefreshMenu(); view.panel:Show() end end)
    local function Switch(action, target)
        CommitPending(state.tree); view.panel:Hide()
        local function Apply()
            local ok, message = api[action](target)
            if ok and action == "Add" then view.name:SetText(""); view.selected = api.GetCurrent() end
            Message(message)
        end
        if action=="Add" then Apply()
        elseif api.IsDirty() and api.IsProtected and api.IsProtected(api.GetCurrent()) then
            Confirm(state,"Load settings profile","Discard unsaved settings and load "..target.."? Use Add first to keep a custom copy.","Load",Apply)
        elseif api.IsDirty() then
            Confirm(state, "Unsaved profile changes", "Save current profile " .. api.GetCurrent() .. " before switching?", "Save", function()
                local ok, message = api.SaveCurrent(); if ok then Apply() else Message(message) end
            end, Apply)
        else Apply() end
    end
    view.Load:SetScript("OnClick", function() if view.selected then Switch("Load", view.selected) end end)
    view.Add:SetScript("OnClick", function()
        local ok, message = api.CanAdd(view.name:GetText())
        if ok then Switch("Add", view.name:GetText()) else Message(message) end
    end)
    view.Save:SetScript("OnClick", function() CommitPending(state.tree); local _, message = api.SaveCurrent(); Message(message) end)
    view.Delete:SetScript("OnClick", function()
        local selected = view.selected; if not selected then return end
        view.panel:Hide()
        Confirm(state, "Delete settings profile", "Delete profile " .. selected .. "?", "Delete", function()
            local _, message = api.Delete(selected); view.selected = nil; Message(message)
        end)
    end)
    view.Export:SetScript("OnClick", function()
        if not view.selected then return end
        local text, message = api.Export(view.selected)
        if not text then Message(message); return end
        if not view.export then
            view.export = UI.CreateTextEditor(state.ownerName .. api.id .. "ProfileExport", "Export profile", Lib.Core.SettingsProfiles.ExportLimit)
            view.export.save:Hide(); view.export.cancel:SetText("Close")
        end
        if UI.WindowStack then UI.WindowStack.SetOwner(view.export, state.window) end
        view.export:Open(text); view.export.edit:HighlightText(); view.export:SetMessage("Copy the selected text with Ctrl+C.", false)
        view.panel:Hide(); Message("Exported profile: " .. view.selected)
    end)
    view.Import:SetScript("OnClick", function()
        CommitPending(state.tree); view.panel:Hide()
        if not view.import then
            view.import = UI.CreateTextEditor(state.ownerName .. api.id .. "ProfileImport", "Import profile", Lib.Core.SettingsProfiles.ExportLimit, function(value)
                local ok, message = api.Import(value)
                if not ok then view.import:SetMessage(message,true);return false end
                Message(message)
                return true
            end)
            view.import.save:SetText("Import")
            view.import.cancel:ClearAllPoints();view.import.cancel:SetPoint("BOTTOMRIGHT",view.import,"BOTTOMRIGHT",-92,18)
            view.import.save:ClearAllPoints();view.import.save:SetPoint("LEFT",view.import.cancel,"RIGHT",6,0)
            UI.Window.StyleProjectDialog(view.import,"import")
            if UI.WindowStack then UI.WindowStack.SetOwner(view.import, state.window) end
        end
        if view.export then view.export:Hide() end
        view.import:Open("")
        view.import:SetMessage("Paste the text from Export with Ctrl+V.",false)
    end)
    view.ResetAll:SetScript("OnClick", function()
        CommitPending(state.tree);view.panel:Hide()
        Confirm(state, "Reset All Settings", "Reset all settings for this profile to defaults? Saved raid, loot and guild data are retained.", "Reset", function()
            local _, message = api.ResetDefaults()
            Message(message)
        end)
    end)
    view.Close = function()
        view.panel:Hide(); if view.export then view.export:Hide() end
        if view.import then view.import:Hide() end
        if state.profileConfirm then state.profileConfirm:Hide() end
    end
    view.frame:SetScript("OnHide", view.Close)
    view.Layout = function(x, y, width)
        if not state.geometryOnly then view.Refresh() end
        view.frame:ClearAllPoints(); view.frame:SetPoint("TOPLEFT", page, "TOPLEFT", x, y); view.frame:SetWidth(width)
        local top = 0
        for _, controls in ipairs(view.flows) do
            for _, control in ipairs(controls) do
                if control.GetStringWidth then
                    control.bootyFlowWidth = math.min(control == view.current and 180 or width, NaturalLabelWidth(control))
                    control:SetWidth(control.bootyFlowWidth); control:SetHeight(math.max(16, NaturalLabelHeight(control, control.bootyFlowWidth)))
                elseif control == view.name or control == view.select then control.bootyFlowWidth = math.min(180, width)
                else control.bootyFlowWidth = math.min(control.bootyProfileActionWidth,width); control.bootyFlowFitLabel = true end
            end
            top = UI.LayoutFlow(view.frame, controls, 0, top, width, 6) + 8
        end
        if view.status:GetText() ~= "" then
            NaturalLabelWidth(view.status)
            view.status:SetWidth(width); view.status:SetHeight(math.max(16, NaturalLabelHeight(view.status, width)))
            view.status:ClearAllPoints(); view.status:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -top); view.status:Show()
            top = top + view.status:GetHeight() + 6
        else view.status:Hide() end
        view.panel:SetWidth(view.select:GetWidth())
        for _, row in ipairs(view.rows) do row:SetWidth(math.max(1, view.select:GetWidth() - 14)) end
        node.height = top; view.frame:SetHeight(top); view.frame:Show()
    end
    return view
end
local function CreateField(node, page, state)
    local field = node.field
    local binding = {ensure = function() end, get = function() return GetValue(node) end,
        set = function(_, value) SetValue(node, value, state); state.RefreshEnabled() end}
    local kind = field.type
    local control, label
    if kind == "heading" or kind == "status" then
        control = UI.CreateComponentLabel(page, nil, kind == "heading" and "gold" or "white")
        control:SetJustifyH("LEFT"); control:SetJustifyV("TOP")
    elseif kind == "action" then
        control = UI.CreateButton(page, nil, node.text, 180, 24); UI.StyleActionButton(control)
        control:SetScript("OnClick", function()
            CommitPending(state.tree)
            if field.resetKeys then
                local context = state.ProfileContexts and state.ProfileContexts[node.provider.id] or state.ProfileContext
                assert(context, "Section reset requires a settings profile context.")
                Confirm(state, "Reset " .. field.resetCaption, "Reset only " .. field.resetCaption .. " to defaults?", "Reset", function()
                    local _, message = context.ResetDefaults(field.resetKeys)
                    if state.host.Print then state.host.Print(message) else Lib.Print(message,node.provider.name) end
                end)
                return
            end
            field.action(node.db)
            if field.refreshKeys then RefreshDependents(state.tree, node) end
            state.Reflow()
        end)
        node.height = 32
    elseif kind == "checkbox" then
        control = UI.Settings.CreateCheckbox(page, 0, 0, node.text, field.key, nil, binding)
        node.height = 30
    elseif kind == "slider" then
        serial = serial + 1
        control = UI.Settings.CreateSlider(page, "BootySettingsSlider" .. serial, 0, 0, node.text, field.key, field.min or 0, field.max or 100, nil, binding)
        if field.step then control:SetValueStep(field.step) end
        node.height = 52
    elseif kind == "color" then
        control = UI.Settings.CreateColor(page, 0, 0, node.text, field.key, nil, binding); node.height = 32
    elseif kind == "dropdown" or kind == "choice" or kind == "multiselect" then
        local choices = {}
        for _, option in ipairs(field.choices or field.options or {}) do
            if type(option) == "table" then table.insert(choices, {text = option.text or option.label or tostring(option.value), value = option.value,color=option.color})
            else table.insert(choices, {text = tostring(option), value = option}) end
        end
        label, control = UI.CreateChoiceField({parent = page, x = 0, y = 0, label = node.text,
            initialText = tostring(GetValue(node) or ""), choices = choices, getValue = function() return GetValue(node) end,
            getChoices=field.getChoices and function() return field.getChoices(node.db) end or nil,
            onSelect = function(value) if field.commitPending then CommitPending(state.tree) end;SetValue(node, value, state); state.RefreshEnabled() end,
            width = 180, height = math.max(32, table.getn(choices) * 24 + 12), firstY = -7, step = 24,
            buttonOffset = 220, color = UI.TextColors.white,multiple=kind=="multiselect"})
        node.label = label; node.height = 36
    else
        label = UI.CreateComponentLabel(page, nil, "white"); label:SetText(node.text)
        control = UI.Settings.CreateSavedTextField(page, field.key, binding)
        if field.maxLength then control:SetMaxLetters(field.maxLength) end
        node.label = label; node.height = 58
    end
    node.control = control
    if field.preview then AttachPreview(node, page, state) end
    if field.tooltip then UI.AttachTooltip(control, node.text, field.tooltip) end
    return control
end
Synchronize = function(node)
    if node.field.type == "action" then return end
    local control, field, value = node.control, node.field, GetValue(node)
    if field.type == "heading" then control:SetText(node.text)
    elseif field.type == "status" then control:SetText(tostring(value or ""))
    elseif field.type == "checkbox" then control:SetChecked(value and value ~= 0 and 1 or nil)
    elseif field.type == "slider" then UI.Settings.SynchronizeSlider(control, tonumber(value) or field.min or 0)
    elseif field.type == "color" then
        value = type(value) == "table" and value or defaultColor
        control.swatch:SetTexture(value[1] or 1, value[2] or 1, value[3] or 1, 1)
    elseif field.type=="multiselect" then control:RefreshChoiceValues()
    elseif field.type == "choice" or field.type == "dropdown" then
        if field.getChoices then control:RefreshChoiceValues();return end
        local caption = tostring(value or "")
        for _, choice in ipairs(control.choices) do if choice.value == value then caption = choice.text; break end end
        control:SetText(caption)
    elseif control.RefreshValue then control:RefreshValue() end
    if node.preview then RefreshPreview(node, node.previewState) end
end
NaturalLabelWidth = function(label)
    local text = label:GetText()
    local font, size, flags
    if label.GetFont then font, size, flags = label:GetFont() end
    if label.bootyNaturalText == text and label.bootyNaturalFont == font and label.bootyNaturalSize == size and label.bootyNaturalFlags == flags and label.bootyNaturalWidth then
        return label.bootyNaturalWidth
    end
    label:SetWidth(0)
    local width = math.max(1, math.ceil(label:GetStringWidth()) + 2)
    label.bootyNaturalText, label.bootyNaturalFont, label.bootyNaturalSize, label.bootyNaturalFlags = text, font, size, flags
    label.bootyNaturalWidth, label.bootyNaturalHeight = width, nil
    return width
end
NaturalLabelHeight = function(label, width)
    if not label.bootyNaturalHeight or label.bootyNaturalHeightWidth ~= width then
        label.bootyNaturalHeight = math.max(14, UI.MeasureTextHeight(label, width))
        label.bootyNaturalHeightWidth = width
    end
    return label.bootyNaturalHeight
end
local function FieldLabelWidth(node, label, width)
    local natural = NaturalLabelWidth(label)
    if not node.bootyWrapWidth then return natural end
    width = width or node.bootyWrapWidth
    if node.label then
        if node.field.inlineLabel then width = width - math.min(80, width / 2) - 10 end
    elseif node.field.type == "checkbox" then width = width - node.control:GetWidth() - 6
    elseif node.field.type == "color" then width = width - 26
    elseif node.field.type == "action" then width = width - 24 end
    return math.max(1, math.min(natural, width))
end
local function MeasureFieldHeight(node, width)
    local control,kind=node.control,node.field.type
    if kind == "heading" or kind == "status" then
        if kind == "status" and control:GetText() == "" then return 0,0,0 end
        local height=NaturalLabelHeight(control,width)
        return height+10,height,0
    end
    local label=node.label or control.label or kind=="slider" and getglobal(control:GetName().."Text")
    local labelHeight=label and NaturalLabelHeight(label,FieldLabelWidth(node,label,width)) or 0
    local top=node.label and not node.field.inlineLabel and labelHeight+4 or kind=="slider" and math.max(18,labelHeight+4) or 0
    if node.label and node.field.inlineLabel then top=math.max(0,(labelHeight-control:GetHeight())/2) end
    local bottom=top+control:GetHeight()
    local height=node.label and bottom+10 or kind=="slider" and bottom+18 or math.max(kind=="color" and 32 or 30,labelHeight+8)
    if kind == "action" then height = math.max(24, labelHeight + 8) + 8 end
    if node.label and node.field.inlineLabel then height=math.max(control:GetHeight(),labelHeight)+10 end
    return height,bottom,top
end
local function LayoutSpecialField(node, page, x, y, width)
    local control, kind = node.control, node.field.type
    if kind == "heading" or kind == "status" then
        node.height=MeasureFieldHeight(node,width)
        if node.height == 0 then control:Hide();return 0 end
        control:ClearAllPoints();control:SetPoint("TOPLEFT",page,"TOPLEFT",x,y)
        control:SetWidth(width);control:SetHeight(node.height-10);control:Show()
        return node.height
    end
    if node.preview then width = math.max(1, page:GetWidth() - x - 4) end
    local label = node.label or control.label or kind == "slider" and getglobal(control:GetName() .. "Text")
    local labelWidth = label and FieldLabelWidth(node, label, width)
    local labelHeight = label and NaturalLabelHeight(label, labelWidth)
    if node.bootyLayoutX == x and node.bootyLayoutY == y and node.bootyLayoutWidth == width and node.bootyLayoutLabelWidth == labelWidth and node.bootyLayoutLabelHeight == labelHeight and node.bootyLayoutPreviewVersion == node.bootyPreviewVersion and control:IsShown() then return node.height end
    node.bootyLayoutX, node.bootyLayoutY, node.bootyLayoutWidth = x, y, width
    node.bootyLayoutLabelWidth, node.bootyLayoutLabelHeight = labelWidth, labelHeight
    node.bootyLayoutPreviewVersion = node.bootyPreviewVersion
    control:ClearAllPoints()
    if node.label then
        node.label:SetWidth(labelWidth)
        node.label:SetJustifyH("LEFT")
        node.label:SetHeight(labelHeight); node.label:Show()
        node.label:ClearAllPoints()
        if node.field.inlineLabel then
            node.label:SetPoint("RIGHT",control,"LEFT",-10,0)
            local _,_,top=MeasureFieldHeight(node,width)
            control:SetPoint("TOPLEFT",page,"TOPLEFT",x+labelWidth+10,y-top)
            control:SetWidth(math.max(1,width-labelWidth-10));node.height=math.max(control:GetHeight(),labelHeight)+10
        else
            node.label:SetPoint("BOTTOMLEFT", control, "TOPLEFT", 0, 4)
            control:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - labelHeight - 4)
            control:SetWidth(width);node.height = labelHeight + 4 + control:GetHeight() + 10
        end
        if kind == "choice" or kind == "dropdown" or kind=="multiselect" then
            if control.bootyDropdownText then control.bootyTextWidth = nil; UI.ReflowControlText(control) end
            local popupWidth = control:GetWidth()
            local padding = kind == "multiselect" and 44 or 30
            if node.bootyWrapWidth then
                -- A narrow embedded toggle must not truncate its fixed-height
                -- choices. The existing popup is screen-owned, not pane-clipped.
                for _, option in ipairs(control.panel.options) do
                    if option.label then popupWidth = math.max(popupWidth, NaturalLabelWidth(option.label) + padding) end
                end
                popupWidth = math.min(popupWidth, math.max(1, UIParent:GetWidth() - 16))
                if control.panel.SetClampedToScreen then control.panel:SetClampedToScreen(true) end
            end
            control.panel:SetWidth(popupWidth)
            for _, option in ipairs(control.panel.options) do
                option:SetWidth(math.max(1, popupWidth - 14))
                if option.label then option.label:SetWidth(math.max(1, popupWidth - padding)) end
            end
        end
    else
        local _,_,top=MeasureFieldHeight(node,width)
        control:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - top)
        if kind == "action" then
            control:SetWidth(width); control:SetHeight(math.max(24, labelHeight + 8))
            control.label:SetWidth(labelWidth); node.height = control:GetHeight() + 8
        elseif kind == "slider" then
            control:SetWidth(width)
            label:SetWidth(labelWidth); label:SetJustifyH("LEFT")
            if node.bootyWrapWidth then label:SetHeight(labelHeight) end
            node.height = top+control:GetHeight()+18
        elseif control.label then
            control.label:SetWidth(labelWidth); control.label:SetJustifyH("LEFT")
            local height = math.max(control:GetHeight(), labelHeight)
            control.label:SetHeight(height)
            if kind == "color" then control:SetWidth(width) end
            if control.labelHit then control.labelHit:SetWidth(labelWidth); control.labelHit:SetHeight(height) end
            if node.bootyWrapWidth then
                local anchor = kind == "color" and control.swatchBorder or control
                local gap = kind == "color" and 6 or 2
                control.label:ClearAllPoints()
                if labelHeight > control:GetHeight() then control.label:SetPoint("TOPLEFT", anchor, "TOPRIGHT", gap, 0)
                else control.label:SetPoint("LEFT", anchor, "RIGHT", gap, 0) end
                if control.labelHit then
                    control.labelHit:ClearAllPoints()
                    control.labelHit:SetPoint(labelHeight > control:GetHeight() and "TOPLEFT" or "LEFT", control,
                        labelHeight > control:GetHeight() and "TOPRIGHT" or "RIGHT", 1, 0)
                end
            end
            node.height = math.max(kind == "color" and 32 or 30, height + 8)
        end
    end
    if node.preview then
        NaturalLabelWidth(node.preview)
        local height = NaturalLabelHeight(node.preview, width)
        node.preview:SetWidth(width); node.preview:SetHeight(height)
        node.preview:ClearAllPoints()
        if node.field.inlineLabel then
            node.preview:SetPoint("TOPLEFT",page,"TOPLEFT",x,y-node.height+4)
        else node.preview:SetPoint("TOPLEFT",control,"BOTTOMLEFT",0,-6) end
        node.preview:Show(); node.height = node.height + height + 6
    end
    control:Show()
    return node.height
end
local function Visible(node) return node.visible ~= false end
local function ClearLayout(nodes)
    for _, node in ipairs(nodes) do
        node.layoutVisible = false
        if node.children then ClearLayout(node.children) end
    end
end
local function CloseChoices(nodes)
    for _, node in ipairs(nodes) do
        if node.control and node.control.ClosePicker then node.control:ClosePicker() end
        if node.control and node.control.panel then
            local ok,reason=node.control.panel:Hide()
            if ok==false then error(reason or "Settings choice cleanup refused.",0) end
        end
        if node.children then CloseChoices(node.children) end
    end
end
local function HideUnused(nodes)
    for _, node in ipairs(nodes) do
        if not node.layoutVisible then
            if node.control then node.control:Hide() end
            if node.label then node.label:Hide() end
            if node.preview then node.preview:Hide() end
        end
        if node.children then HideUnused(node.children) end
    end
end
local function RefreshNodes(nodes)
    for _, node in ipairs(nodes) do
        if node.field and node.control then
            local enabled = SettingsHost.IsNodeEnabled(node)
            if node.navigationLabel then
                node.navigationLabel:SetTextColor(unpack(enabled and UI.TextColors.white or UI.TextColors.gray))
                node.navigationValue:SetAlpha(enabled and 1 or 0.42)
            end
            if node.field.type == "heading" or node.field.type == "status" then
                -- Informational rows are labels, never editable or disabled inputs.
            elseif node.field.type == "checkbox" then UI.Settings.SetCheckboxEnabled(node.control, enabled)
            elseif node.field.type == "slider" then UI.Settings.SetSliderEnabled(node.control, enabled)
            else
                if node.control.CommitValue and node.control.RefreshValue then
                    UI.Settings.SetTextFieldEnabled(node.control, enabled)
                else
                    if enabled then node.control:Enable() else node.control:Disable() end
                    node.control:SetAlpha(enabled and 1 or 0.42)
                end
                local label = node.label or node.control.label
                if label then label:SetTextColor(unpack(enabled and UI.TextColors.white or UI.TextColors.gray)) end
            end
        elseif node.children then
            if node.control then
                local enabled=SettingsHost.IsNodeEnabled(node)
                if enabled then node.control:Enable() else node.control:Disable() end
                node.control:SetAlpha(enabled and 1 or 0.42)
                local label=node.control.label
                if label then
                    if not node.enabledColor then node.enabledColor={label:GetTextColor()} end
                    label:SetTextColor(unpack(enabled and node.enabledColor or UI.TextColors.gray))
                end
            end
            RefreshNodes(node.children)
        end
    end
end
local function ResizeSettingsTick()
    local state = this.bootySettingsState
    this:SetScript("OnUpdate", nil)
    state.resizeQueued = nil
    if state.window:IsVisible() and not state.window.minimized and (state.window:GetWidth() ~= state.lastWindowWidth or state.window:GetHeight() ~= state.lastWindowHeight or state.page:GetWidth() ~= state.lastPageWidth) then
        state.geometryOnly = true
        local ok, failure = pcall(state.Reflow)
        state.geometryOnly = nil
        if not ok then error(failure, 0) end
    end
end
local function AddProfiles(state, product, providers)
    if not Lib.Core.SettingsProfiles or product.id=="lib" then return end
    local suite=product.id=="suite" and state.host.integrated
    state.ProfileContext=Lib.Core.SettingsProfiles.Create(providers,{id=product.id or product.name,scoped=true,bundle=suite,
        onApplied=function() if state.host.ApplySettings then state.host.ApplySettings() end;state.Reflow() end})
    state.ProfileContexts={[product.id or product.name]=state.ProfileContext}
    local children={}
    local function AddProfile(owner,api,caption)
        local node={key="profileControls",text="Current profile Load profile New profile Save Add Delete Export Import Reset All Settings",profileControls=true,profileContext=api}
        if api==state.ProfileContext then state.profileNode=node end
        if suite then table.insert(children,{key=caption,text=caption,productId=owner.id,expanded=false,children={node},icon=UI.GetProductIcon and UI.GetProductIcon(owner)})
        else table.insert(children,node) end
    end
    AddProfile(product,state.ProfileContext,suite and "BootySuite" or "General")
    if suite then
        for _,provider in ipairs(providers) do
            local api=state.ProfileContext.addons[provider.id]
            if api then state.ProfileContexts[provider.id]=api;AddProfile(provider,api,provider.name) end
        end
    end
    table.insert(state.tree,1,{key="Profile",text="Profile",expanded=false,children=children})
    Lib.Core.SettingsSearch.Index(state.tree)
end

-- Product pages share the same schema controls and profile transactions as the
-- detached window. Their host owns geometry; only actual overflow adds a gutter.
local AttachNavigation
function SettingsHost.CreatePanel(parent, product, host, options)
    local frame = UI.CreateContainer(nil, parent); frame:SetAllPoints(parent); frame:Hide()
    local state = {frame = frame, host = host, ownerName = product.name .. "Options", window = host.window or frame, wrapFields = true}
    state.tree = SettingsHost.BuildTree({product}, false, product, true)
    for _, root in ipairs(state.tree) do
        root.expanded = true
        for _, child in ipairs(root.children or {}) do if child.key == "General" then child.expanded = true end end
    end
    AddProfiles(state, product, {product})
    state.allTree,state.sections,state.selectionOrder=state.tree,{},{}
    for _,root in ipairs(state.tree) do
        if root.productId==product.id then
            for _,section in ipairs(root.children) do state.sections[section.key]=section;table.insert(state.selectionOrder,section.key) end
        else state.sections[root.key]=root;table.insert(state.selectionOrder,root.key) end
    end
    if options and options.prepareSections then options.prepareSections(state.sections) end
    local function Reparent(nodes,owner)
        for _,node in ipairs(nodes) do node.parent=owner;if node.children then Reparent(node.children,node) end end
    end
    Reparent(state.tree,nil);Lib.Core.SettingsSearch.Index(state.tree)
    state.toolbar = UI.CreateToolbarSurface(frame, false, true); state.toolbar:SetHeight(32)
    state.search = UI.CreateFramedEditBox(state.toolbar, nil, 250)
    state.search:SetPoint("LEFT", state.toolbar, "LEFT", 0, 0); state.search:SetHeight(24)
    UI.AttachTooltip(state.search, "Search settings", "Filter labels and their full section path. Open sections to inspect matching fields.")
    serial = serial + 1
    state.viewport = UI.CreateScrollFrame("BootySettingsPanelViewport" .. serial, frame, "UIPanelScrollFrameTemplate")
    state.scrollBar = getglobal(state.viewport:GetName() .. "ScrollBar")
    UI.ConfigureSettingsScrollBar(state.scrollBar)
    state.page = UI.CreateContainer(nil, state.viewport); state.page.bootyTextSizeDelta = -2
    state.page:SetWidth(1); state.page:SetHeight(1); state.viewport:SetScrollChild(state.page)
    state.RefreshPreviews = function()
        if state.previewBusy or not frame:IsVisible() then return end
        state.previewBusy = true
        local ok, changed = pcall(RefreshVisiblePreviews, state)
        state.previewBusy = nil
        if not ok then error(changed, 0) end
        if changed and not state.reflowBusy then state.Reflow() end
    end
    state.RefreshEnabled = function() RefreshNodes(state.tree); state.RefreshPreviews() end
    state.Reflow = function()
        if state.reflowBusy or not frame:IsVisible() then return end
        state.reflowBusy = true
        local ok, failure = pcall(state.Layout)
        state.reflowBusy = nil
        if not ok then error(failure, 0) end
    end
    state.search:SetScript("OnEscapePressed", function() this:SetText(""); this:ClearFocus() end)
    state.viewport:EnableMouseWheel(true)
    local function Cleanup()
        CommitPending(state.tree); CloseChoices(state.tree); state.search:ClearFocus()
        CloseProfiles(state)
        if state.profileConfirm then state.profileConfirm:Hide() end
    end
    local function RefreshValues(nodes)
        for _, node in ipairs(nodes) do
            if node.layoutVisible and node.field and node.control then Synchronize(node) end
            if node.children then RefreshValues(node.children) end
        end
    end
    frame:SetScript("OnHide", Cleanup)
    function state:Show() frame:Show(); self.Reflow(); return true end
    function state:Hide() Cleanup(); frame:Hide(); return true end
    function state:Refresh()
        if not frame:IsVisible() or self.reflowBusy then return true end
        -- A setting can refresh its product while a multi-select is still open.
        -- Synchronize values without running geometry cleanup or closing menus.
        RefreshValues(self.tree); self.RefreshEnabled()
        for _,view in ipairs(self.profileViews or {}) do if view.frame:IsVisible() then view.Refresh() end end
        return true
    end
    function state:OnResize() self.Reflow() end
    Lib.Core.SettingsSearch.Apply(state.tree, "")
    AttachNavigation(state,product,host,frame,parent)
    return state
end

-- Embedded hosts retain their public section selection and feature header.
-- Domain schemas still own which settings and sections appear inside each tab.
function SettingsHost.CreateTabbedPanel(parent,product,host,options)
    options=options or {}
    local shell=UI.CreateContainer(nil,parent);shell:SetAllPoints(parent);shell.bootyTextSizeDelta=-2
    local header=UI.CreateToolbarSurface(shell,false,true)
    local heading=UI.CreateHeading(header,product.name,2,"gold",UI.GetProductIcon(product))
    heading:SetPoint("LEFT",header,"LEFT",12,0);heading:SetHeight(24);heading:SetJustifyH("LEFT")
    local body=UI.CreateContainer(nil,shell)
    local state=SettingsHost.CreatePanel(body,product,host,options)
    state.layoutHost=parent;state.buttons={}
    state.header,state.heading=header,heading
    state.sectionHeadingLevel=3
    local baseShow,baseHide,baseResize=state.Show,state.Hide,state.OnResize
    function state:SelectSection(key)
        local section=self.sections[key];if not section then return false end
        self.navigation.SetQuery("");self.search:SetText("")
        local selected=self.navigation.Select(section)
        if selected then self.selectedSection=key;self.navigation.Expand(section) end
        return selected
    end
    function state:OnResize()
        if not shell:IsVisible() then return end
        local width,height=UI.GetFrameSpan(parent);width,height=math.max(1,width),math.max(1,height)
        shell:SetWidth(width);shell:SetHeight(height)
        header:ClearAllPoints();header:SetPoint("TOPLEFT",shell,"TOPLEFT",0,0);header:SetWidth(width);header:SetHeight(36)
        heading:SetWidth(math.max(1,width-24))
        local top=36
        body:ClearAllPoints();body:SetPoint("TOPLEFT",shell,"TOPLEFT",0,-top)
        body:SetWidth(width);body:SetHeight(math.max(1,height-top))
        baseResize(self)
        for id,section in pairs(self.sections) do self.buttons[id]=section.menuControl end
    end
    function state:Show()
        shell:Show()
        self:OnResize();baseShow(self)
        if not self.selectedSection then self:SelectSection(options.defaultSection or "General") end
        self:OnResize();return true
    end
    function state:Hide() baseHide(self);shell:Hide();return true end
    state:SelectSection(options.defaultSection or "General")
    shell:Hide();return state
end

local function LayoutNavigationField(node,page,state,x,y,width)
    if not node.control then CreateField(node,page,state);Synchronize(node)
    elseif not state.geometryOnly then Synchronize(node) end
    node.layoutVisible=true
    local control,kind=node.control,node.field.type
    if kind=="action" then
        local actionWidth=math.min(width,node.field.actionWidth or 180)
        if node.field.resetKeys then
            actionWidth=math.min(width,NaturalLabelWidth(control.label)+24)
            x=x+width-actionWidth
        end
        node.bootyWrapWidth=actionWidth
        return LayoutSpecialField(node,page,x,y,actionWidth)
    end
    if kind=="heading" or kind=="status" or node.preview or node.field.fullWidth then
        node.bootyWrapWidth=width
        return LayoutSpecialField(node,page,x,y,width)
    end
    return UI.LayoutSettingsField(node,page,x,y,width)
end

AttachNavigation=function(state,product,host,embedded,geometryOwner,providers)
    state.wrapFields=true
    local surface = embedded
    local headerSeparatorHeight = 0
    if not embedded then
        -- Window.Create already applies the shared joined top edge to content.
        -- Mount Settings below that strip so the first menu row cannot cover it.
        headerSeparatorHeight = 6
        surface = UI.CreateContainer(nil, state.window.content)
        surface:SetPoint("TOPLEFT", state.window.content, "TOPLEFT", 0, -headerSeparatorHeight)
        surface:SetPoint("BOTTOMRIGHT", state.window.content, "BOTTOMRIGHT", 0, 0)
    end
    local roots,initialRoot={},nil
    for _,root in ipairs(state.tree) do
        if host.integrated and product.id=="suite" and root.productId==product.id then initialRoot=root end
        if (embedded or not host.integrated) and root.productId==product.id then
            local direct=false
            for _,node in ipairs(root.children) do if not node.children then direct=true;break end end
            if direct then
                root.navigationText="General";table.insert(roots,root)
            else for _,node in ipairs(root.children) do table.insert(roots,node) end end
        else table.insert(roots,root) end
    end
    local function Cleanup()
        if state.content then
            local ok,reason = state.content:Hide()
            if ok == false then error(reason or "Settings page cleanup refused.",0) end
        end
        CommitPending(state.tree);CloseChoices(state.tree);CloseProfiles(state)
        if state.profileConfirm then state.profileConfirm:Hide() end
        return true
    end
    state.navigation=UI.CreateSettingsNavigation(surface,roots,{
        searchRoots=state.tree,identityPrefix=product.id..":",
        -- Detached controls are children of window.content. Keep their wall
        -- in the same frame band, below the toolbar and scrolling controls.
        backgroundParent=embedded or state.window.content,
        initialRoot=initialRoot,
        isEnabled=SettingsHost.IsNodeEnabled,beforeChange=Cleanup,
        getOffset=function() return state.viewport:GetVerticalScroll() end,
        setOffset=function(value) state.viewport:SetVerticalScroll(value) end,
        refresh=function() state.Reflow() end})
    if not embedded then
        local artworkProviders = {}
        for _, provider in ipairs(providers or {product}) do
            if provider.GetSettingsArtwork then artworkProviders[provider.id] = provider.GetSettingsArtwork end
        end
        if next(artworkProviders) then
            local bar=state.window.titleBar
            local bounds=UI.CreateContainer(nil,bar)
            bounds:SetAllPoints(bar)
            local setHeader=UI.CreateBoundArtwork(bar,bounds,true)
            state.RefreshArtwork=function()
                if not state.window:IsVisible() then return end
                local node=state.navigation.GetSelected()
                while node and not node.productId do node=node.parent end
                local resolve=artworkProviders[node and node.productId or product.id]
                local header,body
                if resolve then header,body=resolve() end
                setHeader(header)
                state.navigation.SetContentArtwork(body)
            end
        end
    end
    local refreshEnabled=state.RefreshEnabled
    state.RefreshEnabled=function()
        refreshEnabled();state.navigation.RefreshEnabled()
        local selected=state.navigation.GetSelected()
        if selected and not SettingsHost.IsNodeEnabled(selected) then state.Reflow() end
    end
    state.pageTitle=UI.CreateHeading(state.toolbar,"",2,"gold")
    state.pageTitle:SetJustifyH("LEFT")
    UI.SetSurfaceHorizontalBorders(state.toolbar,false,false)
    local function HideNavigationLabels(nodes)
        for _,node in ipairs(nodes) do
            if not node.layoutVisible then
                if node.navigationLabel then node.navigationLabel:Hide();node.navigationValue:Hide() end
            end
            if node.children then HideNavigationLabels(node.children) end
        end
    end
    local function Render(nodes,y,width)
        local x,fieldWidth=8,math.max(1,width-16)
        local index,lastInput=1
        while index<=table.getn(nodes) do
            local node=nodes[index]
            if Visible(node) then
                if node.profileControls then
                    node.layoutVisible=true
                    local view=node.profileView or CreateProfileControls(node,state.page,state)
                    view.Layout(x,y,fieldWidth);y=y-node.height
                elseif node.field then
                    local field=node.field
                    if field.type=="action" and field.row and not field.resetKeys and lastInput then
                        local last,count=index,1
                        while nodes[last+1] and nodes[last+1].field and nodes[last+1].field.row==field.row do
                            last=last+1
                            if Visible(nodes[last]) then count=count+1 end
                        end
                        local right=lastInput.settingsControlX+lastInput.settingsControlWidth
                        local gap,height=8,0
                        local buttonWidth=math.max(1,math.min(field.actionWidth or 180,(right-x-gap*(count-1))/count))
                        local left=right-buttonWidth*count-gap*(count-1)
                        for item=index,last do
                            if Visible(nodes[item]) then
                                height=math.max(height,LayoutNavigationField(nodes[item],state.page,state,left,y,buttonWidth))
                                left=left+buttonWidth+gap
                            end
                        end
                        y=y-height;index=last
                    else
                        y=y-LayoutNavigationField(node,state.page,state,x,y,fieldWidth)
                        if field.type=="text" and node.settingsControlX then lastInput=node end
                    end
                end
            end
            index=index+1
        end
        return y
    end
    local function Measure(width)
        state.page:SetWidth(width);ClearLayout(state.tree)
        local selected=state.navigation.GetSelected()
        local y=selected and Render(selected.children,-4,width) or -4
        HideUnused(state.tree);HideNavigationLabels(state.tree)
        state.page.settingsContentHeight=math.max(1,-y+4)
        return state.page.settingsContentHeight
    end
    state.Layout=function()
        if not (embedded or state.window):IsVisible() then return end
        local width,height
        if embedded then
            state.window=host.window or embedded
            width,height=UI.GetFrameSpan(geometryOwner)
            width,height=math.max(1,width),math.max(1,height)
            embedded:SetWidth(width);embedded:SetHeight(height)
        else width,height=math.max(1,state.window:GetWidth()-8),math.max(1,state.window:GetHeight()-38-headerSeparatorHeight) end
        local x,fullWidth,selected=state.navigation.Layout(width,height)
        if state.RefreshArtwork then state.RefreshArtwork() end
        if embedded then
            local section=selected
            while section and state.sections[section.key]~=section do section=section.parent end
            state.selectedSection=section and section.key or nil
        end
        state.toolbar:ClearAllPoints()
        state.toolbar:SetPoint("TOPLEFT",surface,"TOPLEFT",x,-4)
        state.toolbar:SetWidth(fullWidth)
        state.toolbar:SetHeight(28)
        local gap = 6
        local searchWidth = math.min(300, math.max(45, math.floor(fullWidth * 0.34)))
        state.search:ClearAllPoints()
        state.search:SetPoint("RIGHT",state.toolbar,"RIGHT",0,0)
        state.search:SetWidth(searchWidth)
        state.pageTitle:ClearAllPoints()
        state.pageTitle:SetPoint("LEFT",state.toolbar,"LEFT",0,0)
        state.pageTitle:SetWidth(math.max(1, fullWidth - searchWidth - gap))
        state.pageTitle:SetHeight(26)
        state.pageTitle:SetText(selected and (selected.navigationText or selected.text) or "No matching settings")
        local viewHeight=math.max(1,height-38)
        if selected and selected.contentPage then
            if not state.content then state.content=UI.CreateSettingsContent(surface,{window=state.window,Print=host.Print}) end
            state.content:Layout(x,-34,fullWidth,viewHeight)
            state.viewport:Hide();state.scrollBar:Hide()
            local ok,reason=state.content:Show(selected)
            if ok==false then error(reason or "Settings page could not be shown.",0) end
            return
        end
        if state.content then
            local hidden,reason=state.content:Hide()
            if hidden==false then error(reason or "Settings page cleanup refused.",0) end
        end
        state.viewport:Show()
        local gutter = UI.SettingsScrollGutter
        local contentWidth,contentHeight,overflow,maximum=UI.ResolveScrollLayout(fullWidth,viewHeight,gutter,Measure)
        state.viewportHeight,state.maximumScroll=viewHeight,maximum
        state.viewport.bootyScrollGutter=overflow and gutter or 0
        state.viewport:ClearAllPoints();state.viewport:SetPoint("TOPLEFT",surface,"TOPLEFT",x,-34)
        state.viewport:SetWidth(contentWidth);state.viewport:SetHeight(viewHeight)
        state.page:SetWidth(contentWidth);state.page:SetHeight(contentHeight)
        UI.LayoutSettingsScrollBar(state.scrollBar,surface,x+contentWidth+3,-46,viewHeight-24)
        UI.ApplyScrollRange(state.viewport,state.scrollBar,maximum)
        if not state.geometryOnly then state.RefreshEnabled() end
    end
    state.search:SetScript("OnTextChanged",function()
        if state.restoringSearch then return end
        local ok,failure=pcall(state.navigation.SetQuery,this:GetText())
        if not ok then
            state.restoringSearch=true;state.search:SetText(state.navigation.GetQuery());state.restoringSearch=nil
            error(failure,0)
        end
    end)
    UI.AttachPlaceholder(state.search,"Search settings")
    state.viewport:SetScript("OnMouseWheel",function()
        state.viewport:SetVerticalScroll(state.viewport:GetVerticalScroll()-(arg1 or 0)*36)
        UI.ApplyScrollRange(state.viewport,state.scrollBar,state.maximumScroll or 0)
    end)
    -- Refuse the close before native Hide commits visibility. The native OnHide
    -- path also restores the window when an external caller bypasses this port.
    local closeOwner=embedded or state.window
    local hide=closeOwner.Hide
    closeOwner.Hide=function(window) Cleanup();return hide(window) end
    local minimize=not embedded and state.window.minimizeButton
    if minimize then
        local minimizeClick=minimize:GetScript("OnClick")
        minimize:SetScript("OnClick",function() Cleanup();return minimizeClick() end)
    end
    local onHide=closeOwner:GetScript("OnHide")
    closeOwner:SetScript("OnHide",function()
        local ok,failure=pcall(function() Cleanup();if onHide then onHide() end end)
        if not ok then closeOwner:Show();error(failure,0) end
    end)
end

function SettingsHost.Toggle(product,host,providers)
    -- The host follows the click before Toggle. Keep the last successful source
    -- separately so a failed Open/Reflow can be retried instead of closed.
    local state=SettingsHost.windows[product.id or product.name]
    if state and state.settingsSource==host.window and state.window:IsShown() and not state.window.minimized then state.window:Hide();return state end
    return SettingsHost.Open(product,host,providers)
end
function SettingsHost.Open(product, host, providers)
    local owner = product.id or product.name
    local state = SettingsHost.windows[owner]
    if state then
        if UI.WindowStack then UI.WindowStack.SetOwner(state.window, host.window) end
        state.window.Open(); state.Reflow(); state.settingsSource=host.window; return state
    end
    local window
    state = {host = host, ownerName = product.name}
    providers = providers or {product}
    state.tree = SettingsHost.BuildTree(providers, host.integrated, product)
    AddProfiles(state, product, providers)
    state.RefreshPreviews = function()
        if state.previewBusy or not state.window or not state.window:IsVisible() then return end
        state.previewBusy = true
        local ok, changed = pcall(RefreshVisiblePreviews, state)
        state.previewBusy = nil
        if not ok then error(changed, 0) end
        if changed and not state.reflowBusy and not state.layingOut then state.Reflow() end
    end
    state.RefreshEnabled = function() RefreshNodes(state.tree); state.RefreshPreviews() end
    state.Reflow = function()
        if state.window.minimized then return end
        if state.layingOut then return state.Layout() end
        if state.reflowBusy then return end
        state.reflowBusy = true
        state.viewport:SetScript("OnUpdate", nil); state.resizeQueued = nil
        local ok, failure = pcall(state.Layout)
        state.reflowBusy = nil
        if not ok then error(failure, 0) end
        state.layoutReady = true
        state.lastWindowWidth, state.lastWindowHeight, state.lastPageWidth = state.window:GetWidth(), state.window:GetHeight(), state.page:GetWidth()
    end
    state.Resize = function()
        if state.reflowBusy or state.window.minimized or not state.window:IsVisible() then return end
        if not state.layoutReady then state.Reflow(); return end
        if state.window:GetWidth() == state.lastWindowWidth and state.window:GetHeight() == state.lastWindowHeight and state.page:GetWidth() == state.lastPageWidth then return end
        if not state.resizeQueued then
            state.resizeQueued = true
            state.viewport:SetScript("OnUpdate", ResizeSettingsTick)
        end
    end
    local compactHeader = product.compactSettingsHeader and not host.integrated
    local titleBarHeight = compactHeader and 22 or 26
    window = UI.Window.Create({name = product.name .. "SettingsWindow", title = product.settingsTitle or product.name .. " Settings", icon = "settings", compact = true, plainHeader = true, owner = host.window,
        titleBarHeight = titleBarHeight, titleFontDelta = compactHeader and -2 or nil,
        windowButtonSize = compactHeader and 16 or nil, minimizedWidth = compactHeader and 240 or nil,
        viewportWidthInset = 16, viewportHeightInset = titleBarHeight + 48,
        attach = function(_, content)
            state.toolbar:SetParent(content); state.toolbar:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -2); state.toolbar:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -2)
            state.viewport:SetParent(content); state.viewport:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -36); state.viewport:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -4, 4)
            state.viewport.bootyScrollAnchor = content; state.viewport.bootyScrollTop = 36
        end,
        update = function() state.Resize() end, refresh = function() state.Reflow() end})
    state.window = window
    local function Database()
        if product.GetDatabase then return product.GetDatabase() end
        local schema=product.GetSettings and product.GetSettings()
        return schema and schema.db
    end
    local db = Database()
    if db then
        db.presentation = db.presentation or {}
        local saved = db.presentation.settingsWindow
        local function Dimension(value)
            return type(value) == "number" and value > 0 and value-value == 0 and value or nil
        end
        if type(saved) == "table" then window.ApplyResizeBounds(Dimension(saved.width),Dimension(saved.height)) end
        local function SaveSize()
            local width=Dimension(window.minimized and window.expandedWidth or window:GetWidth())
            local height=Dimension(window.minimized and window.expandedHeight or window:GetHeight())
            if width and height then
                local store=Database()
                store.presentation=store.presentation or {}
                store.presentation.settingsWindow={width=width,height=height}
            end
        end
        state.SaveSize=SaveSize
        local finishResize=window.resizeGrip:GetScript("OnMouseUp")
        window.resizeGrip:SetScript("OnMouseUp",function() if finishResize then finishResize() end;SaveSize() end)
        window:RegisterEvent("PLAYER_LOGOUT")
        window:SetScript("OnEvent",SaveSize)
    end
    local hidden = window:GetScript("OnHide")
    window:SetScript("OnHide", function()
        if state.SaveSize then state.SaveSize() end
        if hidden then hidden() end
        window:SetScript("OnUpdate", nil)
        state.viewport:SetScript("OnUpdate", nil); state.resizeQueued = nil
        CommitPending(state.tree); CloseChoices(state.tree)
        CloseProfiles(state)
        if state.profileConfirm then state.profileConfirm:Hide() end
        state.search:ClearFocus()
    end)
    state.toolbar = UI.CreateContainer(nil, window.content); state.toolbar:SetHeight(32)
    UI.SetSurfaceHorizontalBorders(state.toolbar, false, true)
    state.search = UI.CreateFramedEditBox(state.toolbar, nil, 250)
    state.search:SetPoint("LEFT", state.toolbar, "LEFT", 0, 0); state.search:SetHeight(24)
    UI.AttachTooltip(state.search, "Search settings", "Filter labels and their full section path. Open sections to inspect matching fields.")
    state.search:SetScript("OnEscapePressed", function() this:SetText(""); this:ClearFocus() end)
    serial = serial + 1
    state.viewport = UI.CreateScrollFrame("BootySettingsViewport" .. serial, window.content, "UIPanelScrollFrameTemplate")
    state.scrollBar = getglobal(state.viewport:GetName() .. "ScrollBar")
    UI.ConfigureSettingsScrollBar(state.scrollBar)
    state.viewport:EnableMouseWheel(true)
    state.viewport:SetScript("OnHide", function()
        state.viewport:SetScript("OnUpdate", nil); state.resizeQueued = nil
        CommitPending(state.tree); CloseChoices(state.tree); state.search:ClearFocus()
        CloseProfiles(state)
        if state.profileConfirm then state.profileConfirm:Hide() end
    end)
    state.page = UI.CreateContainer(nil, state.viewport); state.page:SetWidth(700); state.page:SetHeight(1)
    -- Preserve the compact Settings typography used before the product split.
    -- This presentation scope does not alter any saved feature font preference.
    state.page.bootyTextSizeDelta = -2
    state.page.ReflowSettings = function()
        state.layingOut = true
        local ok, failure = pcall(state.Reflow)
        state.layingOut = nil
        if not ok then error(failure, 0) end
    end
    state.viewport.bootySettingsState = state
    state.viewport:SetScrollChild(state.page)
    state.viewport:SetScript("OnSizeChanged", function() if state.page then state.Resize() end end)
    AttachNavigation(state,product,host,nil,nil,providers)
    window.AttachView(state)
    Lib.Core.SettingsSearch.Apply(state.tree, "")
    SettingsHost.windows[owner] = state
    window.Open()
    state.settingsSource = host.window
    return state
end
