-- The client names the buff an item gives, so an elixir counts as active even
-- when Buffsmith never saw it applied: from the bags, an action bar or a fight.
local function eq(a, b, label) assert(a == b, label .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local helpful, delayed = {}, nil
GetTime = function() return 100 end
C_Timer = { After = function(_, fn) delayed = fn end }
C_UnitAuras = {
    GetAuraDataByIndex = function(_, index) return helpful[index] end,
    GetUnitAuraBySpellID = function(_, id)
        for _, aura in ipairs(helpful) do if aura.spellId == id then return aura end end
    end,
}
local useSpells = { [2458] = { "Health", 2378 }, [3825] = { "Health II", 3593 }, [4424] = { "Spirit", 8114 },
    [9001] = { "Food", 433 }, [1322] = { "Fishliver Oil", 7396 } }
C_Item = {
    GetItemCooldown = function() return 0, 0, 1 end,
    GetItemSpell = function(id) if useSpells[id] then return useSpells[id][1], useSpells[id][2] end end,
}
local ns = { TARGET = "Camelot", db = { consumableAuras = {}, excludedConsumables = {},
    categories = { other = true, scroll = true, food = true }, reminderPercent = { other = 10, scroll = 10, food = 10, buff = 10, item = {} } },
    Plain = function(v) return v end, IsSecret = function() return false end, IsCombatLocked = function() return false end }
for _, file in ipairs({ "Data/SelfBuffs.lua", "Data/PartyBuffs.lua", "Data/Consumables.lua", "Features/Inventory.lua", "Features/Actions.lua" }) do
    assert(loadfile(file))("Buffsmith", ns)
end
local function own(category, itemID, name)
    local item = { kind = "item", itemID = itemID, name = name, category = category, usable = true }
    ns.Inventory.items[category] = { item }
    ns.Inventory.ownedItems = { [category] = { item } }
    return item
end
local function aura(id, name, remaining, duration)
    return { spellId = id, name = name, duration = duration or 3600, expirationTime = 100 + remaining, icon = 1 }
end

local minor = own("other", 2458, "Elixir of Minor Fortitude")
eq(#ns.Actions:VisibleChoices("other"), 1, "the elixir is offered while its buff is missing")
helpful = { aura(2378, "Health", 3590) }
eq(#ns.Actions:VisibleChoices("other"), 0, "an hour-long elixir isn't asked for again")
helpful = { aura(2378, "Health", 300) }
eq(#ns.Actions:VisibleChoices("other"), 1, "it comes back when the buff is nearly out")
helpful = { aura(3593, "Health II", 3590) }
eq(#ns.Actions:VisibleChoices("other"), 1, "a different elixir's buff doesn't count")

-- Using it again while it's up is still a sighting, so the timer is learned.
helpful = { aura(2378, "Health", 300) }
ns.Inventory:BeginConsumableUse(minor)
helpful = { aura(1243, "Power Word: Fortitude", 1800, 1800), aura(2378, "Health", 3600) }
ns.Inventory:FinishConsumableUse(); delayed()
eq(ns.db.consumableAuras[2458] and ns.db.consumableAuras[2458].spellID, 2378, "its own buff is learned, not one that landed beside it")
eq(ns.db.consumableAuras[2458].duration, 3600, "with its real length")

own("scroll", 4424, "Scroll of Spirit III")
helpful = { aura(8114, "Spirit", 1790, 1800) }
eq(#ns.Actions:VisibleChoices("scroll"), 0, "scrolls work the same way")

-- A meal's use spell is the sitting-down part, never the buff.
local food = own("food", 9001, "Coyote Steak")
helpful = { aura(433, "Food", 18, 18) }
eq(ns.Inventory:LearnedAura(food), nil, "eating isn't being well fed")

-- Item data can arrive late, and some clients have no such call.
local spells = useSpells
useSpells = {}
local fortitude = own("other", 3825, "Elixir of Fortitude")
eq(ns.Inventory:LearnedAura(fortitude), nil, "nothing is guessed before the item loads")
useSpells = spells
eq(ns.Inventory:LearnedAura(fortitude).spellID, 3593, "and it's asked again once it has")
C_Item.GetItemSpell = nil
eq(#ns.Actions:VisibleChoices("other"), 1, "without the call the elixir is still offered")
print("item effect tests passed")
