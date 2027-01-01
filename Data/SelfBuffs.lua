local addonName, ns = ...

-- Reviewed self-maintenance actions, shown when present in the player spellbook.
-- Entry fields:
--   spellID  stable logical identity for settings and exclusions (lowest rank).
--   ids      optional ascending rank family; the highest known member is the
--            resolved rank.  Defaults to { spellID }.
--   ranks    ascending { spell ID, spell level } pairs from Forever's game
--            data, for buffs cast on others.  Used as ids when ids is absent.
--   auraIDs  applied aura IDs; defaults to the rank family.  Ranked Forever
--            auras also match by the resolved spell name.  Group versions
--            (Prayer of Fortitude for Fortitude) have their own names, so
--            every rank of those is listed here.
--   group    mutually exclusive family: one active member satisfies the whole
--            group, and only the first known, non-excluded member is offered.
--   target   the effect is safe to cast on friendly players and pets.
--   short    lasts under a minute, so it is listed but off by default.  A
--            duration observed on the player replaces this flag.
ns.SELF_BUFFS = {
    DRUID = {
        { spellID = 1126, auraID = 1126,
            auraIDs = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 26990, 48469, 21849, 21850 },
            ranks = { { 1126, 1 }, { 5232, 10 }, { 6756, 20 }, { 5234, 30 }, { 8907, 40 }, { 9884, 50 }, { 9885, 60 } },
            label = "Mark of the Wild", target = true },
        { spellID = 467, auraID = 467,
            ranks = { { 467, 6 }, { 782, 14 }, { 1075, 24 }, { 8914, 34 }, { 9756, 44 }, { 9910, 54 } },
            label = "Thorns", target = true },
    },
    HUNTER = {
        { spellID = 13165, auraID = 13165, label = "Aspect of the Hawk", permanent = true, group = "hunter-aspect" },
        { spellID = 13163, auraID = 13163, label = "Aspect of the Monkey", permanent = true, group = "hunter-aspect" },
        { spellID = 13161, auraID = 13161, label = "Aspect of the Beast", permanent = true, group = "hunter-aspect" },
        { spellID = 5118, auraID = 5118, label = "Aspect of the Cheetah", permanent = true, group = "hunter-aspect" },
        { spellID = 13159, auraID = 13159, label = "Aspect of the Pack", permanent = true, group = "hunter-aspect" },
        { spellID = 20043, auraID = 20043, label = "Aspect of the Wild", permanent = true, group = "hunter-aspect" },
    },
    MAGE = {
        { spellID = 1459, auraID = 1459,
            auraIDs = { 1459, 1460, 1461, 10156, 10157, 23028 },
            ranks = { { 1459, 1 }, { 1460, 14 }, { 1461, 28 }, { 10156, 42 }, { 10157, 56 } },
            label = "Arcane Intellect", target = true },
        { spellID = 7302, auraID = 7302, label = "Ice Armor", permanent = true },
    },
    PALADIN = {
        -- A paladin keeps one aura of their own: any active aura satisfies the
        -- family, and turning one off offers the next known aura.
        { spellID = 465, auraID = 465, label = "Devotion Aura", permanent = true, group = "paladin-aura" },
        { spellID = 7294, auraID = 7294, label = "Retribution Aura", permanent = true, group = "paladin-aura" },
        { spellID = 19746, auraID = 19746, label = "Concentration Aura", permanent = true, group = "paladin-aura" },
        { spellID = 20218, auraID = 20218, label = "Sanctity Aura", permanent = true, group = "paladin-aura" },
        { spellID = 19876, auraID = 19876, label = "Shadow Resistance Aura", permanent = true, group = "paladin-aura" },
        { spellID = 19888, auraID = 19888, label = "Frost Resistance Aura", permanent = true, group = "paladin-aura" },
        { spellID = 19891, auraID = 19891, label = "Fire Resistance Aura", permanent = true, group = "paladin-aura" },
        -- One seal at a time, each lasting 30 seconds.  Rank IDs are from
        -- Forever's game data, in level order: Fury's first two ranks were
        -- added later and carry higher IDs than the rest.
        { spellID = 20154, ids = { 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293 }, auraID = 20154,
            label = "Seal of Righteousness", short = true, group = "paladin-seal" },
        { spellID = 21082, ids = { 21082, 20162, 20305, 20306, 20307, 20308 }, auraID = 21082,
            label = "Seal of the Crusader", short = true, group = "paladin-seal" },
        { spellID = 1311649, ids = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 }, auraID = 1311649,
            label = "Seal of Fury", short = true, group = "paladin-seal" },
        { spellID = 20375, ids = { 20375, 20915, 20918, 20919, 20920 }, auraID = 20375,
            label = "Seal of Command", short = true, group = "paladin-seal" },
        { spellID = 20164, auraID = 20164, label = "Seal of Justice", short = true, group = "paladin-seal" },
        { spellID = 20165, ids = { 20165, 20347, 20348, 20349 }, auraID = 20165,
            label = "Seal of Light", short = true, group = "paladin-seal" },
        { spellID = 20166, ids = { 20166, 20356, 20357 }, auraID = 20166,
            label = "Seal of Wisdom", short = true, group = "paladin-seal" },
        { spellID = 407798, auraID = 407798, label = "Seal of Martyrdom", short = true, group = "paladin-seal" },
        -- A paladin maintains one of their own blessings per target.  Rank
        -- IDs above rank 1 are unverified on Forever, so the spellbook name
        -- resolves the learned rank there instead of an assumed list.
        { spellID = 19740, auraID = 19740,
            auraIDs = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 },
            ranks = { { 19740, 4 }, { 19834, 12 }, { 19835, 22 }, { 19836, 32 }, { 19837, 42 }, { 19838, 52 }, { 25291, 60 } },
            label = "Blessing of Might", target = true, group = "paladin-blessing" },
        { spellID = 20217, auraID = 20217,
            auraIDs = { 20217, 25898 },
            ranks = { { 20217, 20 } },
            label = "Blessing of Kings", target = true, group = "paladin-blessing" },
        { spellID = 19742, auraID = 19742,
            auraIDs = { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 },
            ranks = { { 19742, 14 }, { 19850, 24 }, { 19852, 34 }, { 19853, 44 }, { 19854, 54 }, { 25290, 60 } },
            label = "Blessing of Wisdom", target = true, group = "paladin-blessing" },
        { spellID = 25780, auraID = 25780, label = "Righteous Fury", defaultOff = true },
    },
    PRIEST = {
        { spellID = 1243, auraID = 1243,
            auraIDs = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 },
            ranks = { { 1243, 1 }, { 1244, 12 }, { 1245, 24 }, { 2791, 36 }, { 10937, 48 }, { 10938, 60 } },
            label = "Power Word: Fortitude", target = true },
        { spellID = 588, auraID = 588, label = "Inner Fire" },
        { spellID = 976, auraID = 976,
            auraIDs = { 976, 10957, 10958, 27683 },
            ranks = { { 976, 30 }, { 10957, 42 }, { 10958, 56 } },
            label = "Shadow Protection", target = true },
    },
    SHAMAN = {
        { spellID = 324, auraID = 324, label = "Lightning Shield", group = "shaman-shield" },
        { spellID = 52127, ids = { 52127, 408510 }, auraID = 52127, label = "Water Shield", group = "shaman-shield" },
    },
    WARLOCK = {
        -- Demon Skin (687, 696) becomes Demon Armor at its third rank.
        { spellID = 687, ids = { 687, 696, 706, 1086, 11733, 11734, 11735 }, auraID = 687, label = "Demon Armor", permanent = true, group = "warlock-armor" },
        { spellID = 403619, auraID = 403619, label = "Fel Armor", permanent = true, group = "warlock-armor" },
    },
    WARRIOR = {
        { spellID = 6673, auraID = 6673, label = "Battle Shout" },
        { spellID = 403215, auraID = 403215, label = "Commanding Shout" },
    },
}

