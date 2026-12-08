-- The BattleText window: what the Settings window cannot draw (a list editor; Auras'
-- List.lua pattern). Its tabs (BT.TABS, Core.lua): Lines (each kind of line: on, area, text, colour,
-- sizes, pop; Combat.lua applies them), Areas (the three and the player's own: path,
-- side, height, speed, font, size, outline, transparency, crits; Core.lua), Hidden
-- spells (Combat.lua, Hidden) and Spells (a spell's own seconds to collect, Never
-- merge and name; Display.lua); Triggers is WindowTriggers.lua, with the helpers
-- here (BT.ui). The main page's buttons and each tab's /bt word open it.
local _, BT = ...
local db = BattleTextDB

local ROWS, ROW = 12, 24

local win = CreateFrame("Frame", "BattleTextWindow", UIParent)
win:SetWidth(600); win:SetHeight(110 + ROWS * ROW + 40)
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
UISpecialFrames[#UISpecialFrames + 1] = "BattleTextWindow" -- Escape closes it
local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", win, "TOP", 0, -16)
title:SetText("BattleText")
CreateFrame("Button", nil, win, "UIPanelCloseButton"):SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -6)
BT.menus = {}

local function Tip(frame, text)
    frame:SetScript("OnEnter", function()
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT"); GameTooltip:SetText(text, 1, 1, 1, 1, true); GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function Button(parent, text, width, onClick, tip)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetWidth(width); b:SetHeight(22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    if tip then Tip(b, tip) end
    return b
end
local function Dropdown(parent, width, tip)
    local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dd:SetWidth(width)
    if tip then Tip(dd, tip) end
    return dd
end
local function Check(parent, onClick, tip)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetWidth(22); check:SetHeight(22)
    check:SetScript("OnClick", function() onClick(check:GetChecked() and true or false) end)
    if tip then Tip(check, tip) end
    return check
end
local function Box(parent, name, width)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetWidth(width); box:SetHeight(20)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
    return box
end
local function Label(parent, text, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormalSmall")
    fs:SetText(text)
    return fs
end
local function Trim(text) return string.match(text or "", "^%s*(.-)%s*$") end
-- The game's colour picker (FrameXML ColorPickerFrame.xml, UIDropDownMenu.lua:816):
-- set(r, g, b) at each change, and with the old colour on Cancel.
local function PickColour(r, g, b, set)
    ColorPickerFrame.func = function() set(ColorPickerFrame:GetColorRGB()) end
    ColorPickerFrame.hasOpacity, ColorPickerFrame.opacityFunc = nil, nil
    ColorPickerFrame.cancelFunc = function(old) set(old.r, old.g, old.b) end
    ColorPickerFrame.previousValues = { r = r, g = g, b = b }
    ColorPickerFrame:SetColorRGB(r, g, b)
    ShowUIPanel(ColorPickerFrame)
end
-- A menu of the sounds (BT.SOUNDS): None first; a pick plays it once.
local function SoundMenu(parent, width, tip, get, set)
    local dd = Dropdown(parent, width, tip)
    dd:SetupMenu(function(_, root)
        root:CreateRadio("None", function() return get() == nil end, function() set(nil) end, 0)
        for n, s in ipairs(BT.SOUNDS) do
            root:CreateRadio(s[2], function() return get() == s[1] end, function()
                set(s[1])
                PlaySoundFile(s[3], "Master")
            end, n)
        end
    end)
    return dd
end

-- The tabs: one page each; the tab shown is greyed.
local TABS = BT.TABS
local pages, tabs = {}, {}
local function Open(name)
    for key, page in pairs(pages) do
        page:SetShown(key == name)
        tabs[key]:SetEnabled(key ~= name)
    end
    pages[name].Draw()
end
for i, t in ipairs(TABS) do
    local page = CreateFrame("Frame", nil, win)
    page:SetPoint("TOPLEFT", win, "TOPLEFT", 20, -64)
    page:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -20, 16)
    page:Hide()
    page:EnableMouseWheel(true)
    pages[t[1]] = page
    local width = math.floor((600 - 44) / #TABS)
    local tab = Button(win, t[2], width - 4, function() Open(t[1]) end)
    tab:SetPoint("TOPLEFT", win, "TOPLEFT", 22 + (i - 1) * width, -36)
    tabs[t[1]] = tab
end

-- Arrows a page up and down when a list is longer than its lines; the wheel a line.
local function Scroller(page, Scroll)
    local down = CreateFrame("Button", nil, page, "UIPanelScrollDownButtonTemplate")
    down:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    down:SetScript("OnClick", function() Scroll(ROWS) end)
    local up = CreateFrame("Button", nil, page, "UIPanelScrollUpButtonTemplate")
    up:SetPoint("RIGHT", down, "LEFT", -2, 0)
    up:SetScript("OnClick", function() Scroll(-ROWS) end)
    local count = Label(page, "")
    count:SetPoint("RIGHT", up, "LEFT", -4, 0)
    page:SetScript("OnMouseWheel", function(_, delta) Scroll(-delta) end)
    return function(offset, n)
        local long = n > ROWS
        up:SetShown(long); down:SetShown(long); count:SetShown(long)
        if long then
            count:SetText((offset + 1) .. "-" .. math.min(offset + ROWS, n) .. " of " .. n)
            up:SetEnabled(offset > 0)
            down:SetEnabled(offset < n - ROWS)
        end
    end
end

-- A list of spells: a box for a name or spell ID, the Recent menu (BT.recent), a line
-- per entry (icon, name, the page's own controls, remove) and the arrows.
-- o: entries() in order, listed(name), add(name, spellID, school), remove(entry),
-- build(line), fill(line, entry), name (the box's), addTip, recentTip, removeTip.
local function SpellList(page, o)
    local offset, list, Draw = 0, {}, nil
    local function Add(name, spellID, school)
        if not name or name == "" or o.listed(name) then return end
        o.add(name, spellID, school)
        offset = math.huge -- Draw stops it at the last line
        Draw()
    end
    local box = Box(page, o.name, 170)
    box:SetPoint("TOPLEFT", page, "TOPLEFT", 8, 0)
    local function Typed()
        local text = Trim(box:GetText())
        box:SetText(""); box:ClearFocus()
        local id = tonumber(text)
        if id then Add(GetSpellInfo(id), id) else Add(text) end
    end
    box:SetScript("OnEnterPressed", Typed)
    local add = Button(page, "Add", 50, Typed, o.addTip)
    add:SetPoint("LEFT", box, "RIGHT", 6, 0)
    local recent = Dropdown(page, 130, o.recentTip)
    recent:SetPoint("LEFT", add, "RIGHT", 8, 0)
    recent:SetDefaultText("Recent")
    recent:SetupMenu(function(_, root)
        local n = 0
        for _, seen in ipairs(BT.recent) do
            if not o.listed(seen.name) then
                n = n + 1
                local icon = seen.spellID and BT.Icon(seen.spellID, seen.school)
                root:CreateButton((icon and "|T" .. icon .. ":16:16|t " or "") .. seen.name,
                    function() Add(seen.name, seen.spellID, seen.school) end)
            end
        end
        if n == 0 then root:CreateTitle("No new spells yet") end
    end)
    local lines = {}
    for i = 1, ROWS do
        local line = CreateFrame("Frame", nil, page)
        line:SetWidth(480); line:SetHeight(ROW)
        line:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -30 - (i - 1) * ROW)
        line.icon = line:CreateTexture(nil, "ARTWORK")
        line.icon:SetWidth(18); line.icon:SetHeight(18)
        line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
        line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        line.name = Label(line, "", "GameFontHighlightSmall")
        line.name:SetPoint("LEFT", line, "LEFT", 24, 0)
        line.name:SetWidth(170); line.name:SetJustifyH("LEFT")
        line.i = i
        o.build(line)
        line.remove = CreateFrame("Button", nil, line, "UIPanelCloseButton")
        line.remove:SetWidth(24); line.remove:SetHeight(24)
        line.remove:SetPoint("RIGHT", line, "RIGHT", 6, 0)
        line.remove:SetScript("OnClick", function() o.remove(line.entry); Draw() end)
        Tip(line.remove, o.removeTip)
        lines[i] = line
    end
    local Arrows = Scroller(page, function(by) offset = offset + by; Draw() end)
    Draw = function()
        o.entries(list)
        offset = math.max(0, math.min(offset, #list - ROWS))
        Arrows(offset, #list)
        for i, line in ipairs(lines) do
            local entry = list[offset + i]
            line.entry = entry
            line:SetShown(entry ~= nil)
            if entry then
                local icon = entry.spellID and BT.Icon(entry.spellID, entry.school)
                line.icon:SetTexture(icon)
                line.icon:SetShown(icon ~= nil)
                line.name:SetText(entry.name)
                o.fill(line, entry)
            end
        end
    end
    page.Draw = Draw
    return lines, recent
end

-- Hidden spells: a line whose spell's name contains a listed name does not show
-- where its entry says (BT.WHERE, Core.lua).
local function Same(a, b) return strcmputf8i(a, b) == 0 end
BT.filterLines, BT.menus.recent = SpellList(pages.hidden, {
    name = "BattleTextHiddenName",
    entries = function(list)
        table.wipe(list)
        for i, f in ipairs(db.filters) do list[i] = f end
    end,
    listed = function(name)
        for _, f in ipairs(db.filters) do if Same(f.name, name) then return true end end
    end,
    add = function(name, spellID, school)
        table.insert(db.filters, { name = name, where = "all", spellID = spellID, school = school })
        BT.FiltersChanged()
    end,
    remove = function(entry)
        for n, f in ipairs(db.filters) do if f == entry then table.remove(db.filters, n); break end end
        BT.FiltersChanged()
    end,
    build = function(line)
        -- A shown dropdown runs its menu at SetupMenu, before the line has its entry.
        line.where = Dropdown(line, 130, "Where its lines are hidden.")
        line.where:SetPoint("LEFT", line, "LEFT", 210, 0)
        line.where:SetupMenu(function(_, root)
            for _, place in ipairs(BT.WHERE) do
                root:CreateRadio(place[2], function(p) return line.entry ~= nil and line.entry.where == p end,
                    function(p) line.entry.where = p; BT.FiltersChanged() end, place[1])
            end
        end)
    end,
    fill = function(line) line.where:GenerateMenu() end,
    addTip = "Hide the spell name or ID typed here. Part of a name works too: Totem hides every totem's lines.",
    recentTip = "Pick a spell from the lines you have seen since you logged in.",
    removeTip = "Show its lines again.",
})

-- Spells: a spell's own seconds to collect its lines, Never merge, and a name to show.
-- db.spells is keyed by name; the list shows it in name order, a row each (its name
-- and its saved entry, own), so the saved entry holds only what the player chose.
local SECONDS = { { nil, "Like its kind" }, { 0, "Each shows" }, { 1, "1 s" }, { 2, "2 s" }, { 3, "3 s" },
    { 5, "5 s" }, { 10, "10 s" } }
local spellRows = {}
BT.spellLines, BT.menus.spellsRecent = SpellList(pages.spells, {
    name = "BattleTextSpellsName",
    entries = function(list)
        table.wipe(list)
        for name, s in pairs(db.spells) do
            local row = spellRows[#list + 1] or {}
            spellRows[#list + 1] = row
            row.name, row.spellID, row.school, row.own = name, s.spellID, s.school, s
            list[#list + 1] = row
        end
        table.sort(list, function(a, b) return a.name < b.name end)
    end,
    listed = function(name) return db.spells[name] ~= nil end,
    add = function(name, spellID, school) db.spells[name] = { spellID = spellID, school = school } end,
    remove = function(entry) db.spells[entry.name] = nil end,
    build = function(line)
        line.seconds = Dropdown(line, 110, "How long its lines collect before they show as one.")
        line.seconds:SetPoint("LEFT", line, "LEFT", 196, 0)
        line.seconds:SetupMenu(function(_, root)
            for n, row in ipairs(SECONDS) do
                root:CreateRadio(row[2], function() return line.entry ~= nil and line.entry.own.throttle == row[1] end,
                    function() line.entry.own.throttle = row[1] end, n)
            end
        end)
        line.noMerge = Check(line, function(on) line.entry.own.noMerge = on or nil end,
            "Never merge: each of its lines shows at once.")
        line.noMerge:SetPoint("LEFT", line, "LEFT", 310, 0)
        line.rename = Box(line, "BattleTextSpellsRename" .. line.i, 110)
        line.rename:SetPoint("LEFT", line, "LEFT", 340, 0)
        local function Renamed()
            local text = Trim(line.rename:GetText())
            line.entry.own.rename = text ~= "" and text or nil
            line.rename:ClearFocus()
        end
        line.rename:SetScript("OnEnterPressed", Renamed)
        line.rename:SetScript("OnEditFocusLost", function() if line.entry then Renamed() end end)
        Tip(line.rename, "The name its lines show in place of the spell's, notices too. Empty: its own.")
    end,
    fill = function(line, entry)
        line.seconds:GenerateMenu()
        line.noMerge:SetChecked(entry.own.noMerge)
        line.rename:SetText(entry.own.rename or "")
    end,
    addTip = "Add the spell name or ID typed here, to give it its own settings.",
    recentTip = "Pick a spell from the lines you have seen since you logged in.",
    removeTip = "Its lines follow the Lines page again.",
})
local head = Label(pages.spells, "Collect      Never merge   Show as")
head:SetPoint("TOPLEFT", pages.spells, "TOPLEFT", 214, -18)

-- Lines: a group's kinds on the left (its switch and its name in its colour), the
-- picked kind's details on the right. Combat.lua keeps the defaults (BT.base) and
-- the player's changes (db.kinds); BT.SetKind writes one.
local GROUPS = { { "IN", "Hits on you" }, { "OUT", "Your hits" }, { "NOTICE", "Notices" }, { "ALERT", "Alerts" } }
-- The areas by name, for the menus: the built in first, then the player's.
local areaList = {}
local function Areas()
    table.wipe(areaList)
    for name, area in pairs(BT.areas) do areaList[#areaList + 1] = area end
    table.sort(areaList, function(a, b)
        local ca, cb = BT.PLACES[a.name] == nil, BT.PLACES[b.name] == nil
        if ca ~= cb then return cb end
        return a.label < b.label
    end)
    return areaList
end
local SIZES = {}
for s = 12, 40, 2 do SIZES[#SIZES + 1] = s end
local page = pages.lines
local group, picked, lineOffset, kinds = "OUT", nil, 0, {}
local Draw
local groupMenu = Dropdown(page, 150, "Which lines the list shows.")
groupMenu:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
BT.menus.group = groupMenu
groupMenu:SetupMenu(function(_, root)
    for _, g in ipairs(GROUPS) do
        root:CreateRadio(g[2], function(v) return group == v end, function(v) group, lineOffset = v, 0; Draw() end, g[1])
    end
end)
local kindLines = {}
BT.kindLines = kindLines
for i = 1, ROWS do
    local line = CreateFrame("Button", nil, page)
    line:SetWidth(220); line:SetHeight(ROW)
    line:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30 - (i - 1) * ROW)
    line.on = Check(line, function(on) BT.SetKind(line.kind.id, "on", on) end, "Show this line.")
    line.on:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.label = Label(line, "", "GameFontHighlightSmall")
    line.label:SetPoint("LEFT", line, "LEFT", 26, 0)
    line.label:SetWidth(190); line.label:SetJustifyH("LEFT")
    line.hl = line:CreateTexture(nil, "BACKGROUND")
    line.hl:SetAllPoints(line)
    line.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    line.hl:SetVertexColor(0.2, 0.6, 1, 0.25)
    line:SetScript("OnClick", function() picked = line.kind; Draw() end)
    kindLines[i] = line
end
local LineArrows = Scroller(page, function(by) lineOffset = lineOffset + by; Draw() end)

-- The details of the picked kind.
local panel = CreateFrame("Frame", nil, page)
panel:SetPoint("TOPLEFT", page, "TOPLEFT", 240, -30)
panel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 24)
local panelTitle = Label(panel, "", "GameFontNormal")
panelTitle:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
local function At(widget, y, x) widget:SetPoint("TOPLEFT", panel, "TOPLEFT", x or 90, y) end
local function Caption(text, y) At(Label(panel, text), y - 5, 0) end
local function Set(field, value) BT.SetKind(picked.id, field, value); Draw() end

Caption("Area", -26)
local areaMenu = Dropdown(panel, 150, "Where this line shows.")
At(areaMenu, -24)
areaMenu:SetupMenu(function(_, root)
    for _, a in ipairs(Areas()) do
        root:CreateRadio(a.label, function(v) return picked ~= nil and picked.area == v end,
            function(v) Set("area", v) end, a.name)
    end
end)
Caption("Text", -56)
local textBox = Box(panel, "BattleTextKindText", 170)
At(textBox, -54, 96)
local textNote = Label(panel, "%a amount, %s spell, %n name", "GameFontDisableSmall")
At(textNote, -76)
local function Typed()
    local text = textBox:GetText() or ""
    textBox:ClearFocus()
    if BT.TextOK(text) then Set("text", text) else Draw() end -- a text it cannot show is not taken
end
textBox:SetScript("OnEnterPressed", Typed)
Tip(textBox, "The line's text. %a is the amount, %s the spell, %n \" (name)\"; each at most once. Enter keeps it.")
Caption("Colour", -96)
local swatch = CreateFrame("Button", nil, panel)
swatch:SetWidth(20); swatch:SetHeight(20)
At(swatch, -94, 96)
local swatchColour = swatch:CreateTexture(nil, "ARTWORK")
swatchColour:SetAllPoints(swatch)
swatchColour:SetTexture("Interface\\Buttons\\WHITE8X8")
Tip(swatch, "Click to pick the line's colour. A spell's damage keeps its school's colour.")
swatch:SetScript("OnClick", function()
    local kind = picked
    PickColour(kind.r, kind.g, kind.b, function(r, g, b)
        BT.SetKind(kind.id, "r", r); BT.SetKind(kind.id, "g", g); BT.SetKind(kind.id, "b", b)
        Draw()
    end)
end)
local function SizeMenu(field, y, caption, tip)
    Caption(caption, y)
    local dd = Dropdown(panel, 80, tip)
    At(dd, y + 2)
    dd:SetupMenu(function(_, root)
        for _, s in ipairs(SIZES) do
            root:CreateRadio(tostring(s), function(v) return picked ~= nil and picked[field] == v end,
                function(v) Set(field, v) end, s)
        end
    end)
    return dd
end
local sizeMenu = SizeMenu("size", -126, "Size", "The line's size at text size 20; the page's Text size scales it.")
local critMenu = SizeMenu("critSize", -156, "Crit size", "A crit's size at text size 20.")
BT.menus.area, BT.menus.size, BT.menus.critSize = areaMenu, sizeMenu, critMenu
Caption("Pop", -186)
local popCheck = Check(panel, function(on) Set("pop", on) end, "It pops in the middle of its area, as a crit does.")
At(popCheck, -182, 92)
Caption("Sound", -216)
local soundMenu = SoundMenu(panel, 150, "A sound each time the line shows.",
    function() return picked and picked.sound end, function(key) Set("sound", key) end)
At(soundMenu, -214)
local reset = Button(panel, "Reset", 70, function() BT.ResetKind(picked.id); Draw() end, "Its text, colour, sizes, place and sound as they came.")
At(reset, -250, 0)
local preview = Button(panel, "Preview", 70, function()
    local kind = picked
    if db.enabled then BT.Draw(kind, BT.SWORDS, nil, nil, 1234, "Sinister Strike", kind.named and "Halfwit" or nil) end
end, "Show it once in its area.")
At(preview, -250, 76)
BT.kindPanel = { text = textBox, swatch = swatchColour, colour = swatch, pop = popCheck, reset = reset, preview = preview,
    sound = soundMenu }

Draw = function()
    table.wipe(kinds)
    for _, kind in pairs(BT.kinds) do if kind.group == group then kinds[#kinds + 1] = kind end end
    table.sort(kinds, function(a, b) return a.label < b.label end)
    lineOffset = math.max(0, math.min(lineOffset, #kinds - ROWS))
    LineArrows(lineOffset, #kinds)
    local found
    for _, kind in ipairs(kinds) do if kind == picked then found = true end end
    if not found then picked = kinds[1] end
    groupMenu:GenerateMenu()
    for i, line in ipairs(kindLines) do
        local kind = kinds[lineOffset + i]
        line.kind = kind
        line:SetShown(kind ~= nil)
        if kind then
            line.on:SetChecked(kind.on)
            line.label:SetText(kind.label)
            line.label:SetTextColor(kind.r, kind.g, kind.b)
            line.hl:SetShown(kind == picked)
        end
    end
    panel:SetShown(picked ~= nil)
    if picked then
        panelTitle:SetText(picked.label)
        areaMenu:GenerateMenu(); sizeMenu:GenerateMenu(); critMenu:GenerateMenu(); soundMenu:GenerateMenu()
        textBox:SetText(picked.text)
        swatchColour:SetVertexColor(picked.r, picked.g, picked.b)
        popCheck:SetChecked(picked.pop)
        reset:SetEnabled(db.kinds[picked.id] ~= nil)
    end
end
page.Draw = Draw

-- Areas: the list on the left (New area on top), the picked area's look on the right.
local ap = pages.areas
local area, AreaDraw -- the picked area's name
local newArea = Button(ap, "New area", 100, function() area = BT.NewArea(); AreaDraw() end,
    "A new area of your own in the middle of the screen. Move text areas places it; the Lines tab sends lines to it.")
newArea:SetPoint("TOPLEFT", ap, "TOPLEFT", 0, 0)
local moveAreas = Button(ap, "Move", 70, function() BT.Move() end, "A handle on each area, to drag it where you like.")
moveAreas:SetPoint("LEFT", newArea, "RIGHT", 6, 0)
local areaLines = {}
BT.areaLines = areaLines
for i = 1, ROWS do
    local line = CreateFrame("Button", nil, ap)
    line:SetWidth(200); line:SetHeight(ROW)
    line:SetPoint("TOPLEFT", ap, "TOPLEFT", 0, -30 - (i - 1) * ROW)
    line.label = Label(line, "", "GameFontHighlightSmall")
    line.label:SetPoint("LEFT", line, "LEFT", 6, 0)
    line.hl = line:CreateTexture(nil, "BACKGROUND")
    line.hl:SetAllPoints(line)
    line.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    line.hl:SetVertexColor(0.2, 0.6, 1, 0.25)
    line:SetScript("OnClick", function() area = line.name; AreaDraw() end)
    areaLines[i] = line
end
local look = CreateFrame("Frame", nil, ap)
look:SetPoint("TOPLEFT", ap, "TOPLEFT", 220, 0)
look:SetPoint("BOTTOMRIGHT", ap, "BOTTOMRIGHT", 0, 0)
local function LookAt(widget, y, x) widget:SetPoint("TOPLEFT", look, "TOPLEFT", x or 110, y) end
local nameBox = Box(look, "BattleTextAreaName", 150)
LookAt(Label(look, "Name"), -5, 0)
LookAt(nameBox, 0, 116)
local function Named()
    local text = Trim(nameBox:GetText())
    nameBox:ClearFocus()
    BT.SetArea(area, "label", text ~= "" and text or nil)
    AreaDraw()
end
nameBox:SetScript("OnEnterPressed", Named)
Tip(nameBox, "The area's name, on its handle and in the Lines tab. Empty: its own.")
local function Steps(from, to, step, page)
    local rows = page and { { nil, "Like the page" } } or {}
    for v = from, to, step do rows[#rows + 1] = { v, tostring(v) } end
    return rows
end
local FONTS = { { nil, "Like the page" } }
for _, f in ipairs(BT.FONT_NAMES) do FONTS[#FONTS + 1] = f end
local LOOK = {
    { "dir", "Path", BT.AREA.dir, "How its lines move." },
    { "align", "Side", BT.AREA.align, "The side its lines keep to." },
    { "height", "Height", Steps(60, 400, 20), "How far its lines travel, in pixels." },
    { "speed", "Speed", Steps(30, 150, 15, true), "How fast its lines move, in pixels a second." },
    { "size", "Text size", Steps(12, 32, 2, true), "The size of its ordinary lines; crits and alerts grow with it." },
    { "font", "Font", FONTS, "The font of its lines." },
    { "outline", "Outline", BT.AREA.outline, "The outline round its letters." },
    { "alpha", "Shown at", { { 1, "100%" }, { 0.8, "80%" }, { 0.6, "60%" }, { 0.4, "40%" }, { 0.2, "20%" } },
        "How solid its lines are." },
    { "crits", "Crits", BT.AREA.crits, "Whether a crit pops in the middle and shakes, or scrolls with the rest." },
}
local lookMenus = {}
BT.menus.look = lookMenus
for i, row in ipairs(LOOK) do
    local field, rows = row[1], row[3]
    LookAt(Label(look, row[2]), -31 - (i - 1) * 27, 0)
    local dd = Dropdown(look, 150, row[4])
    LookAt(dd, -26 - (i - 1) * 27)
    dd:SetupMenu(function(_, root)
        for n, r in ipairs(rows) do
            root:CreateRadio(r[2], function() return area ~= nil and BT.AreaGet(area, field) == r[1] end,
                function() BT.SetArea(area, field, r[1]); AreaDraw() end, n)
        end
    end)
    lookMenus[field] = dd
end
local deleteArea = Button(look, "Delete area", 100, function() BT.DeleteArea(area); area = nil; AreaDraw() end,
    "Your own area goes; its lines go back to their own areas.")
LookAt(deleteArea, -26 - #LOOK * 27 - 6, 0)
BT.areaPanel = { name = nameBox, delete = deleteArea }

AreaDraw = function()
    local list = Areas()
    if not area or not BT.areas[area] then area = list[1].name end
    for i, line in ipairs(areaLines) do
        local a = list[i]
        line.name = a and a.name
        line:SetShown(a ~= nil)
        if a then
            line.label:SetText(a.label)
            line.hl:SetShown(a.name == area)
        end
    end
    nameBox:SetText(BT.areas[area].label)
    for _, dd in pairs(lookMenus) do dd:GenerateMenu() end
    deleteArea:SetEnabled(BT.PLACES[area] == nil)
    newArea:SetEnabled(#list < ROWS)
end
ap.Draw = AreaDraw

-- For the other tabs' files (WindowTriggers.lua).
BT.ui = { Tip = Tip, Button = Button, Dropdown = Dropdown, Check = Check, Box = Box, Label = Label, Trim = Trim,
    Scroller = Scroller, PickColour = PickColour, SoundMenu = SoundMenu, Areas = Areas, pages = pages,
    ROWS = ROWS, ROW = ROW, SIZES = SIZES }

-- Opens the window on a tab (BT.TABS).
function BT.Window(tab)
    win:Show()
    Open(tab or "lines")
end
