-- The warning: what is wrong with your gear for this dungeon / raid, and two
-- buttons, Swap (your click, out of combat) and Not now (quiet until you leave).
local _, ns = ...
local L = ns.L
local A = {}
ns.Alert = A

local W, LINE_H, MAX = 400, 24, 8
local frame, result, inCombat
local lines = {}

local function Place()
    local s = ns.Store:Settings()
    frame:ClearAllPoints()
    if s.point then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", s.point[1], s.point[2])
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
    end
end

local function Build()
    frame = CreateFrame("Frame", "MilkshaksonArmoryAlert", UIParent, "BackdropTemplate")
    frame:SetSize(W, 120)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    end
    frame:SetMovable(true)
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(frame) end
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local l, t = self:GetLeft(), self:GetTop()
        if l and t then ns.Store:Settings().point = { l * s, t * s } end
        Place()
    end)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() A:Dismiss() end)
    local gear = CreateFrame("Button", nil, frame)
    gear:SetSize(20, 20)
    gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    gear:SetScript("OnClick", function() ns:OpenOptions() end)
    gear:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L.OPTIONS, 1, 1, 1); GameTooltip:Show() end)
    gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local theme = ns.Theme:Switch(frame)
    theme:SetPoint("RIGHT", gear, "LEFT", -6, 0)
    frame.head = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.head:SetPoint("TOPLEFT", 14, -12)
    frame.head:SetWidth(W - 14 - 84)
    frame.head:SetJustifyH("LEFT")
    frame.head:SetWordWrap(false)
    ns.Theme:Skin(frame.head, "title")
    for i = 1, MAX do
        local row = CreateFrame("Frame", nil, frame)
        row:SetSize(W - 28, LINE_H)
        row:SetPoint("TOPLEFT", 14, -34 - (i - 1) * LINE_H)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", 0, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.line = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.line:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.line:SetPoint("RIGHT", 0, 0)
        row.line:SetJustifyH("LEFT")
        row.line:SetWordWrap(false)
        row:SetScript("OnEnter", function(self)
            local e = lines[i].data
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            if e.link and GameTooltip.SetHyperlink then
                pcall(GameTooltip.SetHyperlink, GameTooltip, e.link)
                GameTooltip:AddLine(" ")
            else
                GameTooltip:SetText(e.title or "", 1, 0.82, 0)
            end
            for _, t in ipairs(e.tip or {}) do GameTooltip:AddLine(t, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        lines[i] = row
    end
    frame.swap = CreateFrame("Button", "MilkshaksonArmoryAlertSwap", frame, "UIPanelButtonTemplate")
    frame.swap:SetSize(130, 22)
    frame.swap:SetPoint("BOTTOMRIGHT", frame, "BOTTOM", -4, 12)
    frame.swap:SetScript("OnClick", function() A:Swap() end)
    frame.later = CreateFrame("Button", "MilkshaksonArmoryAlertLater", frame, "UIPanelButtonTemplate")
    frame.later:SetSize(130, 22)
    frame.later:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 12)
    frame.later:SetScript("OnClick", function() A:Dismiss() end)
    ns.Theme:Skin(frame, "window", 0)
    ns.Theme:Skin(frame, "tree")
    frame:Hide()
    Place()
end

-- The lines of a result: { icon, text, link / title, tip }
function A.Lines(res)
    local G, out = ns.Gear, {}
    if res.set then
        local s, tip = res.set, {}
        for _, m in ipairs(s.missing) do
            tip[#tip + 1] = (m.bag and "|cffffffff" or "|cffff6060") .. G:Name(m.id) .. "|r"
                .. (m.bag and "" or ("  |cffa0a0a0" .. L.NOT_IN_BAGS .. "|r"))
        end
        local text = L.AL_SET:format("|cffffd100" .. s.name .. "|r", #s.missing)
        if s.inBags < #s.missing then text = text .. "  |cffff6060" .. L.AL_SET_LOST:format(#s.missing - s.inBags) .. "|r" end
        out[#out + 1] = { icon = s.icon or "Interface\\Icons\\INV_Chest_Plate06", text = text, title = s.name, tip = tip }
    end
    for _, e in ipairs(res.wrong) do
        local why = e.why == "spec" and L.AL_WRONG_SPEC or L.AL_WRONG_PLACE
        local after = e.new and L.AL_NEW:format(e.new.link) or L.AL_NO_NEW
        out[#out + 1] = { icon = G:Icon(e.id), text = e.link .. "  |cffff8040" .. why .. "|r", link = e.link, tip = { why, after } }
    end
    for _, e in ipairs(res.bring) do
        local tip = { L.AL_BRING }
        if e.old then tip[#tip + 1] = L.AL_OLD:format(e.old) end
        if e.blocked then tip[#tip + 1] = L.AL_BLOCKED end
        out[#out + 1] = { icon = G:Icon(e.id), text = e.link .. "  |cff60ff60" .. L.AL_BRING .. "|r", link = e.link, tip = tip }
    end
    return out
end

function A:Buttons()
    if not frame then return end
    local can = result and (result.test or ns.Check.CanSwap(result))
    frame.swap:SetShown(can and true or false)
    frame.later:ClearAllPoints()
    if can then frame.later:SetPoint("BOTTOMLEFT", frame, "BOTTOM", 4, 12)
    else frame.later:SetPoint("BOTTOM", frame, "BOTTOM", 0, 12) end
    frame.swap:SetText(L.SWAP)
    frame.later:SetText(L.LATER)
    frame.swap:SetEnabled(not ns.Gear.InCombat() and not ns.Gear:Swapping())
end

-- res = Check.Run's answer; place = the name of the dungeon / raid
function A:Show(res, place, sound)
    if not frame then Build() end
    result, inCombat = res, nil
    frame.head:SetText(L.AL_TITLE:format(place or "?"))
    local all = A.Lines(res)
    local n = math.min(#all, MAX)
    for i = 1, MAX do
        local row, e = lines[i], all[i]
        if i == MAX and #all > MAX then
            e = { icon = "Interface\\Icons\\INV_Misc_Bag_08", text = L.AL_MORE:format(#all - MAX + 1) }
        end
        row.data = e
        row:SetShown(e ~= nil)
        if e then row.icon:SetTexture(e.icon); row.line:SetText(e.text) end
    end
    frame:SetHeight(34 + n * LINE_H + 44)
    A:Buttons()
    frame:Show()
    if sound and ns.Store:Settings().sound and PlaySound then
        pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
    end
end

function A:Hide()
    result, inCombat = nil, nil
    if frame then frame:Hide() end
end

function A:Dismiss()
    local test = result and result.test
    A:Hide()
    if not test and ns.Dismiss then ns:Dismiss() end
end

function A:Swap()
    local res = result
    if not res then return end
    if res.test then A:Hide() return end
    if ns.Gear.InCombat() then ns.Say(L.IN_COMBAT) return end
    ns:Swap(res)
    A:Buttons()
end

-- Out of the way in a fight; back after it if nothing changed.
function A:OnCombat(on)
    if on then
        if frame and frame:IsShown() then inCombat = true; frame:Hide() end
    elseif inCombat then
        inCombat = nil
        if result then A:Buttons(); frame:Show() end
    end
end

-- A sample with what you are wearing.
function A:Test()
    local G, items = ns.Gear, {}
    local worn = G:Worn()
    for slot = 19, 1, -1 do if worn[slot] then items[#items + 1] = { slot = slot, w = worn[slot] } end end
    local a, b = items[1], items[2]
    local res = { test = true, wrong = {}, bring = {} }
    if a then res.wrong[1] = { slot = a.slot, id = a.w.id, link = a.w.link, why = "place" } end
    if b then res.bring[1] = { slot = b.slot, id = b.w.id, link = b.w.link } end
    if not a then res.set = { id = 0, name = L.TEST_SET, missing = {}, inBags = 0 } end
    local _, here = G:Place()
    A:Show(res, here or G:PlaceName(329) or L.TEST_PLACE, true)
end

function A:Frame() return frame end
function A:Result() return result end
function A:ResetPosition()
    ns.Store:Settings().point = nil
    if frame then Place() end
end
