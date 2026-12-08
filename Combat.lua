-- Combat: your own fight from the combat log. The client's one filter is set to
-- you, so the fights of others never reach Lua (CombatLogAddFilter). BattleText
-- owns that filter; no other installed addon uses it (2026-11-22).
local _, BT = ...
local db = BattleTextDB

-- The kinds of line: area, text, colour, size, crit size, whether it pops, and
-- whether the text names the other unit (%n, worked out in Apply below). The old
-- defaults (BattleText 2.4.3 Defaults.lua), without the pet rows. %a is always a
-- number (Display.lua).
local I, O, N = "Incoming", "Outgoing", "Notification"
local MINUS = "|cffff0000-|r"
local function K(area, text, r, g, b, size, critSize, pop)
    return { area = area, text = text, r = r, g = g, b = b, size = size or 20, critSize = critSize or 26, pop = pop }
end
local SWORDS = "Interface\\Icons\\Ability_DualWield"
BT.kinds = {
    IN_HIT = K(I, MINUS .. "%a", 1, 1, 1), IN_SPELL = K(I, MINUS .. "%a", 1, 1, 0), IN_DOT = K(I, MINUS .. "%a", 1, 1, 0),
    IN_MISS = K(I, "Miss!", 0, 0, 1), IN_DODGE = K(I, "Dodge!", 0, 0, 1), IN_PARRY = K(I, "Parry!", 0, 0, 1),
    IN_BLOCK = K(I, "Block!", 0, 0, 1), IN_ABSORB = K(I, "Absorb!", 1, 1, 0), IN_IMMUNE = K(I, "Immune!", 1, 1, 0),
    IN_EVADE = K(I, "Evade!", 1, 1, 0),
    IN_SPELL_MISS = K(I, "Miss!", 0, 0, 1), IN_SPELL_DODGE = K(I, "Dodge!", 0, 0, 1), IN_SPELL_PARRY = K(I, "Parry!", 0, 0, 1),
    IN_SPELL_BLOCK = K(I, "Block!", 0, 0, 1), IN_SPELL_RESIST = K(I, "(%s) Resist!", 0.502, 0, 0.502),
    IN_SPELL_ABSORB = K(I, "(%s) Absorb!", 1, 1, 0), IN_SPELL_IMMUNE = K(I, "(%s) Immune!", 1, 1, 0),
    IN_SPELL_REFLECT = K(I, "(%s) Reflect!", 0.502, 0, 0.502), IN_SPELL_EVADE = K(I, "(%s) Evade!", 1, 1, 0),
    IN_HEAL = K(I, "+%a%n", 0, 1, 0), IN_HOT = K(I, "+%a%n", 0, 1, 0), IN_ENV = K(I, MINUS .. "%a %s", 1, 0, 0),
    IN_INTERRUPT = K(I, "Interrupted [%s]", 1, 0.502, 0),

    OUT_HIT = K(O, "%a", 1, 1, 1), OUT_SPELL = K(O, "%a", 1, 1, 0), OUT_DOT = K(O, "%a", 1, 1, 0),
    OUT_MISS = K(O, "Miss!", 0, 0, 1), OUT_DODGE = K(O, "Dodge!", 0, 0, 1), OUT_PARRY = K(O, "Parry!", 0, 0, 1),
    OUT_BLOCK = K(O, "Block!", 0, 0, 1), OUT_ABSORB = K(O, "Absorb!", 1, 1, 0), OUT_IMMUNE = K(O, "Immune!", 1, 1, 0),
    OUT_EVADE = K(O, "Evade!", 1, 0.502, 0, 22),
    OUT_SPELL_MISS = K(O, "Miss!", 1, 1, 0), OUT_SPELL_DODGE = K(O, "Dodge!", 1, 1, 0), OUT_SPELL_PARRY = K(O, "Parry!", 1, 1, 0),
    OUT_SPELL_BLOCK = K(O, "Block!", 1, 1, 0), OUT_SPELL_RESIST = K(O, "Resist!", 0.502, 0.502, 0.698),
    OUT_SPELL_ABSORB = K(O, "(%s) Absorb!", 1, 1, 0), OUT_SPELL_IMMUNE = K(O, "(%s) Immune!", 1, 1, 0),
    OUT_SPELL_REFLECT = K(O, "(%s) Reflect!", 1, 1, 0), OUT_SPELL_EVADE = K(O, "(%s) Evade!", 1, 0.502, 0, 22),
    OUT_HEAL = K(O, "+%a", 0, 1, 0, 20, 22), OUT_HOT = K(O, "+%a", 0, 1, 0),
    OUT_INTERRUPT = K(O, "Interrupt! [%s]", 1, 0.502, 0),
    OUT_DISPEL = K(O, "Dispel! [%s]", 1, 0.502, 0), OUT_DISPEL_FAILED = K(O, "Dispel failed [%s]", 1, 0.502, 0),

    DEBUFF = K(N, "[%s]", 0, 0.502, 0.502), DEBUFF_STACK = K(N, "[%s %a]", 0, 0.502, 0.502),
    BUFF = K(N, "[%s]", 0.698, 0.698, 0), BUFF_STACK = K(N, "[%s %a]", 0.698, 0.698, 0),
    BUFF_FADE = K(N, "-[%s]", 0.698, 0.698, 0),
    COMBAT_ENTER = K(N, "+Combat", 1, 0.25, 0.25), COMBAT_LEAVE = K(N, "-Combat", 0.25, 1, 0.25),
    POWER_GAIN = K(N, "+%a %s", 0.31, 0.31, 0.878), POWER_LOSS = K(N, MINUS .. "%a %s", 0.757, 0.271, 0.824),
    MANA_GAIN = K(N, "+%a Mana", 0.31, 0.31, 0.878),
    CP = K(N, "%a CP", 1, 0.502, 0), CP_FULL = K(N, "%a CP Finish It!", 1, 0.502, 0),
    HONOR = K(N, "+%a Honor", 0.502, 0.502, 0.698), SKILL = K(N, "%s: %a", 0.333, 0.333, 1),
    REP_GAIN = K(N, "+%a Reputation%n", 0.502, 0.502, 0.698), REP_LOSS = K(N, MINUS .. "%a Reputation%n", 0.502, 0.502, 0.698),
    XP = K(N, "%a XP", 0.756, 0.27, 0.823, 26, nil, true),
    KILL_PLAYER = K(N, "Killing Blow!%n", 0.333, 0.333, 1, 20, nil, true),
    KILL_NPC = K(N, "Killing Blow!%n", 0.333, 0.333, 1, 20, nil, true),
    EXTRA_ATTACK = K(N, "%s!", 1, 1, 0), RESURRECT = K(N, "Resurrected%n", 0.4, 1, 0.4),
    DURABILITY = K(N, "-Durability [%s]", 1, 0.25, 0.25),
    LOOT = K(N, "+%a %s", 1, 1, 1), MONEY = K(N, "+%s", 1, 1, 1), EMOTE = K(N, "%s", 1, 0.502, 0.251),
    ENEMY_BUFF = K(N, "+[%s]%n", 1, 0.25, 0.25),
    -- The alerts (the old triggers).
    WINDFURY = K(N, "Windfury!", 1, 1, 0, 26, nil, true), CLEARCASTING = K(N, "Clearcasting!", 1, 1, 0, 26, nil, true),
    LOW_HEALTH = K(N, "Low Health! (%a)", 1, 0.502, 0.502, 26), LOW_MANA = K(N, "Low Mana! (%a)", 0.502, 0.502, 1, 26),
    READY = K(N, "%s!", 1, 1, 0, 26, nil, true), COOLDOWN = K(N, "%s ready!", 0.4, 1, 0.4, 22),
}
local KINDS = BT.kinds
KINDS.COMBAT_ENTER.tint, KINDS.COMBAT_ENTER.iconScale = { 1, 0.2, 0.2 }, 2
KINDS.COMBAT_LEAVE.tint, KINDS.COMBAT_LEAVE.iconScale = { 0.2, 1, 0.2 }, 2
BT.SWORDS = SWORDS

