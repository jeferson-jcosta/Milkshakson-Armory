-- Reads the game (place, spec, what is worn and in the bags, equipment sets)
-- and puts gear on, always from the player's click and out of combat.
--
-- Never call C_EquipmentSet.GetItemLocations: on WoW: Forever it closes the
-- game for some sets. Items are found in the bags by ID instead.
local _, ns = ...
local G = {}
ns.Gear = G

-- first result of a game function; missing, failed or secret = nil
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f, ...)
    if ok then return Plain(v) end
end
G.Call = Call

function G.InCombat() return InCombatLockdown and InCombatLockdown() and true or false end

---------------------------------------------------------------------------
-- Place
---------------------------------------------------------------------------
-- instance IDs of the game's dungeons and raids (names come from the game)
local DUNGEONS = { 33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 189, 209, 229, 230, 289, 329, 349, 389, 429,
    2959, 2970, 2974, 2994, 2998, 2999, 3001, 3039, 3065 }
local RAIDS = { 249, 309, 409, 469, 509, 531, 533 }
local isRaid = {}
for _, id in ipairs(RAIDS) do isRaid[id] = true end

-- The dungeon / raid you are in: id, name, raid. nil anywhere else.
function G:Place()
    if not GetInstanceInfo then return nil end
    local ok, name, kind, _, _, _, _, _, id = pcall(GetInstanceInfo)
    if not ok then return nil end
    name, kind, id = Plain(name), Plain(kind), Plain(id)
    if (kind ~= "party" and kind ~= "raid") or type(id) ~= "number" then return nil end
    return id, type(name) == "string" and name ~= "" and name or tostring(id), kind == "raid"
end

-- Remembers a visited place, so ones missing in the lists above can be marked too.
function G:NotePlace()
    local id, name, raid = G:Place()
    if id then ns.Store:DB().places[id] = { name = name, raid = raid or nil } end
    return id, name, raid
end

local names = {}
function G:PlaceName(id)
    if names[id] then return names[id] end
    local here, hereName = G:Place()
    if here == id then return hereName end
    local n = Call(GetRealZoneText, id)
    -- (an ID the game does not know may answer with the zone you are in)
    if type(n) == "string" and n ~= "" and n ~= Call(GetRealZoneText) then
        names[id] = n
        return n
    end
    local seen = ns.Store:DB().places[id]
    return seen and seen.name or nil
end

-- { { id, name, raid } }: dungeons, then raids, by name.
function G:Places()
    local out, done = {}, {}
    local function Add(id, raid)
        if done[id] then return end
        done[id] = true
        local n = G:PlaceName(id)
        if n then out[#out + 1] = { id = id, name = n, raid = raid and true or false } end
    end
    for _, id in ipairs(DUNGEONS) do Add(id, false) end
    for _, id in ipairs(RAIDS) do Add(id, true) end
    for id, p in pairs(ns.Store:DB().places) do Add(id, p.raid or isRaid[id]) end
    table.sort(out, function(a, b)
        if a.raid ~= b.raid then return b.raid end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end

---------------------------------------------------------------------------
-- Spec: Forever has no spec IDs, only the active talent group (1 or 2)
---------------------------------------------------------------------------
function G:Spec()
    local g = Call(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup) or Call(GetActiveTalentGroup)
    return (g == 1 or g == 2) and g or nil
end

function G:SpecName(spec)
    if spec == 0 then return ns.L.SPEC_ANY end
    local c = ns.Store:Char()
    return c and c.specNames[spec] or ns.L.SPEC_N:format(spec)
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_RANGED = { 18 },
    INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 }, INVTYPE_TABARD = { 19 },
}

