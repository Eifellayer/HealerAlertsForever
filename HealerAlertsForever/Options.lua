-- Settings window with tabs, opened by /haf or from the game's addon settings.
local _, ns = ...

local german = GetLocale() == "deDE"
local function T(english, deutsch) return german and deutsch or english end

local WIDTH, HEIGHT = 640, 534
local window
local pages, current = {}, 1

------------------------------------------------------------------------
-- building blocks; every part sits at a fixed place of its page
------------------------------------------------------------------------
local function text(page, words, x, y, font, color, width)
    local line = ns.StyledText(page, font or "GameFontHighlight", color or "text")
    line:SetPoint("TOPLEFT", x, y)
    if width then line:SetWidth(width) end
    line:SetText(words)
    return line
end

local function check(page, words, key, x, y, demo)
    local box = ns.StyledCheck(page, function() return ns.db[key] end, function(value)
        ns.db[key] = value
        if value and demo then demo() end
    end)
    box:SetPoint("TOPLEFT", x, y)
    text(page, words, x + 28, y - 3)
end

local function number(page, words, key, unit, x, y, xButtons, isUseful)
    local low, high, step = unpack(ns.LIMITS[key])
    if words then text(page, words, x, y - 4) end
    local function change(by)
        return function() ns.db[key] = math.max(low, math.min(high, ns.db[key] + by)) end
    end
    local minus = ns.StyledButton(page, 24, 22, change(-step))
    minus:SetPoint("TOPLEFT", xButtons, y)
    minus.label:SetText("-")
    local value = text(page, "", xButtons + 30, y - 4)
    value:SetWidth(46)
    value:SetJustifyH("CENTER")
    ns.OnRefresh(function() value:SetText(ns.db[key] .. unit) end)
    local plus = ns.StyledButton(page, 24, 22, change(step))
    plus:SetPoint("TOPLEFT", xButtons + 82, y)
    plus.label:SetText("+")
    if isUseful then
        ns.OnRefresh(function()
            for _, part in ipairs({ minus, value, plus }) do part:SetShown(isUseful()) end
        end)
    end
end

-- A row of buttons, the chosen one is highlighted.
local function choice(page, words, key, values, y)
    text(page, words, 0, y - 4)
    local x = 150
    for _, entry in ipairs(values) do
        local button = ns.StyledButton(page, entry[3], 24, function() ns.db[key] = entry[1] end,
            function() return ns.db[key] == entry[1] end)
        button:SetPoint("TOPLEFT", x, y)
        button.label:SetText(entry[2])
        x = x + entry[3] + 6
    end
end

local function ownText(page, kind, x, y, width)
    local key = "text" .. kind
    local box = ns.StyledFrame("EditBox", page, "small")
    box:SetSize(width, 24)
    box:SetPoint("TOPLEFT", x, y)
    box:SetFontObject("ChatFontNormal")
    box:SetTextInsets(8, 8, 0, 0)
    box:SetAutoFocus(false)
    box:SetMaxBytes(200)
    -- Without an own text the built-in one is shown; typing it again keeps the built-in one.
    ns.OnRefresh(function()
        if not box:HasFocus() then
            box:SetText(ns.BuildText(kind, "{name}"))
            box:SetCursorPosition(0)
        end
    end)
    local function save()
        local typed = box:GetText()
        local own = ns.db[key]
        ns.db[key] = ""
        if typed ~= ns.BuildText(kind, "{name}") then ns.db[key] = typed:match("%S") and typed or "" end
        if own ~= ns.db[key] then ns.Refresh() end
    end
    box:SetScript("OnEditFocusLost", function() save() ns.Refresh() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(ns.BuildText(kind, "{name}"))
        self:ClearFocus()
    end)
end

------------------------------------------------------------------------
-- pages
------------------------------------------------------------------------
local function messageRows(page, rows)
    for i, row in ipairs(rows) do
        local y = -(i - 1) * 34
        check(page, row[3], row[2], 0, y - 2)
        if row[4] then number(page, nil, row[4], " %", 0, y - 1, 126, row[5]) end
        ownText(page, row[1], 250, y, 340)
    end
end

