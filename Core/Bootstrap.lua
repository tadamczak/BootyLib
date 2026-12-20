local memoryBeforeLoad = type(gcinfo) == "function" and gcinfo() or nil
BootyLib = BootyLib or {}
local Lib = BootyLib
Lib.version = "1.1.1-dev.1"
Lib.API_VERSION = 1
Lib.Core = Lib.Core or {}
Lib.Services = Lib.Services or {}
Lib.UI = Lib.UI or { ComponentsAPI = {} }
Lib.UI.ComponentsAPI = Lib.UI.ComponentsAPI or {}
Lib.UI.Internal = Lib.UI.Internal or {}
function Lib.UI.ResolveSettingsSearch()
    return Lib.Core.SettingsSearch
end
Lib.Diagnostics = Lib.Diagnostics or {startedAt = type(GetTime) == "function" and GetTime() or 0, events = 0, uiRefreshes = 0, scans = 0}
Lib.Diagnostics.memoryBeforeLoad = memoryBeforeLoad
function Lib.Diagnostics.Count(metric)
    Lib.Diagnostics[metric] = (tonumber(Lib.Diagnostics[metric]) or 0) + 1
end
function Lib.Print(message, owner)
    owner = owner or (Lib.Core.Runtime and Lib.Core.Runtime.suite and "BootySuite" or "BootyLib")
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd36b[" .. owner .. "]|r " .. tostring(message)) end
end
