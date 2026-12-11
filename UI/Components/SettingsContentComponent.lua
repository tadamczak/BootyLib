local UI = BootyLib.UI.Internal
local serial = 0

-- The host owns the rectangle and lifecycle; the provider owns its controller,
-- controls, transactions and page identity. One controller is reused per provider.
function UI.CreateSettingsContent(parent, host)
    local frame = UI.CreateContainer(nil, parent)
    local entries, current, selected = {}, nil, nil
    local api = {frame = frame}
    function api:Hide()
        if current then
            local ok, reason = current.controller:Hide()
            if ok == false then return false, reason end
            current.mount:Hide()
        end
        current, selected = nil, nil
        frame:Hide()
        return true
    end
    function api:Show(node)
        if selected == node and frame:IsShown() and current.controller:IsVisible() then return true end
        local ready, reason = self:Hide()
        if ready == false then return false, reason end
        local page = node.contentPage
        local entry = entries[page.provider]
        if not entry then
            serial = serial + 1
            entry = {mount = UI.CreateContainer(nil, frame)}
            entries[page.provider] = entry
            entry.mount:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            local ok, controller = pcall(page.create, entry.mount, {
                window = host.window, Print = host.Print or BootyLib.Print,
                controlPrefix = "BootySettingsContent" .. serial,
            })
            if not ok then entry.failure = tostring(controller)
            elseif type(controller) ~= "table" or type(controller.Show) ~= "function"
                or type(controller.Hide) ~= "function" or type(controller.OnResize) ~= "function"
                or type(controller.IsVisible) ~= "function" then
                entry.failure = "A Settings content factory must return Show/Hide/OnResize/IsVisible."
            else entry.controller = controller end
        end
        if entry.failure then error(entry.failure, 0) end
        entry.mount:SetWidth(frame:GetWidth()); entry.mount:SetHeight(frame:GetHeight())
        frame:Show(); entry.mount:Show()
        current, selected = entry, node
        local ran, ok, failure = pcall(entry.controller.Show,entry.controller,page.value)
        if not ran then failure,ok=ok,false end
        if ok == false then
            local closed, hidden, why = pcall(self.Hide,self)
            if not closed or hidden == false then failure=tostring(failure) .. "; cleanup: " .. tostring(closed and why or hidden) end
            if not ran then error(failure,0) end
            return false, failure
        end
        entry.controller:OnResize()
        return true
    end
    function api:Layout(x, y, width, height)
        frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        frame:SetWidth(width); frame:SetHeight(height)
        if current and frame:IsVisible() then
            current.mount:SetWidth(width); current.mount:SetHeight(height)
            current.controller:OnResize()
        end
    end
    frame:Hide()
    return api
end
