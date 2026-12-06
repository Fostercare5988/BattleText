-- The BattleText pages in ClassicAPI's Settings window (AddOn Options, or /bt):
-- the look and the alerts, then a Lines page for what shows. A row's change runs
-- BT.apply[key] where something must change at once; the rest is read where it is used.
local _, BT = ...
local db = BattleTextDB

local function HasMana() return BT.hasMana end
local function Clearcasts() return BT.class == "MAGE" or BT.class == "SHAMAN" end
local function KnowsReady() return BT.readyKnown end
local function Combos() return BT.class == "ROGUE" or BT.class == "DRUID" end
local FONT_NAMES = BT.FONT_NAMES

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
    local function Button(name, text, fn, tip, lay, cat)
        (lay or layout):AddInitializer(Row(CreateSettingsButtonInitializer(name, text, fn, tip, true), cat or category))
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
    Switch(category, "alertCooldowns", "Cooldowns ready", "\"Vanish ready!\" when one of your spells or items "
        .. "(a trinket, a potion) comes off its cooldown. The global cooldown never counts; a spell hidden in "
        .. "notices (Hidden spells) says nothing.")
    Slider(category, "cooldownMin", "Shortest cooldown", 2, 60, 1, "Seconds: a shorter cooldown never says ready.")
    -- Not greyed by the master switch: the button turns BattleText on again.
    local minimap = Setting(category, "minimap", "Minimap button")
    Settings.CreateCheckbox(category, minimap,
        "A button on the minimap: click it to turn battle text on or off, move the areas or test; right-click it for this page.")
    Settings.RegisterAddOnCategory(category)

    -- What shows. No switch of the main page greys these: a row greys only with a switch on its own page.
    local lines, ll = Settings.RegisterVerticalLayoutSubcategory(category, "Lines")
    Button("Each line", "Edit", function() BT.Window("lines") end, "Each kind of line on or off, its area, text, "
        .. "colour, sizes and pop. Also /bt lines.", ll, lines)
    Button("Areas", "Edit", function() BT.Window("areas") end, "Your own areas, and each area's path, side, "
        .. "height, speed, font, size, outline and crits. Also /bt areas.", ll, lines)
    Button("Hidden spells", "Edit", function() BT.Window("hidden") end, "Spells whose lines never show, everywhere "
        .. "or only in your hits, hits on you or notices. Also /bt filters.", ll, lines)
    Button("Spells", "Edit", function() BT.Window("spells") end, "A spell's own seconds to collect its lines, "
        .. "Never merge, and a name to show. Also /bt spells.", ll, lines)
    Header(ll, "Hits on you")
    Switch(lines, "inMelee", "Melee", "Melee hits on you.")
    Switch(lines, "inSpells", "Spells", "Spell and ranged hits on you, and falling, drowning and the like.")
    Switch(lines, "inDots", "Damage over time", "The ticks of damage over time on you.")
    Switch(lines, "inMisses", "Misses", "Miss!, Dodge!, Parry!, Block!, Resist! and the rest; your casts interrupted.")
    Switch(lines, "inHeals", "Heals", "Heals on you, with the healer's name.")
    Switch(lines, "inHots", "Heals over time", "The ticks of heals over time on you.")
    Header(ll, "Your hits")
    Switch(lines, "outMelee", "Melee", "Your melee hits.")
    Switch(lines, "outSpells", "Spells", "Your spell hits, shots and wand, weapon procs and poisons among them.")
    Switch(lines, "outDots", "Damage over time", "The ticks of your damage over time.")
    Switch(lines, "outMisses", "Misses", "When your attack misses, is dodged, parried, blocked or resisted; your interrupts and dispels.")
    Switch(lines, "outHeals", "Heals", "Your heals on yourself and others.")
    Switch(lines, "outHots", "Heals over time", "The ticks of your heals over time.")
    Header(ll, "Numbers")
    Slider(lines, "minDamage", "Hide damage below", 0, 2000, 10, "Damage smaller than this does not show. 0: every number.")
    Slider(lines, "minHeals", "Hide heals below", 0, 2000, 10, "Heals smaller than this do not show. 0: every number.")
    Slider(lines, "minPower", "Hide power below", 0, 200, 1, "Power gained or drained, smaller than this, does not show.")
    Row(Settings.CreateDropdown(lines, Setting(lines, "numbers", "Number style"), function()
        local c = Settings.CreateControlTextContainer()
        c:Add("plain", "Plain (12345)")
        c:Add("group", "Grouped (12,345)")
        c:Add("short", "Short (12K)")
        return c:GetData()
    end, "How amounts are written."), lines)
    Switch(lines, "overkill", "Overkill", "A killing hit shows the damage beyond the target's health: \"(300 overkill)\".")
    Switch(lines, "hideOverheals", "Hide full overheals", "A heal that healed nothing (+0) does not show. "
        .. "A heal over time tick that healed nothing never shows.")
    Header(ll, "Collect ticks")
    Slider(lines, "throttleDots", "Damage over time", 0, 10, 1, "Ticks of one spell collect for this many seconds "
        .. "and show as one line: \"312 [4 Hits]\". 0: each tick shows.")
    Slider(lines, "throttleHots", "Heals over time", 0, 10, 1, "Ticks of one heal collect for this many seconds "
        .. "and show as one line. 0: each tick shows.")
    Slider(lines, "throttlePower", "Power gains", 0, 10, 1, "Gains of one power collect for this many seconds "
        .. "and show as one line: \"+60 Energy\". 0: each shows.")
    Switch(lines, "merge", "Merge like lines", "Like lines within 0.3 seconds become one: \"420 [3 Hits, 1 Crit]\". "
        .. "Off: each shows at once.")
    Header(ll, "Partial effects")
    Switch(lines, "tailAbsorb", "Absorbed", "\"(120 absorbed)\" after a hit.")
    Switch(lines, "tailBlock", "Blocked", "\"(40 blocked)\" after a hit.")
    Switch(lines, "tailResist", "Resisted", "\"(60 resisted)\" after a hit.")
    Switch(lines, "tailCrushing", "Crushing", "\"(crushing)\" after a hit.")
    Switch(lines, "tailGlancing", "Glancing", "\"(glancing)\" after a hit.")
    Switch(lines, "tailOverheal", "Overheal", "The overheal after a heal: \"+300 <120>\".")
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
    Switch(lines, "extras", "Extra attacks and more", "Sword Specialization!, Resurrected (Halfwit), "
        .. "and gear worn down by a spell.")
    Switch(lines, "loot", "Loot", "+2 [Linen Cloth] for each item you loot, receive or make.")
    Row(Settings.CreateDropdown(lines, Setting(lines, "lootQuality", "Loot from"), function()
        local c = Settings.CreateControlTextContainer()
        for i, name in ipairs({ "Poor", "Common", "Uncommon", "Rare", "Epic" }) do c:Add(i - 1, name) end
        return c:GetData()
    end, "Items of a lower quality do not show."), lines)
    Switch(lines, "money", "Money", "The money you gain, in coins.")
    Switch(lines, "emotes", "Creature emotes", "What creatures and bosses do: \"Defias Thug attempts to run away in fear!\"")
    Switch(lines, "enemyBuffs", "Your enemy target's buffs", "+[Blessing of Protection] (Halfwit) when your "
        .. "hostile target gains a buff.")
end)

-- /bt opens the page; /bt on, off, test, move, lines, areas, filters and spells do the rest.
SLASH_BATTLETEXT1 = "/bt"
SlashCmdList.BATTLETEXT = function(msg)
    local word = string.lower((string.gsub(msg or "", "%s+", "")))
    if word == "on" or word == "off" then BT.SetEnabled(word == "on")
    elseif word == "test" then BT.Test()
    elseif word == "move" then BT.Move()
    elseif word == "lines" then BT.Window("lines")
    elseif word == "areas" then BT.Window("areas")
    elseif word == "filters" then BT.Window("hidden")
    elseif word == "spells" then BT.Window("spells")
    else BT.Open() end
end
