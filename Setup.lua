local addonName, ns = ...
local HC = ns.HammerCore

-- Declares Buffsmith to HammerCore: commands, the shared verbs, the rail
-- preview, the minimap menu, status, diagnostics and About content.
-- Everything here is read lazily, after saved variables exist.

local anvilLines = {
    "The anvil gleams. Your buffs approve.",
    "A crisp ring echoes across Azeroth. Somewhere, a paladin nods.",
    "Polished. The forge now grants +1 confidence.",
    "The anvil reflects your face. It has seen worse gear choices.",
    "A tiny spark escapes. It is probably not a fire hazard.",
    "The anvil is immaculate. Your bags remain a separate matter.",
    "A blacksmith somewhere senses a disturbance in the profession window.",
    "Polished to raid-ready shine. The raid may still be less prepared.",
    "The hammer approves, with the restrained enthusiasm of a dwarf.",
    "Your buffs are now culturally significant.",
    "A murloc attempts to inspect the workmanship. It is removed from the premises.",
    "The anvil hums softly. This is normal. Probably.",
    "One polish closer to legendary. Two hundred and forty-seven closer to a mount drop.",
    "No durability was harmed in this ceremonial maintenance.",
    "The forge whispers: remember to eat something with a proper buff.",
    "Shiny enough to distract a rogue for almost half a second.",
    "A nearby mage requests an intellect scroll. The anvil declines to take sides.",
    "The anvil has been buffed. This is not technically useful, but it feels right.",
    "A goblin offers to sell you an anvil-polishing subscription. Declined.",
    "The sparkle is cosmetic. The sense of readiness is entirely real.",
    "Properly buffed. Professionally smug.",
    "No adventurer should leave home structurally unbuffed.",
    "Applying entirely reasonable amounts of magical preparation.",
    "Because \"I thought someone else had Fortitude\" is not a strategy.",
    "The forge is hot. Your buffs are not.",
    "Keeping heroes polished, provisioned, and mildly overprepared.",
    "Every great victory begins with someone checking the buffs.",
    "Buffs inspected. Flasks located. Standards maintained.",
    "Putting the \"prepared\" back into \"wildly overprepared\".",
    "A well-buffed adventurer is a slightly less embarrassing corpse.",
    "Forging stronger heroes, one tiny icon at a time.",
    "Someone has to notice you forgot your flask.",
    "Your equipment is enchanted. Your attitude is questionable. Your buffs are fine.",
    "No blessing left unapplied. No consumable left suspiciously unused.",
    "The difference between readiness and confidence is usually a food buff.",
    "Adventuring is dangerous enough without forgetting Mark of the Wild.",
    "Measure twice. Buff once. Check again anyway.",
    "The anvil does not judge. Buffsmith absolutely does.",
}

local function setHandle(shown)
    ns.db.showHandle = shown
    ns.Handle:Update()
    HC.Print("drag handle " .. (shown and "shown" or "hidden"))
end

local function toggleBar()
    ns.Set("visibilityMode", ns.db.visibilityMode == "NEVER" and "ALWAYS" or "NEVER")
    HC.Print("bar " .. (ns.db.visibilityMode == "NEVER" and "hidden" or "shown"))
end

