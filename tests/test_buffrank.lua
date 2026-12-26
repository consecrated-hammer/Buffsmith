-- Buffs cast on low-level players and pets use the highest rank they can take.
local count = 0
local function eq(actual, expected, label)
    count = count + 1
    assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local class, known, levels, party, pets, auras = "DRUID", {}, {}, false, false, {}
local names = {}
local function name(label, ...) for _, id in ipairs({ ... }) do names[id] = label end end
name("Mark of the Wild", 1126, 5232, 6756, 5234, 8907, 9884, 9885)
name("Thorns", 467, 782, 1075, 8914, 9756, 9910)
name("Blessing of Might", 19740, 19834, 19835)
name("Blessing of Kings", 20217)
name("Shadow Protection", 976, 10957, 10958)

GetTime = function() return 100 end
UnitClass = function(unit) return "", unit == "player" and class or "WARRIOR" end
UnitGUID = function(unit) return "guid-" .. unit end
UnitName = function(unit) return unit end
UnitExists = function(unit)
    return unit == "player" or unit == "target" or (party and (unit == "party1" or unit == "party2")) or (pets and unit == "pet")
end
UnitIsUnit = function(a, b) return a == b end
UnitIsPlayer = function(unit) return unit ~= "pet" end
UnitCanAssist, UnitIsVisible, UnitIsConnected = function() return true end, function() return true end, function() return true end
UnitIsDeadOrGhost, UnitOnTaxi, IsResting = function() return false end, function() return false end, function() return false end
UnitLevel = function(unit) return levels[unit] end
IsInGroup = function() return party end
GetSpecialization = function() return 0 end
C_SpellBook = { IsSpellKnown = function(id) return known[id] == true end }
C_Spell = { GetSpellInfo = function(id) return names[id] and { name = names[id], iconID = id } end }
C_UnitAuras = {
    GetUnitAuraBySpellID = function(unit, id) return auras[unit] and auras[unit][id] end,
    GetAuraDataByIndex = function() return nil end,
}
RegisterStateDriver = function() end

local SECRET = {}
local function load(target)
    local ns = { TARGET = target, IsSecret = function(v) return v == SECRET end,
        Plain = function(v) if v ~= SECRET then return v end end,
        IsCombatLocked = function() return false end,
        db = { excludedBuffs = {}, preferred = {}, buffDurations = {}, matchBuffRank = true,
            reminderPercent = { buff = 10, buffBySpell = {} }, showTargetBuffs = true, showPartyBuffs = true, showPetBuffs = true } }
    for _, path in ipairs({ "Data/SelfBuffs.lua", "Features/Actions.lua", "Features/Blessings.lua" }) do
        assert(loadfile(path))("Buffsmith", ns)
    end
    return ns
end
local ns = load("Camelot")
local function learn(...)
    known = {}
    for _, id in ipairs({ ... }) do known[id] = true end
    ns.ResetSpellbook()
end
local function offer(unit, spellID)
    for _, entry in ipairs(ns.Actions:Entries()) do
        if (entry.unit or "player") == unit and entry.spellID == spellID then return entry end
    end
end
local function castOn(entry)
    local button = { attributes = {} }
    function button:SetAttribute(key, value) self.attributes[key] = value end
    ns.Actions:Configure(button, entry)
    return button.attributes.spell1
end

-- Every ladder is in spell level order and starts at the entry's own ID.
for _, entries in pairs(ns.SELF_BUFFS) do
    for _, entry in ipairs(entries) do
        eq(entry.target == true, entry.ranks ~= nil, entry.label .. " has ranks when it can be cast on others")
        for index, rank in ipairs(entry.ranks or {}) do
            if index == 1 then eq(rank[1], entry.spellID, entry.label .. " starts at rank 1")
            else eq(rank[2] > entry.ranks[index - 1][2], true, entry.label .. " ranks ascend") end
        end
    end
end

-- Kevin's report: Mark rank 5 (level 40) needs a level 30 recipient.
learn(1126, 5232, 6756, 5234, 8907)
for level, expected in pairs({ [1] = 5232, [9] = 5232, [10] = 6756, [19] = 6756, [20] = 5234, [29] = 5234 }) do
    levels.target = level
    local entry = offer("target", 1126)
    eq(entry.castID, expected, "level " .. level .. " rank")
    eq(castOn(entry), expected, "level " .. level .. " casts that exact rank")
end
levels.target = 29
eq(offer("target", 1126).lowerRank, 4, "the tooltip's rank number")
levels.target = 30
eq(castOn(offer("target", 1126)), "Mark of the Wild", "the best rank is still cast by name")
eq(offer("target", 1126).lowerRank, nil, "no lower-rank note at the best rank")
eq(castOn(offer("player", 1126)), "Mark of the Wild", "your own buff is never lowered")

-- Unreadable levels change nothing.
for label, value in pairs({ secret = SECRET, skull = -1, unknown = 0 }) do
    levels.target = value
    eq(castOn(offer("target", 1126)), "Mark of the Wild", label .. " level keeps the best rank")
end

-- Rank 4's ID is below rank 3's, so the best rank can't be the biggest ID.
learn(1126, 5232, 6756, 5234)
eq(offer("player", 1126).castID, 5234, "rank 4 beats rank 3")
levels.target = 15
eq(castOn(offer("target", 1126)), 6756, "a rank 4 druid lowers to rank 3")

-- A spellbook that lists only the best rank still has the ones below it.
learn(8907)
levels.target = 5
eq(castOn(offer("target", 1126)), 5232, "hidden lower ranks are still used")

-- Setting off.
ns.db.matchBuffRank = false
eq(castOn(offer("target", 1126)), "Mark of the Wild", "off always casts the best rank")
ns.db.matchBuffRank = true

-- Pets and party members each get their own rank.
party, pets = true, true
levels.party1, levels.party2, levels.pet = 12, 60, 3
eq(castOn(offer("party1", 1126)), 6756, "party member rank")
eq(castOn(offer("pet", 1126)), 5232, "pet rank")

-- Nobody is offered a buff with no rank low enough, and it doesn't block the
-- next party member.
class = "PRIEST"
learn(976, 10957)
levels.target, levels.party1, levels.party2 = 19, 19, 20
eq(offer("target", 976), nil, "too low for every rank")
eq(offer("party1", 976), nil, "too low party member skipped")
eq(castOn(offer("party2", 976)), 976, "next party member still offered")

-- A paladin falls through to a blessing the recipient can take.
class, party, pets = "PALADIN", false, false
ns.db.blessings = { orders = { WARRIOR = { 20217, 19740 } } }
learn(20217, 19740, 19834, 19835)
levels.target = 9
eq(offer("target", 20217), nil, "Kings needs level 10")
eq(castOn(offer("target", 19740)), 19834, "Might at a rank they can take")
levels.target = 10
eq(castOn(offer("target", 20217)), "Blessing of Kings", "Kings from level 10")

-- Retail has no ranks.
local retail = load("Mainline")
eq(retail.RankForUnit({ spellID = 1126, castID = 1126, ranks = { { 1126, 60 } } }, "target"), 1126, "Retail is untouched")

print("buff ranks: " .. count .. " assertions passed")
