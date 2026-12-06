-- BattleText: the minimap button. Click: a menu (Show battle text, Move text
-- areas, Test, Settings); right-click: the page; drag: round the minimap, the
-- angle saved. AutoLazy's tray takes it in like any other minimap button.
local _, BT = ...
local db = BattleTextDB
local RADIUS, ANGLE = 80, 115 -- UNVERIFIED with a square minimap (Tweaks): there the tray holds it

local button = CreateFrame("Button", "BattleText_Minimap", Minimap)

local function Place()
    local angle = math.rad(db.minimapAngle or ANGLE)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", RADIUS * math.cos(angle), RADIUS * math.sin(angle))
end

-- While dragged only: the angle from the minimap's centre to the pointer.
local function Drag()
    local x, y = GetCursorPosition()
    local scale, cx, cy = Minimap:GetEffectiveScale(), Minimap:GetCenter()
    db.minimapAngle = math.floor(math.deg(math.atan2(y / scale - cy, x / scale - cx)) + 0.5)
    Place()
end

-- The menu (XMLUtil.md, Menus and dropdowns).
local function Shown() return db.enabled end
local function Menu(_, root)
    root:CreateTitle("BattleText")
    root:CreateCheckbox("Show battle text", Shown, function() BT.SetEnabled(not db.enabled) end)
    root:CreateButton("Move text areas", BT.Move)
    if db.enabled then root:CreateButton("Test", BT.Test) end
    root:CreateDivider()
    root:CreateButton("Settings", BT.Open)
end

button:SetSize(32, 32)
button:SetFrameStrata("MEDIUM")
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
local icon = button:CreateTexture(nil, "BACKGROUND")
icon:SetSize(20, 20)
icon:SetPoint("CENTER", button, "CENTER", 0, 1)
icon:SetTexture("Interface\\AddOns\\BattleText\\media\\BattleText-Icon") -- lines rising, the newest lit
local border = button:CreateTexture(nil, "OVERLAY")
border:SetSize(54, 54)
border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
button:SetScript("OnClick", function(_, mouseButton)
    GameTooltip:Hide()
    if mouseButton == "RightButton" then BT.Open() else MenuUtil.CreateContextMenu(button, Menu) end
end)
button:SetScript("OnEnter", function()
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("BattleText")
    GameTooltip:AddLine(db.enabled and "On" or "Off", 1, 0.62, 0.22)
    GameTooltip:AddLine("Click: on or off, move, test. Right-click: settings. Drag: move.", 1, 1, 1)
    GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)
button:SetScript("OnDragStart", function() GameTooltip:Hide(); button:SetScript("OnUpdate", Drag) end)
button:SetScript("OnDragStop", function() button:SetScript("OnUpdate", nil) end)
button:SetScript("OnHide", function() button:SetScript("OnUpdate", nil) end)
Place()

-- The page's switch.
function BT.apply.minimap() button:SetShown(db.minimap) end
BT.apply.minimap()
