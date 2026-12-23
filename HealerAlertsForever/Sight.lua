-- Line of sight: after several failed casts on the same player, tell the group who is out of sight.
-- Works with every way of casting: unit frames with click casting, mouseover macros and the target.
local _, ns = ...
local isSecret, read = ns.IsSecret, ns.Read

local SENT_VALID = 1.5      -- seconds the recipient of the last cast stays valid

local attempts = {}         -- name -> times of the failed casts
local lastTold = {}         -- name -> time of the last message
local lastCast              -- { name, spell, time } of the last cast the player tried

-- Short name for the text, full name (with realm) for whispers.
local function groupMember(unit)
    if type(unit) ~= "string" or isSecret(unit) then return nil end
    if not read(UnitExists, unit) or not read(UnitIsPlayer, unit) then return nil end
    if read(UnitIsUnit, unit, "player") then return nil end
    if not (read(UnitInParty, unit) or read(UnitInRaid, unit)) then return nil end
    local ok, name, realm = pcall(UnitName, unit)
    if not ok or isSecret(name) or isSecret(realm) or not name then return nil end
    return name, (realm and realm ~= "") and (name .. "-" .. realm) or name
end

function ns.GroupUnits()
    local units = {}
    local raid = IsInRaid()
    for i = 1, raid and 40 or 4 do units[i] = (raid and "raid" or "party") .. i end
    return units
end

-- The client reports a name for each cast; match it with the group.
local function fromLastCast()
    if not lastCast or not lastCast.name or GetTime() - lastCast.time > SENT_VALID then return nil end
    for _, unit in ipairs(ns.GroupUnits()) do
        local short, full = groupMember(unit)
        if short and (lastCast.name == short or lastCast.name == full) then return short, full end
    end
end

-- Unit frames store their unit as an attribute; the unit may sit on a parent frame.
local function fromFrameUnderMouse()
    local foci = read(GetMouseFoci)
    local frame = type(foci) == "table" and foci[1] or nil
    for _ = 1, 3 do
        if not frame or read(frame.IsForbidden, frame) then return nil end
        local unit = frame.GetAttribute and read(frame.GetAttribute, frame, "unit")
        if unit then return groupMember(unit) end
        frame = frame.GetParent and read(frame.GetParent, frame)
    end
end

local function findPlayer()
    local short, full = fromLastCast()
    if not short then short, full = fromFrameUnderMouse() end
    if not short then short, full = groupMember("mouseover") end
    if not short then short, full = groupMember("target") end
    return short, full
end

-- Who the cast that was just sent is for; nil for the player and for strangers.
function ns.LastRecipient()
    if lastCast and lastCast.name then return (fromLastCast()) end
    return (findPlayer())
end

local function wasAttack()
    if not lastCast or not lastCast.spell or GetTime() - lastCast.time > SENT_VALID then return false end
    return read(C_Spell and C_Spell.IsSpellHarmful, lastCast.spell) == true
end

ns.On("UNIT_SPELLCAST_SENT", function(unit, name, _, spell)
    if unit ~= "player" then return end
    lastCast = {
        name = not isSecret(name) and name ~= "" and name or nil,
        spell = not isSecret(spell) and spell or nil,
        time = GetTime(),
    }
end)

ns.On("UI_ERROR_MESSAGE", function(_, message)
    if message == nil or isSecret(message) then return end
    if message ~= SPELL_FAILED_LINE_OF_SIGHT and message ~= ERR_LINE_OF_SIGHT then return end
    local db = ns.db
    if not db.sight or not ns.MaySpeak() or wasAttack() then return end
    local short, full = findPlayer()
    if not short then ns.LogSkip("Sight", "no group member found for the failed cast") return end

    local now = GetTime()
    local recent = {}
    for _, time in ipairs(attempts[full] or {}) do
        if now - time <= db.sightWindow then recent[#recent + 1] = time end
    end
    recent[#recent + 1] = now
    attempts[full] = recent

    if #recent < db.sightAttempts then
        ns.LogSkip("Sight", ("failed cast %d of %d on %s"):format(#recent, db.sightAttempts, short), 5)
        return
    end
    if lastTold[full] and now - lastTold[full] < db.sightPause then ns.LogSkip("Sight", "told about " .. short .. " a moment ago") return end
    if ns.Say("Sight", short, db.sightChannel == "whisper" and full or nil) then
        lastTold[full] = now
        attempts[full] = nil
    end
end)
