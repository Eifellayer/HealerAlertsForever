-- Messages about the player: low mana, no mana, aggro, low health, death and drinking.
-- The client hides exact health and mana from addons. Each check uses something it still shows.
local _, ns = ...
local read = ns.Read

local PAUSE = 20            -- seconds between two messages of the same kind
local lastSaid = {}

-- Speaks once when a state begins and again only after it ended and the pause is over.
local active = {}
local function report(kind, state)
    if state == nil then return end
    if not state then active[kind] = nil return end
    if active[kind] then return end
    if lastSaid[kind] and GetTime() - lastSaid[kind] < PAUSE then ns.LogSkip(kind, "same message less than 20 s ago") return end
    if ns.Say(kind) then
        active[kind] = true
        lastSaid[kind] = GetTime()
    end
end

-- For messages about a moment instead of a state.
local function sayOnce(kind)
    if lastSaid[kind] and GetTime() - lastSaid[kind] < PAUSE then ns.LogSkip(kind, "same message less than 20 s ago") return end
    if ns.Say(kind) then lastSaid[kind] = GetTime() end
end

------------------------------------------------------------------------
-- mana: can the player still pay for a spell that costs about this share of the full mana?
------------------------------------------------------------------------
local spells                -- { { id, cost }, ... } sorted by cost
local outdated
local function manaCost(id)
    for _, entry in ipairs(read(C_Spell and C_Spell.GetSpellPowerCost, id) or {}) do
        if not ns.IsSecret(entry.type) and not ns.IsSecret(entry.cost)
            and entry.type == ns.MANA and entry.cost > 0 then return entry.cost end
    end
end

