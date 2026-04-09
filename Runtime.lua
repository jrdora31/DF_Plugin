---@diagnostic disable: undefined-global
local _, Ext = ...
local unpack = unpack or table.unpack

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

local function GetHeaderUnitName(unit)
    if not unit or not UnitExists(unit) then return nil end
    if UnitIsUnit(unit, "player") then
        return UnitName(unit)
    end
    return GetUnitName(unit, true) or UnitName(unit)
end

local function ShallowCopyTable(source)
    local copy = {}
    if type(source) ~= "table" then
        return copy
    end

    for key, value in pairs(source) do
        copy[key] = value
    end

    return copy
end

function Ext:IsArenaContent()
    local DF = self:GetDF()
    return DF and DF.GetContentType and DF:GetContentType() == "arena"
end

function Ext:BuildRosterUnitMap(mode)
    local unitMap = {}
    mode = mode or self:GetActualMode()

    local function AddUnit(unit)
        if not unit or not UnitExists(unit) then return end

        local fullName = GetUnitName(unit, true)
        if not fullName then return end

        local shortName = fullName:match("([^%-]+)") or fullName
        unitMap[fullName] = unit
        if unitMap[shortName] == nil then
            unitMap[shortName] = unit
        end
    end

    if mode == "raid" and IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            AddUnit("raid" .. i)
        end
    else
        AddUnit("player")
        for i = 1, 4 do
            AddUnit("party" .. i)
        end
    end

    return unitMap
end

function Ext:GetMainFrameExcludedUnits(mode)
    local units = {}
    local DF = self:GetDF()

    if self:IsArenaContent() then
        return units
    end

    mode = mode or self:GetActualMode()
    local rosterUnitMap

    for setIndex = 1, self.SET_COUNT do
        local extSet = self:GetSetDB(mode, setIndex)
        local sourceSet = self:GetSourcePinnedSet(mode, setIndex)

        if extSet.hideFromMain and sourceSet and sourceSet.enabled then
            local addedFromHeader = false
            local header = DF and DF.PinnedFrames and DF.PinnedFrames.headers and DF.PinnedFrames.headers[setIndex]

            if header and header:IsShown() then
                for i = 1, 40 do
                    local child = header:GetAttribute("child" .. i)
                    if child and child.unit and child:IsShown() then
                        units[child.unit] = true
                        addedFromHeader = true
                    end
                end
            end

            if not addedFromHeader and sourceSet.players then
                rosterUnitMap = rosterUnitMap or self:BuildRosterUnitMap(mode)
                for _, playerName in ipairs(sourceSet.players) do
                    local shortName = playerName and (playerName:match("([^%-]+)") or playerName)
                    local unit = rosterUnitMap[playerName] or (shortName and rosterUnitMap[shortName])
                    if unit then
                        units[unit] = true
                    end
                end
            end
        end
    end

    return units
end

function Ext:HasMainFrameExclusions(mode)
    mode = mode or self:GetActualMode()
    if mode ~= self:GetActualMode() then
        return false
    end

    return next(self:GetMainFrameExcludedUnits(mode)) ~= nil
end

function Ext:GetMembersMode(members)
    for _, member in ipairs(members or {}) do
        local unit = member and member.unit
        if type(unit) == "string" and unit:match("^raid%d+$") then
            return "raid"
        end
    end

    return "party"
end

function Ext:FilterMembersForMainExclusion(members, mode)
    local excludedUnits = self:GetMainFrameExcludedUnits(mode)
    if not next(excludedUnits) then
        return members, false
    end

    local filteredMembers = {}
    local changed = false

    for _, member in ipairs(members or {}) do
        if member and member.unit and excludedUnits[member.unit] then
            changed = true
        else
            table.insert(filteredMembers, member)
        end
    end

    return filteredMembers, changed
end

function Ext:MembersToNameList(members)
    local names = {}

    for _, member in ipairs(members or {}) do
        if member and member.name then
            table.insert(names, member.name)
        end
    end

    return table.concat(names, ",")
end

