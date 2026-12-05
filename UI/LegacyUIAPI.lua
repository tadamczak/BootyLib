-- Compatibility for the published BootyLib 0.1.1 UI surface.
local ui = BootyLib.UI
local api = ui.ComponentsAPI
local legacy = {}
local names = {
    "AddToolbarBackground", "AnchorTooltip", "AnchorTooltipRightOfCursor", "ApplyButtonCaptionBaseline",
    "ApplyDropdownChoiceSurface", "ApplyGoldRadialHighlight", "ApplyRowBackground", "ApplyScrollRange",
    "ApplySelectionListStyle", "ApplyTextSizeDelta", "ArtBar", "AttachGoldHoverBorder",
    "AttachLabelTooltip", "AttachPlaceholder", "AttachSubtleRowHover", "AttachTooltip",
    "BindCheckboxLabel", "CalculateVisibleRows", "ClassicAsset", "CreateArrowButton",
    "CreateAspectImage", "CreateButton", "CreateCascadingMenu", "CreateCheckButton",
    "CreateChoiceField", "CreateClassIcon", "CreateClippedContent", "CreateColumnLabel",
    "CreateComponentLabel", "CreateConfirmation", "CreateContainer", "CreateContextMenu",
    "CreateControl", "CreateDatePicker", "CreateDeleteButton", "CreateDropdownButton",
    "CreateDropdownPanel", "CreateEditField", "CreateFramedEditBox", "CreateGoldToolbarButton",
    "CreateHeading", "CreateIconButton", "CreateItemListDialog", "CreateLabel",
    "CreateMenuItem", "CreateMessageFrame", "CreateModel", "CreateNoteDisplay",
    "CreatePerformanceBackground", "CreateProjectLeftAccent", "CreateReadOnlyDialog", "CreateReadOnlyInput",
    "CreateResizeGrip", "CreateResponsiveCanvas", "CreateScrollFrame", "CreateSearchBox",
    "CreateSelectionButton", "CreateSettingsButton", "CreateSliderFrame", "CreateStatusFrame",
    "CreateTextArea", "CreateTextEditor", "CreateTextPrompt", "CreateTexture",
    "CreateToolbarSurface", "CreateTooltip", "CreateWindowButton", "Dashboard",
    "DismissDropdownForControl", "ExtractedSurface", "ExtractedTextures", "FilterPanel",
    "FitButtonLabel", "GetFrameSpan", "GetItemLabel", "GetProductIcon",
    "GetSkin", "GetTextSizeDelta", "HUDTextures", "HandleItemClick",
    "HeadingSizes", "HideOpaquePopup", "InstallControlInput", "IsClassicSkin",
    "IsRoundedTextureShown", "ItemIcon", "JoinSurfaceEdges", "KeepTooltipAboveWindows",
    "LayoutAspectImage", "LayoutFlow", "LayoutPerformanceBackground", "LayoutResponsiveCanvas",
    "MakeTextAreaScrollable", "MeasureTextHeight", "MinimizedWindowHeight", "Navigation",
    "ProgressBar", "ReflowControlText", "RefreshClippedContent", "RefreshDropdownLayers",
    "RegisterDialogSurface", "RegisterEscapeDialog", "RegisterSkinCallback", "RegisterSkinnedControl",
    "RegisterSkinnedNavigation", "RegisterSkinnedScrollBar", "RegisterSkinnedSurface", "ResolveScrollLayout",
    "RoundedTextureRow", "SelectableTableRowEnter", "SelectableTableRowLeave", "SetActionButtonIcon",
    "SetAlternatingRowColor", "SetAtlasHighlight", "SetAtlasOutline", "SetAtlasSurface",
    "SetAttentionPulse", "SetButtonArtwork", "SetButtonBorderless", "SetButtonEnabled",
    "SetButtonLabelInsets", "SetButtonTextColor", "SetChevronButtonIcon", "SetClassicButtonCompact",
    "SetClassicButtonDisabled", "SetClassicButtonGold", "SetClassicButtonIcon", "SetClassicButtonLabelOffset",
    "SetClassicButtonSelected", "SetClassicButtonVariant", "SetClassicRowShade", "SetContourTexture",
    "SetHeadingIcon", "SetNavigationTabBorder", "SetOpenButtonBorder", "SetProjectButtonOutline",
    "SetRoundedHoverSurface", "SetRoundedTexture", "SetRoundedTextureColor", "SetRowColor",
    "SetScrollBarVisible", "SetSkin", "SetSkinPersistence", "SetSurfaceBorderVisible",
    "SetSurfaceCompact", "SetSurfaceHorizontalBorders", "SetSurfaceTransparent", "SetTextureBackground",
    "SetWindowButtonAction", "Settings", "ShortenText", "ShowItemTooltip",
    "ShowOpaquePopup", "SizeClassicButton", "Skins", "StyleActionButton",
    "StyleButton", "StyleDropdownChoice", "StyleProjectPopup", "StyleSelectableTableRow",
    "StyleWarmListRow", "Table", "TextColors", "Theme",
    "UpdateScrollFrame", "UpdateWarmListBorder", "WarmListEnter", "WarmListLeave",
    "Window", "WindowStack",
}

