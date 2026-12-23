-- Warning for the player alone when they get aggro: a red edge around the screen and a sound.
-- It needs no chat, so it also works while the game blocks messages.
local _, ns = ...

local PAUSE = 4             -- seconds between two warnings, for aggro that jumps back and forth
local PULSES, PULSE = 2, 0.8
local EDGE = 130            -- how far the red reaches into the screen

local glow
local function createGlow()
    glow = CreateFrame("Frame", nil, UIParent)
    glow:SetAllPoints(UIParent)
    glow:SetFrameStrata("BACKGROUND")
    local red, clear = CreateColor(1, 0, 0, 0.75), CreateColor(1, 0, 0, 0)
    local function edge(from, to, direction, first, last)
        local side = glow:CreateTexture(nil, "BACKGROUND")
        side:SetTexture("Interface\\Buttons\\WHITE8X8")
        side:SetPoint(from)
        side:SetPoint(to)
        side:SetSize(EDGE, EDGE)
        side:SetGradient(direction, first, last)
    end
    -- A horizontal gradient runs from left to right, a vertical one from bottom to top.
    edge("TOPLEFT", "BOTTOMLEFT", "HORIZONTAL", red, clear)
    edge("TOPRIGHT", "BOTTOMRIGHT", "HORIZONTAL", clear, red)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", "VERTICAL", red, clear)
    edge("TOPLEFT", "TOPRIGHT", "VERTICAL", clear, red)
    glow:SetScript("OnUpdate", function(self, elapsed)
        self.time = self.time + elapsed
        if self.time >= PULSES * PULSE then self:Hide() return end
        self:SetAlpha(math.sin(self.time % PULSE / PULSE * math.pi))
    end)
end

function ns.ShowGlow()
    if not glow then createGlow() end
    glow.time = 0
    glow:SetAlpha(0)
    glow:Show()
end

-- Words between two skulls, for as long as the aggro lasts.
local SKULL = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0|t"
local words
function ns.ShowAggroText(seconds)
    if not words then
        words = CreateFrame("Frame", nil, UIParent)
        words:SetSize(500, 50)
        words:SetPoint("CENTER", UIParent, "CENTER", 0, 230)
        words:SetFrameStrata("HIGH")
        words.text = words:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        words.text:SetFont(STANDARD_TEXT_FONT, 28, "OUTLINE")
        words.text:SetPoint("CENTER", 0, 0)
        words.text:SetTextColor(1, 0.12, 0.08)
        words.text:SetText(SKULL .. (GetLocale() == "deDE" and " Du hast Aggro! " or " You have aggro! ") .. SKULL)
        words:SetScript("OnUpdate", function(self, elapsed)
            self.left = self.left - elapsed
            if self.left <= 0 then self:Hide() end
        end)
    end
    words.left = seconds
    words:Show()
end

local had, lastWarned = false, nil
function ns.WarnAggro(state)
    local begins = state and not had
    had = state
    -- Every check renews the words; without a renewal they go away by themselves.
    if state and ns.db.aggroWords then ns.ShowAggroText(1) elseif words and not state then words:Hide() end
    if not begins or (lastWarned and GetTime() - lastWarned < PAUSE) then return end
    lastWarned = GetTime()
    if ns.db.aggroGlow then ns.ShowGlow() end
    if ns.db.aggroSound then ns.PlayWarning() end
end
