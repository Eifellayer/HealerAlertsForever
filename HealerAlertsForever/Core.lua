-- Healer Alerts Forever core: settings, reading hidden values safely, and sending messages to the group.
local _, ns = ...

ns.DEFAULTS = {
    enabled = true,
    language = "both",          -- "both", "de" or "en"
    healerOnly = true,          -- stay quiet while the player has another role
    debug = false, debugLog = {},  -- what the addon saw and did, for bug reports; stays on this computer
    icons = true,               -- raid target icon in front of the urgent messages
    aggroWords = false,         -- words on the own screen while the player has aggro
    roleButton = true,          -- button for groups without assigned roles
    manualOn = false,           -- what that button is set to
    instancesOnly = true,       -- dungeons, raids, battlegrounds and arenas
    battlegroundSay = true,     -- battlegrounds: only /say, nothing in the battleground, raid or party chat
    tag = true,                 -- start every message with the short name of the addon
    style = "auto",             -- "auto", "classic", "modern" or "class"

    sight = true, sightChannel = "group", sightAttempts = 3, sightWindow = 4, sightPause = 20,
    mana = true, manaPercent = 20,
    empty = false,
    aggro = true, aggroGlow = true, aggroSound = true, aggroSoundKey = "ping:233590",
    health = true, healthPercent = 35,
    death = true,
    control = true,
    drink = false, drinkDone = false, ready = true, resurrect = true, innervate = true,

    manaWindow = false, windowWho = "mana", windowLocked = false, windowScale = 100,

    -- The player's own wording; empty means the built-in text.
    textSight = "", textMana = "", textEmpty = "", textAggro = "", textHealth = "", textDeath = "", textControl = "", textDrink = "",
    textDrinkDone = "", textReady = "", textResurrect = "", textInnervate = "",
}

ns.LIMITS = {
    sightAttempts = { 1, 10, 1 }, sightWindow = { 1, 15, 1 }, sightPause = { 5, 120, 5 },
    manaPercent = { 10, 60, 5 }, healthPercent = { 10, 80, 5 }, windowScale = { 60, 200, 10 },
}

ns.TEXTS = {
    Sight = { de = "{name}: außer Sicht", en = "{name}: Out of line of sight" },
    Mana = { de = "Wenig Mana", en = "Low mana" },
    Empty = { de = "Kein Mana mehr", en = "Out of mana" },
    Aggro = { de = "Aggro auf mir", en = "Aggro on me" },
    Health = { de = "Wenig Leben", en = "Low health" },
    Death = { de = "Heiler tot", en = "Healer down" },
    Control = { de = "Bin im CC oder gesilenced", en = "CC'd or silenced" },
    ControlStun = { de = "Betäubt", en = "Stunned" },
    ControlSilence = { de = "Gesilenced, keine Heilung", en = "Silenced, no heals" },
    ControlRoot = { de = "Bewegungsunfähig", en = "Rooted" },
    ControlFear = { de = "In Furcht", en = "Feared" },
    Drink = { de = "Trinke kurz", en = "Drinking" },
    DrinkDone = { de = "Fertig getrunken", en = "Done drinking" },
    Ready = { de = "Brauche noch Mana", en = "Need more mana" },
    Resurrect = { de = "{name}: Wiederbelebung läuft", en = "{name}: Resurrecting you" },
    ResurrectSomeone = { de = "Wiederbelebung läuft", en = "Resurrecting" },
    ResurrectAll = { de = "Wiederbelebung für alle", en = "Mass resurrection" },
    Innervate = { de = "{name}: Anregen auf dir", en = "{name}: Innervate on you" },
}

ns.TAG = "[Healer Alerts] "
local MAX_BYTES = 255           -- chat message limit
local MANA = 0                  -- Enum.PowerType.Mana
ns.MANA = MANA

function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end
local isSecret = ns.IsSecret

-- Returns nil when the call fails or the client hides the value.
function ns.Read(func, ...)
    if not func then return nil end
    local ok, value = pcall(func, ...)
    if not ok or isSecret(value) then return nil end
    return value
end
local read = ns.Read

------------------------------------------------------------------------
-- events
------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}
function ns.On(event, func)
    if not handlers[event] then
        handlers[event] = {}
        -- Not every client knows every event.
        pcall(frame.RegisterEvent, frame, event)
    end
    table.insert(handlers[event], func)
end
frame:SetScript("OnEvent", function(_, event, ...)
    if not ns.db and event ~= "ADDON_LOADED" then return end
    for _, func in ipairs(handlers[event]) do ns.Guard(event, func, ...) end
end)

-- Notes a mistake of the addon in the log and hands it on to the client as usual.
function ns.Guard(where, func, ...)
    local ok, problem = pcall(func, ...)
    if ok then return end
    if ns.db then ns.Log("ERROR in " .. where .. ": " .. tostring(problem)) end
    local handler = geterrorhandler and geterrorhandler() or error
    handler(problem)
end

