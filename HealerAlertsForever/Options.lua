-- Settings window with tabs, opened by /haf or from the game's addon settings.
local _, ns = ...

local L = ns.L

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

-- A button with the chosen entry; a click opens the list of all entries below it. Only one list is open at a time.
local openList
local function closeList()
    if openList then openList:Hide() end
    openList = nil
end

local function list(page, key, values, x, y, width)
    local menu
    local button = ns.StyledButton(page, width, 24, function()
        local open = openList == menu
        closeList()
        if not open then
            menu:Show()
            openList = menu
        end
    end)
    button:SetPoint("TOPLEFT", x, y)
    ns.OnRefresh(function()
        for _, entry in ipairs(values) do
            if entry[1] == ns.db[key] then button.label:SetText(entry[2] .. "  v") end
        end
    end)
    menu = ns.StyledFrame("Frame", page, "small")
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:EnableMouse(true)
    menu:SetSize(width, #values * 22 + 8)
    -- It opens upwards, there is more room above than below.
    menu:SetPoint("TOPLEFT", x, y + #values * 22 + 10)
    for i, entry in ipairs(values) do
        local row = ns.StyledButton(menu, width - 8, 22, function()
            ns.db[key] = entry[1]
            closeList()
        end, function() return ns.db[key] == entry[1] end)
        row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
        row.label:SetText(entry[2])
    end
    -- Nothing of the page may shine through.
    ns.OnRefresh(function()
        local color = ns.Style().small.color
        menu:SetBackdropColor(color[1], color[2], color[3], 1)
    end)
    menu:Hide()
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
        { "Mana", "mana", L("Low mana"), "manaPercent" },
        { "Empty", "empty", L("Out of mana") },
        { "Aggro", "aggro", L("Aggro") },
        { "Health", "health", L("Low health"), "healthPercent",
            -- The red warning of the game has its own fixed limit.
            function() return ns.HealthSource() == "value" end },
        { "Control", "control", L("Stunned, silenced") },
        { "Death", "death", L("My death") },
    }
    messageRows(page, rows)
    local note = text(page, "", 0, -210, "GameFontHighlightSmall", "text", 590)
    ns.OnRefresh(function()
        local source = ns.HealthSource()
        local words = L("Your mana is estimated from your spell costs, the game hides the exact value.")
        if source == "warning" then
            words = words .. " " .. L("Your health is hidden too: the message follows the red warning of the game at about 35 %.")
        elseif source == "off" then
            words = words .. " " .. L("Low health needs the red low health warning, which is switched off in the game settings.")
        elseif source == "none" then
            words = words .. " " .. L("Low health cannot be detected in this version of the game.")
        end
        note:SetText(words)
    end)
    local first = { { "auto", L("Automatic") .. " (" .. ns.LanguageName(ns.GAME_LANGUAGE) .. ")" } }
    local second = { { "none", L("Only one language") } }
    for _, language in ipairs(ns.LANGUAGES) do
        first[#first + 1] = language
        second[#second + 1] = language
    end
    text(page, L("Languages"), 0, -266)
    list(page, "language", first, 126, -262, 226)
    list(page, "language2", second, 364, -262, 226)
    check(page, L("Only when I am the healer"), "healerOnly", 0, -302)
    check(page, L("Only in instances and battlegrounds"), "instancesOnly", 0, -336)
    check(page, L("Icons such as a skull in the chat"), "icons", 300, -336)
    check(page, L("Button in groups without roles"), "roleButton", 300, -302)
    check(page, L("Start with [Healer Alerts]"), "tag", 0, -370)
    check(page, L("Battlegrounds: only /say"), "battlegroundSay", 300, -370)
end

local function morePage(page)
    messageRows(page, {
        { "Resurrect", "resurrect", L("I resurrect someone") },
        { "Innervate", "innervate", L("Innervate on others") },
        { "Drink", "drink", L("I start drinking") },
        { "DrinkDone", "drinkDone", L("Done drinking") },
        { "Ready", "ready", L("Ready check, low mana") },
    })
    text(page, L("{name} is the player. The ready check message comes below about 40 % mana or while you drink."),
        0, -180, "GameFontHighlightSmall", "text", 590)
    check(page, L("Keep a log to find mistakes (only on this computer)"), "debug", 0, -220)
    text(page, L("/haf debug shows the last lines, /haf debug clear empties it."), 28, -246, "GameFontHighlightSmall")
end

local function sightPage(page)
    check(page, L("Report players out of my line of sight"), "sight", 0, 0)
    text(page, L("Works with HealBot, click casting, mouseover macros and your target."), 28, -28, "GameFontHighlightSmall")
    choice(page, L("Send to"), "sightChannel", {
        { "group", L("Group chat"), 150 }, { "whisper", L("Whisper"), 120 },
    }, -64)
    number(page, L("Failed casts before the message"), "sightAttempts", "", 0, -108, 300)
    number(page, L("Within"), "sightWindow", " s", 0, -140, 300)
    number(page, L("Pause for the same player"), "sightPause", " s", 0, -172, 300)
    text(page, L("Text ({name} is the player)"), 0, -218)
    ownText(page, "Sight", 0, -240, 590)
end

local function warningPage(page)
    text(page, L("Only you see and hear this when you get aggro in a group."), 0, 0, "GameFontHighlightSmall")
    -- Switching one on shows what it does.
    check(page, L("Red screen edge"), "aggroGlow", 0, -30, ns.ShowGlow)
    check(page, L("Words on the screen"), "aggroWords", 300, -30, function() ns.ShowAggroText(3) end)
    check(page, L("Sound"), "aggroSound", 0, -64, function() ns.PlayWarning() end)

    local problem
    local function play()
        problem = not ns.PlayWarning()
    end
    local function step(by) return function() ns.StepSound(by) play() end end
    text(page, L("Sound to play"), 0, -112)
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
    listen.label:SetText(L("Listen"))
    local missing = text(page, "", 150, -142, "GameFontHighlightSmall", "text", 440)
    ns.OnRefresh(function()
        local chosen, place, count = ns.SoundName()
        name:SetText(chosen .. " (" .. place .. "/" .. count .. ")")
        missing:SetText(problem and L("This sound could not be played. Another one is used instead.") or "")
    end)

    text(page, L("Use a sound of your own:"), 0, -190)
    text(page, L("1. Close WoW and create the folder HealerAlertsSounds in Interface\\AddOns."), 0, -214, "GameFontHighlightSmall")
    text(page, L("2. Put your file there and name it alarm.ogg or alarm.mp3."), 0, -234, "GameFontHighlightSmall")
    text(page, L("3. Start WoW and choose \"My own file\" above."), 0, -254, "GameFontHighlightSmall")
end

local function windowPage(page)
    check(page, L("Show the mana of my group"), "manaWindow", 0, 0)
    choice(page, L("Players"), "windowWho", {
        { "mana", L("Everyone with mana"), 170 }, { "healers", L("Healers only"), 130 },
    }, -40)
    number(page, L("Size"), "windowScale", " %", 0, -84, 150)
    check(page, L("Lock the position"), "windowLocked", 0, -124)
    text(page, L("Drag the window with the left mouse button."),
        28, -152, "GameFontHighlightSmall")
    local reset = ns.StyledButton(page, 180, 26, function() ns.ResetWindow() ns.ResetRoleButton() end)
    reset:SetPoint("TOPLEFT", 0, -184)
    reset.label:SetText(L("Back to the middle"))
end

local function stylePage(page)
    choice(page, L("Style"), "style", {
        { "auto", L("Like the game"), 120 }, { "classic", L("Classic"), 100 },
        { "modern", L("Modern"), 100 }, { "class", L("Class color"), 110 },
    }, 0)
    text(page, L("\"Like the game\" is classic in WoW Forever and modern in Retail."), 0, -40, "GameFontHighlightSmall")
    check(page, L("Healer Alerts Forever switched on"), "enabled", 0, -80)
    text(page, L("/haf opens this window, /haf off and /haf on switch all messages."),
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
    window:SetScript("OnHide", function() ns.preview = false closeList() end)
    text(window, "Healer Alerts Forever", 25, -22, "GameFontNormalLarge", "title")
    local close = ns.StyledButton(window, 26, 26, function() window:Hide() end)
    close:SetPoint("TOPLEFT", WIDTH - 48, -18)
    close.label:SetText("x")

    local tabs = {
        { L("Messages"), messagesPage }, { L("More"), morePage },
        { L("Line of sight"), sightPage },
        { L("Warning"), warningPage },
        { L("Mana window"), windowPage }, { L("Look"), stylePage },
    }
    for i, tab in ipairs(tabs) do
        local button = ns.StyledButton(window, 94, 28, function() current = i closeList() end, function() return current == i end)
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
    button:SetText(L("Open Healer Alerts Forever"))
    button:SetScript("OnClick", ns.ToggleOptions)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "Healer Alerts Forever"))
end)

SLASH_HEALERALERTSFOREVER1 = "/haf"
SLASH_HEALERALERTSFOREVER2 = "/healeralerts"
SlashCmdList["HEALERALERTSFOREVER"] = function(input)
    input = (input or ""):lower():match("^%s*(.-)%s*$")
    if input == "debug clear" then
        wipe(ns.db.debugLog)
        print("Healer Alerts Forever: " .. L("log emptied"))
    elseif input == "debug" then
        local log = ns.db.debugLog
        print("Healer Alerts Forever: " .. (ns.db.debug and L("log") or L("log is off"))
            .. " (" .. #log .. ")")
        for i = math.max(1, #log - 14), #log do print(log[i]) end
    elseif input == "status" then
        for _, line in ipairs(ns.StatusLines()) do print("Healer Alerts Forever: " .. line) end
    elseif input == "on" or input == "an" or input == "off" or input == "aus" then
        ns.db.enabled = input == "on" or input == "an"
        ns.Refresh()
        print("Healer Alerts Forever: " .. (ns.db.enabled and L("on") or L("off")))
    else
        ns.ToggleOptions()
    end
end
