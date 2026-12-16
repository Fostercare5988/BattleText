-- Triggers: lines the player makes. A trigger is one "when" (an aura gained or
-- faded, health or power below a share, a spell that lights up, a dodge, a crit,
-- a cast, your target's cast), what it watches (you or your target, a spell, a
-- number), and what shows: text, colour, area, size, pop and a sound. The
-- window's Triggers tab edits db.triggers; Combat.lua calls BT.Fire for the
-- combat log's whens; the unit and spell events here are registered only while a
-- trigger needs them.
local _, BT = ...
local db = BattleTextDB

-- The whens, in menu order: unit (you or your target), spell (needed or may be
-- left empty), value (its caption and default) and the events behind it.
BT.WHEN = {
    { id = "aura", label = "An aura is gained", unit = true, spell = "need", value = "At stacks", default = 1 },
    { id = "fade", label = "An aura fades", unit = true, spell = "need" },
    { id = "health", label = "Health falls below", unit = true, value = "Percent", default = 30 },
    { id = "power", label = "Mana, rage or energy falls below", unit = true, value = "Percent", default = 30 },
    { id = "usable", label = "A spell lights up", spell = "need" },
    { id = "cast", label = "You cast a spell", spell = "need" },
    { id = "targetCast", label = "Your target starts a cast", spell = "may" },
    { id = "crit", label = "You crit", spell = "may", value = "At least", default = 0 },
    { id = "dodge", label = "You dodge" }, { id = "parry", label = "You parry" }, { id = "block", label = "You block" },
    { id = "dodged", label = "Your attack is dodged" }, { id = "parried", label = "Your attack is parried" },
}
local WHEN = {}
for _, w in ipairs(BT.WHEN) do WHEN[w.id] = w end
BT.WHEN_BY_ID = WHEN
BT.UNITS = { { "player", "You" }, { "target", "Your target" } }

-- A new trigger: a gained aura on you, as a big yellow line that pops.
function BT.NewTrigger()
    local t = { on = true, when = "aura", unit = "player", spell = "", value = 1, text = "%s!", r = 1, g = 1, b = 0,
        area = "Notification", size = 26, pop = true }
    table.insert(db.triggers, t) -- as DeleteTrigger's table.remove counts (KP-65)
    BT.TriggersChanged()
    return t
end

-- What a trigger may hold; anything else goes at load (KP-64).
local FIELD = { on = "boolean", when = "string", unit = "string", spell = "string", value = "number",
    combat = "boolean", text = "string", r = "number", g = "number", b = "number", area = "string",
    size = "number", pop = "boolean", sound = "string" }
local function FieldOK(field, value)
    if type(value) ~= FIELD[field] then return false end
    if field == "unit" then return value == "player" or value == "target" end
    if field == "text" then return BT.TextOK(value) end
    if field == "area" then return BT.areas[value] ~= nil end
    if field == "sound" then return BT.SOUND[value] ~= nil end
    if field == "size" then return value >= 8 and value <= 64 end
    if field == "r" or field == "g" or field == "b" then return value >= 0 and value <= 1 end
    if field == "value" then return value >= 0 end
    return true
end
-- One field of one trigger; a value it cannot take is not written.
function BT.SetTrigger(t, field, value)
    if value ~= nil and not FieldOK(field, value) then return false end
    t[field] = value
    BT.TriggersChanged()
    return true
end
function BT.DeleteTrigger(t)
    for i, own in ipairs(db.triggers) do
        if own == t then table.remove(db.triggers, i); break end
    end
    BT.TriggersChanged()
end
-- An area deleted (Core.lua): its triggers go to the notices.
function BT.TriggerAreaGone(name)
    for _, t in ipairs(db.triggers) do
        if t.area == name then t.area = "Notification" end
    end
    BT.TriggersChanged()
end

db.triggers = type(db.triggers) == "table" and db.triggers or {}
for i = #db.triggers, 1, -1 do
    local t = db.triggers[i]
    if type(t) ~= "table" or not WHEN[t.when] then
        table.remove(db.triggers, i)
    else
        for field, value in pairs(t) do
            if not FIELD[field] or not FieldOK(field, value) then t[field] = nil end
        end
        t.text = t.text or "%s!"
        t.area = t.area or "Notification"
        if t.on == nil then t.on = true end
    end
end

-- The triggers by when, made again at each change; Combat.lua asks BT.watch[when]
-- before it calls BT.Fire. Each trigger shows through a kind of its own (Display.lua),
-- which also holds what changes in play (last, armed, open), so the saved trigger
-- (and an exported profile) holds only what the player chose.
local watch = BT.watch -- Core.lua, so Combat.lua holds it before this file loads
local kinds = setmetatable({}, { __mode = "k" }) -- trigger -> its kind
local function Kind(t)
    local kind = kinds[t]
    if not kind then
        kind = { id = "TRIGGER", group = "TRIGGER", on = true }
        kinds[t] = kind
    end
    kind.area, kind.text, kind.r, kind.g, kind.b = t.area, t.text, t.r or 1, t.g or 1, t.b or 1
    kind.size = t.size or 26
    kind.critSize, kind.pop, kind.sound = kind.size, t.pop and true or false, t.sound
    kind.named = string.find(t.text, "%n", 1, true) ~= nil
    BT.FormatsChanged(kind)
    return kind
end
BT.TriggerKind = Kind

