package.path = "./tests/hammercore/?.lua;" .. package.path
local wow = require("wow")
local function equal(actual, expected, label)
    if actual ~= expected then error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2) end
end

local SECRET = setmetatable({}, { __lt = function() error("compared a secret") end, __le = function() error("compared a secret") end })
local state, drivers

local function load(tocName, saved)
    state = { class = "DRUID", known = true, combat = false, cooldown = { isActive = false }, party = {
        party1 = { name = "Astre", class = "DRUID" } }, forms = { 5487, 768, 24858 }, flagged = {} }
    drivers = {}
    wow.Install({ Buffsmith = { Version = "1.0.0", ["X-Buffsmith-Target"] = tocName:find("Camelot") and "Camelot" or nil } })
    local function member(unit) return state.party[unit] end
    issecretvalue = function(value) return value == SECRET end
    InCombatLockdown = function() return state.combat end
    RegisterStateDriver = function(frame, _, rule) assert(not state.combat, "driver changed in combat"); drivers[frame] = rule end
    UnregisterStateDriver = function(frame) assert(not state.combat, "driver changed in combat"); drivers[frame] = nil end
    RegisterAttributeDriver, SecureHandlerWrapScript = function() end, function() end
    GetSpecialization = function() return 1 end
    UnitClass = function(unit)
        if unit == "player" then return state.class, state.class end
        local who = member(unit); if who then return who.class, who.class end
    end
    UnitName = function(unit)
        if unit == "player" then return "Tester" end
        local who = member(unit); if who then return who.name, who.realm end
    end
    -- Names resolve too, in the one form this client takes.
    UnitGUID = function(unit)
        if unit == "player" or member(unit) then return "guid-" .. tostring(unit) end
        for token, who in pairs(state.party) do
            if not state.noNames and unit == (who.token or (who.realm and who.name .. "-" .. who.realm) or who.name) then return "guid-" .. token end
        end
    end
    SecureCmdOptionParse = function(text) return UnitGUID(text:match("@(.-),")) and "yes" or nil end
    UnitExists = function(unit) return unit == "player" or member(unit) ~= nil end
    UnitIsUnit = function(a, b) return a == b end
    UnitIsPlayer = function() return true end
    UnitIsPVP = function(unit) return state.flagged[unit] == true end
    UnitIsPVPFreeForAll = function() return false end
    UnitCanAssist = function() return true end
    UnitIsDeadOrGhost = function(unit) return member(unit) and member(unit).dead or false end
    UnitIsConnected = function(unit) return not (member(unit) and member(unit).offline) end
    UnitGroupRolesAssigned = function(unit) return member(unit) and member(unit).role or "NONE" end
    IsInGroup, IsInRaid, IsResting = function() return true end, function() return false end, function() return false end
    IsShiftKeyDown = function() return false end
    GetTime = function() return 100 end
    GetBindingKey, GetBindingText = function(command) return state.bound and state.bound[command] end, function(key) return key end
    SetBinding, SaveBindings, GetCurrentBindingSet = function() return true end, function() end, function() return 1 end
    GetWeaponEnchantInfo = function() return false end
    GetNumShapeshiftForms = function() return #state.forms end
    GetShapeshiftFormInfo = function(index) return 1, false, true, state.forms[index] end
    C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end }
    C_Minimap = { GetNumTrackingTypes = function() return 0 end }
    C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }
    C_UnitAuras = { GetAuraDataByIndex = function() end, GetUnitAuraBySpellID = function() end }
    C_Spell = { GetSpellInfo = function(id) return { name = id == 29166 and "Anregen" or "Spell " .. id, iconID = 1 } end,
        GetSpellCooldown = function() return state.cooldown end,
        IsSpellInRange = function() return state.inRange end }
    C_SpellBook = { IsSpellKnown = function(id) return id == 29166 and state.known end }
    Enum = { SpellBookSpellBank = { Player = 0 }, PowerType = { Mana = 0 }, LuaCurveType = { Step = 1 } }
    C_CurveUtil = { CreateCurve = function()
        return { points = {}, SetType = function() end, AddPoint = function(self, x, y) self.points[#self.points + 1] = { x, y } end }
    end }
    -- What each unit is showing: 0 mana, 1 rage, 3 energy.
    UnitPowerType = function(unit) return state.power and state.power[unit] or 0 end
    UnitPowerPercent = function(unit, power, unmodified, curve)
        if state.readFails then error("restricted") end
        equal(power, 0, "reads mana, not energy"); equal(unmodified, false, "modified mana")
        state.readUnit, state.curve = unit, curve
        return SECRET
    end
    C_ChatInfo, EmoteList, TextEmoteSpeechList = {}, {}, {}
    WOW_PROJECT_ID, WOW_PROJECT_MAINLINE, NUM_BAG_SLOTS = 1, 1, 4
    BuffsmithDB = saved
    local ns = {}
    for line in io.lines(tocName) do
        local entry = line:gsub("\r", ""):gsub("\\", "/")
        if entry:match("%.xml$") then wow.LoadHammerCore(entry:match("^(.*)/[^/]+$"), "Buffsmith", ns)
        elseif entry:match("%.lua$") then assert(loadfile(entry))("Buffsmith", ns) end
    end
    local events = _G.BuffsmithEventFrame
    events.scripts.OnEvent(events, "ADDON_LOADED", "Buffsmith")
    events.scripts.OnEvent(events, "PLAYER_LOGIN")
    return ns, ns.Innervate
end
local function fire(I, event) I.events.scripts.OnEvent(I.events, event) end

for _, toc in ipairs({ "Buffsmith.toc", "Buffsmith_Camelot.toc" }) do
    local forever = toc:find("Camelot") ~= nil
    local ns, I = load(toc)
    equal(ns.db.innervate, forever, "on for Forever, off for Retail")
    equal(ns.db.innervateIdleOpacity, 0, "hidden until needed by default")
    ns.db.innervate, ns.db.innervateIdleOpacity = true, 20
    I:Refresh()
    local first = I.slots[1]
    local button = first.button

    -- Armed on Astre, by name, leaving only forms that can't cast it.
    equal(button:GetAttribute("type1"), "macro", "armed")
    equal(button:GetAttribute("macrotext1"),
        "/cancelform [@Astre,help,nodead,form:1/2]\n/cast [@Astre,help,nodead] Anregen", "localised macro spares moonkin")
    equal(drivers[button], "[@player,dead] hide; show", "shown in and out of combat")
    equal(button.visual.alpha, SECRET, "secret mana goes straight to the icon")
    local idle, low = 0.2, 1
    equal(state.curve.points[1][2], low, "bright when empty")
    equal(state.curve.points[2][2], low, "bright just under the threshold")
    equal(state.curve.points[3][1], 0.3, "default threshold")
    equal(state.curve.points[3][2], idle, "faint at the threshold")

    -- In combat: look only, and secure state stays put.
    local macro = button:GetAttribute("macrotext1")
    fire(I, "PLAYER_REGEN_DISABLED")
    state.combat = true
    local setAttribute = button.SetAttribute
    button.SetAttribute = function() error("secure change in combat") end
    button.visual.alpha = nil
    local grey
    button.icon.SetDesaturated = function(_, value) grey = value end
    fire(I, "UNIT_POWER_UPDATE")
    equal(button.visual.alpha, SECRET, "mana updates the icon in combat")
    state.cooldown = { isActive = true, isOnGCD = false }
    fire(I, "SPELL_UPDATE_COOLDOWN")
    equal(button.visual.alpha, idle, "no prompt on cooldown")
    equal(grey, true, "cooldown greys the icon")
    state.cooldown = { isActive = true, isOnGCD = true }
    fire(I, "SPELL_UPDATE_COOLDOWN")
    equal(button.visual.alpha, SECRET, "the global cooldown doesn't blink it")
    state.cooldown = { isActive = SECRET, isOnGCD = SECRET }
    fire(I, "SPELL_UPDATE_COOLDOWN")
    equal(button.visual.alpha, SECRET, "an unreadable cooldown still prompts")
    state.cooldown = { isActive = false }
    -- Someone else becomes party1 mid-fight.
    state.party = { party1 = { name = "Stranger", class = "PRIEST" }, party2 = { name = "Astre", class = "DRUID" } }
    fire(I, "GROUP_ROSTER_UPDATE")
    equal(state.readUnit, "party2", "follows Astre to a new party slot")
    equal(first.name, "Astre", "target can't change in combat")
    state.party.party2.dead = true
    fire(I, "UNIT_FLAGS")
    equal(button.visual.alpha, idle, "no prompt for the dead"); equal(grey, true, "greyed for the dead")
    state.party.party2 = nil
    fire(I, "GROUP_ROSTER_UPDATE")
    equal(button.visual.alpha, idle, "no prompt once they've left")
    state.party = { party1 = { name = SECRET, class = SECRET } }
    first.unit = "party1"
    fire(I, "UNIT_POWER_UPDATE")
    equal(state.readUnit, "party1", "hidden names keep the last known slot")
    state.readFails = true
    fire(I, "UNIT_POWER_UPDATE")
    equal(button.visual.alpha, idle, "a failed read never leaves the icon lit")
    assert(I:Report():find("restricted"), "diagnostics keep the reason")
    state.readFails = false
    I:SetPreview(true)
    equal(button:GetAttribute("macrotext1"), macro, "settings can't touch it in combat")
    I:SetPreview(false)
    button.SetAttribute = setAttribute
    state.combat = false

    -- Who gets picked.
    state.party = { party1 = { name = "Zap", class = forever and "MAGE" or "EVOKER" }, party2 = { name = "Smash", class = "WARRIOR" },
        party3 = { name = "Astre", class = "DRUID" }, party4 = { name = "Holy", realm = "Far", class = "PALADIN", role = "HEALER" } }
    fire(I, "PLAYER_REGEN_ENABLED")
    equal(first.name, forever and "Holy Far" or "Holy-Far", "healer first, with realm or surname")
    state.party.party4 = nil
    fire(I, "GROUP_ROSTER_UPDATE")
    equal(first.name, "Astre", "then the class most in need")
    ns.db.innervateTarget = "Zap"; I:Refresh()
    equal(first.name, "Zap", "a chosen player wins")
    state.party.party1 = nil
    fire(I, "GROUP_ROSTER_UPDATE")
    equal(first.name, "Astre", "an absent choice falls back to Automatic")
    local values = I:TargetChoices()
    equal(values[#values], "Zap", "an absent choice stays listed")
    ns.db.innervateTarget = "AUTO"

    -- The client has no mana for someone else in cat or bear form and reads it
    -- as empty, so a full druid would light up.
    state.cooldown = { isActive = false }
    for form, power in pairs({ cat = 3, bear = 1 }) do
        state.power = { party3 = power }
        fire(I, "UNIT_POWER_UPDATE")
        equal(button.visual.alpha, idle, "no prompt for a druid in " .. form .. " form")
        equal(first.name, "Astre", "who keeps their icon")
    end
    state.power = { party3 = SECRET }
    fire(I, "UNIT_POWER_UPDATE")
    equal(button.visual.alpha, SECRET, "a hidden power type doesn't stop the prompt")
    state.power = nil
    fire(I, "UNIT_POWER_UPDATE")
    equal(button.visual.alpha, SECRET, "back on their mana once they shift out")

    -- A mage and a boomkin, both low: an icon each, lit on their own mana.
    state.party = { party1 = { name = "Zap", class = forever and "MAGE" or "EVOKER" }, party2 = { name = "Smash", class = "WARRIOR" },
        party3 = { name = "Astre", class = "DRUID" } }
    I:Refresh()
    local second = I.slots[2]
    equal(first.name, "Astre", "boomkin first"); equal(second.name, "Zap", "mage second"); equal(I.slots[3].name, nil, "no icon for a warrior")
    equal(second.button:GetAttribute("macrotext1"):match("/cast.*"), "/cast [@Zap,help,nodead] Anregen", "second icon casts on the mage")
    equal(drivers[I.slots[3].button], nil, "spare icons stay hidden"); equal(I.slots[3].button:IsShown(), false, "spare hidden")
    local reads = {}
    local percent = UnitPowerPercent
    UnitPowerPercent = function(unit, ...) reads[unit] = true; return percent(unit, ...) end
    fire(I, "PLAYER_REGEN_DISABLED"); state.combat = true
    second.button.visual.alpha, button.visual.alpha = nil, nil
    fire(I, "SPELL_UPDATE_COOLDOWN")
    equal(reads.party1 and reads.party3, true, "each reads its own player")
    equal(button.visual.alpha, SECRET, "first lit by mana"); equal(second.button.visual.alpha, SECRET, "second lit by mana")
    state.party.party3.dead = true
    fire(I, "SPELL_UPDATE_COOLDOWN")
    equal(button.visual.alpha, idle, "one fades"); equal(second.button.visual.alpha, SECRET, "without the other")
    equal(second.name, "Zap", "and nobody changes places mid-fight")
    state.combat, state.party.party3.dead = false, nil
    for _, way in ipairs({ "LEFT", "UP", "DOWN", "RIGHT" }) do ns.db.innervateGrow = way; I:Refresh() end
    I:SetPreview(true)
    equal(second.button:IsShown(), true, "settings show both"); equal(I.slots[3].button:IsShown(), false, "and no spares")
    I:SetPreview(false)
    -- Dragging the second icon moves the group and saves the first's place.
    second.button.scripts.OnDragStart(second.button)
    equal(I.moving, true, "any icon drags the group")
    I:Refresh()
    second.button.scripts.OnDragStop(second.button)
    equal(I.moving, nil, "drag saved"); equal(type(ns.db.innervatePoint[1]), "string", "position saved")
    ns.db.innervateWatch = "FIRST"; I:Refresh()
    equal(first.name, "Astre", "one player only"); equal(second.name, nil, "no second icon")
    equal(second.button:GetAttribute("type1"), nil, "second disarmed")
    -- Myself only: my mana, my cast, nobody else's.
    local party = state.party
    ns.db.innervateWatch = "SELF"; I:Refresh()
    equal(first.name, "Tester", "watches me"); equal(second.name, nil, "and nobody else")
    equal(button:GetAttribute("macrotext1"), "/cancelform [@player,help,nodead,form:1/2]\n/cast [@player,help,nodead] Anregen", "casts on me")
    equal(I:Offer("party3"), nil, "nobody for CheckMark to offer"); equal(I:Choose("guid-party3"), false, "or choose")
    fire(I, "PLAYER_REGEN_DISABLED"); state.combat, state.readUnit, button.visual.alpha = true, nil, nil
    fire(I, "SPELL_UPDATE_COOLDOWN")
    equal(state.readUnit, "player", "reads my mana in combat"); equal(button.visual.alpha, SECRET, "straight to the icon")
    state.power, button.visual.alpha = { player = 3 }, nil
    fire(I, "UNIT_DISPLAYPOWER")
    equal(button.visual.alpha, SECRET, "my own mana reads in cat form too")
    state.power = nil
    state.combat, state.party = false, {}
    fire(I, "GROUP_ROSTER_UPDATE"); equal(first.name, "Tester", "works solo")
    state.party = party
    ns.db.innervateWatch = "EVERYONE"; I:Refresh()
    equal(first.name, "Astre", "back to the party")
    state.party.party1 = nil; I:Refresh()

    -- Settings.
    ns.db.innervateLeaveForm = false; I:Refresh()
    equal(button:GetAttribute("macrotext1"), "/cast [@Astre,help,nodead] Anregen", "form dropping is optional")
    ns.db.innervateCombatOnly = true; I:Refresh()
    equal(drivers[button], "[@player,dead] hide; [combat] show; hide", "combat only")
    I:SetPreview(true)
    equal(drivers[button], nil, "preview takes over visibility")
    equal(button:IsShown(), true, "preview is visible"); equal(button.visual.alpha, 1, "preview is bright")
    fire(I, "PLAYER_REGEN_DISABLED")
    equal(drivers[button], "[@player,dead] hide; [combat] show; hide", "combat ends the preview while still unlocked")
    state.flagged.party3 = true; I:Refresh()
    equal(first.name, nil, "respects Skip PvP-flagged players"); equal(button:GetAttribute("type1"), nil, "and disarms")
    state.flagged.party3 = nil
    state.party = { party2 = { name = "Smash", class = "WARRIOR" } }; I:Refresh()
    equal(first.name, nil, "nobody to help"); equal(button:IsShown(), false, "so nothing shows")
    state.party = { party1 = { name = "Astre", class = "DRUID" } }
    ns.db.innervate = false; I:Refresh()
    equal(button:GetAttribute("type1"), nil, "off disarms")
    ns.db.innervate, state.known = true, false
    ns.ResetSpellbook(); I:Refresh()
    equal(button:GetAttribute("type1"), nil, "unlearned disarms"); equal(button:IsShown(), false, "unlearned hides")

    -- Settings page and key binding.
    local settings = ns.HammerCore.Settings
    for _, label in ipairs({ "Offer Innervate", "Watch", "First choice", "Extra icons go", "Offer below", "Idle opacity", "Only in combat", "Leave cat or bear form", "Re-centre Innervate" }) do
        settings:Show("Buffs", "Innervate")
        assert(settings:Focus("Buffs", label, "Innervate"), label .. " can be searched")
    end
    state.bound = { [I.COMMAND] = "F" }
    settings:Show("Key Bindings")
    local rows = settings.pages["Key Bindings"].bodies["Key Bindings"].hcRows
    assert(rows["Change binding: Innervate"], "Innervate key listed")
    assert(not rows["Change binding: Next buff key"], "separately from the Next buff key")
    for name, err in pairs(settings.errors) do error(name .. ": " .. err) end

    -- 1.19.0's saved default moves to hidden; a chosen fade is kept.
    for old, expected in pairs({ [20] = 0, [0] = 0, [45] = 45 }) do
        ns = load(toc, { innervateIdle = old })
        equal(ns.db.innervateIdleOpacity, expected, "old fade " .. old); equal(ns.db.innervateIdle, nil, "old key removed")
    end
    ns = load(toc, { innervateOpacity = 100 })
    equal(ns.db.innervateIdleOpacity, 0, "dev3's saved default is dropped")
    ns = load(toc, { innervateIdleOpacity = 20 })
    equal(ns.db.innervateIdleOpacity, 20, "a new 20% choice survives")

    -- Watch everyone was a switch; turning it off meant first choice only.
    for old, expected in pairs({ [true] = "EVERYONE", [false] = "FIRST" }) do
        ns = load(toc, { innervateEveryone = old })
        equal(ns.db.innervateWatch, expected, "old switch"); equal(ns.db.innervateEveryone, nil, "old switch removed")
    end
    ns = load(toc, { innervateWatch = "SELF" }); equal(ns.db.innervateWatch, "SELF", "choice kept")
    ns = load(toc, { innervateWatch = "x" }); equal(ns.db.innervateWatch, "EVERYONE", "broken choice healed")

    -- Broken saved values heal; good ones survive.
    ns = load(toc, { innervatePercent = 400, innervateIdleOpacity = "x", innervateTarget = 5, innervatePoint = { "NOPE" }, innervateGrow = "SIDEWAYS", innervate = "yes", innervateSize = 60 })
    equal(ns.db.innervatePercent, 90, "clamped"); equal(ns.db.innervateIdleOpacity, 0, "default"); equal(ns.db.innervateTarget, "AUTO", "default target")
    equal(ns.db.innervatePoint[1], "CENTER", "default position"); equal(ns.db.innervateGrow, "RIGHT", "default direction"); equal(ns.db.innervate, forever, "default switch"); equal(ns.db.innervateSize, 60, "kept")
end
-- Forever: every mana class, ordered by talents once they're known.
do
    local ns, I = load("Buffsmith_Camelot.toc")
    local function order()
        local names = {}
        for _, candidate in ipairs(I:Candidates()) do names[#names + 1] = candidate.name end
        return table.concat(names, " ")
    end
    local tree = {}
    local asked = {}
    ns.Talents.Get = function(_, unit) asked[unit] = true; return tree[unit] end
    state.party = { party1 = { name = "Hunter", class = "HUNTER" }, party2 = { name = "Lock", class = "WARLOCK" },
        party3 = { name = "Mage", class = "MAGE" }, party4 = { name = "Astre", class = "DRUID" } }
    equal(order(), "Astre Mage Lock Hunter", "class order, hunters included")
    equal(asked.party4, true, "druids are checked"); equal(asked.party3, nil, "mages needn't be")
    tree.party4 = "FERAL"
    equal(order(), "Mage Lock Hunter Astre", "a feral druid drops below the mage")
    tree.party4 = nil
    equal(order(), "Mage Lock Hunter Astre", "and stays put once out of inspect range")
    ns.db.innervateTalents = false
    equal(order(), "Astre Mage Lock Hunter", "talent checks are optional")
    ns.db.innervateTalents = true
    I.trees = {}
    state.party = { party1 = { name = "Ret", class = "PALADIN" }, party2 = { name = "Tree", class = "DRUID" },
        party3 = { name = "Shadow", class = "PRIEST" }, party4 = { name = "Enh", class = "SHAMAN" } }
    tree = { party1 = "RETRIBUTION", party2 = "RESTORATION", party3 = "SHADOW", party4 = "ENHANCEMENT" }
    equal(order(), "Tree Shadow Enh Ret", "healers, casters, then melee")
    state.party.party1.role = "HEALER"
    equal(order(), "Ret Tree Shadow Enh", "an assigned healer beats talents")
    state.party.party1 = { name = "Smash", class = "WARRIOR" }
    equal(order(), "Tree Shadow Enh", "warriors never")
    equal(ns.HammerCore.Settings:Focus("Buffs", "Check talents", "Innervate") and true, true, "talent switch searchable")
end
-- Forever's surnames: whichever form the client accepts, else the party number.
do
    local ns, I = load("Buffsmith_Camelot.toc")
    local function target() I:Refresh(); return I.slots[1].button:GetAttribute("macrotext1"):match("/cast %[@(.-),") end
    state.party = { party1 = { name = "Astre", realm = "Dawn", class = "DRUID", token = "Astre Dawn" } }
    equal(target(), "Astre Dawn", "full name"); equal(I.slots[1].name, "Astre Dawn", "shown with a space")
    state.party.party1.token = "Astre-Dawn"; equal(target(), "Astre-Dawn", "hyphenated")
    state.party.party1.token = "Astre"; equal(target(), "Astre", "first name")
    state.noNames = true; equal(target(), "party1", "party number when no name works")
end
-- What CheckMark's party window uses.
do
    local ns, I = load("Buffsmith_Camelot.toc")
    state.party = { party1 = { name = "Zap", class = "MAGE" }, party2 = { name = "Astre", class = "DRUID" }, party3 = { name = "Smash", class = "WARRIOR" } }
    local changes = 0
    I:OnChange(function() changes = changes + 1 end)
    equal(I:Offer("party2").first, true, "current first"); equal(I:Offer("party1").first, false, "could be first"); equal(I:Offer("party3"), nil, "no mana, no offer")
    equal(I:Choose("guid-party1"), true, "chosen"); equal(I:Offer("party1").first, true, "now first")
    equal(I.slots[1].name, "Zap", "icon follows"); equal(changes, 1, "CheckMark is told")
    equal(I:Choose("guid-party3"), false, "not for warriors")
    state.combat = true; equal(I:Choose("guid-party2"), false, "not in combat"); state.combat = false
    ns.db.innervateCheckMark = false; equal(I:Offer("party1"), nil, "optional")
    ns.db.innervateCheckMark = true; ns.db.innervate = false; equal(I:Offer("party1"), nil, "off with Innervate")
end
-- Retail's Innervate only takes on healers.
do
    local ns, I = load("Buffsmith.toc")
    state.party = { party1 = { name = "Mage", class = "MAGE", role = "DAMAGER" }, party2 = { name = "Boomy", class = "DRUID", role = "DAMAGER" },
        party3 = { name = "Mist", class = "MONK", role = "HEALER" }, party4 = { name = "Unset", class = "PRIEST" } }
    local found = I:Candidates()
    equal(#found, 2, "no damage dealers on Retail")
    equal(found[1].name, "Mist", "assigned healer"); equal(found[2].name, "Unset", "might be healing")
end
-- The reader itself, through a real inspection.
do
    local ns, I = load("Buffsmith_Camelot.toc")
    local ready, sent = nil, 0
    local create = CreateFrame
    CreateFrame = function(...) local frame = create(...); if select("#", ...) == 1 then
        local set = frame.SetScript
        frame.SetScript = function(self, script, fn) if script == "OnEvent" then ready = fn end; return set(self, script, fn) end
    end return frame end
    CanInspect, CheckInteractDistance = function() return true end, function() return true end
    NotifyInspect = function() sent = sent + 1 end
    hooksecurefunc = function() end
    C_Timer.After = function(_, fn) if sent == 0 then fn() end end
    Constants = { TraitConsts = { INSPECT_TRAIT_CONFIG_ID = 1 } }
    Enum.TraitCurrencyFlag = { UseClassIcon = 1, UseSpecIcon = 2 }
    bit = { band = function() return 1 end }
    -- Trees come back out of order, so the skill line has to decide.
    local lines, spent = { 374, 375, 373 }, { 5, 31, 0 }
    C_Traits = { HasValidInspectData = function() return true end, GetConfigInfo = function() return { treeIDs = { 9 } } end,
        GetGroupDisplayInfoByTreeID = function() local out = {}
            for i, line in ipairs(lines) do out[i] = { groupID = i, skillLineID = line } end return out end,
        GetGroupCurrencyInfo = function(_, groups) return { { currencyInfos = { { spent = spent[groups[1]] } } } } end,
        GetTraitCurrencyInfo = function() return 1 end }
    state.party = { party1 = { name = "Mage", class = "MAGE" }, party2 = { name = "Zapzap", class = "SHAMAN" } }
    I:Refresh()
    equal(sent, 1, "one inspection, for the shaman")
    ready(nil, "INSPECT_READY", "guid-party2")
    equal(I.slots[2].name, "Zapzap", "elemental sits with the casters")
    equal(I.slots[2].tree, "ELEMENTAL", "read by skill line, and shown without another event")
end
io.write("innervate: arming, combat look, target choice, settings and bindings passed on both clients\n")