function Ext:GetExcludedNameMap(mode)
    local excludedNames = {}
    local excludedUnits = self:GetMainFrameExcludedUnits(mode)

    for unit in pairs(excludedUnits) do
        local name = GetHeaderUnitName(unit)
        if name then
            excludedNames[name] = true
        end
    end

    return excludedNames
end

function Ext:FilterNameListString(nameList, mode)
    if type(nameList) ~= "string" or nameList == "" then
        return nameList or ""
    end

    local excludedNames = self:GetExcludedNameMap(mode)
    if not next(excludedNames) then
        return nameList
    end

    local filtered = {}
    for name in string.gmatch(nameList, "[^,]+") do
        if not excludedNames[name] then
            table.insert(filtered, name)
        end
    end

    return table.concat(filtered, ",")
end

function Ext:BuildPartyIndexNameList()
    local members = {}
    local playerName = UnitName("player")

    if playerName then
        table.insert(members, {
            unit = "player",
            name = playerName,
            isPlayer = true,
        })
    end

    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists(unit) then
            local name, realm = UnitName(unit)
            if name then
                local fullName = name
                if realm and realm ~= "" then
                    fullName = name .. "-" .. realm
                end
                table.insert(members, {
                    unit = unit,
                    name = fullName,
                    isPlayer = false,
                })
            end
        end
    end

    local filteredMembers = self:FilterMembersForMainExclusion(members, "party")
    return self:MembersToNameList(filteredMembers)
end

function Ext:BuildRaidGroupIndexNameList(groupIndex)
    local members = {}

    for i = 1, GetNumGroupMembers() do
        local name, _, subgroup = GetRaidRosterInfo(i)
        if subgroup == groupIndex and name then
            local unit = "raid" .. i
            local isPlayer = UnitExists(unit) and UnitIsUnit(unit, "player")
            table.insert(members, {
                unit = isPlayer and "player" or unit,
                name = isPlayer and (UnitName("player") or name) or name,
                isPlayer = isPlayer,
            })
        end
    end

    local filteredMembers = self:FilterMembersForMainExclusion(members, "raid")
    return self:MembersToNameList(filteredMembers)
end

function Ext:BuildFlatRaidIndexNameList()
    local raidDB = self:GetDF() and self:GetDF().GetRaidDB and self:GetDF():GetRaidDB()
    local members = {}

    for i = 1, GetNumGroupMembers() do
        local name, _, subgroup = GetRaidRosterInfo(i)
        if name then
            local showGroup = raidDB and raidDB.raidGroupVisible and raidDB.raidGroupVisible[subgroup]
            if showGroup == nil then
                showGroup = true
            end

            if showGroup then
                local unit = "raid" .. i
                local isPlayer = UnitExists(unit) and UnitIsUnit(unit, "player")
                table.insert(members, {
                    unit = isPlayer and "player" or unit,
                    name = isPlayer and (UnitName("player") or name) or name,
                    isPlayer = isPlayer,
                })
            end
        end
    end

    local filteredMembers = self:FilterMembersForMainExclusion(members, "raid")
    return self:MembersToNameList(filteredMembers)
end

function Ext:RunWithMainExclusionContext(mode, db, indexOrder, callback, ...)
    local previousContext = self.mainExclusionBuildContext
    self.mainExclusionBuildContext = {
        mode = mode,
        indexOrder = indexOrder,
        originalSortEnabled = db and db.sortEnabled or nil,
        originalSortAlphabetical = db and db.sortAlphabetical or nil,
        originalSortByClass = db and db.sortByClass or nil,
        originalSeparateMeleeRanged = db and db.sortSeparateMeleeRanged or nil,
        originalSortRoleOrder = db and db.sortRoleOrder or nil,
        originalSortClassOrder = db and db.sortClassOrder or nil,
    }

    local originalSortEnabled = db and db.sortEnabled or nil
    local originalSortAlphabetical = db and db.sortAlphabetical or nil

    if db then
        db.sortEnabled = true
        if not db.sortAlphabetical then
            db.sortAlphabetical = "AZ"
        end
    end

    local results = { pcall(callback, ...) }

    if db then
        db.sortEnabled = originalSortEnabled
        db.sortAlphabetical = originalSortAlphabetical
    end

    self.mainExclusionBuildContext = previousContext

    local ok = table.remove(results, 1)
    if not ok then
        error(results[1], 0)
    end

    return unpack(results)