-- Families where only one member can be active (paladin auras and seals,
-- hunter aspects).  Settings show them as a
-- single choice: switching one member on switches the rest off, and
-- switching the chosen member off turns the family off without ignoring it.
ns.EXCLUSIVE_GROUPS = { ["paladin-aura"] = true, ["hunter-aspect"] = true, ["paladin-seal"] = true }

-- Recovery abilities are learned-spell gated, not inferred from race names.
ns.RECOVERY_SPELLS = {
    { spellID = 1259705, label = "Read Leyline", resourceRecovery = true },
}

local function known(spellID)
    -- The Mainline player spellbook is the preferred source for castable spells.
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local ok, result = pcall(C_SpellBook.IsSpellKnown, spellID, bank)
        if ok and ns.Plain(result) == true then return true, "spellbook" end
    end

    -- Legacy spell APIs support compatible clients.
    if type(IsPlayerSpell) == "function" then
        local ok, result = pcall(IsPlayerSpell, spellID)
        if ok and ns.Plain(result) == true then return true, "legacy player" end
    end
    if type(IsSpellKnown) == "function" then
        local ok, result = pcall(IsSpellKnown, spellID)
        if ok and ns.Plain(result) == true then return true, "legacy spell" end
    end
    return false, "not known"
end

local function spellInfo(spellID, fallbackName)
    local info
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, result = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and type(result) == "table" then info = result end
    end
    if info then
        return ns.Plain(info.name) or fallbackName, ns.Plain(info.iconID) or 134400
    end
    if GetSpellInfo then
        local ok, name, _, icon = pcall(GetSpellInfo, spellID)
        if ok and type(name) == "string" then return name, icon or 134400 end
    end
    return fallbackName, 134400
