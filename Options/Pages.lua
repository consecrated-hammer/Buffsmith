local addonName, ns = ...
local HC = ns.HammerCore
local UI, T = HC.UI, HC.Theme

-- Buffsmith's own settings pages.  HammerCore adds the standard Visibility
-- controls, Theme, Commands, Troubleshooting and About.

-- ── Shared row for buffs, consumables and their categories ────────────────
-- Tick, optional icon, name, one-line detail and an optional reminder slider.
-- Clicking anywhere on the row toggles the tick.

local ROW_HEIGHT = 50
-- Items under a consumable category sit in from it, so they read as its group.
local CHILD_INDENT = 28

-- Section heading icons. Old icon paths, so Retail and Forever both have them.
local ICONS = {
    visibility = "Interface\\Icons\\Ability_EyeOfTheOwl",
    appearance = "Interface\\Icons\\INV_Misc_Gear_01",
    tooltips = "Interface\\Icons\\INV_Misc_Note_01",
    targets = "Interface\\Icons\\Spell_Holy_WordFortitude",
    detected = "Interface\\Icons\\Spell_Nature_Regeneration",
    tracking = "Interface\\Icons\\INV_Misc_Flower_02",
    consumables = "Interface\\Icons\\INV_Misc_Food_15",
    thanks = "Interface\\Icons\\INV_Letter_15",
    ignored = "Interface\\Icons\\INV_Misc_Bag_08",
}

-- The header button on pages that change how the bar looks.
local PREVIEW_ACTION = {
    text = function() return ns.Preview:IsShown() and "Hide preview" or "Show live preview" end,
    onClick = function() ns.Preview:Toggle() end,
    hint = "Show the bar with sample icons where it sits on screen, so you can see size and direction.",
}
-- Sections share the body search index and refresh list. Hidden sections
-- point search at the switch that enables them.
local function section(panel, parentRow, columns)
    local frame = CreateFrame("Frame", nil, panel)
    frame:SetSize(UI.CONTENT_WIDTH + UI.PAD * 2, 1)
    frame.hcColumns = columns or 2
    frame.hcHeaderOwner = panel.hcHeaderOwner or panel
    frame.hcRefresh, frame.hcRefreshAll = panel.hcRefresh, panel.hcRefreshAll
    frame.hcParentRow = parentRow
    return frame
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = copy(entry) end
    return result
end

local function resetKeys(keys)
    for _, key in ipairs(keys) do
        ns.db[key] = copy(ns.defaults[key])
    end
    ns.RefreshAll()
end

local function flow(panel)
    local entries = {}
    local function add(fill, visible, parentRow, columns)
        local frame = section(panel, parentRow, columns)
        local bottom, result = fill(frame, -4)
        entries[#entries + 1] = { frame = frame, height = -UI.Flush(frame, bottom) + 4, visible = visible }
        return result
    end
    UI.OnRefresh(panel, function()
        local y = -8
        for _, entry in ipairs(entries) do
            local shown = not entry.visible or entry.visible()
            entry.frame:SetShown(shown)
            if shown then
                entry.frame:ClearAllPoints()
                entry.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, y)
                entry.frame:SetHeight(entry.height)
                y = y - entry.height
            end
        end
        panel.hcSetBottom(y - 8)
    end)
    return add
end

local RULE_WIDTH = 160
local SLIDER_WIDTH = 80
local CONSUMABLE_SLIDER_WIDTH = 64
local CLICK_ONLY_WIDTH = 76
-- The When to show heading lines up with the selector's text, not its border.
local RULE_TEXT_INSET = 10
local CLICK_ONLY_HINT = "When this is on, the Next buff key skips this category. Click its bar icon or a flyout item to use it."
local function ruleX() return UI.CONTENT_WIDTH - RULE_WIDTH - 6 end
local function clickOnlyX() return ruleX() - CLICK_ONLY_WIDTH end
local function sliderX(consumables)
    return consumables and (clickOnlyX() - CONSUMABLE_SLIDER_WIDTH - 38) or (ruleX() - SLIDER_WIDTH - 46)
end

-- A single label explains the aligned duration sliders on each reminder list.
local function reminderHeading(panel, y, consumables)
    local start = sliderX(consumables)
    local heading = UI.FontString(panel, "GameFontHighlightSmall", "muted")
    heading:SetWidth((consumables and CONSUMABLE_SLIDER_WIDTH or SLIDER_WIDTH) + 28)
    heading:SetJustifyH("LEFT")
    if heading.SetWordWrap then heading:SetWordWrap(false) end
    heading:SetText("Remind below")
    local hint = UI.AttachTitleHint(panel, heading, "Reminder thresholds", consumables
        and "Category and item sliders use the percentage of the effect's duration that is left."
        or "Most sliders use remaining buff time. Permanent buffs have no slider; Read Leyline uses health or mana instead.")
    if consumables then
        local clickHeading = UI.FontString(panel, "GameFontHighlightSmall", "muted")
        clickHeading:SetPoint("TOPLEFT", heading, "TOPLEFT", clickOnlyX() - start, 0)
        clickHeading:SetWidth(CLICK_ONLY_WIDTH)
        clickHeading:SetJustifyH("CENTER")
        clickHeading:SetText("Click only")
        UI.AttachTitleHint(panel, clickHeading, "Click only", CLICK_ONLY_HINT)
    end
    local ruleHeading = UI.FontString(panel, "GameFontHighlightSmall", "muted")
    ruleHeading:SetPoint("TOPLEFT", heading, "TOPLEFT", ruleX() - start + RULE_TEXT_INSET, 0)
    ruleHeading:SetWidth(RULE_WIDTH - RULE_TEXT_INSET)
    ruleHeading:SetJustifyH("LEFT")
    ruleHeading:SetText("When to show")
    panel.reminderHeading = heading
    return function(visible, top)
        top = top or y
        heading:ClearAllPoints()
        heading:SetPoint("TOPLEFT", UI.PAD + start, top - 4)
        heading:SetShown(visible)
        hint:SetShown(visible)
        return top - 24
    end
end

