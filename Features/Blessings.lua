local addonName, ns = ...

-- Forever blessings share one slot per caster, not one slot per recipient.
local B = {}
ns.Blessings = B
local MIGHT, KINGS, WISDOM = 19740, 20217, 19742
local DRUID_TALENT_OPTION = "Match Druid blessings to talents"
local DRUID_ASSIGNMENT_LABEL = "Druid blessing assignments"
local FURY_OPTION = "Remind me to maintain Righteous Fury"
local DEFAULT_ASSIGNMENT, CLASS_ORDER = -1, 0
local druidAssignments = {
    { "BALANCE", "Balance" }, { "RESTORATION", "Restoration" },
    { "FERAL_DAMAGE", "Feral damage" }, { "FERAL_TANK", "Feral tank" },
}
local druidDefaults = { BALANCE = WISDOM, RESTORATION = WISDOM, FERAL_DAMAGE = MIGHT, FERAL_TANK = KINGS }
local classes = {
    { "SELF", "My blessing" }, { "WARRIOR", "Warrior" }, { "ROGUE", "Rogue" },
    { "PALADIN", "Paladin" }, { "HUNTER", "Hunter" }, { "PRIEST", "Priest" },
    { "SHAMAN", "Shaman" }, { "MAGE", "Mage" }, { "WARLOCK", "Warlock" }, { "DRUID", "Druid" },
}
local labels = { [MIGHT] = "Might", [KINGS] = "Kings", [WISDOM] = "Wisdom" }
local valid = { [MIGHT] = true, [KINGS] = true, [WISDOM] = true }

function B:Enabled()
    local _, class = UnitClass("player")
    return ns.TARGET == "Camelot" and class == "PALADIN"
end

function B:Handles(entry)
    return self:Enabled() and entry.group == "paladin-blessing"
end

function B:Config()
    if type(ns.db.blessings) ~= "table" then ns.db.blessings = {} end
    local cfg = ns.db.blessings
    if type(cfg.automatic) ~= "boolean" then cfg.automatic = true end
    if type(cfg.keepActive) ~= "boolean" then cfg.keepActive = true end
    if type(cfg.druidTalents) ~= "boolean" then cfg.druidTalents = false end
    if type(cfg.druidAssignments) ~= "table" then cfg.druidAssignments = {} end
    if type(cfg.orders) ~= "table" then cfg.orders = {} end
    return cfg
end

local function allowed(key, id)
    return id ~= WISDOM or (key ~= "WARRIOR" and key ~= "ROGUE")
end

function B:Known()
    local entries = {}
    for _, entry in ipairs(ns.KnownSelfBuffCandidates()) do
        if entry.group == "paladin-blessing" then entries[entry.spellID] = entry end
    end
    return entries
end

