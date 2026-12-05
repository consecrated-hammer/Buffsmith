local function eq(a, b, label) assert(a == b, label .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
-- Fixture IDs: reproduce the reported cooked foods without an item-ID allowlist.
local bag = { 9001, 9002, 9001 }
local items = { [9001] = "Coyote Steak", [9002] = "Crocolisk Steak" }
local usable = false
GetTime = function() return 100 end
C_Container = {
    GetContainerNumSlots = function(id) return id == 0 and #bag or 0 end,
    GetContainerItemID = function(_, slot) return bag[slot] end,
    GetContainerItemInfo = function() return { stackCount = 2 } end,
}
C_Item = {
    GetItemInfo = function(id) return items[id], "item:" .. id, 1, 1, 5, "Consumable", "Food & Drink", 20, "", 1 end,
    IsUsableItem = function() return usable end,
}
C_TooltipInfo = { GetItemByID = function() return { lines = {
    { leftText = "Use: Restores health. If you spend at least 10 seconds eating you will become well fed." },
} } end }
local ns = { db = { consumableAuras = {} }, Plain = function(v) return v end,
    IsSecret = function() return false end, IsCombatLocked = function() return false end }
assert(loadfile("Data/Consumables.lua"))("Buffsmith", ns)
assert(loadfile("Features/Inventory.lua"))("Buffsmith", ns)
ns.Inventory:Refresh()
eq(ns.Inventory:ReminderSummary("food"), "2 in your bags; currently unavailable.", "temporary use restrictions cannot mean no food owned")
eq(#ns.Inventory:OwnedChoices("food"), 2, "both cooked food types discovered")
eq(#ns.Inventory:Choices("food"), 0, "unavailable food excluded from cast choices")
eq(ns.Inventory:OwnedChoices("food")[1].count + ns.Inventory:OwnedChoices("food")[2].count, 6, "owned stacks counted across slots")
assert(ns.Inventory:ReminderFor(ns.Inventory:OwnedChoices("food")[1]):find("Currently unavailable", 1, true), "row explains unavailability")
usable = true
ns.Inventory:Refresh()
eq(#ns.Inventory:Choices("food"), 2, "foods become actionable after temporary restriction ends")
eq(#ns.Inventory:OwnedChoices("food"), 2, "ownership does not change on landing")
print("inventory ownership tests passed")

-- A restricted item must not erase useful learned timing for another owned item.
ns.db.consumableAuras[9001] = { duration = 1000 }
ns.Actions = { Percent = function() return 10 end, Refresh = function() end }
C_Item.IsUsableItem = function(id) return id == 9001 end
ns.Inventory:Refresh()
local summary = ns.Inventory:ReminderSummary("food")
assert(summary:find("Coyote Steak: 1m left", 1, true), "mixed availability retains learned timer")
assert(summary:find("1 currently unavailable", 1, true), "mixed availability appends unavailable count")
eq(#ns.Inventory:Choices("food"), 1, "restricted item remains excluded from cast choices")
assert(ns.Inventory.lastStatus:find("eligible: 1 food", 1, true), "diagnostics label usability counts explicitly")

-- A rod in the bags is not enough to use fishing extras.
bag, items = { 6529, 9003, 9004, 6256 }, {
    [6529] = "Shiny Bauble", [9003] = "Spare Lure", [9004] = "Ordinary Elixir", [6256] = "Fishing Pole",
}
local mainHand, fishingTool = 12345, nil
GetInventoryItemID = function(_, slot) return slot == 16 and mainHand or slot == 28 and fishingTool or nil end
GetInventorySlotInfo = function(slot) assert(slot == "FishingToolSlot"); return 28 end
C_Item.GetItemInfo = function(id)
    return items[id], "item:" .. id, 1, 1, 5, id == 6256 and "Weapon" or "Consumable", "Other", 20, "", 1
end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 2, id == 6256 and 20 or 7 end
C_Item.IsUsableItem = function() return true end
C_TooltipInfo.GetItemByID = function(id)
    local effect = id == 9003 and "Use: Increases your fishing skill for 10 minutes."
        or id == 9004 and "Use: Increases your strength for 10 minutes."
    return effect and { lines = { { leftText = effect } } }
end
ns.TARGET = "Camelot"
ns.Inventory:Refresh()
eq(#ns.Inventory:OwnedChoices("other"), 3, "lures stay available in settings")
eq(#ns.Inventory:Choices("other"), 1, "other consumables still offered without a rod")
eq(ns.Inventory:Choices("other")[1].itemID, 9004, "ordinary buff is the only eligible choice")
mainHand = 6256
ns.Inventory:Refresh()
eq(#ns.Inventory:Choices("other"), 3, "equipping a Forever rod offers known and tooltip-matched lures")
mainHand = 12345
ns.Inventory:RefreshUsability()
eq(#ns.Inventory:Choices("other"), 1, "usability refresh cannot restore lures after unequipping")
ns.TARGET = "Mainline"
fishingTool = 6256
ns.Inventory:Refresh()
eq(#ns.Inventory:Choices("other"), 3, "Retail fishing equipment works with an ordinary weapon equipped")
fishingTool = nil
ns.Inventory:Refresh()
eq(#ns.Inventory:Choices("other"), 1, "an empty Retail fishing tool slot hides lures")

-- Lures go on the rod: its slot is the target, and on Forever the rod's
-- temporary enchant says whether one is already on.
eq(ns.Inventory:FishingRodSlot(), nil, "no rod, no target")
fishingTool = 6256
eq(ns.Inventory:FishingRodSlot(), 28, "Retail lures target the fishing tool slot")
eq(ns.Inventory:LureStatus({ itemID = 6529 }), nil, "Retail can't read a lure on the tool, so it stays untracked")
fishingTool = nil
ns.TARGET = "Camelot"
mainHand = 6256
eq(ns.Inventory:FishingRodSlot(), 16, "Forever lures target the main hand rod")
local enchant, expires = false, 0
GetWeaponEnchantInfo = function() return enchant, expires end
eq(ns.Inventory:LureStatus({ itemID = 6529 }).state, "missing", "a bare rod needs a lure")
enchant, expires = true, 420000
local status = ns.Inventory:LureStatus({ itemID = 6529 })
eq(status.state, "active", "a lured rod is covered")
eq(status.remaining, 420, "with the lure's time left")
eq(ns.Inventory:LureStatus({ itemID = 9003 }), nil, "only known lures read the rod enchant")
assert(ns.Inventory:ReminderFor({ itemID = 6529 }):find("no lure", 1, true), "settings explain the lure reminder")
GetWeaponEnchantInfo = nil
mainHand = 12345
