-- The warning sounds to choose from: sounds of the game, soft sounds of this addon, one file of the
-- player's own, and whatever other addons share through LibSharedMedia (used only if it is there).
local _, ns = ...

local german = GetLocale() == "deDE"
local function T(english, deutsch) return german and deutsch or english end

local FOLDER = "Interface\\AddOns\\HealerAlertsForever\\Sounds\\"
-- A folder of its own, because an update replaces everything in the addon's folder.
local OWN_FILE = "Interface\\AddOns\\HealerAlertsSounds\\alarm"
local CHANNEL = "Master"

-- The sounds of the ping system have no name in SOUNDKIT, only their number.
local PING = {
    { 233590, T("Ping: notice", "Ping: Hinweis") },
    { 233595, T("Ping: warning", "Ping: Warnung") },
    { 233592, T("Ping: assist", "Ping: Hilfe") },
    { 233594, T("Ping: on my way", "Ping: Unterwegs") },
    { 233593, T("Ping: attack", "Ping: Angriff") },
}
local GAME = {
    { "RAID_WARNING", T("Raid warning", "Schlachtzugswarnung") },
    { "READY_CHECK", T("Ready check", "Bereitschaftscheck") },
    { "RAID_BOSS_EMOTE_WARNING", T("Boss warning", "Bosswarnung") },
    { "UI_RAID_BOSS_WHISPER_WARNING", T("Boss whisper", "Bossflüstern") },
    { "ALARM_CLOCK_WARNING_2", T("Alarm clock 1", "Wecker 1") },
    { "ALARM_CLOCK_WARNING_3", T("Alarm clock 2", "Wecker 2") },
    { "MAP_PING", T("Map ping", "Kartensignal") },
}
local ADDON = {
    { "SoftGong", T("Soft gong", "Sanfter Gong") },
    { "SoftBell", T("Soft bell", "Weiche Glocke") },
    { "SoftPulse", T("Soft pulse", "Gedämpfter Puls") },
}

local function playKit(id)
    local ok, willPlay = pcall(PlaySound, id, CHANNEL)
    return ok and willPlay
end

local function playFile(path)
    local ok, willPlay = pcall(PlaySoundFile, path, CHANNEL)
    return ok and willPlay
end

-- Every entry: key for the settings, name for the player, function that plays it.
local function list()
    local sounds = {}
    local function add(key, name, play) sounds[#sounds + 1] = { key = key, name = name, play = play } end
    for _, entry in ipairs(PING) do
        add("ping:" .. entry[1], entry[2], function() return playKit(entry[1]) end)
    end
    for _, entry in ipairs(GAME) do
        local id = SOUNDKIT and SOUNDKIT[entry[1]]
        if id then
            add("game:" .. entry[1], entry[2], function() return playKit(id) end)
        end
    end
    for _, entry in ipairs(ADDON) do
        add("addon:" .. entry[1], entry[2], function() return playFile(FOLDER .. entry[1] .. ".ogg") end)
    end
    add("own", T("My own file", "Meine eigene Datei"), function()
        return playFile(OWN_FILE .. ".ogg") or playFile(OWN_FILE .. ".mp3")
    end)
    local media = LibStub and LibStub("LibSharedMedia-3.0", true)
    if media then
        for _, name in ipairs(media:List("sound")) do
            if name ~= "None" then
                add("shared:" .. name, name, function() return playFile(media:Fetch("sound", name)) end)
            end
        end
    end
    return sounds
end

local function find(sounds)
    for i, sound in ipairs(sounds) do
        if sound.key == ns.db.aggroSoundKey then return i end
    end
end

-- Name of the chosen sound and its place in the list.
function ns.SoundName()
    local sounds = list()
    local i = find(sounds) or 1
    return sounds[i].name, i, #sounds
end

function ns.StepSound(by)
    local sounds = list()
    local i = ((find(sounds) or 1) - 1 + by) % #sounds + 1
    ns.db.aggroSoundKey = sounds[i].key
end

-- Plays the chosen sound. Returns false when it is missing; the first one that works is heard
-- instead, so that a warning is never lost.
function ns.PlayWarning()
    local sounds = list()
    local i = find(sounds)
    if i and sounds[i].play() then return true end
    for _, sound in ipairs(sounds) do
        if sound.play() then break end
    end
    return false
end