end

function Ext:BuildFilteredNameListFromHeader(header, maxChildren, excludedUnits)
    local names = {}
    local visibleCount = 0

    for i = 1, maxChildren do
        local child = header:GetAttribute("child" .. i)
        if child and child.unit and child:IsShown() then
            visibleCount = visibleCount + 1
            if not excludedUnits[child.unit] then
                local name = GetHeaderUnitName(child.unit)
                if name then
                    table.insert(names, name)
                end
            end
        end
    end

    return table.concat(names, ","), #names, visibleCount
end

function Ext:ApplyPartyMainFrameExclusion()
    local DF = self:GetDF()
    if not DF or InCombatLockdown() or self:IsArenaContent() then return end

    local header = DF.partyHeader
    if not header or not header:IsShown() then return end

    local excludedUnits = self:GetMainFrameExcludedUnits("party")
    if not next(excludedUnits) then return end

    local nameList, filteredCount, visibleCount = self:BuildFilteredNameListFromHeader(header, 5, excludedUnits)
    if visibleCount == 0 or filteredCount == visibleCount then return end

    header:SetAttribute("groupBy", nil)
    header:SetAttribute("groupingOrder", nil)
    header:SetAttribute("groupFilter", nil)
    header:SetAttribute("roleFilter", nil)
    header:SetAttribute("strictFiltering", nil)
    header:SetAttribute("nameList", nameList)
    header:SetAttribute("sortMethod", "NAMELIST")
    header:Hide()
    header:Show()

    if DF.SchedulePrivateAuraReanchor then
        DF:SchedulePrivateAuraReanchor()
    end
end

function Ext:ApplyRaidGroupMainFrameExclusion()
    local DF = self:GetDF()
    if not DF or InCombatLockdown() or self:IsArenaContent() then return end

    local raidDB = DF.GetRaidDB and DF:GetRaidDB()
    if not raidDB or not raidDB.raidUseGroups or not DF.raidSeparatedHeaders then return end

    local excludedUnits = self:GetMainFrameExcludedUnits("raid")
    if not next(excludedUnits) then return end

    local changed = false

    for groupIndex = 1, 8 do
        local header = DF.raidSeparatedHeaders[groupIndex]
        local showGroup = raidDB.raidGroupVisible and raidDB.raidGroupVisible[groupIndex]
        if showGroup == nil then showGroup = true end

        if header and showGroup and header:IsShown() then
            local nameList, filteredCount, visibleCount = self:BuildFilteredNameListFromHeader(header, 5, excludedUnits)
            if visibleCount > 0 and filteredCount < visibleCount then
                header:SetAttribute("groupBy", nil)
                header:SetAttribute("groupingOrder", nil)
                header:SetAttribute("groupFilter", nil)
                header:SetAttribute("roleFilter", nil)
                header:SetAttribute("strictFiltering", nil)
                header:SetAttribute("nameList", nameList)
                header:SetAttribute("sortMethod", "NAMELIST")
                header:Hide()
                header:Show()

                if DF.raidPositionHandler then
                    DF.raidPositionHandler:SetAttribute("group" .. groupIndex .. "count", filteredCount)
                end

                changed = true
            end
        end
    end

    if changed then
        if DF.TriggerRaidPosition then
            DF:TriggerRaidPosition()
            C_Timer.After(0, function()
                if not InCombatLockdown() and DF.TriggerRaidPosition then
                    DF:TriggerRaidPosition()
                end
            end)
        end

        if DF.SchedulePrivateAuraReanchor then
            DF:SchedulePrivateAuraReanchor()
        end
    end
end

