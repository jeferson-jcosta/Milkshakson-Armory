-- The character panel of the window: gear in its slots around the character,
-- like the game's own character window. Only draws what it is given.
local _, ns = ...
local D = { slots = {} }
ns.Doll = D

D.W, D.H = 320, 436
local SIZE, STEP = 37, 43

-- slot -> empty slot art, name of the slot in the game's language (global)
local SLOT = {
    [1] = { "Head", "HEADSLOT" }, [2] = { "Neck", "NECKSLOT" }, [3] = { "Shoulder", "SHOULDERSLOT" },
    [4] = { "Shirt", "SHIRTSLOT" }, [5] = { "Chest", "CHESTSLOT" }, [6] = { "Waist", "WAISTSLOT" },
    [7] = { "Legs", "LEGSSLOT" }, [8] = { "Feet", "FEETSLOT" }, [9] = { "Wrists", "WRISTSLOT" },
    [10] = { "Hands", "HANDSSLOT" }, [11] = { "Finger", "FINGER0SLOT" }, [12] = { "Finger", "FINGER1SLOT" },
    [13] = { "Trinket", "TRINKET0SLOT" }, [14] = { "Trinket", "TRINKET1SLOT" }, [15] = { "Chest", "BACKSLOT" },
    [16] = { "MainHand", "MAINHANDSLOT" }, [17] = { "SecondaryHand", "SECONDARYHANDSLOT" },
    [18] = { "Ranged", "RANGEDSLOT" }, [19] = { "Tabard", "TABARDSLOT" },
}
-- the same places as in the game's character window
local LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }
local RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
local BOTTOM = { 16, 17, 18 }

function D.SlotName(slot)
    local n = SLOT[slot] and _G[SLOT[slot][2]]
    return type(n) == "string" and n or "#" .. tostring(slot)
end

-- An icon with a border in the item's quality color. Used by the list too.
function D.Icon(parent, size)
    local i = {}
    i.edge = parent:CreateTexture(nil, "BORDER")
    i.edge:SetSize(size, size)
    i.tex = parent:CreateTexture(nil, "ARTWORK")
    i.tex:SetPoint("TOPLEFT", i.edge, "TOPLEFT", 2, -2)
    i.tex:SetPoint("BOTTOMRIGHT", i.edge, "BOTTOMRIGHT", -2, 2)
    function i:Item(id)
        local r, g, b = ns.Gear:Color(id)
        i.edge:SetColorTexture(r, g, b, 1)
        i.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        i.tex:SetTexture(ns.Gear:Icon(id))
    end
    function i:Plain(texture, crop)
        i.edge:SetColorTexture(0.25, 0.27, 0.32, 1)
        if crop then i.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else i.tex:SetTexCoord(0, 1, 0, 1) end
        i.tex:SetTexture(texture)
    end
    return i
end

local function Tip(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    local d = b.data
    if d then
        pcall(GameTooltip.SetHyperlink, GameTooltip, d.link or ("item:" .. d.id))
        if d.where then GameTooltip:AddLine(d.where) end
    else
        GameTooltip:SetText(D.SlotName(b.slot), 1, 1, 1)
    end
    if D.hint then GameTooltip:AddLine(D.hint, 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
end

local function Slot(parent, slot, onClick, onDrag)
    local b = CreateFrame("Button", "MilkshaksonArmorySlot" .. slot, parent)
    b:SetSize(SIZE, SIZE)
    b.slot = slot
    b.sel = b:CreateTexture(nil, "BACKGROUND")
    b.sel:SetPoint("TOPLEFT", -3, 3)
    b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
    ns.Theme:Skin(b.sel, "accent")
    b.icon = D.Icon(b, SIZE)
    b.icon.edge:SetPoint("CENTER")
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -3, 3)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function() onClick(slot) end)
    b:SetScript("OnReceiveDrag", onDrag)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    D.slots[slot] = b
    return b
end

function D:Build(parent, onClick, onDrag)
    local f = CreateFrame("Frame", "MilkshaksonArmoryDoll", parent, "BackdropTemplate")
    f:SetSize(D.W, D.H)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    end
    ns.Theme:Skin(f, "box")
    -- the faction crest behind the character
    local back = CreateFrame("Frame", nil, f)
    back:SetAllPoints()
    ns.Theme:Skin(back, "window", 200)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", 0, -12)
    f.title:SetWidth(D.W - 2 * (SIZE + 20))
    f.title:SetWordWrap(false)
    local m = CreateFrame("PlayerModel", "MilkshaksonArmoryModel", f)
    m:SetPoint("TOPLEFT", SIZE + 18, -32)
    m:SetPoint("BOTTOMRIGHT", -(SIZE + 18), SIZE + 20)
    m:EnableMouse(false)
    D.model = m
    for i, s in ipairs(LEFT) do Slot(f, s, onClick, onDrag):SetPoint("TOPLEFT", 10, -10 - (i - 1) * STEP) end
    for i, s in ipairs(RIGHT) do Slot(f, s, onClick, onDrag):SetPoint("TOPRIGHT", -10, -10 - (i - 1) * STEP) end
    for i, s in ipairs(BOTTOM) do Slot(f, s, onClick, onDrag):SetPoint("BOTTOM", (i - 2) * (SIZE + 8), 10) end
    D.frame = f
    return f
end

-- The character as it is dressed now (window opened, gear changed).
function D:Character()
    if D.model and D.model.SetUnit then pcall(D.model.SetUnit, D.model, "player") end
end

-- items = { [slot] = { id, link, count, missing, where } }; sel = marked slot
function D:Draw(title, items, sel, hint)
    D.hint = hint
    D.frame.title:SetText(title)
    for slot, b in pairs(D.slots) do
        local d = items[slot]
        b.data = d and d.id and d or false
        if b.data then b.icon:Item(d.id)
        else b.icon:Plain("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. SLOT[slot][1]) end
        -- not at hand (bank, sold...): grey
        local missing = d and d.missing or false
        b.icon.tex:SetDesaturated(missing)
        b.icon.tex:SetAlpha(missing and 0.45 or 1)
        b.count:SetText(d and d.count and d.count > 0 and d.count or "")
        b.sel:SetShown(slot == sel)
    end
end
