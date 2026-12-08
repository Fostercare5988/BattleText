-- Notices: combat state, combo points, XP, reputation, honor, skill-ups, loot,
-- money and creature emotes, and the alerts that read your health, mana and spells. Unit events are registered
-- only while a switch needs them, and nothing but login and the spellbook while
-- BattleText is off.
local _, BT = ...
local db = BattleTextDB
local KINDS = BT.kinds
local HEALTH_ICON = "Interface\\Icons\\Spell_Holy_SealOfSacrifice"

local frame = CreateFrame("Frame")
local on = {}
frame:SetScript("OnEvent", function(_, event, a1, a2, a3) on[event](a1, a2, a3) end)

on.PLAYER_IN_COMBAT_CHANGED = function(inCombat)
    BT.Notice(inCombat and KINDS.COMBAT_ENTER or KINDS.COMBAT_LEAVE, nil, nil, nil, BT.SWORDS)
end

on.PLAYER_COMBO_POINTS = function()
    local points = GetComboPoints("player", "target")
    if points > 0 then BT.Notice(points == MAX_COMBO_POINTS and KINDS.CP_FULL or KINDS.CP, points) end
end

-- XP: the change in UnitXP; across a level-up, the rest of the old level plus the new.
local lastXP, lastMax
local function ReadXP() lastXP, lastMax = UnitXP("player"), UnitXPMax("player") end
on.PLAYER_XP_UPDATE = function()
    if not lastXP then return ReadXP() end
    local xp, max = UnitXP("player"), UnitXPMax("player")
    local gain = xp - lastXP
    if gain < 0 then gain = lastMax - lastXP + xp end
    if gain > 0 then BT.Notice(KINDS.XP, gain) end
    lastXP, lastMax = xp, max
end

on.FACTION_STANDING_CHANGED = function(factionID, _, change)
    change = tonumber(change) or 0
    if change == 0 then return end
    local name = factionID and GetFactionInfoByID(factionID)
    BT.Notice(change > 0 and KINDS.REP_GAIN or KINDS.REP_LOSS, math.abs(change), nil, name or nil)
end

