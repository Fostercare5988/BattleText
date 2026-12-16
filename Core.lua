-- BattleText: your own fight as text that scrolls up beside your character
-- (hits on you on the left, your hits on the right, notices above) and a few
-- short alerts. Its pages are in ClassicAPI's Settings window (AddOn Options, or /bt).
-- Doc headings are ClassicAPI's docs/api; "FrameXML" is the client's own code.
if not CLASSIC_API_VERSION then error("BattleText needs ClassicAPI.", 0) end
if not GetNampowerVersion then error("BattleText needs NamPower.", 0) end

local _, BT = ...
BattleTextDB = BattleTextDB or {} -- restored first: LoadSavedVariablesFirst
local db = BattleTextDB

-- Claude's choices, and Parting's for the mana rows Claude has none of. 1.1.0
-- brings back what MSBT lets a player choose (the user, 2026-11-29), each at the
-- look 1.0 had; the cooldown notices are new and wait to be turned on.
BT.DEFAULTS = { enabled = true, minimap = true,
    size = 20, speed = 75, font = "INTER", icons = true,
    inMelee = true, inSpells = true, inDots = true, inMisses = true, inHeals = true, inHots = true,
    outMelee = true, outSpells = true, outDots = true, outMisses = true, outHeals = true, outHots = true,
    throttleDots = 0, throttleHots = 0, throttlePower = 0,
    minDamage = 0, minHeals = 0, minPower = 0, numbers = "plain", overkill = false, merge = true, hideOverheals = true,
    tailAbsorb = true, tailBlock = true, tailResist = true, tailCrushing = true, tailGlancing = true, tailOverheal = true,
    auras = true, combat = true, power = true, combo = true, progress = true, honor = true, kills = true, extras = true,
    loot = false, lootQuality = 1, money = false, emotes = false, enemyBuffs = false,
    manaGains = true, alertWindfury = true, alertLowHealth = false, alertLowMana = true,
    alertClearcasting = true, alertReady = true, alertCooldowns = false, cooldownMin = 3,
    lowHealth = 40, lowMana = 35 }
-- Kept beside the page's keys: the areas' places, the minimap button's angle and
-- the hidden spells (Filters.lua).
local OWNED = { areas = "table", minimapAngle = "number", filters = "table", spells = "table", kinds = "table",
    triggers = "table", profile = "string" }
-- The BattleText window's tabs (Window.lua): key, tab, the main page's button,
-- its tooltip and the /bt word that opens it.
BT.TABS = {
    { "lines", "Lines", "Each line", "Each kind of line on or off, its area, text, colour, sizes and pop.", "lines" },
    { "areas", "Areas", "Areas", "Your own areas, and each area's path, side, height, speed, font, size, outline "
        .. "and crits.", "areas" },
    { "hidden", "Hidden spells", "Hidden spells", "Spells whose lines never show, everywhere or only in your hits, "
        .. "hits on you or notices.", "filters" },
    { "spells", "Spells", "Spells", "A spell's own seconds to collect its lines, Never merge, and a name to show.",
        "spells" },
    { "triggers", "Triggers", "Triggers", "Lines of your own: when an aura comes or goes, health or power falls, "
        .. "a spell lights up, you dodge or crit, or your target casts; with their text, colour, area and sound.",
        "triggers" },
    { "profiles", "Profiles", "Profiles", "Named sets of every setting: switch between them, copy one, or move one "
        .. "to another account as a line of text.", "profiles" },
}
BT.watch = {} -- the triggers by when (Triggers.lua); Combat.lua asks it before BT.Fire
-- The sounds a line or trigger can play: files the 1.12.1 client has (read in its
-- sound.MPQ and patch.MPQ, 2026-12-06), played by PlaySoundFile.
BT.SOUNDS = {
    { "raid", "Raid warning", "Sound\\Interface\\RaidWarning.wav" },
    { "ready", "Ready check", "Sound\\Interface\\ReadyCheck.wav" },
    { "pvp", "PvP warning", "Sound\\Interface\\PVPWarning.wav" },
    { "ping", "Map ping", "Sound\\Interface\\MapPing.wav" },
    { "whisper", "Whisper", "Sound\\Interface\\iTellMessage.wav" },
    { "friend", "Friend online", "Sound\\Interface\\FriendJoin.wav" },
    { "levelup", "Level up", "Sound\\Interface\\LevelUp.wav" },
    { "gems", "Gems", "Sound\\Interface\\PickUp\\PutDownGems.wav" },
    { "bell", "Bell", "Sound\\Doodad\\BellTollAlliance.wav" },
    { "bell2", "Deep bell", "Sound\\Doodad\\BellTollHorde.wav" },
    { "gong", "Gong", "Sound\\Doodad\\G_GongTroll01.wav" },
    { "chime", "Chime", "Sound\\Spells\\ShaysBell.wav" },
    { "fizzle", "Fizzle", "Sound\\Spells\\Fizzle\\FizzleFireA.wav" },
}
BT.SOUND = {}
for _, s in ipairs(BT.SOUNDS) do BT.SOUND[s[1]] = s[3] end
-- Where a hidden spell's lines are hidden, in menu order (Combat.lua, Hidden).
BT.WHERE = { { "all", "Everywhere" }, { "out", "Your hits" }, { "in", "Hits on you" }, { "notices", "Notices" } }
local WHERE = {}
for _, place in ipairs(BT.WHERE) do WHERE[place[1]] = true end
-- The page's fonts: the addon's own and the four the client ships.
BT.FONTS = { INTER = "Interface\\AddOns\\BattleText\\Fonts\\Inter-Bold.ttf", FRIZ = "Fonts\\FRIZQT__.TTF",
    ARIAL = "Fonts\\ARIALN.TTF", MORPHEUS = "Fonts\\MORPHEUS.TTF", SKURRI = "Fonts\\SKURRI.TTF" }
