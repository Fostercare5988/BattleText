-- Hidden spells: the addon's own window, since the Settings window cannot draw a
-- list editor (Auras' List.lua). A line whose spell's name holds a listed name
-- shows nothing in the places its entry names (Combat.lua, Hidden). The Lines page
-- and /bt filters open it.
local _, BT = ...
local db = BattleTextDB

local LINES, LINE = 12, 24
local Draw

local win = CreateFrame("Frame", "BattleTextFilters", UIParent)
win:SetWidth(420); win:SetHeight(120 + LINES * LINE + 20)
win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
win:SetFrameStrata("DIALOG")
win:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 } })
win:EnableMouse(true)
win:SetMovable(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", function() win:StartMoving() end)
win:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
win:Hide()
UISpecialFrames[#UISpecialFrames + 1] = "BattleTextFilters" -- Escape closes it
local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", win, "TOP", 0, -16)
title:SetText("Hidden spells")
CreateFrame("Button", nil, win, "UIPanelCloseButton"):SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -6)
local help = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
help:SetPoint("TOPLEFT", win, "TOPLEFT", 24, -36)
help:SetWidth(372); help:SetJustifyH("LEFT")
help:SetText("A line whose spell's name contains a name below does not show where its entry says.")

local function Tip(frame, text)
    frame:SetScript("OnEnter", function()
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT"); GameTooltip:SetText(text, 1, 1, 1, 1, true); GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Listed(name)
    local low = string.lower(name)
    for _, entry in ipairs(db.filters) do if string.lower(entry.name) == low then return true end end
end

-- A new entry hides its spell everywhere; its place is picked on its line.
local offset = 0
local function Add(name, spellID, school)
    if not name or name == "" or Listed(name) then return end
    table.insert(db.filters, { name = name, where = "all", spellID = spellID, school = school })
    offset = #db.filters -- Draw stops it at the last line
    BT.FiltersChanged()
    Draw()
end

-- A typed name, or a spell ID for its name.
local box = CreateFrame("EditBox", "BattleTextFiltersName", win, "InputBoxTemplate")
box:SetWidth(170); box:SetHeight(20)
box:SetPoint("TOPLEFT", win, "TOPLEFT", 28, -60)
box:SetAutoFocus(false)
box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
local function Typed()
    local text = string.match(box:GetText() or "", "^%s*(.-)%s*$")
    box:SetText(""); box:ClearFocus()
    local id = tonumber(text)
    if id then Add(GetSpellInfo(id), id) else Add(text) end
end
box:SetScript("OnEnterPressed", Typed)
local add = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
add:SetWidth(50); add:SetHeight(22)
add:SetPoint("LEFT", box, "RIGHT", 6, 0)
add:SetText("Add")
add:SetScript("OnClick", Typed)
Tip(add, "Hide the spell name or ID typed here. Part of a name works too: Totem hides every totem's lines.")

-- Recent: the spells of this session's lines, newest first, not yet listed.
local recent = CreateFrame("DropdownButton", nil, win, "WowStyle1DropdownTemplate")
recent:SetWidth(120)
recent:SetPoint("LEFT", add, "RIGHT", 8, 0)
recent:SetDefaultText("Recent")
Tip(recent, "Pick a spell from the lines you have seen since you logged in.")
BT.menus = { recent = recent }
recent:SetupMenu(function(_, root)
    local n = 0
    for _, seen in ipairs(BT.recent) do
        if not Listed(seen.name) then
            n = n + 1
            local icon = seen.spellID and BT.Icon(seen.spellID, seen.school)
            root:CreateButton((icon and "|T" .. icon .. ":16:16|t " or "") .. seen.name,
                function() Add(seen.name, seen.spellID, seen.school) end)
        end
    end
    if n == 0 then root:CreateTitle("No new spells yet") end
end)

-- One line per entry: icon, name, where it hides, remove.
local lines = {}
BT.filterLines = lines
for i = 1, LINES do
    local line = CreateFrame("Frame", nil, win)
    line:SetWidth(372); line:SetHeight(LINE)
    line:SetPoint("TOPLEFT", win, "TOPLEFT", 24, -92 - (i - 1) * LINE)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetWidth(18); line.icon:SetHeight(18)
    line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    line.name = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.name:SetPoint("LEFT", line, "LEFT", 24, 0)
    line.name:SetWidth(180); line.name:SetJustifyH("LEFT")
    -- A shown dropdown runs its menu at SetupMenu, before the line has its entry.
    local where = CreateFrame("DropdownButton", nil, line, "WowStyle1DropdownTemplate")
    where:SetWidth(130)
    where:SetPoint("LEFT", line, "LEFT", 210, 0)
    where:SetupMenu(function(_, root)
        for _, place in ipairs(BT.WHERE) do
            root:CreateRadio(place[2], function(p) return line.entry ~= nil and line.entry.where == p end,
                function(p) line.entry.where = p; BT.FiltersChanged() end, place[1])
        end
    end)
    Tip(where, "Where its lines are hidden.")
    local remove = CreateFrame("Button", nil, line, "UIPanelCloseButton")
    remove:SetWidth(24); remove:SetHeight(24)
    remove:SetPoint("RIGHT", line, "RIGHT", 6, 0)
    remove:SetScript("OnClick", function()
        for n, entry in ipairs(db.filters) do
            if entry == line.entry then table.remove(db.filters, n); break end
        end
        BT.FiltersChanged()
        Draw()
    end)
    Tip(remove, "Show its lines again.")
    line.where, line.remove, lines[i] = where, remove, line
end

-- A list longer than the window: arrows a page up and down, the wheel a line.
local function Scroll(by) offset = offset + by; Draw() end
local down = CreateFrame("Button", nil, win, "UIPanelScrollDownButtonTemplate")
down:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -16, 16)
down:SetScript("OnClick", function() Scroll(LINES) end)
local up = CreateFrame("Button", nil, win, "UIPanelScrollUpButtonTemplate")
up:SetPoint("RIGHT", down, "LEFT", -2, 0)
up:SetScript("OnClick", function() Scroll(-LINES) end)
local count = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
count:SetPoint("RIGHT", up, "LEFT", -4, 0)
win:EnableMouseWheel(true)
win:SetScript("OnMouseWheel", function(_, delta) Scroll(-(delta or arg1)) end)

Draw = function()
    local n = #db.filters
    offset = math.max(0, math.min(offset, n - LINES))
    local long = n > LINES
    up:SetShown(long); down:SetShown(long); count:SetShown(long)
    if long then
        count:SetText((offset + 1) .. "-" .. (offset + LINES) .. " of " .. n)
        up:SetEnabled(offset > 0)
        down:SetEnabled(offset < n - LINES)
    end
    for i, line in ipairs(lines) do
        local entry = db.filters[offset + i]
        line.entry = entry
        line:SetShown(entry ~= nil)
        if entry then
            local icon = entry.spellID and BT.Icon(entry.spellID, entry.school)
            line.icon:SetTexture(icon)
            line.icon:SetShown(icon ~= nil)
            line.name:SetText(entry.name)
            line.where:GenerateMenu()
        end
    end
end

function BT.Filters()
    Draw()
    win:Show()
end
