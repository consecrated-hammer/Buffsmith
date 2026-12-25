-- Bag items are recognised by ID, so the bar fills up whatever the client's
-- language. The names, types and tooltips here are what a French or German
-- client reports.
local function equal(actual, expected, label)
    if actual ~= expected then error(label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2) end
end

local function run(target, wellFed, items, auras, options)
    options = options or {}
    local ids = {}
    for id in pairs(items) do ids[#ids + 1] = id end
    table.sort(ids)
    GetTime = function() return 100 end
    GetInventoryItemID = function(_, slot) return slot == 16 and options.rod or nil end
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and #ids or 0 end,
        GetContainerItemID = function(_, slot) return ids[slot] end,
        GetContainerItemInfo = function() return { stackCount = 1 } end,
    }
    C_Item = {
        GetItemInfo = function(id)
            local item = items[id]
            return item and item.name, nil, 1, 1, 1, options.typeName or "Verbrauchbar", item and item.type
        end,
        GetItemInfoInstant = function(id)
            local item = items[id]
            return id, "", "", "", 134400, item.class or 0, item.subclass or 8
        end,
        IsUsableItem = function() return true end,
    }
    C_Spell = { GetSpellName = function(id) return id == 19705 and wellFed or id == 131474 and "Angeln" or nil end }
    C_TooltipInfo = { GetItemByID = function(id) return { lines = { { leftText = items[id].tooltip or "" } } } end }
    C_UnitAuras = { GetAuraDataByIndex = function(_, index) return (auras or {})[index] end }
    local ns = { TARGET = target, Plain = function(value) return value end, IsSecret = function() return false end,
        IsCombatLocked = function() return false end, db = { categories = {}, preferred = {}, excludedConsumables = {},
            consumableAuras = {}, reminderPercent = { item = {} } } }
    for _, file in ipairs({ "Data/Consumables.lua", "Data/ConsumableItems_Retail.lua", "Data/ConsumableItems_Forever.lua",
        "Features/Inventory.lua" }) do
        assert(loadfile(file))("Buffsmith", ns)
    end
    ns.Inventory:Refresh()
    local where = {}
    for category, records in pairs(ns.Inventory.ownedItems) do
        for _, record in ipairs(records) do where[record.itemID] = record end
        for _, record in ipairs(records) do equal(record.category, category, "record category") end
    end
    return where, ns
end

local function category(where, id) return where[id] and where[id].category or nil end

-- Forever, listed items.
local forever = {
    [724] = { name = "Goretuskleberpastete", type = "Essen & Trinken", subclass = 5 },
    [4540] = { name = "Zähes Brot", type = "Essen & Trinken", subclass = 5, tooltip = "Benutzen: Stellt 61 Gesundheit wieder her." },
    [954] = { name = "Rolle der Stärke", type = "Rollen", subclass = 4 },
    [13510] = { name = "Fläschchen der Titanen", type = "Fläschchen", subclass = 3 },
    [13452] = { name = "Elixier des Mungos", type = "Elixiere", subclass = 2 },
    [20007] = { name = "Magierblutelixier", type = "Elixiere", subclass = 2 },
    [8827] = { name = "Trank des Wasserwandelns", type = "Elixiere", subclass = 2 },
    [2862] = { name = "Rauer Wetzstein", type = "Sonstiges" },
    [20749] = { name = "Hervorragendes Zauberöl", type = "Sonstiges" },
    [6947] = { name = "Sofort wirkendes Gift", type = "Sonstiges" },
    [217346] = { name = "Betäubendes Gift", type = "Sonstiges" },
    [118] = { name = "Schwacher Heiltrank", type = "Tränke", subclass = 1 },
    [13455] = { name = "Großer Steinschildtrank", type = "Tränke", subclass = 1 },
    [8956] = { name = "Feueröl", type = "Sonstiges" },
    [268880] = { name = "\"Geheimer\" Köder", type = "Sonstiges" },
}
local where, ns = run("Camelot", "Satt", forever)
equal(category(where, 724), "food", "buff food")
equal(category(where, 4540), nil, "plain bread stays off")
equal(category(where, 954), "scroll", "scroll")
equal(category(where, 13510), "flask", "flask")
equal(category(where, 13452), "other", "elixir")
equal(category(where, 20007), "other", "an elixir that regenerates mana")
equal(category(where, 8827), nil, "water walking isn't a buff to keep up")
equal(category(where, 2862), "weapon", "sharpening stone")
equal(category(where, 20749), "weapon", "wizard oil")
equal(where[20749].poison, nil, "oil isn't a poison")
equal(category(where, 6947), "weapon", "poison")
equal(where[6947].poison, true, "poison is marked as one")
equal(where[217346].poison, true, "so is one the English names never covered")
equal(ns.Inventory:IsPoisonItem(6947), true, "poison lookup by item")
equal(ns.Inventory:IsPoisonItem(20749), false, "oil lookup by item")
equal(category(where, 118), nil, "healing potion")
equal(category(where, 13455), nil, "a two minute potion is for combat")
equal(category(where, 8956), nil, "Oil of Immolation doesn't go on a weapon")
equal(where[268880].fishing, true, "bait is a fishing extra")
equal(where[268880].usable, false, "and waits for a rod")