local modules = {
    ArtBar = {"Apply", "Create", "SetValue"},
    Dashboard = {
        "ApplyChrome", "ApplyMinimizedChrome", "BindResize", "BindWindow", "CreateMinimapButton",
        "CreatePages", "CreateStatusBar", "CreateWindow", "GetChromeLayout", "HeaderNeedsCompactTitle",
        "OpenWindow", "PlaceWindowControls", "ResolveMinimapPosition", "RestoreGeometry", "SetBottomTabSeam",
        "SetStatus", "SetTabBody", "ToggleWindow", "UpdateTitleMetrics",
    },
    ExtractedSurface = {"Apply", "Refresh"},
    FilterPanel = {"Refresh", "SetCaption"},
    Navigation = {"Create", "FitTabCaption", "SetActive"},
    ProgressBar = {"Complete", "Create", "Start", "Stop"},
    Settings = {
        "CreateAccordion", "CreateCheckbox", "CreateColor", "CreateFactory", "CreatePercentageField",
        "CreateSavedCheckbox", "CreateSavedTextField", "CreateSection", "CreateSectionAccordion", "CreateSlider",
        "LayoutGrid", "OnViewportSizeChanged", "SetCheckboxEnabled", "SetSliderEnabled", "SetTextFieldEnabled",
        "SynchronizeSlider", "UpdateScroll",
    },
    Table = {"AllocateColumnWidths", "ApplyHeaderHover", "Cell", "Create", "CreateHeader", "FitHeaders", "LayoutViewport"},
    Window = {"ApplyProjectSurface", "Create", "CreateAttached", "CreateProjectConfirmation", "MakeResizable", "MinimizedHeight", "StyleProjectDialog"},
    WindowStack = {
        "Attach", "FocusFrom", "GetBand", "GetOwner", "GetWindow", "Raise", "Register", "SetOwner",
        "Sync", "Track", "WithOwner", "bandSize", "overlays", "windows",
    },
}

for _, name in ipairs(names) do
    local value = assert(api[name], "Missing BootyLib legacy UI export: " .. name)
    local members = modules[name]
    if members then
        local view = {}
        for _, member in ipairs(members) do
            view[member] = assert(value[member], "Missing BootyLib legacy UI export: " .. name .. "." .. member)
        end
        legacy[name] = view
    else
        legacy[name] = value
    end
end

-- Existing Raider builds participate in the same dropdown dismissal lifecycle.
setmetatable(legacy, {
    __index = function(_, name)
        if name == "openDropdownPanel" then return api.openDropdownPanel end
    end,
    __newindex = function(self, name, value)
        if name == "openDropdownPanel" then
            api.openDropdownPanel = value
        else
            rawset(self, name, value)
        end
    end,
})
ui.Components = legacy