local function bagSummary()
    local parts = {}
    for _, category in ipairs(ns.CONSUMABLE_ORDER) do
        parts[#parts + 1] = category .. " " .. #ns.Inventory:OwnedChoices(category)
    end
    return table.concat(parts, ", ")
end

local function scanBags()
    ns.Inventory:Refresh()
    HC.Print("bags scanned: " .. bagSummary())
end

-- Buffsmith's own items on the minimap right-click menu, under HammerCore's
-- settings entry. Re-read on every open so the ticks match.
local function minimapMenu()
    return {
        { text = "Show bar", checked = ns.db.visibilityMode ~= "NEVER", func = toggleBar },
        { text = "Show drag handle", checked = ns.db.showHandle and true or false,
            func = function() setHandle(not ns.db.showHandle) end },
        { text = "Rescan bags", func = scanBags },
    }
end

local function resetBarPosition()
    ns.db.palettePoint = { "TOPLEFT", "CENTER", 0, -120 }
    ns.db.paletteAnchorVersion = 1
    if ns.Palette.frame then
        ns.Palette.frame:ClearAllPoints()
        ns.Palette.frame:SetPoint("TOPLEFT", UIParent, "CENTER", 0, -120)
    end
    ns.Preview:ApplyPosition()
    if ns.Offscreen then ns.Offscreen.snoozedSignature=nil; ns.Offscreen:Hide(true) end
end

-- Highlights for HammerCore's What's new page, newest first. Every
-- CurseForge release gets an entry, fixes included (Kevin, 2026-11-09);
-- HammerCore's tools/whatsnew_check.py fails the release without one. A
-- `page` adds a link to that settings page.
local WHATS_NEW = {
    { version = "1.23.0", date = "2027-01-01", items = {
        { title = "Seal the deal", text = "Paladins can pick any seal they know for reminders, not just Righteousness. Swapping seals for Judgement won't prompt you.", client = "forever", kind = "new", page = "Buffs", tab = "Reminders" },
    } },
    { version = "1.22.0", date = "2026-12-31", items = {
        { title = "Buffed to a shine", text = "Buffsmith's settings come in twelve themes, from leafy Ivy to gnomish Cog. Pick one from Theme at the bottom of the window, or go Random for a new look every time. Your buff bar looks the same as ever.", kind = "new" },
        { title = "Home colours", text = "Your window starts in your race's own theme, such as Moonwell for night elves or Zephyr for Skyborne. Any theme you pick replaces it.", client = "forever", kind = "new" },
        { title = "Fashionably late for Winter Veil", text = "Settings dress up in snow until 2 January, then your own theme comes back by itself. Bah humbug? Turn off Seasonal themes on Visibility.", kind = "new", page = "Visibility" },
    } },
    { version = "1.21.1", date = "2026-12-29", items = {
        { title = "That cat's not thirsty", text = "Innervate no longer lights up for a druid in cat or bear form who has plenty of mana. The icon waits until they shift out.", kind = "fix", page = "Buffs", tab = "Innervate" },
    } },
    { version = "1.21.0", date = "2026-12-28", items = {
        { title = "Me, myself and Innervate", text = "Druids can keep it for themselves. Set Watch to Myself only and the icon follows your own mana, even when you're solo.", kind = "new", page = "Buffs", tab = "Innervate" },
        { title = "One elixir is plenty", text = "Elixirs, scrolls and flasks count as active however you used them: from your bags, an action bar or mid-fight.", kind = "improved" },
    } },
    { version = "1.20.0", date = "2026-12-26", items = {
        { title = "Pick on someone your own size", text = "Buffs for low-level players and pets now use the highest rank they can take, so your best Mark of the Wild no longer bounces off a level 12.", client = "forever", kind = "new", page = "Buffs", tab = "Targets" },
        { title = "Now you see it", text = "Innervate icons stay hidden until someone runs low on mana. Turn up Idle opacity to see them all the time. Hidden icons can still be clicked, so park them somewhere you don't.", kind = "improved", page = "Buffs", tab = "Innervate" },
        { title = "Soft launch", text = "Six new icon styles for the bar, its flyouts and Innervate. Soft has rounded corners and a gentle shadow, and is very hard to be cross at. Your Masque choice lives there now too.", kind = "new", page = "Appearance" },
    } },
    { version = "1.19.0", date = "2026-12-26", items = {
        { title = "Mana from heaven, or at least from a cat", text = "Druids: each party member who uses mana gets an Innervate icon that lights up when they run low, even mid-fight. Click it and it drops cat or bear form for you.", client = "forever", kind = "new", page = "Buffs", tab = "Innervate" },
        { title = "Mana from heaven, or at least from a cat", text = "Druids: turn on Offer Innervate and each healer in your party gets an icon that lights up when they run low on mana, even mid-fight.", client = "retail", kind = "new", page = "Buffs", tab = "Innervate" },
        { title = "Meet the family", text = "Everything else from the same forge, on one page. Point at a card to flip it over, click it for the CurseForge link.", kind = "new", page = "More addons" },
        { title = "Harder homework", text = "The lore quiz now has 2,320 questions, with new categories for holidays, mounts, pets, professions, dragons and more.", kind = "improved" },
        { title = "Tidier settings", text = "Section headers stand out more, and the mouse wheel no longer nudges a slider while you're scrolling past.", kind = "improved" },
    } },
    { version = "1.18.3", date = "2026-12-25", items = {
        { title = "Snacks without borders", text = "Food, flasks, scrolls, oils, poisons and fishing gear are now recognised in every language, not just English. Guten Appetit.", kind = "fix", page = "Consumables" },
        { title = "Everything in its place", text = "Phials now sit with flasks. Longer elixirs show under Other buffs, while drums and short combat potions stay off the bar.", client = "retail", kind = "fix", page = "Consumables" },
        { title = "Pick your poison", text = "Numbing and Atrophic Poison are recognised, and longer elixirs show under Other buffs.", client = "forever", kind = "fix", page = "Consumables" },
    } },
    { version = "1.18.2", date = "2026-12-25", items = {
        { title = "Prayers answered", text = "Prayer of Fortitude, Gift of the Wild and other group buffs now count as the buffs they are. No more nagging a priest who just did the whole group.", client = "forever", kind = "fix" },
        { title = "Demon Skin grew up", text = "Warlocks are offered Demon Armor once they learn it, and Fel Armor and Commanding Shout work in every language.", client = "forever", kind = "fix" },
    } },
    { version = "1.18.1", date = "2026-12-23", items = {
        { title = "Freshly stamped", text = "Buffsmith is ready for Retail 12.1.7, so WoW stops calling it out of date. If only food buffs lasted this long.", client = "retail", kind = "improved" },
    } },
    { version = "1.18.0", date = "2026-12-15", items = {
        { title = "Your bar, your outfit", text = "Buffsmith now supports Masque. With Masque enabled, turn on Use Masque skins, then pick a skin in /msq. The ready bar, its flyouts and the preview all match.", kind = "new", page = "Appearance" },
    } },
    { version = "1.17.2", date = "2026-12-06", items = {
        { title = "Bait and switch, minus the switch", text = "Lures go straight on your fishing rod from a click or the Next buff key. On Forever, a lured rod isn't offered another until it wears off.", kind = "improved" },
    } },
    { version = "1.17.1", date = "2026-11-29", items = {
        { title = "No rod, no bait", text = "Fishing lures and extras only show while you have a fishing rod equipped.", kind = "fix" },
    } },
    { version = "1.17.0", date = "2026-11-29", items = {
        { title = "Bear with me, I’m picking a blessing.", text = "Forever Paladins, pick a blessing for each Druid build and let Buffsmith check their talents. Open Assignments on the Druid row.", client = "forever", kind = "new", page = "Buffs", tab = "Paladin Blessings" },
        { title = "One aura, one aspect", text = "Choose your Paladin aura or Hunter aspect. Buffsmith will remind you to switch if you have a different one up.", kind = "improved", page = "Buffs", tab = "Reminders" },
        { title = "Save it for later", text = "Switched-off reminders stay in settings, ready when you want them back.", kind = "improved", page = "Buffs", tab = "Reminders" },
    } },
    { version = "1.16.0", date = "2026-11-28", items = {
        { title = "Hands off my snacks", text = "Turn on Click only beside any Consumables category to skip it with the Next buff key. Its items are still clickable on the bar.", page = "Consumables", kind = "new" },
    } },
    { version = "1.15.1", date = "2026-11-20", items = {
        { title = "Good manners, shuffled", text = "Pick Random Friendly under Thank You > Emote for a mix of Thank, Bow, Cheer, Applaud and Salute.", page = "Thank You", kind = "new" },
    } },
    { version = "1.15.0", date = "2026-11-19", items = {
        { title = "Carrot packed?", text = "Forever can remind you about missing Carrot on a Stick, Mithril Spurs or Riding Skill gloves when you mount. Turn on each check under Consumables > Travel reminders.", client = "forever", kind = "new", page = "Consumables" },
        { title = "Last day to gallop", text = "Turn on Gift of Galloping expiry to see a reminder during the last 24 hours of the buff.", client = "forever", kind = "new", page = "Consumables" },
    } },
    { version = "1.14.0", date = "2026-11-18", items = {
        { title = "A little blessing order", text = "Forever paladins can order learned blessings for themselves and each class, fill another paladin's gaps and keep their own active blessing. Righteous Fury has its own optional reminder.", kind = "new", page = "Buffs", tab = "Paladin Blessings" },
        { title = "Keep your coatings", text = "Forever rogues can choose a poison per hand and wait for missing stock or use a fallback without losing their choice. Existing weapon coatings stay put.", kind = "new", page = "Buffs" },
        { title = "Thorns with boundaries", text = "Forever druids can choose Mark and Thorns recipients separately, including assigned tanks for party Thorns. Shamans can choose a preferred shield while keeping their active one.", kind = "new", page = "Buffs" },
        { title = "A time and a place", text = "Choose When to show for each buff, tracking spell, category or consumable. Items can follow their category; custom locations and ready checks narrow the reminders. Existing availability is preserved.", kind = "new", page = "Consumables" },
        { title = "Your miner minds their own business", text = "Tracking choices are per character by default. Tick Shared beside a tracking type to use an account preference. A character with only one tracking type gets its reminder automatically, unless explicitly disabled.", kind = "improved", page = "Buffs", tab = "Tracking" },
        { title = "Keeping up with the guild", text = "A chat reminder flags newer stable releases seen in your party, raid or guild. Configure Update reminders on Visibility. Development and test builds stay quiet.", kind = "improved", page = "Visibility" },
    } },
    { version = "1.13.2", date = "2026-11-15", items = {
        { title = "A lift home", text = "A completely off-screen bar now offers Reset position, Not now or Don't show again. Restore warnings in Appearance.", page = "Appearance", kind = "improved" },
        { text = "“Why is this settings input box not inputtable?” Excellent question. You can now type values beside settings sliders.", kind = "improved" },
    } },
    { version = "1.13.1", date = "2026-11-14", items = {
        { title = "Stay in your seat", text = "The minimap icon has retired its disappearing act: collected buttons stay in their tray after combat, minimap resizing and settings refreshes.", kind = "fix", page = "Visibility" },
    } },
    { version = "1.13.0", date = "2026-11-13", items = {
        { title = "Find your settings", text = "Buffs has Reminders, Targets and Tracking tabs. Search now finds buff and item thresholds, ignored entries and the Next buff key.", kind = "improved", page = "Buffs", tab = "Reminders" },
        { title = "Preview docking", text = "Drag the settings preview near an edge to attach it, or away to let it float. Moving the sample keeps the real bar in place.", kind = "improved", page = "Visibility" },
        { title = "Less clutter", text = "Dependent controls hide until enabled. Resets stay within their page or tab, and Show food after standing still now lives on Consumables.", kind = "improved", page = "Consumables" },
    } },
    { version = "1.12.0", date = "2026-11-11", items = {
        { title = "Food effects", text = "Hover food, a flask or any other bag item on the bar to see what it gives you, like the Well Fed buff.",
            kind = "new", page = "Tooltips" },
    } },
    { version = "1.11.2", date = "2026-11-10", items = {
        { title = "Quieter bar", text = "No more \"Casting\" line under the bar when you mount or cast something.",
            kind = "fix" },
    } },
    { version = "1.11.1", date = "2026-11-10", items = {
        { title = "No ghost scrolls", text = "A scroll or other item you used earlier no longer flashes back on the bar when you change form or cast something else.",
            kind = "fix" },
    } },
    { version = "1.11.0", date = "2026-11-10", items = {
        { title = "Minimap menu", text = "Right-click the minimap button to show or hide the bar or drag handle, rescan bags or open settings. Prefer straight to settings? Change it on Visibility.",
            kind = "improved", page = "Visibility" },
        { title = "Settings search", text = "Type in the box at the top of settings to find any setting and jump straight to it.",
            kind = "new" },
    } },
    { version = "1.10.3", date = "2026-11-09", items = {
        { title = "Food after stopping", text = "Food waits until you've stood still for 5 seconds, so a quick pause mid-run doesn't flash it up. Change the wait on Consumables.",
            kind = "improved", page = "Consumables" },
    } },
    { version = "1.10.2", date = "2026-11-09", items = {
        { title = "No snacking on the run", text = "Food hides while you're moving, since moving cancels the meal and still eats the food.",
            kind = "fix" },
    } },
    { version = "1.10.1", date = "2026-11-09", items = {
        { title = "Bar stays put", text = "Move the bar on one character and it stays there on the rest, instead of drifting back to an old spot.",
            kind = "fix" },
    } },
    { version = "1.10.0", date = "2026-11-09", items = {
        { title = "A fresh coat of paint", text = "Settings got a new look: two columns, switches, icons on every heading, and this What's new page.",
            kind = "improved" },
        { title = "Key bindings", text = "The Buff trigger sits on the same tidy bindings page as other Consecrated Hammer addons.",
            kind = "improved", page = "Key Bindings" },
        { title = "Preview on screen", text = "Moved to a button at the top of Appearance, Buffs and Consumables.",
            kind = "improved", page = "Appearance" },
        { title = "Support links", text = "CurseForge, Discord and Buy me a coffee sit at the bottom of the settings window. Hide them on Visibility.",
            kind = "improved", page = "Visibility" },
        { title = "Meal progress", text = "While eating or drinking, the food slot becomes one quiet progress icon.",
            kind = "improved", page = "Consumables" },
        { title = "Read Leyline in a group", text = "The icon now fades in when you're low, even grouped. In a group it's a heads-up only: no click or key.",
            kind = "fix", page = "Buffs" },
        { title = "Cooldown icon", text = "A druid form change no longer brings back the last buff's cooldown icon.", kind = "fix" },
    } },
    -- History: written after the fact for releases from before What's new.
    { version = "1.9.0", date = "2026-11-08", history = true, items = {
        "Nameplates help find who buffed you, so more thank-yous reach the right player.",
        "Hunters get reminders for every aspect they know.",
        "Food comes back properly after a temporary use restriction.",
    } },
    { version = "1.8.0", date = "2026-11-07", history = true, items = {
        "Skip PvP-flagged players while you're unflagged, on by default.",
        "Cooldown sweeps on bar icons, and a status line while casting or eating.",
    } },
    { version = "1.7.0", date = "2026-11-07", history = true, items = {
        { text = "Read Leyline reminds you when health or mana runs low.", page = "Buffs" },
    } },
    { version = "1.6.0", date = "2026-11-06", history = true, items = {
        "A mouse-wheel Buff trigger can keep zooming the camera too.",
        "Reminders pause on flight paths.",
    } },
    { version = "1.0.0", date = "2026-09-27", history = true, items = {
        "Tracking reminders, and a Thank You emote when the caster is unknown.",
    } },
}

HC:Init({
    name = "Buffsmith",
    previewDock = true,
    command = "buffsmith",
    aliases = { "bs", "bsmith" },
    savedVariable = "BuffsmithDB",
    db = function() return ns.db end,
    icon = "Interface\\AddOns\\Buffsmith\\Textures\\BuffsmithLogo",
    legacy = {
        startupMessage = "showStartupMessage",
        minimap = "showMinimap",
        minimapAngle = "minimapAngle",
        settingsPoint = "settingsPoint",
    },
    hideInCombat = true,
    clientLabel = function() return ns.TARGET == "Camelot" and "WoW Forever" or "Retail" end,
    minimap = {
        icon = "Interface\\AddOns\\Buffsmith\\Textures\\BuffsmithMinimap",
        menu = minimapMenu,
    },
    onSettingsShown = function()
        ns.Innervate:SetPreview(true)
        if ns.RefreshSettings then ns.RefreshSettings() end
        if ns.Preview:IsShown() then ns.Preview:Show() end
    end,
    onSettingsHidden = function()
        ns.Preview:Hide()
        ns.Innervate:SetPreview(false)
    end,
    toggle = { help = "Show or hide the bar", run = toggleBar },
    lock = { help = "Hide the drag handle", run = function() setHandle(false) end },
    unlock = { help = "Show the drag handle", run = function() setHandle(true) end },
    resetPosition = resetBarPosition,
    status = function()
        return table.concat({
            "Bar: " .. ns.Visibility:Summary(),
            "Known self-buffs: " .. #ns.KnownSelfBuffs(),
            "Bags: " .. bagSummary(),
        }, "\n")
    end,
    diagnostics = function() return ns.Diagnostics:Report() end,
    -- Painted window themes; the player picks in the settings footer.
    skins = { default = "ivy" },
    whatsNew = WHATS_NEW,
    about = {
        note = "FROM THE FORGE",
        tips = anvilLines,
        action = "Polish the anvil",
    },
})

HC.Commands:Add({ name = "leyline", section = "Diagnostics", help = "Explain why Read Leyline is or isn't on the bar",
    run = function() ns.Actions:DebugRecovery() end })
HC.Commands:AddAction({ section = "Bar", usage = "Left-click an icon", help = "Use that buff or item" })
HC.Commands:AddAction({ section = "Bar", usage = "Right-click an icon", help = "Dismiss it until you change zones" })
HC.Commands:AddAction({ section = "Bar", usage = "Shift-right-click an icon", help = "Ignore it; restore on Ignored" })
HC.Commands:AddAction({ section = "Bar", usage = "Hover a consumable", help = "Show your other choices" })
HC.Commands:AddAction({ section = "Bar", usage = "Drag the handle", help = "Move the bar; right-click it for settings" })

HC.Commands:Add({ name = "preview", section = "Bar", help = "Show or hide the on-screen preview",
    run = function()
        ns.Preview:Toggle()
        if HC.Settings.RefreshHeaderAction then HC.Settings:RefreshHeaderAction() end
    end })
HC.Commands:Add({ name = "scan", section = "Bar", help = "Rescan your bags for consumables",
    run = scanBags })