-- Functions that run several times a second while the addon is loaded.
local tickers = {}
function ns.OnTick(func) tickers[#tickers + 1] = func end

------------------------------------------------------------------------
-- settings
------------------------------------------------------------------------
local refreshers = {}
function ns.OnRefresh(func) refreshers[#refreshers + 1] = func end
function ns.Refresh() for _, func in ipairs(refreshers) do func() end end

-- Defaults that changed later also reach settings saved before; everything else stays as chosen.
local SETTINGS = 6      -- raise it together with a new line in upgrade()
local function upgrade(db)
    local from = type(db.settings) == "number" and db.settings or 1
    if from < 2 then db.instancesOnly, db.drinkDone = true, false end
    if from < 4 then db.icons = true end
    if from < 5 and db.sightPause == 15 then db.sightPause = 20 end
    db.settings = SETTINGS
end

local LOG_LINES = 1000      -- about 100 KB
function ns.Log(line)
    if not ns.db.debug then return end
    local log = ns.db.debugLog
    log[#log + 1] = (date and date("%d.%m. %H:%M:%S") or "") .. " " .. line
    while #log > LOG_LINES do table.remove(log, 1) end
end

-- Why a message stayed away. The checks run all the time, so the same reason is noted once per period.
local skipped = {}
function ns.LogSkip(kind, reason, period)
    if not ns.db.debug or not IsInGroup() then return end
    local key = kind .. reason
    local last = skipped[key]
    if last and GetTime() - last < (period or 20) then return end
    skipped[key] = GetTime()
    ns.Log(kind .. " not sent: " .. reason)
end

function ns.LoadSettings()
    if type(HealerAlertsForeverDB) ~= "table" then HealerAlertsForeverDB = {} end
    upgrade(HealerAlertsForeverDB)
    for key, value in pairs(ns.DEFAULTS) do
        if type(HealerAlertsForeverDB[key]) ~= type(value) then HealerAlertsForeverDB[key] = type(value) == "table" and {} or value end
    end
    ns.db = HealerAlertsForeverDB
end

ns.On("ADDON_LOADED", function(name)
    if name ~= "HealerAlertsForever" then return end
    ns.LoadSettings()
    ns.Refresh()
    C_Timer.NewTicker(0.4, function() for _, func in ipairs(tickers) do ns.Guard("tick", func) end end)
end)

------------------------------------------------------------------------
-- who am I
------------------------------------------------------------------------
local function inBearForm()
    local form = read(GetShapeshiftFormID)
    return form == 5 or form == 8
end

function ns.IsTank()
    if read(UnitGroupRolesAssigned, "player") == "TANK" then return true end
    return select(2, UnitClass("player")) == "DRUID" and inBearForm()
end

-- The role the group gave to the player; nil when there is none.
function ns.AssignedRole()
    local role = read(UnitGroupRolesAssigned, "player")
    return role ~= "NONE" and role or nil
end

function ns.IsHealer()
    local role = ns.AssignedRole()
    if role then return role == "HEALER" end
    return ns.db.manualOn       -- the button on the screen
end

------------------------------------------------------------------------
-- sending
------------------------------------------------------------------------
function ns.ChatLocked()
    local check = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not check then return false end
    local ok, locked = pcall(check)
    return not ok or isSecret(locked) or locked == true
end

local function onBattleground()
    local ok, _, kind = pcall(IsInInstance)
    return ok and not isSecret(kind) and kind == "pvp"
end

local function groupChannel()
    -- Addons may use /say without a key press only in instances, and a battleground is one.
    if ns.db.battlegroundSay and onBattleground() then return "SAY" end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

-- variant names a more exact built-in text; the player's own wording always wins.
function ns.BuildText(kind, name, variant, icon)
    local text = ns.db["text" .. kind]
    icon = icon and not text:find("{rt%d}") and icon or ""
    if not text:match("%S") then
        local built = ns.TEXTS[variant or kind]
        text = built[ns.db.language]
        if not text then
            -- Name the player only once when both languages are used.
            text = built.de .. " / " .. built.en:gsub("^{name}: ", "")
        end
    end
    return icon .. (text:gsub("{name}", function() return name or "" end))
end

-- The chat turns {rt8} into a skull, {rt7} into a red cross and {rt6} into a blue square.
local ICONS = { Aggro = "{rt8} ", Health = "{rt8} ", Death = "{rt8} ", Sight = "{rt7} ", Mana = "{rt6} ", Empty = "{rt6} " }

-- Why the addon is silent as a whole; nil when it may speak.
function ns.WhySilent()
    local db = ns.db
    if not db.enabled then return "addon switched off" end
    if not IsInGroup() then return "not in a group" end
    if db.healerOnly and not ns.IsHealer() then return "role is " .. (ns.AssignedRole() or "not assigned") end
    if db.instancesOnly and not read(IsInInstance) then return "outside of instances" end
end
function ns.MaySpeak() return ns.WhySilent() == nil end

local lastSent              -- text of the last message, to see whether it shows up in the chat
-- Sends one message; whisperTo is only used for whispers. Returns true when the client took it.
function ns.Say(kind, name, whisperTo, variant)
    local why = ns.WhySilent()
    if why then ns.LogSkip(kind, why, 300) return false end
    if ns.ChatLocked() then ns.LogSkip(kind, "the game locks the chat") return false end
    local text = ns.BuildText(kind, name, variant, ns.db.icons and ICONS[kind])
    if #text > MAX_BYTES then text = ns.BuildText(kind, name, variant) end
    -- A long own text goes out without the short name rather than not at all.
    if ns.db.tag and #ns.TAG + #text <= MAX_BYTES then text = ns.TAG .. text end
    local channel = groupChannel()
    if whisperTo and channel ~= "SAY" then channel = "WHISPER" else whisperTo = nil end
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    if not channel or not send or #text > MAX_BYTES then ns.LogSkip(kind, "no channel or text too long") return false end
    lastSent = text
    local sent = pcall(send, text, channel, nil, whisperTo)
    ns.Log(kind .. (sent and " sent to " or " refused by ") .. channel .. ": " .. text)
    return sent
end

for _, event in ipairs({ "SAY", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }) do
    ns.On("CHAT_MSG_" .. event, function(text)
        if not lastSent or isSecret(text) or text ~= lastSent then return end
        lastSent = nil
        ns.Log("message showed up in the chat")
    end)
end
