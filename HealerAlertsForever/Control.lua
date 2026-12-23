-- Message when the player is stunned, silenced, rooted and so on.
-- WoW Forever may hide the kind of effect; then one text that fits all of them is sent.
local _, ns = ...

local PAUSE = 20            -- seconds between two messages with the same text
local PAUSE_OTHER = 8       -- seconds until a different effect may be reported
-- What the client calls the effect, and the text for it (see Locale.lua).
local KINDS = {
    STUN = "ControlStun", STUN_MECHANIC = "ControlStun",
    SILENCE = "ControlSilence", PACIFYSILENCE = "ControlSilence", SCHOOL_INTERRUPT = "ControlSilence",
    ROOT = "ControlRoot",
    FEAR = "ControlFear", FEAR_MECHANIC = "ControlFear", HORROR = "ControlFear",
}
-- These do not keep anyone from healing.
local HARMLESS = { DISARM = true, PACIFY = true, TAUNT = true }

local lastSaid, lastText
ns.On("LOSS_OF_CONTROL_ADDED", function(unit, index)
    if ns.IsSecret(unit) or (unit and unit ~= "player") or not ns.db.control then return end
    local kind
    local data = not ns.IsSecret(index) and index and ns.Read(C_LossOfControl and C_LossOfControl.GetActiveLossOfControlData, index)
    if type(data) == "table" and not ns.IsSecret(data.locType) then kind = data.locType end
    if kind and HARMLESS[kind] then ns.LogSkip("Control", kind .. " does not stop healing") return end
    local variant = kind and KINDS[kind] or nil
    local text = ns.BuildText("Control", nil, variant)
    if lastSaid and GetTime() - lastSaid < (text == lastText and PAUSE or PAUSE_OTHER) then
        ns.LogSkip("Control", "said something a moment ago (" .. (kind or "kind hidden") .. ")")
        return
    end
    if ns.Say("Control", nil, nil, variant) then lastSaid, lastText = GetTime(), text end
end)