BT.FONT_NAMES = { { "INTER", "Inter Bold" }, { "FRIZ", "Friz Quadrata (the game's)" }, { "ARIAL", "Arial Narrow" },
    { "MORPHEUS", "Morpheus" }, { "SKURRI", "Skurri" } }
-- The three areas: x and y of their bottom from the screen's centre (the places
-- Claude dragged them to, the same on both accounts), height, the side the text
-- keeps to, the handle's label.
BT.PLACES = {
    Incoming = { -159, -46, 222, "BOTTOMRIGHT", "Hits on you" },
    Outgoing = { 153, -43, 212, "BOTTOMLEFT", "Your hits" },
    Notification = { -5, 169, 150, "BOTTOM", "Notices" },
}

-- Fill the defaults now (the features start before the window registers the page),
-- and clear every saved key and place nothing owns (KNOWN_PATTERNS KP-64).
for key, value in pairs(db) do
    if BT.DEFAULTS[key] == nil and type(value) ~= OWNED[key] then db[key] = nil end
end
for key, value in pairs(BT.DEFAULTS) do
    if type(db[key]) ~= type(value) then db[key] = value end
end
-- The hidden spells: at the first login with them, the seven filters 2.4.3 had on,
-- on both accounts (2026-11-22). An entry with no name or place goes. "Vigor" is
-- the rogue talent's aura (14983, "Increases your maximum Energy by 10", OctoWoW database).
if not db.filters then
    db.filters = {}
    for _, name in ipairs({ "Strength of Earth", "Stoneskin", "Healing Stream", "Mana Spring", "Lightning Shield",
        "Judgement of Wisdom", "Vigor" }) do
        table.insert(db.filters, { name = name, where = "all" })
    end
end
for i = #db.filters, 1, -1 do
    local f = db.filters[i]
    if type(f) ~= "table" or type(f.name) ~= "string" or f.name == "" or not WHERE[f.where] then
        table.remove(db.filters, i)
    else
        if type(f.spellID) ~= "number" then f.spellID = nil end
        if type(f.school) ~= "number" then f.school = nil end
    end
