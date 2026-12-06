-- The BattleText window's Triggers tab: the player's triggers on the left (New
-- trigger on top; each one's switch and what it watches), the picked one on the
-- right: when, whose, which spell, the number, only in combat, and what shows
-- (text, colour, size, area, pop, sound). Triggers.lua keeps them and shows them.
local _, BT = ...
local db = BattleTextDB
local ui = BT.ui
local ROWS, ROW = ui.ROWS, ui.ROW
local page = ui.pages.triggers

local picked, offset, Draw = nil, 0, nil
local function Set(field, value)
    BT.SetTrigger(picked, field, value)
    Draw()
end
-- What the list says of a trigger: its when, and its spell or its number.
local function Summary(t)
    local w = BT.WHEN_BY_ID[t.when]
    local text = w.label
    if w.unit and t.unit == "target" then text = "Target: " .. text end
    if t.spell and t.spell ~= "" then text = text .. ": " .. t.spell
    elseif w.value and w.id ~= "crit" then text = text .. " " .. (t.value or 0) .. (w.value == "Percent" and "%" or "") end
    return text
end

local new = ui.Button(page, "New trigger", 110, function()
    picked = BT.NewTrigger()
    offset = math.huge
    Draw()
end, "A trigger of your own: pick when it shows and what it says.")
new:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
local lines = {}
BT.triggerLines = lines
for i = 1, ROWS do
    local line = CreateFrame("Button", nil, page)
    line:SetWidth(230); line:SetHeight(ROW)
    line:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30 - (i - 1) * ROW)
    line.on = ui.Check(line, function(on) BT.SetTrigger(line.trigger, "on", on); Draw() end, "On or off.")
    line.on:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.label = ui.Label(line, "", "GameFontHighlightSmall")
    line.label:SetPoint("LEFT", line, "LEFT", 26, 0)
    line.label:SetWidth(200); line.label:SetJustifyH("LEFT")
    line.hl = line:CreateTexture(nil, "BACKGROUND")
    line.hl:SetAllPoints(line)
    line.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    line.hl:SetVertexColor(0.2, 0.6, 1, 0.25)
    line:SetScript("OnClick", function() picked = line.trigger; Draw() end)
    lines[i] = line
end
local Arrows = ui.Scroller(page, function(by) offset = offset + by; Draw() end)
local empty = ui.Label(page, "No triggers yet: New trigger makes one.", "GameFontDisableSmall")
empty:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -36)

-- The picked trigger.
local panel = CreateFrame("Frame", nil, page)
panel:SetPoint("TOPLEFT", page, "TOPLEFT", 250, 0)
panel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 24)
local function At(widget, y, x) widget:SetPoint("TOPLEFT", panel, "TOPLEFT", x or 100, y) end
local function Caption(text, y)
    local fs = ui.Label(panel, text)
    At(fs, y - 5, 0)
    return fs
end

Caption("When", 0)
local whenMenu = ui.Dropdown(panel, 200, "What makes it show.")
At(whenMenu, 2)
whenMenu:SetupMenu(function(_, root)
    for n, w in ipairs(BT.WHEN) do
        root:CreateRadio(w.label, function() return picked ~= nil and picked.when == w.id end, function()
            if w.id == picked.when then return end
            BT.SetTrigger(picked, "value", w.default) -- stacks, a share and damage are not one number
            Set("when", w.id)
        end, n)
    end
end)
local unitCaption = Caption("Whose", -28)
local unitMenu = ui.Dropdown(panel, 200, "You, or your target.")
At(unitMenu, -26)
unitMenu:SetupMenu(function(_, root)
    for n, u in ipairs(BT.UNITS) do
        root:CreateRadio(u[2], function() return picked ~= nil and picked.unit == u[1] end, function() Set("unit", u[1]) end, n)
    end
end)
local spellCaption = Caption("Spell", -56)
local spellBox = ui.Box(panel, "BattleTextTriggerSpell", 190)
At(spellBox, -54, 106)
local function SpellTyped()
    spellBox:ClearFocus()
    Set("spell", ui.Trim(spellBox:GetText()))
end
spellBox:SetScript("OnEnterPressed", SpellTyped)
ui.Tip(spellBox, "The spell or aura's whole name, any case. Enter keeps it.")
local valueCaption = Caption("", -84)
local valueBox = ui.Box(panel, "BattleTextTriggerValue", 60)
At(valueBox, -82, 106)
valueBox:SetNumeric(true)
local function ValueTyped()
    valueBox:ClearFocus()
    local n = tonumber(valueBox:GetText())
    if n then Set("value", n) else Draw() end
end
valueBox:SetScript("OnEnterPressed", ValueTyped)
ui.Tip(valueBox, "The number it waits for. Enter keeps it.")
Caption("Only in combat", -112)
local combatCheck = ui.Check(panel, function(on) Set("combat", on or nil) end, "It shows only while you are in combat.")
At(combatCheck, -108, 96)

Caption("Text", -142)
local textBox = ui.Box(panel, "BattleTextTriggerText", 190)
At(textBox, -140, 106)
local note = ui.Label(panel, "%s spell, %a number, %n name", "GameFontDisableSmall")
At(note, -160)
local function TextTyped()
    local text = textBox:GetText() or ""
    textBox:ClearFocus()
    BT.SetTrigger(picked, "text", text) -- a text it cannot show is not taken
    Draw()
