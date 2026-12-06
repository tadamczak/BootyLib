local Booty = BootyLib
local UI = Booty.UI.Internal

local ProgressBar = {}
UI.ProgressBar = ProgressBar
ProgressBar.nativeArtwork = "Interface\\TargetingFrame\\UI-StatusBar"

local tones = {
    active = { fill = { 0.72, 0.48, 0.08 }, label = { 1, 0.85, 0.53 } },
    paused = { fill = { 0.75, 0.37, 0.10 }, label = { 1, 0.71, 0.38 } },
    error = { fill = { 0.63, 0.20, 0.19 }, label = { 1, 0.62, 0.60 } },
    complete = { fill = { 0.25, 0.48, 0.24 }, label = { 0.72, 0.93, 0.67 } },
    neutral = { fill = { 0.35, 0.34, 0.31 }, label = { 0.88, 0.86, 0.81 } },
}
local captionInset, captionGap = 7, 8

local function LayoutCaptions(bar)
    local available = math.max(1, bar:GetWidth() - 2 * captionInset)
    local detailWidth = math.min(bar.detailWidth or 0, math.floor((available - captionGap) / 2))
    if detailWidth > 0 then
        bar.detailText:SetWidth(detailWidth)
        bar.detailText:Show()
        available = available - detailWidth - captionGap
    else bar.detailText:Hide() end
    bar.text:SetWidth(available)
end

local function SetDetail(bar, text)
    if bar.detailText:GetText() == text then return end
    bar.detailText:SetText(text)
    bar.detailWidth = text == "" and 0 or math.ceil(bar.detailText:GetStringWidth())
    LayoutCaptions(bar)
end

local function ConfigureCaption(text, alignment)
    text:SetJustifyH(alignment)
    text:SetJustifyV("MIDDLE")
    if text.SetWordWrap then text:SetWordWrap(false) end
    if text.SetNonSpaceWrap then text:SetNonSpaceWrap(false) end
end

-- Custom contour fills use the bar for values and replace its built-in artwork.
function ProgressBar.SetArtwork(bar, artwork)
    if artwork == false then return bar:SetStatusBarTexture(nil) end
    return bar:SetStatusBarTexture(artwork or ProgressBar.nativeArtwork)
end

local function OnProgressUpdate()
    if not this.active or not this.startedAt then this:SetScript("OnUpdate", nil); return end
    local percent = math.min(this.progressCap, math.floor((GetTime() - this.startedAt) * this.progressRate))
    if percent ~= this.progressPercent then
        this.progressPercent = percent
        this:SetValue(percent)
        this.text:SetText(this.progressLabel .. "... " .. percent .. "%")
    end
    -- The controller continues its request; an animation at its cap is idle.
    if percent >= this.progressCap then this:SetScript("OnUpdate", nil) end
end

local function SetProgressUpdate(bar)
    if bar.active and bar.startedAt and bar:IsVisible() and bar.progressPercent < bar.progressCap then
        bar:SetScript("OnUpdate", OnProgressUpdate)
    else bar:SetScript("OnUpdate", nil) end
end

local function OnProgressShow()
    SetProgressUpdate(this)
end

local function OnProgressHide()
    -- A hidden ancestor suspends display work, not the explicit scan request.
    this:SetScript("OnUpdate", nil)
end

function ProgressBar.Create(parent, width, height, splitLabels)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetWidth(width or 280)
    bar:SetHeight(height or 16)
    ProgressBar.SetArtwork(bar)
    bar:SetStatusBarColor(tones.active.fill[1], tones.active.fill[2], tones.active.fill[3], 1)
    bar:SetMinMaxValues(0, 100)
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 8, edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    bar:SetBackdropColor(0.03, 0.03, 0.03, 0.97)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if splitLabels then
        ConfigureCaption(bar.text, "LEFT")
        bar.text:SetPoint("LEFT", bar, "LEFT", captionInset, 0)
        bar.detailText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ConfigureCaption(bar.detailText, "RIGHT")
        bar.detailText:SetPoint("RIGHT", bar, "RIGHT", -captionInset, 0)
        bar:SetScript("OnSizeChanged", function() LayoutCaptions(this) end)
        LayoutCaptions(bar)
    else bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0) end
    bar:SetScript("OnShow", OnProgressShow)
    bar:SetScript("OnHide", OnProgressHide)
    bar:Hide()
    return bar
end

function ProgressBar.SetStatus(bar, label, detail, done, total, tone)
    label = label or ""
    detail = detail or ""
    if bar.active then
        bar.active = false
        bar.startedAt = nil
        SetProgressUpdate(bar)
    end
    if type(done) == "number" and done == done and type(total) == "number" and total > 0 and total - total == 0 then
        bar:SetMinMaxValues(0, total)
        bar:SetValue(math.max(0, math.min(done, total)))
    else
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
    end
    local colors = tones[tone] or tones.neutral
    if bar.statusColors ~= colors then
        bar.statusColors = colors
        bar:SetStatusBarColor(colors.fill[1], colors.fill[2], colors.fill[3], 1)
        bar.text:SetTextColor(colors.label[1], colors.label[2], colors.label[3], 1)
    end
    if bar.detailText then SetDetail(bar, detail)
    elseif detail ~= "" then label = label .. "  " .. detail end
    bar.text:SetText(label)
end

function ProgressBar.Start(bar, label, startedAt, rate, cap)
    if bar.statusColors then
        bar.statusColors = nil
        bar:SetMinMaxValues(0, 100)
        bar:SetStatusBarColor(tones.active.fill[1], tones.active.fill[2], tones.active.fill[3], 1)
        bar.text:SetTextColor(1, 1, 1, 1)
    end
    if bar.detailText then SetDetail(bar, "") end
    bar.progressLabel = label or "Working"
    bar.startedAt = startedAt or GetTime()
    bar.progressRate = rate or 7
    bar.progressCap = cap or 94
    bar.active = true
    bar.progressPercent = 0
    bar:SetValue(0)
    bar.text:SetText(bar.progressLabel .. "... 0%")
    bar:Show()
    SetProgressUpdate(bar)
end

function ProgressBar.Stop(bar)
    bar.active = false
    bar.startedAt = nil
    bar:SetScript("OnUpdate", nil)
    bar:Hide()
end

function ProgressBar.Complete(bar)
    bar:SetValue(100)
    ProgressBar.Stop(bar)
end
