-- Decides what to warn about. No game calls here: everything comes in `x`.
--   x.place  instance ID           x.spec  talent group (1 / 2, nil = unknown)
--   x.worn   { [slot] = { id, link, slots, twoHand } }
--   x.bags   { [item ID] = { link, n, slots, twoHand } }
--   x.rules, x.sets ({ id, name, icon, spec, places, items = { [slot] = item ID } })
--   x.last   { [slot] = { id, link } }
--   x.opts   { warnWrong, warnBring, warnSets }
-- Result (nil = all good):
--   set   = { id, name, icon, missing = { { slot, id, bag } }, inBags = n }
--   wrong = { { slot, id, link, why = "place" | "spec", new = { id, link } } }
--   bring = { { id, link, slot, old = link, blocked } }
local _, ns = ...
local C = {}
ns.Check = C

local function InUse(r) return next(r.places) ~= nil end
local function ForSpec(r, spec) return r.spec == 0 or r.spec == spec end
local function ForPlace(r, place) return r.places.all or r.places[place] or false end

-- "ok", "place" / "spec" (what does not match), nil = no rule in use for the item.
function C.Verdict(rules, id, place, spec)
    local out
    for _, r in ipairs(rules) do
        if r.id == id and InUse(r) then
            local p = ForPlace(r, place)
            if p and ForSpec(r, spec) then return "ok" end
            if p then out = "spec" else out = out or "place" end
        end
    end
    return out
end

-- The set of this place, else the default one ("all") of this spec.
function C.SetFor(sets, place, spec)
    local default
    for _, s in ipairs(sets) do
        if ForSpec(s, spec) then
            if s.places[place] then return s, false end
            if s.places.all then default = default or s end
        end
    end
    return default, true
end

local function Default(sets, spec)
    for _, s in ipairs(sets) do
        if s.places.all and ForSpec(s, spec) then return s end
    end
end

-- The items of a set that are not worn: { { slot, id } }. Worn in any slot
-- counts: a pair of rings may be the other way round.
function C.Missing(set, wornNow)
    local worn, out = {}, {}
    for _, w in pairs(wornNow) do worn[w.id] = (worn[w.id] or 0) + 1 end
    for slot = 1, 19 do
        local id = set.items[slot]
        if id then
            if (worn[id] or 0) > 0 then worn[id] = worn[id] - 1
            else out[#out + 1] = { slot = slot, id = id } end
        end
    end
    return out
end

-- Wearing the whole set? (a set without items is never on)
function C.IsOn(set, wornNow)
    return next(set.items) ~= nil and #C.Missing(set, wornNow) == 0
end

function C.Run(x)
    local place, spec, opts = x.place, x.spec, x.opts
    local res = { wrong = {}, bring = {} }

    local left = {}                       -- copies still in the bags
    for id, b in pairs(x.bags) do left[id] = b.n or 1 end
    local function Take(id)
        if (left[id] or 0) < 1 then return nil end
        left[id] = left[id] - 1
        return { id = id, link = x.bags[id].link }
    end

    -- 1) the set
    local set = C.SetFor(x.sets, place, spec)
    local inSet, covered = {}, {}
    if set then
        for slot, id in pairs(set.items) do inSet[id], covered[slot] = true, true end
        local missing, inBags = C.Missing(set, x.worn), 0
        for _, m in ipairs(missing) do
            m.bag = Take(m.id) ~= nil
            if m.bag then inBags = inBags + 1 end
        end
        if #missing > 0 and opts.warnSets then
            res.set = { id = set.id, name = set.name, icon = set.icon, missing = missing, inBags = inBags }
        end
    end

    -- 2) worn, but not for this place / spec (the set decides its own slots)
    local wrongAt = {}
    for slot = 1, 19 do
        local w = x.worn[slot]
        if w and not covered[slot] and not inSet[w.id] then
            local v = C.Verdict(x.rules, w.id, place, spec)
            if v == "place" or v == "spec" then
                local e = { slot = slot, id = w.id, link = w.link, why = v }
                wrongAt[slot] = e
                if opts.warnWrong then res.wrong[#res.wrong + 1] = e end
            end
        end
    end

    -- 3) for this place / spec, but in the bags
    local isWorn, seen, taken = {}, {}, {}
    for _, w in pairs(x.worn) do isWorn[w.id] = true end
    local hands = x.worn[16]
    for _, r in ipairs(x.rules) do
        local b = x.bags[r.id]
        if InUse(r) and b and not seen[r.id] and not isWorn[r.id] and not inSet[r.id]
            and ForPlace(r, place) and ForSpec(r, spec) then
            seen[r.id] = true
            -- the slot of a wrong item first, then an empty one, then one whose item has no rule
            local best, rank
            for _, slot in ipairs(b.slots or {}) do
                if not covered[slot] and not taken[slot] then
                    local w = x.worn[slot]
                    local k = wrongAt[slot] and 1 or not w and 2
                        or C.Verdict(x.rules, w.id, place, spec) ~= "ok" and 3 or nil
                    if k and (not rank or k < rank) then best, rank = slot, k end
                end
            end
            if best and (left[r.id] or 0) > 0 then
                local w = x.worn[best]
                -- an off-hand item would take a two-hander off and leave the main hand
                -- empty; a two-hander would push the set's off-hand item out
                local blocked = (best == 17 and hands and hands.twoHand) or (b.twoHand and covered[17]) or false
                if wrongAt[best] and opts.warnWrong and not blocked then
                    taken[best] = true
                    wrongAt[best].new = Take(r.id)
                elseif opts.warnBring then
                    taken[best] = true
                    Take(r.id)
                    res.bring[#res.bring + 1] = { id = r.id, link = b.link, slot = best, old = w and w.link, blocked = blocked }
                end
            end
        end
    end

    -- 4) what goes in place of a wrong item: the default set's, else the last one worn there
    local def = Default(x.sets, spec)
    for _, e in ipairs(res.wrong) do
        if not e.new and not taken[e.slot] then
            for _, id in ipairs({ def and def.items[e.slot] or 0, x.last[e.slot] and x.last[e.slot].id or 0 }) do
                local v = id > 0 and C.Verdict(x.rules, id, place, spec)
                if not e.new and id > 0 and id ~= e.id and (v == nil or v == "ok") then e.new = Take(id) end
            end
        end
    end

    if not res.set and #res.wrong == 0 and #res.bring == 0 then return nil end
    return res
end

-- Something the Swap button can do?
function C.CanSwap(res)
    if not res then return false end
    if res.set and res.set.inBags > 0 then return true end
    for _, e in ipairs(res.wrong) do if e.new then return true end end
    for _, e in ipairs(res.bring) do if not e.blocked then return true end end
    return false
end

-- Same text = same problems (the sound plays once for them).
function C.Signature(res)
    local t = {}
    if res.set then
        t[1] = "s" .. res.set.id
        for _, m in ipairs(res.set.missing) do t[#t + 1] = m.id end
    end
    for _, e in ipairs(res.wrong) do t[#t + 1] = "w" .. e.id end
    for _, e in ipairs(res.bring) do t[#t + 1] = "b" .. e.id end
    return table.concat(t, ",")
end
