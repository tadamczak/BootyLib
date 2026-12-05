local UI = BootyLib.UI.ComponentsAPI

local textures = {
    pressed = "Interface\\Buttons\\UI-Quickslot-Depress",
    checked = "Interface\\Buttons\\CheckButtonHilight",
    hover = "Interface\\Buttons\\ButtonHilight-Square",
    autocast = "Interface\\Buttons\\UI-AutoCastableOverlay",
}
UI.NativeActionButtonTextures = textures

function UI.CreateNativeActionButtonFeedback(button, variant, anchor)
    local path = assert(textures[variant], "Unknown native action button feedback.")
    local texture = UI.CreateTexture(button, nil, "OVERLAY")
    anchor = anchor or button
    if variant == "checked" or variant == "hover" then
        texture:SetTexture(path)
        texture:SetBlendMode("ADD")
        texture:SetAllPoints(anchor)
        if variant == "checked" then button:SetCheckedTexture(texture) end
    else
        texture:SetAllPoints(anchor)
        if variant == "autocast" then
            -- The native 64px texture has a transparent margin around its 37px artwork.
            texture:SetTexCoord(13/64,50/64,13/64,50/64)
        end
        texture:SetTexture(path)
        texture:Hide()
    end
    return texture
end

function UI.ApplyNativeActionButtonSurface(button)
    UI.ApplyDropdownChoiceSurface(button)
    button:SetBackdropBorderColor(0,0,0,0)
end

function UI.SetNativeActionButtonBackground(button, visible)
    button:SetBackdropColor(0.08,0.08,0.08,visible and 0.95 or 0)
end

function UI.SetActionButtonOutlineOpacity(outline, alpha, color)
    if color then
        outline:SetAlpha(1)
        outline:SetBackdropBorderColor(color[1],color[2],color[3],alpha)
    else
        outline:SetAlpha(alpha)
        outline:SetBackdropBorderColor(0,0,0,0)
    end
end

-- A square native hover may reuse a region formerly owned by the rounded painter.
-- Clear its old crop and verify writes before the owner can cache a painted state.
function UI.SetNativeActionButtonHover(button, texture, shown, r, g, b, a)
    if texture:SetTexture(textures.hover) == false then error("Native hover texture was declined.") end
    if texture:SetTexCoord(0,1,0,1) == false then error("Native hover coordinates were declined.") end
    texture:SetBlendMode("ADD")
    texture:ClearAllPoints()
    texture:SetAllPoints(button)
    texture:SetVertexColor(r,g,b,a)
    local accepted
    if shown then accepted = texture:Show() else accepted = texture:Hide() end
    local actual = texture:IsShown()
    if accepted == false or (actual ~= nil and actual ~= false and actual ~= 0) ~= shown then error("Native hover visibility was declined.") end
end