local function messagesPage(page)
    local rows = {
        { "Mana", "mana", T("Low mana", "Wenig Mana"), "manaPercent" },
        { "Empty", "empty", T("Out of mana", "Mana leer") },
        { "Aggro", "aggro", "Aggro" },
        { "Health", "health", T("Low health", "Wenig Leben"), "healthPercent",
            -- The red warning of the game has its own fixed limit.
            function() return ns.HealthSource() == "value" end },
        { "Control", "control", T("Stunned, silenced", "Bewegungsunfähig, gesilenced") },
        { "Death", "death", T("My death", "Mein Tod") },
    }
    messageRows(page, rows)
    local note = text(page, "", 0, -210, "GameFontHighlightSmall", "text", 590)
    ns.OnRefresh(function()
        local source = ns.HealthSource()
        local words = T("Your mana is estimated from your spell costs, the game hides the exact value. ",
            "Dein Mana wird über Zauberkosten geschätzt, das Spiel verbirgt den genauen Wert. ")
        if source == "warning" then
            words = words .. T("Your health is hidden too: the message follows the red warning of the game at about 35 %.",
                "Auch dein Leben ist verborgen: Die Meldung folgt der roten Warnung des Spiels bei etwa 35 %.")
        elseif source == "off" then
            words = words .. T("Low health needs the red low health warning, which is switched off in the game settings.",
                "Für wenig Leben muss die rote Lebenswarnung in den Spieleinstellungen eingeschaltet sein.")
        elseif source == "none" then
            words = words .. T("Low health cannot be detected in this version of the game.",
                "Wenig Leben lässt sich in dieser Fassung des Spiels nicht erkennen.")
        end
        note:SetText(words)
    end)
    choice(page, T("Language", "Sprache"), "language", {
        { "both", "Deutsch / English", 150 }, { "de", "Deutsch", 90 }, { "en", "English", 90 },
    }, -262)
    check(page, T("Only when I am the healer", "Nur wenn ich der Heiler bin"), "healerOnly", 0, -302)
    check(page, T("Only in instances and battlegrounds", "Nur in Instanzen und Schlachtfeldern"), "instancesOnly", 0, -336)
    check(page, T("Icons such as a skull in the chat", "Symbole wie Totenkopf im Chat"), "icons", 300, -336)
    check(page, T("Button in groups without roles", "Knopf in Gruppen ohne Rolle"), "roleButton", 300, -302)
    check(page, T("Start every message with [Healer Alerts]", "Jede Nachricht mit [Healer Alerts] beginnen"), "tag", 0, -370)
    check(page, T("Battlegrounds: only /say", "Schlachtfeld: nur /sagen"), "battlegroundSay", 300, -370)
end

local function morePage(page)
    messageRows(page, {
        { "Resurrect", "resurrect", T("I resurrect someone", "Ich belebe jemanden") },
        { "Innervate", "innervate", T("Innervate on others", "Anregen auf andere") },
        { "Drink", "drink", T("I start drinking", "Ich trinke") },
        { "DrinkDone", "drinkDone", T("Done drinking", "Fertig getrunken") },
        { "Ready", "ready", T("Ready check, low mana", "Bereitschaftscheck ohne Mana") },
    })
    text(page, T("{name} is the player. The ready check message comes below about 40 % mana or while you drink.",
        "{name} ist der Spieler. Beim Bereitschaftscheck kommt die Meldung unter etwa 40 % Mana oder beim Trinken."),
        0, -180, "GameFontHighlightSmall", "text", 590)
    check(page, T("Keep a log to find mistakes (only on this computer)",
        "Protokoll für die Fehlersuche führen (nur auf diesem PC)"), "debug", 0, -220)
    text(page, T("/haf debug shows the last lines, /haf debug clear empties it.",
        "/haf debug zeigt die letzten Zeilen, /haf debug clear leert es."), 28, -246, "GameFontHighlightSmall")
end

local function sightPage(page)
    check(page, T("Report players out of my line of sight", "Spieler ohne Sichtlinie melden"), "sight", 0, 0)
    text(page, T("Works with HealBot, click casting, mouseover macros and your target.",
        "Geht mit HealBot, Klickzaubern, Mouseover-Makros und deinem Ziel."), 28, -28, "GameFontHighlightSmall")
    choice(page, T("Send to", "Senden an"), "sightChannel", {
        { "group", T("Group chat", "Gruppenchat"), 150 }, { "whisper", T("Whisper", "Flüstern"), 120 },
    }, -64)
    number(page, T("Failed casts before the message", "Fehlversuche bis zur Meldung"), "sightAttempts", "", 0, -108, 300)
    number(page, T("Within", "Innerhalb von"), "sightWindow", " s", 0, -140, 300)
    number(page, T("Pause for the same player", "Pause beim selben Spieler"), "sightPause", " s", 0, -172, 300)
    text(page, T("Text ({name} is the player)", "Text ({name} ist der Spieler)"), 0, -218)
    ownText(page, "Sight", 0, -240, 590)
