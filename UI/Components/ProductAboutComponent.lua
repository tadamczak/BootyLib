local UI = BootyLib.UI.ComponentsAPI

function BootyLib.UI.Internal.CreateProductAboutPanel(page, options)
    local title
    if options.showHeading ~= false then
        title = UI.CreateHeading(page, "About", 1, "gold", "about")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 6, -10)
        title:Show()
    end
    local background = options.backgroundArtwork
    local artwork = UI.CreateTexture(page, nil, background and "BACKGROUND" or "ARTWORK")
    local uvRight, uvBottom, layoutFade
    if background then
        uvRight, uvBottom = background.uvRight or 1, background.uvBottom or 1
        artwork:SetAllPoints(page)
        artwork.bootyImageAspect = background.aspect
        UI.SetTextureSource(artwork, background.path, 0, uvRight, 0, uvBottom)
        local tint = background.tint or 1
        artwork:SetVertexColor(tint, tint, tint, 1)
        layoutFade = UI.CreateArtworkFade(page, artwork, true)
    else
        artwork:SetPoint("RIGHT", page, "RIGHT", -4, 0)
        UI.SetTextureSource(artwork, "Interface\\AddOns\\BootyLib\\Textures\\AboutArtwork", 0.066, 0.934, 0, 1)
        artwork:SetAlpha(0.88)
    end

    local name = UI.CreateHeading(page, options.name, 1, "gold")
    name:SetPoint("CENTER", page, "LEFT", 105, 34)
    local function Detail(caption, value, previous, gap)
        local label = UI.CreateLabel(page, nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -gap)
        label:SetText(caption)
        local detail = UI.CreateLabel(page, nil, "OVERLAY", "GameFontHighlight")
        detail:SetPoint("LEFT", label, "RIGHT", 8, 0)
        detail:SetText(value)
        return label, detail
    end
    local lastLabel, versionText = Detail("Current version:", options.version, name, 14)
    local statusText, lastCheck
    if options.releaseVersion then
        lastLabel = Detail("Release version:", options.releaseVersion, lastLabel, 12)
    end
    local failedStatus = "Failed to check for update. Check GitHub for latest version."
    if options.showUpdateCheck then
        lastLabel, statusText = Detail("Update status:", failedStatus, lastLabel, 12)
        statusText:SetWidth(310)
        statusText:SetJustifyH("LEFT")
        lastLabel, lastCheck = Detail("Last check:", "Never", lastLabel, 12)
        local checkButton = UI.CreateButton(page, nil, "Check for updates!", 142, 22)
        checkButton:SetPoint("TOPLEFT", lastLabel, "BOTTOMLEFT", 0, -14)
        checkButton:SetScript("OnClick", function() if options.checkVersion then options.checkVersion() end end)
    end

    local author = UI.CreateLabel(page, nil, "OVERLAY", "GameFontHighlight")
    author:SetPoint("BOTTOM", page, "BOTTOM", 0, 28)
    author:SetTextColor(unpack(UI.Theme.colors.goldText))
    author:SetText(options.author)
    if options.footer then
        local footer = UI.CreateLabel(page, nil, "OVERLAY", "GameFontNormalSmall")
        footer:SetPoint("TOP", author, "BOTTOM", 0, -5)
        footer:SetText(options.footer)
        footer:SetTextColor(unpack(UI.Theme.colors.goldText))
    end
    local lastWidth, lastHeight
    local function ResizeArtwork()
        local pageWidth, pageHeight = UI.GetFrameSpan(page)
        if background then
            if not pageWidth or not pageHeight or pageWidth <= 0 or pageHeight <= 0
                or pageWidth == lastWidth and pageHeight == lastHeight then return end
            UI.SetAspectCoverTexCoord(artwork, pageWidth, pageHeight, 0, uvRight, 0, uvBottom)
            layoutFade(pageWidth, pageHeight)
            lastWidth, lastHeight = pageWidth, pageHeight
            return
        end
        local height = math.max(1, math.min(382, pageHeight - 12, pageWidth * 0.46))
        artwork:SetHeight(height)
        artwork:SetWidth(height * 0.868)
    end
    page:SetScript("OnSizeChanged", ResizeArtwork)
    ResizeArtwork()
    return {
        frame = page, page = page, title = title, productName = name, versionText = versionText,
        OnResize = ResizeArtwork,
        Hide = function() page:Hide() end,
        Show = function(self)
            if options.getVersionStatus then
                self:SetUpdateStatus(options.getVersionStatus(), options.getLastSuccessfulCheck and options.getLastSuccessfulCheck())
            end
            ResizeArtwork()
            page:Show()
        end,
        SetUpdateStatus = function(_, value, timestamp)
            if not statusText then return end
            statusText:SetText(value or failedStatus)
            lastCheck:SetText(timestamp and date("%Y-%m-%d %H:%M", timestamp) or "Never")
        end,
    }
end