local function ID(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil end
G.ID = ID

-- the slots an item goes in (nil: it is not something to wear), two-handed?
function G:Slots(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (f and id) then return nil end
    local ok, _, _, _, loc = pcall(f, id)
    if not ok then return nil end
    return SLOTS[Plain(loc) or ""], loc == "INVTYPE_2HWEAPON"
end

function G:Icon(id)
    return Call(C_Item and C_Item.GetItemIconByID, id) or Call(GetItemIcon, id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function G:Name(id, link)
    return Call(C_Item and C_Item.GetItemNameByID, id) or (link and link:match("%[(.-)%]")) or ("item:" .. tostring(id))
end

-- Color of an item's quality. The game may not have the item at hand yet: grey,
-- asked for once, and drawn again when it comes (ITEM_DATA_LOAD_RESULT).
local asked = {}
function G:Color(id)
    local q = Call(C_Item and C_Item.GetItemQualityByID, id)
    local c = type(q) == "number" and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    if q == nil and asked[id] == nil then
        asked[id] = true
        Call(C_Item and C_Item.RequestLoadItemDataByID, id)
    end
    return 0.5, 0.5, 0.5
end

-- An item we asked for has come?
function G:Loaded(id)
    id = Plain(id)
    if not (id and asked[id]) then return false end
    asked[id] = false
    return true
end

function G:Worn()
    local out = {}
    for slot = 1, 19 do
        local link = Call(GetInventoryItemLink, "player", slot)
        local id = ID(link) or Call(GetInventoryItemID, "player", slot)
        if type(id) == "number" then
            local slots, two = G:Slots(id)
            out[slot] = { id = id, link = link or ("item:" .. id), slots = slots, twoHand = two }
        end
    end
    return out
end

function G:Bags()
    local out = {}
    local B = C_Container
    if not (B and B.GetContainerNumSlots and B.GetContainerItemLink) then return out end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, Call(B.GetContainerNumSlots, bag) or 0 do
            local link = Call(B.GetContainerItemLink, bag, slot)
            local id = ID(link)
            if id and out[id] then
                out[id].n = out[id].n + 1
            elseif id then
                local slots, two = G:Slots(id)
                if slots then out[id] = { link = link, n = 1, slots = slots, twoHand = two } end
            end
        end
    end
    return out
end

-- The bank can only be read while it is open: what was there is kept per
-- character. On Forever its tabs are bags of their own.
function G:ScanBank()
    local c, B = ns.Store:Char(), C_Container
    local I = Enum and Enum.BagIndex
    if not (c and I and B and B.GetContainerNumSlots and B.GetContainerItemLink) then return end
    local out, total = {}, 0
    local function Bag(bag)
        if type(bag) ~= "number" then return end
        local n = Call(B.GetContainerNumSlots, bag) or 0
        total = total + n
        for slot = 1, n do
            local link = Call(B.GetContainerItemLink, bag, slot)
            local id = ID(link)
            if id and not out[id] and G:Slots(id) then out[id] = link end
        end
    end
    for i = 1, 9 do Bag(rawget(I, "CharacterBankTab_" .. i)) end
    if total == 0 then Bag(rawget(I, "Bank")) end
    if total > 0 then c.bank = out end           -- (0 slots: not loaded, keep what is known)
end

-- Gear to pick from: { worn, bags, bank }, each { { id, link } }; an item is
-- listed once, where it is closest. bank = nil: never seen open.
function G:Owned()
    local c, seen = ns.Store:Char(), {}
    local worn, bags, bank = {}, {}, nil
    local w = G:Worn()
    for slot = 1, 19 do
        local e = w[slot]
        if e and not seen[e.id] then seen[e.id] = true; worn[#worn + 1] = { id = e.id, link = e.link } end
    end
    local function Sorted(t)
        table.sort(t, function(a, b)
            local x, y = G:Name(a.id, a.link), G:Name(b.id, b.link)
            if x ~= y then return x < y end
            return a.id < b.id
        end)
        return t
    end
    for id, b in pairs(G:Bags()) do
        if not seen[id] then seen[id] = true; bags[#bags + 1] = { id = id, link = b.link } end
    end
    if c and c.bank then
        bank = {}
        for id, link in pairs(c.bank) do
            if not seen[id] then bank[#bank + 1] = { id = id, link = link } end
        end
        Sorted(bank)
    end
    return worn, Sorted(bags), bank
end

-- Remembers what is worn without a rule: it goes back in when a ruled item is wrong.
function G:Snapshot()
    local c = ns.Store:Char()
    if not c then return end
    local ruled = {}
    for _, r in ipairs(c.rules) do ruled[r.id] = true end
    for slot, w in pairs(G:Worn()) do
        if not ruled[w.id] then c.last[slot] = w.link end
    end
end

---------------------------------------------------------------------------
-- Equipment sets: the game's own equipment manager
---------------------------------------------------------------------------
function G:HasSets()
    return C_EquipmentSet ~= nil and type(C_EquipmentSet.GetEquipmentSetIDs) == "function"
        and type(C_EquipmentSet.GetItemIDs) == "function"
end

-- { { id, name, icon, items = { [slot] = item ID } } }, by name
function G:Sets()
    local out = {}
    if not G:HasSets() then return out end
    local E = C_EquipmentSet
    for _, id in ipairs(Call(E.GetEquipmentSetIDs) or {}) do
        local ok, name, icon = pcall(E.GetEquipmentSetInfo, id)
        name = ok and Plain(name)
        if name then
            local items, ignored = {}, Call(E.GetIgnoredSlots, id) or {}
            for slot, item in pairs(Call(E.GetItemIDs, id) or {}) do
                -- (0, 1 and -1 stand for empty / ignored)
                if type(item) == "number" and item > 1 and not ignored[slot] then items[slot] = item end
            end
            out[#out + 1] = { id = id, name = name, icon = Plain(icon), items = items }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Saves what is worn as a set. id = an existing set (its ignored slots stay ignored).
function G:SaveSet(name, id)
    if not G:HasSets() or G.InCombat() then return false end
    local E = C_EquipmentSet
    Call(E.ClearIgnoredSlotsForSave)
    if id then
        for slot, on in pairs(Call(E.GetIgnoredSlots, id) or {}) do
            if on then Call(E.IgnoreSlotForSave, slot) end
        end
        local ok = pcall(E.SaveEquipmentSet, id)
        Call(E.ClearIgnoredSlotsForSave)
        return ok
    end
    local icon
    for _, slot in ipairs({ 16, 5, 1, 7 }) do icon = icon or Call(GetInventoryItemTexture, "player", slot) end
    return (pcall(E.CreateEquipmentSet, name, icon))
end

-- Changes only the icon of a set (its name and items stay). false = refused.
function G:SetIcon(id, name, icon)
    local E = C_EquipmentSet
    if not (G:HasSets() and E.ModifyEquipmentSet) or G.InCombat() then return false end
    return (pcall(E.ModifyEquipmentSet, id, name, icon))
end

---------------------------------------------------------------------------
-- Swap: one step at a time, the next when the game confirms (or after a while)
---------------------------------------------------------------------------
local queue, current, gen, onDone = {}, nil, 0, nil

local function Finish()
    queue, current = {}, nil
    gen = gen + 1
    local f = onDone
    onDone = nil
    if f then f() end
end

local function Next()
    gen = gen + 1
    if G.InCombat() then return Finish() end
    current = table.remove(queue, 1)
    if not current then return Finish() end
    local mine, step = gen, current
    if step.set then
        pcall(C_EquipmentSet.UseEquipmentSet, step.set)
    else
        pcall((C_Item and C_Item.EquipItemByName) or EquipItemByName, step.link, step.slot)
    end
    -- (nothing confirmed: a bind question left open, bags full, item gone...)
    C_Timer.After(step.set and 4 or 2, function() if mine == gen and current == step then Next() end end)
end

function G:Swapping() return current ~= nil end

function G:OnEquipped(slot)
    if current and not current.set and current.slot == slot then Next() end
end

function G:OnSetDone()
    if current and current.set then Next() end
end

local function Start(steps, done)
    if G.InCombat() or current or #steps == 0 then return false end
    queue, onDone = steps, done
    Next()
    return true
end

-- res = Check.Run's answer. Main hand before off hand.
function G:Swap(res, done)
    local steps = {}
    for _, e in ipairs(res.wrong) do if e.new then steps[#steps + 1] = { link = e.new.link, slot = e.slot } end end
    for _, e in ipairs(res.bring) do if not e.blocked then steps[#steps + 1] = { link = e.link, slot = e.slot } end end
    table.sort(steps, function(a, b) return a.slot < b.slot end)
    if res.set and res.set.inBags > 0 then table.insert(steps, 1, { set = res.set.id }) end
    return Start(steps, done)
end

function G:WearSet(id, done) return Start({ { set = id } }, done) end