end

local function warningPage(page)
    text(page, T("Only you see and hear this when you get aggro in a group.",
        "Das siehst und hörst nur du, wenn du in einer Gruppe Aggro bekommst."), 0, 0, "GameFontHighlightSmall")
    -- Switching one on shows what it does.
    check(page, T("Red screen edge", "Roter Bildschirmrand"), "aggroGlow", 0, -30, ns.ShowGlow)
    check(page, T("Words on the screen", "Schrift auf dem Bildschirm"), "aggroWords", 300, -30, function() ns.ShowAggroText(3) end)
    check(page, T("Sound", "Ton"), "aggroSound", 0, -64, function() ns.PlayWarning() end)

    local problem
    local function play()
        problem = not ns.PlayWarning()
    end
    local function step(by) return function() ns.StepSound(by) play() end end
    text(page, T("Sound to play", "Welcher Ton"), 0, -112)
    local back = ns.StyledButton(page, 28, 24, step(-1))
    back:SetPoint("TOPLEFT", 150, -108)
    back.label:SetText("<")
    local name = text(page, "", 184, -112, nil, nil, 220)
    name:SetJustifyH("CENTER")
    local forward = ns.StyledButton(page, 28, 24, step(1))
    forward:SetPoint("TOPLEFT", 410, -108)
    forward.label:SetText(">")
    local listen = ns.StyledButton(page, 130, 24, play)
    listen:SetPoint("TOPLEFT", 460, -108)
    listen.label:SetText(T("Listen", "Anhören"))
    local missing = text(page, "", 150, -142, "GameFontHighlightSmall", "text", 440)
    ns.OnRefresh(function()
        local chosen, place, count = ns.SoundName()
        name:SetText(chosen .. " (" .. place .. "/" .. count .. ")")
        missing:SetText(problem and T("This sound could not be played. Another one is used instead.",
            "Dieser Ton ließ sich nicht abspielen. Stattdessen kommt ein anderer aus der Liste.") or "")
    end)

    text(page, T("Use a sound of your own:", "Einen eigenen Ton verwenden:"), 0, -190)
    text(page, T("1. Close WoW and create the folder HealerAlertsSounds in Interface\\AddOns.",
        "1. Schließ WoW und lege in Interface\\AddOns den Ordner HealerAlertsSounds an."), 0, -214, "GameFontHighlightSmall")
    text(page, T("2. Put your file there and name it alarm.ogg or alarm.mp3.",
        "2. Leg deine Datei hinein und nenne sie alarm.ogg oder alarm.mp3."), 0, -234, "GameFontHighlightSmall")
    text(page, T("3. Start WoW and choose \"My own file\" above.",
        "3. Starte WoW und wähle oben „Meine eigene Datei“."), 0, -254, "GameFontHighlightSmall")
end

local function windowPage(page)
    check(page, T("Show the mana of my group", "Mana meiner Gruppe anzeigen"), "manaWindow", 0, 0)
    choice(page, T("Players", "Spieler"), "windowWho", {
        { "mana", T("Everyone with mana", "Alle mit Mana"), 170 }, { "healers", T("Healers only", "Nur Heiler"), 130 },
    }, -40)
    number(page, T("Size", "Größe"), "windowScale", " %", 0, -84, 150)
    check(page, T("Lock the position", "Position sperren"), "windowLocked", 0, -124)
    text(page, T("Drag the window with the left mouse button.", "Zieh das Fenster mit der linken Maustaste."),
        28, -152, "GameFontHighlightSmall")
    local reset = ns.StyledButton(page, 180, 26, function() ns.ResetWindow() ns.ResetRoleButton() end)
    reset:SetPoint("TOPLEFT", 0, -184)
    reset.label:SetText(T("Back to the middle", "Zurück in die Mitte"))
end

