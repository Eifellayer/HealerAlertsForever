-- Window styles. "classic" follows the old menus, "modern" the flat new ones, "class" adds the class colour.
local _, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"

local CLASSIC = {
    panel = {
        backdrop = {
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", tile = true, tileSize = 32,
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        },
        color = { 1, 1, 1, 1 }, border = { 1, 1, 1, 1 },
    },
    small = {
        backdrop = {
            bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        },
        color = { 0.05, 0.04, 0.03, 0.85 }, border = { 0.65, 0.55, 0.35, 1 },
    },
    button = { color = { 0.42, 0.05, 0.03, 1 }, hover = { 0.60, 0.09, 0.05, 1 }, active = { 0.25, 0.19, 0.08, 1 } },
    title = { 1, 0.82, 0 }, text = { 1, 1, 1 }, accent = { 1, 0.82, 0 }, buttonText = { 1, 0.82, 0 },
    bar = "Interface\\TargetingFrame\\UI-StatusBar",
}

local FLAT = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
local function modern(accent)
    local r, g, b = accent[1], accent[2], accent[3]
    return {
        panel = { backdrop = FLAT, color = { 0.06, 0.07, 0.09, 0.96 }, border = { r * 0.6, g * 0.6, b * 0.6, 1 } },
        small = { backdrop = FLAT, color = { 0.11, 0.12, 0.15, 0.95 }, border = { 0.25, 0.27, 0.32, 1 } },
        button = { color = { 0.15, 0.17, 0.21, 1 }, hover = { 0.22, 0.25, 0.31, 1 },
            active = { r * 0.35, g * 0.35, b * 0.35, 1 } },
        title = { 1, 1, 1 }, text = { 0.86, 0.88, 0.92 }, accent = accent, buttonText = { 0.92, 0.94, 0.97 },
        bar = WHITE,
    }
end

-- Forever and Classic have the old menus, their interface numbers are below 100000.
function ns.AutoStyle()
    return (select(4, GetBuildInfo())) >= 100000 and "modern" or "classic"
end

function ns.Style()
    local name = ns.db.style == "auto" and ns.AutoStyle() or ns.db.style
    if name == "classic" then return CLASSIC end
    if name == "class" then
        local color = RAID_CLASS_COLORS[select(2, UnitClass("player"))]
        return modern({ color.r, color.g, color.b })
    end
    return modern({ 0.25, 0.68, 0.95 })
end

-- Every styled part repaints itself when the style changes.
local function paint(frame, look)
    frame:SetBackdrop(look.backdrop)
    frame:SetBackdropColor(unpack(look.color))
    frame:SetBackdropBorderColor(unpack(look.border))
end

function ns.StyledFrame(kind, parent, look)
    local frame = CreateFrame(kind, nil, parent, "BackdropTemplate")
    ns.OnRefresh(function() paint(frame, ns.Style()[look]) end)
    return frame
end

function ns.StyledText(parent, font, color)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    ns.OnRefresh(function() text:SetTextColor(unpack(ns.Style()[color])) end)
    return text
end

function ns.StyledButton(parent, width, height, onClick, isActive)
    local button = ns.StyledFrame("Button", parent, "small")
    button:SetSize(width, height)
    button.label = ns.StyledText(button, "GameFontNormal", "buttonText")
    button.label:SetPoint("CENTER", 0, 0)
    local function color(hover)
        local look = ns.Style().button
        button:SetBackdropColor(unpack(isActive and isActive() and look.active or hover and look.hover or look.color))
    end
    ns.OnRefresh(function() color(false) end)
    button:SetScript("OnEnter", function() color(true) end)
    button:SetScript("OnLeave", function() color(false) end)
    button:SetScript("OnClick", function() onClick() ns.Refresh() end)
    return button
end

function ns.StyledCheck(parent, get, set)
    local button = ns.StyledFrame("Button", parent, "small")
    button:SetSize(20, 20)
    local mark = button:CreateTexture(nil, "OVERLAY")
    ns.OnRefresh(function()
        local style = ns.Style()
        mark:ClearAllPoints()
        if style == CLASSIC then
            mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            mark:SetVertexColor(1, 1, 1)
            mark:SetPoint("TOPLEFT", -3, 3)
            mark:SetPoint("BOTTOMRIGHT", 3, -3)
        else
            mark:SetTexture(WHITE)
            mark:SetVertexColor(unpack(style.accent))
            mark:SetPoint("TOPLEFT", 5, -5)
            mark:SetPoint("BOTTOMRIGHT", -5, 5)
        end
        mark:SetShown(get())
    end)
    button:SetScript("OnClick", function() set(not get()) ns.Refresh() end)
    return button
end
