-- Small window with the mana of the group. Bars and percent texts accept the hidden values directly,
-- so they stay right in combat although the addon itself never learns the numbers.
local _, ns = ...
local read = ns.Read

local MAX_ROWS, ROW_HEIGHT, WIDTH = 10, 18, 190
local MANA_CLASSES = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true, MAGE = true, WARLOCK = true,
    HUNTER = true, EVOKER = true, MONK = true }
local HEALERS = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true, MONK = true, EVOKER = true }

local window, title
local rows = {}

local function createRow(index)
    local bar = CreateFrame("StatusBar", nil, window)
    bar:SetSize(WIDTH - 20, ROW_HEIGHT - 2)
    bar:SetPoint("TOPLEFT", 10, -26 - (index - 1) * ROW_HEIGHT)
    bar.back = bar:CreateTexture(nil, "BACKGROUND")
    bar.back:SetAllPoints()
    bar.back:SetColorTexture(0, 0, 0, 0.5)
    bar.name = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.name:SetPoint("LEFT", 5, 0)
    bar.value = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.value:SetPoint("RIGHT", -5, 0)
    rows[index] = bar
end

local function applyStyle()
    if not window then return end
    local style = ns.Style()
    window:SetScale(ns.db.windowScale / 100)
    for _, bar in ipairs(rows) do
        bar:SetStatusBarTexture(style.bar)
        bar:SetStatusBarColor(0.16, 0.42, 0.95)
    end
end

local function createWindow()
    window = ns.StyledFrame("Frame", UIParent, "small")
    window:SetSize(WIDTH, 40)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) if not ns.db.windowLocked then self:StartMoving() end end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        ns.db.windowPoint = { point, relative, x, y }
    end)
    title = ns.StyledText(window, "GameFontNormalSmall", "title")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText("Mana")
    for i = 1, MAX_ROWS do createRow(i) end
    ns.PlaceWindow()
    ns.OnRefresh(applyStyle)
    ns.Refresh()
end

function ns.PlaceWindow()
    if not window then return end
    local place = ns.db.windowPoint
    window:ClearAllPoints()
    if type(place) == "table" and place[1] then
        window:SetPoint(place[1], UIParent, place[2], place[3], place[4])
    else
        window:SetPoint("CENTER", UIParent, "CENTER", -320, 60)
    end
end

function ns.ResetWindow()
    ns.db.windowPoint = nil
    ns.PlaceWindow()
end

local function wanted(unit)
    if not read(UnitExists, unit) then return false end
    local ok, _, class = pcall(UnitClass, unit)
    if not ok or ns.IsSecret(class) then return false end
    if ns.db.windowWho == "healers" then
        local role = read(UnitGroupRolesAssigned, unit)
        if role and role ~= "NONE" then return role == "HEALER" end
        return HEALERS[class] == true
    end
    return MANA_CLASSES[class] == true
end

local function fill(bar, unit)
    local name = read(UnitName, unit) or "?"
    bar.name:SetText(name)
    local _, class = UnitClass(unit)
    local color = not ns.IsSecret(class) and RAID_CLASS_COLORS[class]
    if color then bar.name:SetTextColor(color.r, color.g, color.b) end
    -- These values may be hidden: pass them on without looking at them.
    pcall(function()
        bar:SetMinMaxValues(0, UnitPowerMax(unit, ns.MANA))
        bar:SetValue(UnitPower(unit, ns.MANA))
    end)
    if read(UnitIsDeadOrGhost, unit) then
        bar.value:SetText(DEAD or "Dead")
        return
    end
    local ok = UnitPowerPercent and CurveConstants and pcall(function()
        bar.value:SetFormattedText("%.0f%%", UnitPowerPercent(unit, ns.MANA, true, CurveConstants.ScaleTo100))
    end)
    if not ok then bar.value:SetText("") end
end

ns.preview = false          -- shown while the settings are open, so it can be moved without a group
ns.OnTick(function()
    local db = ns.db
    local show = db.enabled and db.manaWindow and (ns.preview or IsInGroup())
    if not show then
        if window then window:Hide() end
        return
    end
    if not window then createWindow() end
    local units = IsInRaid() and ns.GroupUnits() or { "player", "party1", "party2", "party3", "party4" }
    local used = 0
    for _, unit in ipairs(units) do
        if used < MAX_ROWS and wanted(unit) then
            used = used + 1
            fill(rows[used], unit)
            rows[used]:Show()
        end
    end
    for i = used + 1, MAX_ROWS do rows[i]:Hide() end
    window:SetHeight(34 + used * ROW_HEIGHT)
    window:EnableMouse(not db.windowLocked)
    window:SetShown(used > 0 or ns.preview)
end)
