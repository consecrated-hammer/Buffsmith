local function equal(actual, expected, label)
    if actual ~= expected then error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual)) end
end

local SPELL_NAMES = {
    [1038] = "Salvation", [25895] = "Mass Salvation",
    [465] = "Devotion Aura", [19740] = "Blessing of Might", [19838] = "Blessing of Might",
    [20217] = "Blessing of Kings", [19742] = "Blessing of Wisdom",
    [687] = "Demon Skin", [706] = "Demon Armor", [1086] = "Demon Armor", [403619] = "Fel Armor", [324] = "Lightning Shield", [52127] = "Water Shield",
    [408510] = "Water Shield", [403215] = "Commanding Shout",
    [1126] = "Mark of the Wild", [1459] = "Arcane Intellect", [1243] = "Power Word: Fortitude", [976] = "Shadow Protection",
}

-- World state each scenario rewrites.
local playerClass, knownIDs, book, auras = "PALADIN", {}, nil, {}

local function install()
    C_Spell = { GetSpellInfo = function(spellID)
        local name = SPELL_NAMES[spellID]
        return name and { name = name, iconID = spellID } or nil
    end }
    C_SpellBook = { IsSpellKnown = function(spellID) return knownIDs[spellID] == true end }
    if book then
        C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
        C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #book } end
        C_SpellBook.GetSpellBookItemInfo = function(index) return book[index] end
    end
    Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } }
    IsPlayerSpell, IsSpellKnown = nil, nil
    UnitClass = function() return playerClass, playerClass end
    C_UnitAuras = {
        GetUnitAuraBySpellID = function(unit, spellID)
            local aura = auras[unit] and auras[unit][spellID]
            return aura
        end,
        GetAuraDataByIndex = function() return nil end,
    }
end

local function load(target, db)
    install()
    local ns = { TARGET = target, Plain = function(value) return value end, IsSecret = function() return false end,
        IsCombatLocked = function() return false end, db = db }
    assert(loadfile("Data/SelfBuffs.lua"))("Buffsmith", ns)
    assert(loadfile("Data/PartyBuffs.lua"))("Buffsmith", ns)
    assert(loadfile("Data/RetailBuffs.lua"))("Buffsmith", ns)
    return ns
end

local function byLabel(entries)
    local result = {}
    for _, entry in ipairs(entries) do result[entry.name] = entry end
    return result
end