local function scanSpells()
    if InCombatLockdown() then return end
    local book = C_SpellBook
    if not book or not book.GetNumSpellBookSkillLines then return end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local future = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
    spells, outdated = {}, nil
    for line = 1, book.GetNumSpellBookSkillLines() do
        local info = book.GetSpellBookSkillLineInfo(line)
        -- Spells of another specialization are listed but cannot be cast.
        if info and not info.offSpecID then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local item = book.GetSpellBookItemInfo(slot, bank)
                if item and item.spellID and not item.isPassive and (not future or item.itemType ~= future) then
                    local cost = manaCost(item.spellID)
                    if cost then spells[#spells + 1] = { id = item.spellID, cost = cost } end
                end
            end
        end
    end
    table.sort(spells, function(a, b) return a.cost < b.cost end)
end
-- A change of form may fire this in combat; the old list stays until it can be read again.
ns.On("SPELLS_CHANGED", function() outdated = true end)
ns.On("PLAYER_LEVEL_UP", function() outdated = true end)

-- true: not enough mana, false: enough, nil: the client does not say (for example in cat form)
local function cannotPay(id)
    local ok, usable, noMana = pcall(C_Spell.IsSpellUsable, id)
    if not ok or ns.IsSecret(usable) or ns.IsSecret(noMana) then return nil end
    if noMana then return true end
    if usable then return false end
end

-- Compares the player's mana with a share of the maximum. Returns nil when it cannot be told.
local function manaBelow(percent)
    local maximum = read(UnitPowerMax, "player", ns.MANA)
    if not maximum or maximum <= 0 then return nil end
    local current = read(UnitPower, "player", ns.MANA)
    if current then return current <= maximum * percent / 100 end

    if not spells or outdated then scanSpells() end
    local wanted, best = maximum * percent / 100, nil
    for _, spell in ipairs(spells or {}) do
        if not best or math.abs(spell.cost - wanted) < math.abs(best.cost - wanted) then
            if cannotPay(spell.id) ~= nil then best = spell end
        end
    end
    -- A spell that is far off the wanted share would report at the wrong time.
    if not best or best.cost < wanted * 0.5 or best.cost > wanted * 1.5 then return nil, best end
    return cannotPay(best.id), best
end

-- No mana: even the cheapest spell is too expensive.
local function manaEmpty()
    local maximum = read(UnitPowerMax, "player", ns.MANA)
    local current = read(UnitPower, "player", ns.MANA)
    if maximum and maximum > 0 and current then return current <= maximum * 0.05 end
    if not spells or outdated then scanSpells() end
    for _, spell in ipairs(spells or {}) do
        local answer = cannotPay(spell.id)
        if answer ~= nil then return answer end
    end
end

------------------------------------------------------------------------
-- aggro
------------------------------------------------------------------------
-- An enemy often looks at a player for one spell only (Mana Burn on a random player, for example), and
-- in a pull the first hit may land anywhere. Only what lasts this long (in seconds) counts as aggro.
local LASTS = {
    threat = 1.2,           -- the client reports the threat, an enemy on the player is in view and it hurts
    noHit = 3,              -- the same, but the player was not hit since, or an enemy has just cast on the player
    target = 2.5,           -- threat is hidden
    unseen = 4,             -- threat without an enemy in view: it may be casting
}
-- An attacker that only casts: the client says that the player was hit but not by whom. So the same enemy
-- has to look at the player all the time, between its casts too, while the player takes several hits.
local CASTER_TIME, CASTER_HITS = 10, 3
local AFTER_CAST = 5        -- seconds after a cast on the player in which the longer time applies
-- An enemy that has cast on the player still looks at the player between two random spells. It stays a
-- caster for this long, unless it keeps hitting after its last spell has landed: then it fights the player.
local CASTER_MEMORY, SPELL_LANDS, MELEE_HITS = 10, 2, 2
local hits = 0              -- hits taken so far
local castBy = {}           -- enemy -> { time, hits }: its last spell on the player, hits when that had landed
ns.On("NAME_PLATE_UNIT_REMOVED", function(unit) if not ns.IsSecret(unit) then castBy[unit] = nil end end)

local function isCaster(key, casting)
    local now = GetTime()
    if casting then castBy[key] = { time = now } return true end
    local last = castBy[key]
    if not last then return false end
    if now - last.time >= SPELL_LANDS then last.hits = last.hits or hits end
    if now - last.time < CASTER_MEMORY and not (last.hits and hits - last.hits >= MELEE_HITS) then return true end
    castBy[key] = nil
    return false
end

local function isCasting(unit)
    for _, info in ipairs({ UnitCastingInfo or false, UnitChannelInfo or false }) do
        local ok, name = pcall(info or type, unit)
        if info and ok and (ns.IsSecret(name) or name ~= nil) then return true end
    end
    return false
end

-- In instances the client may hide whom an enemy looks at; the threat on that enemy then tells the same.
local function looksAtMe(unit)
    local answer = read(UnitIsUnit, unit .. "target", "player")
    if answer ~= nil then return answer end
    local threat = read(UnitThreatSituation, "player", unit)
    if threat then return threat >= 2 end
end

local function enemyOnMe(unit)
    return read(UnitExists, unit) and read(UnitCanAttack, "player", unit) and not read(UnitIsPlayer, unit)
        and looksAtMe(unit) == true
end

-- Enemies that look at the player: those that do not cast as { key, note }, and those that cast.
local function enemiesOnMe(withNameplates)
    local found, casters = {}, {}
    local function look(units)
        for _, unit in ipairs(units) do
            if enemyOnMe(unit) then
                local name = read(UnitName, unit) or "name hidden"
                local key, casting = read(UnitGUID, unit) or unit, isCasting(unit)
                local list = isCaster(key, casting) and casters or found
                list[#list + 1] = { key = key, name = name, casting = casting, note = unit .. ": " .. name }
            end
        end
    end
    -- The client hides which enemy is which. A nameplate stays with its enemy, "target" does not, so the
    -- other names are only used when no nameplate looks at the player.
    local units = {}
    for i = 1, withNameplates and 40 or 0 do units[i] = "nameplate" .. i end
    look(units)
    if found[1] or casters[1] then return found, casters end
    units = { "target" }
    for _, unit in ipairs(ns.GroupUnits()) do units[#units + 1] = unit .. "target" end
    for i = 1, 5 do units[#units + 1] = "boss" .. i end
    look(units)
    return found, casters
end

local lastCast              -- time an enemy was last seen casting on the player
-- What may be aggro right now as { key, note, lasts }, the enemies that cast on the
-- player, and all that look at the player.
local function seesAggro()
    if not read(UnitAffectingCombat, "player") then return {}, {}, {} end
    local ok, status = pcall(UnitThreatSituation, "player")
    local known = ok and not ns.IsSecret(status)
    if known and (status or 0) < 3 then return {}, {}, {} end
    local found, casters = enemiesOnMe(known)
    local looking = {}
    for _, enemy in ipairs(found) do looking[enemy.key] = true end
    for _, enemy in ipairs(casters) do looking[enemy.key] = true end
    for _, enemy in ipairs(casters) do
        if enemy.casting then lastCast = GetTime() end
    end
    if not known then
        for _, enemy in ipairs(found) do
            enemy.lasts, enemy.note = LASTS.target, "threat hidden, " .. enemy.note
        end
        return found, casters, looking
    end
    if found[1] then
        local afterCast = lastCast and GetTime() - lastCast < AFTER_CAST
        -- Each enemy for itself: several that glance at the player in turn are no aggro.
        for _, enemy in ipairs(found) do
            enemy.lasts, enemy.note = LASTS.noHit, "threat 3, " .. enemy.note
            if not afterCast then enemy.hurts = LASTS.threat end
        end
        return found, casters, looking
    end
    if casters[1] then return {}, casters, looking end
    return { { key = "threat", note = "threat 3, no enemy in view", lasts = LASTS.unseen } }, {}, {}
end

local since = {}            -- enemy -> { time, note }: how long each one has been looking at the player
local counted, loggedCaster
local hitsHidden            -- does the client hide what kind of hit it was?
local stays = {}            -- enemy -> { time, hits } since when it looks at the player
ns.On("UNIT_COMBAT", function(unit, action)
    if ns.IsSecret(unit) or unit ~= "player" then return end
    hitsHidden = ns.IsSecret(action)
    if not hitsHidden and action == "WOUND" then hits = hits + 1 end
end)
local function log(line) if ns.MaySpeak() then ns.Log(line) end end
local function forgetAggro() since, stays, counted, loggedCaster = {}, {}, nil, nil end
ns.On("PLAYER_REGEN_ENABLED", function() castBy, lastCast = {}, nil end)

local function hasAggro()
    local now = GetTime()
    local found, casters, looking = seesAggro()
    local caster = casters[1] and casters[1].name
    if counted then
        -- An enemy that stays on the player and casts in between is still the same aggro.
        if found[1] or caster then return true end
        log(("aggro over after %.1f s"):format(now - counted))
        forgetAggro()
        return false
    end
    if caster and caster ~= loggedCaster then log("cast on me, ignored: " .. casters[1].note) end
    loggedCaster = caster
    for key in pairs(stays) do
        if not looking[key] then stays[key] = nil end
    end
    for key in pairs(looking) do stays[key] = stays[key] or { time = now, hits = hits } end
    for _, enemy in ipairs(casters) do
        local stay = stays[enemy.key]
        if not counted and now - stay.time >= CASTER_TIME and hits - stay.hits >= CASTER_HITS then
            counted = stay.time
            log(("AGGRO: %s keeps casting on me, %d hits in %.0f s"):format(enemy.name, hits - stay.hits, now - stay.time))
        end
    end
    local still = {}
    for _, enemy in ipairs(found) do
        local entry = since[enemy.key] or { time = now, note = enemy.note, hits = hits }
        still[enemy.key] = entry
        local lasts = enemy.hurts and hits > entry.hits and enemy.hurts or enemy.lasts
        if not counted and now - entry.time >= lasts then
            counted = entry.time
            log(("AGGRO: %s, %d hits in %.1f s%s"):format(enemy.note, hits - entry.hits, now - entry.time,
                lastCast and (", last cast on me %.0f s ago"):format(now - lastCast) or ""))
        end
    end
    for key, entry in pairs(since) do
        if not still[key] and not counted then
            log(("aggro too short, ignored after %.1f s (%s)"):format(now - entry.time, entry.note))
        end
    end
    since = still
    return counted ~= nil
end

------------------------------------------------------------------------
-- low health: the exact value where the client shows it, otherwise the client's own red warning
------------------------------------------------------------------------
function ns.HealthSource()
    if read(UnitHealth, "player") then return "value" end
    if LowHealthFrame and read(LowHealthFrame.IsShown, LowHealthFrame) ~= nil then
        if read(GetCVarBool, "doNotFlashLowHealthWarning") then return "off" end
        return "warning"
    end
    return "none"
end

local function healthLow()
    local health, maximum = read(UnitHealth, "player"), read(UnitHealthMax, "player")
    if health and maximum and maximum > 0 then return health <= maximum * ns.db.healthPercent / 100 end
    -- The same frame also lights up when the world map covers the screen in combat.
    if WorldMapFrame and read(WorldMapFrame.IsShown, WorldMapFrame) then return nil end
    return LowHealthFrame and read(LowHealthFrame.IsShown, LowHealthFrame)
end

------------------------------------------------------------------------
-- drinking: only between fights, when the client shows the player's own buffs
------------------------------------------------------------------------
local DRINK_SPELL = 430     -- "Drink"; the localized name covers every rank
local DRINK_MIN = 4         -- seconds
local READY_PERCENT = 40    -- below this share of mana the player is not ready
local drinkSince
local function isDrinking()
    if InCombatLockdown() then return false end
    local name = read(C_Spell and C_Spell.GetSpellName, DRINK_SPELL)
    if not name or not (AuraUtil and AuraUtil.FindAuraByName) then return nil end
    return read(AuraUtil.FindAuraByName, name, "player", "HELPFUL") ~= nil
end

------------------------------------------------------------------------
ns.OnTick(function()
    local db = ns.db
    if not db.enabled or not IsInGroup() then return end
    if read(UnitIsDeadOrGhost, "player") then return end
    if db.mana then report("Mana", (manaBelow(db.manaPercent))) end
    if db.empty then report("Empty", manaEmpty()) end
    if db.aggro or db.aggroWords or db.aggroGlow or db.aggroSound then
        local aggro = not ns.IsTank() and hasAggro()
        if db.aggro then report("Aggro", aggro) end
        ns.WarnAggro(aggro and ns.MaySpeak())
    end
    if db.health then report("Health", healthLow()) end
    if db.drink or db.drinkDone then
        local drinking = isDrinking()
        if db.drink then report("Drink", drinking) end
        if drinking then
            drinkSince = drinkSince or GetTime()
        elseif drinking == false and drinkSince then
            -- A sip that was broken off, or a fight, is not worth a message.
            local finished = GetTime() - drinkSince >= DRINK_MIN and not InCombatLockdown()
            drinkSince = nil
            if db.drinkDone and finished and not manaBelow(READY_PERCENT) then sayOnce("DrinkDone") end
        end
    end
end)

ns.On("READY_CHECK", function()
    if not ns.db.ready or read(UnitIsDeadOrGhost, "player") then return end
    if isDrinking() or manaBelow(READY_PERCENT) then sayOnce("Ready") end
end)

ns.On("PLAYER_DEAD", function()
    active.Mana, active.Empty, active.Aggro, active.Health = nil, nil, nil, nil
    forgetAggro()
    ns.WarnAggro(false)
    -- No pause here: a second death shortly after a resurrection matters.
    if ns.db.death then ns.Say("Death") end
end)

-- What the checks see right now, for /haf status.
function ns.StatusLines()
    local _, spell = manaBelow(ns.db.manaPercent)
    local maximum = read(UnitPowerMax, "player", ns.MANA)
    local share = spell and maximum and ("%.0f%%"):format(spell.cost / maximum * 100) or "-"
    local ok, threat = pcall(UnitThreatSituation, "player")
    return {
        "role: " .. tostring(read(UnitGroupRolesAssigned, "player")) .. ", speaking: " .. tostring(ns.MaySpeak()),
        "healer: " .. tostring(ns.IsHealer()) .. ", tank: " .. tostring(ns.IsTank()),
        "mana readable: " .. tostring(read(UnitPower, "player", ns.MANA) ~= nil) .. ", spell used: " .. share,
        "threat readable: " .. tostring(ok and not ns.IsSecret(threat)),
        "target of my target readable: " .. tostring(read(UnitIsUnit, "targettarget", "player") ~= nil)
            .. ", threat on it: " .. tostring(read(UnitThreatSituation, "player", "target")),
        "health source: " .. ns.HealthSource(),
        "chat locked: " .. tostring(ns.ChatLocked()),
    }
end

------------------------------------------------------------------------
-- log: what the client shows and hides, written down without the player typing anything
------------------------------------------------------------------------
local function answer(func, ...)
    if not func then return "missing" end
    local ok, value = pcall(func, ...)
    if not ok then return "error" end
    if ns.IsSecret(value) then return "hidden" end
    return value == nil and "nothing" or "yes"
end

local function anyEnemy()
    local units = { "target", "boss1" }
    for _, unit in ipairs(ns.GroupUnits()) do units[#units + 1] = unit .. "target" end
    for i = 1, 10 do units[#units + 1] = "nameplate" .. i end
    for _, unit in ipairs(units) do
        if read(UnitExists, unit) and read(UnitCanAttack, "player", unit) and not read(UnitIsPlayer, unit) then return unit end
    end
end

local FACTS = { "role", "silent", "chat", "mana", "mana guess", "health", "threat", "hits",
    "enemy", "enemy name", "enemy guid", "enemy looks at", "enemy threat", "enemy cast" }
local function facts()
    local _, spell = manaBelow(ns.db.manaPercent)
    local now = {
        role = (ns.AssignedRole() or "none") .. (ns.IsTank() and " (tank)" or ""),
        silent = ns.WhySilent() or "no",
        chat = ns.ChatLocked() and "locked" or "open",
        mana = answer(UnitPower, "player", ns.MANA),
        ["mana guess"] = spell and "possible" or "no fitting spell",
        health = ns.HealthSource(),
        threat = answer(UnitThreatSituation, "player"),
        hits = hitsHidden ~= nil and (hitsHidden and "hidden" or "yes") or nil,
    }
    local enemy = anyEnemy()
    if enemy then
        now.enemy = enemy:gsub("%d+", "")
        now["enemy name"] = answer(UnitName, enemy)
        now["enemy guid"] = answer(UnitGUID, enemy)
        now["enemy looks at"] = answer(UnitIsUnit, enemy .. "target", "player")
        now["enemy threat"] = answer(UnitThreatSituation, "player", enemy)
        -- Nothing most of the time; worth a note only when the enemy casts.
        local cast = answer(UnitCastingInfo, enemy)
        now["enemy cast"] = cast ~= "nothing" and cast or nil
    end
    return now
end

local EVERY = 2             -- seconds between two looks
local known, lastLook = {}, nil
local function note(where, again)
    if again then known = {} end
    local parts = {}
    local now = facts()
    for _, name in ipairs(FACTS) do
        local value = now[name]
        -- "enemy" only says where the values come from; it is no news on its own.
        if value and value ~= known[name] and (name ~= "enemy" or again) then parts[#parts + 1] = name .. "=" .. value end
        if value then known[name] = value end
    end
    if parts[1] then ns.Log(where .. ": " .. table.concat(parts, ", ")) end
end

local boss
ns.OnTick(function()
    if not ns.db.debug or not IsInGroup() or not read(UnitAffectingCombat, "player") then return end
    if lastLook and GetTime() - lastLook < EVERY then return end
    lastLook = GetTime()
    note(boss and "boss fight" or "fight")
end)

local function place()
    local ok, name, kind, _, difficulty = pcall(GetInstanceInfo)
    if not ok or ns.IsSecret(name) or ns.IsSecret(kind) or ns.IsSecret(difficulty) then return "place hidden" end
    return ("%s (%s, %s)"):format(tostring(name), tostring(kind), tostring(difficulty))
end

ns.On("PLAYER_ENTERING_WORLD", function()
    local version = read(C_AddOns and C_AddOns.GetAddOnMetadata, "HealerAlertsForever", "Version") or "?"
    local off = {}
    for key, value in pairs(ns.DEFAULTS) do
        if type(value) == "boolean" and ns.db[key] == false then off[#off + 1] = key end
    end
    table.sort(off)
    ns.Log(("--- version %s, WoW %s, in %s; off: %s"):format(version, tostring((select(4, GetBuildInfo()))), place(),
        table.concat(off, " ")))
end)
ns.On("PLAYER_REGEN_DISABLED", function()
    if not IsInGroup() then return end
    lastLook, known = nil, {}
    ns.Log("fight begins in " .. place())
end)
ns.On("PLAYER_REGEN_ENABLED", function() if IsInGroup() then ns.Log("fight over") end end)
ns.On("ENCOUNTER_START", function(_, name)
    boss = true
    ns.Log("BOSS begins: " .. (ns.IsSecret(name) and "name hidden" or tostring(name)))
    note("boss fight", true)
end)
ns.On("ENCOUNTER_END", function(_, name, _, _, success)
    boss = nil
    local won = ns.IsSecret(success) and "result hidden" or success == 1 and "won" or "lost"
    ns.Log("BOSS over: " .. (ns.IsSecret(name) and "name hidden" or tostring(name)) .. ", " .. won)
end)
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    ns.On(event, function(addon, func)
        if addon == "HealerAlertsForever" then ns.Log("ERROR: the game refused " .. tostring(func)) end
    end)
end