end

-- The Mainline-shaped spellbook enumerates learned spells with their exact
-- rank IDs.  It is cached until SPELLS_CHANGED because the bar resolves its
-- catalogue several times per refresh.
local spellbookCache, recoveryCache

function ns.ResetSpellbook()
    spellbookCache, recoveryCache = nil, nil
end

local function spellbook()
    if spellbookCache then return spellbookCache end
    local book = { byID = {}, byName = {}, offSpec = {}, available = false, count = 0 }
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo
        and C_SpellBook.GetSpellBookItemInfo and bank then
        local ok, lineCount = pcall(C_SpellBook.GetNumSpellBookSkillLines)
        lineCount = ok and tonumber(ns.Plain(lineCount)) or 0
        local spellType = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
        for lineIndex = 1, math.min(lineCount, 128) do
            local lineOK, line = pcall(C_SpellBook.GetSpellBookSkillLineInfo, lineIndex)
            local offset = lineOK and type(line) == "table" and tonumber(ns.Plain(line.itemIndexOffset))
            local count = lineOK and type(line) == "table" and tonumber(ns.Plain(line.numSpellBookItems))
            if offset and count then
                book.available = true
                for itemOffset = 1, math.min(count, 1024) do
                    local itemOK, item = pcall(C_SpellBook.GetSpellBookItemInfo, offset + itemOffset, bank)
                    local spellID = itemOK and type(item) == "table" and tonumber(ns.Plain(item.spellID))
                    local isSpell = spellID and (spellType == nil or item.itemType == spellType)
                    if isSpell and item.isOffSpec == true then
                        book.offSpec[spellID] = true
                    elseif isSpell then
                        book.byID[spellID] = true
                        book.count = book.count + 1
                        local name = ns.Plain(item.name) or spellInfo(spellID)
                        if type(name) == "string" and name ~= "" then
                            -- Keep the highest ID seen for a name: later ranks
                            -- carry larger IDs in every legacy rank family.
                            if not book.byName[name] or spellID > book.byName[name] then
                                book.byName[name] = spellID
                            end
                        end
                    end
                end
            end
        end
    end
    spellbookCache = book
    return book
end

function ns.SpellbookSummary()
    local book = spellbook()
    return book.available and (tostring(book.count) .. " spells enumerated") or "unavailable"
end

local function rankIDs(entry)
    if entry.ids then return entry.ids end
    if not entry.ranks then return { entry.spellID } end
    local ids = {}
    for index, rank in ipairs(entry.ranks) do ids[index] = rank[1] end
    return ids
end

local function rankIndex(entry, spellID)
    for index, rank in ipairs(entry.ranks or {}) do
        if rank[1] == spellID then return index end
    end
end

-- Whether one spell ID is a later rank than another.  IDs usually rise with
-- rank, but not always: Mark of the Wild rank 4 (5234) is below rank 3 (6756).
local function laterRank(entry, spellID, than)
    local a, b
    for index, id in ipairs(rankIDs(entry)) do
        if id == spellID then a = index end
        if id == than then b = index end
    end
    if a and b then return a > b end
    return spellID > than
end

-- A buff only lands when its spell level is within this many levels of the
-- recipient's; the client refuses it as "Target is too low level" otherwise.
local RANK_LEVEL_REACH = 10

