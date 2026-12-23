-- Messages about the player's own casts on others: resurrection and Innervate.
local _, ns = ...

local VALID = 12            -- seconds a cast that was sent may take until it starts or lands
local PAUSE = 20            -- seconds between two messages about the same player

-- One spell per name is enough: ranks share the name, and the name is looked up in the client's language.
local SPELLS = {
    { "Innervate", 29166 },
    { "Resurrect", 2006, 7328, 2008, 20484, 50769, 115178, 361227 },
    { "ResurrectAll", 212036, 212040, 212048, 212051, 212056, 361178 },
}

local function spellName(id) return ns.Read(C_Spell and C_Spell.GetSpellName, id) end

local kinds
local function kindOf(spell)
    if not spell or ns.IsSecret(spell) then return nil end
    if not kinds then
        kinds = {}
        for _, entry in ipairs(SPELLS) do
            for i = 2, #entry do
                kinds[entry[i]] = entry[1]
                local name = spellName(entry[i])
                if name then kinds[name] = entry[1] end
            end
        end
    end
    return kinds[spell] or kinds[spellName(spell) or 0]
end

local pending               -- { kind, name, time } of the cast that was sent last
local lastTold = {}

local function tell()
    local cast = pending
    pending = nil
    if GetTime() - cast.time > VALID then return end
    local key = cast.kind .. (cast.name or "")
    if lastTold[key] and GetTime() - lastTold[key] < PAUSE then ns.LogSkip(cast.kind, "same player less than 20 s ago") return end
    local said
    if cast.kind == "Innervate" then
        said = ns.db.innervate and cast.name and ns.Say("Innervate", cast.name)
    elseif ns.db.resurrect then
        local variant = cast.kind == "ResurrectAll" and "ResurrectAll" or not cast.name and "ResurrectSomeone" or nil
        said = ns.Say("Resurrect", cast.name, nil, variant)
    end
    if said then lastTold[key] = GetTime() end
end

ns.On("UNIT_SPELLCAST_SENT", function(unit, _, _, spell)
    if unit ~= "player" then return end
    local kind = kindOf(spell)
    pending = kind and { kind = kind, name = kind ~= "ResurrectAll" and ns.LastRecipient() or nil, time = GetTime() }
end)
-- A resurrection is told when the cast begins, so that nobody else starts one on the same player.
ns.On("UNIT_SPELLCAST_START", function(unit)
    if unit == "player" and pending and pending.kind ~= "Innervate" then tell() end
end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
    if unit == "player" and pending and kindOf(spell) == pending.kind then tell() end
end)
