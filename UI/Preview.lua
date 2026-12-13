local addonName, ns = ...

-- A non-secure stand-in for the bar, so the player can see its layout while
-- nothing is actually missing. It shares ns.Layout with the live bar but never
-- touches Actions:Configure, Visibility:Apply or a secure template: a preview
-- that armed real actions could cast something on click, and would leave those
-- attributes behind when it closed.

ns.Preview = { icons = {} }
local Preview = ns.Preview

local QUESTION_MARK = 134400
local WELL_FED = 136000
local BORDER = { 0.78, 0.59, 0.20, 0.9 }

local SAMPLE_ICONS = {
    "Interface\\Icons\\Spell_Holy_WordFortitude",
    "Interface\\Icons\\Spell_Holy_MagicalSentry",
    "Interface\\Icons\\Spell_Nature_Regeneration",
}
local MIN_SAMPLES = 3

-- Real self-buffs come first so the preview looks like the player's own bar,
-- then generic stand-ins pad it to a minimum. A class with nothing known, or
-- a character with everything already active, still gets a full test bar.
function Preview:Items()
    local items, mainIcons, subIcons = {}, {}, {}
    for index, buff in ipairs(ns.KnownSelfBuffs()) do
        if index > MIN_SAMPLES then break end
        items[#items + 1] = {}
        mainIcons[#mainIcons + 1] = buff.icon or QUESTION_MARK
    end
    for index = #mainIcons + 1, MIN_SAMPLES do
        items[#items + 1] = {}
        mainIcons[#mainIcons + 1] = SAMPLE_ICONS[index]
    end

    local choices = ns.Inventory and ns.Inventory:Choices("food") or {}
    -- The flyout is always drawn here, dimmed, so its reach is visible without
    -- having to hover; the live bar only opens it while the mouse is over it.
    local alternatives = ns.db.maxAlternatives
    items[#items + 1] = { subs = alternatives }
    mainIcons[#mainIcons + 1] = choices[1] and choices[1].icon or WELL_FED
    for index = 1, alternatives do
        local choice = choices[index + 1]
        subIcons[#subIcons + 1] = choice and choice.icon or WELL_FED
    end

    if ns.db.showPartyCoverage then
        items[#items + 1] = {}
        mainIcons[#mainIcons + 1] = QUESTION_MARK
    end
    return items, mainIcons, subIcons
end

function Preview:Create()
    if self.frame then return self.frame end
    local frame = CreateFrame("Frame", "BuffsmithPreview", UIParent, "BackdropTemplate")
    -- Above the settings window (DIALOG): the bar's saved spot is near screen
    -- centre, exactly where settings opens, so a MEDIUM preview sat hidden behind it.
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(false)
    frame:SetMovable(true)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0, 0, 0, 0.35)
    frame:SetBackdropBorderColor(unpack(BORDER))
    frame:SetAlpha(0.85)

    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 16, 3)
    label:SetText("PREVIEW")
    label:SetTextColor(unpack(BORDER))
    self.label = label

    self.handle = ns.Handle.Attach(frame, "BuffsmithPreviewHandle", {
        title = "Buffsmith preview",
        dragHint = function() return Preview.settingsMode and "Drag: move the preview; near settings to snap" or "Drag: move the bar" end,
        onMoved = function() Preview:ApplyLivePosition() end,
    })

    self.frame = frame
    if ns.Offscreen then ns.Offscreen:Watch(frame) end
    self.dock = ns.HC.Settings:PreviewDock(frame, {
        getPoint = function() return ns.db.previewSettingsPoint or { "TOPLEFT", "TOPLEFT", 40, -120 } end,
        setPoint = function(point) ns.db.previewSettingsPoint = point end,
        canDrag = function() return self.settingsMode and not ns.IsCombatLocked() end,
        isActive = function() return self.settingsMode == true end,
    })
    local startDrag, stopDrag = self.handle:GetScript("OnDragStart"), self.handle:GetScript("OnDragStop")
    self.handle:SetScript("OnDragStart", function(...)
        if ns.IsCombatLocked() then return end
        self.dragMode = self.settingsMode and "settings" or "screen"
        if self.dragMode == "settings" then
            if self.dock:BeginDrag() == false then self.dragMode = nil end
        else startDrag(...) end
    end)
    self.handle:SetScript("OnDragStop", function(...)
        local mode = self.dragMode
        self.dragMode = nil
        if mode == "settings" then self.dock:EndDrag()
        elseif mode == "screen" then stopDrag(...) end
    end)
    self:ApplyPosition()
    frame:Hide()
    return frame
end

function Preview:Acquire(index)
    local frame = self.icons[index]
    if not frame then
        frame = CreateFrame("Frame", nil, self.frame)
        frame:EnableMouse(false)
        frame.icon = frame:CreateTexture(nil, "ARTWORK")
        frame.icon:SetAllPoints()
        self.icons[index] = frame
    end
    return frame
end

function Preview:ApplyPosition()
    if not self.frame then return end
    if self.settingsMode then
        self.dock:Refresh()
        return
    end
    local point = ns.db.palettePoint
    self.frame:ClearAllPoints()
    self.frame:SetPoint(point[1], UIParent, point[2], point[3], point[4])
end

-- The player drags whichever of the two is on screen, so a preview drag has to
-- carry the live bar with it or the bar would not move until the next reload.
function Preview:ApplyLivePosition()
    if ns.IsCombatLocked() then return end
    local bar = ns.Palette and ns.Palette.frame
    if not bar then return end
    local point = ns.db.palettePoint
    bar:ClearAllPoints()
    bar:SetPoint(point[1], UIParent, point[2], point[3], point[4])
end

function Preview:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    self:ApplyPosition()
    for _, icon in ipairs(self.icons) do icon:Hide() end

    -- Outside settings, the preview shares the live bar position and would
    -- draw two sets of icons, so the preview keeps only its outline and lets
    -- the real bar show through.
    local bar = ns.Palette and ns.Palette.frame
    local bare = not self.settingsMode and bar and bar:IsShown()
    if bare then
        for _, icon in ipairs(self.icons) do ns.HC.Masque.Clear(icon) end
        self.frame:SetSize(math.max(bar:GetWidth(), 8), math.max(bar:GetHeight(), 8))
        self.label:SetText("PREVIEW — live bar shown")
        return
    end

    self.label:SetText("PREVIEW")
    local items, mainIcons, subIcons = self:Items()
    local vertical = ns.db.orientation == "VERTICAL"
    local layout = ns.Layout.Compute(items, {
        mainSize = ns.db.iconSize,
        vertical = vertical,
        flyout = ns.Palette.FlyoutSide(self.frame, vertical),
    })
    local index = 0
    for position, placement in ipairs(layout.mains) do
        index = index + 1
        local icon = self:Acquire(index)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", placement.x, placement.y)
        icon:SetSize(placement.size, placement.size)
        ns.Palette:Style(icon, placement.size)
        icon.icon:SetTexture(mainIcons[position])
        icon:SetAlpha(1)
        icon:Show()
    end
    for position, placement in ipairs(layout.subs) do
        index = index + 1
        local icon = self:Acquire(index)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", placement.x, placement.y)
        icon:SetSize(placement.size, placement.size)
        ns.Palette:Style(icon, placement.size)
        icon.icon:SetTexture(subIcons[position])
        icon:SetAlpha(0.55)
        icon:Show()
    end
    for unused = index + 1, #self.icons do ns.HC.Masque.Clear(self.icons[unused]) end
    self.frame:SetSize(layout.width, layout.height)
    if self.settingsMode then self.dock:Refresh() end
end

function Preview:CancelDrag()
    if self.dragMode then self.frame:StopMovingOrSizing() end
    self.dragMode = nil
end

function Preview:Show()
    if ns.IsCombatLocked() then return end
    self:Create()
    local settingsMode = ns.HC.Settings:IsShown()
    if self.settingsMode ~= settingsMode then
        self:CancelDrag()
        self.frame:Hide()
    end
    self.settingsMode = settingsMode
    self.frame:SetClampedToScreen(settingsMode)
    if self.settingsMode then self.dock:Restore() else self:ApplyPosition() end
    self.frame:Show()
    self.handle:Show()
    self:Refresh()
    if ns.Offscreen then ns.Offscreen:Queue("preview shown") end
end

function Preview:Hide()
    if not self.frame then return end
    self:CancelDrag()
    self.frame:Hide()
    for _, icon in ipairs(self.icons) do ns.HC.Masque.Clear(icon) end
    self.settingsMode = false
end

function Preview:Toggle()
    if self.frame and self.frame:IsShown() then self:Hide() else self:Show() end
end

function Preview:IsShown()
    return self.frame ~= nil and self.frame:IsShown()
end