-- Every declared Forever class resolves each of its entries when known, and
-- classes without a catalogue are intentionally empty rather than erroring.
do
    local ns = load("Camelot")
    for class, entries in pairs(ns.SELF_BUFFS) do
        playerClass, knownIDs, book = class, {}, nil
        for _, entry in ipairs(entries) do knownIDs[entry.spellID] = true end
        ns.ResetSpellbook()
        equal(#ns.KnownSelfBuffCandidates(), #entries, class .. " resolves every known entry")
    end
    for _, class in ipairs({ "DEATHKNIGHT", "MONK", "ROGUE", "DEMONHUNTER", "EVOKER" }) do
        playerClass, knownIDs = class, {}
        equal(#ns.KnownSelfBuffs(), 0, class .. " has no Forever self catalogue")
    end
end

-- Low-level hunters can maintain Monkey before Hawk, and travel aspects
-- satisfy the same family without forcing a switch back to a combat aspect.
do
    playerClass, knownIDs, book, auras = "HUNTER", { [13163] = true }, nil, {}
    local db = { excludedBuffs = {}, reminderPercent = { buff = 10 } }
    local ns = load("Camelot", db)
    UnitIsDeadOrGhost = function() return false end
    UnitOnTaxi, IsResting, IsInGroup = function() return false end, function() return false end, function() return false end
    GetTime = function() return 100 end
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    equal(#ns.KnownSelfBuffCandidates(), 1, "only learned Monkey is listed")
    equal(ns.Actions:Entries()[1].spellID, 13163, "Monkey is offered before Hawk is learned")
    auras = { player = { [13163] = { duration = 0 } } }
    equal(#ns.Actions:Entries(), 0, "active Monkey needs no reminder")
    UnitIsDeadOrGhost = function() return true end
    auras = {}
    equal(#ns.Actions:Entries(), 0, "no aspect reminder while dead")
    UnitIsDeadOrGhost = function() return false end
    equal(ns.Actions:Entries()[1].spellID, 13163, "missing Monkey returns after resurrection")
    for _, entry in ipairs(ns.SELF_BUFFS.HUNTER) do knownIDs[entry.spellID] = true end
    ns.ResetSpellbook()
    equal(#ns.KnownSelfBuffCandidates(), 6, "all six learned aspects are listed")
    equal(#ns.KnownSelfBuffs(), 1, "only one aspect is offered")
    for _, entry in ipairs(ns.SELF_BUFFS.HUNTER) do
        auras = { player = { [entry.spellID] = { duration = 0 } } }
        equal(#ns.Actions:Entries(), 0, entry.label .. " satisfies the family")
    end
    db.excludedBuffs[5118], db.excludedBuffs[13159] = true, true
    auras = { player = { [5118] = { duration = 0 } } }
    equal(#ns.Actions:Entries(), 0, "excluded Cheetah still satisfies the active family")
    auras = { player = { [13159] = { duration = 0 } } }
    equal(#ns.Actions:Entries(), 0, "excluded Pack still satisfies the active family")
    auras = {}
    equal(ns.Actions:Entries()[1].spellID, 13165, "Hawk retains priority once learned")
    db.excludedBuffs[13165] = true
    equal(ns.Actions:Entries()[1].spellID, 13163, "excluding Hawk offers Monkey")
    equal(#load("Mainline", db).KnownSelfBuffCandidates(), 0, "Retail does not gain legacy aspects")
    -- Aspects are one settings choice, like paladin auras.
    db = { excludedBuffs = {}, preferred = {}, groupOff = {} }
    local hunter = load("Camelot", db)
    equal(hunter.EXCLUSIVE_GROUPS["hunter-aspect"], true, "aspects are an exclusive family")
    hunter.ToggleGroupMember({ spellID = 13163, group = "hunter-aspect" })
    equal(hunter.SelectedInGroup("hunter-aspect"), 13163, "switching Monkey on selects it")
    equal(db.excludedBuffs[13165], nil, "Hawk is not ignored when Monkey is chosen")
end

-- The reported Forever Paladin: Devotion Aura and Blessing of Might known.
do
    playerClass, knownIDs, book = "PALADIN", { [465] = true, [19740] = true }, nil
    local ns = load("Camelot")
    local buffs = byLabel(ns.KnownSelfBuffs())
    local might = buffs["Blessing of Might"]
    assert(might, "Blessing of Might is offered to a Forever Paladin")
    equal(might.target, true, "Blessing of Might supports friendly targets")
    equal(might.castID, 19740, "rank 1 resolves by exact ID")
    equal(buffs["Seal of Righteousness"], nil, "an unknown seal stays absent")
end

-- Paladin auras are one family: a newly learned aura is offered when it is
-- the only one known, any active aura satisfies the family, and turning
-- Devotion off offers Retribution instead.
do
    SPELL_NAMES[7294] = "Retribution Aura"
    playerClass, knownIDs, book = "PALADIN", { [7294] = true }, nil
    local buffs = byLabel(load("Camelot").KnownSelfBuffs())
    assert(buffs["Retribution Aura"], "Retribution Aura alone is offered on Forever")
    equal(buffs["Retribution Aura"].permanent, true, "Retribution Aura is a standing aura")
    knownIDs = { [465] = true, [7294] = true }
    local db = { excludedBuffs = {} }
    local ns = load("Camelot", db)
    local entries = ns.KnownSelfBuffs()
    local auras = {}
    for _, entry in ipairs(entries) do if entry.group == "paladin-aura" then auras[#auras + 1] = entry end end
    equal(#auras, 1, "the aura family collapses to one reminder")
    equal(auras[1].spellID, 465, "Devotion leads the family by default")
    equal(#auras[1].members, 2, "every known aura satisfies the family")
    db.excludedBuffs[465] = true
    for _, entry in ipairs(ns.KnownSelfBuffs()) do
        if entry.group == "paladin-aura" then equal(entry.spellID, 7294, "turning Devotion off offers Retribution") end
    end
    knownIDs = { [183435] = true }
    assert(byLabel(load("Mainline").KnownSelfBuffs())["Retribution Aura"], "Retail offers its Retribution Aura")

    -- Settings treat the family as one choice that never moves to ignored.
    knownIDs = { [465] = true, [7294] = true }
    db = { excludedBuffs = {}, preferred = {}, groupOff = {} }
    ns = load("Camelot", db)
    local devotion, retribution = { spellID = 465, group = "paladin-aura" }, { spellID = 7294, group = "paladin-aura" }
    equal(ns.SelectedInGroup("paladin-aura"), 465, "Devotion is selected by default")
    ns.ToggleGroupMember(retribution)
    equal(ns.SelectedInGroup("paladin-aura"), 7294, "switching Retribution on selects it")
    equal(db.excludedBuffs[465], nil, "Devotion is not ignored when Retribution is chosen")
    ns.ToggleGroupMember(retribution)
    equal(ns.SelectedInGroup("paladin-aura"), nil, "switching the chosen aura off turns the family off")
    equal(db.excludedBuffs[7294], false, "the group switch leaves the aura individually enabled")
    for _, entry in ipairs(ns.KnownSelfBuffs()) do
        assert(entry.group ~= "paladin-aura", "a switched-off family offers no reminder")
    end
    ns.ToggleGroupMember(devotion)
    equal(ns.SelectedInGroup("paladin-aura"), 465, "switching Devotion on turns the family back on")
    ns.ToggleGroupMember(retribution)
    local chosen
    for _, entry in ipairs(ns.KnownSelfBuffs()) do if entry.group == "paladin-aura" then chosen = entry end end
    equal(chosen.members, nil, "a chosen aura is only satisfied by itself, so Devotion prompts a switch")
    db.preferred = {}
    for _, entry in ipairs(ns.KnownSelfBuffs()) do if entry.group == "paladin-aura" then chosen = entry end end
    equal(#chosen.members, 2, "without a choice any active aura satisfies the family")
    SPELL_NAMES[32223] = "Crusader Aura"
    knownIDs = { [465] = true, [32223] = true }
    ns = load("Mainline", { excludedBuffs = {}, preferred = {}, groupOff = {} })
    equal(ns.SelectedInGroup("paladin-aura"), 465, "Retail Crusader starts off")
    ns.ToggleGroupMember({ spellID = 32223, group = "paladin-aura" })
    equal(ns.SelectedInGroup("paladin-aura"), 32223, "Retail lets the player select default-off Crusader")
    SPELL_NAMES[32223] = nil
    SPELL_NAMES[7294] = nil
end

-- A later rank found only by spellbook name is selected on Forever, while the
-- stable settings identity stays the rank 1 ID.
do
    playerClass, knownIDs = "PALADIN", { [19740] = true }
    book = { { itemType = 1, spellID = 19838, name = "Blessing of Might" } }
    local ns = load("Camelot")
    local might = byLabel(ns.KnownSelfBuffs())["Blessing of Might"]
    equal(might.castID, 19838, "the highest named rank is the cast ID")
    equal(might.spellID, 19740, "the logical ID is unchanged")
    local hasRank = false
    for _, id in ipairs(might.auraIDs) do if id == 19838 then hasRank = true end end
    equal(hasRank, true, "the resolved rank's aura is matched")
    equal(ns.SpellbookSummary(), "1 spells enumerated", "spellbook enumeration is reported")
end

-- Off-spec spellbook entries are never armed, and Retail never uses the name
-- fallback for a spell whose exact ID is unknown.
do
    SPELL_NAMES[99999] = "Devotion Aura"
    playerClass, knownIDs = "PALADIN", { [19740] = true }
    book = { { itemType = 1, spellID = 99999 },
        { itemType = 1, spellID = 19740, name = "Blessing of Might", isOffSpec = true } }
    local ns = load("Camelot")
    local buffs = byLabel(ns.KnownSelfBuffs())
    equal(buffs["Blessing of Might"], nil, "an off-spec entry is not re-admitted by IsSpellKnown")
    assert(buffs["Devotion Aura"], "Forever resolves by a spellbook name derived from the spell ID")
    ns = load("Mainline")
    equal(#ns.KnownSelfBuffs(), 0, "Retail requires the exact spell ID")
    SPELL_NAMES[99999] = nil
end

-- On Retail an enumerated spellbook is authoritative; the legacy probe is
-- used only when enumeration is unavailable.
do
    playerClass, knownIDs = "DRUID", { [1126] = true }
    book = { { itemType = 1, spellID = 5185, name = "Healing Touch" } }
    equal(#load("Mainline").KnownSelfBuffs(), 0, "Retail ignores a legacy positive absent from the spellbook")
    book = nil
    equal(#load("Mainline").KnownSelfBuffs(), 1, "Retail uses the legacy probe without enumeration")
end

-- Groups offer one member; exclusions fall through to the next known member.
do
    playerClass, book = "PALADIN", nil
    knownIDs = { [19740] = true, [20217] = true, [19742] = true }
    local db = { excludedBuffs = {} }
    local ns = load("Camelot", db)
    local offered = ns.KnownSelfBuffs()
    equal(#offered, 1, "three blessings collapse to one action")
    equal(offered[1].spellID, 19740, "the first known member is offered")
    equal(#offered[1].members, 3, "every known member is carried")
    db.excludedBuffs[19740] = true
    equal(ns.KnownSelfBuffs()[1].spellID, 20217, "an excluded member yields to the next")
    db.excludedBuffs[20217], db.excludedBuffs[19742] = true, true
    equal(#ns.KnownSelfBuffs(), 0, "a fully excluded group is not offered")
    equal(#ns.KnownSelfBuffCandidates(), 3, "settings still list every member")
end

-- Retail replaces both catalogues; Forever keeps its own.
do
    local forever, retail = load("Camelot"), load("Mainline")
    local camelot = {}
    for _, entry in ipairs(forever.SELF_BUFFS.PALADIN) do camelot[entry.label] = true end
    equal(camelot["Blessing of Might"], true, "Forever keeps the Camelot Paladin table")
    equal(#retail.SELF_BUFFS.PALADIN, 4, "Retail replaces the Paladin table")
    equal(retail.SELF_BUFFS.EVOKER[1].label, "Blessing of the Bronze", "Retail adds Evoker")
    equal(retail.PARTY_BUFFS.PALADIN, nil, "Retail replaces party coverage")
    equal(forever.PARTY_BUFFS.PALADIN[1].label, "Blessing of Might", "Forever keeps Paladin coverage")
end

-- Actions: an active group member satisfies the group on self, target, party
-- and pet, and a missing group creates targeted copies of the offered member.
do
    playerClass, book = "PALADIN", nil
    knownIDs = { [19740] = true, [20217] = true }
    local db = { excludedBuffs = {}, reminderPercent = { buff = 10 }, showTargetBuffs = true,
        showPartyBuffs = true, showPetBuffs = true, showPartyCoverage = false }
    local ns = load("Camelot", db)
    GetTime = function() return 100 end
    IsResting, IsInGroup = function() return false end, function() return true end
    local exists = { player = true, target = true, party1 = true, pet = true }
    UnitExists = function(unit) return exists[unit] == true end
    UnitIsPlayer = function(unit) return unit ~= "pet" end
    UnitCanAssist = function() return true end
    UnitIsDeadOrGhost = function() return false end
    UnitIsUnit = function(a, b) return a == b end
    UnitGUID = function(unit) return "guid-" .. unit end
    UnitName = function(unit) return unit end
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    local function missingUnits()
        local units = {}
        for _, entry in ipairs(ns.Actions:Entries()) do
            units[#units + 1] = (entry.unit or "player") .. ":" .. entry.spellID
        end
        table.sort(units)
        return table.concat(units, ",")
    end
    auras = {}
    equal(missingUnits(), "party1:19740,pet:19740,player:19740,target:19740", "a missing group is offered on every unit")
    UnitIsConnected = function(unit) return unit ~= "party1" end
    equal(missingUnits(), "pet:19740,player:19740,target:19740", "an offline party member is not offered")
    UnitIsConnected = nil
    auras = { player = { [20217] = { duration = 0 } }, target = { [20217] = { duration = 0 } },
        party1 = { [19740] = { duration = 0 } }, pet = { [20217] = { duration = 0 } } }
    equal(missingUnits(), "", "any active member satisfies the group")
    db.excludedBuffs[19740] = true
    auras = {}
    equal(missingUnits(), "party1:20217,pet:20217,player:20217,target:20217", "the next member is offered after an exclusion")
end

-- Buffs under a minute are listed but off until the player ticks them.  An
-- observed duration replaces the catalogue flag in either direction.
do
    playerClass, book = "PALADIN", nil
    knownIDs = { [20154] = true, [19740] = true }
    SPELL_NAMES[20154] = "Seal of Righteousness"
    local db = { excludedBuffs = {}, buffDurations = {}, reminderPercent = { buff = 10 },
        showTargetBuffs = false, showPartyBuffs = false, showPetBuffs = false, showPartyCoverage = false }
    local ns = load("Camelot", db)
    local seal = byLabel(ns.KnownSelfBuffCandidates())["Seal of Righteousness"]
    assert(seal, "a short buff is still listed in settings")
    equal(ns.IsBuffExcluded(seal), true, "a short buff is off by default")
    db.excludedBuffs[20154] = false
    equal(ns.IsBuffExcluded(seal), false, "an explicit tick turns a short buff on")
    db.excludedBuffs[20154] = nil
    db.buffDurations[20154] = 1800
    equal(ns.IsBuffExcluded(seal), false, "an observed long duration overrides the catalogue flag")

    IsInGroup = function() return false end
    UnitExists = function(unit) return unit == "player" end
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    auras = { player = { [19740] = { duration = 30, expirationTime = 120 } } }
    ns.Actions:Entries()
    equal(db.buffDurations[19740], 30, "the player's aura duration is learned")
    equal(ns.IsBuffExcluded(byLabel(ns.KnownSelfBuffCandidates())["Blessing of Might"]), true,
        "a buff observed under a minute becomes off by default")
    db.buffDurations[20154] = nil
    equal(ns.Actions:ReminderFor(seal), "Short duration", "settings explain the default")
    SPELL_NAMES[20154] = nil
end

-- Every known seal is a choice, one at a time, and all start off.
do
    local names = { [20154] = "Seal of Righteousness", [20288] = "Seal of Righteousness", [21082] = "Seal of the Crusader",
        [1311649] = "Seal of Fury", [1311656] = "Seal of Fury", [20163] = "Seal of Fury", [20164] = "Seal of Justice" }
    for id, name in pairs(names) do SPELL_NAMES[id] = name end
    playerClass, knownIDs = "PALADIN", {}
    book = {}
    for _, id in ipairs({ 20154, 20288, 21082, 1311649, 1311656, 20163, 20164 }) do
        book[#book + 1] = { spellID = id, itemType = 1, name = names[id] }
    end
    local db = { excludedBuffs = { [20154] = true }, preferred = {}, groupOff = {} }
    local ns = load("Camelot", db)
    local seals, count = byLabel(ns.KnownSelfBuffCandidates()), 0
    for name in pairs(seals) do if name:find("^Seal") then count = count + 1 end end
    equal(count, 4, "every learned seal is listed once, unlearned ones aren't")
    equal(seals["Seal of Fury"].castID, 20163, "Fury's highest rank wins over its higher-numbered early ranks")
    equal(seals["Seal of Righteousness"].castID, 20288, "the highest learned Righteousness is used")
    equal(ns.SelectedInGroup("paladin-seal"), nil, "no seal is picked by default")

    local function offered()
        local found
        for _, entry in ipairs(ns.KnownSelfBuffs()) do
            if entry.group == "paladin-seal" then
                assert(not found, "only one seal is ever offered")
                found = entry
            end
        end
        return found
    end
    ns.ToggleGroupMember(seals["Seal of the Crusader"])
    equal(offered().spellID, 21082, "the picked seal is offered")
    equal(#offered().members, 4, "any active seal counts by default")
    ns.ToggleGroupMember(seals["Seal of Fury"])
    equal(ns.SelectedInGroup("paladin-seal"), 1311649, "picking another seal replaces the first")
    db.keepSeal = false
    equal(offered().members, nil, "with Keep my active seal off, only the picked seal counts")
    ns.ToggleGroupMember(seals["Seal of Fury"])
    equal(offered(), nil, "switching the picked seal off stops seal reminders")
    for id in pairs(names) do SPELL_NAMES[id] = nil end
    book = nil
end

-- Shift-right-click ignores items and spells lastingly; notices only dismiss.
do
    local ns = { db = { excludedConsumables = {}, excludedBuffs = {} } }
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    ns.Actions:Ignore({ kind = "item", itemID = 4599 })
    equal(ns.db.excludedConsumables[4599], true, "an ignored item is excluded")
    ns.Actions:Ignore({ kind = "spell", spellID = 19740 })
    equal(ns.db.excludedBuffs[19740], true, "an ignored buff is excluded")
    equal(ns.db.ignoredBuffs[19740], true, "an ignored buff is listed on Ignored")
    equal(ns.db.ignoredConsumables[4599], true, "an ignored item is listed on Ignored")
    local notice = { kind = "notice", providerClass = "MAGE", spellID = 1459 }
    ns.Actions:Ignore(notice)
    equal(ns.Actions.suppressed[ns.Actions:Key(notice)], true, "a party notice is dismissed")
end

-- The Ignored page lists shift-right-click ignores only, and restores them.
-- A switch that is merely off stays in its settings list instead.
do
    C_Spell = { GetSpellInfo = function(spellID)
        return { name = spellID == 43308 and "Find Fish" or SPELL_NAMES[spellID], iconID = 1 }
    end }
    C_Item = nil
    local ns = { Plain = function(value) return value end,
        db = { excludedBuffs = { [19740] = true, [1126] = true, [20154] = false, [465] = nil },
            excludedConsumables = { [4599] = true, [4600] = true },
            ignoredBuffs = { [19740] = true, [1126] = true }, ignoredConsumables = { [4599] = true } },
        Inventory = { ItemInfo = function(itemID) return itemID == 4599 and "Cured Ham Steak" or nil, nil, nil, nil, 2 end },
        Tracking = { Available = function() return { { spellID = 43308, name = "Find Fish" } } end },
        KnownSelfBuffCandidates = function() return { { spellID = 19740 }, { spellID = 20154 }, { spellID = 25780 } } end }
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    ns.db.excludedBuffs[43308], ns.db.ignoredBuffs[43308] = true, true
    ns.db.excludedBuffs[25780] = true
    local ignored = ns.Actions:IgnoredEntries()
    equal(#ignored, 3, "current-character buffs and tracking exclusions are listed")
    equal(ignored[1].name, "Blessing of Might", "buffs are listed first")
    equal(ignored[2].name, "Find Fish", "ignored tracking remains restorable")
    equal(ignored[3].name, "Cured Ham Steak", "items are listed by name")
    ns.Actions:Restore("spell", 19740)
    ns.Actions:Restore("spell", 43308)
    ns.Actions:Restore("item", 4599)
    equal(ns.db.excludedBuffs[19740], false, "a restored buff is explicitly on")
    equal(ns.db.excludedConsumables[4599], nil, "a restored item is included")
    equal(ns.db.ignoredBuffs[19740], nil, "a restored buff is no longer ignored")
    equal(#ns.Actions:IgnoredEntries(), 0, "nothing remains ignored")
end

-- Removed Salvation must stay absent even with stale spellbook/API results
-- and saved opt-in or ignored preferences from 1.3.0.
do
    playerClass, knownIDs = "PALADIN", { [1038] = true, [25895] = true, [19740] = true }
    book = {
        { itemType = 1, spellID = 1038, name = "Salvation" },
        { itemType = 1, spellID = 25895, name = "Mass Salvation" },
        { itemType = 1, spellID = 19740, name = "Blessing of Might" },
    }
    GetTime = function() return 100 end
    IsResting, IsInGroup = function() return false end, function() return true end
    UnitExists = function() return true end
    UnitIsPlayer, UnitCanAssist = function() return true end, function() return true end
    UnitIsDeadOrGhost = function() return false end
    UnitIsUnit = function(a, b) return a == b end
    UnitGUID = function(unit) return "guid-" .. unit end
    for _, target in ipairs({ "Camelot", "Mainline" }) do
        for _, ignored in ipairs({ false, true }) do
            local db = { excludedBuffs = { [1038] = ignored, ["forever-salvation"] = ignored },
                excludedConsumables = {}, reminderPercent = { buff = 10,
                    buffBySpell = { [1038] = 50, ["forever-salvation"] = 25 } },
                buffDurations = { [1038] = 20, ["forever-salvation"] = 3600 },
                showTargetBuffs = true, showPartyBuffs = true, showPetBuffs = true,
                showPartyCoverage = true }
            local ns = load(target, db)
            ns.Inventory = {}
            assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
            local function noSalvation(entries, label)
                for _, entry in ipairs(entries) do
                    assert(entry.spellID ~= 1038 and entry.spellID ~= 25895, label)
                end
            end
            noSalvation(ns.KnownSelfBuffCandidates(), "removed spells absent from settings")
            noSalvation(ns.KnownSelfBuffs(), "removed spells absent from self buffs")
            equal(#ns.Actions:IgnoredEntries(), 0, "obsolete exclusions aren't restorable")
            auras = { player = { [1038] = { duration = 3600, expirationTime = 3700 } } }
            local entries = ns.Actions:Entries()
            noSalvation(entries, "removed spells create no actions or party notices")
            if target == "Camelot" then
                local might = byLabel(ns.KnownSelfBuffCandidates())["Blessing of Might"]
                assert(might, "Might remains configurable")
                equal(ns.Actions:Percent(might), 10, "obsolete thresholds don't affect Might")
                equal(ns.IsShortBuff(might), false, "obsolete duration doesn't affect Might")
                local offered = false
                for _, entry in ipairs(entries) do
                    if entry.spellID == 19740 and not entry.unit then offered = true end
                end
                equal(offered, true, "stale Salvation aura doesn't satisfy Might")
            end
            equal(db.excludedBuffs["forever-salvation"], ignored, "old named preference retained")
            equal(db.excludedBuffs[1038], ignored, "old numeric preference retained")
            equal(db.buffDurations["forever-salvation"], 3600, "old duration retained")
            equal(db.reminderPercent.buffBySpell["forever-salvation"], 25, "old threshold retained")
        end
    end
    book, auras = nil, {}
end

print("self-buff tests passed")

-- Retail poison families remember successful applications, independently per spec.
do
    playerClass, knownIDs, book, auras = "ROGUE", {}, nil, {}
    local spec = 1
    GetSpecialization = function() return spec end
    local db = { preferred = {}, excludedBuffs = {}, buffDurations = {},
        reminderPercent = { buff = 10, buffBySpell = {} }, ignoreBuffsInRestedAreas = false }
    local ns = load("Mainline", db)
    for _, entry in ipairs(ns.SELF_BUFFS.ROGUE) do knownIDs[entry.spellID] = true end
    ns.ResetSpellbook()
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    equal(#ns.KnownSelfBuffCandidates(), 7, "all learned Retail poisons are configurable")
    equal(#ns.KnownSelfBuffs(), 2, "one lethal and one non-lethal action")
    ns.Actions:FinishAttempt(8679)
    ns.Actions:FinishAttempt(381637)
    local offered = ns.KnownSelfBuffs()
    equal(offered[1].spellID, 8679, "last applied lethal poison offered")
    equal(offered[2].spellID, 381637, "last applied non-lethal poison offered")
    equal(offered[1].target, false, "poisons never offered to allies")
    spec = 2
    equal(ns.KnownSelfBuffs()[1].spellID, 2823, "another spec has its own choice")
    spec = 1
    local reloaded = load("Mainline", db)
    equal(reloaded.KnownSelfBuffs()[1].spellID, 8679, "choice survives reload")
    db.excludedBuffs[8679] = true
    equal(ns.KnownSelfBuffs()[1].spellID, 2823, "ignored preference falls back")
    db.excludedBuffs[8679] = nil
    knownIDs[8679] = nil
    ns.ResetSpellbook()
    equal(ns.KnownSelfBuffs()[1].spellID, 2823, "unlearned preference falls back")
    knownIDs[8679] = true
    ns.ResetSpellbook()
    auras = { player = { [315584] = { duration = 3600, expirationTime = 3600 } } }
    IsInGroup = function() return false end
    UnitExists = function(unit) return unit == "player" end
    GetTime = function() return 100 end
    equal(#ns.Actions:Entries(), 1, "active lethal poison suppresses lethal alternatives only")
    auras.player[315584].expirationTime = 110
    equal(#ns.Actions:Entries(), 2, "expiring poison prompts remembered replacement")
    db.preferred["1"] = false
    equal(#ns.KnownSelfBuffs(), 2, "invalid saved spec preference does not break grouping")
    ns.Actions:FinishAttempt(8679)
    ns.Actions:FinishAttempt(1459)
    equal(db.preferred["1"]["rogue-lethal"], 8679, "unrelated spells preserve preference")
end
print("poison self-buff tests passed")

-- Friendly pets must be actual pets; friendly NPCs cannot become buff targets.
for _, client in ipairs({ "Camelot", "Mainline" }) do
    playerClass, knownIDs, book, auras = "MAGE", { [1459] = true }, nil, {}
    SPELL_NAMES[1459] = "Arcane Intellect"
    local db = { excludedBuffs = {}, reminderPercent = { buff = 10 },
        showTargetBuffs = true, showPartyBuffs = true, showPetBuffs = true, showPartyCoverage = false }
    local ns = load(client, db)
    local secret = {}
    ns.Plain = function(value) if value ~= secret then return value end end
    ns.CONSUMABLE_ORDER = {}
    GetTime = function() return 100 end
    IsResting, IsInGroup = function() return false end, function() return true end
    local units = { player = "self", target = "npc", pet = "own-pet", partypet1 = "party-pet" }
    local players = { self = true, friend = true }
    local assist, dead, otherPet = true, false, false
    UnitExists = function(unit) return units[unit] ~= nil end
    UnitGUID = function(unit) return units[unit] end
    UnitIsPlayer = function(unit) return players[units[unit]] == true end
    UnitCanAssist = function(_, unit) return unit ~= "target" or assist end
    UnitIsDeadOrGhost = function(unit) return unit == "target" and dead end
    UnitIsUnit = function(a, b) return units[a] ~= nil and units[a] == units[b] end
    UnitName = function(unit) return units[unit] end
    UnitIsOtherPlayersPet = function() return otherPet end
    assert(loadfile("Features/Actions.lua"))("Buffsmith", ns)
    local function offered(unit, binding)
        for _, entry in ipairs(binding and ns.Actions:BindingEntries() or ns.Actions:Entries()) do
            if entry.unit == unit then return true end
        end
        return false
    end
    equal(offered("target"), false, client .. ": friendly NPC is not offered as a pet")
    equal(offered("target", true), false, client .. ": NPC never enters the buff keybinding")
    equal(offered("pet"), true, client .. ": own pet still receives a reminder")
    units.pet = nil
    equal(offered("partypet1"), true, client .. ": canonical party pet token receives a reminder")
    equal(offered("party1pet"), false, client .. ": obsolete party pet token is not used")

    units.target, units.partypet1 = "party-pet", "party-pet"
    UnitIsOtherPlayersPet = nil
    equal(offered("target"), true, client .. ": selected party pet is recognised without optional API")
    equal(offered("partypet1"), false, client .. ": selected party pet does not get a duplicate reminder")
    db.showTargetBuffs = false
    equal(offered("target"), false, client .. ": target setting disables selected-pet copy")
    equal(offered("partypet1"), true, client .. ": selected party pet still gets its own reminder when targets are disabled")
    units.target, units.pet = "own-pet", "own-pet"
    equal(offered("pet"), true, client .. ": selected own pet still gets its reminder when targets are disabled")
    units.target, units.party1 = "friend", "friend"
    equal(offered("party1"), true, client .. ": selected party player remains available when targets are disabled")
    units.party1 = nil
    db.showTargetBuffs = true
    units.target, units.pet = "own-pet", "own-pet"
    equal(offered("target"), true, client .. ": selected own pet is recognised")
    units.target = "stranger-pet"
    equal(offered("target"), false, client .. ": unidentified non-player fails closed without pet API")
    UnitIsOtherPlayersPet = function() return true end
    equal(offered("target"), true, client .. ": positively identified other player pet is eligible")
    assist = false
    equal(offered("target"), false, client .. ": hostile pet is not eligible")
    assist, dead = true, true
    equal(offered("target"), false, client .. ": dead pet is not eligible")
    dead = false
    UnitIsOtherPlayersPet = function() return secret end
    equal(offered("target"), false, client .. ": restricted pet classification is not proof")
    UnitIsOtherPlayersPet = function() error("restricted") end
    equal(offered("target"), false, client .. ": failed pet classification is not proof")
    units.target = "friend"
    equal(offered("target"), true, client .. ": friendly player reminders remain available")
    units.target = "own-pet"
    db.showPetBuffs = false
    equal(offered("target"), false, client .. ": pet option still controls targeted pets")
    equal(offered("pet"), false, client .. ": pet option controls own pet")
    equal(offered("partypet1"), false, client .. ": pet option controls party pets")
end
print("pet target tests passed")

-- Demon Skin grows into Demon Armor, so the best learned one is offered and
-- either one being active counts. The saved choice stays under 687.
do
    playerClass, book, knownIDs = "WARLOCK", nil, { [687] = true }
    local skin = load("Camelot").KnownSelfBuffs()[1]
    equal(skin.name, "Demon Skin", "a new warlock is offered Demon Skin")
    book = { { itemType = 1, spellID = 687 }, { itemType = 1, spellID = 706 }, { itemType = 1, spellID = 1086 } }
    knownIDs = {}
    local armor = load("Camelot").KnownSelfBuffs()
    equal(#armor, 1, "one armor is offered")
    equal(armor[1].name, "Demon Armor", "Demon Armor replaces Demon Skin once learned")
    equal(armor[1].castID, 1086, "the best learned rank is used")
    equal(armor[1].spellID, 687, "the saved choice keeps its key")
end

-- Forever's own IDs, with no help from the English name fallback.
do
    for id, class in pairs({ [403619] = "WARLOCK", [403215] = "WARRIOR", [408510] = "SHAMAN" }) do
        playerClass, book, knownIDs = class, nil, { [id] = true }
        local entries = load("Camelot").KnownSelfBuffs()
        equal(#entries, 1, class .. " is offered " .. SPELL_NAMES[id])
        equal(entries[1].castID, id, SPELL_NAMES[id] .. " resolves by ID")
    end
end

-- The group version of a buff counts as the buff, for the player, the party
-- reminders and thanks alike.
do
    local groupVersions = {
        DRUID = { [1126] = { 21849, 21850 } }, MAGE = { [1459] = { 23028 } },
        PRIEST = { [1243] = { 21562, 21564 }, [976] = { 27683 } },
        PALADIN = { [19740] = { 25782, 25916 }, [19742] = { 25894, 25918 }, [20217] = { 25898 } },
    }
    local function covers(entry, id)
        for _, auraID in ipairs(entry.auraIDs or {}) do if auraID == id then return true end end
        return false
    end
    for class, spells in pairs(groupVersions) do
        playerClass, book, knownIDs = class, nil, {}
        for base in pairs(spells) do knownIDs[base] = true end
        local ns, checked = load("Camelot"), 0
        for _, list in ipairs({ ns.KnownSelfBuffCandidates(), ns.PARTY_BUFFS[class] }) do
            for _, entry in ipairs(list) do
                for _, id in ipairs(spells[entry.spellID] or {}) do
                    equal(covers(entry, id), true, class .. " " .. entry.spellID .. " is covered by " .. id)
                    equal(covers(entry, entry.spellID), true, class .. " " .. entry.spellID .. " still counts itself")
                    checked = checked + 1
                end
            end
        end
        assert(checked > 0, class .. " group versions were checked")
    end
end
print("Forever spell list tests passed")