local function stylePage(page)
    choice(page, T("Style", "Stil"), "style", {
        { "auto", T("Like the game", "Wie das Spiel"), 120 }, { "classic", T("Classic", "Klassisch"), 100 },
        { "modern", "Modern", 100 }, { "class", T("Class color", "Klassenfarbe"), 110 },
    }, 0)
    text(page, T("\"Like the game\" is classic in WoW Forever and modern in Retail.",
        "„Wie das Spiel“ ist in WoW Forever klassisch und in Retail modern."), 0, -40, "GameFontHighlightSmall")
    check(page, T("Healer Alerts Forever switched on", "Healer Alerts Forever eingeschaltet"), "enabled", 0, -80)
    text(page, T("/haf opens this window, /haf off and /haf on switch all messages.",
        "/haf öffnet dieses Fenster, /haf aus und /haf an schalten alle Meldungen."),
        28, -108, "GameFontHighlightSmall", "text", 560)
end

------------------------------------------------------------------------
-- window
------------------------------------------------------------------------
local function createOptions()
    window = ns.StyledFrame("Frame", UIParent, "panel")
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER", 0, 0)
    window:SetFrameStrata("DIALOG")
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetScript("OnHide", function() ns.preview = false end)
    text(window, "Healer Alerts Forever", 25, -22, "GameFontNormalLarge", "title")
    local close = ns.StyledButton(window, 26, 26, function() window:Hide() end)
    close:SetPoint("TOPLEFT", WIDTH - 48, -18)
    close.label:SetText("x")

    local tabs = {
        { T("Messages", "Meldungen"), messagesPage }, { T("More", "Weitere"), morePage },
        { T("Line of sight", "Sichtlinie"), sightPage },
        { T("Warning", "Warnung"), warningPage },
        { T("Mana window", "Mana-Fenster"), windowPage }, { T("Look", "Aussehen"), stylePage },
    }
    for i, tab in ipairs(tabs) do
        local button = ns.StyledButton(window, 94, 28, function() current = i end, function() return current == i end)
        button:SetPoint("TOPLEFT", 25 + (i - 1) * 99.2, -56)
        button.label:SetText(tab[1])
        local page = CreateFrame("Frame", nil, window)
        page:SetPoint("TOPLEFT", 25, -104)
        page:SetSize(WIDTH - 50, HEIGHT - 124)
        tab[2](page)
        pages[i] = page
    end
    ns.OnRefresh(function() for i, page in ipairs(pages) do page:SetShown(i == current) end end)
    window:Hide()
end

function ns.ToggleOptions()
    if not window then createOptions() end
    local show = not window:IsShown()
    ns.preview = show
    window:SetShown(show)
    ns.Refresh()
end
HealerAlertsForever_OnCompartmentClick = ns.ToggleOptions

-- A page in the game's own settings that leads here.
ns.On("ADDON_LOADED", function(name)
    if name ~= "HealerAlertsForever" or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(220, 26)
    button:SetPoint("TOPLEFT", 16, -16)
    button:SetText(T("Open Healer Alerts Forever", "Healer Alerts Forever öffnen"))
    button:SetScript("OnClick", ns.ToggleOptions)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "Healer Alerts Forever"))
end)

SLASH_HEALERALERTSFOREVER1 = "/haf"
SLASH_HEALERALERTSFOREVER2 = "/healeralerts"
SlashCmdList["HEALERALERTSFOREVER"] = function(input)
    input = (input or ""):lower():match("^%s*(.-)%s*$")
    if input == "debug clear" then
        wipe(ns.db.debugLog)
        print("Healer Alerts Forever: " .. T("log emptied", "Protokoll geleert"))
    elseif input == "debug" then
        local log = ns.db.debugLog
        print("Healer Alerts Forever: " .. (ns.db.debug and T("log", "Protokoll") or T("log is off", "Protokoll ist aus"))
            .. " (" .. #log .. ")")
        for i = math.max(1, #log - 14), #log do print(log[i]) end
    elseif input == "status" then
        for _, line in ipairs(ns.StatusLines()) do print("Healer Alerts Forever: " .. line) end
    elseif input == "on" or input == "an" or input == "off" or input == "aus" then
        ns.db.enabled = input == "on" or input == "an"
        ns.Refresh()
        print("Healer Alerts Forever: " .. (ns.db.enabled and T("on", "an") or T("off", "aus")))
    else
        ns.ToggleOptions()
    end
end
