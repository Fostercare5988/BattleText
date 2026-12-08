-- Profiles: named sets of every BattleText setting, shared by the account.
-- BattleTextDB is the profile in use (each file reads it at load), so using
-- another profile stores this one in BattleTextProfiles, copies the other in and
-- reloads the interface. A profile travels between accounts as a line of text
-- (Export, Import): the window's Profiles tab.
local _, BT = ...
local db = BattleTextDB
BattleTextProfiles = type(BattleTextProfiles) == "table" and BattleTextProfiles or {} -- LoadSavedVariablesFirst
local store = BattleTextProfiles
for name, p in pairs(store) do
    if type(name) ~= "string" or name == "" or type(p) ~= "table" then store[name] = nil end
end
if type(db.profile) ~= "string" or db.profile == "" then db.profile = "Default" end
store[db.profile] = nil -- the one in use lives in BattleTextDB

-- A copy of plain data: tables, strings, numbers and booleans; a table at most 8 deep.
local function Copy(t, depth)
    local out = {}
    for k, v in pairs(t) do
        local kt, vt = type(k), type(v)
        if (kt == "string" or kt == "number") and k ~= "profile" then
            if vt == "table" then
                if depth < 8 then out[k] = Copy(v, depth + 1) end
            elseif vt == "string" or vt == "number" or vt == "boolean" then
                out[k] = v
            end
        end
    end
    return out
end
local function Fill(from)
    local name = db.profile
    table.wipe(db)
    for k, v in pairs(Copy(from, 1)) do db[k] = v end
    db.profile = name
end

-- The profiles by name, the one in use among them.
function BT.ProfileNames()
    local names = { db.profile }
    for name in pairs(store) do names[#names + 1] = name end
    table.sort(names, function(a, b) return strcmputf8i(a, b) < 0 end) -- any case, no new strings (Lua.md)
    return names
end
local function Taken(name)
    return name == db.profile or store[name] ~= nil
end
local function NameOK(name) return type(name) == "string" and name ~= "" and #name <= 40 and not Taken(name) end

-- A new profile, a copy of the one in use, which it becomes (nothing reloads).
function BT.NewProfile(name)
    if not NameOK(name) then return false end
    store[db.profile] = Copy(db, 1)
    db.profile = name
    return true
end
function BT.RenameProfile(name)
    if not NameOK(name) then return false end
    db.profile = name
    return true
end
function BT.DeleteProfile(name)
    if name == db.profile or not store[name] then return false end
    store[name] = nil
    return true
end
-- Use another profile, copy one into the one in use, or put it back as it came:
-- each reloads the interface.
function BT.UseProfile(name)
    local other = store[name]
    if not other then return false end
    store[db.profile] = Copy(db, 1)
    store[name] = nil
    table.wipe(db)
    for k, v in pairs(other) do db[k] = v end
    db.profile = name
    ReloadUI()
    return true
end
function BT.CopyProfile(name)
    if not store[name] then return false end
    Fill(store[name])
    ReloadUI()
    return true
end
function BT.ResetProfile()
    Fill({})
    ReloadUI()
end

-- Export and Import: a profile as one line of plain text. "BT1" and then each
-- value: s<length>:<text>, n<number>;, T or F, and tables as { key value ... }.
-- A "|" (the game's escape character) is written "~p" and a "~" "~~", so the line
-- can be copied out of and pasted into an edit box.
local function Write(v, out)
    local t = type(v)
    if t == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif t == "number" then
        out[#out + 1] = "n" .. tostring(v) .. ";"
    elseif t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    else
        out[#out + 1] = "{"
        for k, value in pairs(v) do
            Write(k, out)
            Write(value, out)
        end
        out[#out + 1] = "}"
    end
end
function BT.ExportProfile(name)
    local data = name == db.profile and Copy(db, 1) or store[name]
    if not data then return nil end
    local out = {}
    Write(data, out)
    local text = table.concat(out)
    text = string.gsub(string.gsub(text, "~", "~~"), "|", "~p")
    return "BT1" .. text
end

-- The reader: nil for anything it does not know. A table at most 8 deep.
local Read
local function ReadValue(s, i, depth)
    local c = string.sub(s, i, i)
    if c == "s" then
        local len, j = string.match(s, "^(%d+):()", i + 1)
        len = tonumber(len)
        if not len or j + len - 1 > #s then return end
        return string.sub(s, j, j + len - 1), j + len
    elseif c == "n" then
        local num, j = string.match(s, "^([-%d%.eE+]+);()", i + 1)
        num = tonumber(num)
        if not num or num ~= num or num == math.huge or num == -math.huge then return end
        return num, j
    elseif c == "T" then return true, i + 1
    elseif c == "F" then return false, i + 1
    elseif c == "{" then return Read(s, i + 1, depth + 1) end
end
Read = function(s, i, depth)
    if depth > 8 then return end
    local t = {}
    while true do
        if string.sub(s, i, i) == "}" then return t, i + 1 end
        local k, v
        k, i = ReadValue(s, i, depth)
        if (type(k) ~= "string" and type(k) ~= "number") or not i then return end
        v, i = ReadValue(s, i, depth)
        if v == nil or not i then return end
        t[k] = v
    end
end
-- A pasted line as a new profile (not in use yet): its name, or nil and why not.
function BT.ImportProfile(text, name)
    text = string.match(text or "", "^%s*(.-)%s*$")
    if string.sub(text, 1, 4) ~= "BT1{" then return nil, "That is not a BattleText profile." end
    text = string.gsub(string.sub(text, 4), "~(.)", function(c) return c == "p" and "|" or c end)
    local data, at = Read(text, 2, 1)
    if not data or at ~= #text + 1 then return nil, "The text is cut short or changed." end
    name = name and name ~= "" and name or "Imported"
    local base, n = name, 1
    while Taken(name) do n = n + 1; name = base .. " " .. n end
    if #name > 40 then return nil, "The name is too long." end
    store[name] = Copy(data, 1)
    return name
end