-- The spell ID to cast on a unit: the highest learned rank they can take, and
-- its rank number when that is below the best one.  False means no rank is low
-- enough.  Anything unreadable or unlisted keeps the best rank.
function ns.RankForUnit(entry, unit)
    local best = entry.castID or entry.spellID
    if ns.TARGET ~= "Camelot" or not (ns.db and ns.db.matchBuffRank) then return best end
    if not unit or unit == "player" or type(UnitLevel) ~= "function" then return best end
    local top = rankIndex(entry, best)
    local level = top and ns.Plain(UnitLevel(unit))
    if type(level) ~= "number" or level <= 0 then return best end
    for index = top, 1, -1 do
        if entry.ranks[index][2] <= level + RANK_LEVEL_REACH then
            return entry.ranks[index][1], index < top and index or nil
        end
    end
    return false
end

-- Resolve the highest known rank.  The secure action still casts by name, so
-- the client picks its own rank; this ID keeps cast matching, range checks
-- and diagnostics honest.  The name fallback is limited to Forever, where
-- rank IDs are not yet verified.  Retail keeps its exact-ID gate so a renamed
-- or off-spec ability never arms a secure button.
local function resolve(entry, book)
    local found, source
    -- An off-spec item is never armed.  On Retail an enumerated spellbook is
    -- authoritative; Forever's can list only part of a legacy class book, so
    -- a legacy positive is merged there, as in Salve.
    local legacy = not book.available or ns.TARGET == "Camelot"
    for _, spellID in ipairs(rankIDs(entry)) do
        if book.byID[spellID] then
            found, source = spellID, "spellbook"
        elseif legacy and not book.offSpec[spellID] then
            local isKnown, how = known(spellID)
            if isKnown then found, source = spellID, how end
        end
    end
    if ns.TARGET == "Camelot" then
        -- A legacy spellbook can report rank 1 as known while the client
        -- casts a later rank; the named spellbook entry is that later rank.
        local name = spellInfo(entry.spellID, entry.label)
        local byName = book.byName[name] or book.byName[entry.label]
        if byName and (not found or laterRank(entry, byName, found)) then return byName, "spellbook name" end
    end
    if found then return found, source end
    return nil, "not known"
end

-- One spell outside the buff catalogue: the ID to cast, or nil if unlearned.
function ns.KnownSpellID(entry)
    return (resolve(entry, spellbook()))
end

ns.SpellNameAndIcon = spellInfo

local function auraList(entry, castID)
    local ids, seen = {}, {}
    local function add(id)
        if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    for _, id in ipairs(entry.auraIDs or {}) do add(id) end
    add(entry.auraID)
    for _, id in ipairs(rankIDs(entry)) do add(id) end
    add(castID)
    return ids
end

-- Anything under a minute is too short-lived to be worth a standing prompt.
ns.SHORT_BUFF_SECONDS = 60

function ns.IsShortBuff(entry)
    if entry.resourceRecovery then return false end
    local learned = ns.db and ns.db.buffDurations and ns.db.buffDurations[entry.spellID]
    if type(learned) == "number" and learned > 0 then return learned < ns.SHORT_BUFF_SECONDS end
    return entry.short == true
end

-- excludedBuffs holds the player's explicit choice: true is off, false is on.
-- With no choice recorded, a short buff or an entry marked defaultOff (such as
-- non-gathering tracking) is off, and anything else is on.
function ns.IsBuffExcluded(entry)
    if entry.tracking and ns.Tracking and ns.Tracking.IsExcluded then return ns.Tracking:IsExcluded(entry) end
    local choice = ns.db and ns.db.excludedBuffs and ns.db.excludedBuffs[entry.spellID]
    if choice ~= nil then return choice == true end
    return entry.defaultOff == true or ns.IsShortBuff(entry)
end

local excluded = ns.IsBuffExcluded

