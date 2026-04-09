---@diagnostic disable: undefined-global
local _, Ext = ...

local currentOpenDropdown

local function ApplyBackdrop(frame)
    if not frame.SetBackdrop then
        Mixin(frame, BackdropTemplateMixin)
    end

    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
end

local function CloseOpenDropdown()
    if currentOpenDropdown and currentOpenDropdown:IsShown() then
        currentOpenDropdown:Hide()
    end
    currentOpenDropdown = nil
end

local function GetThemeColor(GUI)
    if GUI and GUI.GetThemeColor then
        return GUI.GetThemeColor()
    end
    return { r = 1, g = 0.5, b = 0 }
end

local function CreatePluginCheckbox(parent, label, getValue, setValue)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(220, 24)

    local button = CreateFrame("Button", nil, container, "BackdropTemplate")
    button:SetSize(18, 18)
    button:SetPoint("LEFT", 0, 0)
    ApplyBackdrop(button)
    button:SetBackdropColor(0.12, 0.12, 0.12, 1)
    button:SetBackdropBorderColor(0.28, 0.28, 0.28, 1)

    button.Check = button:CreateTexture(nil, "OVERLAY")
    button.Check:SetTexture("Interface\\Buttons\\WHITE8x8")
    button.Check:SetPoint("CENTER")
    button.Check:SetSize(10, 10)
    button:SetHighlightTexture("Interface\\Buttons\\WHITE8x8", "ADD")

    local text = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", button, "RIGHT", 8, 0)
    text:SetText(label)
    text:SetTextColor(0.85, 0.85, 0.85)

    local function UpdateState()
        local checked = not not getValue()
        local color = GetThemeColor(_G.DandersFrames and _G.DandersFrames.GUI)
        button.Check:SetVertexColor(color.r, color.g, color.b, checked and 1 or 0)
        button.Check:SetShown(checked)
    end

    button:SetScript("OnClick", function()
        setValue(not not getValue())
        UpdateState()
        if _G.DandersFrames and _G.DandersFrames.UpdateAll then
            _G.DandersFrames:UpdateAll()
        end
        if parent.RefreshStates then
            parent:RefreshStates()
        end
    end)

    container.Refresh = UpdateState
    container:SetScript("OnShow", UpdateState)
    UpdateState()

    return container
end

