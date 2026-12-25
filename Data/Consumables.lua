local addonName, ns = ...

ns.GALLOPING_AURA_ID = 1289654

-- Fishing lures can be listed as generic consumables, including on clients
-- where their tooltips don't use the English timed-buff wording.
ns.FISHING_LURES = {
    [6529] = true, -- Shiny Bauble
    [6530] = true, -- Nightcrawlers
    [6532] = true, -- Bright Baubles
    [6533] = true, -- Aquadynamic Fish Attractor
    [6811] = true, -- Aquadynamic Fish Lens
    [7307] = true, -- Flesh Eating Worm
}

-- Placement does not directly apply these effects. Use the actual camp aura
-- rather than learning an unrelated aura immediately after placing an object.
ns.CAMPING_ITEMS = {
    [279979] = { spellID = 1229741, filter = "HELPFUL", label = "Camp Benefits" }, -- Camp Chair
    [279978] = { spellID = 1229451, filter = "HARMFUL", label = "Boosted Rest" }, -- Camp Tent
}

-- Item ID -> category, or false for items kept off the bar. Filled in by
-- ConsumableItems_Retail.lua or ConsumableItems_Forever.lua.
ns.CONSUMABLE_ITEMS = {}

ns.CONSUMABLE_CATEGORIES = {
    food = {
        label = "Food", icon = 134062,
    },
    scroll = {
        label = "Scroll", icon = 134943,
    },
    flask = {
        label = "Flask", icon = 236884,
    },
    -- Elixirs, and drinks or other consumables whose "Use:" line gives a
    -- timed stat buff that isn't Well Fed (Keg of Thunderbrew, for one).
    other = {
        label = "Other buffs", icon = 134821,
    },
    weapon = {
        label = "Weapon enhancement", icon = 134712,
    },
}

-- The order categories appear on the bar, the trigger and the settings page.
ns.CONSUMABLE_ORDER = { "food", "scroll", "flask", "other", "weapon" }