-- Retail, listed items.
where, ns = run("Mainline", "Bien nourri", {
    [197793] = { name = "Ragoût copieux de Yusa", type = "Nourriture et boissons", subclass = 5 },
    [191326] = { name = "Fiole de préservation glaciale", type = "Flacons et fioles", subclass = 3 },
    [222504] = { name = "Pierre à aiguiser", type = "Autre" },
    [211880] = { name = "Potion de soins algarie", type = "Potions", subclass = 1 },
})
equal(category(where, 197793), "food", "Retail buff food")
equal(category(where, 191326), "flask", "phials share the flask slot")
equal(category(where, 222504), "weapon", "Retail whetstone")
equal(category(where, 211880), nil, "Retail healing potion")

-- Items newer than the list go by their class IDs and the client's own words.
where = run("Mainline", "Satt", {
    [9000001] = { name = "Neuer Eintopf", type = "Essen & Trinken", subclass = 5, tooltip = "Benutzen: Danach seid Ihr satt." },
    [9000002] = { name = "Neues Brot", type = "Essen & Trinken", subclass = 5, tooltip = "Benutzen: Stellt Gesundheit wieder her." },
    [9000003] = { name = "Neues Fläschchen", type = "Fläschchen", subclass = 3 },
    [9000004] = { name = "Neue Rolle", type = "Rollen", subclass = 4 },
    [9000005] = { name = "Neuer Trank", type = "Tränke", subclass = 1 },
    [9000006] = { name = "Neues Schwert", type = "Schwerter", class = 2, subclass = 7 },
})
equal(category(where, 9000001), "food", "new buff food")
equal(category(where, 9000002), nil, "new plain food")
equal(category(where, 9000003), "flask", "new flask")
equal(category(where, 9000004), "scroll", "new scroll")
equal(category(where, 9000005), nil, "new potion")
equal(category(where, 9000006), nil, "a weapon isn't a consumable")

-- English clients say "Potions", so a short potion used to slip through as a buff.
where = run("Mainline", "Well Fed", {
    [9000007] = { name = "New Potion", type = "Potions", subclass = 1, tooltip = "Use: Increases your armor for 2 min." },
    [9000008] = { name = "New Brew", type = "Other", subclass = 8, tooltip = "Use: Increases Stamina for 30 min." },
}, nil, { typeName = "Consumable" })
equal(category(where, 9000007), nil, "a new potion in English")
equal(category(where, 9000008), "other", "a new timed buff in English")

-- Auras already up.
local function aura(id, name, icon) return { spellId = id, name = name, icon = icon or 1, duration = 3600, expirationTime = 1900 } end
_, ns = run("Camelot", "Satt", {}, { aura(5, "Herzhaft satt") })
equal((ns.Inventory:CategoryStatus("food") or {}).state, "active", "a localised Well Fed counts as fed")
equal(ns.Inventory:CategoryStatus("flask"), nil, "and isn't a flask")
_, ns = run("Camelot", "Satt", {}, { aura(17626, "Fläschchen der Titanen") })
equal((ns.Inventory:CategoryStatus("flask") or {}).state, "active", "a flask is up in German")
equal(ns.Inventory:CategoryStatus("food"), nil, "a flask isn't food")

print("other language tests passed")
