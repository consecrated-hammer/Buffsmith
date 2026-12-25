local addonName, ns = ...

-- ============================================================
-- Innervate: a druid's prompt for a party member low on mana
-- ============================================================
-- The bar is empty in combat, so this is its own secure button. Everything
-- secure (who it casts on, where it sits, whether it's shown) is settled out
-- of combat. In combat only the look changes.
--
-- A grouped player's mana is secret: Lua may not compare it. The client runs
-- it through a step curve and the result goes straight into SetAlpha, so the
-- icon goes bright without Buffsmith ever knowing the number. Nothing may be
-- decided from it, which is why the button can't switch itself off while the
-- icon is faint.

ns.Innervate = {}
local Innervate = ns.Innervate

local SPELL = { spellID = 29166, label = "Innervate" }
Innervate.SPELL_ID = SPELL.spellID
Innervate.ICON = 136048
Innervate.COMMAND = "CLICK BuffsmithInnervateButton:LeftButton"

-- Innervate can be cast from these. Any other form has to go first.
local CASTER_FORMS = { [24858] = true, [33891] = true }
-- Automatic picks an assigned healer, then whoever leans on mana the most.
local MANA_CLASSES = { PRIEST = 1, DRUID = 2, SHAMAN = 3, PALADIN = 4, MAGE = 5, WARLOCK = 6, EVOKER = 7 }
local UNITS = { "party1", "party2", "party3", "party4" }

function Innervate:IsDruid()
    local _, class = UnitClass("player")
    return class == "DRUID"
end

function Innervate:Spell()
    local id = ns.KnownSpellID(SPELL)
    if not id then return nil end
    local name, icon = ns.SpellNameAndIcon(id, SPELL.label)
    return id, name, icon
end

-- "Name", or "Name-Realm" from another realm. nil when the client hides it.
local function fullName(unit)
    if not UnitExists(unit) then return nil end
    local name, realm = UnitName(unit)
    name, realm = ns.Plain(name), ns.Plain(realm)
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
    if type(realm) == "string" and realm ~= "" then return name .. "-" .. realm end
    return name
end

-- Party members who use mana, best automatic choice first.
function Innervate:Candidates()
    local found = {}
    for index, unit in ipairs(UNITS) do
        local name = fullName(unit)
        local _, class = UnitClass(unit)
        local rank = name and MANA_CLASSES[ns.Plain(class) or ""]
        if rank and ns.Plain(UnitIsPlayer(unit)) ~= false then
            local ok, role = pcall(UnitGroupRolesAssigned or function() end, unit)
            if ok and ns.Plain(role) == "HEALER" then rank = 0 end
            found[#found + 1] = { unit = unit, name = name, rank = rank, index = index }
        end
    end
    table.sort(found, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.index < b.index
    end)
    return found
end

function Innervate:Choose()
    local found = self:Candidates()
    for _, candidate in ipairs(found) do
        if candidate.name == ns.db.innervateTarget then return candidate end
    end
    return found[1]
end

-- Values and labels for the settings dropdown. A saved name stays listed
-- while that player is away.
function Innervate:TargetChoices()
    local values, labels, seen = { "AUTO" }, { "Automatic" }, {}
    for _, candidate in ipairs(self:Candidates()) do
        values[#values + 1], labels[#labels + 1] = candidate.name, candidate.name
        seen[candidate.name] = true
    end
    local saved = ns.db.innervateTarget
    if saved ~= "AUTO" and not seen[saved] then
        values[#values + 1], labels[#labels + 1] = saved, saved
    end
    return values, labels
end

-- Forms are numbered by what the druid has learned, so read them each time.
local function formsToLeave()
    local forms = {}
    local count = GetNumShapeshiftForms and ns.Plain(GetNumShapeshiftForms()) or 0
    for index = 1, count do
        local _, _, _, spellID = GetShapeshiftFormInfo(index)
        if not CASTER_FORMS[ns.Plain(spellID) or 0] then forms[#forms + 1] = index end
    end
    return table.concat(forms, "/")
end

-- By name, not party number: if the group reshuffles mid-fight, party1 can
-- become someone else and the cast must not follow.
function Innervate:Macro(name, spellName)
    local who = "@" .. name .. ",help,nodead"
    local cast = "/cast [" .. who .. "] " .. spellName
    local forms = ns.db.innervateLeaveForm and formsToLeave() or ""
    if forms == "" then return cast end
    return "/cancelform [" .. who .. ",form:" .. forms .. "]\n" .. cast
end

-- ── Look ───────────────────────────────────────────────────────────────────

local curves = {}
local function curveFor(percent, idle)
    local key = percent .. ":" .. idle
    if curves[key] then return curves[key] end
    local ok, curve = pcall(function()
        local made = C_CurveUtil.CreateCurve()
        made:SetType(Enum.LuaCurveType.Step)
        made:AddPoint(0, 1)
        made:AddPoint(math.max(0, percent / 100 - 0.001), 1)
        made:AddPoint(percent / 100, idle / 100)
        made:AddPoint(1, idle / 100)
        return made
    end)
    if ok then curves[key] = curve end
    return curves[key]
end

-- true, false, or nil when the client won't say. isActive also covers the
-- global cooldown, which shouldn't blink the icon.
function Innervate:Ready()
    if not (self.spellID and C_Spell and C_Spell.GetSpellCooldown) then return nil end
    local ok, info = pcall(C_Spell.GetSpellCooldown, self.spellID)
    if not ok or type(info) ~= "table" then return nil end
    local active, gcd = info.isActive, info.isOnGCD
    if ns.IsSecret(active) or ns.IsSecret(gcd) then return nil end
    if type(active) == "boolean" then return not active or gcd == true end
    local start, duration = ns.Plain(info.startTime), ns.Plain(info.duration)
    if type(start) ~= "number" or type(duration) ~= "number" then return nil end
    return start == 0 or duration <= 1.5
end

-- The armed player's current party unit, which can change mid-fight.
function Innervate:Unit()
    if not self.name then return nil end
    local hidden = false
    for _, unit in ipairs(UNITS) do
        if UnitExists(unit) then
            if ns.IsSecret((UnitName(unit))) then hidden = true
            elseif fullName(unit) == self.name then
                self.unit = unit
                return unit
            end
        end
    end
    return hidden and UnitExists(self.unit) and self.unit or nil
end

function Innervate:Update()
    local button = self.button
    if not button then return end
    if self.preview and not ns.IsCombatLocked() then
        button.icon:SetDesaturated(false)
        button.icon:SetVertexColor(1, 1, 1)
        button.visual:SetAlpha(1)
        return
    end
    if not self.name then button.visual:SetAlpha(0); return end
    local idle, unit, ready = ns.db.innervateIdle / 100, self:Unit(), self:Ready()
    button.icon:SetDesaturated(ready == false)
    local reach
    if unit and C_Spell and C_Spell.IsSpellInRange then
        local ok, value = pcall(C_Spell.IsSpellInRange, self.spellID, unit)
        if ok then reach = ns.Plain(value) end
    end
    if reach == false then button.icon:SetVertexColor(1, 0.35, 0.35) else button.icon:SetVertexColor(1, 1, 1) end
    if not unit or ready == false or ns.Plain(UnitIsDeadOrGhost(unit)) == true
        or (UnitIsConnected and ns.Plain(UnitIsConnected(unit)) == false) then
        button.visual:SetAlpha(idle)
        return
    end
    local curve = curveFor(ns.db.innervatePercent, ns.db.innervateIdle)
    local mana = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
    -- No reading means no prompt. A stuck bright icon would only cry wolf.
    if not curve then self.lastRead = "no curve support"; button.visual:SetAlpha(idle); return end
    local ok, problem = pcall(function()
        button.visual:SetAlpha(UnitPowerPercent(unit, mana, false, curve))
    end)
    self.lastRead = ok and "ok" or tostring(problem)
    if not ok then button.visual:SetAlpha(idle) end
end

function Innervate:Report()
    if not self:IsDruid() then return "not a druid" end
    return "offered " .. tostring(ns.db.innervate) .. "; spell " .. tostring(self.spellID)
        .. "; watching " .. (self.name and tostring(self.unit) or "nobody")
        .. "; ready " .. tostring(self:Ready()) .. "; mana read " .. tostring(self.lastRead)
end

-- ── Secure setup, out of combat only ───────────────────────────────────────

function Innervate:Rule()
    return "[@player,dead] hide; " .. (ns.db.innervateCombatOnly and "[combat] show; hide" or "show")
end

function Innervate:ApplyVisibility()
    local rule = not self.preview and self.name and self:Rule() or nil
    if rule ~= self.rule then
        self.rule = rule
        if rule then RegisterStateDriver(self.button, "visibility", rule)
        else UnregisterStateDriver(self.button, "visibility") end
    end
    if not rule then self.button:SetShown(self.preview == true) end
end

function Innervate:ApplyPosition()
    local point = ns.db.innervatePoint
    self.button:ClearAllPoints()
    self.button:SetPoint(point[1], UIParent, point[2], point[3], point[4])
end

function Innervate:Refresh()
    if not self.button or ns.IsCombatLocked() then return end
    local spellID, spellName, icon = self:Spell()
    local choice = ns.db.innervate and spellID and self:Choose() or nil
    if choice and not ns.Actions:CanBuffUnit(choice.unit) then choice = nil end
    self.spellID, self.spellName = spellID, spellName
    self.name, self.unit = choice and choice.name, choice and choice.unit
    local button = self.button
    button:SetSize(ns.db.innervateSize, ns.db.innervateSize)
    button.icon:SetTexture(icon or self.ICON)
    button.label:SetText(self.name or "")
    button.label:SetShown(ns.db.innervateShowName)
    button:SetAttribute("type1", choice and "macro" or nil)
    button:SetAttribute("macrotext1", choice and self:Macro(choice.name, spellName) or nil)
    self:ApplyVisibility()
    self:Update()
end

-- The icon stays up while settings are open, so it can be seen and dragged.
function Innervate:SetPreview(shown)
    if not self.button then return end
    self.preview = shown == true and ns.db.innervate and self:Spell() ~= nil
    self:Refresh()
end

function Innervate:SavePosition()
    local button = self.button
    if not self.moving then return end
    self.moving = nil
    button:StopMovingOrSizing()
    if button.SetUserPlaced then button:SetUserPlaced(false) end
    local point, _, relativePoint, x, y = button:GetPoint()
    ns.db.innervatePoint = { point, relativePoint, x, y }
end

function Innervate:ResetPosition()
    if not self.button or ns.IsCombatLocked() then return end
    local point = ns.defaults.innervatePoint
    ns.db.innervatePoint = { point[1], point[2], point[3], point[4] }
    self:ApplyPosition()
end

local STATE_EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
    "UPDATE_SHAPESHIFT_FORMS", "PLAYER_ROLES_ASSIGNED", "UNIT_NAME_UPDATE", "UNIT_FACTION", "PLAYER_FLAGS_CHANGED" }
local LOOK_EVENTS = { "SPELL_UPDATE_COOLDOWN", "UNIT_CONNECTION", "PLAYER_REGEN_DISABLED" }
local UNIT_EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_IN_RANGE_UPDATE", "UNIT_FLAGS" }

function Innervate:Create()
    if self.button or not self:IsDruid() then return end
    local button = CreateFrame("Button", "BuffsmithInnervateButton", UIParent, "SecureActionButtonTemplate")
    self.button = button
    button:Hide()
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    local visual = CreateFrame("Frame", nil, button)
    visual:SetAllPoints(button)
    button.visual = visual
    local border = visual:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.05, 0.04, 0.02, 1)
    button.icon = visual:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints(visual)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.label = visual:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.label:SetPoint("TOP", visual, "BOTTOM", 0, -3)

    button:SetScript("OnDragStart", function()
        if ns.IsCombatLocked() then return end
        self.moving = true
        button:StartMoving()
    end)
    button:SetScript("OnDragStop", function()
        if not ns.IsCombatLocked() then self:SavePosition() end
    end)
    button:SetScript("OnEnter", function()
        if not ns.db.showTooltip or not (self.name or self.preview) then return end
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.spellName or SPELL.label)
        GameTooltip:AddLine(self.name and ("Click: cast on " .. self.name) or "Nobody in your party uses mana", 0.85, 0.85, 0.85)
        if not ns.IsCombatLocked() then GameTooltip:AddLine("Drag: move", 0.85, 0.85, 0.85) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local state = {}
    local events = CreateFrame("Frame")
    self.events = events
    for _, event in ipairs(STATE_EVENTS) do state[event] = true; pcall(events.RegisterEvent, events, event) end
    for _, event in ipairs(LOOK_EVENTS) do pcall(events.RegisterEvent, events, event) end
    -- One listener per party slot: how many units one registration takes
    -- isn't documented.
    for _, unit in ipairs(UNITS) do
        local listener = CreateFrame("Frame")
        for _, event in ipairs(UNIT_EVENTS) do pcall(listener.RegisterUnitEvent, listener, event, unit) end
        listener:SetScript("OnEvent", function() self:Update() end)
    end
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            -- Still unlocked here: the last chance to settle the real button.
            self:SavePosition()
            self.preview = false
            self:Refresh()
        end
        if state[event] then self:Refresh() end
        -- Refresh does nothing in combat, but the armed player's unit may
        -- have moved.
        self:Update()
    end)
    self:ApplyPosition()
    self:Refresh()
end

-- ── Settings ───────────────────────────────────────────────────────────────

local KEYS = { "innervate", "innervateTarget", "innervatePercent", "innervateIdle", "innervateSize",
    "innervateShowName", "innervateCombatOnly", "innervateLeaveForm" }

function Innervate:BuildOptions(panel, y)
    local UI = ns.HammerCore.UI
    local function get(key) return function() return ns.db[key] end end
    local function set(key) return function(value) ns.db[key] = value; self:Refresh() end end
    local function percent(value) return value .. "%" end
    _, y = UI.Header(panel, "Innervate", y, self.ICON)
    _, y = UI.Check(panel, "Offer Innervate", "Brighten an Innervate icon when a party member runs low on mana, in and out of combat.", y,
        get("innervate"), function(value)
            ns.db.innervate = value
            self:SetPreview(ns.HammerCore.Settings:IsShown())
        end)
    _, y = UI.DynamicDropdown(panel, "Who to watch", "Automatic picks a healer first, then the class that relies on mana most. If the player you pick isn't in your party, Automatic takes over.", y,
        function() return self:TargetChoices() end, get("innervateTarget"), set("innervateTarget"))
    _, y = UI.Slider(panel, "Offer below", "How low their mana gets before the icon brightens.", y, 5, 90, 5,
        get("innervatePercent"), set("innervatePercent"), percent)
    _, y = UI.Slider(panel, "Faded icon", "How visible the icon is until it's needed. Clicking it casts even while faded, so 0% leaves an invisible button there.", y, 0, 60, 5,
        get("innervateIdle"), set("innervateIdle"), percent)
    _, y = UI.Slider(panel, "Innervate icon size", nil, y, 24, 96, 2,
        get("innervateSize"), set("innervateSize"), function(value) return value .. " px" end)
    _, y = UI.Check(panel, "Player name", "Show who it will be cast on under the icon.", y,
        get("innervateShowName"), set("innervateShowName"))
    _, y = UI.Check(panel, "Only in combat", "Hide the icon between fights.", y,
        get("innervateCombatOnly"), set("innervateCombatOnly"))
    _, y = UI.Check(panel, "Leave cat or bear form", "Drop out of forms that can't cast Innervate. This also happens if you press it while it's on cooldown.", y,
        get("innervateLeaveForm"), set("innervateLeaveForm"))
    y = UI.Columns(panel, 1, y)
    _, y = UI.ActionButton(panel, y, "Re-centre Innervate", function() self:ResetPosition() end,
        "The icon shows while settings are open. Drag it wherever you like, or put it back here.")
    _, y = UI.SettingLink(panel, y, "Set an Innervate key", "Key Bindings", "Available")
    _, y = UI.PageReset(panel, y, function()
        for _, key in ipairs(KEYS) do ns.db[key] = ns.defaults[key] end
        self:ResetPosition()
        self:SetPreview(ns.HammerCore.Settings:IsShown())
    end, "Reset Innervate")
    return y
end