function B:Order(key, known)
    local cfg, order, seen = self:Config(), {}, {}
    local function add(id)
        if valid[id] and known[id] and allowed(key, id) and not seen[id] then
            seen[id] = true
            order[#order + 1] = id
        end
    end
    -- Saved orders retain unavailable spells, so changing characters or
    -- temporarily losing a spell never destroys an established preference.
    local saved = cfg.orders[key]
    if type(saved) == "table" then for _, id in ipairs(saved) do add(id) end end
    local defaults = { MIGHT, KINGS, WISDOM }
    if key == "DRUID" then defaults = { KINGS, MIGHT, WISDOM }
    elseif key == "HUNTER" or key == "PRIEST" or key == "SHAMAN" or key == "MAGE" or key == "WARLOCK" then
        defaults = { WISDOM, KINGS, MIGHT }
    end
    for _, id in ipairs(defaults) do add(id) end

    return order
end

local function druidBuild(unit)
    local config = B:Config()
    if not ns.Talents or config.druidTalents ~= true or config.automatic == false or not B:Enabled() then return nil end
    local tree = ns.Talents:Get(unit)
    if tree ~= "FERAL" then return tree end
    local role = UnitGroupRolesAssigned and ns.Plain(UnitGroupRolesAssigned(unit))
    if role == "HEALER" then return "RESTORATION" end
    if role == "TANK" then return "FERAL_TANK" end
    if role == "DAMAGER" then return "FERAL_DAMAGE" end
    local power = UnitPowerType and ns.Plain(UnitPowerType(unit))
    if power == 1 then return "FERAL_TANK" end -- Bear uses rage.
    if power == 3 then return "FERAL_DAMAGE" end -- Cat uses energy.
end

local function druidBlessing(config, unit)
    local build = druidBuild(unit)
    if not build then return nil end
    local assigned = config.druidAssignments[build]
    if assigned == CLASS_ORDER then return nil end
    return valid[assigned] and assigned or druidDefaults[build]
end

function B:LearnedSpellsChanged()
    if not self:Enabled() then return end
    local cfg, known = self:Config(), self:Known()
    for key, saved in pairs(cfg.orders) do
        if type(saved) == "table" then
            local seen = {}
            for _, id in ipairs(saved) do seen[id] = true end
            for _, id in ipairs(self:Order(key, known)) do
                if not seen[id] then saved[#saved + 1] = id; seen[id] = true end
            end
        end
    end
end

function B:Move(key, id, direction)
    local cfg, order = self:Config(), self:Order(key, self:Known())
    for index, current in ipairs(order) do
        local other = index + direction
        if current == id and order[other] then
            order[index], order[other] = order[other], order[index]
            -- Keep unavailable entries after the visible, explicitly ordered set.
            local seen = {}
            for _, value in ipairs(order) do seen[value] = true end
            for _, value in ipairs(cfg.orders[key] or {}) do if not seen[value] then order[#order + 1] = value; seen[value] = true end end
            cfg.orders[key] = order
            return
        end
    end
end

function B:Status(unit, group, readAura)
    if ns.IsCombatLocked() then return { state = "unknown" } end
    local cfg = self:Config()
    local known = {}
    for _, entry in ipairs(group.members or { group }) do
        -- A blessing with no rank low enough for them can't be cast.
        if not entry.ranks or not ns.RankForUnit or ns.RankForUnit(entry, unit) then known[entry.spellID] = entry end
    end
    local _, class = UnitClass(unit)
    class = ns.Plain(class)
    local selfUnit = unit == "player" or (UnitIsUnit and ns.Plain(UnitIsUnit(unit, "player")) == true)
    if not class and not selfUnit then return { state = "active", duration = 0 } end
    local key = selfUnit and "SELF" or class
    local statuses, own, uncertain = {}, nil, nil
    for _, id in ipairs({ MIGHT, KINGS, WISDOM }) do
        local entry = known[id]
        if entry then
            local status = readAura(unit, entry.auraID, entry.auraIDs, entry.name, true)
            statuses[id] = status
            if status.state == "active" then
                if status.own then own = id
                elseif not status.sourceGUID then uncertain = id end
            end
        end
    end
    local function result(id)
        local entry, status = known[id], statuses[id]
        if not entry then return { state = "active", duration = 0 } end
        local copy = {}
        for k, value in pairs(status) do copy[k] = value end
        copy.entry = entry
        return copy
    end
    -- An identified own blessing can safely be renewed even if another
    -- blessing has unknown attribution.
    if own and cfg.keepActive then
        if allowed(class, own) and not ns.IsBuffExcluded(known[own]) then return result(own) end
        return { state = "active", duration = 0 }
    end
    -- Unknown attribution cannot establish a free slot for another blessing.
    if uncertain then return { state = "active", duration = 0 } end
    local order = self:Order(key, known)
    if not cfg.automatic then
        local id = cfg.manual
        if not known[id] then id = order[1] end
        if id and allowed(class, id) and not ns.IsBuffExcluded(known[id]) then
            if statuses[id].state == "active" and not statuses[id].own then return { state = "active", duration = 0 } end
            return result(id)
        end
    else
        local matchDruid = key == "DRUID" and cfg.druidTalents
        local selected, hasAlternative, eligible = nil, false, {}
        for _, id in ipairs(order) do
            local status = statuses[id]
            if not ns.IsBuffExcluded(known[id]) and (not ns.DisplayRules or ns.DisplayRules:Allows(known[id]))
                and (status.state ~= "active" or status.own) then
                if not matchDruid then return result(id) end
                if selected then hasAlternative = true end
                selected = selected or id
                eligible[id] = true
            end
        end
        if selected then
            local preferred = hasAlternative and druidBlessing(cfg, unit)
            return result(preferred and eligible[preferred] and preferred or selected)
        end
    end
    return { state = "active", duration = 0 }
end

function B:BuildOptions(panel, y)
    local UI = ns.HammerCore.UI
    _, y = UI.Header(panel, "Paladin Blessings", y)
    _, y = UI.Check(panel, "Choose blessing automatically",
        "Select a missing blessing for you to cast, using your priority order and the recipient's existing buffs.", y,
        function() return self:Config().automatic end,
        function(value) self:Config().automatic = value; ns.RefreshAll() end)
    _, y = UI.Check(panel, "Keep my active blessing",
        "Keep and renew your existing blessing, even if another is higher priority. Turn this off to allow replacements. If its caster is unknown, wait until it expires.", y,
        function() return self:Config().keepActive end,
        function(value) self:Config().keepActive = value; ns.RefreshAll() end)
    local help
    help, y = UI.Text(panel, "Work down each list to cast the first missing blessing you know. Blessings from other paladins count towards coverage. Wisdom is never offered to warriors or rogues.", y)
    help:SetWordWrap(true)
    help:SetHeight(44)
    y = y - 30
    local top, rows, expanded = y, {}, { SELF = true }
    local function button(parent, text, width, click)
        local b = UI.Button(parent, width, 22)
        b:SetText(text)
        b:SetScript("OnClick", click)
        return b
    end
    local function arrow(parent, direction, click, hint)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(22, 22)
        local texture = "Interface\\Buttons\\UI-ScrollBar-Scroll" .. direction .. "Button-"
        b:SetNormalTexture(texture .. "Up")
        b:SetPushedTexture(texture .. "Down")
        b:SetDisabledTexture(texture .. "Disabled")
        b:SetHighlightTexture(texture .. "Highlight")
        b:SetScript("OnClick", click)
        UI.AttachHint(b, hint, "Change this blessing's priority.")
        return b
    end
    local layout, furyOption, druidOpen
    local druidRows = {}
    local owner = panel.hcHeaderOwner or panel
    local function changed()
        ns.RefreshAll()
        panel.hcRefreshAll()
    end
    -- What's offered and when, below the priorities. It moves as they open and close.
    local reminders = CreateFrame("Frame", nil, panel)
    reminders:SetSize(UI.CONTENT_WIDTH + UI.PAD * 2, 30)
    reminders.hcHeaderOwner = owner
    reminders.hcRefresh, reminders.hcRefreshAll = panel.hcRefresh, panel.hcRefreshAll
    UI.Header(reminders, "Reminders", -4)
    local pool = ns.ReminderRows(panel)
    local ruleHeading = UI.FontString(panel, "GameFontHighlightSmall", "muted")
    ruleHeading:SetText("When to show")
    local reset = UI.PageReset(panel, y, function()
        local current = self:Config()
        ns.db.blessings = { automatic = true, keepActive = true, druidTalents = current.druidTalents,
            druidAssignments = current.druidAssignments, orders = {} }
        for id in pairs(valid) do
            ns.db.excludedBuffs[id] = nil
            ns.db.ignoredBuffs[id] = nil
        end
        ns.RefreshAll()
    end, "Reset blessing priorities")
    local function row(key, label)
        if rows[key] then UI.RegisterRow(panel, rows[key], label); return rows[key] end
        local frame = CreateFrame("Frame", nil, panel)
        frame:SetSize(UI.CONTENT_WIDTH, 26)
        frame.label = UI.FontString(frame, "GameFontHighlightSmall", "text")
        frame.label:SetPoint("LEFT", 4, 0)
        UI.RegisterRow(panel, frame, label)
        frame.searchLabel = label
        rows[key] = frame
        return frame
    end
    local function place(frame, at)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UI.PAD, at)
        frame:Show()
        return at - 30
    end
    local function druidChoices(build)
        local known = self:Known()
        local default = druidDefaults[build]
        local defaultLabel = known[default] and ("Default (" .. labels[default] .. ")") or "Default"
        local values, names = { DEFAULT_ASSIGNMENT, CLASS_ORDER }, { defaultLabel, "Use Druid priority" }
        for _, id in ipairs({ MIGHT, KINGS, WISDOM }) do
            if known[id] then
                values[#values + 1] = id
                names[#names + 1] = labels[id]
            end
        end
        return values, names
    end
    local function showDruidRow(control, label, at)
        druidRows[label] = control
        UI.RegisterRow(panel, control, label)
        place(control, at)
        return at - control:GetHeight() - 4
    end
    local function layoutDruid(at)
        local toggle = druidRows[DRUID_TALENT_OPTION] or UI.Check(panel, DRUID_TALENT_OPTION,
            "Inspect nearby Druids to use the preferred blessings below.", at,
            function() return self:Config().druidTalents end,
            function(value) self:Config().druidTalents = value; ns.RefreshAll() end)
        at = showDruidRow(toggle, DRUID_TALENT_OPTION, at)
        for _, assignment in ipairs(druidAssignments) do
            local key, label = assignment[1], assignment[2] .. " blessing"
            local control = druidRows[label] or UI.DynamicDropdown(panel, label,
                "Prefer this blessing when available. Default: " .. labels[druidDefaults[key]] .. ".", at,
                function() return druidChoices(key) end,
                function()
                    local assigned = self:Config().druidAssignments[key]
                    if assigned == CLASS_ORDER then return CLASS_ORDER end
                    if not valid[assigned] then return DEFAULT_ASSIGNMENT end
                    if not self:Known()[assigned] then return CLASS_ORDER end
                    return assigned
                end,
                function(value)
                    local assignments = self:Config().druidAssignments
                    if value == DEFAULT_ASSIGNMENT then assignments[key] = nil
                    else assignments[key] = value end
                    ns.RefreshAll()
                end)
            at = showDruidRow(control, label, at)
        end
        return at
    end
    layout = function()
        if furyOption then furyOption:Hide() end
        for label, control in pairs(druidRows) do
            if control.hcCloseMenu then control.hcCloseMenu() end
            control:Hide()
            if owner.hcRows then owner.hcRows[label] = nil end
        end
        for _, frame in pairs(rows) do
            frame:Hide()
            if frame.searchLabel and owner.hcRows then owner.hcRows[frame.searchLabel] = nil end
        end
        if owner.hcRows then
            owner.hcRows["Blessing to offer"] = nil
            owner.hcRows[FURY_OPTION] = nil
            owner.hcRows[DRUID_ASSIGNMENT_LABEL] = nil
        end
        local at, known, cfg = top, self:Known(), self:Config()
        if cfg.automatic then
            for _, info in ipairs(classes) do
                local key, name = info[1], info[2]
                local order = self:Order(key, known)
                if #order > 0 then
                    local header = row("class:" .. key, name .. " blessing priority")
                    local names = {}
                    for _, id in ipairs(order) do names[#names + 1] = labels[id] end
                    header.label:SetText(name .. ": " .. table.concat(names, " > "))
                    if not header.expand then
                        header.expand = button(header, "", 26, function() expanded[key] = not expanded[key]; layout() end)
                        header.expand:SetPoint("RIGHT", -4, 0)
                    end
                    header.expand:SetText(expanded[key] and "-" or "+")
                    if key == "DRUID" then
                        if not header.assignments then
                            header.assignments = button(header, "Assignments", 95, function()
                                druidOpen = not druidOpen
                                layout()
                            end)
                            header.assignments:SetPoint("RIGHT", header.expand, "LEFT", -4, 0)
                            UI.AttachHint(header.assignments, DRUID_ASSIGNMENT_LABEL, "Choose a preferred blessing for each Druid build.")
                        end
                        UI.RegisterRow(panel, header.assignments, DRUID_ASSIGNMENT_LABEL)
                    end
                    at = place(header, at)
                    do
                        for index, id in ipairs(order) do
                            local entry = row(key .. ":" .. id, name .. " " .. labels[id] .. " priority")
                            entry.label:SetText("    " .. index .. ". " .. known[id].name)
                            local measuredWidth = entry.label:GetStringWidth()
                            local labelWidth = tonumber(measuredWidth)
                            if labelWidth then entry.label:SetWidth(math.min(labelWidth, UI.CONTENT_WIDTH - 64)) end
                            if not entry.up then
                                entry.up = arrow(entry, "Up", function() self:Move(key, id, -1); changed() end, "Move " .. known[id].name .. " up")
                                entry.down = arrow(entry, "Down", function() self:Move(key, id, 1); changed() end, "Move " .. known[id].name .. " down")
                                entry.up:SetPoint("LEFT", entry.label, "RIGHT", 8, 0)
                                entry.down:SetPoint("LEFT", entry.up, "RIGHT", 2, 0)
                                entry.hcParentRow = header
                            end
                            entry.up:SetEnabled(index > 1)
                            entry.down:SetEnabled(index < #order)
                            if expanded[key] then at = place(entry, at) end
                        end
                    end
                    if key == "DRUID" and druidOpen then at = layoutDruid(at) end
                end
            end
        else
            local order = self:Order("SELF", known)
            if #order > 0 then
                local manual = row("manual", "Manual blessing selection")
                manual.label:Hide()
                if not manual.pick then
                    manual.hcHeaderOwner = panel.hcHeaderOwner or panel
                    manual.hcRefresh, manual.hcRefreshAll = panel.hcRefresh, panel.hcRefreshAll
                    manual.pick = UI.DynamicDropdown(manual, "Blessing to offer", "Choose a learned blessing to cast manually.", -4,
                        function()
                            local values, names = self:Order("SELF", self:Known()), {}
                            for _, id in ipairs(values) do names[#names + 1] = labels[id] end
                            return values, names
                        end,
                        function() local c = self:Config(); return c.manual or self:Order("SELF", self:Known())[1] end,
                        function(value) self:Config().manual = value; ns.RefreshAll() end)
                end
                UI.RegisterRow(panel, manual.pick, "Blessing to offer")
                at = place(manual, at) - 12
            end
        end
        local fury, offered = nil, {}
        for _, entry in ipairs(ns.KnownSelfBuffCandidates()) do
            if entry.spellID == 25780 then fury = entry
            elseif entry.group == "paladin-blessing" then offered[#offered + 1] = entry end
        end
        pool:Begin()
        reminders:SetShown(fury ~= nil or #offered > 0)
        if fury or #offered > 0 then
            at = at - 16
            reminders:ClearAllPoints()
            reminders:SetPoint("TOPLEFT", 0, at)
            at = at - reminders:GetHeight()
        end
        if fury then
            if not furyOption then
                furyOption = UI.Check(panel, FURY_OPTION,
                    "Show a reminder when Righteous Fury is missing. Enable this when tanking; it increases your threat. Off by default.", at,
                    function() return not ns.IsBuffExcluded(fury) end,
                    function(value) ns.db.excludedBuffs[25780] = not value; ns.RefreshAll() end)
            end
            UI.RegisterRow(panel, furyOption, FURY_OPTION)
            place(furyOption, at)
            at = at - furyOption:GetHeight() - 4
            -- When to show it only matters once it's on.
            if not ns.IsBuffExcluded(fury) then offered[#offered + 1] = fury end
        end
        ruleHeading:SetShown(#offered > 0)
        if #offered > 0 then
            ruleHeading:ClearAllPoints()
            ruleHeading:SetPoint("TOPLEFT", UI.PAD + UI.CONTENT_WIDTH - 156, at - 6)
            at = at - 24
            for _, entry in ipairs(offered) do
                at = pool:Place(entry.spellID, at, function()
                    return { label = entry.name, icon = entry.icon, when = entry, permanent = true,
                        hint = "Choose when Buffsmith offers this." }
                end)
            end
        end
        -- While Fury is off, searching for its rule goes to the switch.
        if pool.frames[25780] then pool.frames[25780].hcParentRow = furyOption end
        reset:ClearAllPoints()
        reset:SetPoint("TOPLEFT", UI.PAD, at - 10)
        at = at - 38
        panel.hcSetBottom(at - 10)
        return at - 10
    end
    UI.OnRefresh(panel, layout)
    return layout()
end
