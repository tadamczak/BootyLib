local UI=BootyLib.UI.Internal
local function NaturalLabelWidth(label)
    local text=label:GetText();local font,size,flags=label:GetFont()
    if label.settingsText==text and label.settingsFont==font and label.settingsSize==size and label.settingsFlags==flags then
        return label.settingsNaturalWidth
    end
    local width=label:GetWidth();label:SetWidth(0)
    local natural=math.max(1,math.ceil(label:GetStringWidth())+2)
    label:SetWidth(width)
    label.settingsText,label.settingsFont,label.settingsSize,label.settingsFlags=text,font,size,flags
    label.settingsNaturalWidth,label.settingsMeasuredHeight=natural,nil
    return natural
end

function UI.MeasureSettingsLabelHeight(label,width)
    local natural=NaturalLabelWidth(label)
    if label.settingsMeasuredHeight and (label.settingsMeasuredWidth==width or
        natural<=width and natural<=label.settingsMeasuredWidth) then return label.settingsMeasuredHeight end
    local height=UI.MeasureTextHeight(label,width)
    label.settingsMeasuredWidth,label.settingsMeasuredHeight=width,height
    return height
end

-- Geometry only: callers retain bindings, transactions and control ownership.
function UI.LayoutSettingsField(node,page,x,y,width)
    local control,kind=node.control,node.field.type
    local label=node.label or control.label
    if kind=="slider" then
        if not node.navigationLabel then
            node.navigationLabel=UI.CreateComponentLabel(page,node.text,"white")
            node.navigationValue=UI.CreateComponentLabel(page,"","gold")
        end
        label=node.navigationLabel
        getglobal(control:GetName().."Text"):Hide()
        getglobal(control:GetName().."Low"):Hide();getglobal(control:GetName().."High"):Hide()
        node.navigationValue:SetText(tostring(control:GetValue()))
        if not node.navigationSliderBound then
            local changed=control:GetScript("OnValueChanged")
            control:SetScript("OnValueChanged",function()
                if changed then changed() end
                node.navigationValue:SetText(tostring(control:GetValue()))
            end)
            node.navigationSliderBound=true
        end
    end
    local labelWidth=math.max(1,math.min(220,width*0.49))
    local stacked=width<350 and kind~="checkbox" and kind~="color"
    if stacked then labelWidth=width end
    label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE")
    local font,size=label:GetFont();label:SetFont(font,size,"")
    local labelHeight=math.max(16,UI.MeasureSettingsLabelHeight(label,labelWidth))
    local top=stacked and labelHeight+5 or 0
    local controlX=stacked and x or x+labelWidth+12
    local available=stacked and width or math.max(1,width-labelWidth-12)
    local controlWidth=kind=="slider" and math.max(1,math.min(190,available-44)) or
        kind=="color" and math.min(24,available) or kind=="checkbox" and control:GetWidth() or math.min(240,available)
    if not control.panel and node.settingsX==x and node.settingsY==y and node.settingsControlX==controlX and
        node.settingsTop==top and node.settingsLabelWidth==labelWidth and node.settingsLabelHeight==labelHeight and
        node.settingsControlWidth==controlWidth and node.settingsControlHeight==control:GetHeight() and control:IsShown() then
        return node.height
    end
    node.settingsX,node.settingsY,node.settingsControlX,node.settingsTop=x,y,controlX,top
    node.settingsLabelWidth,node.settingsLabelHeight=labelWidth,labelHeight
    node.settingsControlWidth,node.settingsControlHeight=controlWidth,control:GetHeight()
    label:ClearAllPoints();label:SetPoint("TOPLEFT",page,"TOPLEFT",x,y)
    label:SetWidth(labelWidth);label:SetHeight(labelHeight);label:Show()
    control:ClearAllPoints();control:SetPoint("TOPLEFT",page,"TOPLEFT",controlX,y-top)
    if kind=="slider" then
        control:SetWidth(math.max(1,math.min(190,available-44)))
        node.navigationValue:ClearAllPoints();node.navigationValue:SetPoint("LEFT",control,"RIGHT",10,0)
        node.navigationValue:SetWidth(34);node.navigationValue:SetHeight(22);node.navigationValue:Show()
    elseif kind=="checkbox" then
        if control.labelHit then
            control.labelHit:ClearAllPoints();control.labelHit:SetPoint("TOPLEFT",page,"TOPLEFT",x,y)
            control.labelHit:SetWidth(labelWidth);control.labelHit:SetHeight(labelHeight)
        end
    elseif kind=="color" then
        control:SetWidth(math.min(24,available))
    else
        control:SetWidth(math.min(240,available))
        if control.panel then
            if control.bootyDropdownText then control.bootyTextWidth=nil;UI.ReflowControlText(control) end
            if control.panel.SetClampedToScreen then control.panel:SetClampedToScreen(true) end
            local popupWidth=math.max(180,control:GetWidth())
            local padding=kind=="multiselect" and 44 or 32
            for _,option in ipairs(control.panel.options) do
                if option.label then popupWidth=math.max(popupWidth,NaturalLabelWidth(option.label)+padding) end
            end
            popupWidth=math.min(popupWidth,math.max(1,UIParent:GetWidth()-16))
            control.panel:SetWidth(popupWidth)
            for _,option in ipairs(control.panel.options) do
                option:SetWidth(math.max(1,popupWidth-14))
                if option.label then option.label:SetWidth(math.max(1,popupWidth-padding)) end
            end
        end
    end
    control:Show()
    node.height=math.max(labelHeight,top+control:GetHeight())+12
    return node.height
end
