local function equal(actual, expected, label)
    if actual ~= expected then error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual)) end
end

local ns = { RefreshAll = function() end }
BuffsmithDB = { palettePoint = "broken", categories = false, maxAlternatives = 99 }
assert(loadfile("Core/Config.lua"))("Buffsmith", ns)
ns.InitConfig()
equal(ns.db.maxAlternatives, 3, "alternatives are capped")
equal(type(ns.db.categories), "table", "categories are repaired")
equal(ns.db.palettePoint[1], "CENTER", "palette point is repaired")
equal(type(ns.db.excludedBuffs), "table", "buff exclusions are created")
BuffsmithDB = { excludedBuffs = { [465] = true, [7294] = false }, excludedConsumables = { [9187] = true } }
ns.InitConfig()
equal(ns.db.ignoredBuffs[465], true, "old excluded buff stays in Ignored")
equal(ns.db.ignoredBuffs[7294], nil, "explicitly enabled buff stays out of Ignored")
equal(ns.db.ignoredConsumables[9187], true, "old excluded item stays in Ignored")
ns.db.excludedBuffs[19740] = true
ns.db.excludedConsumables[13452] = true
ns.InitConfig()
equal(ns.db.ignoredBuffs[19740], nil, "new switched-off buff is not migrated on reload")
equal(ns.db.ignoredConsumables[13452], nil, "new switched-off item is not migrated on reload")
equal(ns.db.showTooltip, true, "bar tooltips default on")
equal(ns.db.tooltipSpellDescriptions, false, "spell descriptions default off like Salve")
BuffsmithDB = { showTooltip = false, tooltipSpellDescriptions = true }
ns.InitConfig()
equal(ns.db.showTooltip, false, "master tooltip preference persists")
equal(ns.db.tooltipSpellDescriptions, true, "spell description preference persists")
BuffsmithDB = { showTooltip = "bad", tooltipSpellDescriptions = {} }
ns.InitConfig()
equal(ns.db.showTooltip, true, "invalid tooltip preference repaired")
equal(ns.db.tooltipSpellDescriptions, false, "invalid description preference repaired")
BuffsmithDB = { tooltipItemEffects = "bad" }
ns.InitConfig()
equal(ns.db.tooltipItemEffects, true, "item effects default on and repair")
-- Settings-window position, startup message and minimap now live in
-- HammerCore's state and are tested there.
BuffsmithDB = { showStartupMessage = false, showMinimap = false, minimapAngle = 12 }
ns.InitConfig()
equal(ns.db.showStartupMessage, false, "legacy keys survive for HammerCore to adopt")
BuffsmithDB = { palettePoint = "broken", categories = false, maxAlternatives = 99 }
ns.InitConfig()
equal(ns.db.visibilityMode, "ALWAYS", "an unset visibility mode defaults to always")

BuffsmithDB = { flyoutVerticalDirection = "UP", flyoutHorizontalDirection = "LEFT" }
ns.InitConfig()
equal(ns.db.flyoutVerticalDirection, "AUTO", "an invalid vertical flyout direction is repaired")
equal(ns.db.flyoutHorizontalDirection, "AUTO", "an invalid horizontal flyout direction is repaired")

BuffsmithDB = { thanksDelay = 99 }
ns.InitConfig()
equal(ns.db.thanksDelay, 5, "thank-you delay is capped")
BuffsmithDB = { thanksDelay = "broken" }
ns.InitConfig()
equal(ns.db.thanksDelay, 1, "an invalid thank-you delay defaults to one second")
equal(ns.db.thanksEmote, "THANK", "the default emote is Thank")
equal(ns.db.thanksUnknownEmote, false, "untargeted emotes stay opt-in")
equal(ns.db.thanksSkipGroupMembers, false, "group thanks skip starts off")
BuffsmithDB = { thanksSkipGroupMembers = true, thanksUnknownEmote = true }
ns.InitConfig()
equal(ns.db.thanksSkipGroupMembers, true, "group skip preference persists")
equal(ns.db.thanksUnknownEmote, true, "group skip does not turn off unknown emotes")
BuffsmithDB = { thanksSkipGroupMembers = "bad" }
ns.InitConfig()
equal(ns.db.thanksSkipGroupMembers, false, "invalid group skip repaired")
BuffsmithDB = { thanksChannel = "EMOTE", thanksEmote = "RANDOM" }
ns.InitConfig()
equal(ns.db.thanksChannel, "EMOTE", "emote delivery persists")
equal(ns.db.thanksEmote, "RANDOM", "random emote selection persists")
BuffsmithDB = { thanksChannel = "EMOTE", thanksEmote = "RANDOM_FRIENDLY" }
ns.InitConfig()
equal(ns.db.thanksEmote, "RANDOM_FRIENDLY", "friendly random emote selection persists")
BuffsmithDB = { thanksChannel = "EMOTE", thanksEmote = "bad token" }
ns.InitConfig()
equal(ns.db.thanksEmote, "THANK", "invalid emote selection resets to Thank")