-- An item with no toggle is a plain row: icon, name and When to show.
local function reminderRow(panel, y, item, consumables)
    local row = CreateFrame("Button", nil, panel, "BackdropTemplate")
    row:SetPoint("TOPLEFT", UI.PAD, y)
    row.indent = item.indent or 0
    row:SetSize(UI.CONTENT_WIDTH - row.indent, item.toggle and ROW_HEIGHT + (item.caveat and 12 or 0) or UI.CELL_H)
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()

    local tick
    if not item.toggle then
        -- Nothing to switch: the row only says when to show it.
    elseif T.IsClassic() then
        tick = UI.CheckButton(row)
        tick:SetPoint("LEFT", 12, 0)
    else
        -- Just the switch's track: the row's own name sits beside it.
        tick = UI.Switch(row)
        tick:SetSize(40 + UI.CELL_INSET, 20)
        tick:SetPoint("LEFT", 0, 0)
    end
    if tick then tick:EnableMouse(false) end
    local left = tick
    if item.icon then
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(28, 28)
        if tick then icon:SetPoint("LEFT", tick, "RIGHT", 10, 0)
        else icon:SetPoint("LEFT", UI.CELL_INSET, 0) end
        icon:SetTexture(item.icon)
        left = icon
    end
    local name = UI.FontString(row)
    if item.toggle then name:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, (item.icon and not item.caveat) and 0 or 6)
    elseif left then name:SetPoint("LEFT", left, "RIGHT", 10, 0)
    else name:SetPoint("LEFT", UI.CELL_INSET, 0) end
    local labelInset = consumables and (item.icon and 110 or 72) or 100
    local labelWidth = math.min(210, sliderX(consumables) - labelInset) - row.indent
    name:SetWidth(labelWidth)
    name:SetJustifyH("LEFT")
    if name.SetWordWrap then name:SetWordWrap(false) end
    name:SetText(item.label)
    local detail = UI.FontString(row, "GameFontHighlightSmall", "muted")
    detail:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    detail:SetWidth(labelWidth)
    detail:SetJustifyH("LEFT")
    if detail.SetWordWrap then detail:SetWordWrap(false) end
    local caveat
    if item.caveat then
        caveat = UI.FontString(row, "GameFontHighlightSmall", "muted")
        caveat:SetPoint("TOPLEFT", detail, "BOTTOMLEFT", 0, -3)
        caveat:SetJustifyH("LEFT")
        if caveat.SetWordWrap then caveat:SetWordWrap(false) end
        caveat:SetText(item.caveat)
    end

    local slider, percent
    if not item.permanent then
        slider = CreateFrame("Slider", nil, row)
        slider:SetOrientation("HORIZONTAL")
        slider:SetSize(consumables and CONSUMABLE_SLIDER_WIDTH or SLIDER_WIDTH, 16)
        -- Sliders line up down the page, indented row or not.
        slider:SetPoint("LEFT", sliderX(consumables) - row.indent, 0)
        slider:SetMinMaxValues(0, 50)
        slider:SetValueStep(1)
        slider:SetObeyStepOnDrag(true)
        local track = T.Fill(slider:CreateTexture(nil, "BACKGROUND"), "rail")
        track:SetPoint("LEFT", 4, 0)
        track:SetPoint("RIGHT", -4, 0)
        track:SetHeight(4)
        local thumb = T.Fill(slider:CreateTexture(nil, "OVERLAY"), "selected")
        thumb:SetSize(10, 10)
        if slider.SetThumbTexture then slider:SetThumbTexture(thumb) end
        percent = UI.FontString(row, "GameFontHighlightSmall", "muted")
        percent:SetPoint("LEFT", slider, "RIGHT", 6, 0)
        UI.AttachHint(slider, "Reminder", item.resourceRecovery
            and "Remind below this health or mana percentage, while the ability is ready."
            or "Remind when this share of the effect's duration is left.")
    end

    local clickOnly, category
    if consumables and item.when and item.when.kind == "category" then
        category = item.when.category
        clickOnly = T.IsClassic() and UI.CheckButton(row) or UI.Switch(row)
        if clickOnly.track then
            clickOnly:SetSize(48, 24)
            clickOnly.track:ClearAllPoints()
            clickOnly.track:SetPoint("CENTER")
            clickOnly.Text:Hide()
        end
        clickOnly:SetPoint("CENTER", row, "LEFT", clickOnlyX() + CLICK_ONLY_WIDTH / 2, 0)
        local label = "Click only: " .. item.label
        UI.AttachHint(clickOnly, label, CLICK_ONLY_HINT)
        clickOnly.hcParentRow = row
        UI.RegisterRow(panel, clickOnly, label)
        clickOnly:SetScript("OnClick", function()
            local enabled = ns.db.clickOnlyCategories[category] ~= true
            ns.db.clickOnlyCategories[category] = enabled or nil
            clickOnly:SetChecked(enabled)
            ns.RefreshAll()
        end)
    end

    local changing = false
    local function refresh()
        if not tick then return end
        tick:SetChecked(item.enabled())
        if clickOnly then clickOnly:SetChecked(ns.db.clickOnlyCategories[category] == true) end
        if caveat then caveat:SetShown(item.enabled()) end
        if item.detail then
            detail:SetText(item.detail)
        elseif item.permanent then
            detail:SetText("Permanent effect")
        else
            changing = true
            slider:SetValue(item.get())
            changing = false
            percent:SetText(tostring(item.get()) .. "%")
            detail:SetText(item.result())
        end
    end
    if slider then
        slider:SetScript("OnValueChanged", function(_, value)
            if changing then return end
            item.set(math.floor(value + 0.5))
            refresh()
            ns.RefreshAll()
        end)
    end
    row:SetScript("OnClick", function()
        if not item.toggle then return end
        item.toggle()
        refresh()
        ns.RefreshAll()
        if panel.hcRefreshAll then panel.hcRefreshAll() end
    end)
    UI.AttachHint(row, item.label, item.hint or "Enable or disable this reminder. Use the controls beside it to change renewal and display rules.")
    refresh()
    row.refresh = refresh
    UI.RegisterRow(panel, row, item.label)
    row.hcHint = item.hint or "Enable missing buff reminder threshold priority"
    if slider then
        slider.hcParentRow = row
        UI.RegisterRow(panel, slider, item.label .. " reminder threshold")
        slider.hcHint = item.resourceRecovery and "Health or mana percent" or "Remaining duration percent"
        UI.OnRefresh(panel, function() slider:SetShown(item.enabled()); percent:SetShown(item.enabled()) end)
    end
    UI.OnRefresh(panel, refresh)
    return row
end