function Ext:ApplyFlatRaidMainFrameExclusion()
    local DF = self:GetDF()
    if not DF or InCombatLockdown() or self:IsArenaContent() then return end

    local raidDB = DF.GetRaidDB and DF:GetRaidDB()
    local flatRaid = DF.FlatRaidFrames
    local header = flatRaid and flatRaid.header
    if not raidDB or raidDB.raidUseGroups or not header or not header:IsShown() then return end

    local excludedUnits = self:GetMainFrameExcludedUnits("raid")
    if not next(excludedUnits) then return end

    local nameList, filteredCount, visibleCount = self:BuildFilteredNameListFromHeader(header, 40, excludedUnits)
    if visibleCount == 0 or filteredCount == visibleCount then return end

    header:SetAttribute("nameList", nameList)
    header:SetAttribute("sortMethod", "NAMELIST")
    header:SetAttribute("groupBy", nil)
    header:SetAttribute("groupingOrder", nil)
    header:SetAttribute("groupFilter", nil)
    header:Hide()
    header:Show()

    if flatRaid.ResizeInnerContainer then
        flatRaid:ResizeInnerContainer()
    end

    if DF.SchedulePrivateAuraReanchor then
        DF:SchedulePrivateAuraReanchor()
    end
end

function Ext:RefreshMainFrameExclusions()
    local DF = self:GetDF()
    if not DF then return end

    if InCombatLockdown() then
        self.pendingMainFrameRefresh = true
        return
    end

    if self:IsArenaContent() then
        return
    end

    if self:GetActualMode() == "raid" then
        local raidDB = DF.GetRaidDB and DF:GetRaidDB()
        if raidDB and raidDB.raidUseGroups then
            if DF.ApplyRaidGroupSorting then
                DF:ApplyRaidGroupSorting()
            end
        elseif DF.FlatRaidFrames and DF.FlatRaidFrames.UpdateSorting then
            DF.FlatRaidFrames:UpdateSorting()
        elseif DF.ApplyRaidFlatSorting then
            DF:ApplyRaidFlatSorting()
        end
    elseif DF.ApplyPartyGroupSorting then
        DF:ApplyPartyGroupSorting()
    end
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
    self.origGetFrameForUnit = self.origGetFrameForUnit or DF.GetFrameForUnit
    self.origBuildSortedNameList = self.origBuildSortedNameList or DF.BuildSortedNameList
    self.origApplyPartyGroupSorting = self.origApplyPartyGroupSorting or DF.ApplyPartyGroupSorting
    self.origApplyRaidGroupSorting = self.origApplyRaidGroupSorting or DF.ApplyRaidGroupSorting
    self.origProcessRoleUpdate = self.origProcessRoleUpdate or DF.ProcessRoleUpdate
    self.origUpdateAll = self.origUpdateAll or DF.UpdateAll
    self.origFullProfileRefresh = self.origFullProfileRefresh or DF.FullProfileRefresh
    self.origPinnedApplyLayoutSettings = self.origPinnedApplyLayoutSettings or PinnedFrames.ApplyLayoutSettings
    self.origFlatRaidUpdateSorting = self.origFlatRaidUpdateSorting or (DF.FlatRaidFrames and DF.FlatRaidFrames.UpdateSorting)
    self.origFlatRaidBuildSortedNameList = self.origFlatRaidBuildSortedNameList or (DF.FlatRaidFrames and DF.FlatRaidFrames.BuildSortedNameList)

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

    function DF:BuildSortedNameList(members, db, selfPosition, includesPlayer)
        local mode = (Ext.mainExclusionBuildContext and Ext.mainExclusionBuildContext.mode) or Ext:GetMembersMode(members)
        if Ext:IsArenaContent() or not Ext:HasMainFrameExclusions(mode) then
            return Ext.origBuildSortedNameList(self, members, db, selfPosition, includesPlayer)
        end

        local filteredMembers = Ext:FilterMembersForMainExclusion(members, mode)
        local context = Ext.mainExclusionBuildContext
        if context and context.indexOrder then
            return Ext:MembersToNameList(filteredMembers)
        end

        local effectiveDB = db
        if context and db then
            effectiveDB = ShallowCopyTable(db)
            effectiveDB.sortAlphabetical = context.originalSortAlphabetical
            effectiveDB.sortByClass = context.originalSortByClass
            effectiveDB.sortSeparateMeleeRanged = context.originalSeparateMeleeRanged
            effectiveDB.sortRoleOrder = context.originalSortRoleOrder or db.sortRoleOrder
            effectiveDB.sortClassOrder = context.originalSortClassOrder or db.sortClassOrder

            if context.originalSortEnabled
                and not context.originalSeparateMeleeRanged
                and not context.originalSortByClass
                and not context.originalSortAlphabetical
                and selfPosition == "SORTED" then
                effectiveDB.sortAlphabetical = "AZ"
            end
        end

        return Ext.origBuildSortedNameList(self, filteredMembers, effectiveDB, selfPosition, includesPlayer)
    end

    function DF:GetFrameForUnit(unit, ...)
        local frame = Ext.origGetFrameForUnit(self, unit, ...)
        if frame or not unit or not self.IteratePinnedFrames then
            return frame
        end

        self:IteratePinnedFrames(function(pinnedFrame)
            if pinnedFrame and pinnedFrame.unit == unit then
                frame = pinnedFrame
                return true
            end
        end)

        return frame
    end

    if DF.FlatRaidFrames and Ext.origFlatRaidBuildSortedNameList then
        function DF.FlatRaidFrames:BuildSortedNameList(...)
            if Ext:IsArenaContent() or not Ext:HasMainFrameExclusions("raid") then
                return Ext.origFlatRaidBuildSortedNameList(self, ...)
            end

            local context = Ext.mainExclusionBuildContext
            if context and context.indexOrder then
                return Ext:BuildFlatRaidIndexNameList()
            end

            local raidDB = DF.GetRaidDB and DF:GetRaidDB()
            local originalSortAlphabetical = raidDB and raidDB.sortAlphabetical or nil
            local originalSortByClass = raidDB and raidDB.sortByClass or nil
            local originalSeparateMeleeRanged = raidDB and raidDB.sortSeparateMeleeRanged or nil

            if context and raidDB then
                raidDB.sortAlphabetical = context.originalSortAlphabetical
                raidDB.sortByClass = context.originalSortByClass
                raidDB.sortSeparateMeleeRanged = context.originalSeparateMeleeRanged

                if context.originalSortEnabled
                    and not context.originalSeparateMeleeRanged
                    and not context.originalSortByClass
                    and not context.originalSortAlphabetical
                    and (raidDB.sortSelfPosition or "SORTED") == "SORTED" then
                    raidDB.sortAlphabetical = "AZ"
                end
            end

            local nameList = Ext.origFlatRaidBuildSortedNameList(self, ...)

            if context and raidDB then
                raidDB.sortAlphabetical = originalSortAlphabetical
                raidDB.sortByClass = originalSortByClass
                raidDB.sortSeparateMeleeRanged = originalSeparateMeleeRanged
            end

            return Ext:FilterNameListString(nameList, "raid")
        end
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

    function DF:ApplyPartyGroupSorting(...)
        if Ext:HasMainFrameExclusions("party") then
            local db = self.GetDB and self:GetDB()
            if db then
                return Ext:RunWithMainExclusionContext("party", db, not db.sortEnabled, Ext.origApplyPartyGroupSorting, self, ...)
            end
        end

        return Ext.origApplyPartyGroupSorting(self, ...)
    end

    function DF:ApplyRaidGroupSorting(...)
        if Ext:HasMainFrameExclusions("raid") then
            local raidDB = self.GetRaidDB and self:GetRaidDB()
            if raidDB then
                return Ext:RunWithMainExclusionContext("raid", raidDB, not raidDB.sortEnabled, Ext.origApplyRaidGroupSorting, self, ...)
            end
        end

        return Ext.origApplyRaidGroupSorting(self, ...)
    end

    if DF.FlatRaidFrames and Ext.origFlatRaidUpdateSorting then
        function DF.FlatRaidFrames:UpdateSorting(...)
            if Ext:HasMainFrameExclusions("raid") then
                local raidDB = DF.GetRaidDB and DF:GetRaidDB()
                if raidDB then
                    return Ext:RunWithMainExclusionContext("raid", raidDB, not raidDB.sortEnabled, Ext.origFlatRaidUpdateSorting, self, ...)
                end
            end

            return Ext.origFlatRaidUpdateSorting(self, ...)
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



