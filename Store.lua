-- Data layer. Settings are account-wide; rules, sets and the last items worn
-- belong to one character: MilkshaksonArmoryDB.chars[GUID] =
--   rules     = { { id, link, spec, places } }     what an item is for
--   sets      = { [equipment set ID] = { name, spec, places } }
--   last      = { [slot] = link }                  last item worn there without a rule
--   specNames = { [1 or 2] = "Tank" }
--   bank      = { [item ID] = link }               gear seen in the bank on the last visit
-- spec: 0 = any, 1 / 2 = the game's talent group.
-- places: { [instance ID] = true, all = true }. For an item "all" is every
-- dungeon and raid; for a set it is every place without a set of its own.
-- No place marked: the rule / set is not in use yet, and never warns.
local _, ns = ...
local S = {}
ns.Store = S

local DEFAULTS = {
    warnWrong = true,      -- an item worn where it is no use
    warnBring = true,      -- an item for this place left in the bags
    warnSets = true,       -- the set of this place is not (all) on
    inDungeons = true,
    inRaids = true,
    sound = true,
    point = nil, winPoint = nil, locale = nil,
}
S.DEFAULTS = DEFAULTS

local db

function S:Init()
    MilkshaksonArmoryDB = MilkshaksonArmoryDB or {}
    db = MilkshaksonArmoryDB
    db.settings = db.settings or {}
    db.chars = db.chars or {}
    db.places = db.places or {}   -- instances visited: [ID] = { name, raid }
    for k, v in pairs(DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    return db
end

function S:DB() return db end
function S:Settings() return db.settings end

-- This character's data; nil while the game does not say who is playing.
function S:Char()
    local guid = ns.Gear.Call(UnitGUID, "player")
    if type(guid) ~= "string" or guid == "" then return nil end
    local c = db.chars[guid]
    if not c then c = {}; db.chars[guid] = c end
    c.rules = c.rules or {}
    c.sets = c.sets or {}
    c.last = c.last or {}
    c.specNames = c.specNames or {}
    c.name = ns.Gear.Call(UnitName, "player") or c.name
    return c
end

function S:AddRule(id, link)
    local c = S:Char()
    if not (c and id) then return nil end
    local r = { id = id, link = link, spec = 0, places = {} }
    c.rules[#c.rules + 1] = r
    return r
end

function S:RemoveRule(rule)
    local c = S:Char()
    for i, r in ipairs(c and c.rules or {}) do
        if r == rule then table.remove(c.rules, i) return true end
    end
end

-- What is configured for an equipment set of the game (created on the first change).
function S:SetConf(id, name, create)
    local c = S:Char()
    if not c then return nil end
    local s = c.sets[id]
    if not s and create then s = { spec = 0, places = {} }; c.sets[id] = s end
    if s and name then s.name = name end
    return s
end

-- Sets deleted in the game's equipment manager. ids: { [set ID] = true }, the
-- ones that exist. An empty list may only mean "not loaded yet": nothing is lost.
function S:PruneSets(ids)
    local c = S:Char()
    if not (c and next(ids)) then return end
    for id in pairs(c.sets) do if not ids[id] then c.sets[id] = nil end end
end

-- Nothing set up yet for this character (no item, no set with a place)?
function S:IsNew()
    local c = S:Char()
    if not c then return false end
    if #c.rules > 0 then return false end
    for _, s in pairs(c.sets) do if next(s.places) then return false end end
    return true
end

-- Makes a set the default one of a spec, unless that spec has a default already.
function S:MakeDefault(id, name, spec)
    local c = S:Char()
    if not c then return false end
    for other, s in pairs(c.sets) do
        if other ~= id and s.places.all and (s.spec == 0 or spec == 0 or s.spec == spec) then return false end
    end
    local s = S:SetConf(id, name, true)
    if next(s.places) then return false end      -- (already set up by the player)
    s.spec, s.places.all = spec, true
    return true
end

-- One place + spec belongs to one set only: takes the places of set `id` away
-- from the others. Returns the names of the sets that lost one.
function S:ClaimPlaces(id)
    local c = S:Char()
    local me, lost = c and c.sets[id], {}
    if not me then return lost end
    for other, s in pairs(c.sets) do
        if other ~= id and (s.spec == 0 or me.spec == 0 or s.spec == me.spec) then
            local hit
            for p in pairs(me.places) do
                if s.places[p] then s.places[p] = nil; hit = true end
            end
            if hit then lost[#lost + 1] = s.name or "?" end
        end
    end
    table.sort(lost)
    return lost
end
