-- Small button for groups that assign no roles: switches the messages on and off by hand and shows the state.
-- It stands on its own on the screen and only appears while it is needed.
local _, ns = ...

local german = GetLocale() == "deDE"
local ON = german and "Heiler-Meldungen: AN" or "Healer alerts: ON"
local OFF = german and "Heiler-Meldungen: AUS" or "Healer alerts: OFF"

local button
local function place()
    local at = ns.db.buttonPoint
    button:ClearAllPoints()
    if type(at) == "table" and at[1] then
        button:SetPoint(at[1], UIParent, at[2], at[3], at[4])
    else
        button:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end

local function create()
    button = ns.StyledButton(UIParent, 170, 24, function() ns.db.manualOn = not ns.db.manualOn end,
        function() return ns.db.manualOn end)
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self) self:StartMoving() end)
    button:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relative, x, y = self:GetPoint()
        ns.db.buttonPoint = { point, relative, x, y }
    end)
    ns.OnRefresh(function()
        button.label:SetText(ns.db.manualOn and ON or OFF)
        if ns.db.manualOn then
            button.label:SetTextColor(0.35, 1, 0.35)
        else
            button.label:SetTextColor(0.65, 0.65, 0.65)
        end
    end)
    place()
    ns.Refresh()
end

function ns.ResetRoleButton()
    ns.db.buttonPoint = nil
    if button then place() end
end

ns.OnTick(function()
    local db = ns.db
    local grouped = IsInGroup()
    -- The choice belongs to one group: in the next one the player may have another job.
    if not grouped and db.manualOn and not ns.preview then
        db.manualOn = false
        ns.Refresh()
    end
    local show = db.enabled and db.healerOnly and db.roleButton
        and (ns.preview or grouped and not ns.AssignedRole()
            and (not db.instancesOnly or ns.Read(IsInInstance)))
    if show and not button then create() end
    if button then button:SetShown(show) end
end)