-- The chat lines of the client's own strings (GlobalStrings) as patterns: %s and %d capture.
local function Pattern(format)
    local pattern = string.gsub(format, "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
    pattern = string.gsub(string.gsub(pattern, "%%s", "(.+)"), "%%d", "(%%d+)")
    return "^" .. pattern .. "$"
end
local HONOR_KILL, HONOR_AWARD = Pattern(COMBATLOG_HONORGAIN), Pattern(COMBATLOG_HONORAWARD)
local SKILL_UP = Pattern(SKILL_RANK_UP)
-- GAP: no event of its own carries an honor gain. The engine's COMBAT_TEXT_UPDATE
-- has it ("HONOR_GAINED", amount: Blizzard_CombatText.lua:233), but fires for every
-- hit, heal and aura of yours too (47 kinds), so BattleText would wake for each to
-- catch a rare one; the chat line comes only with honor. A DLL should fire
-- HONOR_GAINED(amount, victimGUID) alone, or give a getter inside the chat event.
on.CHAT_MSG_COMBAT_HONOR_GAIN = function(text)
    local _, _, honor = string.match(text or "", HONOR_KILL)
    honor = honor or string.match(text or "", HONOR_AWARD)
    if honor then BT.Notice(KINDS.HONOR, tonumber(honor)) end
end
-- GAP: no event carries a skill-up (SKILL_LINES_CHANGED names no skill, so each
-- would mean reading every line). A DLL should fire SKILL_RANK_CHANGED(skillLineID,
-- newRank), or give a getter inside the chat event.
on.CHAT_MSG_SKILL = function(text)
    local skill, rank = string.match(text or "", SKILL_UP)
    if skill then BT.Notice(KINDS.SKILL, tonumber(rank), skill) end
end

-- GAP: no event names an item you receive (ITEM_PUSH names a bag and an icon), so
-- the game's own lines are read. A DLL should fire ITEM_RECEIVED(itemID, quantity).
-- The lines with a count first: the one without would take "x2" into the link.
local LOOTS = { Pattern(LOOT_ITEM_SELF_MULTIPLE), Pattern(LOOT_ITEM_SELF), Pattern(LOOT_ITEM_PUSHED_SELF_MULTIPLE),
    Pattern(LOOT_ITEM_PUSHED_SELF), Pattern(LOOT_ITEM_CREATED_SELF_MULTIPLE), Pattern(LOOT_ITEM_CREATED_SELF) }
on.CHAT_MSG_LOOT = function(text)
    for _, pattern in ipairs(LOOTS) do
        local link, n = string.match(text or "", pattern)
        if link then
            local id = tonumber(string.match(link, "item:(%d+)"))
            local quality = id and C_Item.GetItemQualityByID(id)
            if not quality or quality >= db.lootQuality then
                BT.Notice(KINDS.LOOT, tonumber(n) or 1, link, nil, id and GetItemIcon(id))
            end
            return
        end
    end
end

-- Money: each rise, in coins (### GetCoinTextureString).
local lastMoney
on.PLAYER_MONEY = function()
    local money = GetMoney()
    if lastMoney and money > lastMoney then BT.Notice(KINDS.MONEY, nil, GetCoinTextureString(money - lastMoney)) end
    lastMoney = money
end

-- Creature and boss emotes, with the creature's name (FrameXML ChatFrame.lua:1494
-- fills the %s the same way); the same line again within a second is left out.
local lastEmote, lastEmoteAt = nil, 0
local function Emote(text, sender)
    if not text then return end
    text = string.gsub(text, "%%s", (string.gsub(sender or "", "%%", "%%%%")))
    local now = GetTime()
    if text == lastEmote and now - lastEmoteAt < 1 then return end
    lastEmote, lastEmoteAt = text, now
    BT.Notice(KINDS.EMOTE, nil, text)
end
on.CHAT_MSG_MONSTER_EMOTE, on.CHAT_MSG_RAID_BOSS_EMOTE = Emote, Emote
-- Their events only while their row is on.
local BY_ROW = { CHAT_MSG_LOOT = "loot", PLAYER_MONEY = "money", CHAT_MSG_MONSTER_EMOTE = "emotes",
    CHAT_MSG_RAID_BOSS_EMOTE = "emotes" }
local function Rows()
    for event, row in pairs(BY_ROW) do
        if db.enabled and db[row] then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
    lastMoney = GetMoney()
end

-- Mana (in every form: UnitPower with type 0) and health; an alert shows when the
-- value falls through its line, and again only after it rose above.
local lastMana, manaArmed, healthArmed
on.UNIT_POWER_UPDATE = function(_, power)
    if power ~= "MANA" then return end
    local mana, max = UnitPower("player", 0), UnitPowerMax("player", 0)
    if db.manaGains and mana > lastMana then BT.Power(KINDS.MANA_GAIN, mana - lastMana, "Mana") end
    lastMana = mana
    if db.alertLowMana and max > 0 then
        local low = mana < max * db.lowMana / 100
        if low and manaArmed then BT.Notice(KINDS.LOW_MANA, mana) end
        manaArmed = not low
    end
end
on.UNIT_HEALTH = function()
    local health, max = UnitHealth("player"), UnitHealthMax("player")
    if max <= 0 then return end
    local low = health < max * db.lowHealth / 100
    -- health > 0: the hit that kills you is no alert.
    if low and healthArmed and health > 0 then BT.Notice(KINDS.LOW_HEALTH, health, nil, nil, HEALTH_ICON) end
    healthArmed = not low
end

local function Units()
    if db.enabled and BT.hasMana and (db.manaGains or db.alertLowMana) then
        lastMana = UnitPower("player", 0)
        manaArmed = lastMana >= UnitPowerMax("player", 0) * db.lowMana / 100
        frame:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
    else
        frame:UnregisterEvent("UNIT_POWER_UPDATE")
    end
    if db.enabled and db.alertLowHealth then
        healthArmed = UnitHealth("player") >= UnitHealthMax("player") * db.lowHealth / 100
        frame:RegisterUnitEvent("UNIT_HEALTH", "player")
    else
        frame:UnregisterEvent("UNIT_HEALTH")
    end
end

-- Seconds left on the spell's own cooldown; the global cooldown does not count.
local cooldown = {} -- filled at each read (### C_Spell.GetSpellCooldown)
local function CooldownLeft(id)
    local cd = C_Spell.GetSpellCooldown(id, cooldown)
    if not cd or cd.duration == 0 or cd.isOnGCD then return 0 end
    return cd.startTime + cd.duration - GetTime()
end

-- Ready alerts: the spell record says when the window is open
-- (C_Spell.IsSpellReactiveReady), in any stance; a dodge on another unit is not
-- this target's. The record leaves the cooldown out, so a window that opens while
-- the spell cools down shows when the cooldown ends. The names, in the OctoWoW
-- database: Riposte 14251, Overpower 7384, Counterattack 19306, Mongoose Bite 1495
-- (2026-11-22); Revenge 6572 ("must follow a block, dodge or parry"), Execute 5308
-- and Hammer of Wrath 24275 ("Only usable on enemies that have 20% or less
-- health", 2026-12-08). The record holds both kinds (### C_Spell.IsSpellReactiveReady).
local READY = { "Riposte", "Overpower", "Revenge", "Counterattack", "Mongoose Bite", "Execute", "Hammer of Wrath" }
local known, open, cooling = {}, {}, false -- known: name -> the spell ID you have
local Recheck
-- Made once, as Display.lua's timers (### C_FunctionContainers.CreateCallback).
local recheckLater = C_FunctionContainers.CreateCallback(function() Recheck() end)
local function Ready()
    BT.readyKnown = false
    for _, name in ipairs(READY) do
        known[name] = select(10, GetSpellInfo(name))
        BT.readyKnown = BT.readyKnown or known[name] ~= nil
    end
    if db.enabled and BT.readyKnown and db.alertReady then
        frame:RegisterEvent("SPELL_UPDATE_USABLE")
    else
        frame:UnregisterEvent("SPELL_UPDATE_USABLE")
    end
end
on.SPELLS_CHANGED = Ready
on.SPELL_UPDATE_USABLE = function()
    local target = UnitGUID("target")
    for _, name in ipairs(READY) do
        local id = known[name]
        if id then
            local ready, comboTarget = C_Spell.IsSpellReactiveReady(id)
            ready = ready and (comboTarget == nil or comboTarget == target) or false
            if ready and not open[name] then
                local left = CooldownLeft(id)
                if left > 0 then
                    ready = false
                    if not cooling then cooling = true; C_Timer.After(left, recheckLater) end
                else
                    BT.Notice(KINDS.READY, nil, name, nil, C_Spell.GetSpellTexture(id))
                end
            end
            open[name] = ready
        end
    end
end
Recheck = function()
    cooling = false
    if db.enabled and BT.readyKnown and db.alertReady then on.SPELL_UPDATE_USABLE() end
end

-- Cooldown notices (MSBT's; the user's choice 2026-11-29, off until turned on): a
-- spell you cast whose base cooldown is the page's seconds or more (### GetSpellBaseCooldown)
-- says "<Spell> ready!" when its cooldown ends, and an item you used (a trinket, a
-- potion) "<Item> ready!" when its own does. A cooldown that starts later
-- (Stealth's, when you leave stealth; a potion's, out of combat) is waited for; one
-- that ends early (Preparation) shows at once. A spell hidden in notices says
-- nothing. One timer, for the soonest end; none while off.
local cast, due, armed = {}, {}, nil -- cast: spell ID -> when, its cooldown not seen yet; due: spell ID -> its end; the timer's time
local items = {} -- spell ID -> the item it was used from
local Due
local dueLater = C_FunctionContainers.CreateCallback(function() Due() end) -- made once
-- Seconds left; nil while an item's cooldown waits to start (### GetItemCooldown: enable 0).
local function Left(id)
    local item = items[id]
    if not item then return CooldownLeft(id) end
    local start, duration, enable = GetItemCooldown(item)
    if enable == 0 then return nil end
    if duration < db.cooldownMin then return 0 end
    return start + duration - GetTime()
end
local function Arm()
    local soonest
    for _, ends in pairs(due) do
        if not soonest or ends < soonest then soonest = ends end
    end
    if soonest and (not armed or soonest < armed) then
        armed = soonest
        C_Timer.After(math.max(0, soonest - GetTime()), dueLater)
    end
end
local function See()
    local now = GetTime()
    for id, at in pairs(cast) do
        local left = Left(id)
        if left and left > 0 then cast[id], due[id] = nil, now + left
        elseif left == 0 and items[id] and now - at > 1 then cast[id], items[id] = nil, nil end -- no cooldown (food)
    end
    for id in pairs(due) do
        local left = Left(id)
        if left and left > 0 then
            due[id] = now + left
        elseif left then
            due[id] = nil
            local item, name, icon, _ = items[id]
            if item then name, icon = GetItemInfo(item), GetItemIcon(item) else name, _, icon = GetSpellInfo(id) end
            items[id] = nil
            if name and not BT.Hidden(name, "notices", not item and id or nil) then
                BT.Notice(KINDS.COOLDOWN, nil, name, nil, icon)
            end
        end
    end
    Arm()
end
Due = function()
    armed = nil
    See()
end
-- An item's spell carries its item in NamPower's spell history (### GetSpellIdCooldown).
-- UNVERIFIED: test in game, that the item is there when the cast succeeds:
-- /run local c = GetSpellIdCooldown(441) print(c.itemId) after a Healing Potion
on.UNIT_SPELLCAST_SUCCEEDED = function(_, _, id)
    if not id or due[id] then return end
    local item = GetSpellIdCooldown(id).itemId
    if item and item ~= 0 then
        items[id], cast[id] = item, GetTime()
        return See()
    end
    local base = GetSpellBaseCooldown(id)
    if base and base >= db.cooldownMin * 1000 then
        cast[id] = GetTime()
        See()
    end
end
on.SPELL_UPDATE_COOLDOWN = function() See() end
on.BAG_UPDATE_COOLDOWN = on.SPELL_UPDATE_COOLDOWN
local function Cooldowns()
    if db.enabled and db.alertCooldowns then
        frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        frame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        frame:RegisterEvent("BAG_UPDATE_COOLDOWN")
    else
        frame:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        frame:UnregisterEvent("SPELL_UPDATE_COOLDOWN")
        frame:UnregisterEvent("BAG_UPDATE_COOLDOWN")
        table.wipe(cast)
        table.wipe(due)
        table.wipe(items)
    end
end

on.PLAYER_LOGIN = function()
    local _, class = UnitClass("player")
    BT.class, BT.hasMana = class, class ~= "WARRIOR" and class ~= "ROGUE"
    Units()
    Ready()
    Cooldowns()
    Rows()
end
on.PLAYER_ENTERING_WORLD = function()
    ReadXP()
    if lastMana then lastMana = UnitPower("player", 0) end
end

-- Login and the spellbook always (the page's rows ask BT.class, BT.hasMana and
-- BT.readyKnown); the rest of the notices while BattleText is on; the unit and
-- spell events only while their switch is on (Units, Ready, Cooldowns).
local ALWAYS = { PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true, SPELLS_CHANGED = true }
local BY_SWITCH = { UNIT_POWER_UPDATE = true, UNIT_HEALTH = true, SPELL_UPDATE_USABLE = true,
    UNIT_SPELLCAST_SUCCEEDED = true, SPELL_UPDATE_COOLDOWN = true, BAG_UPDATE_COOLDOWN = true }
for event in pairs(BY_ROW) do BY_SWITCH[event] = true end
local function Register()
    for event in pairs(on) do
        if ALWAYS[event] or db.enabled and not BY_SWITCH[event] then frame:RegisterEvent(event)
        elseif not BY_SWITCH[event] then frame:UnregisterEvent(event) end
    end
end
Register()

BT.apply.manaGains, BT.apply.alertLowMana, BT.apply.alertLowHealth = Units, Units, Units
BT.apply.lowMana, BT.apply.lowHealth = Units, Units
BT.apply.alertReady, BT.apply.alertCooldowns = Ready, Cooldowns
BT.apply.loot, BT.apply.money, BT.apply.emotes = Rows, Rows, Rows
function BT.apply.enabled()
    BT.Listen()
    Register()
    Units()
    Ready()
    Cooldowns()
    Rows()
    BT.TriggersChanged()
    if not db.enabled then BT.Reset() end
end
