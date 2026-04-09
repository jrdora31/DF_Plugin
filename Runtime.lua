---@diagnostic disable: undefined-global
local _, Ext = ...

local ROLE_SORT_ORDERS = {
    NONE = nil,
    TANK_HEALER_DPS = { TANK = 1, HEALER = 2, DAMAGER = 3, NONE = 4 },
    TANK_DPS_HEALER = { TANK = 1, DAMAGER = 2, HEALER = 3, NONE = 4 },
    HEALER_TANK_DPS = { HEALER = 1, TANK = 2, DAMAGER = 3, NONE = 4 },
    HEALER_DPS_TANK = { HEALER = 1, DAMAGER = 2, TANK = 3, NONE = 4 },
    DPS_TANK_HEALER = { DAMAGER = 1, TANK = 2, HEALER = 3, NONE = 4 },
    DPS_HEALER_TANK = { DAMAGER = 1, HEALER = 2, TANK = 3, NONE = 4 },
    SELF_TANK_HEALER_DPS = { SELF = 1, TANK = 2, HEALER = 3, DAMAGER = 4, NONE = 5 },
    SELF_TANK_DPS_HEALER = { SELF = 1, TANK = 2, DAMAGER = 3, HEALER = 4, NONE = 5 },
    SELF_HEALER_TANK_DPS = { SELF = 1, HEALER = 2, TANK = 3, DAMAGER = 4, NONE = 5 },
    SELF_HEALER_DPS_TANK = { SELF = 1, HEALER = 2, DAMAGER = 3, TANK = 4, NONE = 5 },
    SELF_DPS_TANK_HEALER = { SELF = 1, DAMAGER = 2, TANK = 3, HEALER = 4, NONE = 5 },
    SELF_DPS_HEALER_TANK = { SELF = 1, DAMAGER = 2, HEALER = 3, TANK = 4, NONE = 5 },
}

local function GetGroupRoster()
    local roster = {}
    local numMembers = GetNumGroupMembers()

    if numMembers == 0 then
        local name = GetUnitName("player", true)
        roster[name] = name
        return roster
    end

    if IsInRaid() then
        for i = 1, numMembers do
            local name = GetRaidRosterInfo(i)
            if name then
                roster[name] = name
                local shortName = name:match("([^%-]+)") or name
                if shortName ~= name then
                    roster[shortName] = name
                end
            end
        end
    else
        local playerName = GetUnitName("player", true)
        roster[playerName] = playerName

        for i = 1, 4 do
            local unit = "party" .. i
            if UnitExists(unit) then
                local fullName = GetUnitName(unit, true)
                if fullName then
                    local shortName = fullName:match("([^%-]+)") or fullName
                    roster[fullName] = fullName
                    roster[shortName] = fullName
                end
            end
        end
    end

    return roster
end

local function BuildRosterSortMaps()
    local roleMap = {}
    local selfMap = {}
    local numMembers = GetNumGroupMembers()
    local isRaid = IsInRaid()

    if numMembers == 0 then
        local fullName = GetUnitName("player", true)
        if fullName then
            local shortName = fullName:match("([^%-]+)") or fullName
            roleMap[fullName] = "DAMAGER"
            roleMap[shortName] = "DAMAGER"
            selfMap[fullName] = true
            selfMap[shortName] = true
        end
        return roleMap, selfMap
    end

    for i = 1, numMembers do
        local unit = isRaid and ("raid" .. i) or (i == 1 and "player" or ("party" .. (i - 1)))
        local fullName = GetUnitName(unit, true)
        if fullName then
            local shortName = fullName:match("([^%-]+)") or fullName
            local role = UnitGroupRolesAssigned(unit)
            if role == "NONE" then role = "DAMAGER" end

            roleMap[fullName] = role
            roleMap[shortName] = role

            if UnitIsUnit(unit, "player") then
                selfMap[fullName] = true
                selfMap[shortName] = true
            end
        end
    end

    return roleMap, selfMap