local function CreatePluginDropdown(parent, label, options, getValue, setValue)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(260, 50)

    local lbl = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", 0, 0)
    lbl:SetText(label)
    lbl:SetTextColor(0.85, 0.85, 0.85)

    local button = CreateFrame("Button", nil, container, "BackdropTemplate")
    button:SetPoint("TOPLEFT", 0, -16)
    button:SetPoint("TOPRIGHT", 0, -16)
    button:SetHeight(24)
    ApplyBackdrop(button)
    button:SetBackdropColor(0.12, 0.12, 0.12, 1)
    button:SetBackdropBorderColor(0.28, 0.28, 0.28, 1)

    button.Text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.Text:SetPoint("LEFT", 8, 0)
    button.Text:SetPoint("RIGHT", -20, 0)
    button.Text:SetJustifyH("LEFT")
    button.Text:SetTextColor(0.85, 0.85, 0.85)

    local arrow = button:CreateTexture(nil, "OVERLAY")
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetSize(12, 12)
    arrow:SetTexture("Interface\\AddOns\\DandersFrames\\Media\\Icons\\expand_more")
    arrow:SetVertexColor(0.65, 0.65, 0.65)

    local menuFrame = CreateFrame("Frame", nil, button, "BackdropTemplate")
    menuFrame:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2)
    menuFrame:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -2)
    menuFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    menuFrame:SetClampedToScreen(true)
    ApplyBackdrop(menuFrame)
    menuFrame:SetBackdropColor(0.08, 0.08, 0.08, 0.98)
    menuFrame:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)
    menuFrame:Hide()

    menuFrame:SetScript("OnHide", function()
        if currentOpenDropdown == menuFrame then
            currentOpenDropdown = nil
        end
    end)

    local sortedOptions = {}
    if options._order then
        for _, key in ipairs(options._order) do
            if options[key] then
                table.insert(sortedOptions, { key = key, value = options[key] })
            end
        end
    else
        for key, value in pairs(options) do
            if key ~= "_order" then
                table.insert(sortedOptions, { key = key, value = value })
            end
        end
        table.sort(sortedOptions, function(a, b)
            return tostring(a.value) < tostring(b.value)
        end)
    end

    local menuHeight = 0
    for index, option in ipairs(sortedOptions) do
        local menuButton = CreateFrame("Button", nil, menuFrame)
        menuButton:SetPoint("TOPLEFT", 2, -2 - (index - 1) * 22)
        menuButton:SetPoint("TOPRIGHT", -2, -2 - (index - 1) * 22)
        menuButton:SetHeight(22)

        menuButton.Text = menuButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        menuButton.Text:SetPoint("LEFT", 8, 0)
        menuButton.Text:SetText(option.value)
        menuButton.Text:SetTextColor(0.85, 0.85, 0.85)

        menuButton.Highlight = menuButton:CreateTexture(nil, "HIGHLIGHT")
        menuButton.Highlight:SetAllPoints()
        local color = GetThemeColor(_G.DandersFrames and _G.DandersFrames.GUI)
        menuButton.Highlight:SetColorTexture(color.r, color.g, color.b, 0.25)

        menuButton:SetScript("OnClick", function()
            setValue(option.key)
            CloseOpenDropdown()
            if _G.DandersFrames and _G.DandersFrames.UpdateAll then
                _G.DandersFrames:UpdateAll()
            end
            if container.Refresh then
                container:Refresh()
            end
            if parent.RefreshStates then
                parent:RefreshStates()
            end
        end)

        menuHeight = menuHeight + 22
    end

    menuFrame:SetHeight(menuHeight + 4)

    function container:Refresh()
        local value = getValue()
        button.Text:SetText(options[value] or tostring(value) or "Select...")
    end

    button:SetScript("OnClick", function()
        if menuFrame:IsShown() then
            CloseOpenDropdown()
        else
            CloseOpenDropdown()
            menuFrame:Show()
            currentOpenDropdown = menuFrame
        end
    end)

    button:SetScript("OnHide", CloseOpenDropdown)
    container:SetScript("OnShow", function() container:Refresh() end)
    container:Refresh()

    return container
end