end
-- Per spell (the window's Spells tab): seconds to collect its lines, never merge,
-- a name to show. A field it cannot hold goes, and so does an entry with nothing in it.
local SPELL = { spellID = "number", school = "number", throttle = "number", noMerge = "boolean", rename = "string" }
db.spells = db.spells or {}
for name, s in pairs(db.spells) do
    if type(name) ~= "string" or type(s) ~= "table" then
        db.spells[name] = nil
    else
        for field, value in pairs(s) do
            if type(value) ~= SPELL[field] then s[field] = nil end
        end
        if s.throttle and s.throttle < 0 then s.throttle = nil end
        if s.noMerge ~= true then s.noMerge = nil end
        if s.rename == "" then s.rename = nil end
        if not (s.throttle or s.noMerge or s.rename) then db.spells[name] = nil end
    end
end
-- The areas: the three built in (BT.PLACES) and the player's own ("Custom1"...).
-- db.areas[name] holds where it was dragged to (x, y) and what the window's Areas
-- tab changed: label, dir, align, height, speed, size, font, outline, alpha and
-- crits; a player's own area also custom = true. What is not saved is the default.
BT.AREA = {
    dir = { { "up", "Straight up" }, { "down", "Straight down" }, { "left", "Arc to the left" },
        { "right", "Arc to the right" }, { "static", "In place" } },
    align = { { "LEFT", "Left" }, { "CENTER", "Centre" }, { "RIGHT", "Right" } },
    outline = { { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" }, { "NONE", "None" } },
    crits = { { "pop", "Pop in the middle" }, { "scroll", "Scroll like the rest" } },
}
local CHOICE = {}
for field, rows in pairs(BT.AREA) do
    CHOICE[field] = {}
    for _, row in ipairs(rows) do CHOICE[field][row[1]] = true end
end
local RANGE = { x = { -2000, 2000 }, y = { -2000, 2000 }, height = { 40, 500 }, speed = { 20, 200 },
    size = { 10, 40 }, alpha = { 0.1, 1 } }
local function AreaValue(field, value)
    if CHOICE[field] then return CHOICE[field][value] == true end
    local range = RANGE[field]
    if range then return type(value) == "number" and value >= range[1] and value <= range[2] end
    if field == "font" then return BT.FONTS[value] ~= nil end
    if field == "label" then return type(value) == "string" and value ~= "" end
    return field == "custom" and value == true
end
for name, at in pairs(db.areas or {}) do
    local own = type(at) == "table" and at.custom == true and string.find(name, "^Custom%d+$")
    if type(at) ~= "table" or not (BT.PLACES[name] or own) then
        db.areas[name] = nil
    else
        for field, value in pairs(at) do
            if not AreaValue(field, value) then at[field] = nil end
        end
        if next(at) == nil then db.areas[name] = nil end
    end
end

-- An area's own value of a field, or its default; nil speed, size and font are the page's.
local ALIGN = { BOTTOMLEFT = "LEFT", BOTTOM = "CENTER", BOTTOMRIGHT = "RIGHT" }
local POINT = { LEFT = "BOTTOMLEFT", CENTER = "BOTTOM", RIGHT = "BOTTOMRIGHT" }
local DEFAULT = { dir = "up", outline = "OUTLINE", crits = "pop", alpha = 1 }
function BT.AreaGet(name, field)
    local at, home = db.areas and db.areas[name], BT.PLACES[name]
    local value = at and at[field]
    if value ~= nil then return value end
    if field == "label" then return home and home[5] or name end
    if field == "x" then return home and home[1] or 0 end
    if field == "y" then return home and home[2] or 0 end
    if field == "height" then return home and home[3] or 150 end
    if field == "align" then return home and ALIGN[home[4]] or "CENTER" end
    return DEFAULT[field]
end
local Get = BT.AreaGet

-- The areas: an unnamed frame each, so the client saves nothing of them (KP-66).
BT.areas = {}
local handles = {}
local function Place(name)
    local frame, x, y = BT.areas[name].frame, Get(name, "x"), Get(name, "y")
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", UIParent, "CENTER", x, y)
    if handles[name] then
        handles[name]:ClearAllPoints()
        handles[name]:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
end
-- What Display.lua reads: height, point, dir, speed, size, font, outline, critPop;
-- BT.AreaChanged (Display.lua) moves the lines already made to the new side.
local function Look(name)
    local area = BT.areas[name]
    area.label, area.height, area.dir = Get(name, "label"), Get(name, "height"), Get(name, "dir")
    area.point = POINT[Get(name, "align")]
    area.speed, area.size, area.font, area.outline = Get(name, "speed"), Get(name, "size"), Get(name, "font"),
        Get(name, "outline")
    area.critPop = Get(name, "crits") == "pop"
    area.frame:SetAlpha(Get(name, "alpha"))
    if BT.AreaChanged then BT.AreaChanged(area) end
    if handles[name] then handles[name].label:SetText(area.label) end
end
local function Make(name)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetWidth(24)
    frame:SetHeight(24)
    frame:SetFrameStrata("HIGH")
    BT.areas[name] = { name = name, frame = frame, lines = {}, crits = {}, at = {}, nextLine = 1, nextCrit = 1 }
    Look(name)
    Place(name)
end
for name in pairs(BT.PLACES) do Make(name) end
for name, at in pairs(db.areas or {}) do
    if at.custom then Make(name) end
end

-- One field of one area; nil, or a value it cannot take, is the default.
function BT.SetArea(name, field, value)
    db.areas = db.areas or {}
    local at = db.areas[name] or {}
    if value ~= nil and AreaValue(field, value) then at[field] = value else at[field] = nil end
    db.areas[name] = next(at) and at or nil
    Look(name)
    Place(name)
end
local Handle
-- A new area of the player's, in the middle of the screen; its name.
function BT.NewArea()
    local n = 1
    while BT.areas["Custom" .. n] do n = n + 1 end
    local name = "Custom" .. n
    db.areas = db.areas or {}
    db.areas[name] = { custom = true, label = "Area " .. n }
    Make(name)
    if BattleTextMover then Handle(name) end
    return name
end
-- A player's own area goes; its lines stop, and the kinds sent there go home (Combat.lua).
function BT.DeleteArea(name)
    local area = BT.areas[name]
    if not area or BT.PLACES[name] then return end
    if BT.AreaStop then BT.AreaStop(area) end
    area.frame:Hide()
    BT.areas[name], db.areas[name] = nil, nil
    if handles[name] then handles[name]:Hide(); handles[name] = nil end
    if BT.AreaGone then BT.AreaGone(name) end
    if BT.TriggerAreaGone then BT.TriggerAreaGone(name) end
end

-- Move text areas: a handle on each area. Drag one to move its area; right-click
-- it for the area's own place. Escape or Done hides them (UISpecialFrames).
local function Drop(name, handle)
    local x, y = handle:GetCenter()
    local cx, cy = UIParent:GetCenter()
    BT.SetArea(name, "x", math.floor(x - cx + 0.5))
    BT.SetArea(name, "y", math.floor(y - cy + 0.5))
end
local function Home(name)
    BT.SetArea(name, "x", nil)
    BT.SetArea(name, "y", nil)
end
local mover
Handle = function(name)
    local handle = CreateFrame("Button", nil, mover)
    handle:SetWidth(120)
    handle:SetHeight(24)
    handle:SetMovable(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:RegisterForClicks("RightButtonUp")
    local back = handle:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(handle)
    back:SetTexture(0, 0, 0, 0.6)
    handle.label = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    handle.label:SetPoint("CENTER", handle, "CENTER", 0, 0)
    handle.label:SetText(BT.areas[name].label)
    handle:SetScript("OnDragStart", function(self) self:StartMoving() end)
    handle:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); Drop(name, self) end)
    handle:SetScript("OnClick", function() Home(name) end)
    handles[name] = handle
    Place(name)
end
function BT.Move()
    if not mover then
        mover = CreateFrame("Frame", "BattleTextMover", UIParent)
        mover:SetAllPoints(UIParent)
        mover:SetFrameStrata("DIALOG")
        table.insert(UISpecialFrames, "BattleTextMover") -- as the game and every addon count this list (KP-65)
        local done = CreateFrame("Button", nil, mover, "UIPanelButtonTemplate")
        done:SetWidth(90)
        done:SetHeight(22)
        done:SetPoint("CENTER", UIParent, "CENTER", 0, -120)
        done:SetText("Done")
        done:SetScript("OnClick", function() mover:Hide() end)
        for name in pairs(BT.areas) do Handle(name) end
    end
    mover:Show()
end

-- What a page row runs when its value changes: BT.apply[key](). Page.lua names the rows.
BT.apply = {}

function BT.Print(text) DEFAULT_CHAT_FRAME:AddMessage("|cffff9e38BattleText|r " .. text) end
