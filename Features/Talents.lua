local addonName, ns = ...

-- Which talent tree a nearby player has put the most points in, read by
-- inspecting them out of combat, one at a time. Forever only: Retail has no
-- trees to count.

local Talents = {}
ns.Talents = Talents

local INSPECT_INTERVAL, INSPECT_TIMEOUT = 2, 4
local REFRESH_INTERVAL, RETRY_INTERVAL, CACHE_LIFETIME = 60, 30, 180
-- In talent pane order, with the skill line each tree belongs to.
local trees = {
    DRUID = { "BALANCE", "FERAL", "RESTORATION" },
    PRIEST = { "DISCIPLINE", "HOLY", "SHADOW" },
    SHAMAN = { "ELEMENTAL", "ENHANCEMENT", "RESTORATION" },
    PALADIN = { "HOLY", "PROTECTION", "RETRIBUTION" },
}
local skillLines = {
    DRUID = { [574] = "BALANCE", [134] = "FERAL", [573] = "RESTORATION" },
    PRIEST = { [613] = "DISCIPLINE", [56] = "HOLY", [78] = "SHADOW" },
    SHAMAN = { [375] = "ELEMENTAL", [373] = "ENHANCEMENT", [374] = "RESTORATION" },
    PALADIN = { [594] = "HOLY", [267] = "PROTECTION", [184] = "RETRIBUTION" },
}
local cache, pending, frame = {}, nil, nil
local nextInspect, sending = 0, false

local function guidFor(unit)
    local _, class = UnitClass(unit)
    class = ns.Plain(class)
    if type(class) ~= "string" or not trees[class] then return nil end
    return ns.Plain(UnitGUID(unit)), class
end

-- The player may be reading someone's gear or talents, which share the data.
local function playerInspecting()
    if InspectFrame and InspectFrame:IsShown() then return true end
    return PlayerSpellsFrame and PlayerSpellsFrame.IsInspecting and PlayerSpellsFrame:IsShown()
        and PlayerSpellsFrame:IsInspecting()
end

local function dominantTree(class)
    if not C_Traits.HasValidInspectData() then return nil end
    local configID = Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
    local config = C_Traits.GetConfigInfo(configID)
    local treeID = config and config.treeIDs and config.treeIDs[1]
    if not treeID then return nil end
    local groups = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
    if type(groups) ~= "table" or #groups ~= #trees[class] then return nil end

    local iconFlags = Enum.TraitCurrencyFlag.UseClassIcon + Enum.TraitCurrencyFlag.UseSpecIcon
    local highest, best = 0, nil
    for index, group in ipairs(groups) do
        local info = C_Traits.GetGroupCurrencyInfo(configID, { group.groupID })
        local currency = info and info[1] and info[1].currencyInfos and info[1].currencyInfos[1]
        local spent = currency and ns.Plain(currency.spent)
        if type(spent) ~= "number" then return nil end
        if currency.traitCurrencyID then
            local flags = C_Traits.GetTraitCurrencyInfo(currency.traitCurrencyID)
            if bit.band(flags, iconFlags) == 0 then return nil end
        end
        if spent > highest then
            highest, best = spent, skillLines[class][group.skillLineID] or trees[class][index]
        elseif spent == highest then
            best = nil
        end
    end
    return best, true
end

local function finish(request, tree, inspected)
    pending = nil
    local now, previous = GetTime(), cache[request.guid]
    local validUntil = now + CACHE_LIFETIME
    if not inspected and previous and now < previous.validUntil then
        tree, validUntil = previous.tree, previous.validUntil
    end
    cache[request.guid] = {
        tree = tree, validUntil = validUntil, refreshAt = now + (inspected and REFRESH_INTERVAL or RETRY_INTERVAL),
    }
    ns.RefreshAll()
    if ns.Innervate then ns.Innervate:Refresh() end
end

local function initInspect()
    frame = CreateFrame("Frame")
    frame:RegisterEvent("INSPECT_READY")
    frame:SetScript("OnEvent", function(_, _, guid)
        local request = pending
        if not request or not request.sent or request.guid ~= ns.Plain(guid) then return end
        if ns.IsCombatLocked() then pending = nil; return end
        if guidFor(request.unit) ~= request.guid then pending = nil; ns.RefreshAll(); return end
        local ok, tree, inspected = pcall(dominantTree, request.class)
        finish(request, ok and tree or nil, ok and inspected)
    end)
    hooksecurefunc("NotifyInspect", function()
        nextInspect = GetTime() + INSPECT_INTERVAL
        if sending or not pending or not pending.sent then return end
        -- The inspect trait config is shared with other addons and the native
        -- Inspect window. An intervening request invalidates our pending reply.
        local request = pending
        C_Timer.After(0, function()
            if pending == request then finish(request) end
        end)
        request.sent = false
    end)
end

-- The tree, or nil while it isn't known. Asking starts an inspection when one
-- is due, and both features refresh when it lands.
function Talents:Get(unit)
    if ns.TARGET == "Mainline" or ns.IsCombatLocked() then return nil end
    if not (C_Traits and C_Traits.HasValidInspectData and C_Traits.GetConfigInfo
        and C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupCurrencyInfo and C_Traits.GetTraitCurrencyInfo
        and Enum and Enum.TraitCurrencyFlag and bit
        and Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
        and NotifyInspect and CanInspect and CheckInteractDistance and hooksecurefunc) then return nil end
    local guid, class = guidFor(unit)
    if type(guid) ~= "string" then return nil end
    local now = GetTime()
    local result = cache[guid]
    local previous = result and now < result.validUntil and result.tree or nil
    if result and now < result.refreshAt then return previous end
    if ns.Plain(CanInspect(unit)) ~= true
        or ns.Plain(CheckInteractDistance(unit, 1)) ~= true then return previous end
    if pending then return previous end
    if not frame then initInspect() end

    for oldGUID, old in pairs(cache) do
        if oldGUID ~= guid and old.validUntil <= now then cache[oldGUID] = nil end
    end
    local request = { guid = guid, unit = unit, class = class }
    pending = request
    local function send()
        if ns.IsCombatLocked() then pending = nil; return end
        if guidFor(unit) ~= guid or ns.Plain(CanInspect(unit)) ~= true
            or ns.Plain(CheckInteractDistance(unit, 1)) ~= true
            or playerInspecting() then
            finish(request)
            return
        end
        local delay = nextInspect - GetTime()
        if delay > 0 then C_Timer.After(delay, send); return end
        request.sent = true
        sending = true
        local ok = pcall(NotifyInspect, unit)
        sending = false
        if not ok then finish(request); return end
        C_Timer.After(INSPECT_TIMEOUT, function()
            if pending == request then finish(request) end
        end)
    end
    C_Timer.After(math.max(0, nextInspect - now), send)
    return previous
end