-- Rows whose set changes while the page exists (ignoring, learning a spell,
-- looting an item).  One frame per key, re-anchored on every layout.
local function rowPool(panel, consumables)
    local pool = { frames = {} }
    function pool:Begin()
        for _, frame in pairs(self.frames) do
            frame:Hide(); frame.hcParentRow = nil
            if frame.rules then frame.rules:Hide() end
        end
        self.count = 0
    end
    function pool:Place(key, y, build)
        local frame = self.frames[key]
        if not frame then
            local definition = build()
            frame = reminderRow(panel, y, definition, consumables)
            frame.when = definition.when
            frame.whenLabel = definition.label
            self.frames[key] = frame
        end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UI.PAD + frame.indent, y)
        self.count = (self.count or 0) + 1
        T.Fill(frame.stripe, self.count % 2 == 1 and "stripe" or "content")
        frame.hcParentRow = self.parentRow
        local shown = not self.visible or self.visible()
        frame:SetShown(shown)
        frame.refresh()
        local ruleHeight = 0
        if frame.when and ns.DisplayRules then
            if not frame.rules then frame.rules = ns.DisplayRules:CreateControl(panel, frame.when, frame.whenLabel, frame, frame.indent) end
            frame.rules:ClearAllPoints(); frame.rules:SetPoint("TOPLEFT", frame.indent, y)
            frame.rules:SetShown(shown)
            ruleHeight = frame.rules:Layout()
        end
        return shown and (y - frame:GetHeight() - ruleHeight - 2) or y
    end
    return pool
end
ns.ReminderRows = rowPool -- also lists the blessings on Paladin Blessings

-- "View ignored (N)", shown only while something of this kind is ignored.
local function ignoredLink(panel)
    local button = UI.Link(panel, "", function() HC.Settings:Show("Ignored") end, "GameFontHighlight")
    return function(kind, y)
        local count = 0
        for _, entry in ipairs(ns.Actions:IgnoredEntries()) do
            if entry.kind == kind then count = count + 1 end
        end
        button:SetShown(count > 0)
        if count == 0 then return y end
        button:SetText("View ignored (" .. count .. ")")
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", UI.PAD + 2, y - 4)
        return y - 28
    end
end

-- ── Visibility: HammerCore's standard page plus the bar's own rules ───────

HC.spec.visibility = function(panel, y)
    _, y = UI.Header(panel, "Bar", y, ICONS.visibility)
    local function hasConditions()
        for _, condition in ipairs(ns.VISIBILITY_CONDITIONS) do
            if ns.db.visibility[condition.key] then return true end
        end
        return false
    end
    local function setMode(mode)
        ns.db.visibilityMode = mode
        ns.db.visibility = {}
        ns.db.legacyVisibility = nil
        ns.RefreshAll()
    end
    local items = {
        { label = "Always", radio = true,
          get = function() return ns.db.visibilityMode ~= "NEVER" and not hasConditions() end,
          set = function() setMode("ALWAYS") end },
        { label = "Never", radio = true,
          get = function() return ns.db.visibilityMode == "NEVER" end,
          set = function() setMode("NEVER") end },
        { label = "Or when any of these match", heading = true },
    }
    for _, condition in ipairs(ns.VISIBILITY_CONDITIONS) do
        local key = condition.key
        items[#items + 1] = {
            label = condition.label,
            get = function() return ns.db.visibilityMode ~= "NEVER" and ns.db.visibility[key] == true end,
            set = function(value)
                ns.db.visibilityMode = "ALWAYS"
                ns.db.legacyVisibility = nil
                ns.db.visibility[key] = value or nil
                ns.RefreshAll()
            end,
        }
    end
    _, y = UI.MultiSelect(panel, "Show the bar",
        "Choose Always or Never, or tick several rules; any matching rule shows the bar.",
        y, { items = items, summary = function() return ns.Visibility:Summary() end }, 300)
    _, y = UI.Check(panel, "Pause reminders in rested areas",
        "Hide buff and consumable reminders while resting in a city or inn.", y,
        function() return ns.db.ignoreBuffsInRestedAreas end,
        function(value) ns.Set("ignoreBuffsInRestedAreas", value) end)
    _, y = UI.PageReset(panel, y, function()
        ns.db.legacyVisibility = nil
        resetKeys({ "visibilityMode", "visibility", "ignoreBuffsInRestedAreas" })
    end, "Reset bar visibility")
    return y
end

-- ── Appearance ─────────────────────────────────────────────────────────────

HC.Settings:NewPage({ name = "Appearance", description = "Size, direction and the drag handle.",
    headerAction = PREVIEW_ACTION }, function(panel, y)
    _, y = UI.Header(panel, "Bar", y, ICONS.appearance)
    _, y = UI.Dropdown(panel, "Direction", nil, y, { "VERTICAL", "HORIZONTAL" }, { "Vertical", "Horizontal" },
        function() return ns.db.orientation end,
        function(value) ns.Set("orientation", value) end)
    local function flyoutKey()
        return ns.db.orientation == "HORIZONTAL" and "flyoutHorizontalDirection" or "flyoutVerticalDirection"
    end
    _, y = UI.Dropdown(panel, "Flyout direction",
        "Where a category's other choices open. Automatic picks the side with more room.", y,
        function()
            return ns.db.orientation == "HORIZONTAL" and { "AUTO", "UP", "DOWN" } or { "AUTO", "LEFT", "RIGHT" }
        end,
        function()
            return ns.db.orientation == "HORIZONTAL" and { "Automatic", "Above", "Below" }
                or { "Automatic", "Left", "Right" }
        end,
        function() return ns.db[flyoutKey()] end,
        function(value) ns.Set(flyoutKey(), value) end)
    _, y = UI.Slider(panel, "Icon size", nil, y, 24, 64, 2,
        function() return ns.db.iconSize end,
        function(value) ns.Set("iconSize", value) end,
        function(value) return value .. " px" end)
    _, y = UI.Slider(panel, "Flyout choices", "How many other choices a category's flyout shows.", y, 1, 3, 1,
        function() return ns.db.maxAlternatives end,
        function(value) ns.Set("maxAlternatives", value) end)
    _, y = UI.Dropdown(panel, "Icon style",
        "The shape and border of Buffsmith's icons, Innervate included. With Masque enabled, choose Masque here and pick a skin in /msq for the bar.", y,
        function() return (HC.Masque.OutlineChoices("Plain", true)) end,
        function() return select(2, HC.Masque.OutlineChoices("Plain", true)) end,
        function() return ns.db.iconStyle end,
        function(value)
            ns.Set("iconStyle", value)
            if ns.Innervate then ns.Innervate:Refresh() end
        end)
    _, y = UI.Check(panel, "Show drag handle",
        "Drag the grip above the bar to move it. Right-click it for the menu.", y,
        function() return ns.db.showHandle end,
        function(value)
            ns.db.showHandle = value
            ns.Handle:Update()
        end)
    _, y = UI.Check(panel, "Warn when bar is off-screen",
        "Offer to reset a fully off-screen bar when its grip is unreachable. Re-enable this after choosing Don't show again.", y,
        function() return ns.db.warnOffscreen end,
        function(value)
            ns.db.warnOffscreen = value
            if ns.Offscreen then
                if value then ns.Offscreen.snoozedSignature=nil; ns.Offscreen:Queue("warnings enabled")
                else ns.Offscreen:Hide(true) end
            end
        end)
    y = UI.Columns(panel, 1, y)
    _, y = UI.ActionButton(panel, y, "Re-centre bar", function() HC.Commands:Dispatch("reset position") end,
        "Put the bar back in its starting place.")
    _, y = UI.PageReset(panel, y, function()
        resetKeys({ "orientation", "flyoutVerticalDirection", "flyoutHorizontalDirection", "iconSize", "maxAlternatives", "iconStyle", "showHandle", "warnOffscreen" })
        if ns.Innervate then ns.Innervate:Refresh() end
        ns.Handle:Update()
        if ns.Offscreen then ns.Offscreen.snoozedSignature=nil; ns.Offscreen:Queue("appearance reset") end
    end, "Reset appearance")
    return y
end)