end

local function GetSortTokenForPlayer(playerName, roleMap, selfMap, preferSelf)
    local shortName = playerName and (playerName:match("([^%-]+)") or playerName)
    if preferSelf and (selfMap[playerName] or (shortName and selfMap[shortName])) then
        return "SELF"
    end
    return roleMap[playerName] or (shortName and roleMap[shortName]) or "NONE"
end

local function SortPlayersByConfiguredRole(set, extSet)
    local sortOrder = ROLE_SORT_ORDERS[extSet and extSet.autoSortOrder or "NONE"]
    if not sortOrder or not set or not set.players or #set.players <= 1 then
        return false
    end

    local roleMap, selfMap = BuildRosterSortMaps()
    local preferSelf = sortOrder.SELF ~= nil
    local before = table.concat(set.players, "\031")

    table.sort(set.players, function(a, b)
        local tokenA = GetSortTokenForPlayer(a, roleMap, selfMap, preferSelf)
        local tokenB = GetSortTokenForPlayer(b, roleMap, selfMap, preferSelf)
        local weightA = sortOrder[tokenA] or 99
        local weightB = sortOrder[tokenB] or 99
        if weightA ~= weightB then
            return weightA < weightB
        end
        return string.lower(a or "") < string.lower(b or "")
    end)

    return before ~= table.concat(set.players, "\031")
end

