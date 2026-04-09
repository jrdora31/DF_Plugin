---@diagnostic disable: undefined-global
local addonName, Ext = ...

_G.DFPinnedExt = Ext

Ext.ADDON_NAME = addonName
Ext.VERSION = "0.1.0"
Ext.SET_COUNT = 2
Ext.activeSetByMode = Ext.activeSetByMode or { party = 1, raid = 1 }

local SUPPORTED_MODES = { "party", "raid" }
local DEFAULT_SET = {
    layoutSource = "current",
    autoAddSelf = false,
    autoSortOrder = "NONE",
    hideFromMain = false,
}

local function CopyMissingDefaults(source, target)
    if type(target) ~= "table" then
        target = {}
    end

    for key, value in pairs(source) do
        if type(value) == "table" then
            target[key] = CopyMissingDefaults(value, target[key])
        elseif target[key] == nil then
            target[key] = value
        end
    end

    return target
end

function Ext:GetDF()
    return _G.DandersFrames
end

function Ext:GetActualMode()
    return IsInRaid() and "raid" or "party"
end

function Ext:EnsureDB()
    if type(_G.DFPinnedExtDB) ~= "table" then
        _G.DFPinnedExtDB = {}
    end

    local db = _G.DFPinnedExtDB
    db.version = db.version or 1
    db.modes = db.modes or {}

    for _, mode in ipairs(SUPPORTED_MODES) do
        db.modes[mode] = CopyMissingDefaults({ sets = {} }, db.modes[mode])
        for setIndex = 1, self.SET_COUNT do
            db.modes[mode].sets[setIndex] = CopyMissingDefaults(DEFAULT_SET, db.modes[mode].sets[setIndex])
        end
    end

    self.db = db
    return db
end

function Ext:GetModeDB(mode)
    local db = self:EnsureDB()
    return db.modes[mode or self:GetActualMode()]
end

function Ext:GetSetDB(mode, setIndex)
    local modeDB = self:GetModeDB(mode)
    setIndex = tonumber(setIndex) or 1
    if not modeDB.sets[setIndex] then
        modeDB.sets[setIndex] = CopyMissingDefaults(DEFAULT_SET, {})
    end
    return modeDB.sets[setIndex]
end

function Ext:GetSourceModeDB(mode)
    local DF = self:GetDF()
    return DF and DF.db and DF.db[mode or self:GetActualMode()] or nil
end

function Ext:GetSourcePinnedSet(mode, setIndex)
    local modeDB = self:GetSourceModeDB(mode)
    return modeDB and modeDB.pinnedFrames and modeDB.pinnedFrames.sets and modeDB.pinnedFrames.sets[setIndex] or nil
end

function Ext:GetSetIndex(sourceSet, mode)
    if type(sourceSet) ~= "table" then
        return tonumber(sourceSet) or 1
    end

    mode = mode or self:GetActualMode()
    for setIndex = 1, self.SET_COUNT do
        if self:GetSourcePinnedSet(mode, setIndex) == sourceSet then
            return setIndex
        end
    end

    return 1
end

function Ext:GetPinnedLayoutMode(setOrIndex, actualMode)
    actualMode = actualMode or self:GetActualMode()
    local setIndex = self:GetSetIndex(setOrIndex, actualMode)
    local extSet = self:GetSetDB(actualMode, setIndex)
    local layoutSource = extSet.layoutSource or "current"

    if layoutSource == "party" or layoutSource == "raid" then
        return layoutSource
    end

    return actualMode
end

function Ext:GetPinnedLayoutDB(setOrIndex, actualMode)
    local DF = self:GetDF()
    if not DF or not DF.GetDB then return nil end
    return DF:GetDB(self:GetPinnedLayoutMode(setOrIndex, actualMode))
end

function Ext:RegisterPinnedFrameLayout(frame, layoutMode)
    if not frame then return end

    layoutMode = (layoutMode == "raid") and "raid" or "party"
    self.pinnedFrameLayoutRegistry = self.pinnedFrameLayoutRegistry or setmetatable({}, { __mode = "k" })
    self.pinnedFrameLayoutRegistry[frame] = layoutMode

    frame.dfPinnedLayoutMode = layoutMode
    frame.isRaidFrame = layoutMode == "raid"
end

function Ext:GetFrameLayoutMode(frame)
    local DF = self:GetDF()
    if not frame then
        return "party"
    end

    if frame.isPinnedFrame then
        local layoutMode = frame.dfPinnedLayoutMode or (self.pinnedFrameLayoutRegistry and self.pinnedFrameLayoutRegistry[frame])
        if layoutMode == "party" or layoutMode == "raid" then
            return layoutMode
        end
    end

    if self.origIsRaidFrame and DF then
        return self.origIsRaidFrame(DF, frame) and "raid" or "party"
    end

    return frame.isRaidFrame and "raid" or "party"
end

function Ext:RefreshPinnedSet(mode, setIndex, reason)
    local DF = self:GetDF()
    local pinned = DF and DF.PinnedFrames
    if not DF or not pinned then return end

    mode = mode or self:GetActualMode()
    if mode ~= self:GetActualMode() then return end

    if InCombatLockdown() then
        self.pendingRefresh = { mode = mode, setIndex = setIndex, reason = reason }
        return
    end

    if DF.db and not pinned.initialized then
        pinned:Initialize()
    end

    if not pinned.initialized then return end

    if reason == "autopop" and setIndex then
        local sourceSet = self:GetSourcePinnedSet(mode, setIndex)
        if sourceSet then
            pinned:AutoPopulateSet(sourceSet)
            pinned:CleanOfflinePlayers(sourceSet)
            pinned:UpdateHeaderNameList(setIndex)
            pinned:RefreshChildFrames(setIndex)
        end
        if self.RefreshMainFrameExclusions then
            self:RefreshMainFrameExclusions()
        end
        return
    end

    if reason == "layout" and setIndex then
        pinned:ApplyLayoutSettings(setIndex)
        pinned:ResizeContainer(setIndex)
        pinned:RefreshChildFrames(setIndex)
        if self.RefreshMainFrameExclusions then
            self:RefreshMainFrameExclusions()
        end
        return
    end

    pinned:ProcessAllSets()
    for i = 1, self.SET_COUNT do
        pinned:ApplyLayoutSettings(i)
        pinned:ResizeContainer(i)
        pinned:RefreshChildFrames(i)
    end

    if self.RefreshMainFrameExclusions then
        self:RefreshMainFrameExclusions()
    end
end

function Ext:RefreshPinnedNow()
    self:RefreshPinnedSet(self:GetActualMode(), nil, "full")
end

function Ext:RunIfReady()
    self:EnsureDB()

    if self.ApplyRuntimePatches then
        self:ApplyRuntimePatches()
    end

    if self.ApplyOptionsPatches then
        self:ApplyOptionsPatches()
    end

    self:RefreshPinnedNow()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            Ext:RunIfReady()
        end
        return
    end

    if event == "PLAYER_LOGIN" then
        Ext:RunIfReady()
        return
    end

    if event == "PLAYER_REGEN_ENABLED" and Ext.pendingRefresh then
        local pending = Ext.pendingRefresh
        Ext.pendingRefresh = nil
        Ext.pendingMainFrameRefresh = nil
        Ext:RefreshPinnedSet(pending.mode, pending.setIndex, pending.reason)
        return
    end

    if event == "PLAYER_REGEN_ENABLED" and Ext.pendingMainFrameRefresh then
        Ext.pendingMainFrameRefresh = nil
        if Ext.RefreshMainFrameExclusions then
            Ext:RefreshMainFrameExclusions()
        end
    end
end)