-- ── Tooltips ───────────────────────────────────────────────────────────────

HC.Settings:NewPage({ name = "Tooltips", description = "Who a buff is for, and what it does." }, function(panel, y)
    _, y = UI.Header(panel, "Bar tooltip", y, ICONS.tooltips)
    local master
    master, y = UI.Check(panel, "Show bar tooltips", "Show buff names, recipients and click instructions when hovering a bar icon.", y,
        function() return ns.db.showTooltip end,
        function(value) ns.Set("showTooltip", value) end)
    local itemEffects
    itemEffects, y = UI.Check(panel, "Show item effects", "Show what food, flasks and other bag items give you, such as the Well Fed buff.", y,
        function() return ns.db.tooltipItemEffects end,
        function(value) ns.Set("tooltipItemEffects", value) end)
    itemEffects.hcParentRow = master
    y = UI.Columns(panel, 1, y)
    local top = y
    local children = section(panel, master)
    local childY = -4
    _, childY = UI.Check(children, "Show spell descriptions", "Add Blizzard's static description for the offered spell. This can make the tooltip taller.", childY,
        function() return ns.db.tooltipSpellDescriptions end,
        function(value) ns.Set("tooltipSpellDescriptions", value) end)
    childY = UI.Flush(children, childY)
    local reset
    reset, y = UI.PageReset(panel, top, function()
        resetKeys({ "showTooltip", "tooltipSpellDescriptions", "tooltipItemEffects" })
    end, "Reset tooltips")
    UI.OnRefresh(panel, function()
        itemEffects:SetShown(ns.db.showTooltip)
        children:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, top)
        children:SetHeight(-childY + 4)
        children:SetShown(ns.db.showTooltip)
        reset:ClearAllPoints()
        local bottom = ns.db.showTooltip and (top + childY - 4) or top
        reset:SetPoint("TOPLEFT", UI.PAD, bottom - 10)
        panel.hcSetBottom(bottom - UI.CELL_H - 16)
    end)
    return y
end)

-- ── Buffs ──────────────────────────────────────────────────────────────────

local function buildTargets(panel, y)
    _, y = UI.Header(panel, "Who to buff", y, ICONS.targets)
    _, y = UI.Check(panel, "Your friendly target", "Show targetable buffs your selected friendly player is missing.", y,
        function() return ns.db.showTargetBuffs end, function(value) ns.Set("showTargetBuffs", value) end)
    _, y = UI.Check(panel, "Your party", "Show targetable buffs party members are missing.", y,
        function() return ns.db.showPartyBuffs end, function(value) ns.Set("showPartyBuffs", value) end)
    _, y = UI.Check(panel, "Pets", "Show targetable buffs for your pet and party pets.", y,
        function() return ns.db.showPetBuffs end, function(value) ns.Set("showPetBuffs", value) end)
    _, y = UI.Check(panel, "Skip PvP-flagged players", "While you're not flagged, don't offer buffs for flagged players or pets, so you don't flag yourself. Your own buffs still show.", y,
        function() return ns.db.skipPvPWhileUnflagged end, function(value) ns.Set("skipPvPWhileUnflagged", value) end)
    if ns.TARGET == "Camelot" then
        _, y = UI.Check(panel, "Match rank to their level", "Low-level players and pets can't take your highest ranks. This casts the best rank they can, and skips buffs with no rank low enough. Off always casts your highest.", y,
            function() return ns.db.matchBuffRank end, function(value) ns.Set("matchBuffRank", value) end)
    end
    _, y = UI.Check(panel, "Buffs others could cast", "Shows party buffs someone else's class brings and nobody has cast. Clicking one mentions it in chat. It never casts.", y,
        function() return ns.db.showPartyCoverage end, function(value) ns.Set("showPartyCoverage", value) end)
    _, y = UI.PageReset(panel, y, function()
        resetKeys({ "showTargetBuffs", "showPartyBuffs", "showPetBuffs", "skipPvPWhileUnflagged", "matchBuffRank", "showPartyCoverage" })
    end, "Reset targets")
    return y
end

