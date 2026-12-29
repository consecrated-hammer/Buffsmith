local addonName, ns = ...

-- ============================================================
-- Innervate: a druid's prompt for a party member low on mana
-- ============================================================
-- The bar is empty in combat, so these are their own secure buttons, one per
-- player watched. Everything secure (who each casts on, where it sits, whether
-- it's shown) is settled out of combat. In combat only the look changes, so
-- an icon never swaps to someone else mid-fight.
--
-- A grouped player's mana is secret: Lua may not compare it. The client runs
-- it through a step curve and the result goes straight into SetAlpha, so the
-- icon goes bright without Buffsmith ever knowing the number. Nothing may be
-- decided from it: two players can't be compared, and a button can't switch
-- itself off while its icon is faint.

ns.Innervate = {}
local Innervate = ns.Innervate

local SPELL = { spellID = 29166, label = "Innervate" }
Innervate.SPELL_ID = SPELL.spellID
Innervate.ICON = 136048
Innervate.COMMAND = "CLICK BuffsmithInnervateButton:LeftButton"

-- Innervate can be cast from these. Any other form has to go first.
local CASTER_FORMS = { [24858] = true, [33891] = true }
-- Everyone Innervate can help, and the order to break ties in. Forever's works
-- on anyone, and there hunters use mana too. Retail's only takes on healers.
local CLASSES = ns.TARGET == "Camelot"
    and { PRIEST = 1, DRUID = 2, MAGE = 3, SHAMAN = 4, PALADIN = 5, WARLOCK = 6, HUNTER = 7 }
    or { PRIEST = 1, DRUID = 2, SHAMAN = 3, PALADIN = 4, EVOKER = 5, MONK = 6 }
-- How much someone leans on their mana: healers, casters, warlocks (who can
-- tap health for it), then fighters who use a bit of it, and ferals last.
local HEALING, CASTING, TAPPING, FIGHTING, SHIFTING = 1, 2, 3, 4, 5
local CLASS_NEED = { PRIEST = HEALING, DRUID = CASTING, MAGE = CASTING, SHAMAN = CASTING, PALADIN = CASTING,
    WARLOCK = TAPPING, HUNTER = FIGHTING }
-- The classes whose talents change that.
local TREE_NEED = {
    PRIEST = { DISCIPLINE = HEALING, HOLY = HEALING, SHADOW = CASTING },
    DRUID = { RESTORATION = HEALING, BALANCE = CASTING, FERAL = SHIFTING },
    SHAMAN = { RESTORATION = HEALING, ELEMENTAL = CASTING, ENHANCEMENT = FIGHTING },
    PALADIN = { HOLY = HEALING, PROTECTION = FIGHTING, RETRIBUTION = FIGHTING },
}
local TALENT_CHECK, TALENT_REFRESH = 5, 300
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

-- "Name", or "Name-Realm" from another realm. On Forever the second part is a
-- surname, which follows a space. nil when the client hides it.
local function fullName(unit)
    if not UnitExists(unit) then return nil end
    local name, realm = UnitName(unit)
    name, realm = ns.Plain(name), ns.Plain(realm)
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
    if type(realm) == "string" and realm ~= "" then return name .. (ns.TARGET == "Camelot" and " " or "-") .. realm end
    return name
end

-- Someone's talent tree. The last answer is kept for the session, so the order
-- doesn't shuffle when they wander out of inspect range.
function Innervate:Tree(unit, class)
    if not (ns.db.innervateTalents and TREE_NEED[class] and ns.TARGET == "Camelot") then return nil end
    local guid = ns.Plain(UnitGUID(unit))
    if type(guid) ~= "string" then return nil end
    local known = self.trees[guid]
    if known and GetTime() - known.at < TALENT_REFRESH then return known.tree end
    local tree = ns.Talents:Get(unit)
    if tree then
        self.trees[guid] = { tree = tree, at = GetTime() }
        return tree
    end
    return known and known.tree
end

-- How much this party member needs it, lowest first, or nil to leave them out.
function Innervate:Need(unit, class)
    if not CLASSES[class] then return nil end
    local ok, role = pcall(UnitGroupRolesAssigned or function() end, unit)
    role = ok and ns.Plain(role) or nil
    if role == "HEALER" then return 0 end
    if ns.TARGET ~= "Camelot" then
        -- With no role to go on, a class that can heal might be healing.
        if role == "TANK" or role == "DAMAGER" then return nil end
        return HEALING
    end
    local tree = self:Tree(unit, class)
    return tree and TREE_NEED[class][tree] or CLASS_NEED[class], tree
end

-- Party members Innervate can help, best automatic choice first.
function Innervate:Candidates()
    local found = {}
    for index, unit in ipairs(UNITS) do
        local name = fullName(unit)
        local _, class = UnitClass(unit)
        class = ns.Plain(class) or ""
        if name and ns.Plain(UnitIsPlayer(unit)) ~= false then
            local need, tree = self:Need(unit, class)
            if need then
                found[#found + 1] = { unit = unit, name = name, need = need, tree = tree, class = CLASSES[class], index = index }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.need ~= b.need then return a.need < b.need end
        if a.class ~= b.class then return a.class < b.class end
        return a.index < b.index
    end)
    return found
end

-- Everyone Innervate can reach, first choice first.
function Innervate:Ordered()
    local chosen = {}
    for _, candidate in ipairs(self:Candidates()) do
        if ns.Actions:CanBuffUnit(candidate.unit) then
            if candidate.name == ns.db.innervateTarget then table.insert(chosen, 1, candidate)
            else chosen[#chosen + 1] = candidate end
        end
    end
    return chosen
end

-- Who gets an icon. The first icon is the one the key uses.
function Innervate:Choices()
    if ns.db.innervateWatch == "SELF" then
        return { { unit = "player", name = fullName("player") or "Myself" } }
    end
    local chosen = self:Ordered()
    if ns.db.innervateWatch == "FIRST" then return { chosen[1] } end
    return chosen
end

-- ── For CheckMark's party window ───────────────────────────────────────────
-- CheckMark calls Offer, Choose and OnChange, so keep their names and results.

-- { first, spell, icon } when this party member can be given Innervate first.
function Innervate:Offer(unit)
    if not (self.slots and ns.db.innervate and ns.db.innervateCheckMark) or ns.db.innervateWatch == "SELF" then return nil end
    local spellID, spell, icon = self:Spell()
    if not spellID then return nil end
    for index, choice in ipairs(self:Ordered()) do
        if choice.unit == unit then return { first = index == 1, spell = spell, icon = icon or self.ICON } end
    end
end

-- By GUID, since party numbers can change under an open window.
function Innervate:Choose(guid)
    if not guid or ns.db.innervateWatch == "SELF" or ns.IsCombatLocked() then return false end
    for _, choice in ipairs(self:Ordered()) do
        if ns.Plain(UnitGUID(choice.unit)) == guid then
            ns.db.innervateTarget = choice.name
            self:Refresh()
            local settings = ns.HammerCore.Settings
            if settings:IsShown() then settings:Select(settings.selected) end
            return true
        end
    end
    return false
end

-- Runs after the icons settle, such as when someone's talents are read.
function Innervate:OnChange(callback)
    self.changed = callback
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
-- become someone else and the cast must not follow. How macros take Forever's
-- surnames isn't documented, so ask the client which form finds this player.
-- If none does, their party number has to do.
function Innervate:Target(name, unit)
    if unit == "player" then return unit end
    local guid = ns.Plain(UnitGUID(unit))
    if type(guid) ~= "string" then return unit end
    for _, form in ipairs({ name, (name:gsub(" ", "-")), (name:match("^%S+")) }) do
        local ok, found = pcall(function()
            return ns.Plain(UnitGUID(form)) == guid
                and SecureCmdOptionParse("[@" .. form .. ",exists] yes") == "yes"
        end)
        if ok and found then return form end
    end
    return unit
end

function Innervate:Macro(target, spellName)
    local who = "@" .. target .. ",help,nodead"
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

-- A watched player's current party unit, which can change mid-fight.
function Innervate:Unit(slot)
    if not slot.name then return nil end
    if slot.unit == "player" then return "player" end
    local hidden = false
    for _, unit in ipairs(UNITS) do
        if UnitExists(unit) then
            if ns.IsSecret((UnitName(unit))) then hidden = true
            elseif fullName(unit) == slot.name then
                slot.unit = unit
                return unit
            end
        end
    end
    return hidden and UnitExists(slot.unit) and slot.unit or nil
end

-- The client only has another player's mana while it's the power they show. In
-- cat or bear form it reads as empty, which would light the icon for someone
-- who's full. Your own mana always reads.
local function manaHidden(unit, mana)
    if unit == "player" or not UnitPowerType then return false end
    local ok, power = pcall(UnitPowerType, unit)
    power = ok and ns.Plain(power)
    return type(power) == "number" and power ~= mana
end

function Innervate:UpdateSlot(slot, ready)
    local icon, visual = slot.button.icon, slot.button.visual
    if self.preview and not ns.IsCombatLocked() then
        icon:SetDesaturated(false)
        icon:SetVertexColor(1, 1, 1)
        visual:SetAlpha(1)
        return
    end
    if not slot.name then visual:SetAlpha(0); return end
    local idle, unit = ns.db.innervateIdleOpacity / 100, self:Unit(slot)
    icon:SetDesaturated(ready == false)
    local reach
    if unit and C_Spell and C_Spell.IsSpellInRange then
        local ok, value = pcall(C_Spell.IsSpellInRange, self.spellID, unit)
        if ok then reach = ns.Plain(value) end
    end
    if reach == false then icon:SetVertexColor(1, 0.35, 0.35) else icon:SetVertexColor(1, 1, 1) end
    if not unit or ready == false or ns.Plain(UnitIsDeadOrGhost(unit)) == true
        or (UnitIsConnected and ns.Plain(UnitIsConnected(unit)) == false) then
        -- With a high idle opacity, grey says nobody can be helped here.
        icon:SetDesaturated(true)
        visual:SetAlpha(idle)
        return
    end
    local curve = curveFor(ns.db.innervatePercent, ns.db.innervateIdleOpacity)
    local mana = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
    -- No reading means no prompt. A stuck bright icon would only cry wolf.
    if not curve then slot.lastRead = "no curve support"; visual:SetAlpha(idle); return end
    if manaHidden(unit, mana) then slot.lastRead = "hidden by their form"; visual:SetAlpha(idle); return end
    local ok, problem = pcall(function()
        visual:SetAlpha(UnitPowerPercent(unit, mana, false, curve))
    end)
    slot.lastRead = ok and "ok" or tostring(problem)
    if not ok then visual:SetAlpha(idle) end
end

function Innervate:Update()
    if not self.slots then return end
    local ready = self:Ready()
    for _, slot in ipairs(self.slots) do self:UpdateSlot(slot, ready) end
end

function Innervate:Report()
    if not self.slots then return "not a druid" end
    local watching = {}
    for _, slot in ipairs(self.slots) do
        if slot.name then watching[#watching + 1] = tostring(slot.unit) .. " (by " .. (slot.target == slot.unit and "party number" or "name") .. ", talents " .. tostring(slot.tree) .. ", mana read " .. tostring(slot.lastRead) .. ")" end
    end
    return "offered " .. tostring(ns.db.innervate) .. "; spell " .. tostring(self.spellID)
        .. "; watching " .. (#watching > 0 and table.concat(watching, ", ") or "nobody")
        .. "; ready " .. tostring(self:Ready())
end

-- ── Secure setup, out of combat only ───────────────────────────────────────

function Innervate:Rule()
    return "[@player,dead] hide; " .. (ns.db.innervateCombatOnly and "[combat] show; hide" or "show")
end

function Innervate:ApplyVisibility(slot)
    local rule = not self.preview and slot.name and self:Rule() or nil
    if rule ~= slot.rule then
        slot.rule = rule
        if rule then RegisterStateDriver(slot.button, "visibility", rule)
        else UnregisterStateDriver(slot.button, "visibility") end
    end
    -- Settings always show one icon to drag, even with nobody to watch.
    if not rule then slot.button:SetShown(self.preview == true and (slot.name ~= nil or slot.index == 1)) end
end

-- The first icon has the saved position. The rest line up from it.
local GAP, NAME_HEIGHT = 8, 16
local GROWTH = {
    RIGHT = { "LEFT", "RIGHT", 1, 0 },
    LEFT = { "RIGHT", "LEFT", -1, 0 },
    DOWN = { "TOP", "BOTTOM", 0, -1 },
    UP = { "BOTTOM", "TOP", 0, 1 },
}

function Innervate:ApplyPosition()
    local point = ns.db.innervatePoint
    local grow = GROWTH[ns.db.innervateGrow]
    local down = GAP + (ns.db.innervateShowName and NAME_HEIGHT or 0)
    for index, slot in ipairs(self.slots) do
        slot.button:ClearAllPoints()
        if index == 1 then
            slot.button:SetPoint(point[1], UIParent, point[2], point[3], point[4])
        else
            slot.button:SetPoint(grow[1], self.slots[index - 1].button, grow[2], grow[3] * GAP, grow[4] * down)
        end
    end
end

-- The bar's icon style. Masque can't fade with the icon, so it keeps the
-- plain edge.
function Innervate:Style(visual, size)
    local style = ns.db.iconStyle
    if style == "MASQUE" then style = "DEFAULT" end
    ns.HammerCore.Masque.Outline(visual, style, { size = size, plain = true })
    visual.border:SetShown(style == "DEFAULT")
end

function Innervate:Refresh()
    if not self.slots or self.moving or ns.IsCombatLocked() then return end
    local spellID, spellName, icon = self:Spell()
    local choices = ns.db.innervate and spellID and self:Choices() or {}
    self.spellID, self.spellName = spellID, spellName
    local size = ns.db.innervateSize
    for index, slot in ipairs(self.slots) do
        local choice, button = choices[index], slot.button
        slot.name, slot.unit, slot.lastRead = choice and choice.name, choice and choice.unit, nil
        slot.tree = choice and choice.tree
        slot.target = choice and self:Target(choice.name, choice.unit)
        button:SetSize(size, size)
        button.icon:SetTexture(icon or self.ICON)
        self:Style(button.visual, size)
        button.label:SetWidth(size + GAP)
        button.label:SetText(slot.name or "")
        button.label:SetShown(ns.db.innervateShowName)
        button:SetAttribute("type1", choice and "macro" or nil)
        button:SetAttribute("macrotext1", choice and self:Macro(slot.target, spellName) or nil)
        self:ApplyVisibility(slot)
    end
    self:ApplyPosition()
    self:Update()
    if self.changed then self.changed() end
end

-- The icons stay up while settings are open, so they can be seen and dragged.
function Innervate:SetPreview(shown)
    if not self.slots then return end
    self.preview = shown == true and ns.db.innervate and self:Spell() ~= nil
    self:Refresh()
end

function Innervate:SavePosition()
    if not self.moving then return end
    self.moving = nil
    local button = self.slots[1].button
    button:StopMovingOrSizing()
    if button.SetUserPlaced then button:SetUserPlaced(false) end
    local point, _, relativePoint, x, y = button:GetPoint()
    ns.db.innervatePoint = { point, relativePoint, x, y }
    self:Refresh()
end

function Innervate:ResetPosition()
    if not self.slots or ns.IsCombatLocked() then return end
    local point = ns.defaults.innervatePoint
    ns.db.innervatePoint = { point[1], point[2], point[3], point[4] }
    self:ApplyPosition()
end

local STATE_EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
    "UPDATE_SHAPESHIFT_FORMS", "PLAYER_ROLES_ASSIGNED", "UNIT_NAME_UPDATE", "UNIT_FACTION", "PLAYER_FLAGS_CHANGED" }
local LOOK_EVENTS = { "SPELL_UPDATE_COOLDOWN", "UNIT_CONNECTION", "PLAYER_REGEN_DISABLED" }
local UNIT_EVENTS = { "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_IN_RANGE_UPDATE", "UNIT_FLAGS" }

function Innervate:CreateSlot(index)
    local button = CreateFrame("Button", "BuffsmithInnervateButton" .. (index > 1 and index or ""), UIParent, "SecureActionButtonTemplate")
    local slot = { index = index, button = button }
    button:Hide()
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
    visual.icon, visual.border = button.icon, border
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.label = visual:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.label:SetPoint("TOP", visual, "BOTTOM", 0, -3)
    if button.label.SetWordWrap then button.label:SetWordWrap(false) end

    -- Dragging any icon moves the first, and the others are anchored to it.
    button:SetScript("OnDragStart", function()
        if ns.IsCombatLocked() then return end
        self.moving = true
        self.slots[1].button:StartMoving()
    end)
    button:SetScript("OnDragStop", function()
        if not ns.IsCombatLocked() then self:SavePosition() end
    end)
    button:SetScript("OnEnter", function()
        if not ns.db.showTooltip or not (slot.name or self.preview) then return end
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.spellName or SPELL.label)
        GameTooltip:AddLine(slot.name and ("Click: cast on " .. slot.name) or "Nobody in your party to cast it on", 0.85, 0.85, 0.85)
        if slot.tree then GameTooltip:AddLine("Talents: " .. slot.tree:sub(1, 1) .. slot.tree:sub(2):lower(), 0.85, 0.85, 0.85) end
        if not ns.IsCombatLocked() then GameTooltip:AddLine("Drag: move", 0.85, 0.85, 0.85) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return slot
end

function Innervate:Create()
    if self.slots or not self:IsDruid() then return end
    self.slots, self.trees = {}, {}
    for index in ipairs(UNITS) do self.slots[index] = self:CreateSlot(index) end
    self.slots[1].button:SetMovable(true)

    local state = {}
    local events = CreateFrame("Frame")
    self.events = events
    for _, event in ipairs(STATE_EVENTS) do state[event] = true; pcall(events.RegisterEvent, events, event) end
    for _, event in ipairs(LOOK_EVENTS) do pcall(events.RegisterEvent, events, event) end
    -- One listener per party slot: how many units one registration takes
    -- isn't documented.
    for _, unit in ipairs({ "player", unpack(UNITS) }) do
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
    self:Refresh()
    -- Nothing fires when someone comes close enough to inspect, so keep asking
    -- while there's a tree to learn. Each answer refreshes the icons.
    if ns.TARGET == "Camelot" and C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(TALENT_CHECK, function()
            if ns.db.innervate and ns.db.innervateWatch ~= "SELF" and self:Spell() and not ns.IsCombatLocked() then self:Candidates() end
        end)
    end
end

-- ── Settings ───────────────────────────────────────────────────────────────

local KEYS = { "innervate", "innervateTarget", "innervatePercent", "innervateIdleOpacity", "innervateSize",
    "innervateShowName", "innervateWatch", "innervateTalents", "innervateCheckMark", "innervateGrow", "innervateCombatOnly", "innervateLeaveForm" }

function Innervate:BuildOptions(panel, y)
    local UI = ns.HammerCore.UI
    local function get(key) return function() return ns.db[key] end end
    local function set(key) return function(value) ns.db[key] = value; self:Refresh() end end
    local forever = ns.TARGET == "Camelot"
    local function percent(value) return value .. "%" end
    _, y = UI.Header(panel, "Innervate", y, self.ICON)
    _, y = UI.Check(panel, "Offer Innervate", forever and "Brighten an icon when you or a party member runs low on mana, in and out of combat."
        or "Brighten an icon when you or a healer in your party runs low on mana, in and out of combat.", y,
        get("innervate"), function(value)
            ns.db.innervate = value
            self:SetPreview(ns.HammerCore.Settings:IsShown())
        end)
    _, y = UI.Dropdown(panel, "Watch", (forever and "Everyone is one icon for each party member who uses mana." or "Everyone is one icon for each healer in your party.")
        .. " Myself only watches your own mana, even when you're solo, and your Innervate key casts on you.", y,
        { "EVERYONE", "FIRST", "SELF" }, { "Everyone", "First choice only", "Myself only" }, get("innervateWatch"), set("innervateWatch"))
    _, y = UI.DynamicDropdown(panel, "First choice", "Who your Innervate key casts on. Their icon comes first too. "
        .. (forever and "Automatic puts healers first, then casters, then everyone else with mana. It" or "Automatic puts assigned healers first. It")
        .. " takes over when the player you pick isn't in your party.", y,
        function() return self:TargetChoices() end, get("innervateTarget"), set("innervateTarget"))
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("CheckMark") then
        _, y = UI.Check(panel, "Choose in CheckMark", "When CheckMark asks you to mark the party, pick who gets Innervate first in the same window. It stays open until you pick or close it.", y,
            get("innervateCheckMark"), set("innervateCheckMark"))
    end
    if forever then
        _, y = UI.Check(panel, "Check talents", "Inspect nearby priests, druids, shamans and paladins out of combat, so healers and casters come before melee.", y,
            get("innervateTalents"), set("innervateTalents"))
    end
    _, y = UI.Slider(panel, "Offer below", "How low their mana gets before the icon appears. Needs Idle opacity below 100%.", y, 5, 90, 5,
        get("innervatePercent"), set("innervatePercent"), percent)
    _, y = UI.Slider(panel, "Idle opacity", "How visible the icon is until they run low. At 0% it's hidden, and at 100% it looks the same all the time. A hidden icon can still be clicked, so keep it clear of places you click.", y, 0, 100, 5,
        get("innervateIdleOpacity"), set("innervateIdleOpacity"), percent)
    _, y = UI.Slider(panel, "Innervate icon size", nil, y, 24, 96, 2,
        get("innervateSize"), set("innervateSize"), function(value) return value .. " px" end)
    _, y = UI.Dropdown(panel, "Extra icons go", "Which way the other icons line up from the first.", y,
        { "RIGHT", "LEFT", "DOWN", "UP" }, { "Right", "Left", "Down", "Up" }, get("innervateGrow"), set("innervateGrow"))
    _, y = UI.Check(panel, "Player name", "Show who each icon casts on underneath it.", y,
        get("innervateShowName"), set("innervateShowName"))
    _, y = UI.Check(panel, "Only in combat", "Hide the icon between fights.", y,
        get("innervateCombatOnly"), set("innervateCombatOnly"))
    _, y = UI.Check(panel, "Leave cat or bear form", "Drop out of forms that can't cast Innervate. This also happens if you press it while it's on cooldown.", y,
        get("innervateLeaveForm"), set("innervateLeaveForm"))
    y = UI.Columns(panel, 1, y)
    _, y = UI.ActionButton(panel, y, "Re-centre Innervate", function() self:ResetPosition() end,
        "The icons show while settings are open. Drag them wherever you like, or put them back here.")
    _, y = UI.SettingLink(panel, y, "Set an Innervate key", "Key Bindings", "Available")
    _, y = UI.PageReset(panel, y, function()
        for _, key in ipairs(KEYS) do ns.db[key] = ns.defaults[key] end
        self:ResetPosition()
        self:SetPreview(ns.HammerCore.Settings:IsShown())
    end, "Reset Innervate")
    return y
end