function Ext:ApplyRuntimePatches()
    if self.runtimePatched then return end

    local DF = self:GetDF()
    if not DF or not DF.PinnedFrames then return end

    local PinnedFrames = DF.PinnedFrames

    self.origIsRaidFrame = self.origIsRaidFrame or DF.IsRaidFrame
    self.origIterateAllFrames = self.origIterateAllFrames or DF.IterateAllFrames
    self.origInitializeHeaderChild = self.origInitializeHeaderChild or DF.InitializeHeaderChild
    self.origRefreshLiveFrames = self.origRefreshLiveFrames or DF.RefreshLiveFrames
    self.origUpdateAllRoleIcons = self.origUpdateAllRoleIcons or DF.UpdateAllRoleIcons
    self.origUpdateAllFramesStatusIcons = self.origUpdateAllFramesStatusIcons or DF.UpdateAllFramesStatusIcons
    self.origRefreshAllFonts = self.origRefreshAllFonts or DF.RefreshAllFonts
    self.origProcessRoleUpdate = self.origProcessRoleUpdate or DF.ProcessRoleUpdate
    self.origUpdateAll = self.origUpdateAll or DF.UpdateAll
    self.origFullProfileRefresh = self.origFullProfileRefresh or DF.FullProfileRefresh
    self.origPinnedApplyLayoutSettings = self.origPinnedApplyLayoutSettings or PinnedFrames.ApplyLayoutSettings

    function DF:IteratePinnedFrames(callback)
        if not callback or not DF.PinnedFrames or not DF.PinnedFrames.headers then return end

        for setIndex = 1, Ext.SET_COUNT do
            local header = DF.PinnedFrames.headers[setIndex]
            if header then
                for i = 1, 40 do
                    local frame = header:GetAttribute("child" .. i)
                    if frame and frame.unit then
                        if callback(frame, i, frame.unit, setIndex) then
                            return true
                        end
                    end
                end
            end
        end
    end

    function DF:GetPinnedLayoutMode(setOrIndex, actualMode)
        return Ext:GetPinnedLayoutMode(setOrIndex, actualMode)
    end

    function DF:GetPinnedLayoutDB(setOrIndex, actualMode)
        return Ext:GetPinnedLayoutDB(setOrIndex, actualMode)
    end

    function DF:RegisterPinnedFrameLayout(frame, layoutMode)
        Ext:RegisterPinnedFrameLayout(frame, layoutMode)
    end

    function DF:GetFrameLayoutMode(frame)
        return Ext:GetFrameLayoutMode(frame)
    end

    function DF:IsRaidFrame(frame)
        return Ext:GetFrameLayoutMode(frame) == "raid"
    end

    function DF:GetFrameDB(frame)
        return DF:GetDB(Ext:GetFrameLayoutMode(frame))
    end

    function DF:InitializeHeaderChild(frame)
        Ext.origInitializeHeaderChild(self, frame)
        if not frame or not frame.isPinnedFrame then return end

        local function ApplyPinnedLayoutIdentity(target)
            local parent = target:GetParent()
            local parentName = parent and parent:GetName() or ""
            local setIndex = tonumber(parentName:match("DandersPinned(%d+)")) or 1
            local layoutMode = Ext:GetPinnedLayoutMode(setIndex)
            local layoutDB = Ext:GetPinnedLayoutDB(setIndex)

            Ext:RegisterPinnedFrameLayout(target, layoutMode)
            if layoutDB then
                target:SetSize(layoutDB.frameWidth or 120, layoutDB.frameHeight or 50)
            end
        end

        ApplyPinnedLayoutIdentity(frame)

        if not frame.dfPinnedExtHooksInstalled then
            frame:HookScript("OnShow", function(selfFrame)
                ApplyPinnedLayoutIdentity(selfFrame)
            end)
            frame:HookScript("OnAttributeChanged", function(selfFrame, name)
                if name == "unit" then
                    ApplyPinnedLayoutIdentity(selfFrame)
                end
            end)
            frame.dfPinnedExtHooksInstalled = true
        end
    end

    function DF:IterateAllFrames(callback)
        if not callback then return end

        local seen = {}
        local function wrapped(frame, ...)
            if not frame or seen[frame] then return end
            seen[frame] = true
            return callback(frame, ...)
        end

        if Ext.origIterateAllFrames then
            if Ext.origIterateAllFrames(self, wrapped) then
                return true
            end
        else
            if self.IteratePartyFrames and self:IteratePartyFrames(wrapped) then return true end
            if self.IterateRaidFrames and self:IterateRaidFrames(wrapped) then return true end
        end

        if self.IteratePinnedFrames then
            return self:IteratePinnedFrames(wrapped)
        end
    end

    function PinnedFrames:AutoPopulateSet(set, roster)
        if not set then return false end

        local actualMode = Ext:GetActualMode()
        local setIndex = Ext:GetSetIndex(set, actualMode)
        local extSet = Ext:GetSetDB(actualMode, setIndex)
        local autoAddSelf = extSet.autoAddSelf
        local changed = false

        roster = roster or GetGroupRoster()
        if not set.manualPlayers then set.manualPlayers = {} end

        local hasAnyAutoFilter = set.autoAddTanks or set.autoAddHealers or set.autoAddDPS or autoAddSelf
        local existingPlayers = {}
        for _, playerName in ipairs(set.players) do
            local shortName = playerName:match("([^%-]+)") or playerName
            existingPlayers[shortName] = true
        end

        local numMembers = GetNumGroupMembers()
        if numMembers == 0 then
            local fullName = GetUnitName("player", true)
            local shortName = fullName and (fullName:match("([^%-]+)") or fullName)

            if (autoAddSelf or set.autoAddDPS) and shortName and not existingPlayers[shortName] then
                table.insert(set.players, fullName)
                changed = true
            end

            if hasAnyAutoFilter then
                for i = #set.players, 1, -1 do
                    local playerName = set.players[i]
                    if not set.manualPlayers[playerName] then
                        local playerShort = playerName:match("([^%-]+)") or playerName
                        if playerShort == shortName and not (autoAddSelf or set.autoAddDPS) then
                            table.remove(set.players, i)
                            changed = true
                        end
                    end
                end
            end

            if SortPlayersByConfiguredRole(set, extSet) then
                changed = true
            end

            return changed
        end

        local rosterRoles = {}
        local isRaid = IsInRaid()
        for i = 1, numMembers do
            local unit = isRaid and ("raid" .. i) or (i == 1 and "player" or ("party" .. (i - 1)))
            local fullName = GetUnitName(unit, true)
            if fullName then
                local shortName = fullName:match("([^%-]+)") or fullName
                local role = UnitGroupRolesAssigned(unit)
                if role == "NONE" then role = "DAMAGER" end

                rosterRoles[shortName] = role
                rosterRoles[fullName] = role

                if not existingPlayers[shortName] then
                    local shouldAdd = false
                    if autoAddSelf and UnitIsUnit(unit, "player") then
                        shouldAdd = true
                    elseif set.autoAddTanks and role == "TANK" then
                        shouldAdd = true
                    elseif set.autoAddHealers and role == "HEALER" then
                        shouldAdd = true
                    elseif set.autoAddDPS and role == "DAMAGER" then
                        shouldAdd = true
                    end

                    if shouldAdd then
                        table.insert(set.players, fullName)
                        existingPlayers[shortName] = true
                        changed = true
                    end
                end
            end
        end

        if hasAnyAutoFilter then
            for i = #set.players, 1, -1 do
                local playerName = set.players[i]
                if not set.manualPlayers[playerName] then
                    local shortName = playerName:match("([^%-]+)") or playerName
                    local role = rosterRoles[playerName] or rosterRoles[shortName]
                    if role then
                        local matchesFilter = false
                        local isSelf = UnitName("player") == shortName
                        if autoAddSelf and isSelf then
                            matchesFilter = true
                        elseif set.autoAddTanks and role == "TANK" then
                            matchesFilter = true
                        elseif set.autoAddHealers and role == "HEALER" then
                            matchesFilter = true
                        elseif set.autoAddDPS and role == "DAMAGER" then
                            matchesFilter = true
                        end

                        if not matchesFilter then
                            table.remove(set.players, i)
                            changed = true
                        end
                    end
                end
            end
        end

        if SortPlayersByConfiguredRole(set, extSet) then
            changed = true
        end

        return changed
    end

    function PinnedFrames:ApplyLayoutSettings(setIndex)
        Ext.origPinnedApplyLayoutSettings(self, setIndex)
        if InCombatLockdown() then return end

        local header = self.headers and self.headers[setIndex]
        local layoutDB = Ext:GetPinnedLayoutDB(setIndex)
        local layoutMode = Ext:GetPinnedLayoutMode(setIndex)
        if not header or not layoutDB then return end

        local frameWidth = layoutDB.frameWidth or 120
        local frameHeight = layoutDB.frameHeight or 50
        header:SetAttribute("frameWidth", frameWidth)
        header:SetAttribute("frameHeight", frameHeight)

        for i = 1, 40 do
            local child = header:GetAttribute("child" .. i)
            if child then
                child:SetSize(frameWidth, frameHeight)
                Ext:RegisterPinnedFrameLayout(child, layoutMode)
            end
        end

        self:ResizeContainer(setIndex)
    end

    function PinnedFrames:ResizeContainer(setIndex)
        if InCombatLockdown() then return end

        local container = self.containers and self.containers[setIndex]
        local header = self.headers and self.headers[setIndex]
        local set = Ext:GetSourcePinnedSet(Ext:GetActualMode(), setIndex)
        local layoutDB = Ext:GetPinnedLayoutDB(setIndex)
        if not container or not header or not set or not layoutDB then return end

        local frameWidth = layoutDB.frameWidth or 120
        local frameHeight = layoutDB.frameHeight or 50

        local visibleCount = 0
        for i = 1, 40 do
            local child = header:GetAttribute("child" .. i)
            if child and child:IsShown() then
                visibleCount = visibleCount + 1
            end
        end

        if visibleCount == 0 then
            container:SetSize(frameWidth, frameHeight)
            return
        end

        local horizontal = set.growDirection == "HORIZONTAL"
        local spacing = horizontal and (set.horizontalSpacing or 2) or (set.verticalSpacing or 2)
        local unitsPerRow = set.unitsPerRow or 5
        local rows = math.ceil(visibleCount / unitsPerRow)
        local cols = math.min(visibleCount, unitsPerRow)

        local width, height
        if horizontal then
            width = cols * frameWidth + (cols - 1) * spacing
            height = rows * frameHeight + (rows - 1) * (set.verticalSpacing or 2)
        else
            width = rows * frameWidth + (rows - 1) * (set.horizontalSpacing or 2)
            height = cols * frameHeight + (cols - 1) * spacing
        end

        container:SetSize(math.max(width, 50), math.max(height, 30))
    end

    function PinnedFrames:RefreshChildFrames(setIndex)
        local header = self.headers and self.headers[setIndex]
        if not header then return end

        local layoutMode = Ext:GetPinnedLayoutMode(setIndex)
        for i = 1, 40 do
            local child = header:GetAttribute("child" .. i)
            if child and child.unit and child:IsVisible() then
                Ext:RegisterPinnedFrameLayout(child, layoutMode)
                if DF.FullFrameRefresh then
                    DF:FullFrameRefresh(child)
                end
            end
        end
    end

    function PinnedFrames:RefreshAllChildFrames()
        for setIndex = 1, Ext.SET_COUNT do
            self:RefreshChildFrames(setIndex)
        end
    end

    function DF:RefreshLiveFrames()
        if Ext.origRefreshLiveFrames then
            Ext.origRefreshLiveFrames(self)
        end

        if self.IteratePinnedFrames then
            self:IteratePinnedFrames(function(frame)
                if frame and frame.unit and self.FullFrameRefresh then
                    self:FullFrameRefresh(frame)
                end
            end)
        end
    end

    function DF:UpdateAllRoleIcons()
        if Ext.origUpdateAllRoleIcons then
            Ext.origUpdateAllRoleIcons(self)
        end

        if self.IteratePinnedFrames then
            self:IteratePinnedFrames(function(frame)
                if frame and frame.unit and self.UpdateRoleIcon then
                    self:UpdateRoleIcon(frame, "pinned-ext")
                end
            end)
        end
    end

    function DF:UpdateAllFramesStatusIcons()
        if Ext.origUpdateAllFramesStatusIcons then
            Ext.origUpdateAllFramesStatusIcons(self)
        end

        if self.IteratePinnedFrames then
            self:IteratePinnedFrames(function(frame)
                if frame and frame.unit and self.UpdateAllStatusIcons then
                    self:UpdateAllStatusIcons(frame)
                end
            end)
        end
    end

    function DF:RefreshAllFonts()
        if Ext.origRefreshAllFonts then
            Ext.origRefreshAllFonts(self)
        end

        if self.IteratePinnedFrames then
            self:IteratePinnedFrames(function(frame)
                if frame and frame.unit and self.FullFrameRefresh then
                    self:FullFrameRefresh(frame)
                end
            end)
        end
    end

    function DF:ProcessRoleUpdate()
        if Ext.origProcessRoleUpdate then
            Ext.origProcessRoleUpdate(self)
        end

        if self.IteratePinnedFrames and self.UpdateRoleIcon then
            self:IteratePinnedFrames(function(frame)
                if frame and frame.dfIsHeaderChild and frame.unit and frame:IsVisible() then
                    self:UpdateRoleIcon(frame, "pinned-ext-role")
                end
            end)
        end
    end

    function DF:UpdateAll()
        if Ext.origUpdateAll then
            Ext.origUpdateAll(self)
        end
        Ext:RefreshPinnedNow()
    end

    function DF:FullProfileRefresh()
        if Ext.origFullProfileRefresh then
            Ext.origFullProfileRefresh(self)
        end
        Ext:RefreshPinnedNow()
    end

    self.runtimePatched = true
end



