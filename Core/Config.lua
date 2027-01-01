local addonName, ns = ...

ns.defaults = {
    visibilityMode = "ALWAYS",
    visibility = {},
    showHandle = true,
    warnOffscreen = true,
    showTargetBuffs = true,
    showPartyBuffs = true,
    skipPvPWhileUnflagged = true,
    matchBuffRank = true,
    showPartyCoverage = true,
    showTooltip = true,
    tooltipSpellDescriptions = false,
    tooltipItemEffects = true,
    thanksEnabled = false,
    thanksChannel = "WHISPER",
    thanksEmote = "THANK",
    thanksUnknownEmote = false,
    thanksSkipGroupMembers = false,
    thanksDelay = 1,
    thanksMessage = "Thanks for the {buff}!",
    showPetBuffs = false,
    ignoreBuffsInRestedAreas = false,
    foodStillSeconds = 5,
    remindCarrot = false,
    remindMithrilSpurs = false,
    remindRidingGloves = false,
    remindGalloping = false,
    palettePoint = { "CENTER", "CENTER", 0, -120 },
    iconSize = 40,
    iconStyle = "DEFAULT",
    orientation = "VERTICAL",
    flyoutVerticalDirection = "AUTO",
    flyoutHorizontalDirection = "AUTO",
    reminderPercent = { buff = 10, food = 10, scroll = 10, flask = 10, other = 10, weapon = 10, buffBySpell = {}, item = {} },
    consumableAuras = {},
    excludedConsumables = {},
    excludedBuffs = {},
    ignoredBuffs = {},
    ignoredConsumables = {},
    groupOff = {},
    keepSeal = true,
    buffDurations = {},
    categories = { food = true, scroll = true, flask = true, other = true, weapon = true },
    clickOnlyCategories = {},
    maxAlternatives = 3,
    preferred = {},
    blessings = { automatic = true, keepActive = true, druidTalents = false, druidAssignments = {}, orders = {} },
    classBuffs = {},
    displayRules = {},
    -- Retail's Innervate mostly belongs to healers, so it starts off there.
    innervate = ns.TARGET == "Camelot",
    innervateWatch = "EVERYONE", -- or FIRST, SELF
    innervateTarget = "AUTO",
    innervateTalents = true,
    innervateCheckMark = true,
    innervateGrow = "RIGHT",
    innervatePercent = 30,
    innervateIdleOpacity = 0,
    innervateSize = 48,
    innervateShowName = true,
    innervateCombatOnly = false,
    innervateLeaveForm = true,
    innervatePoint = { "CENTER", "CENTER", 120, -40 },
}

local function copyDefaults(destination, source)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if type(destination[key]) ~= "table" then destination[key] = {} end
            copyDefaults(destination[key], value)
        elseif destination[key] == nil then
            destination[key] = value
        end
    end
    return destination
end

local function validPoint(point)
    if type(point) ~= "table" then return false end
    local anchors = {
        TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
        RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
    }
    local x, y = tonumber(point[3]), tonumber(point[4])
    return anchors[point[1]] and anchors[point[2]] and x and y and x == x and y == y
end