function Ext:BuildPinnedExtSection(GUI, selfPage, Add, AddSpace)
    local mode = GUI.SelectedMode or "party"
    self.activeSetByMode[mode] = self.activeSetByMode[mode] or 1

    local function GetMode()
        return GUI.SelectedMode or "party"
    end

    local function GetActiveSetIndex()
        local currentMode = GetMode()
        Ext.activeSetByMode[currentMode] = Ext.activeSetByMode[currentMode] or 1
        return Ext.activeSetByMode[currentMode]
    end

    local function GetPluginSet()
        return Ext:GetSetDB(GetMode(), GetActiveSetIndex())
    end

    local function GetSetName(setIndex)
        local sourceSet = Ext:GetSourcePinnedSet(GetMode(), setIndex)
        local name = sourceSet and sourceSet.name or ("Pinned " .. setIndex)
        if not name or name == "" then
            name = "Pinned " .. setIndex
        end
        return name
    end

    AddSpace(12, "both")

    local introGroup = GUI:CreateSettingsGroup(selfPage.child, 560)
    introGroup:AddWidget(GUI:CreateHeader(selfPage.child, "Pinned Extensions"), 40)
    introGroup:AddWidget(GUI:CreateLabel(selfPage.child, "Companion addon settings for pinned layout source and pinned auto-populate extensions. These settings live outside DandersFrames so they survive official addon updates.", 530), 58)
    introGroup:AddWidget(GUI:CreateLabel(selfPage.child, "Use the native controls above for pinned player selection, role filters, spacing, movers, and lock state. The plugin only adds the missing pinned features below.", 530), 48)
    Add(introGroup, nil, "both")

    local tabContainer = CreateFrame("Frame", nil, selfPage.child)
    tabContainer:SetSize(460, 32)
    Add(tabContainer, 32, "both")

    local tabButtons = {}
    local function RefreshTabs()
        local activeSet = GetActiveSetIndex()
        local theme = GetThemeColor(GUI)
        for setIndex, tab in ipairs(tabButtons) do
            local isActive = setIndex == activeSet
            if isActive then
                tab:SetBackdropColor(0.18, 0.18, 0.18, 1)
                tab:SetBackdropBorderColor(theme.r, theme.g, theme.b, 1)
                tab.text:SetTextColor(theme.r, theme.g, theme.b)
            else
                tab:SetBackdropColor(0.1, 0.1, 0.1, 1)
                tab:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)
                tab.text:SetTextColor(0.55, 0.55, 0.55)
            end
            tab.text:SetText(GetSetName(setIndex))
        end
    end

    for setIndex = 1, Ext.SET_COUNT do
        local tab = CreateFrame("Button", nil, tabContainer, "BackdropTemplate")
        tab:SetSize(120, 28)
        tab:SetPoint("LEFT", tabContainer, "LEFT", (setIndex - 1) * 124, 0)
        ApplyBackdrop(tab)
        tab:SetBackdropColor(0.1, 0.1, 0.1, 1)
        tab:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)

        tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tab.text:SetPoint("CENTER")

        tab:SetScript("OnClick", function()
            local currentMode = GetMode()
            Ext.activeSetByMode[currentMode] = setIndex
            if GUI.RefreshCurrentPage then
                GUI:RefreshCurrentPage()
            else
                RefreshTabs()
            end
        end)
        tab:SetScript("OnEnter", function(selfTab)
            if GetActiveSetIndex() ~= setIndex then
                selfTab:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)
                selfTab.text:SetTextColor(0.75, 0.75, 0.75)
            end
        end)
        tab:SetScript("OnLeave", RefreshTabs)
        tabButtons[setIndex] = tab
    end
    RefreshTabs()

    AddSpace(10, "both")

    local layoutOptions = {
        current = "Match Current Mode",
        party = "Use Party Layout",
        raid = "Use Raid Layout",
        _order = { "current", "party", "raid" },
    }
    local sortOptions = {
        NONE = "No Sorting",
        TANK_HEALER_DPS = "Tank > Healer > DPS",
        TANK_DPS_HEALER = "Tank > DPS > Healer",
        HEALER_TANK_DPS = "Healer > Tank > DPS",
        HEALER_DPS_TANK = "Healer > DPS > Tank",
        DPS_TANK_HEALER = "DPS > Tank > Healer",
        DPS_HEALER_TANK = "DPS > Healer > Tank",
        SELF_TANK_HEALER_DPS = "Self > Tank > Healer > DPS",
        SELF_TANK_DPS_HEALER = "Self > Tank > DPS > Healer",
        SELF_HEALER_TANK_DPS = "Self > Healer > Tank > DPS",
        SELF_HEALER_DPS_TANK = "Self > Healer > DPS > Tank",
        SELF_DPS_TANK_HEALER = "Self > DPS > Tank > Healer",
        SELF_DPS_HEALER_TANK = "Self > DPS > Healer > Tank",
        _order = {
            "NONE",
            "TANK_HEALER_DPS",
            "TANK_DPS_HEALER",
            "HEALER_TANK_DPS",
            "HEALER_DPS_TANK",
            "DPS_TANK_HEALER",
            "DPS_HEALER_TANK",
            "SELF_TANK_HEALER_DPS",
            "SELF_TANK_DPS_HEALER",
            "SELF_HEALER_TANK_DPS",
            "SELF_HEALER_DPS_TANK",
            "SELF_DPS_TANK_HEALER",
            "SELF_DPS_HEALER_TANK",
        },
    }

    local layoutGroup = GUI:CreateSettingsGroup(selfPage.child, 270)
    layoutGroup:AddWidget(GUI:CreateHeader(selfPage.child, "Plugin Layout"), 40)
    layoutGroup:AddWidget(CreatePluginDropdown(selfPage.child, "Layout Source", layoutOptions, function()
        return GetPluginSet().layoutSource
    end, function(value)
        GetPluginSet().layoutSource = value
        Ext:RefreshPinnedSet(GetMode(), GetActiveSetIndex(), "layout")
    end), 55)
    layoutGroup:AddWidget(GUI:CreateLabel(selfPage.child, "Only pinned frames use this override. Main Party and Raid layouts stay untouched.", 240), 46)
    Add(layoutGroup, nil, 1)

    local autoGroup = GUI:CreateSettingsGroup(selfPage.child, 270)
    autoGroup:AddWidget(GUI:CreateHeader(selfPage.child, "Plugin Auto-Populate"), 40)
    autoGroup:AddWidget(GUI:CreateLabel(selfPage.child, "Role filters still come from the native page above. The plugin adds self-inclusion and post-populate sorting.", 240), 58)
    autoGroup:AddWidget(CreatePluginCheckbox(selfPage.child, "Auto-add Self", function()
        return GetPluginSet().autoAddSelf
    end, function(currentValue)
        GetPluginSet().autoAddSelf = not currentValue
        Ext:RefreshPinnedSet(GetMode(), GetActiveSetIndex(), "autopop")
    end), 28)
    autoGroup:AddWidget(CreatePluginDropdown(selfPage.child, "Sort Order", sortOptions, function()
        return GetPluginSet().autoSortOrder
    end, function(value)
        GetPluginSet().autoSortOrder = value
        Ext:RefreshPinnedSet(GetMode(), GetActiveSetIndex(), "autopop")
    end), 55)
    Add(autoGroup, nil, 2)

    local visibilityGroup = GUI:CreateSettingsGroup(selfPage.child, 560)
    visibilityGroup:AddWidget(GUI:CreateHeader(selfPage.child, "Plugin Visibility"), 40)
    visibilityGroup:AddWidget(GUI:CreateLabel(selfPage.child, "When enabled, players displayed in this pinned set are removed from the normal Party or Raid frame section. The pinned copies stay visible.", 530), 48)
    visibilityGroup:AddWidget(CreatePluginCheckbox(selfPage.child, "Hide This Set From Main Frames", function()
        return GetPluginSet().hideFromMain
    end, function(currentValue)
        GetPluginSet().hideFromMain = not currentValue
        Ext:RefreshPinnedSet(GetMode(), GetActiveSetIndex(), "full")
    end), 28)
    Add(visibilityGroup, nil, "both")
end

function Ext:ApplyOptionsPatches()
    if self.optionsPatched then return end

    local DF = self:GetDF()
    if not DF or not DF.SetupGUIPages then return end

    self.origSetupGUIPages = self.origSetupGUIPages or DF.SetupGUIPages

    function DF:SetupGUIPages(GUI, CreateCategory, CreateSubTab, BuildPage)
        local pinnedPage

        local function WrappedCreateSubTab(categoryName, name, label)
            local page = CreateSubTab(categoryName, name, label)
            if name == "general_pinnedframes" then
                pinnedPage = page
            end
            return page
        end

        local function WrappedBuildPage(page, builderFunc)
            if page == pinnedPage then
                local originalBuilder = builderFunc
                return BuildPage(page, function(selfPage, db, Add, AddSpace, AddSyncPoint)
                    originalBuilder(selfPage, db, Add, AddSpace, AddSyncPoint)
                    Ext:BuildPinnedExtSection(GUI, selfPage, Add, AddSpace)
                end)
            end

            return BuildPage(page, builderFunc)
        end

        return Ext.origSetupGUIPages(self, GUI, CreateCategory, WrappedCreateSubTab, WrappedBuildPage)
    end

    self.optionsPatched = true
end