-- Every catalogue entry the player knows, one per spell.  The settings page
-- lists these so an excluded group member can be ticked back on.
function ns.KnownSelfBuffCandidates()
    local _, class = UnitClass("player")
    local book, entries = spellbook(), {}
    ns.lastSelfBuffClass = class or "unknown"
    ns.lastSelfBuffProbe = {}
    local candidates = {}
    for _, entry in ipairs(ns.SELF_BUFFS[class] or {}) do candidates[#candidates + 1] = entry end
    if ns.TARGET == "Camelot" then
        for _, entry in ipairs(ns.RECOVERY_SPELLS) do candidates[#candidates + 1] = entry end
    end
    for _, entry in ipairs(candidates) do
        local castID, source = resolve(entry, book)
        if castID then
            local name, icon = spellInfo(castID, entry.label)
            entries[#entries + 1] = {
                kind = "spell", spellID = entry.spellID, castID = castID,
                auraID = entry.auraID, auraIDs = auraList(entry, castID),
                ranks = entry.ranks,
                resourceRecovery = entry.resourceRecovery == true,
                permanent = entry.permanent == true,
                target = entry.target == true,
                group = entry.group, short = entry.short == true,
                defaultOff = entry.defaultOff == true,
                name = name, icon = icon,
            }
            if castID ~= entry.spellID then source = source .. " " .. castID end
        end
        ns.lastSelfBuffProbe[#ns.lastSelfBuffProbe + 1] = entry.label .. "=" .. source
    end
    return entries
end

function ns.KnownRecoveryEntry()
    if ns.TARGET ~= "Camelot" then return nil end
    if recoveryCache ~= nil then return recoveryCache or nil end
    for _, entry in ipairs(ns.RECOVERY_SPELLS) do
        local castID = resolve(entry, spellbook())
        if castID then
            recoveryCache = { kind = "spell", spellID = entry.spellID, castID = castID, resourceRecovery = true }
            return recoveryCache
        end
    end
    recoveryCache = false
end

function ns.KnowsResourceRecovery()
    return ns.KnownRecoveryEntry() ~= nil
end

-- The actions the bar offers.  A group collapses to its first known,
-- non-excluded member, carrying every known member so any one of them
-- satisfies the group on a unit.  Excluded ungrouped entries remain here;
-- Actions:IsSuppressed hides them at each call site.
function ns.KnownSelfBuffs()
    local entries, groups = {}, {}
    local spec = tostring(GetSpecialization and GetSpecialization() or 0)
    local preferred = ns.db and ns.db.preferred and ns.db.preferred[spec]
    preferred = type(preferred) == "table" and preferred or {}
    local groupOff = ns.db and ns.db.groupOff or {}
    for _, entry in ipairs(ns.KnownSelfBuffCandidates()) do
        if entry.group and groupOff[entry.group] then
            -- A switched-off family offers nothing.
        elseif not entry.group then
            entries[#entries + 1] = entry
        else
            local group = groups[entry.group]
            if not group then
                group = { members = {} }
                groups[entry.group] = group
                entries[#entries + 1] = group
            end
            group.members[#group.members + 1] = entry
            if not excluded(entry) and (not group.offered or preferred[entry.group] == entry.spellID) then
                group.offered = entry
            end
        end
    end
    for index = #entries, 1, -1 do
        local group = entries[index]
        if group.members then
            if group.offered then
                local offered = group.offered
                -- Seals are swapped on purpose (Crusader, Judgement, then
                -- another), so any active seal counts unless that's off.
                local keep = offered.group == "paladin-seal" and not (ns.db and ns.db.keepSeal == false)
                if not keep and ns.EXCLUSIVE_GROUPS[offered.group] and preferred[offered.group] == offered.spellID then
                    -- A chosen aura or aspect is the one wanted: another
                    -- member being active still prompts a switch.
                    offered.members = nil
                else
                    offered.members = group.members
                end
                entries[index] = group.offered
            else
                table.remove(entries, index)
            end
        end
    end
    return entries
end

-- The member an exclusive family offers, or nil while it is switched off.
function ns.SelectedInGroup(group)
    for _, entry in ipairs(ns.KnownSelfBuffs()) do
        if entry.group == group then return entry.spellID end
    end
end

-- Settings choice for an exclusive family member: on selects it and turns
-- the family on; off on the selected member turns the family off.
function ns.ToggleGroupMember(entry)
    local group = entry.group
    if ns.SelectedInGroup(group) == entry.spellID then
        ns.db.groupOff[group] = true
        return
    end
    ns.db.groupOff[group] = nil
    ns.db.excludedBuffs[entry.spellID] = false
    local spec = tostring(GetSpecialization and GetSpecialization() or 0)
    if type(ns.db.preferred[spec]) ~= "table" then ns.db.preferred[spec] = {} end
    ns.db.preferred[spec][group] = entry.spellID
end
