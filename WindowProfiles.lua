-- The BattleText window's Profiles tab: the account's profiles on the left (the
-- one in use marked), what to do with them on the right, and a line to export or
-- import one at the bottom. Profiles.lua keeps them.
local _, BT = ...
local db = BattleTextDB
local ui = BT.ui
local ROW = ui.ROW
local LINES = 9
local page = ui.pages.profiles

local picked, Draw
local inUse = ui.Label(page, "", "GameFontNormal")
inUse:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -4)
local lines = {}
BT.profileLines = lines
for i = 1, LINES do
    local line = CreateFrame("Button", nil, page)
    line:SetWidth(220); line:SetHeight(ROW)
    line:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -26 - (i - 1) * ROW)
    line.label = ui.Label(line, "", "GameFontHighlightSmall")
    line.label:SetPoint("LEFT", line, "LEFT", 6, 0)
    line.hl = line:CreateTexture(nil, "BACKGROUND")
    line.hl:SetAllPoints(line)
    line.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    line.hl:SetVertexColor(0.2, 0.6, 1, 0.25)
    line:SetScript("OnClick", function() picked = line.name; Draw() end)
    lines[i] = line
end

local panel = CreateFrame("Frame", nil, page)
panel:SetPoint("TOPLEFT", page, "TOPLEFT", 240, -26)
panel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 70)
local function At(widget, y, x) widget:SetPoint("TOPLEFT", panel, "TOPLEFT", x or 0, y) end
local message = ui.Label(page, "", "GameFontHighlightSmall")
message:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 4, 52)
local function Say(text) message:SetText(text or "") end

At(ui.Label(panel, "Name"), -5)
local nameBox = ui.Box(panel, "BattleTextProfileName", 180)
At(nameBox, 0, 50)
local function Name() return ui.Trim(nameBox:GetText()) end
local new = ui.Button(panel, "New", 90, function()
    if BT.NewProfile(Name()) then picked = db.profile; nameBox:SetText(""); Say() else Say("Type a name no profile has.") end
    Draw()
end, "A new profile, a copy of the one in use, with the name typed above. It is then the one in use.")
At(new, -28)
local rename = ui.Button(panel, "Rename", 90, function()
    if BT.RenameProfile(Name()) then picked = db.profile; nameBox:SetText(""); Say() else Say("Type a name no profile has.") end
    Draw()
end, "The profile in use takes the name typed above.")
At(rename, -28, 96)
local use = ui.Button(panel, "Use", 90, function() BT.UseProfile(picked) end,
    "Use the picked profile. The interface reloads to load it; the one in use is kept as it is.")
At(use, -70)
local copy = ui.Button(panel, "Copy into", 90, function() BT.CopyProfile(picked) end,
    "The profile in use takes every setting of the picked one. The interface reloads.")
At(copy, -70, 96)
local delete = ui.Button(panel, "Delete", 90, function()
    BT.DeleteProfile(picked)
    picked = db.profile
    Draw()
end, "The picked profile goes. The one in use cannot.")
At(delete, -98)
local reset = ui.Button(panel, "Reset", 90, function() BT.ResetProfile() end,
    "The profile in use goes back to every setting as it came: lines, areas, spells and triggers too. "
    .. "The interface reloads.")
At(reset, -98, 96)

-- Export and Import: one line of text.
local line = ui.Box(page, "BattleTextProfileText", 400)
line:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 8, 26)
line:SetMaxLetters(200000)
ui.Tip(line, "On another account: paste an exported profile here with Ctrl+V, then press Import.")
local export = ui.Button(page, "Export", 70, function() -- ### CopyToClipboard(text [, removeMarkup])
    local copied = CopyToClipboard(BT.ExportProfile(picked) or "") > 0
    Say(copied and "Copied \"" .. picked .. "\". On another account: Ctrl+V here, then Import."
        or "The clipboard could not be written. Try again.")
end, "Copies the picked profile as a line of text.")
export:SetPoint("LEFT", line, "RIGHT", 6, 0)
local import = ui.Button(page, "Import", 70, function()
    local name, why = BT.ImportProfile(line:GetText(), Name())
    if name then
        picked = name
        line:SetText(""); nameBox:SetText("")
        Say("Imported as \"" .. name .. "\". Use puts it in use.")
    else
        Say(why)
    end
    Draw()
end, "The pasted line becomes a new profile, named as typed above or \"Imported\".")
import:SetPoint("LEFT", export, "RIGHT", 4, 0)
BT.profilePanel = { name = nameBox, new = new, rename = rename, use = use, copy = copy, delete = delete,
    reset = reset, line = line, export = export, import = import, message = message }

Draw = function()
    local names = BT.ProfileNames()
    local found
    for _, n in ipairs(names) do if n == picked then found = true end end
    if not found then picked = db.profile end
    inUse:SetText("In use: " .. db.profile)
    for i, l in ipairs(lines) do
        local n = names[i]
        l.name = n
        l:SetShown(n ~= nil)
        if n then
            l.label:SetText(n == db.profile and n .. " (in use)" or n)
            l.hl:SetShown(n == picked)
        end
    end
    local other = picked ~= db.profile
    use:SetEnabled(other); copy:SetEnabled(other); delete:SetEnabled(other)
    new:SetEnabled(#names < LINES)
end
page.Draw = Draw