-- The page's row for each kind of line (Lines page): hits on you and your hits by
-- melee, spells (falling with them), damage over time, misses, heals and heals over
-- time, and the notices by kind. The alerts have rows of their own.
local NOTICES = { DEBUFF = "auras", DEBUFF_STACK = "auras", BUFF = "auras", BUFF_STACK = "auras", BUFF_FADE = "auras",
    COMBAT_ENTER = "combat", COMBAT_LEAVE = "combat", POWER_GAIN = "power", POWER_LOSS = "power",
    CP = "combo", CP_FULL = "combo", XP = "progress", SKILL = "progress",
    HONOR = "honor", REP_GAIN = "honor", REP_LOSS = "honor", KILL_PLAYER = "kills", KILL_NPC = "kills",
    EXTRA_ATTACK = "extras", RESURRECT = "extras", DURABILITY = "extras", LOOT = "loot", MONEY = "money",
    EMOTE = "emotes", ENEMY_BUFF = "enemyBuffs" }
local ROW = { HIT = "Melee", SPELL = "Spells", ENV = "Spells", DOT = "Dots", HEAL = "Heals", HOT = "Hots" }
for name, kind in pairs(KINDS) do
    local side, what = string.match(name, "^(%u+)_(.+)$")
    if side == "IN" or side == "OUT" then
        kind.key = string.lower(side) .. (ROW[what] or "Misses")
        kind.min = (what == "HEAL" or what == "HOT") and "minHeals" or "minDamage"
    else
        kind.key = NOTICES[name]
    end