local frame = CreateFrame("Frame")
local Need -- registers the events the triggers need
function BT.TriggersChanged()
    table.wipe(watch)
    for _, t in ipairs(db.triggers) do
        local w = WHEN[t.when]
        if t.on and (w.spell ~= "need" or (t.spell or "") ~= "") then
            Kind(t)
            watch[t.when] = watch[t.when] or {}
            table.insert(watch[t.when], t)
        end
    end
    Need()
    BT.Filter() -- your target's auras and casts reach Lua only while a trigger reads them
end

-- Show a trigger: at most once a second each, and only in combat when it says so.
local function Show(t, amount, spell, name, icon)
    local kind, now = kinds[t], GetTime()
    if kind.last and now - kind.last < 1 then return end
    if t.combat and not UnitAffectingCombat("player") then return end
    kind.last = now
    BT.Notice(kind, amount, spell, name, icon)
end

-- A when from the combat log or a cast: unit, spell, the number (stacks, damage).
-- The spell is its whole name in any case (strcmputf8i, Lua.md: no new strings).
-- An aura shows when its stacks reach the trigger's (0 or 1: when it is gained);
-- a crit when its damage is at least the trigger's.
local function Reached(when, t, amount)
    if when == "aura" then return (amount or 1) == math.max(t.value or 1, 1) end
    return not WHEN[when].value or (amount or 0) >= (t.value or 0)
end
local function Spell(t, spell)
    return (t.spell or "") == "" or spell ~= nil and strcmputf8i(t.spell, spell) == 0
end
function BT.Fire(when, unit, spell, amount, icon, name)
    local list = watch[when]
    if not list then return end
    for _, t in ipairs(list) do
        if (not WHEN[when].unit or t.unit == unit) and Spell(t, spell) and Reached(when, t, amount) then
            Show(t, amount, spell, name, icon)
        end
    end
end

-- Health and power: a trigger shows when its unit falls through its share, and
-- again only after it rose above. A new target is looked at at once.
local function Share(when, unit)
    local value, max
    if when == "health" then value, max = UnitHealth(unit), UnitHealthMax(unit)
    else value, max = UnitPower(unit), UnitPowerMax(unit) end
    if not max or max <= 0 or (when == "health" and value <= 0) then return nil end
    return value * 100 / max
end
local function Watch(when, unit)
    local list = watch[when]
    if not list then return end
    for _, t in ipairs(list) do
        if t.unit == unit then
            local kind, share = kinds[t], Share(when, unit)
            local low = share ~= nil and share < (t.value or 0)
            if low and kind.armed then Show(t, math.floor(share + 0.5), nil, unit == "target" and UnitName(unit) or nil) end
            kind.armed = share ~= nil and not low
        end
    end
end
-- show: a new target already below its share shows; at login or a change, nothing does.
local function Arm(when, unit, show)
    local list = watch[when]
    if not list then return end
    for _, t in ipairs(list) do
        if t.unit == unit then
            local share = Share(when, unit)
            kinds[t].armed = show or share ~= nil and share >= (t.value or 0)
        end
    end
    if show then Watch(when, unit) end
end

-- A spell that lights up (### C_Spell.IsSpellReactiveReady, by name); a combo
-- target other than yours does not count. Registered only while one is watched.
local function Usable()
    local target = UnitGUID("target")
    for _, t in ipairs(watch.usable) do
        local kind = kinds[t]
        local ready, comboTarget = C_Spell.IsSpellReactiveReady(t.spell)
        ready = ready and (comboTarget == nil or comboTarget == target) or false
        if ready and not kind.open then
            local _, _, icon = GetSpellInfo(t.spell)
            Show(t, nil, t.spell, nil, icon)
        end
        kind.open = ready
    end
end

local on = {}
frame:SetScript("OnEvent", function(_, event, a1, a2, a3) on[event](a1, a2, a3) end)
on.UNIT_HEALTH = function(unit) Watch("health", unit) end
on.UNIT_POWER_UPDATE = function(unit) Watch("power", unit) end
on.PLAYER_TARGET_CHANGED = function()
    Arm("health", "target", true)
    Arm("power", "target", true)
end
on.SPELL_UPDATE_USABLE = Usable
on.UNIT_SPELLCAST_SUCCEEDED = function(_, _, id)
    local name, _, icon = GetSpellInfo(id)
    if name then BT.Fire("cast", nil, name, nil, icon) end
end

local function Units(when)
    local list, player, target = watch[when], false, false
    if not list then return false, false end
    for _, t in ipairs(list) do
        if t.unit == "target" then target = true else player = true end
    end
    return player, target
end
local function Unit(event, player, target)
    frame:UnregisterEvent(event)
    if not db.enabled then return end
    if player and target then frame:RegisterUnitEvent(event, "player", "target")
    elseif player then frame:RegisterUnitEvent(event, "player")
    elseif target then frame:RegisterUnitEvent(event, "target") end
end
Need = function()
    local hp, ht = Units("health")
    local pp, pt = Units("power")
    Unit("UNIT_HEALTH", hp, ht)
    Unit("UNIT_POWER_UPDATE", pp, pt)
    Unit("UNIT_SPELLCAST_SUCCEEDED", watch.cast ~= nil, false)
    local function Event(event, needed)
        if db.enabled and needed then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
    Event("PLAYER_TARGET_CHANGED", ht or pt)
    Event("SPELL_UPDATE_USABLE", watch.usable ~= nil)
    if db.enabled then
        if hp then Arm("health", "player") end
        if pp then Arm("power", "player") end
        if ht then Arm("health", "target") end
        if pt then Arm("power", "target") end
    end
end

-- At login (this also sets the combat log filter), and when BattleText is turned
-- on or off (Notices.lua's apply).
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function() BT.TriggersChanged() end)
