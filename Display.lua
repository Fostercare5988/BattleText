-- Display: each line is a small frame whose animation groups move, pop and fade
-- it ("Animation"), so no Lua runs between messages. Lines about you and your
-- attacks wait 0.3 s, and like lines merge into one (the page's Merge); notices
-- show at once. Size, font, speed and icons are the page's.
-- The pop is a Scale animation: a font string's glyphs grow from its origin (ClassicAPI,
-- src/animation/Region.cpp AddAnimScale).
local _, BT = ...
local db = BattleTextDB

local FONTS = BT.FONTS -- Core.lua
local POP_IN, POP_HOLD, POP_OUT = 0.15, 2, 0.5
local STEP, GAP = 30, 2       -- px between popped lines; between scrolling ones
local LINES = 10              -- scrolling lines and popped lines per area
local MERGE = 0.3
-- Popped lines take the first free place around the middle of their area.
local PLACES = { 0, 1, -1, 2, -2, 3, -3, 4, -4, 5 }

-- Damage schools (the old defaults): the amount's colour, and the line's (holy keeps
-- the kind's); physical has none.
local SCHOOL = { [2] = "|cffF6F99E", [4] = "|cffFF4444", [8] = "|cff44FF44", [16] = "|cff4488FF",
    [32] = "|cff6600CC", [64] = "|cffCC66FF" }
local SCHOOL_RGB = { [4] = { 1, 0.27, 0.27 }, [8] = { 0.27, 1, 0.27 }, [16] = { 0.27, 0.53, 1 },
    [32] = { 0.4, 0, 0.8 }, [64] = { 0.8, 0.4, 1 } }
-- Placeholder icons (OctoWoW's Spell.dbc, patch-5.mpq, read 2026-12-16): Fire Strike,
-- the fire damage a weapon adds (7712, 7714-7719), wears Shadow Bolt's icon, and 8,012 spells
-- wear Temp, a question mark. Their lines take their school's icon.
local SHADOW_BOLT, TEMP = "Interface\\Icons\\Spell_Shadow_ShadowBolt", "Interface\\Icons\\Temp"
local SCHOOL_ICON = { [2] = "Interface\\Icons\\Spell_Holy_HolyBolt", [4] = "Interface\\Icons\\Spell_Fire_Fire",
    [8] = "Interface\\Icons\\Spell_Nature_Lightning", [16] = "Interface\\Icons\\Spell_Frost_FrostBolt02",
    [32] = SHADOW_BOLT, [64] = "Interface\\Icons\\Spell_Arcane_StarFire" }
local function Icon(spellID, school)
    if not spellID or spellID == 0 then return nil end
    local icon = C_Spell.GetSpellTexture(spellID)
    if icon == SHADOW_BOLT or icon == TEMP then return SCHOOL_ICON[school] or icon ~= TEMP and icon or nil end
    return icon
end
BT.Icon = Icon
-- A line's tail: how many merged (1 to 3), or a partial hit's trailer, the client's
-- own strings (GlobalStrings) in the old colours. Each takes up to two numbers.
local TAILS = { " [%d Hits]", " [%d Hits, 1 Crit]", " [%d Hits, %d Crits]",
    ABSORB = "|cffFAFA00" .. ABSORB_TRAILER .. "|r", BLOCK = "|cff7F00FF" .. BLOCK_TRAILER .. "|r",
    RESIST = "|cff81007F" .. RESIST_TRAILER .. "|r", CRUSHING = "|cff7D0000" .. CRUSHING_TRAILER .. "|r",
    GLANCING = "|cffFA0000" .. GLANCING_TRAILER .. "|r", OVERHEAL = "|cff00B47F <%d>|r",
    OVERKILL = "|cffFF6060 (%d overkill)|r" }
local TAIL_KEY = { 1, 2, 3, ABSORB = 4, BLOCK = 5, RESIST = 6, CRUSHING = 7, GLANCING = 8, OVERHEAL = 9, OVERKILL = 10 }
-- Each partial trailer's switch (the Lines page); overkill has its own row.
local TAIL_ON = { ABSORB = "tailAbsorb", BLOCK = "tailBlock", RESIST = "tailResist", CRUSHING = "tailCrushing",
    GLANCING = "tailGlancing", OVERHEAL = "tailOverheal", OVERKILL = "overkill" }
-- The page's number styles: the amount written by the game's own helpers (Localization.md).
local NUMBERS = { group = BreakUpLargeNumbers, short = AbbreviateNumbers }

-- A line's text is one format the engine fills (fontstring:SetFormattedText), so a
-- line makes no string but its own text. In a kind's text %a is the amount (a
-- number, in its school's colour), %s the spell and %n " (name)". A format is made
-- once per kind, colour, name and tail. It takes three values in the order its text
-- names them, then the tail's two; a value it leaves out goes to "%.0s", which
-- writes nothing.
local formats, values = {}, { ["-"] = "" }
local function Format(kind, school, named, tail, text)
    local key = (text and 8192 or 0) + (school or 0) * 32 + (tail and TAIL_KEY[tail] or 0) * 2 + (named and 1 or 0)
    local made = formats[kind]
    if not made then made = {}; formats[kind] = made end
    local f = made[key]
    if f then return f end
    f = {}
    local text = string.gsub(kind.text, "%%(%a)", function(slot)
        if slot == "n" and not named then return "" end
        f[#f + 1] = slot
        if slot == "a" then
            local a = text and "%s" or "%d"
            return SCHOOL[school] and SCHOOL[school] .. a .. "|r" or a
        end
        return slot == "n" and " (%s)" or "%s"
    end)
    for i = #f + 1, 3 do f[i] = "-"; text = text .. "%.0s" end
    f.text = text .. (tail and TAILS[tail] or "")
    made[key] = f
    return f
end

-- A kind's text or colour changed (Combat.lua, BT.SetKind): its formats are made again.
function BT.FormatsChanged(kind) formats[kind] = nil end

local function Release(line)
    line.busy = nil
    if line.shake then line.shake:Stop() end
    line.frame:Hide()
end

-- An area's font and outline: its own, else the page's.
local function Face(area)
    return FONTS[area.font or db.font] or FONTS.INTER, area.outline == "NONE" and "" or area.outline
end

local function NewLine(area, pop)
    local frame = CreateFrame("Frame", nil, area.frame)
    frame:SetWidth(1)
    frame:SetHeight(1)
    local text = frame:CreateFontString(nil, "OVERLAY")
    local font, outline = Face(area)
    local size = area.size or db.size
    text:SetFont(font, size, outline)
    text:SetPoint(area.point, frame, area.point, 0, 0)
    local icon = frame:CreateTexture(nil, "OVERLAY")
    icon:SetPoint("RIGHT", text, "LEFT", -4, 0)
    icon:SetTexCoord(0.125, 0.875, 0.125, 0.875)
    local line = { frame = frame, text = text, icon = icon, size = size, font = font, outline = outline }
    local group = frame:CreateAnimationGroup()
    group:SetIgnoreFramerateThrottle(true)
    group:SetScript("OnFinished", function() Release(line) end)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    if pop then
        for _, region in ipairs({ text, icon }) do
            local grow = group:CreateAnimation("Scale")
            grow:SetTarget(region)
            grow:SetScaleFrom(2, 2)
            grow:SetScaleTo(1, 1)
            grow:SetDuration(POP_IN)
        end
        fade:SetStartDelay(POP_IN + POP_HOLD)
        fade:SetDuration(POP_OUT)
        -- A crit shakes in place while it shows.
        local shake = frame:CreateAnimationGroup()
        shake:SetLooping("REPEAT")
        shake:SetIgnoreFramerateThrottle(true)
        local path = shake:CreateAnimation("Path")
        path:SetDuration(0.2)
        path:CreateControlPoint():SetOffset(1, 1)
        path:CreateControlPoint():SetOffset(-1, 1)
        path:CreateControlPoint():SetOffset(-1, -1)
        path:CreateControlPoint():SetOffset(0, 0)
        line.shake = shake
    else -- the path and times follow the area (Scrolling)
        line.move, line.fade = group:CreateAnimation("Path"), fade
        line.p1, line.p2 = line.move:CreateControlPoint(), line.move:CreateControlPoint()
    end
    line.group = group
    return line
end

local function Anchor(area, line, y)
    line.y = y
    line.frame:ClearAllPoints()
    line.frame:SetPoint(area.point, area.frame, area.point, 0, y)
end

-- An area's path (Core.lua, its dir): up or down its height, an arc that bows out
-- a third of its height to one side on the way up, or in place (it only fades).
local function Path(area, line)
    local h = area.dir == "down" and -area.height or area.dir == "static" and 0 or area.height
    local w = area.dir == "left" and -area.height / 3 or area.dir == "right" and area.height / 3 or 0
    line.p1:SetOffset(w, h / 2)
    line.p2:SetOffset(0, h)
    line.move:SetCurveType(w ~= 0 and "SMOOTH" or "NONE")
end

-- A scrolling line starts at the bottom (at the top going down). A line still near
-- it is pushed out of its way, along the area's direction, and the push runs on
-- down the chain; the drawing keeps its animated offset ("the drawing moves with it").
local function Scrolling(area, size)
    local slot = area.nextLine
    area.nextLine = slot % LINES + 1
    local line = area.lines[slot] or NewLine(area) -- an area made after login (Core.lua)
    area.lines[slot] = line
    if line.busy then line.group:Stop() end
    local seconds = area.height / (area.speed or db.speed)
    if line.seconds ~= seconds or line.motion ~= area.motion then
        line.seconds, line.motion = seconds, area.motion
        line.move:SetDuration(seconds)
        line.fade:SetStartDelay(seconds / 2)
        line.fade:SetDuration(seconds / 2)
        Path(area, line)
    end
    local way = area.dir == "down" and -1 or 1
    local travel = area.dir == "static" and 0 or way * area.height
    local floor, j = size + GAP, slot
    for _ = 2, LINES do
        j = j == 1 and LINES or j - 1
        local other = area.lines[j]
        if not (other and other.busy) then break end
        local at = way * (other.y + travel * other.group:GetProgress())
        if at >= floor then break end
        Anchor(area, other, other.y + way * (floor - at))
        floor = floor + other.size + GAP
    end
    Anchor(area, line, 0)
    return line
end

local function Popped(area)
    local slot = area.nextCrit
    area.nextCrit = slot % LINES + 1
    local line = area.crits[slot] or NewLine(area, true)
    area.crits[slot] = line
    if line.busy then line.group:Stop(); Release(line) end
    -- area.at: the line last given each place; it holds it while it shows there.
    for _, place in ipairs(PLACES) do
        local holder = area.at[place]
        if not (holder and holder.busy and holder.place == place) then
            line.place, area.at[place] = place, line
            break
        end
    end
    Anchor(area, line, area.height / 2 + line.place * STEP * (area.size or db.size) / 20)
    return line
end

-- Each area's lines are made now, in the loading screen, with its font: a fight
-- uses every slot in turn, so made on demand they were all made in the first
-- fight, each a frame, a text, an icon and its animations in the middle of a hit
-- (the likely cost of the one 10 ms combat log event in /lag, 2026-12-05).
for _, area in pairs(BT.areas) do
    for i = 1, LINES do area.lines[i], area.crits[i] = NewLine(area), NewLine(area, true) end
end

-- An area's look changed (Core.lua): the lines it has made take its side, font and
-- path at their next use.
function BT.AreaChanged(area)
    area.motion = (area.motion or 0) + 1
    for _, pool in ipairs({ area.lines, area.crits }) do
        for _, line in pairs(pool) do
            line.text:ClearAllPoints()
            line.text:SetPoint(area.point, line.frame, area.point, 0, 0)
            line.font = nil
        end
    end
end

-- A kind's sound (BT.SOUNDS): one sound at most every 0.2 s, so a burst plays once.
local played = {}
local function Sound(key)
    local now = GetTime()
    if played[key] and now - played[key] < 0.2 then return end
    played[key] = now
    PlaySoundFile(BT.SOUND[key], "Master")
end

-- Shows one line: the kind's text with the amount, spell and name, and a tail (a
-- key of TAILS and its numbers). A crit pops and shakes; a kind marked pop only
-- pops. The kinds' sizes are for text size 20; the page's size scales them all.
function BT.Draw(kind, icon, crit, school, amount, spell, name, tail, x1, x2)
    local area = BT.areas[kind.area] -- always one: a deleted area's kinds and triggers move first (Core.lua)
    local pop = crit and area.critPop or kind.pop
    local size = math.floor((crit and kind.critSize or kind.size) * (area.size or db.size) / 20 + 0.5)
    local font, outline = Face(area)
    local line = pop and Popped(area) or Scrolling(area, size)
    if line.size ~= size or line.font ~= font or line.outline ~= outline then
        line.text:SetFont(font, size, outline)
        line.size, line.font, line.outline = size, font, outline
    end
    local rgb = SCHOOL_RGB[school]
    if rgb then line.text:SetTextColor(rgb[1], rgb[2], rgb[3]) else line.text:SetTextColor(kind.r, kind.g, kind.b) end
    local style = NUMBERS[db.numbers]
    local f = Format(kind, school, name ~= nil, tail, style ~= nil)
    values.a, values.s, values.n = style and style(amount or 0) or amount or 0, spell or "", name
    line.text:SetFormattedText(f.text, values[f[1]], values[f[2]], values[f[3]], x1, x2)
    if icon and db.icons then
        local width = size * (kind.iconScale or 1)
        line.icon:SetTexture(icon)
        line.icon:SetWidth(width)
        line.icon:SetHeight(width)
        line.icon:SetDesaturated(kind.tint and true or false)
        if kind.tint then line.icon:SetVertexColor(kind.tint[1], kind.tint[2], kind.tint[3]) else line.icon:SetVertexColor(1, 1, 1) end
        line.icon:Show()
    else
        line.icon:Hide()
    end
    if kind.sound then Sound(kind.sound) end
    line.busy = true
    line.frame:Show()
    line.group:Play()
    if crit and line.shake then line.shake:Play() end
end

-- A kind whose row is off (Combat.lua gives each its key), or every kind while
-- BattleText is off, shows nothing.
local function Off(kind) return not db.enabled or not kind.on or kind.key and not db[kind.key] end
-- A number under its kind's minimum (damage, heals or power) shows nothing.
local function Small(kind, amount) return amount and kind.min and amount < db[kind.min] end

-- A notice shows at once, under its spell's own name (the Spells tab) if it has one.
function BT.Notice(kind, amount, spell, name, icon)
    if Off(kind) or Small(kind, amount) then return end
    local own = spell and db.spells[spell]
    BT.Draw(kind, icon, nil, nil, amount, own and own.rename or spell, name)
end

-- Class colours by GUID, made once per class from the interface's own colours.
local classHex = {}
local function Named(name, guid)
    if not guid or not name then return name end
    if guid == BT.playerGUID then return nil end
    local _, class = GetPlayerInfoByGUID(guid)
    if not class then return name end
    local hex = classHex[class]
    if hex == nil then
        local color = C_ClassColor.GetClassColor(class)
        hex = color and color:GenerateHexColorMarkup() or false
        classHex[class] = hex
    end
    return hex and hex .. name .. "|r" or name
end

-- The merge queue: entries come from a pool; one timer per window.
local queue, spare, count, waiting = {}, {}, 0, false

local function Like(a, b)
    if a.kind ~= b.kind or a.spell ~= b.spell or a.spellID ~= b.spellID then return false end
    if a.spell then return true end
    if a.guid or b.guid then return a.guid == b.guid end
    return a.name ~= nil and a.name == b.name
end

-- The other unit's name is looked up only for a kind whose text shows it (%n).
local function Show(e)
    local kind, tail, x1, x2 = e.kind
    if e.notice then return BT.Draw(kind, e.icon, nil, nil, e.amount, e.spell) end
    if e.count > 1 then
        tail, x1, x2 = e.crits > 1 and 3 or e.crits == 1 and 2 or 1, e.count, e.crits
    elseif e.partial then
        tail, x1 = e.partial, e.partialAmount or 0
    end
    local icon = Icon(e.spellID, e.school)
    local name = kind.named and Named(e.name, e.guid) or nil
    BT.Draw(kind, icon, e.count == 1 and e.crit, e.school, e.amount, e.spell, name, tail, x1, x2)
end

local function Work(n)
    for i = 1, n do
        local e = queue[i]
        if not e.gone then
            for j = i + 1, n do
                local o = queue[j]
                if not o.gone and Like(e, o) then
                    if e.spell and (e.guid ~= o.guid or e.name ~= o.name) then e.name, e.guid = "Multiple", nil end
                    if e.amount and o.amount then e.amount = e.amount + o.amount end
                    e.count, e.crits, o.gone = e.count + 1, e.crits + o.crits, true
                end
            end
            Show(e)
        end
    end
end

local function Clear(n)
    for i = 1, n do
        local e = queue[i]
        e.gone, queue[i] = nil, nil
        spare[#spare + 1] = e
    end
end

-- The count is taken first: a line that fails to draw is not drawn again.
local function Flush()
    waiting = false
    local n = count
    count = 0
    Work(n)
    Clear(n)
end

-- Collected lines (the Lines page's "Collect ... for", or a spell's own seconds):
-- like lines are held and shown as one when the first one's time is up. One timer,
-- for the soonest; none while nothing is held. The minimum is checked per line.
local held, heldN, due, timerAt = {}, 0, {}, nil
local Wake
local function Due()
    timerAt = nil
    local now, n = GetTime() + 0.01, 0 -- a timer a little early still shows (KP-67)
    local i = 1
    while i <= heldN do
        local e = held[i]
        if e.due <= now then
            n = n + 1
            due[n] = e
            held[i], held[heldN] = held[heldN], nil
            heldN = heldN - 1
        else
            i = i + 1
        end
    end
    Wake()
    for j = 1, n do -- taken out first: a line that fails to draw is not drawn again
        local e = due[j]
        due[j] = nil
        spare[#spare + 1] = e
        Show(e)
    end
end
-- Containers made once: a Lua function makes a new one per timer (garbage;
-- ### C_FunctionContainers.CreateCallback).
local dueLater, flushLater = C_FunctionContainers.CreateCallback(Due), C_FunctionContainers.CreateCallback(Flush)
Wake = function()
    local soonest
    for i = 1, heldN do
        if not soonest or held[i].due < soonest then soonest = held[i].due end
    end
    if soonest and not (timerAt and timerAt <= soonest) then
        timerAt = soonest
        C_Timer.After(math.max(soonest - GetTime(), 0), dueLater)
    end
end
local function Hold(e, seconds)
    for i = 1, heldN do
        local o = held[i]
        if Like(o, e) then
            if o.spell and (o.guid ~= e.guid or o.name ~= e.name) then o.name, o.guid = "Multiple", nil end
            if o.amount and e.amount then o.amount = o.amount + e.amount end
            o.count, o.crits = o.count + 1, o.crits + e.crits
            spare[#spare + 1] = e
            return
        end
    end
    e.due = GetTime() + seconds
    heldN = heldN + 1
    held[heldN] = e
    Wake()
end
-- A line's seconds to collect: its spell's own, else its kind's from the page.
local function Seconds(kind, spell)
    local own = spell and db.spells[spell]
    if own and own.throttle then return own.throttle end
    return kind.throttle and db[kind.throttle] or 0
end

local function Entry(kind, amount, spell, spellID, name, guid)
    local e = spare[#spare]
    if e then spare[#spare] = nil else e = {} end
    e.kind, e.amount, e.spell, e.spellID, e.name, e.guid = kind, amount, spell, spellID, name, guid
    e.icon, e.notice = nil, nil
    return e
end

-- Power gained (a notice): it shows at once, or collects for the page's seconds.
function BT.Power(kind, amount, spell, icon)
    if Off(kind) or Small(kind, amount) then return end
    local seconds = Seconds(kind, nil)
    if seconds <= 0 then return BT.Draw(kind, icon, nil, nil, amount, spell) end
    local e = Entry(kind, amount, spell)
    e.icon, e.notice, e.school, e.crit, e.partial, e.count, e.crits = icon, true, nil, nil, nil, 1, 0
    Hold(e, seconds)
end

-- A hit, heal or miss: like ones merge in a 0.3 s window, or each shows at once
-- with Merge off (or its spell's Never merge), or they collect for their seconds.
-- A number under its kind's minimum shows nothing; a trailer whose switch is off
-- is left out; a spell's own name for it is shown.
function BT.Queue(kind, amount, spell, spellID, name, guid, school, crit, partial, partialAmount)
    if Off(kind) or Small(kind, amount) then return end
    if partial and TAIL_ON[partial] and not db[TAIL_ON[partial]] then partial, partialAmount = nil, nil end
    local own = spell and db.spells[spell]
    local e = Entry(kind, amount, own and own.rename or spell, spellID, name, guid)
    e.school, e.crit, e.partial, e.partialAmount = school, crit, partial, partialAmount
    e.count, e.crits = 1, crit and 1 or 0
    local seconds = Seconds(kind, spell)
    if seconds > 0 then return Hold(e, seconds) end
    if not db.merge or own and own.noMerge then
        Show(e)
        spare[#spare + 1] = e
        return
    end
    count = count + 1
    queue[count] = e
    if not waiting then
        waiting = true
        C_Timer.After(MERGE, flushLater)
    end
end

-- An area's lines stop and go back (an area deleted, Core.lua).
function BT.AreaStop(area)
    area.frame:StopAnimating()
    for i = 1, LINES do
        if area.lines[i] then Release(area.lines[i]) end
        if area.crits[i] then Release(area.crits[i]) end
    end
end

-- A loading screen, or BattleText turned off: every line stops and goes back,
-- and the queue empties.
function BT.Reset()
    for _, area in pairs(BT.areas) do BT.AreaStop(area) end
    Clear(count)
    count = 0
    for i = 1, heldN do
        spare[#spare + 1] = held[i]
        held[i] = nil
    end
    heldN = 0
end
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", BT.Reset)

-- Test: a line of each kind in its area, at the page's size, font and speed.
local TEST = {
    { "IN_HIT", 1234 }, { "IN_HEAL", 512, nil, "Halfwit", "Interface\\Icons\\Spell_Holy_Renew" },
    { "OUT_SPELL", 2345, nil, nil, "Interface\\Icons\\Spell_Fire_FlameBolt", true, 4 }, { "OUT_HIT", 420 },
    { "BUFF", nil, "Sprint", nil, "Interface\\Icons\\Ability_Rogue_Sprint" },
    { "READY", nil, "Riposte", nil, "Interface\\Icons\\Ability_Warrior_Challange" },
}
function BT.Test()
    if not db.enabled then return end
    for _, t in ipairs(TEST) do
        BT.Draw(BT.kinds[t[1]], t[5], t[6], t[7], t[2], t[3], t[4])
    end
end