local function buildReminders(panel, y)
    _, y = UI.Header(panel, "Your buffs", y, ICONS.detected)
    _, y = UI.Text(panel, "Buffsmith found these on this character. Short ones start switched off.", y)
    if ns.Blessings and ns.Blessings:Enabled() then
        _, y = UI.Check(panel, "Keep my active seal",
            "Any active seal counts, so swapping seals for Judgement doesn't prompt you. Turn this off to be reminded whenever the seal you picked below isn't the one you have up.", y,
            function() return ns.db.keepSeal ~= false end, function(value) ns.Set("keepSeal", value) end)
    end
    if ns.DisplayRules then _, y = ns.DisplayRules:RecommendedButton(panel, y) end
    local heading = reminderHeading(panel, y)
    local listTop, pool, link = y, rowPool(panel), ignoredLink(panel)
    local none = UI.FontString(panel, "GameFontHighlightSmall", "muted")
    none:SetText("No self-buffs found for your class and level yet.")
    local reset = UI.PageReset(panel, y, function()
        for _, entry in ipairs(ns.KnownSelfBuffCandidates()) do
            ns.db.excludedBuffs[entry.spellID] = nil
            ns.db.ignoredBuffs[entry.spellID] = nil
            ns.db.reminderPercent.buffBySpell[entry.spellID] = nil
            if ns.EXCLUSIVE_GROUPS[entry.group] then
                ns.db.groupOff[entry.group] = nil
                for _, saved in pairs(ns.db.preferred) do
                    if type(saved) == "table" then saved[entry.group] = nil end
                end
            end
        end
        ns.db.keepSeal = true
        ns.RefreshAll()
    end, "Reset reminders")
    local function layout()
        local sliders = false
        for _, entry in ipairs(ns.KnownSelfBuffCandidates()) do
            if (ns.db.ignoredBuffs or {})[entry.spellID] ~= true and not entry.permanent and not ns.IsBuffExcluded(entry) then
                sliders = true; break
            end
        end
        local y = link("spell", heading(sliders))
        pool:Begin()
        local shown = 0
        for _, buff in ipairs(ns.KnownSelfBuffCandidates()) do
            local entry = buff
            if (ns.db.ignoredBuffs or {})[entry.spellID] ~= true
                and not (ns.Blessings and ns.Blessings:Enabled() and (entry.group == "paladin-blessing" or entry.spellID == 25780)) then
                shown = shown + 1
                y = pool:Place(entry.spellID .. ":" .. entry.castID, y, function() return {
                    label = entry.name, when = entry,
                    icon = entry.icon, permanent = entry.permanent, resourceRecovery = entry.resourceRecovery,
                    caveat = entry.resourceRecovery and "In a group: shows only, no click or key" or nil,
                    enabled = function()
                        if ns.EXCLUSIVE_GROUPS[entry.group] then return ns.SelectedInGroup(entry.group) == entry.spellID end
                        return not ns.IsBuffExcluded(entry)
                    end,
                    toggle = function()
                        if ns.EXCLUSIVE_GROUPS[entry.group] then return ns.ToggleGroupMember(entry) end
                        ns.db.excludedBuffs[entry.spellID] = not ns.IsBuffExcluded(entry)
                    end,
                    get = function() return ns.Actions:Percent(entry) end,
                    set = function(value) ns.db.reminderPercent.buffBySpell[entry.spellID] = value end,
                    result = function() return ns.Actions:ReminderFor(entry) end,
                } end)
            end
        end
        none:ClearAllPoints()
        none:SetPoint("TOPLEFT", UI.PAD, y)
        none:SetShown(shown == 0)
        if shown == 0 then y = y - 24 end

        reset:ClearAllPoints()
        reset:SetPoint("TOPLEFT", UI.PAD, y - 10)
        y = y - 48
        panel.hcSetBottom(y)
        return y
    end
    UI.OnRefresh(panel, layout)
    return layout()
end