-- showPalette folded into the visibility mode, so a saved "off" has to land on
-- Never rather than silently switching the bar back on.
BuffsmithDB = { showPalette = false }
ns.InitConfig()
equal(ns.db.visibilityMode, "NEVER", "a hidden bar migrates to Never")
equal(ns.db.showPalette, nil, "the retired key is dropped")

BuffsmithDB = { showPalette = true, visibilityMode = "ALWAYS" }
ns.InitConfig()
equal(ns.db.visibilityMode, "ALWAYS", "a shown bar keeps its mode")
equal(ns.db.showPalette, nil, "the retired key is dropped when it was true")

-- A missing IsPlayerSpell global must not prevent the remaining compatible
-- spell probe from finding a castable self-buff.
local spellNS = { Plain = function(value) return value end }
C_SpellBook, C_Spell, IsPlayerSpell = nil, nil, nil
IsSpellKnown = function(spellID) return spellID == 1126 end
UnitClass = function() return "Druid", "DRUID" end
assert(loadfile("Data/SelfBuffs.lua"))("Buffsmith", spellNS)
local buffs = spellNS.KnownSelfBuffs()
equal(#buffs, 1, "legacy IsSpellKnown fallback is reached")
equal(buffs[1].spellID, 1126, "known self-buff is retained")

local secret = {}
issecretvalue = function(value) return value == secret end
local coreNS = { HammerCore = { Print = function() end } }
assert(loadfile("Core.lua"))("Buffsmith", coreNS)
equal(coreNS.Plain(secret), nil, "secret values are never returned as plain")
equal(coreNS.Plain("safe"), "safe", "plain values pass through")
for _, value in ipairs({ false, "bad", {}, { key = "F", action = "CAMERAZOOMOUT", set = 1 },
    { key = "MOUSEWHEELDOWN", action = "JUMP", set = 1 },
    { key = "MOUSEWHEELDOWN", action = "JUMP" } }) do
    BuffsmithDB = { bindingZooms = { account = value } }
    ns.InitConfig()
    equal(ns.db.bindingZooms.account, nil, "malformed saved camera binding is discarded")
end
BuffsmithDB = { bindingZooms = { account = { key = "CTRL-MOUSEWHEELUP", action = "CAMERAZOOMOUT", enabled = "yes" } } }
ns.InitConfig()
equal(ns.db.bindingZooms.account.enabled, false, "invalid saved camera preference defaults off")
equal(ns.db.bindingZooms.account.action, "CAMERAZOOMOUT", "reversed modified wheel action is retained")

print("config tests passed")

BuffsmithDB = {}
ns.InitConfig()
equal(ns.db.skipPvPWhileUnflagged, true, "PvP protection defaults on")
BuffsmithDB = { skipPvPWhileUnflagged = false }
ns.InitConfig()
equal(ns.db.skipPvPWhileUnflagged, false, "PvP protection opt-out persists")
BuffsmithDB = { matchBuffRank = "bad" }
ns.InitConfig()
equal(ns.db.matchBuffRank, true, "malformed rank matching repairs to on")
BuffsmithDB = { matchBuffRank = false }
ns.InitConfig()
equal(ns.db.matchBuffRank, false, "rank matching opt-out persists")
BuffsmithDB = { skipPvPWhileUnflagged = "bad" }
ns.InitConfig()
equal(ns.db.skipPvPWhileUnflagged, true, "malformed PvP preference repairs to safe default")

-- The off-screen opt-out must survive config initialization and reject bad types.
BuffsmithDB = { warnOffscreen = false }
ns.InitConfig()
assert(ns.db.warnOffscreen == false, "off-screen opt-out survives reload")
BuffsmithDB = { warnOffscreen = "false" }
ns.InitConfig()
assert(ns.db.warnOffscreen == true, "malformed off-screen preference defaults on")

BuffsmithDB = { excludedBuffs = { [28176] = true, [469] = false }, buffDurations = { [469] = 120 },
    preferred = { ["1"] = { ["warlock-armor"] = 28176 } } }
ns.InitConfig()
equal(BuffsmithDB.excludedBuffs[403619], true, "a Fel Armor choice moves to Forever's ID")
equal(BuffsmithDB.excludedBuffs[28176], nil, "the old Fel Armor ID is cleared")
equal(BuffsmithDB.excludedBuffs[403215], false, "an explicit on choice survives the move")
equal(BuffsmithDB.buffDurations[403215], 120, "a learned duration moves too")
equal(BuffsmithDB.preferred["1"]["warlock-armor"], 403619, "the preferred armor moves")
print("renamed spell choices test passed")
