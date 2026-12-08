-- The BattleText pages in ClassicAPI's Settings window (AddOn Options, or /bt):
-- the look and the window's tabs, then a page each for Alerts, Hits, Numbers and
-- Notices, so no page needs much scrolling. A row's change runs
-- BT.apply[key] where something must change at once; the rest is read where it is used.
local _, BT = ...
local db = BattleTextDB

local function HasMana() return BT.hasMana end
local function Clearcasts() return BT.CLEARCASTERS[BT.class] == true end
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
    local function SliderOptions(low, high, step)
        local options = Settings.CreateSliderOptions(low, high, step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        return options
    end
    local function Slider(cat, key, label, low, high, step, tip)
        return Row(Settings.CreateSlider(cat, Setting(cat, key, label), SliderOptions(low, high, step), tip), cat)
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
    Header(layout, "The BattleText window")
    for _, tab in ipairs(BT.TABS) do
        Button(tab[3], "Edit", function() BT.Window(tab[1]) end, tab[4] .. " Also /bt " .. tab[5] .. ".")
    end
    -- Not greyed by the master switch: the button turns BattleText on again.
    local minimap = Setting(category, "minimap", "Minimap button")
    Settings.CreateCheckbox(category, minimap,
        "A button on the minimap: click it to turn battle text on or off, move the areas or test; right-click it for this page.")
    Settings.RegisterAddOnCategory(category)

    -- The other pages, one subject each. No switch of the main page greys them:
    -- a row greys only with a switch on its own page.
    local function Page(name)
        local cat, lay = Settings.RegisterVerticalLayoutSubcategory(category, name)
        return cat, lay
    end

    local alerts, al = Page("Alerts")
    Switch(alerts, "alertWindfury", "Windfury!", "When a Windfury Totem gives you an extra attack, in place of its own lines.")
    Switch(alerts, "alertLowHealth", "Low Health!", "When your health falls below the share below.")
    Slider(alerts, "lowHealth", "Low Health! below", 10, 90, 5, "Percent of your health.")
    Switch(alerts, "alertLowMana", "Low Mana!", "When your mana falls below the share below.", HasMana)
    Row(Settings.CreateSlider(alerts, Setting(alerts, "lowMana", "Low Mana! below"), SliderOptions(10, 90, 5),
        "Percent of your mana."), alerts, HasMana)
    Switch(alerts, "alertClearcasting", "Clearcasting!", "When Clearcasting lands on you, in place of its own line.", Clearcasts)
    Switch(alerts, "alertReady", "Ready alerts", "Riposte!, Overpower!, Revenge!, Execute! and the like, the moment the "
        .. "spell can be used on your target. Only for spells you know.", KnowsReady)
    Header(al, "Cooldowns")
    Switch(alerts, "alertCooldowns", "Cooldowns ready", "\"Vanish ready!\" when one of your spells or items "
        .. "(a trinket, a potion) comes off its cooldown. The global cooldown never counts; a spell hidden in "
        .. "notices (Hidden spells) says nothing.")
    Slider(alerts, "cooldownMin", "Shortest cooldown", 2, 60, 1, "Seconds: a shorter cooldown never says ready.")

    local hits, hl = Page("Hits")
    Header(hl, "Hits on you")
    Switch(hits, "inMelee", "Melee", "Melee hits on you.")
    Switch(hits, "inSpells", "Spells", "Spell and ranged hits on you, and falling, drowning and the like.")
    Switch(hits, "inDots", "Damage over time", "The ticks of damage over time on you.")
    Switch(hits, "inMisses", "Misses", "Miss!, Dodge!, Parry!, Block!, Resist! and the rest; your casts interrupted.")
    Switch(hits, "inHeals", "Heals", "Heals on you, with the healer's name.")
    Switch(hits, "inHots", "Heals over time", "The ticks of heals over time on you.")
    Header(hl, "Your hits")
    Switch(hits, "outMelee", "Melee", "Your melee hits.")
    Switch(hits, "outSpells", "Spells", "Your spell hits, shots and wand, weapon procs and poisons among them.")
    Switch(hits, "outDots", "Damage over time", "The ticks of your damage over time.")
    Switch(hits, "outMisses", "Misses", "When your attack misses, is dodged, parried, blocked or resisted; your interrupts and dispels.")
    Switch(hits, "outHeals", "Heals", "Your heals on yourself and others.")
    Switch(hits, "outHots", "Heals over time", "The ticks of your heals over time.")

    local numbers, nl = Page("Numbers")
    Slider(numbers, "minDamage", "Hide damage below", 0, 2000, 10, "Damage smaller than this does not show. 0: every number.")
    Slider(numbers, "minHeals", "Hide heals below", 0, 2000, 10, "Heals smaller than this do not show. 0: every number.")
    Slider(numbers, "minPower", "Hide power below", 0, 200, 1, "Power gained or drained, smaller than this, does not show.")
    Row(Settings.CreateDropdown(numbers, Setting(numbers, "numbers", "Number style"), function()
        local c = Settings.CreateControlTextContainer()
        c:Add("plain", "Plain (12345)")
        c:Add("group", "Grouped (12,345)")
        c:Add("short", "Short (12K)")
        return c:GetData()
    end, "How amounts are written."), numbers)
    Switch(numbers, "overkill", "Overkill", "A killing hit shows the damage beyond the target's health: \"(300 overkill)\".")
    Switch(numbers, "hideOverheals", "Hide full overheals", "A heal that healed nothing (+0) does not show. "
        .. "A heal over time tick that healed nothing never shows.")
    Header(nl, "Collect ticks")
    Slider(numbers, "throttleDots", "Damage over time", 0, 10, 1, "Ticks of one spell collect for this many seconds "
        .. "and show as one line: \"312 [4 Hits]\". 0: each tick shows.")
    Slider(numbers, "throttleHots", "Heals over time", 0, 10, 1, "Ticks of one heal collect for this many seconds "
        .. "and show as one line. 0: each tick shows.")
    Slider(numbers, "throttlePower", "Power gains", 0, 10, 1, "Gains of one power collect for this many seconds "
        .. "and show as one line: \"+60 Energy\". 0: each shows.")
    Switch(numbers, "merge", "Merge like lines", "Like lines within 0.3 seconds become one: \"420 [3 Hits, 1 Crit]\". "
        .. "Off: each shows at once.")
    Header(nl, "Partial effects")
    Switch(numbers, "tailAbsorb", "Absorbed", "\"(120 absorbed)\" after a hit.")
    Switch(numbers, "tailBlock", "Blocked", "\"(40 blocked)\" after a hit.")
    Switch(numbers, "tailResist", "Resisted", "\"(60 resisted)\" after a hit.")
    Switch(numbers, "tailCrushing", "Crushing", "\"(crushing)\" after a hit.")
    Switch(numbers, "tailGlancing", "Glancing", "\"(glancing)\" after a hit.")
    Switch(numbers, "tailOverheal", "Overheal", "The overheal after a heal: \"+300 <120>\".")

    local notices, ol = Page("Notices")
    Header(ol, "You")
    Switch(notices, "auras", "Buffs and debuffs", "[Sprint] when one lands on you, -[Sprint] when it fades, and stacks.")
    Switch(notices, "combat", "Combat", "+Combat and -Combat.")
    Switch(notices, "power", "Power", "+25 Energy and the like, and what is drained from you.")
    Switch(notices, "combo", "Combo points", "3 CP, 5 CP Finish It!", Combos)
    Switch(notices, "manaGains", "All mana gains", "Every rise of your mana shows, from any source. Spell mana gains "
        .. "are then left out, so none shows twice.", HasMana)
    Switch(notices, "extras", "Extra attacks and more", "Sword Specialization!, Resurrected (Halfwit), "
        .. "and gear worn down by a spell.")
    Header(ol, "Progress")
    Switch(notices, "progress", "XP and skill-ups", "120 XP, Swords: 251.")
    Switch(notices, "honor", "Honor and reputation", "+198 Honor, +25 Reputation (Stormwind).")
    Switch(notices, "kills", "Killing blows", "Killing Blow! with the name.")
    Header(ol, "Loot")
    Switch(notices, "loot", "Loot", "+2 [Linen Cloth] for each item you loot, receive or make.")
    Row(Settings.CreateDropdown(notices, Setting(notices, "lootQuality", "Loot from"), function()
        local c = Settings.CreateControlTextContainer()
        for i, name in ipairs({ "Poor", "Common", "Uncommon", "Rare", "Epic" }) do c:Add(i - 1, name) end
        return c:GetData()
    end, "Items of a lower quality do not show."), notices)
    Switch(notices, "money", "Money", "The money you gain, in coins.")
    Header(ol, "Around you")
    Switch(notices, "emotes", "Creature emotes", "What creatures and bosses do: \"Defias Thug attempts to run away in fear!\"")
    Switch(notices, "enemyBuffs", "Your enemy target's buffs", "+[Blessing of Protection] (Halfwit) when your "
        .. "hostile target gains a buff.")
end)

-- /bt opens the page; /bt on, off, test, move and each tab's word do the rest.
SLASH_BATTLETEXT1 = "/bt"
SlashCmdList.BATTLETEXT = function(msg)
    local word = string.lower((string.gsub(msg or "", "%s+", "")))
    if word == "on" or word == "off" then BT.SetEnabled(word == "on")
    elseif word == "test" then BT.Test()
    elseif word == "move" then BT.Move()
    else
        for _, tab in ipairs(BT.TABS) do
            if word == tab[5] then return BT.Window(tab[1]) end
        end
        BT.Open()
    end
end