local function buildTracking(panel, y)
    local listTop, pool = y, rowPool(panel)
    -- Placed by layout() as the list changes, so it can't be a UI.Header;
    -- it copies that look.
    local trackingHeader = UI.FontString(panel, "GameFontNormalSmall", "section")
    trackingHeader:SetText("TRACKING")
    local trackingRule = panel:CreateTexture(nil, "ARTWORK")
    trackingRule:SetSize(18, 18)
    if trackingRule.SetTexCoord then trackingRule:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    trackingRule:SetTexture(ICONS.tracking)
    local trackingNote = UI.FontString(panel, "GameFontHighlightSmall", "muted")
    trackingNote:SetWidth(UI.CONTENT_WIDTH - 4)
    trackingNote:SetWordWrap(true)
    local reset = UI.PageReset(panel, y, function()
        ns.Tracking:Reset()
        ns.RefreshAll()
    end, "Reset character tracking")
    local function layout()
        local y = listTop
        pool:Begin()
        -- Tracking this character has, from the minimap's own list.
        local tracking = {}
        for _, entry in ipairs(ns.Tracking:Available()) do
            -- On Forever this is a picker, not the old independent set of
            -- ticks.  Retained pre-picker exclusions must not hide Minerals
            -- and make it impossible to choose it again.
            tracking[#tracking + 1] = entry
        end
        trackingRule:ClearAllPoints()
        trackingRule:SetPoint("TOPLEFT", UI.PAD + 2, y - 10 + 3)
        trackingHeader:ClearAllPoints()
        trackingHeader:SetPoint("LEFT", trackingRule, "RIGHT", 6, 0)
        if tracking[1] and tracking[1].icon then trackingRule:SetTexture(tracking[1].icon) end
        trackingHeader:SetShown(#tracking > 0)
        trackingRule:SetShown(#tracking > 0)
        trackingNote:ClearAllPoints()
        trackingNote:SetPoint("TOPLEFT", UI.PAD + 2, y - 34)
        trackingNote:SetText((ns.Tracking.Exclusive() and "WoW Forever tracks one at a time. " or "")
            .. "Shared saves that type for all characters; otherwise it is per character.")
        trackingNote:SetShown(#tracking > 0)
        if #tracking > 0 then
            y = y - 32 - (trackingNote:GetStringHeight() or 12) - 8
            for _, found in ipairs(tracking) do
                local entry = found
                y = pool:Place("tracking:" .. entry.spellID, y, function() return {
                    label = entry.name, icon = entry.icon, permanent = true, detail = "Tracking", when = entry,
                    enabled = function()
                        return ns.Tracking.Exclusive() and ns.Tracking:SelectedID() == entry.spellID
                            or not ns.Tracking.Exclusive() and not ns.IsBuffExcluded(entry)
                    end,
                    toggle = function()
                        if ns.Tracking.Exclusive() then
                            ns.Tracking:Select(entry.spellID)
                        else
                            ns.Tracking:SetEnabled(entry, ns.IsBuffExcluded(entry))
                        end
                    end,
                } end)
                local row = pool.frames["tracking:" .. entry.spellID]
                row.trackingEntry = entry
                if not row.shared then
                    local shared = UI.CheckButton(row)
                    shared:SetPoint("RIGHT", -64, 0)
                    shared.Text:SetText("Shared")
                    shared:SetScript("OnClick", function()
                        local current = row.trackingEntry
                        ns.Tracking:SetShared(current, not ns.Tracking:IsShared(current.spellID))
                        ns.RefreshAll()
                        panel.hcRefreshAll()
                    end)
                    UI.AttachHint(shared, "Share " .. entry.name,
                        "Share this tracking type’s preference across your characters. Off keeps separate character preferences. Existing account choices are used when sharing is enabled.")
                    UI.RegisterRow(panel, shared, "Share " .. entry.name .. " across characters")
                    row.shared = shared
                end
                row.shared:SetChecked(ns.Tracking:IsShared(entry.spellID))
            end
        end
        reset:ClearAllPoints()
        reset:SetPoint("TOPLEFT", UI.PAD, y - 10)
        y = y - 48
        panel.hcSetBottom(y)
        return y
    end
    UI.OnRefresh(panel, layout)
    return layout()
end

local buffTabs = {
    { name = "Reminders", build = buildReminders },
    { name = "Targets", columns = 2, build = buildTargets },
    { name = "Tracking", build = buildTracking },
}
if ns.Blessings and ns.Blessings:Enabled() then
    table.insert(buffTabs, 2, { name = "Paladin Blessings", build = function(panel, y) return ns.Blessings:BuildOptions(panel, y) end })
end

if ns.ClassBuffs then
    if ns.ClassBuffs:IsClass("ROGUE") then
        table.insert(buffTabs, 2, { name = "Poisons", build = function(panel, y) return ns.ClassBuffs:BuildPoisons(panel, y) end })
    elseif ns.ClassBuffs:IsClass("DRUID") then
        table.insert(buffTabs, 2, { name = "Druid Buffs", build = function(panel, y) return ns.ClassBuffs:BuildDruid(panel, y) end })
    elseif ns.ClassBuffs:IsClass("SHAMAN") then
        table.insert(buffTabs, 2, { name = "Shields", build = function(panel, y) return ns.ClassBuffs:BuildShield(panel, y) end })
    end
end

if ns.Innervate:IsDruid() then
    table.insert(buffTabs, 2, { name = "Innervate", columns = 2, build = function(panel, y) return ns.Innervate:BuildOptions(panel, y) end })
end

HC.Settings:NewPage({ name = "Buffs", description = "Choose reminders, recipients and tracking.",
    headerAction = PREVIEW_ACTION, columns = 1, tabs = buffTabs })


-- ── Consumables ────────────────────────────────────────────────────────────

local CATEGORIES = { { "food", "Food" }, { "scroll", "Scrolls" }, { "flask", "Flasks" }, { "other", "Other buffs" }, { "weapon", "Weapon enhancements" } }

HC.Settings:NewPage({ name = "Consumables", columns = 1, description = "Items appear while they are in your bags.",
    headerAction = PREVIEW_ACTION }, function(panel, y)
    _, y = UI.Slider(panel, "Show food after standing still",
        "Food hides while you move, since moving wastes it. Seconds to stand still before it comes back.",
        y, 0, 15, 1, function() return ns.db.foodStillSeconds end,
        function(value) ns.Set("foodStillSeconds", value) end,
        function(value) return value .. " s" end)
    if ns.DisplayRules then _, y = ns.DisplayRules:RecommendedButton(panel, y) end
    if ns.TARGET == "Camelot" then
        _, y = UI.Header(panel, "Travel reminders", y, ICONS.consumables)
        _, y = UI.Check(panel, "Carrot on a Stick", "While mounted, show a reminder if neither trinket slot has a Carrot on a Stick.", y,
            function() return ns.db.remindCarrot end, function(value) ns.Set("remindCarrot", value) end)
        _, y = UI.Check(panel, "Mithril Spurs", "While mounted, show a reminder if your equipped boots are missing Mithril Spurs.", y,
            function() return ns.db.remindMithrilSpurs end, function(value) ns.Set("remindMithrilSpurs", value) end)
        _, y = UI.Check(panel, "Riding Skill gloves", "While mounted, show a reminder if your equipped gloves are missing the Riding Skill enchant.", y,
            function() return ns.db.remindRidingGloves end, function(value) ns.Set("remindRidingGloves", value) end)
        _, y = UI.Check(panel, "Gift of Galloping expiry", "Show a reminder during the final 24 hours of the active mount-speed buff.", y,
            function() return ns.db.remindGalloping end, function(value) ns.Set("remindGalloping", value) end)
    end
    _, y = UI.Header(panel, "Categories and items", y, ICONS.consumables)
    local heading = reminderHeading(panel, y, true)
    local listTop, pool, link = y, rowPool(panel, true), ignoredLink(panel)
    local reset = UI.PageReset(panel, y, function()
        resetKeys({ "categories", "clickOnlyCategories", "foodStillSeconds", "remindCarrot", "remindMithrilSpurs",
            "remindRidingGloves", "remindGalloping" })
        for _, key in ipairs({ "food", "scroll", "flask", "other", "weapon" }) do
            ns.db.reminderPercent[key] = ns.defaults.reminderPercent[key]
        end
        -- Item choices and ignored items belong to the player, not this reset.
        ns.db.reminderPercent.item = {}
        ns.Inventory:Refresh()
    end, "Reset this page", "consumable reminders")
    local function layout()
        local sliders = false
        for _, category in ipairs(CATEGORIES) do
            if ns.db.categories[category[1]] then sliders = true; break end
        end
        local y = heading(sliders, link("item", listTop))
        pool:Begin()
        for _, category in ipairs(CATEGORIES) do
            local key, label = category[1], category[2]
            y = pool:Place("category:" .. key, y, function() return {
                label = label, when = { kind = "category", category = key },
                enabled = function() return ns.db.categories[key] end,
                toggle = function()
                    ns.db.categories[key] = not ns.db.categories[key]
                    ns.Inventory:Refresh()
                end,
                get = function() return ns.db.reminderPercent[key] end,
                set = function(value) ns.db.reminderPercent[key] = value end,
                result = function() return ns.Inventory:ReminderSummary(key) end,
            } end)
            local categoryRow = pool.frames["category:" .. key]
            pool.parentRow = categoryRow
            pool.visible = function() return ns.db.categories[key] end
            for _, item in ipairs(ns.Inventory:OwnedChoices(key)) do
                local entry = item
                if not (ns.db.ignoredConsumables or {})[entry.itemID] then
                    y = pool:Place("item:" .. entry.itemID, y, function() return {
                        label = entry.name, icon = entry.icon, indent = CHILD_INDENT, when = entry,
                        enabled = function() return not ns.db.excludedConsumables[entry.itemID] end,
                        toggle = function()
                            ns.db.excludedConsumables[entry.itemID] = (not ns.db.excludedConsumables[entry.itemID]) or nil
                        end,
                        get = function() return ns.Actions:Percent(entry) end,
                        set = function(value) ns.db.reminderPercent.item[entry.itemID] = value end,
                        result = function() return ns.Inventory:ReminderFor(entry) end,
                        } end)
                end
            end
            pool.parentRow, pool.visible = nil, nil
            if key == "weapon" and ns.ClassBuffs and ns.ClassBuffs:IsClass("ROGUE") then
                if not panel.poisonLink then
                    panel.poisonLink = UI.Link(panel, "Poison choices", function() HC.Settings:Show("Buffs", "Poisons") end)
                    UI.RegisterRow(panel, panel.poisonLink, "Poison choices")
                end
                panel.poisonLink:ClearAllPoints()
                panel.poisonLink:SetPoint("TOPLEFT", UI.PAD + CHILD_INDENT, y - 4)
                y = y - 26
            end
            y = y - 10
        end
        reset:ClearAllPoints()
        reset:SetPoint("TOPLEFT", UI.PAD, y - 10)
        y = y - 48
        panel.hcSetBottom(y)
        return y
    end
    UI.OnRefresh(panel, layout)
    return layout()
end)

-- ── Ignored ────────────────────────────────────────────────────────────────

HC.Settings:NewPage({ name = "Ignored", columns = 1, description = "Shift-right-click a bar icon to ignore it." }, function(panel, top)
    _, top = UI.Header(panel, "Ignored buffs and items", top, ICONS.ignored)
    local rows = {}
    local empty = UI.FontString(panel, "GameFontHighlightSmall", "muted")
    empty:SetPoint("TOPLEFT", UI.PAD, top)
    empty:SetText("Nothing ignored.")
    local function row(index)
        if rows[index] then return rows[index] end
        local frame = CreateFrame("Frame", nil, panel, "BackdropTemplate")
        frame:SetSize(UI.CONTENT_WIDTH, 40)
        frame.stripe = frame:CreateTexture(nil, "BACKGROUND")
        frame.stripe:SetAllPoints()
        frame.icon = frame:CreateTexture(nil, "ARTWORK")
        frame.icon:SetSize(28, 28)
        frame.icon:SetPoint("LEFT", 10, 0)
        frame.name = UI.FontString(frame)
        frame.name:SetPoint("LEFT", frame.icon, "RIGHT", 10, 0)
        frame.name:SetWidth(300)
        frame.name:SetJustifyH("LEFT")
        if frame.name.SetWordWrap then frame.name:SetWordWrap(false) end
        frame.kind = UI.FontString(frame, "GameFontHighlightSmall", "muted")
        frame.kind:SetPoint("RIGHT", -110, 0)
        frame.restore = UI.Button(frame, 90, 22)
        frame.restore:SetPoint("RIGHT", -8, 0)
        frame.restore:SetText("Restore")
        rows[index] = frame
        return frame
    end
    local function layout()
        local owner = panel.hcHeaderOwner or panel
        for _, frame in ipairs(rows) do
            if frame.searchLabel then owner.hcRows[frame.searchLabel] = nil end
        end
        local entries = ns.Actions:IgnoredEntries()
        local y = top
        for index, entry in ipairs(entries) do
            local frame = row(index)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UI.PAD, y)
            T.Fill(frame.stripe, index % 2 == 1 and "stripe" or "content")
            frame.icon:SetTexture(entry.icon)
            frame.searchLabel = "Restore " .. entry.name .. " (" .. entry.kind .. " " .. entry.id .. ")"
            UI.RegisterRow(panel, frame, frame.searchLabel)
            frame.hcHint = "Ignored excluded buff item restore"
            frame.name:SetText(entry.name)
            frame.kind:SetText(entry.kind == "spell" and "Buff" or "Item")
            frame.restore:SetScript("OnClick", function()
                ns.Actions:Restore(entry.kind, entry.id)
                ns.Inventory:Refresh()
                panel.hcRefreshAll()
                ns.RefreshAll()
            end)
            frame:Show()
            y = y - 42
        end
        for index = #entries + 1, #rows do rows[index]:Hide() end
        empty:SetShown(#entries == 0)
        if #entries == 0 then y = y - 24 end
        panel.hcSetBottom(y)
        return y
    end
    UI.OnRefresh(panel, layout)
    return layout()
end)

-- ── Key Bindings ───────────────────────────────────────────────────────────

-- HammerCore's shared page: one item, the Next buff key, plus the wheel-zoom
-- option once it's bound to a mouse wheel that used to zoom the camera.
local TRIGGER = {
    id = "trigger", name = "Next buff key", icon = "Interface\\AddOns\\Buffsmith\\Textures\\BuffsmithLogo",
    detail = "Uses the next icon on the bar.",
}
local BINDABLE = { TRIGGER }
if ns.Innervate:IsDruid() then
    BINDABLE[2] = { id = "innervate", name = "Innervate", icon = ns.Innervate.ICON, command = ns.Innervate.COMMAND,
        detail = "Casts on the player you put first under Buffs > Innervate. Works in combat." }
end

HC.Settings:NewPage({ name = "Key Bindings", columns = 1, description = "One key for your next missing buff." }, function(panel, y)
    local function key(item)
        local command = item.command or ns.Bindings:Command(item.id)
        return GetBindingKey and GetBindingKey(command) or nil
    end
    y = HC.Bindings.Page(panel, y, {
        inputs = { keys = true, mouse = true, wheel = true },
        empty = #BINDABLE > 1 and "Nothing bound yet. Pick one on the right."
            or "Not bound yet. Pick the Next buff key on the right.",
        poolHint = "Click it, then press a key, mouse button or wheel.",
        pool = function() return { { title = "Buffsmith", items = BINDABLE } } end,
        bound = function()
            local bound = {}
            for _, item in ipairs(BINDABLE) do
                local current = key(item)
                if current then
                    bound[#bound + 1] = { id = item.id, name = item.name, icon = item.icon, command = item.command, key = current }
                end
            end
            return bound
        end,
        bind = function(item, pressed)
            if item.command then
                local ok, message, conflict = HC.Bindings.BindCommand(item.command, pressed)
                return ok, message, conflict and function()
                    return HC.Bindings.BindCommand(item.command, pressed, true)
                end or nil
            end
            local ok, result = ns.Bindings:Set("trigger", pressed)
            if not ok then return false, result end
            HC.Print("Next buff key bound to " .. HC.Bindings.Label(result) .. ".")
            return true
        end,
        unbind = function(id)
            for _, item in ipairs(BINDABLE) do
                if item.id == id and item.command then
                    local ok, message = HC.Bindings.ClearCommand(item.command)
                    if not ok and message then HC.Print(message) end
                    return
                end
            end
            local ok, message = ns.Bindings:Clear("trigger")
            if not ok and message then HC.Print(message) end
        end,
    })
    local owner = panel.hcHeaderOwner or panel
    local available = owner.hcRows and owner.hcRows.Available
    if available then available.hcHint = "Next buff key mouse wheel binding" end
    local zoomRow
    zoomRow, y = UI.Check(panel, "Also zoom in/out",
        "Keep this wheel key's previous camera action as well as triggering Buffsmith. Clearing the binding restores camera zoom.", y,
        function() local zoom = ns.Bindings:WheelZoom(); return zoom and zoom.enabled end,
        function(value)
            local ok, message = ns.Bindings:SetWheelZoom(value)
            if not ok then HC.Print(message) end
        end)
    -- As wide as the Active bindings pane above it, not the whole page.
    local zoomWidth = math.floor(UI.CONTENT_WIDTH * 0.42)
    zoomRow.hcParentRow = available
    zoomRow:SetWidth(zoomWidth)
    if zoomRow.hcStripe then zoomRow.hcStripe:SetWidth(zoomWidth) end
    UI.OnRefresh(panel, function()
        local zoom = ns.Bindings:WheelZoom()
        -- The bound list grows once the trigger is bound: stay below it.
        local bottom = panel.hcBindingsLayout()
        zoomRow:ClearAllPoints()
        zoomRow:SetPoint("TOPLEFT", UI.PAD, bottom)
        if zoom and panel.hcSetBottom then panel.hcSetBottom(bottom - UI.CELL_H - 4) end
        zoomRow:SetShown(zoom ~= nil)
        zoomRow.hcCheckbox.Text:SetText(zoom and (zoom.action == "CAMERAZOOMIN" and "Also zoom in" or "Also zoom out") or "Also zoom in/out")
    end)
    return y
end)

-- ── Thank You ──────────────────────────────────────────────────────────────

local CHANNELS = { values = { "WHISPER", "SAY", "PARTY", "EMOTE" }, labels = { "Whisper", "Say chat", "Party chat", "Emote" } }

HC.Settings:NewPage({ name = "Thank You", description = "Optional replies when someone buffs you." }, function(panel)
    local add = flow(panel)
    local master = add(function(frame, y)
        local row
        row, y = UI.Check(frame, "Thank players for buffs",
            "Off by default. Caster details can be unavailable, especially on WoW Forever. Existing buffs never trigger thanks.", y,
            function() return ns.db.thanksEnabled end, function(value) ns.Thanks:SetEnabled(value) end)
        return y, row
    end)
    local function enabled() return ns.db.thanksEnabled end
    local channel = add(function(frame, y)
        _, y = UI.Header(frame, "Delivery", y, ICONS.thanks)
        local row
        row, y = UI.Dropdown(frame, "Send thanks as", "Choose a private reply, chat message or emote.", y, CHANNELS.values, CHANNELS.labels,
            function() return ns.db.thanksChannel end, function(value) ns.db.thanksChannel = value end)
        _, y = UI.Check(frame, "Skip party and raid members",
            "Skip identified group casters. Unknown-caster emotes follow their own setting.", y,
            function() return ns.db.thanksSkipGroupMembers end, function(value) ns.db.thanksSkipGroupMembers = value end)
        _, y = UI.Slider(frame, "Thank-you delay", "Wait before sending. Turning Thank You off cancels pending replies.", y, 1, 5, 1,
            function() return ns.db.thanksDelay end, function(value) ns.db.thanksDelay = value end,
            function(value) return value .. " s" end)
        return y, row
    end, enabled, master)
    add(function(frame, y)
        local row
        row, y = UI.SearchPicker(frame, "Emote", "Pick one emote, use Random Friendly for a mix of positive emotes, or use Random for any emote.", y, {
            width = 220,
            items = function()
                local items = {}
                for _, choice in ipairs(ns.Thanks:EmoteChoices()) do
                    items[#items + 1] = { value = choice.token, label = choice.label }
                end
                return items
            end,
            get = function() return ns.db.thanksEmote end,
            set = function(token) ns.db.thanksEmote = token end,
        })
        if ns.TARGET == "Camelot" then
            _, y = UI.Check(frame, "Emote when caster is unknown",
                "WoW Forever may report a new buff without telling addons who cast it. Friendly player nameplates can help identify the caster. Whispers still need a known caster.", y,
                function() return ns.db.thanksUnknownEmote end, function(value) ns.db.thanksUnknownEmote = value end)
        end
        return y, row
    end, function() return enabled() and ns.db.thanksChannel == "EMOTE" end, channel, 2)
    add(function(frame, y)
        local preview
        local function showSample()
            local sample = (ns.db.thanksMessage or ""):gsub("{buff}", "Power Word: Fortitude")
                :gsub("{player}", "a friendly mage")
            if preview then preview:SetText("Sample: " .. sample) end
        end
        _, y = UI.TextInput(frame, "Message", "{buff} and {player} are filled in when sent.", y,
            function() return ns.db.thanksMessage end,
            function(text) ns.db.thanksMessage = text; showSample() end, nil, 330)
        y = UI.Columns(frame, 1, y)
        preview, y = UI.Text(frame, "", y)
        panel.thanksPreview = preview
        UI.OnRefresh(frame, showSample)
        showSample()
        return y
    end, function() return enabled() and ns.db.thanksChannel ~= "EMOTE" end, channel, 1)
    add(function(frame, y)
        _, y = UI.PageReset(frame, y, function()
            ns.Thanks:SetEnabled(false)
            resetKeys({ "thanksEnabled", "thanksChannel", "thanksEmote", "thanksUnknownEmote", "thanksSkipGroupMembers", "thanksDelay", "thanksMessage" })
        end, "Reset thank you")
        return y
    end)
    return -8
end)

-- Put the setup path first; reference pages retain HammerCore's ordering.
HC.Settings:AddVisibility()
local order = { Buffs = 1, Consumables = 2, ["Key Bindings"] = 3, Appearance = 4,
    Tooltips = 5, ["Thank You"] = 6, Ignored = 7, Visibility = 8 }
table.sort(HC.Settings.queue, function(a, b)
    return (order[a.name] or 100) < (order[b.name] or 100)
end)

-- Keep the dynamic lists and their search registrations current even while
-- another page is selected. Inventory refresh also covers spell/tracking events.
function ns.RefreshSettings()
    if not HC.Settings:IsShown() then return end
    for _, name in ipairs({ "Buffs", "Consumables", "Ignored" }) do
        local page = HC.Settings.pages[name]
        if page and page.hcRefreshAll then page.hcRefreshAll() end
    end
end
