-- BattleText: your own fight as text that scrolls up beside your character
-- (hits on you on the left, your hits on the right, notices above) and a few
-- short alerts. Its pages are in ClassicAPI's Settings window (AddOn Options, or /bt).
-- Doc headings are ClassicAPI's docs/API.md; "FrameXML" is the client's own code.
if not CLASSIC_API_VERSION then error("BattleText needs ClassicAPI.", 0) end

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
    auras = true, combat = true, power = true, combo = true, progress = true, honor = true, kills = true,
    manaGains = true, alertWindfury = true, alertLowHealth = false, alertLowMana = true,
    alertClearcasting = true, alertReady = true, alertCooldowns = false }
-- Kept beside the page's keys: the areas' places, the minimap button's angle and
-- the hidden spells (Filters.lua).
local OWNED = { areas = "table", minimapAngle = "number", filters = "table", spells = "table", kinds = "table" }
-- Where a hidden spell's lines are hidden, in menu order (Combat.lua, Hidden).
BT.WHERE = { { "all", "Everywhere" }, { "out", "Your hits" }, { "in", "Hits on you" }, { "notices", "Notices" } }
local WHERE = {}
for _, place in ipairs(BT.WHERE) do WHERE[place[1]] = true end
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
-- on both accounts (2026-11-22). An entry with no name or place goes.
-- UNVERIFIED: test in game, that "Vigor" is the rogue talent's aura (14983): /run print(GetSpellInfo(14983))
if not db.filters then
    db.filters = {}
    for _, name in ipairs({ "Strength of Earth", "Stoneskin", "Healing Stream", "Mana Spring", "Lightning Shield",
        "Judgement of Wisdom", "Vigor" }) do
        db.filters[#db.filters + 1] = { name = name, where = "all" }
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
-- a name to show. An entry with nothing valid in it goes.
db.spells = db.spells or {}
for name, s in pairs(db.spells) do
    if type(name) ~= "string" or type(s) ~= "table" then
        db.spells[name] = nil
    else
        s.name = nil -- the window's, while it shows the list
        if type(s.spellID) ~= "number" then s.spellID = nil end
        if type(s.school) ~= "number" then s.school = nil end
        if type(s.throttle) ~= "number" or s.throttle < 0 then s.throttle = nil end
        if s.noMerge ~= true then s.noMerge = nil end
        if type(s.rename) ~= "string" or s.rename == "" then s.rename = nil end
        if not (s.throttle or s.noMerge or s.rename) then db.spells[name] = nil end
    end
end
for name, at in pairs(db.areas or {}) do
    if not BT.PLACES[name] or type(at) ~= "table" or type(at.x) ~= "number" or type(at.y) ~= "number" then
        db.areas[name] = nil
    end
end

-- The areas: an unnamed frame each, so the client saves nothing of them (KP-66).
BT.areas = {}
local handles = {}
local function Place(name)
    local home, at = BT.PLACES[name], db.areas and db.areas[name]
    local x, y = at and at.x or home[1], at and at.y or home[2]
    local frame = BT.areas[name].frame
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", UIParent, "CENTER", x, y)
    if handles[name] then
        handles[name]:ClearAllPoints()
        handles[name]:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
end
for name, home in pairs(BT.PLACES) do
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetWidth(24)
    frame:SetHeight(24)
    frame:SetFrameStrata("HIGH")
    BT.areas[name] = { frame = frame, height = home[3], point = home[4], lines = {}, crits = {}, at = {}, nextLine = 1, nextCrit = 1 }
    Place(name)
end

-- Move text areas: a handle on each area. Drag one to move its area; right-click
-- it for the area's own place. Escape or Done hides them (UISpecialFrames).
local function Drop(name, handle)
    local x, y = handle:GetCenter()
    local cx, cy = UIParent:GetCenter()
    db.areas = db.areas or {}
    db.areas[name] = { x = math.floor(x - cx + 0.5), y = math.floor(y - cy + 0.5) }
    Place(name)
end
local function Home(name)
    if db.areas then db.areas[name] = nil end
    Place(name)
end
local mover
function BT.Move()
    if not mover then
        mover = CreateFrame("Frame", "BattleTextMover", UIParent)
        mover:SetAllPoints(UIParent)
        mover:SetFrameStrata("DIALOG")
        UISpecialFrames[#UISpecialFrames + 1] = "BattleTextMover"
        local done = CreateFrame("Button", nil, mover, "UIPanelButtonTemplate")
        done:SetWidth(90)
        done:SetHeight(22)
        done:SetPoint("CENTER", UIParent, "CENTER", 0, -120)
        done:SetText("Done")
        done:SetScript("OnClick", function() mover:Hide() end)
        for name, home in pairs(BT.PLACES) do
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
            local label = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            label:SetPoint("CENTER", handle, "CENTER", 0, 0)
            label:SetText(home[5])
            local area = name
            handle:SetScript("OnDragStart", function(self) self:StartMoving() end)
            handle:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); Drop(area, self) end)
            handle:SetScript("OnClick", function() Home(area) end)
            handles[name] = handle
            Place(name)
        end
    end
    mover:Show()
end

-- What a page row runs when its value changes: BT.apply[key](). Page.lua names the rows.
BT.apply = {}

function BT.Print(text) DEFAULT_CHAT_FRAME:AddMessage("|cffff9e38BattleText|r " .. text) end