end

-- Lookups made once: hits by side and kind, misses by side, spell or melee, and
-- missType (a parry deflected is a parry; a melee resist or reflect is a spell's).
local HITS, MISSES, HEALS = {}, {}, { IN = { [false] = KINDS.IN_HEAL, [true] = KINDS.IN_HOT },
    OUT = { [false] = KINDS.OUT_HEAL, [true] = KINDS.OUT_HOT } }
for _, side in ipairs({ "IN", "OUT" }) do
    HITS[side] = { melee = KINDS[side .. "_HIT"], spell = KINDS[side .. "_SPELL"], dot = KINDS[side .. "_DOT"] }
    MISSES[side] = { [false] = {}, [true] = {} }
    for _, miss in ipairs({ "MISS", "DODGE", "PARRY", "BLOCK", "ABSORB", "IMMUNE", "EVADE", "RESIST", "REFLECT" }) do
        local spell = KINDS[side .. "_SPELL_" .. miss]
        MISSES[side][true][miss] = spell
        MISSES[side][false][miss] = KINDS[side .. "_" .. miss] or spell
    end
    MISSES[side][true].DEFLECT, MISSES[side][false].DEFLECT = MISSES[side][true].PARRY, MISSES[side][false].PARRY
end
KINDS.POWER_GAIN.min, KINDS.POWER_LOSS.min, KINDS.MANA_GAIN.min = "minPower", "minPower", "minPower"
-- The kinds whose lines collect for the page's seconds (Display.lua, Hold).
for _, side in ipairs({ "IN", "OUT" }) do
    KINDS[side .. "_DOT"].throttle, KINDS[side .. "_HOT"].throttle = "throttleDots", "throttleHots"
end
KINDS.POWER_GAIN.throttle, KINDS.MANA_GAIN.throttle = "throttlePower", "throttlePower"

-- The window's Lines tab: each kind's group and name. Its On, area, text, colour,
-- sizes and pop are the player's to change: db.kinds[KEY] holds only what differs
-- from the defaults above, which stay in code (BT.base).
local ALERTS = { WINDFURY = true, CLEARCASTING = true, LOW_HEALTH = true, LOW_MANA = true, READY = true, COOLDOWN = true }
local LABELS = { INTERRUPT = "Interrupt", DISPEL = "Dispel", DISPEL_FAILED = "Dispel failed",
    EXTRA_ATTACK = "Extra attacks", RESURRECT = "Resurrected", DURABILITY = "Durability lost", LOOT = "Loot",
    MONEY = "Money", EMOTE = "Creature emotes", ENEMY_BUFF = "Buff on your enemy target", HIT = "Melee hit", SPELL = "Spell hit", DOT = "Damage over time", HEAL = "Heal", HOT = "Heal over time",
    ENV = "Falling, drowning, lava", DEBUFF = "Debuff gained", DEBUFF_STACK = "Debuff stacks", BUFF = "Buff gained",
    BUFF_STACK = "Buff stacks", BUFF_FADE = "Aura faded", COMBAT_ENTER = "+Combat", COMBAT_LEAVE = "-Combat",
    POWER_GAIN = "Power gained", POWER_LOSS = "Power drained", MANA_GAIN = "Mana gained (all mana gains)",
    CP = "Combo points", CP_FULL = "Combo points full", HONOR = "Honor", SKILL = "Skill-up",
    REP_GAIN = "Reputation gained", REP_LOSS = "Reputation lost", XP = "Experience",
    KILL_PLAYER = "Killing blow on a player", KILL_NPC = "Killing blow on a creature", WINDFURY = "Windfury!",
    CLEARCASTING = "Clearcasting!", LOW_HEALTH = "Low Health!", LOW_MANA = "Low Mana!", READY = "Ready alerts",
    COOLDOWN = "Cooldown ready" }
local EDIT = { on = "boolean", area = "string", text = "string", r = "number", g = "number", b = "number",
    size = "number", critSize = "number", pop = "boolean", sound = "string" }
BT.base = {}
for key, kind in pairs(KINDS) do
    local side, what = string.match(key, "^(%u+)_(.+)$")
    if side == "IN" or side == "OUT" then
        kind.group = side
        local miss = string.match(what, "^SPELL_(.+)$")
        kind.label = LABELS[what] or (miss and "Spell " .. string.lower(miss) or
            string.upper(string.sub(what, 1, 1)) .. string.lower(string.sub(what, 2)))
    else
        kind.group = ALERTS[key] and "ALERT" or "NOTICE"
        kind.label = LABELS[key] or key
    end
    kind.id, kind.on, kind.pop = key, true, kind.pop or false
    local base = {}
    for field in pairs(EDIT) do base[field] = kind[field] end
    BT.base[key] = base
end

-- A text the line can show: %a, %s and %n each at most once, and %% for a percent sign.
function BT.TextOK(text)
    if type(text) ~= "string" or text == "" then return false end
    for _, slot in ipairs({ "%%a", "%%s", "%%n" }) do
        local _, n = string.gsub(text, slot, "")
        if n > 1 then return false end
    end
    return not string.find((string.gsub(text, "%%[asn%%]", "")), "%", 1, true)
end
local function Valid(key, field, value)
    if type(value) ~= EDIT[field] or value == BT.base[key][field] then return false end
    if field == "area" then return BT.areas[value] ~= nil end
    if field == "text" then return BT.TextOK(value) end
    if field == "sound" then return BT.SOUND[value] ~= nil end
    if field == "size" or field == "critSize" then return value >= 8 and value <= 64 end
    if field == "r" or field == "g" or field == "b" then return value >= 0 and value <= 1 end
    return true
end
local function Apply(key)
    local kind, base, own = KINDS[key], BT.base[key], db.kinds[key]
    for field in pairs(EDIT) do
        local value = own and own[field]
        if value == nil then value = base[field] end
        kind[field] = value
    end
    kind.named = string.find(kind.text, "%n", 1, true) ~= nil
    BT.FormatsChanged(kind)
end
-- One field of one kind; a value equal to the default clears the change.
function BT.SetKind(key, field, value)
    local own = db.kinds[key] or {}
    if Valid(key, field, value) then own[field] = value else own[field] = nil end
    db.kinds[key] = next(own) and own or nil
    Apply(key)
end
-- An area deleted (Core.lua): the kinds sent there go back to their own.
function BT.AreaGone(name)
    for key, own in pairs(db.kinds) do
        if own.area == name then BT.SetKind(key, "area", nil) end
    end
end
function BT.ResetKind(key)
    db.kinds[key] = nil
    Apply(key)
end
-- At load: a change to a kind or a field nothing has, or a value it cannot take, goes.
db.kinds = db.kinds or {}
for key, own in pairs(db.kinds) do
    if not KINDS[key] or type(own) ~= "table" then
        db.kinds[key] = nil
    else
        for field, value in pairs(own) do
            if not Valid(key, field, value) then own[field] = nil end
        end
        if next(own) == nil then db.kinds[key] = nil end
    end
end
for key in pairs(KINDS) do Apply(key) end

local POWER = { [0] = "Mana", [1] = "Rage", [3] = "Energy" }

-- The hidden spells (Filters.lua, db.filters): a line shows nothing when its spell's
-- name holds a listed name, any case, in a place its entry names: "in", "out" or
-- "notices". The line's spell name is searched, never its text.
local hidden = {} -- spell name -> the places it is hidden ({ out = true }) or false, made at its first line
local PLACE = { IN = "in", OUT = "out" }
-- The spells of this session's lines, newest first, for the window's Recent menu.
local RECENT = 20
BT.recent = {}
local function Seen(spell, spellID, school)
    for _, seen in ipairs(BT.recent) do if seen.name == spell then return end end
    table.insert(BT.recent, 1, { name = spell, spellID = spellID ~= 0 and spellID or nil, school = school })
    BT.recent[RECENT + 1] = nil
end
local function Hidden(spell, place, spellID, school)
    if not spell then return false end
    local found = hidden[spell]
    if found == nil then
        found = false
        local low = string.lower(spell)
        for _, f in ipairs(db.filters) do
            if string.find(low, string.lower(f.name), 1, true) then
                found = found or {}
                if f.where == "all" then found["in"], found.out, found.notices = true, true, true
                else found[f.where] = true end
            end
        end
        hidden[spell] = found
        Seen(spell, spellID, school)
    end
    return found and found[place] or false
end
BT.Hidden = Hidden -- the cooldown notices (Notices.lua)
-- A changed list is worked out again at each spell's next line.
function BT.FiltersChanged() table.wipe(hidden) end

-- Alerts that replace their aura's line. The aura names, in the OctoWoW database
-- (2026-12-08): Windfury Totem 8516, the proc that gives the extra attack (122
-- attack power, 1.5 s), and Clearcasting 12536 (mage), 16246 (shaman) and 16870
-- (druid, Omen of Clarity).
local AURA_ALERTS = { ["Windfury Totem"] = "alertWindfury", Clearcasting = "alertClearcasting" }
BT.CLEARCASTERS = { MAGE = true, SHAMAN = true, DRUID = true } -- the page's row shows for them
local function Alerted(spell)
    local key = AURA_ALERTS[spell]
    if not key or not db[key] then return nil end
    if key == "alertClearcasting" and not BT.CLEARCASTERS[BT.class] then return nil end
    return key
end
local function AuraAlert(spell, spellID)
    local key = Alerted(spell)
    if not key then return false end
    BT.Notice(key == "alertWindfury" and KINDS.WINDFURY or KINDS.CLEARCASTING, nil, nil, nil, C_Spell.GetSpellTexture(spellID))
    return true
end

-- The values of the event being handled (COMBAT_LOG_EVENT): v1... follow the 11 common ones.
local me
local sub, srcGUID, srcName, dstGUID, dstName, dstFlags
local v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12
local handlers = {}
local watch = BT.watch -- the triggers by when (Triggers.lua)
-- Misses that are a trigger's when: yours avoided, or what you avoid.
local MISS_WHEN = { IN = { DODGE = "dodge", PARRY = "parry", DEFLECT = "parry", BLOCK = "block" },
    OUT = { DODGE = "dodged", PARRY = "parried", DEFLECT = "parried" } }

-- Your side of the event and the other unit: hits on you, else your hits.
local function Other()
    if dstGUID == me then return "IN", srcName, srcGUID end
    if srcGUID == me then return "OUT", dstName, dstGUID end
end

local function Hit(spellID, spell, amount, school, resisted, blocked, absorbed, critical, glancing, crushing, dot, overkill)
    local side, name, guid = Other()
    if not side then return end
    if side == "OUT" and critical and watch.crit then BT.Fire("crit", nil, spell, amount, spellID and BT.Icon(spellID, school), name) end
    if side == "IN" and blocked and watch.block then BT.Fire("block", nil, spell, blocked, nil, name) end
    if Hidden(spell, PLACE[side], spellID, school) then return end
    if (amount or 0) == 0 and absorbed then
        return BT.Queue(MISSES[side][spell ~= nil].ABSORB, nil, spell, spellID, name, guid)
    end
    local partial, part
    if crushing then partial = "CRUSHING"
    elseif glancing then partial = "GLANCING"
    elseif absorbed then partial, part = "ABSORB", absorbed
    elseif blocked then partial, part = "BLOCK", blocked
    elseif resisted then partial, part = "RESIST", resisted
    elseif db.overkill and (overkill or 0) > 0 then partial, part = "OVERKILL", overkill end
    local kind = HITS[side][dot and "dot" or spell and "spell" or "melee"]
    BT.Queue(kind, amount or 0, spell, spellID, name, guid, school, critical, partial, part)
end

local function Miss(spellID, spell, missType)
    local side, name, guid = Other()
    if not side then return end
    local when = MISS_WHEN[side][missType]
    if when and watch[when] then BT.Fire(when, nil, spell, nil, nil, name) end
    if Hidden(spell, PLACE[side], spellID) then return end
    local kind = MISSES[side][spell ~= nil][missType]
    if kind then BT.Queue(kind, nil, spell, spellID, name, guid) end
end

-- Melee: amount, overkill, school, resisted, blocked, absorbed, critical, glancing, crushing.
handlers.SWING_DAMAGE = function() Hit(nil, nil, v1, v3, v4, v5, v6, v7, v8, v9, nil, v2) end
handlers.SWING_MISSED = function() Miss(nil, nil, v1) end
-- Spells: spellId, spellName, spellSchool, then the same.
local function SpellHit() Hit(v1, v2, v4, v6, v7, v8, v9, v10, v11, v12, sub == "SPELL_PERIODIC_DAMAGE", v5) end
handlers.SPELL_DAMAGE, handlers.SPELL_PERIODIC_DAMAGE, handlers.RANGE_DAMAGE, handlers.DAMAGE_SPLIT = SpellHit, SpellHit, SpellHit, SpellHit
local function SpellMiss() Miss(v1, v2, v4) end
handlers.SPELL_MISSED, handlers.SPELL_PERIODIC_MISSED, handlers.RANGE_MISSED = SpellMiss, SpellMiss, SpellMiss
-- A damage shield names its spell when its owner has one of that school; else spell 0, no name.
handlers.DAMAGE_SHIELD = function()
    if v1 == 0 then Hit(nil, "Damage Shield", v4, v6, v7, v8, v9, v10, v11, v12)
    else Hit(v1, v2 or "Damage Shield", v4, v6, v7, v8, v9, v10, v11, v12) end
end
handlers.DAMAGE_SHIELD_MISSED = function()
    if v1 == 0 then Miss(nil, "Damage Shield", v4) else Miss(v1, v2 or "Damage Shield", v4) end
end

-- Heals: amount, overhealing, absorbed, critical. Shown is what it healed, the
-- overheal after it; an over-time tick that healed nothing is left out, and a heal
-- that healed nothing with the page's "Hide full overheals".
local function Heal()
    local side, name, guid = Other()
    if not side or Hidden(v2, PLACE[side], v1) then return end
    local overheal = v5 or 0
    local amount = math.max((v4 or 0) - overheal, 0)
    local hot = sub == "SPELL_PERIODIC_HEAL"
    if amount == 0 and overheal > 0 and (hot or db.hideOverheals) then return end
    BT.Queue(HEALS[side][hot], amount, v2, v1, name, guid, nil, v7, overheal > 0 and "OVERHEAL" or nil, overheal)
end
handlers.SPELL_HEAL, handlers.SPELL_PERIODIC_HEAL = Heal, Heal

-- Power you gain (amount, powerType); spell mana is left out while every rise of mana shows.
local function Energize()
    local power = dstGUID == me and POWER[tonumber(v5)]
    if not power or Hidden(v2, "notices", v1) or (power == "Mana" and BT.hasMana and db.manaGains) then return end
    BT.Power(KINDS.POWER_GAIN, v4 or 0, power, v1 and C_Spell.GetSpellTexture(v1))
end
handlers.SPELL_ENERGIZE, handlers.SPELL_PERIODIC_ENERGIZE = Energize, Energize
-- Power taken from you.
local function Drain()
    local power = dstGUID == me and POWER[tonumber(v5)]
    if not power or (v4 or 0) <= 0 or Hidden(v2, "notices", v1) then return end
    BT.Notice(KINDS.POWER_LOSS, v4, power, nil, v1 and C_Spell.GetSpellTexture(v1))
end
handlers.SPELL_DRAIN, handlers.SPELL_PERIODIC_DRAIN, handlers.SPELL_LEECH, handlers.SPELL_PERIODIC_LEECH = Drain, Drain, Drain, Drain

-- An interrupt: the spell that did it, then the one it stopped (extraSpellId,
-- extraSpellName; CombatLog.md and Events.md). The line names the stopped spell.
handlers.SPELL_INTERRUPT = function()
    local side, name, guid = Other()
    if not side or Hidden(v5, PLACE[side], v4, v6) then return end
    BT.Queue(side == "IN" and KINDS.IN_INTERRUPT or KINDS.OUT_INTERRUPT, nil, v5, v4, name, guid, v6)
end

-- Your dispels: the aura removed, or not removed (extraSpellId, extraSpellName,
-- extraSchool). A dispel from an aura (Abolish Poison) has no spell of its own.
local function Dispel()
    if srcGUID ~= me or Hidden(v5, "out", v4, v6) then return end
    BT.Queue(sub == "SPELL_DISPEL" and KINDS.OUT_DISPEL or KINDS.OUT_DISPEL_FAILED, nil, v5, v4, dstName, dstGUID, v6)
end
handlers.SPELL_DISPEL, handlers.SPELL_DISPEL_FAILED = Dispel, Dispel

-- Your extra attacks (Sword Specialization, Windfury Attack): the spell that gave them.
-- Windfury Totem's proc says Windfury! in place of both its lines.
handlers.SPELL_EXTRA_ATTACKS = function()
    if srcGUID ~= me or not v2 or Alerted(v2) or Hidden(v2, "notices", v1) then return end
    BT.Notice(KINDS.EXTRA_ATTACK, v4, v2, nil, C_Spell.GetSpellTexture(v1))
end
-- A resurrection cast on you, with the caster's name.
handlers.SPELL_RESURRECT = function()
    if dstGUID ~= me or srcGUID == me then return end
    BT.Notice(KINDS.RESURRECT, nil, v2, srcName, v1 and v1 ~= 0 and C_Spell.GetSpellTexture(v1) or nil)
end
-- A spell that wore down your gear: one item (itemId, itemName), or all of it.
handlers.SPELL_DURABILITY_DAMAGE = function()
    if dstGUID ~= me then return end
    BT.Notice(KINDS.DURABILITY, nil, v5, nil, v4 and GetItemIcon(v4))
end
handlers.SPELL_DURABILITY_DAMAGE_ALL = function()
    if dstGUID == me then BT.Notice(KINDS.DURABILITY, nil, "All items") end
end

-- A buff your hostile target gains, with its name.
local function EnemyBuff()
    if v4 ~= "BUFF" or bit.band(dstFlags or 0, COMBATLOG_OBJECT_REACTION_HOSTILE) == 0
        or not v2 or Hidden(v2, "notices", v1) then return end
    BT.Notice(KINDS.ENEMY_BUFF, nil, v2, dstName, C_Spell.GetSpellTexture(v1))
end

-- Your auras: auraType, then the stacks after a gain or a loss. A lost stack is no fade.
-- An aura's when (Triggers.lua): gained (with its stacks) or faded, on you or your target.
local function AuraWhen(unit, spell)
    local when = sub == "SPELL_AURA_REMOVED" and "fade" or "aura"
    if watch[when] then
        BT.Fire(when, unit, spell, sub == "SPELL_AURA_APPLIED" and 1 or v5, v1 and v1 ~= 0 and C_Spell.GetSpellTexture(v1) or nil,
            unit == "target" and dstName or nil)
    end
end
local function Aura()
    local spell = v2 or (v1 and v1 ~= 0 and GetSpellInfo(v1)) or nil
    if dstGUID ~= me then -- yours on another unit: only your target's, and only while something reads it
        if not (db.enemyBuffs or watch.aura or watch.fade) or dstGUID ~= UnitGUID("target") then return end
        if spell and sub ~= "SPELL_AURA_REMOVED_DOSE" then AuraWhen("target", spell) end
        if sub == "SPELL_AURA_APPLIED" and db.enemyBuffs then EnemyBuff() end
        return
    end
    if spell and sub ~= "SPELL_AURA_REMOVED_DOSE" then AuraWhen("player", spell) end
    if not spell or Hidden(spell, "notices", v1) then return end
    local kind
    if sub == "SPELL_AURA_REMOVED" then kind = KINDS.BUFF_FADE
    elseif sub == "SPELL_AURA_APPLIED" then
        if AuraAlert(spell, v1) then return end
        kind = v4 == "DEBUFF" and KINDS.DEBUFF or KINDS.BUFF
    else kind = v4 == "DEBUFF" and KINDS.DEBUFF_STACK or KINDS.BUFF_STACK end
    BT.Notice(kind, v5, spell, nil, v1 and v1 ~= 0 and C_Spell.GetSpellTexture(v1) or nil)
end
handlers.SPELL_AURA_APPLIED, handlers.SPELL_AURA_APPLIED_DOSE, handlers.SPELL_AURA_REMOVED = Aura, Aura, Aura
handlers.SPELL_AURA_REMOVED_DOSE = Aura

-- Your killing blows: the victim's flags say whether it was a player.
handlers.PARTY_KILL = function()
    if srcGUID ~= me then return end
    local player = bit.band(dstFlags or 0, COMBATLOG_OBJECT_TYPE_PLAYER) ~= 0
    BT.Notice(player and KINDS.KILL_PLAYER or KINDS.KILL_NPC, nil, nil, dstName)
end

-- Falling, drowning and the rest: type, amount, overkill, school, resisted, blocked, absorbed.
handlers.ENVIRONMENTAL_DAMAGE = function()
    if dstGUID ~= me then return end
    local partial, part
    if v7 then partial, part = "ABSORB", v7 elseif v5 then partial, part = "RESIST", v5 end
    BT.Queue(KINDS.IN_ENV, v2 or 0, v1, nil, nil, nil, nil, nil, partial, part)
end

local SUBEVENTS = {}
for name in pairs(handlers) do SUBEVENTS[#SUBEVENTS + 1] = name end
table.sort(SUBEVENTS)
SUBEVENTS = table.concat(SUBEVENTS, ",")

-- Your target's casts (a trigger's when); your own come with UNIT_SPELLCAST_SUCCEEDED,
-- so this one is left out of your subevents above.
handlers.SPELL_CAST_START = function()
    if watch.targetCast and srcGUID ~= me and srcGUID == UnitGUID("target") then
        BT.Fire("targetCast", nil, v2, nil, v1 and C_Spell.GetSpellTexture(v1), srcName)
    end
end

local log = CreateFrame("Frame")
log:SetScript("OnEvent", function()
    local _
    _, sub, _, srcGUID, srcName, _, _, dstGUID, dstName, dstFlags, _,
        v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12 = CombatLogGetCurrentEventInfo()
    local handler = handlers[sub]
    if handler then handler() end
end)

-- The combat log, while BattleText is on (the page's first row).
function BT.Listen()
    if db.enabled then log:RegisterEvent("COMBAT_LOG_EVENT") else log:UnregisterEvent("COMBAT_LOG_EVENT") end
end

-- The client's one filter (### CombatLogAddFilter; it stays over /reload): you,
-- and your target's auras and casts (a mask of the TARGET bit alone) only while
-- the enemy buffs row or a trigger reads them; else a raid boss's every debuff
-- would reach Lua for nothing. Set by Triggers.lua at login and at each change.
local function OnTarget(when)
    local list = watch[when]
    if not list then return false end
    for _, t in ipairs(list) do
        if t.unit == "target" then return true end
    end
    return false
end
function BT.Filter()
    CombatLogResetFilter()
    CombatLogAddFilter(SUBEVENTS, COMBATLOG_FILTER_ME)
    CombatLogAddFilter(SUBEVENTS, nil, COMBATLOG_FILTER_ME)
    if db.enemyBuffs or OnTarget("aura") or OnTarget("fade") then
        CombatLogAddFilter("SPELL_AURA_APPLIED,SPELL_AURA_APPLIED_DOSE,SPELL_AURA_REMOVED", nil, COMBATLOG_OBJECT_TARGET)
    end
    if watch.targetCast then CombatLogAddFilter("SPELL_CAST_START", COMBATLOG_OBJECT_TARGET) end
end
BT.apply.enemyBuffs = BT.Filter

-- Your GUID at login and after each loading screen.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event)
    me = UnitGUID("player")
    BT.playerGUID = me
    if event == "PLAYER_LOGIN" then BT.Listen() end
end)
