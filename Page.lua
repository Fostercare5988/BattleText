-- The BattleText pages in ClassicAPI's Settings window (AddOn Options, or /bt):
-- the look and the alerts, then a Lines page for what shows. A row's change runs
-- BT.apply[key] where something must change at once; the rest is read where it is used.
local _, BT = ...
local db = BattleTextDB

local function HasMana() return BT.hasMana end
local function Clearcasts() return BT.class == "MAGE" or BT.class == "SHAMAN" end
local function KnowsReady() return BT.readyKnown end
local function Combos() return BT.class == "ROGUE" or BT.class == "DRUID" end
local FONT_NAMES = { { "INTER", "Inter Bold" }, { "FRIZ", "Friz Quadrata (the game's)" }, { "ARIAL", "Arial Narrow" },
    { "MORPHEUS", "Morpheus" }, { "SKURRI", "Skurri" } }

local category
function BT.Open()
    if category then Settings.OpenToCategory(category:GetID()) end
end

-- On or off through the page's setting, so the page shows it too: /bt on, /bt off, the minimap menu.
function BT.SetEnabled(on)
    Settings.SetValue("BattleText_enabled", on)
    BT.Print(on and "is on." or "is off. Type /bt on to turn it on again.")
end

SettingsRegistrar:AddRegistrant(function()
    local layout, master
    category, layout = Settings.RegisterVerticalLayoutCategory("BattleText")
    local function Setting(cat, key, label)
        local setting = Settings.RegisterAddOnSetting(cat, "BattleText_" .. key, key, db, type(BT.DEFAULTS[key]),
            label, BT.DEFAULTS[key])
        if BT.apply[key] then setting:SetValueChangedCallback(BT.apply[key]) end
        return setting
    end
    -- `shown`: whether the row is this character's; on the main page the master switch greys it.
    local function Row(row, cat, shown)
        if shown then row:AddShownPredicate(shown) end
        if master and cat == category then row:SetParentInitializer(master, function() return db.enabled end) end
        return row
    end
    local function Switch(cat, key, label, tip, shown)
        return Row(Settings.CreateCheckbox(cat, Setting(cat, key, label), tip), cat, shown)
    end
    local function Slider(cat, key, label, low, high, step, tip)
        local options = Settings.CreateSliderOptions(low, high, step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        return Row(Settings.CreateSlider(cat, Setting(cat, key, label), options, tip), cat)
    end
    local function Header(lay, text, shown)
        local row = CreateSettingsListSectionHeaderInitializer(text)
        if shown then row:AddShownPredicate(shown) end
        lay:AddInitializer(row)
    end
    local function Button(name, text, fn, tip)
        layout:AddInitializer(Row(CreateSettingsButtonInitializer(name, text, fn, tip, true), category))
    end

    master = Switch(category, "enabled", "Show battle text",
        "Your fight as text beside your character. Off: nothing shows and nothing listens. /bt on and /bt off do the same.")
    Header(layout, "Text")
    Slider(category, "size", "Text size", 12, 32, 1, "An ordinary line's size; crits and alerts grow with it.")
    Slider(category, "speed", "Scroll speed", 30, 150, 5, "How fast the lines rise, in pixels a second.")
    Row(Settings.CreateDropdown(category, Setting(category, "font", "Font"), function()
        local c = Settings.CreateControlTextContainer()
        for _, f in ipairs(FONT_NAMES) do c:Add(f[1], f[2]) end
        return c:GetData()
    end, "The font of every line."), category)
    Switch(category, "icons", "Spell icons", "The spell's icon beside its line.")
    Button("Move text areas", "Move", BT.Move,
        "A handle on each area: drag it to move the area, right-click it to put it back. Escape or Done hides them.")
    Button("Test", "Test", BT.Test, "A line of each kind in its area, at your size, font and speed. Also /bt test.")
    Header(layout, "Alerts")
    Switch(category, "alertWindfury", "Windfury!", "When Windfury Totem lands on you, in place of its own line.")
    Switch(category, "alertLowHealth", "Low Health!", "When your health falls below 40%.")
    Switch(category, "alertLowMana", "Low Mana!", "When your mana falls below 35%.", HasMana)
    Switch(category, "alertClearcasting", "Clearcasting!", "When Clearcasting lands on you, in place of its own line.", Clearcasts)
    Switch(category, "alertReady", "Ready alerts", "Riposte!, Overpower!, Execute! and the like, the moment the "
        .. "spell can be used on your target. Only for spells you know.", KnowsReady)
    Switch(category, "alertCooldowns", "Cooldowns ready", "\"Vanish ready!\" when one of your spells comes off a "
        .. "cooldown of 3 seconds or more. The global cooldown never counts.")
    -- Not greyed by the master switch: the button turns BattleText on again.
    local minimap = Setting(category, "minimap", "Minimap button")
    Settings.CreateCheckbox(category, minimap,
        "A button on the minimap: click it to turn battle text on or off, move the areas or test; right-click it for this page.")
    Settings.RegisterAddOnCategory(category)

    -- What shows. No switch of the main page greys these: a row greys only with a switch on its own page.
    local lines, ll = Settings.RegisterVerticalLayoutSubcategory(category, "Lines")
    Header(ll, "Hits on you")
    Switch(lines, "inDamage", "Damage", "Melee, spells, damage over time and falling.")
    Switch(lines, "inMisses", "Misses", "Miss!, Dodge!, Parry!, Block!, Resist! and the rest.")
    Switch(lines, "inHeals", "Heals", "Heals and heals over time on you, with the healer's name.")
    Header(ll, "Your hits")
    Switch(lines, "outDamage", "Damage", "Your melee, spells and damage over time.")
    Switch(lines, "outMisses", "Misses", "When your attack misses, is dodged, parried, blocked or resisted.")
    Switch(lines, "outHeals", "Heals", "Your heals on yourself and others.")
    Header(ll, "Numbers")
    Slider(lines, "minimum", "Hide numbers below", 0, 1000, 10, "Damage and heals smaller than this do not show. 0: every number.")
    Switch(lines, "merge", "Merge like lines", "Like lines within 0.3 seconds become one: \"420 [3 Hits, 1 Crit]\". "
        .. "Off: each shows at once.")
    Header(ll, "Notices")
    Switch(lines, "auras", "Buffs and debuffs", "[Sprint] when one lands on you, -[Sprint] when it fades, and stacks.")
    Switch(lines, "combat", "Combat", "+Combat and -Combat.")
    Switch(lines, "power", "Power", "+25 Energy and the like, and what is drained from you.")
    Switch(lines, "combo", "Combo points", "3 CP, 5 CP Finish It!", Combos)
    Switch(lines, "manaGains", "All mana gains", "Every rise of your mana shows, from any source. Spell mana gains "
        .. "are then left out, so none shows twice.", HasMana)
    Switch(lines, "progress", "XP and skill-ups", "120 XP, Swords: 251.")
    Switch(lines, "honor", "Honor and reputation", "+198 Honor, +25 Reputation (Stormwind).")
    Switch(lines, "kills", "Killing blows", "Killing Blow! with the name.")
end)

-- /bt opens the page; /bt on, off, test and move do the rest.
SLASH_BATTLETEXT1 = "/bt"
SlashCmdList.BATTLETEXT = function(msg)
    local word = string.lower((string.gsub(msg or "", "%s+", "")))
    if word == "on" or word == "off" then BT.SetEnabled(word == "on")
    elseif word == "test" then BT.Test()
    elseif word == "move" then BT.Move()
    else BT.Open() end
end