end
textBox:SetScript("OnEnterPressed", TextTyped)
ui.Tip(textBox, "What shows. %s is the spell, %a the number (stacks, percent, damage), %n \" (name)\"; "
    .. "each at most once. Enter keeps it.")
Caption("Colour", -180)
local swatch = CreateFrame("Button", nil, panel)
swatch:SetWidth(20); swatch:SetHeight(20)
At(swatch, -178, 106)
local swatchColour = swatch:CreateTexture(nil, "ARTWORK")
swatchColour:SetAllPoints(swatch)
swatchColour:SetTexture("Interface\\Buttons\\WHITE8X8")
ui.Tip(swatch, "Click to pick its colour.")
swatch:SetScript("OnClick", function()
    local t = picked
    ui.PickColour(t.r or 1, t.g or 1, t.b or 1, function(r, g, b)
        BT.SetTrigger(t, "r", r); BT.SetTrigger(t, "g", g); BT.SetTrigger(t, "b", b)
        Draw()
    end)
end)
local sizeMenu = ui.Dropdown(panel, 70, "Its size at text size 20.")
At(sizeMenu, -176, 150)
sizeMenu:SetupMenu(function(_, root)
    for _, s in ipairs(ui.SIZES) do
        root:CreateRadio(tostring(s), function(v) return picked ~= nil and (picked.size or 26) == v end,
            function(v) Set("size", v) end, s)
    end
end)
Caption("Area", -208)
local areaMenu = ui.Dropdown(panel, 150, "Where it shows.")
At(areaMenu, -206)
areaMenu:SetupMenu(function(_, root)
    for _, a in ipairs(ui.Areas()) do
        root:CreateRadio(a.label, function(v) return picked ~= nil and picked.area == v end, function(v) Set("area", v) end, a.name)
    end
end)
Caption("Pop", -236)
local popCheck = ui.Check(panel, function(on) Set("pop", on) end, "It pops in the middle of its area, as a crit does.")
At(popCheck, -232, 96)
Caption("Sound", -264)
local soundMenu = ui.SoundMenu(panel, 150, "A sound each time it shows.",
    function() return picked and picked.sound end, function(key) Set("sound", key) end)
At(soundMenu, -262)
local test = ui.Button(panel, "Test", 70, function()
    local t = picked
    if not db.enabled then return end
    local _, _, icon = GetSpellInfo(t.spell ~= "" and t.spell or "")
    BT.Notice(BT.TriggerKind(t), t.value or 3, t.spell ~= "" and t.spell or "Sinister Strike", "Halfwit", icon)
end, "Show it once in its area.")
At(test, -296, 0)
local delete = ui.Button(panel, "Delete", 70, function()
    BT.DeleteTrigger(picked)
    picked = nil
    Draw()
end, "This trigger goes.")
At(delete, -296, 76)
BT.triggerPanel = { when = whenMenu, unit = unitMenu, spell = spellBox, value = valueBox, combat = combatCheck,
    text = textBox, swatch = swatchColour, colour = swatch, size = sizeMenu, area = areaMenu, pop = popCheck,
    sound = soundMenu, test = test, delete = delete, valueCaption = valueCaption, new = new }

Draw = function()
    local list = db.triggers
    offset = math.max(0, math.min(offset, #list - ROWS))
    Arrows(offset, #list)
    local found
    for _, t in ipairs(list) do if t == picked then found = true end end
    if not found then picked = list[1] end
    empty:SetShown(#list == 0)
    for i, line in ipairs(lines) do
        local t = list[offset + i]
        line.trigger = t
        line:SetShown(t ~= nil)
        if t then
            line.on:SetChecked(t.on)
            line.label:SetText(Summary(t))
            line.label:SetTextColor(t.r or 1, t.g or 1, t.b or 1)
            line.hl:SetShown(t == picked)
        end
    end
    panel:SetShown(picked ~= nil)
    if not picked then return end
    local w = BT.WHEN_BY_ID[picked.when]
    whenMenu:GenerateMenu()
    unitCaption:SetShown(w.unit == true); unitMenu:SetShown(w.unit == true)
    if w.unit then unitMenu:GenerateMenu() end
    spellCaption:SetShown(w.spell ~= nil); spellBox:SetShown(w.spell ~= nil)
    spellCaption:SetText(w.spell == "may" and "Spell (or any)" or "Spell")
    spellBox:SetText(picked.spell or "")
    valueCaption:SetShown(w.value ~= nil); valueBox:SetShown(w.value ~= nil)
    valueCaption:SetText(w.value or "")
    valueBox:SetText(tostring(picked.value or 0))
    combatCheck:SetChecked(picked.combat)
    textBox:SetText(picked.text)
    swatchColour:SetVertexColor(picked.r or 1, picked.g or 1, picked.b or 1)
    sizeMenu:GenerateMenu(); areaMenu:GenerateMenu(); soundMenu:GenerateMenu()
    popCheck:SetChecked(picked.pop)
end
page.Draw = Draw