function ns.InitConfig()
    local existing = type(BuffsmithDB) == "table" and next(BuffsmithDB) ~= nil
    BuffsmithDB = type(BuffsmithDB) == "table" and BuffsmithDB or {}
    local migrateBuffIgnores = type(BuffsmithDB.ignoredBuffs) ~= "table"
    local migrateItemIgnores = type(BuffsmithDB.ignoredConsumables) ~= "table"
    -- 1.19.0 saved its faint 20% for everyone. Keep only a fade they chose.
    local oldIdle = BuffsmithDB.innervateIdle
    if BuffsmithDB.innervateIdleOpacity == nil and type(oldIdle) == "number" and oldIdle ~= 20 then
        BuffsmithDB.innervateIdleOpacity = oldIdle
    end
    BuffsmithDB.innervateIdle = nil
    -- Watch everyone was a switch until 1.21.0.
    if BuffsmithDB.innervateWatch == nil and BuffsmithDB.innervateEveryone == false then BuffsmithDB.innervateWatch = "FIRST" end
    BuffsmithDB.innervateEveryone = nil
    BuffsmithDB.innervateOpacity = nil -- 1.20.0 dev builds only
    BuffsmithDB = copyDefaults(BuffsmithDB, ns.defaults)
    -- Older versions stored ignored and switched-off entries together. Keep
    -- those exclusions restorable where players used to find them.
    if migrateBuffIgnores then
        for id, excluded in pairs(BuffsmithDB.excludedBuffs) do
            if excluded == true then BuffsmithDB.ignoredBuffs[id] = true end
        end
    end
    if migrateItemIgnores then
        for id, excluded in pairs(BuffsmithDB.excludedConsumables) do
            if excluded == true then BuffsmithDB.ignoredConsumables[id] = true end
        end
    end
    -- The Masque checkbox became the icon style dropdown.
    if BuffsmithDB.masquePalette == true then BuffsmithDB.iconStyle = "MASQUE" end
    BuffsmithDB.masquePalette = nil
    if type(BuffsmithDB.iconStyle) ~= "string" then BuffsmithDB.iconStyle = "DEFAULT" end
    if type(BuffsmithDB.bindingZooms) ~= "table" then BuffsmithDB.bindingZooms = {} end
    for profile, zoom in pairs(BuffsmithDB.bindingZooms) do
        if type(profile) ~= "string" or (profile ~= "account" and not profile:match("^character:Player%-"))
            or type(zoom) ~= "table" or type(zoom.key) ~= "string"
            or not (zoom.key == "MOUSEWHEELUP" or zoom.key == "MOUSEWHEELDOWN"
                or zoom.key:match("%-MOUSEWHEELUP$") or zoom.key:match("%-MOUSEWHEELDOWN$"))
            or (zoom.action ~= "CAMERAZOOMIN" and zoom.action ~= "CAMERAZOOMOUT") then
            BuffsmithDB.bindingZooms[profile] = nil
        else
            zoom.enabled = zoom.enabled == true
        end
    end
    if type(BuffsmithDB.categories) ~= "table" then BuffsmithDB.categories = {} end
    if type(BuffsmithDB.visibility) ~= "table" then BuffsmithDB.visibility = {} end
    BuffsmithDB.expanded = nil
    if type(BuffsmithDB.preferred) ~= "table" then BuffsmithDB.preferred = {} end
    if type(BuffsmithDB.groupOff) ~= "table" then BuffsmithDB.groupOff = {} end
    if type(BuffsmithDB.reminderPercent) ~= "table" then BuffsmithDB.reminderPercent = {} end
    if type(BuffsmithDB.consumableAuras) ~= "table" then BuffsmithDB.consumableAuras = {} end
    if type(BuffsmithDB.excludedConsumables) ~= "table" then BuffsmithDB.excludedConsumables = {} end
    if type(BuffsmithDB.excludedBuffs) ~= "table" then BuffsmithDB.excludedBuffs = {} end
    if type(BuffsmithDB.buffDurations) ~= "table" then BuffsmithDB.buffDurations = {} end
    if type(BuffsmithDB.reminderPercent.buffBySpell) ~= "table" then BuffsmithDB.reminderPercent.buffBySpell = {} end
    if type(BuffsmithDB.reminderPercent.item) ~= "table" then BuffsmithDB.reminderPercent.item = {} end
    -- These were saved under IDs Forever doesn't have. Move the choices to
    -- the IDs it does: Fel Armor, then Commanding Shout.
    for old, new in pairs({ [28176] = 403619, [469] = 403215 }) do
        for _, saved in ipairs({ BuffsmithDB.excludedBuffs, BuffsmithDB.ignoredBuffs,
            BuffsmithDB.buffDurations, BuffsmithDB.reminderPercent.buffBySpell }) do
            if saved[new] == nil then saved[new] = saved[old] end
            saved[old] = nil
        end
        for _, spec in pairs(BuffsmithDB.preferred) do
            if type(spec) == "table" and spec["warlock-armor"] == old then spec["warlock-armor"] = new end
        end
    end
    -- showPalette and the Never visibility mode were two switches for one
    -- outcome. The saved value folds into the mode and stops being read.
    if BuffsmithDB.showPalette == false then BuffsmithDB.visibilityMode = "NEVER" end
    BuffsmithDB.showPalette = nil
    if BuffsmithDB.visibilityMode ~= "ALWAYS" and BuffsmithDB.visibilityMode ~= "NEVER" then BuffsmithDB.visibilityMode = "ALWAYS" end
    -- Visibility now uses Salve's composable conditions. Retain a legacy
    -- scoped out-of-combat rule until the player changes it, because the old
    -- AND relationship cannot be represented by Salve's OR-style selector.
    if BuffsmithDB.visibilityVersion ~= 2 then
        if BuffsmithDB.showInCombat ~= true then
            local legacy = {}
            for _, key in ipairs({ "solo", "inParty", "inRaid" }) do
                if BuffsmithDB.visibility[key] then legacy[key] = true end
            end
            if next(legacy) then
                BuffsmithDB.legacyVisibility = legacy
            else
                BuffsmithDB.visibility.outOfCombat = true
            end
        end
        BuffsmithDB.visibilityVersion = 2
    end
    BuffsmithDB.showInCombat = nil
    if BuffsmithDB.legacyVisibility ~= nil and type(BuffsmithDB.legacyVisibility) ~= "table" then BuffsmithDB.legacyVisibility = nil end
    if type(BuffsmithDB.warnOffscreen) ~= "boolean" then BuffsmithDB.warnOffscreen = true end
    if type(BuffsmithDB.showHandle) ~= "boolean" then BuffsmithDB.showHandle = true end
    if type(BuffsmithDB.showTargetBuffs) ~= "boolean" then BuffsmithDB.showTargetBuffs = true end
    if type(BuffsmithDB.showPartyBuffs) ~= "boolean" then BuffsmithDB.showPartyBuffs = true end
    if type(BuffsmithDB.skipPvPWhileUnflagged) ~= "boolean" then BuffsmithDB.skipPvPWhileUnflagged = true end
    if type(BuffsmithDB.matchBuffRank) ~= "boolean" then BuffsmithDB.matchBuffRank = true end
    if type(BuffsmithDB.keepSeal) ~= "boolean" then BuffsmithDB.keepSeal = true end
    if type(BuffsmithDB.showPartyCoverage) ~= "boolean" then BuffsmithDB.showPartyCoverage = true end
    if type(BuffsmithDB.showTooltip) ~= "boolean" then BuffsmithDB.showTooltip = true end
    if type(BuffsmithDB.tooltipSpellDescriptions) ~= "boolean" then BuffsmithDB.tooltipSpellDescriptions = false end
    if type(BuffsmithDB.tooltipItemEffects) ~= "boolean" then BuffsmithDB.tooltipItemEffects = true end
    if type(BuffsmithDB.thanksEnabled) ~= "boolean" then BuffsmithDB.thanksEnabled = false end
    if BuffsmithDB.thanksChannel ~= "WHISPER" and BuffsmithDB.thanksChannel ~= "SAY" and BuffsmithDB.thanksChannel ~= "PARTY" and BuffsmithDB.thanksChannel ~= "EMOTE" then BuffsmithDB.thanksChannel = "WHISPER" end
    if type(BuffsmithDB.thanksEmote) ~= "string" or not BuffsmithDB.thanksEmote:match("^[A-Z0-9_]+$") then BuffsmithDB.thanksEmote = "THANK" end
    if type(BuffsmithDB.thanksUnknownEmote) ~= "boolean" then BuffsmithDB.thanksUnknownEmote = false end
    if type(BuffsmithDB.thanksSkipGroupMembers) ~= "boolean" then BuffsmithDB.thanksSkipGroupMembers = false end
    if type(BuffsmithDB.trackingChoice) ~= "number" then BuffsmithDB.trackingChoice = nil end
    BuffsmithDB.thanksDelay = math.max(1, math.min(5, math.floor((tonumber(BuffsmithDB.thanksDelay) or 1) + 0.5)))
    if type(BuffsmithDB.thanksMessage) ~= "string" or BuffsmithDB.thanksMessage == "" then BuffsmithDB.thanksMessage = "Thanks for the {buff}!" end
    BuffsmithDB.thanksMessage = BuffsmithDB.thanksMessage:gsub("[\r\n]+", " "):sub(1, 240)
    if type(BuffsmithDB.showPetBuffs) ~= "boolean" then BuffsmithDB.showPetBuffs = false end
    if type(BuffsmithDB.ignoreBuffsInRestedAreas) ~= "boolean" then BuffsmithDB.ignoreBuffsInRestedAreas = false end
    BuffsmithDB.scale = nil
    BuffsmithDB.iconSize = math.max(24, math.min(64, math.floor((tonumber(BuffsmithDB.iconSize) or 40) + 0.5)))
    if BuffsmithDB.orientation ~= "HORIZONTAL" and BuffsmithDB.orientation ~= "VERTICAL" then
        BuffsmithDB.orientation = "VERTICAL"
    end
    if BuffsmithDB.flyoutVerticalDirection ~= "AUTO" and BuffsmithDB.flyoutVerticalDirection ~= "LEFT"
        and BuffsmithDB.flyoutVerticalDirection ~= "RIGHT" then
        BuffsmithDB.flyoutVerticalDirection = "AUTO"
    end
    if BuffsmithDB.flyoutHorizontalDirection ~= "AUTO" and BuffsmithDB.flyoutHorizontalDirection ~= "UP"
        and BuffsmithDB.flyoutHorizontalDirection ~= "DOWN" then
        BuffsmithDB.flyoutHorizontalDirection = "AUTO"
    end
    BuffsmithDB.maxAlternatives = math.max(1, math.min(3,
        math.floor((tonumber(BuffsmithDB.maxAlternatives) or 3) + 0.5)))
    for _, category in ipairs({ "buff", "food", "scroll", "flask", "other", "weapon" }) do
        BuffsmithDB.reminderPercent[category] = math.max(0, math.min(50,
            math.floor((tonumber(BuffsmithDB.reminderPercent[category]) or 10) + 0.5)))
    end
    if not validPoint(BuffsmithDB.palettePoint) then
        BuffsmithDB.palettePoint = { "CENTER", "CENTER", 0, -120 }
        BuffsmithDB.paletteAnchorVersion = nil
    end
    for _, key in ipairs({ "innervate", "innervateTalents", "innervateCheckMark", "innervateShowName", "innervateCombatOnly", "innervateLeaveForm" }) do
        if type(BuffsmithDB[key]) ~= "boolean" then BuffsmithDB[key] = ns.defaults[key] end
    end
    for key, range in pairs({ innervatePercent = { 5, 90 }, innervateIdleOpacity = { 0, 100 }, innervateSize = { 24, 96 } }) do
        local value = tonumber(BuffsmithDB[key]) or ns.defaults[key]
        BuffsmithDB[key] = math.max(range[1], math.min(range[2], math.floor(value + 0.5)))
    end
    if type(BuffsmithDB.innervateTarget) ~= "string" or BuffsmithDB.innervateTarget == "" then BuffsmithDB.innervateTarget = "AUTO" end
    if not ({ EVERYONE = true, FIRST = true, SELF = true })[BuffsmithDB.innervateWatch] then BuffsmithDB.innervateWatch = ns.defaults.innervateWatch end
    if not ({ RIGHT = true, LEFT = true, DOWN = true, UP = true })[BuffsmithDB.innervateGrow] then BuffsmithDB.innervateGrow = "RIGHT" end
    if not validPoint(BuffsmithDB.innervatePoint) then BuffsmithDB.innervatePoint = copyDefaults({}, ns.defaults.innervatePoint) end
    if ns.DisplayRules then ns.DisplayRules:Initialize(BuffsmithDB, existing) end
    ns.db = BuffsmithDB
    return ns.db
end

function ns.Set(key, value)
    ns.db[key] = value
    ns.RefreshAll()
end
