-- Milkshakson - Armory
-- Which items and equipment sets are for which dungeon / raid and spec: the
-- window to set it up, and the check when you walk in.
local ADDON, ns = ...
local L = ns.L
local Store, Gear, Check, Alert, Doll = ns.Store, ns.Gear, ns.Check, ns.Alert, ns.Doll

local PREFIX = "|cff66a5ff[Armory]|r "
local W, H = 800, 540
local ROWS, ROW_H = 6, 62             -- the list, right of the character
local LIST_X = 10 + Doll.W + 10
local LIST_W = W - LIST_X - 10

local settings, perf
local frame, rows, tabs, empty, dropText, mainButton = nil, {}, {}, nil, nil, nil
local list, offset, tab = {}, 0, "items"
local slotSel, setSel                 -- slot the items are filtered by, set shown on the character
local Refresh, Queue

-- Messages: the chat, plus the "Milkshakson-Addons" conversation of Milkshakson-Phone (optional).
local function Say(msg)
    print(PREFIX .. msg)
    if type(MilkshaksonPhone_AddonMessage) == "function" then pcall(MilkshaksonPhone_AddonMessage, "Armory", msg) end
end
ns.Say = Say

---------------------------------------------------------------------------
-- The check: only inside a dungeon or raid, never in combat
---------------------------------------------------------------------------
local dismissed          -- instance ID the player said "not now" to
local pending            -- a check that waits for the end of combat
local lastSig            -- the problems already announced with the sound
local gen = 0

-- The game's sets with what was set up for them here (the ones in use).
local function UsedSets()
    local out = {}
    for _, s in ipairs(Gear:Sets()) do
        local conf = Store:SetConf(s.id, s.name)
        if conf and next(conf.places) then
            s.spec, s.places = conf.spec, conf.places
            out[#out + 1] = s
        end
    end
    return out
end

function ns:RunCheck()
    if Gear.InCombat() then pending = true return end
    pending = nil
    local place, name, raid = Gear:NotePlace()
    if not place then
        dismissed, lastSig = nil, nil
        local r = Alert:Result()
        if r and not r.test then Alert:Hide() end
        return
    end
    if dismissed and dismissed ~= place then dismissed = nil end
    local char = Store:Char()
    local on = raid and settings.inRaids or not raid and settings.inDungeons
    local res
    if on and char and dismissed ~= place and not Gear:Swapping() then
        local sets = settings.warnSets and UsedSets() or {}
        if #char.rules > 0 or #sets > 0 then
            local last = {}
            for slot, link in pairs(char.last) do last[slot] = { id = Gear.ID(link), link = link } end
            res = Check.Run({ place = place, spec = Gear:Spec(), worn = Gear:Worn(), bags = Gear:Bags(),
                rules = char.rules, sets = sets, last = last, opts = settings })
        end
    end
    if Gear:Swapping() then return end      -- (checked again when the swap ends)
    if not res then
        lastSig = nil
        local r = Alert:Result()
        if r and not r.test then Alert:Hide() end
        return
    end
    local sig = Check.Signature(res)
    Alert:Show(res, name, sig ~= lastSig)
    lastSig = sig
end

-- One check for a burst of events.
function Queue(secs)
    gen = gen + 1
    local mine = gen
    C_Timer.After(secs or 0.5, function()
        if mine ~= gen then return end
        if perf then perf:Run("gear check", ns.RunCheck, ns) else ns:RunCheck() end
    end)
end
ns.Queue = Queue

function ns:Dismiss()
    dismissed = Gear:Place()
    lastSig = nil
end

local function SwapDone()
    if Gear.InCombat() then Say(L.SWAP_COMBAT) end
    Queue(0.5)
    Refresh()
end

function ns:Swap(res) return Gear:Swap(res, SwapDone) end

-- A change in the window counts at once, also after "not now".
local function Changed()
    dismissed = nil
    Refresh()
    Queue(0.5)
end
ns.Changed = Changed

---------------------------------------------------------------------------
-- Dialog (name, confirmation): own frame, nothing of the game's popups
---------------------------------------------------------------------------
local dialog
local function Dialog(text, withEdit, value, onOK)
    if not dialog then
        dialog = CreateFrame("Frame", "MilkshaksonArmoryDialog", UIParent, "BackdropTemplate")
        dialog:SetSize(340, 130)
        dialog:SetPoint("CENTER", 0, 120)
        dialog:SetFrameStrata("FULLSCREEN_DIALOG")
        dialog:EnableMouse(true)
        if dialog.SetBackdrop then
            dialog:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        end
        dialog.msg = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        dialog.msg:SetPoint("TOPLEFT", 14, -14)
        dialog.msg:SetPoint("TOPRIGHT", -14, -14)
        dialog.edit = CreateFrame("EditBox", "MilkshaksonArmoryDialogEdit", dialog, "InputBoxTemplate")
        dialog.edit:SetSize(280, 20)
        dialog.edit:SetPoint("TOP", 0, -58)
        dialog.edit:SetAutoFocus(false)
        dialog.edit:SetMaxLetters(16)
        dialog.ok = CreateFrame("Button", "MilkshaksonArmoryDialogOK", dialog, "UIPanelButtonTemplate")
        dialog.ok:SetSize(110, 22)
        dialog.ok:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -6, 12)
        dialog.cancel = CreateFrame("Button", "MilkshaksonArmoryDialogCancel", dialog, "UIPanelButtonTemplate")
        dialog.cancel:SetSize(110, 22)
        dialog.cancel:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 6, 12)
        dialog.cancel:SetScript("OnClick", function() dialog:Hide() end)
        local function OK()
            local f = dialog.onOK
            dialog:Hide()
            if f then f(strtrim(dialog.edit:GetText() or "")) end
        end
        dialog.ok:SetScript("OnClick", OK)
        dialog.edit:SetScript("OnEnterPressed", OK)
        dialog.edit:SetScript("OnEscapePressed", function() dialog:Hide() end)
        tinsert(UISpecialFrames, "MilkshaksonArmoryDialog")
        if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(dialog) end
        ns.Theme:Skin(dialog, "window", 0)
        ns.Theme:Skin(dialog, "tree")
    end
    dialog.ok:SetText(L.OK)
    dialog.cancel:SetText(L.CANCEL)
    dialog.msg:SetText(text)
    dialog.edit:SetShown(withEdit and true or false)
    dialog.edit:SetText(value or "")
    dialog.onOK = onOK
    dialog:Show()
    if withEdit then dialog.edit:SetFocus() end
end

function ns:AskSpecName(spec)
    local c = Store:Char()
    if not c then return end
    Dialog(L.ASK_SPEC:format(spec), true, c.specNames[spec], function(t)
        c.specNames[spec] = t ~= "" and t or nil
        Refresh()
    end)
end

---------------------------------------------------------------------------
-- Picker beside the window: check marks for places or for the gear to add
---------------------------------------------------------------------------
local picker
local P_ROWS, P_ROW_H = 22, 21
local picks, pickOffset, pickOwner, pickButton = {}, 0, nil, nil

local function Text(e) return type(e.name) == "function" and e.name() or e.name end

local function PickerRefresh()
    if not (picker and picker:IsShown()) then return end
    pickOffset = math.max(0, math.min(pickOffset, #picks - P_ROWS))
    for i = 1, P_ROWS do
        local row, e = picker.rows[i], picks[i + pickOffset]
        row.data = e
        row:SetShown(e ~= nil)
        if e then
            local on = e.on and e.on()
            row.mark:SetTexture(on and "Interface\\Buttons\\UI-CheckBox-Check" or "Interface\\Buttons\\UI-CheckBox-Up")
            row.mark:SetShown(e.on ~= nil)
            local text = Text(e)
            row.line:SetText(e.header and ("|cffffd100" .. text .. "|r") or on and not e.link and ("|cff60ff60" .. text .. "|r") or text)
        end
    end
    picker.more:SetText(#picks > P_ROWS and L.SCROLL or "")
    picker.go:SetShown(pickButton ~= nil)
    if pickButton then
        local text, enabled = pickButton.text()
        picker.go:SetText(text)
        picker.go:SetEnabled(enabled)
    end
end

-- entries = { { name (text or function), on, click, header, link } }; button = { text, click } (optional)
local function OpenPicker(owner, title, entries, button)
    if not picker then
        picker = CreateFrame("Frame", "MilkshaksonArmoryPicker", frame, "BackdropTemplate")
        picker:SetSize(300, H)
        picker:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, 0)
        picker:SetClampedToScreen(true)
        picker:EnableMouse(true)
        if picker.SetBackdrop then
            picker:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        end
        picker.head = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        picker.head:SetPoint("TOPLEFT", 12, -10)
        picker.head:SetWidth(260)
        picker.head:SetJustifyH("LEFT")
        picker.head:SetWordWrap(false)
        local close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        close:SetScript("OnClick", function() picker:Hide() end)
        picker.more = picker:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        picker.more:SetPoint("BOTTOMLEFT", 12, 10)
        picker.go = CreateFrame("Button", "MilkshaksonArmoryPickerGo", picker, "UIPanelButtonTemplate")
        picker.go:SetSize(120, 22)
        picker.go:SetPoint("BOTTOMRIGHT", -10, 8)
        picker.go:SetScript("OnClick", function() if pickButton then pickButton.click() end end)
        picker.rows = {}
        for i = 1, P_ROWS do
            local row = CreateFrame("Button", "MilkshaksonArmoryPick" .. i, picker)
            row:SetSize(280, P_ROW_H)
            row:SetPoint("TOPLEFT", 10, -34 - (i - 1) * P_ROW_H)
            row.mark = row:CreateTexture(nil, "ARTWORK")
            row.mark:SetSize(18, 18)
            row.mark:SetPoint("LEFT", 0, 0)
            row.line = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.line:SetPoint("LEFT", 24, 0)
            row.line:SetPoint("RIGHT", 0, 0)
            row.line:SetJustifyH("LEFT")
            row.line:SetWordWrap(false)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row:SetScript("OnClick", function(self)
                local e = self.data
                if e and e.click then e.click(); PickerRefresh() end
            end)
            row:SetScript("OnEnter", function(self)
                local e = self.data
                if not (e and e.link) then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                pcall(GameTooltip.SetHyperlink, GameTooltip, e.link)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            picker.rows[i] = row
        end
        picker:EnableMouseWheel(true)
        picker:SetScript("OnMouseWheel", function(_, d) pickOffset = pickOffset - d * 3; PickerRefresh() end)
        ns.Theme:Skin(picker, "window", 0)
        ns.Theme:Skin(picker, "tree")
        ns.Theme:Skin(picker.head, "title")
    end
    picks, pickOffset, pickOwner, pickButton = entries, 0, owner, button
    picker.head:SetText(title)
    picker:Show()
    PickerRefresh()
end

local function ClosePicker() if picker then picker:Hide() end pickOwner = nil end

-- Every place of the list marked? kind: "dungeons", "raids" or nil (both)
local function AllMarked(conf, kind, places)
    local n = 0
    for _, p in ipairs(places) do
        if kind == nil or p.raid == (kind == "raids") then
            n = n + 1
            if not conf.places[p.id] then return false end
        end
    end
    return n > 0
end

-- conf = { spec, places } of a rule or a set; onChange after each click.
-- isSet: "all" is the default set there, so every place has its own shortcut.
-- withSpec: a line to choose the spec too (several items at once).
local function PickPlaces(owner, conf, title, isSet, onChange, withSpec)
    local entries, places = {}, nil
    local function Add(key, name)
        entries[#entries + 1] = { name = name, on = function() return conf.places[key] end, click = function()
            conf.places[key] = not conf.places[key] or nil
            onChange()
        end }
    end
    if withSpec then
        entries[1] = { name = function() return L.PICK_SPEC:format(Gear:SpecName(conf.spec)) end, click = function()
            conf.spec = (conf.spec + 1) % 3
            onChange()
        end }
    end
    Add("all", isSet and L.OTHER_PLACES or L.ALL_PLACES)
    local here, hereName = Gear:NotePlace()
    places = Gear:Places()
    -- shortcuts: mark / clear a whole group with one click
    local function Group(kind, name)
        entries[#entries + 1] = { name = name, on = function() return AllMarked(conf, kind, places) end, click = function()
            local mark = not AllMarked(conf, kind, places) or nil
            for _, p in ipairs(places) do
                if kind == nil or p.raid == (kind == "raids") then conf.places[p.id] = mark end
            end
            onChange()
        end }
    end
    if isSet then Group(nil, L.EVERY_PLACE) end
    Group("dungeons", L.ALL_DUNGEONS)
    Group("raids", L.ALL_RAIDS)
    if here then Add(here, L.THIS_PLACE:format(hereName)) end
    local raid
    for _, p in ipairs(places) do
        if p.raid ~= raid then
            raid = p.raid
            entries[#entries + 1] = { header = true, name = raid and L.RAIDS or L.DUNGEONS }
        end
        Add(p.id, p.name)
    end
    OpenPicker(owner, title, entries)
end

local function PlacesText(conf, allText, places)
    local t, groups, done = {}, {}, {}
    for _, g in ipairs({ { "dungeons", L.ALL_DUNGEONS }, { "raids", L.ALL_RAIDS } }) do
        if AllMarked(conf, g[1], places) then
            groups[#groups + 1] = g[2]
            for _, p in ipairs(places) do if p.raid == (g[1] == "raids") then done[p.id] = true end end
        end
    end
    if #groups == 2 then groups = { L.EVERY_PLACE } end
    for id in pairs(conf.places) do
        if id ~= "all" and not done[id] then t[#t + 1] = Gear:PlaceName(id) or ("#" .. id) end
    end
    table.sort(t)
    for i = #groups, 1, -1 do table.insert(t, 1, groups[i]) end
    if conf.places.all then table.insert(t, 1, allText) end
    if #t == 0 then return "|cffff8040" .. L.NO_PLACES .. "|r" end
    return "|cffb0b0b0" .. table.concat(t, ", ") .. "|r"
end

---------------------------------------------------------------------------
-- What the buttons do
---------------------------------------------------------------------------
local function RulePlaces(rule)
    PickPlaces(rule, rule, Gear:Name(rule.id, rule.link), false, Changed)
end

function ns:AddItem(link)
    local id = Gear.ID(link)
    if not id then return end
    if not Gear:Slots(id) then Say(L.NOT_GEAR:format(link)) return end
    local rule = Store:AddRule(id, link)
    if not rule then return end
    tab, slotSel = "items", nil
    offset = math.huge
    Refresh()
    RulePlaces(rule)     -- (an item without a place is not in use yet)
    return rule
end

local function AddFromCursor()
    if not GetCursorInfo then return false end
    local kind, _, link = GetCursorInfo()
    if kind ~= "item" or not link then return false end
    if ClearCursor then ClearCursor() end
    ns:AddItem(link)
    return true
end

-- Several items added at once: one choice of spec and places for all of them.
local function AddItems(items)
    local rules = {}
    for _, it in ipairs(items) do rules[#rules + 1] = Store:AddRule(it.id, it.link) end
    if #rules == 0 then return end
    offset = math.huge
    Changed()
    if #rules == 1 then RulePlaces(rules[1]) return end
    local conf = { spec = 0, places = {} }
    PickPlaces(conf, conf, L.N_ITEMS:format(#rules), false, function()
        for _, r in ipairs(rules) do
            r.spec, r.places = conf.spec, {}
            for p in pairs(conf.places) do r.places[p] = true end
        end
        Changed()
    end, true)
end

local function Fits(id, slot)
    for _, s in ipairs(Gear:Slots(id) or {}) do if s == slot then return true end end
    return false
end

-- What you wear, have in the bags and had in the bank, with check marks (only
-- what goes in the slot picked on the character, if any).
local function PickItems()
    if AddFromCursor() then return end
    local worn, bags, bank = Gear:Owned()
    local entries, all, sel, inList = {}, {}, {}, {}
    local c = Store:Char()
    for _, r in ipairs(c and c.rules or {}) do inList[r.id] = true end
    local function AllOn()
        local n = 0
        for _, it in ipairs(all) do
            if not inList[it.id] then n = n + 1; if not sel[it.id] then return false end end
        end
        return n > 0
    end
    entries[1] = { name = L.MARK_ALL, on = AllOn, click = function()
        local mark = not AllOn() or nil
        for _, it in ipairs(all) do if not inList[it.id] then sel[it.id] = mark end end
    end }
    local function Section(title, items, note)
        entries[#entries + 1] = { header = true, name = title }
        for _, it in ipairs(items or {}) do if not slotSel or Fits(it.id, slotSel) then
            all[#all + 1] = it
            entries[#entries + 1] = { link = it.link,
                name = "|T" .. Gear:Icon(it.id) .. ":16:16:0:0:64:64:5:59:5:59|t " .. it.link
                    .. (inList[it.id] and " |cff808080" .. L.IN_LIST .. "|r" or ""),
                on = function() return sel[it.id] end, click = function() sel[it.id] = not sel[it.id] or nil end }
        end end
        if note then entries[#entries + 1] = { name = "|cff808080" .. note .. "|r" } end
    end
    Section(L.SEC_WORN, worn)
    Section(L.SEC_BAGS, bags)
    Section(L.SEC_BANK, bank, not bank and L.BANK_UNSEEN or #bank == 0 and L.BANK_EMPTY or nil)
    OpenPicker("items", slotSel and Doll.SlotName(slotSel) or L.PICK_ITEMS, entries, {
        text = function()
            local n = 0
            for _ in pairs(sel) do n = n + 1 end
            return L.ADD_N:format(n), n > 0
        end,
        click = function()
            local items = {}
            for _, it in ipairs(all) do if sel[it.id] then items[#items + 1] = it end end
            AddItems(items)
        end })
end

local function Claim(id)
    for _, name in ipairs(Store:ClaimPlaces(id)) do Say(L.SET_MOVED:format(name)) end
end

local function SaveSet(name, id)
    if Gear.InCombat() then Say(L.IN_COMBAT) return end
    Gear:SaveSet(name, id)
    C_Timer.After(1, function()
        for _, s in ipairs(Gear:Sets()) do
            if s.name == name then
                Say(L.SET_SAVED:format(name))
                setSel = s.id
                -- the first set is the default one of the spec you are in
                local spec = Gear:Spec() or 0
                if (not id or Store:IsNew()) and Store:MakeDefault(s.id, s.name, spec) then Say(L.SET_DEFAULT:format(name, Gear:SpecName(spec))) end
                Changed()
                return
            end
        end
        Say(L.SET_FAILED:format(name))
    end)
end

local function AskUpdate(s) Dialog(L.ASK_UPDATE:format(s.name), false, nil, function() SaveSet(s.name, s.id) end) end

local function NewSet()
    -- (a name to start with, one no set has yet)
    local spec = Gear:Spec()
    local c, used = Store:Char(), {}
    for _, s in ipairs(Gear:Sets()) do used[s.name] = true end
    local base = spec and c and c.specNames[spec] or L.SET_NAME
    local first, n = base, 2
    while used[first] do first = base .. " " .. n; n = n + 1 end
    Dialog(L.ASK_SET, true, first, function(name)
        if name == "" then return end
        for _, s in ipairs(Gear:Sets()) do if s.name == name then AskUpdate(s) return end end
        SaveSet(name)
    end)
end

local function CycleSpec(e)
    if e.rule then
        e.rule.spec = (e.rule.spec + 1) % 3
    else
        local conf = Store:SetConf(e.set.id, e.set.name, true)
        conf.spec = (conf.spec + 1) % 3
        Claim(e.set.id)
    end
    Changed()
end

local function EditPlaces(e)
    if e.rule then RulePlaces(e.rule) return end
    local conf = Store:SetConf(e.set.id, e.set.name, true)
    PickPlaces(conf, conf, e.set.name, true, function() Claim(e.set.id); Changed() end)
end

-- The icon of a set: one of its items.
local function PickIcon(e)
    local s, entries, seen = e.set, {}, {}
    local now = s.icon
    for slot = 1, 19 do
        local id = s.items[slot]
        if id and not seen[id] then
            seen[id] = true
            local icon = Gear:Icon(id)
            entries[#entries + 1] = { link = "item:" .. id,
                name = function() return "|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t " .. Gear:Name(id) end,
                on = function() return icon == now end,
                click = function()
                    if Gear.InCombat() then Say(L.IN_COMBAT) return end
                    if Gear:SetIcon(s.id, s.name, icon) then now = icon; Refresh() end
                end }
        end
    end
    OpenPicker("icon", L.PICK_ICON:format(s.name), entries)
end

-- Where the items of a set are: function(id) -> text, at hand?, link
local function Finder()
    local worn, bags = {}, Gear:Bags()
    for _, w in pairs(Gear:Worn()) do worn[w.id] = w.link end
    local c = Store:Char()
    local bank = c and c.bank or {}
    return function(id)
        if worn[id] then return "|cff60ff60" .. L.IS_WORN .. "|r", true, worn[id] end
        if bags[id] then return "|cffffffff" .. L.IN_BAGS .. "|r", true, bags[id].link end
        if bank[id] then return "|cffffd100" .. L.IN_BANK .. "|r", false, bank[id] end
        return "|cffff6060" .. L.NOT_IN_BAGS .. "|r", false
    end
end

local function RowTip(owner, e)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if e.rule then
        pcall(GameTooltip.SetHyperlink, GameTooltip, e.rule.link or ("item:" .. e.rule.id))
    else
        GameTooltip:SetText(e.set.name, 1, 0.82, 0)
        local Where = Finder()
        for slot = 1, 19 do
            local id = e.set.items[slot]
            if id then GameTooltip:AddDoubleLine(Gear:Name(id), (Where(id)), 1, 1, 1) end
        end
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function BuildList()
    list = {}
    if tab == "sets" then
        for _, s in ipairs(Gear:Sets()) do list[#list + 1] = { set = s } end
    else
        local c = Store:Char()
        for _, r in ipairs(c and c.rules or {}) do
            if not slotSel or Fits(r.id, slotSel) then list[#list + 1] = { rule = r } end
        end
    end
end

-- The character: the set picked in the list, or what you wear with the number
-- of items of your list for each slot.
local function DrawDoll()
    local items = {}
    if tab == "sets" then
        local set
        for _, e in ipairs(list) do if e.set.id == setSel then set = e.set end end
        set = set or list[1] and list[1].set
        setSel = set and set.id
        if set then
            local Where = Finder()
            for slot, id in pairs(set.items) do
                local where, here, link = Where(id)
                items[slot] = { id = id, link = link, where = where, missing = not here }
            end
            local on = Check.IsOn(set, Gear:Worn())
            Doll:Draw(on and ("|cff40ff40" .. set.name .. " - " .. L.IS_WORN .. "|r") or set.name, items)
            return
        end
    end
    for slot, w in pairs(Gear:Worn()) do items[slot] = { id = w.id, link = w.link } end
    if tab == "items" then
        local c = Store:Char()
        for _, r in ipairs(c and c.rules or {}) do
            for _, slot in ipairs(Gear:Slots(r.id) or {}) do
                items[slot] = items[slot] or {}
                items[slot].count = (items[slot].count or 0) + 1
            end
        end
    end
    Doll:Draw(L.DOLL_WORN, items, tab == "items" and slotSel or nil, tab == "items" and L.SLOT_TIP or nil)
end

local function SelectSet(e)
    if e and e.set and setSel ~= e.set.id then setSel = e.set.id; Refresh() end
end

local function ClickSlot(slot)
    if AddFromCursor() or tab ~= "items" then return end
    slotSel = slotSel ~= slot and slot or nil
    offset = 0
    if pickOwner == "items" then ClosePicker() end
    Refresh()
end

function Refresh()
    if not frame or not frame:IsShown() then return end
    if tab == "sets" and not Gear:HasSets() then tab = "items" end
    BuildList()
    offset = math.max(0, math.min(offset, #list - ROWS))
    tabs.items:SetText(L.TAB_ITEMS)
    tabs.sets:SetText(L.TAB_SETS)
    tabs.sets:SetShown(Gear:HasSets())
    for k, b in pairs(tabs) do b.line:SetShown(k == tab) end
    DrawDoll()
    frame.head:SetText(L.TITLE)
    local spec = Gear:Spec()
    frame.specText:SetText(spec and L.SPEC_NOW:format(Gear:SpecName(spec)) or "")
    empty:SetShown(#list == 0)
    empty:SetText(tab == "sets" and L.EMPTY_SETS or slotSel and L.EMPTY_SLOT or L.EMPTY_ITEMS)
    frame.listHead:SetText(tab == "sets" and L.LIST_SETS or slotSel and L.LIST_SLOT:format(Doll.SlotName(slotSel)) or L.LIST_ITEMS)
    frame.more:SetText(#list > ROWS and L.SCROLL or "")
    mainButton:SetText(tab == "sets" and L.SAVE_WORN or L.ADD_ITEMS)
    dropText:SetText(tab == "sets" and L.HINT_SETS or L.HINT_ITEMS)
    local combat, places, worn = Gear.InCombat(), Gear:Places(), Gear:Worn()
    for i = 1, ROWS do
        local row, e = rows[i], list[i + offset]
        row.data = e
        row:SetShown(e ~= nil)
        if e then
            local conf, all
            if e.rule then
                conf, all = e.rule, L.ALL_PLACES
                row.icon:Item(e.rule.id)
                row.name:SetText(e.rule.link or Gear:Name(e.rule.id))
            else
                conf, all = Store:SetConf(e.set.id, e.set.name) or { spec = 0, places = {} }, L.OTHER_PLACES
                row.icon:Plain(e.set.icon or "Interface\\Icons\\INV_Chest_Plate06", true)
                row.name:SetText(e.set.name)
            end
            row.iconButton:SetShown(e.set ~= nil)
            row.sel:SetShown(e.set ~= nil and e.set.id == setSel)
            local on = e.set ~= nil and Check.IsOn(e.set, worn)
            row.on:SetShown(on)
            row.on.text:SetText(L.SET_ON)
            row.info:SetText(PlacesText(conf, all, places))
            row.spec:SetText(Gear:SpecName(conf.spec))
            row.places:SetText(L.PLACES)
            row.save:SetText(L.UPDATE)
            row.wear:SetText(L.WEAR)
            row.save:SetShown(e.set ~= nil)
            row.wear:SetShown(e.set ~= nil)
            row.del:SetShown(e.rule ~= nil)
            row.save:SetEnabled(not combat)
            row.wear:SetEnabled(not combat and not on)
        end
    end
    PickerRefresh()
end
ns.Refresh = function() Refresh() end

-- One redraw for a burst of events, only while the window is open.
local soon
local function RefreshSoon(dressed)
    if not (frame and frame:IsShown()) then return end
    if dressed then Doll:Character() end
    if soon then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = nil
        if perf then perf:Run("window", Refresh) else Refresh() end
    end)
end

local function Place()
    frame:ClearAllPoints()
    if settings.winPoint then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", settings.winPoint[1], settings.winPoint[2])
    else
        frame:SetPoint("CENTER", -130, 0)
    end
end

local function RowButton(row, w, onClick, tip)
    local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    b:SetSize(w, 20)
    b.themeAct = true          -- (a dim edge: it reads as a button on the row)
    b:SetScript("OnClick", function(_, button)
        local e = row.data
        if e then SelectSet(e); onClick(e, button) end
    end)
    if tip then
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L[tip], 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return b
end

local function Build()
    frame = CreateFrame("Frame", "MilkshaksonArmoryFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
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
        if l and t then settings.winPoint = { l * s, t * s } end
        Place()
    end)
    frame:SetScript("OnShow", function() Doll:Character(); Refresh() end)
    frame:SetScript("OnHide", ClosePicker)
    frame:SetScript("OnReceiveDrag", AddFromCursor)
    frame:SetScript("OnMouseUp", AddFromCursor)
    tinsert(UISpecialFrames, "MilkshaksonArmoryFrame")
    frame.head = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.head:SetPoint("TOPLEFT", 12, -10)
    ns.Theme:Skin(frame.head, "title")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() frame:Hide() end)
    -- title bar: [title] ... [theme] [gear] [x], centered on the close button
    local opt = CreateFrame("Button", "MilkshaksonArmoryOptionsButton", frame)
    opt:SetSize(20, 20)
    opt:SetPoint("RIGHT", close, "LEFT", -2, 0)
    opt:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    opt:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    opt:SetScript("OnClick", function() ns:OpenOptions() end)
    opt:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L.OPTIONS, 1, 1, 1); GameTooltip:Show() end)
    opt:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local theme = ns.Theme:Switch(frame)
    theme:SetPoint("RIGHT", opt, "LEFT", -6, 0)
    for i, key in ipairs({ "items", "sets" }) do
        local b = CreateFrame("Button", "MilkshaksonArmoryTab" .. key, frame, "UIPanelButtonTemplate")
        b:SetSize(120, 22)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 124, -32)
        b:SetScript("OnClick", function() tab = key; offset = 0; ClosePicker(); Refresh() end)
        b.line = b:CreateTexture(nil, "OVERLAY")       -- the open tab
        b.line:SetPoint("BOTTOMLEFT", 2, 0)
        b.line:SetPoint("BOTTOMRIGHT", -2, 0)
        b.line:SetHeight(2)
        ns.Theme:Skin(b.line, "accent")
        tabs[key] = b
    end
    frame.specText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.specText:SetPoint("TOPRIGHT", -14, -37)
    Doll:Build(frame, ClickSlot, AddFromCursor):SetPoint("TOPLEFT", 10, -62)
    frame.listHead = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.listHead:SetPoint("TOPLEFT", LIST_X + 2, -65)
    frame.listHead:SetWidth(LIST_W - 120)
    frame.listHead:SetJustifyH("LEFT")
    frame.listHead:SetWordWrap(false)
    frame.more = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.more:SetPoint("TOPRIGHT", -12, -65)
    empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("TOPLEFT", LIST_X + 6, -92)
    empty:SetWidth(LIST_W - 12)
    empty:SetJustifyH("LEFT")
    for i = 1, ROWS do
        local row = CreateFrame("Frame", "MilkshaksonArmoryRow" .. i, frame, "BackdropTemplate")
        row:SetSize(LIST_W, ROW_H)
        row:SetPoint("TOPLEFT", LIST_X, -84 - (i - 1) * (ROW_H + 6))
        if row.SetBackdrop then
            row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        end
        ns.Theme:Skin(row, "box")
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self) if self.data then RowTip(self, self.data) end end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnReceiveDrag", AddFromCursor)
        row:SetScript("OnMouseUp", function(self) if not AddFromCursor() then SelectSet(self.data) end end)
        row.sel = row:CreateTexture(nil, "ARTWORK")    -- the set on the character
        row.sel:SetPoint("TOPLEFT", 2, -2)
        row.sel:SetPoint("BOTTOMLEFT", 2, 2)
        row.sel:SetWidth(3)
        ns.Theme:Skin(row.sel, "accent")
        -- the set you are wearing: green card with a check mark
        row.on = CreateFrame("Frame", nil, row, "BackdropTemplate")
        row.on:SetAllPoints()
        if row.on.SetBackdrop then
            row.on:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
            row.on:SetBackdropColor(0.1, 0.8, 0.2, 0.14)
            row.on:SetBackdropBorderColor(0.25, 0.9, 0.3, 1)
        end
        row.on.text = row.on:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.on.text:SetPoint("TOPRIGHT", -9, -7)
        row.on.text:SetTextColor(0.25, 1, 0.25)
        row.on.mark = row.on:CreateTexture(nil, "OVERLAY")
        row.on.mark:SetSize(18, 18)
        row.on.mark:SetPoint("RIGHT", row.on.text, "LEFT", -4, 0)
        row.on.mark:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        row.icon = Doll.Icon(row, 44)
        row.icon.edge:SetPoint("LEFT", 9, 0)
        row.iconButton = CreateFrame("Button", nil, row)      -- (sets only)
        row.iconButton:SetAllPoints(row.icon.edge)
        row.iconButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        row.iconButton:SetScript("OnClick", function()
            local e = row.data
            if e and e.set then SelectSet(e); PickIcon(e) end
        end)
        row.iconButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L.ICON_TIP, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row.iconButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- (a width, not a RIGHT anchor: that one would also move the text up / down)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", 61, -6)
        row.name:SetWidth(LIST_W - 61 - 34)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", 61, -22)
        row.info:SetWidth(LIST_W - 61 - 10)
        row.info:SetJustifyH("LEFT")
        row.info:SetWordWrap(false)
        row.del = RowButton(row, 24, function(e)
            Dialog(L.ASK_DELETE:format(Gear:Name(e.rule.id, e.rule.link)), false, nil, function()
                Store:RemoveRule(e.rule)
                if pickOwner == e.rule then ClosePicker() end
                Changed()
            end)
        end, "DELETE_TIP")
        row.del:SetText("x")
        row.del:SetPoint("TOPRIGHT", -4, -4)
        -- what it is for on the left, what to do with it on the right
        row.spec = RowButton(row, 100, CycleSpec, "SPEC_TIP")
        row.spec:SetPoint("BOTTOMLEFT", 59, 5)
        row.places = RowButton(row, 80, EditPlaces, "PLACES_TIP")
        row.places:SetPoint("LEFT", row.spec, "RIGHT", 4, 0)
        row.wear = RowButton(row, 76, function(e)
            if not Gear:WearSet(e.set.id, SwapDone) then Say(L.IN_COMBAT) end
        end)
        row.wear:SetPoint("BOTTOMRIGHT", -5, 5)
        row.save = RowButton(row, 80, function(e) AskUpdate(e.set) end, "UPDATE_TIP")
        row.save:SetPoint("RIGHT", row.wear, "LEFT", -4, 0)
        rows[i] = row
    end
    mainButton = CreateFrame("Button", "MilkshaksonArmoryAdd", frame, "UIPanelButtonTemplate")
    mainButton:SetSize(190, 22)
    mainButton:SetPoint("BOTTOMLEFT", 10, 10)
    mainButton:SetScript("OnClick", function() if tab == "sets" then NewSet() else PickItems() end end)
    mainButton:SetScript("OnReceiveDrag", AddFromCursor)
    dropText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    dropText:SetPoint("LEFT", mainButton, "RIGHT", 10, 0)
    dropText:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
    dropText:SetJustifyH("LEFT")
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 2; Refresh() end)
    ns.Theme:Skin(frame, "window", 0)
    ns.Theme:Skin(frame, "tree")
    frame:Hide()
    Place()
end

function ns:Toggle(show)
    if not frame then return end
    if show == nil then show = not frame:IsShown() end
    -- Above the Settings window when opened from Options (it is HIGH strata).
    local onTop = SettingsPanel and SettingsPanel:IsShown()
    frame:SetFrameStrata(onTop and "DIALOG" or "MEDIUM")
    if show then
        frame:Raise()
        -- nothing set up yet: start with saving what you wear
        if not frame:IsShown() and Gear:HasSets() and Store:IsNew() then tab, offset = "sets", 0 end
    end
    frame:SetShown(show)
end

function ns:ResetPositions()
    settings.winPoint = nil
    if frame then Place() end
    Alert:ResetPosition()
    Say(L.RESET)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
local snapGen = 0
local bankOpen, bankGen = false, 0

-- (many slots change at once: one look for all of them, only while it is open)
local function BankSoon()
    bankGen = bankGen + 1
    local mine = bankGen
    C_Timer.After(0.5, function()
        if mine ~= bankGen or not bankOpen then return end
        if perf then perf:Run("bank", Gear.ScanBank, Gear) else Gear:ScanBank() end
    end)
end

-- (a two-hander changes two slots, one event each: look once, a moment later)
local function SnapshotSoon()
    snapGen = snapGen + 1
    local mine = snapGen
    C_Timer.After(1, function() if mine == snapGen then Gear:Snapshot() end end)
end

ev:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        Store:Init()
        settings = Store:Settings()
        ns:ApplyLocale(settings.locale)
        ns.Theme:Init(settings)
        Build()
        for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ACTIVE_TALENT_GROUP_CHANGED",
            "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE_DELAYED", "ITEM_DATA_LOAD_RESULT" }) do
            pcall(self.RegisterEvent, self, e)
        end
        -- (timed: MilkshaksonArmoryDB.perf, to find lag)
        perf = MilkshaksonUI and MilkshaksonUI.Perf and MilkshaksonUI:Perf()
        if perf then perf:Attach(Store:DB()) end
        ns:BuildOptions(settings)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        SnapshotSoon()
        Queue(3)          -- (items and names are not all there at once)
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        Refresh()
        Queue(1)
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        Gear:OnEquipped((...))
        RefreshSoon(true)
        SnapshotSoon()
        if Gear:Place() and not Gear:Swapping() then Queue(0.7) end
    elseif event == "EQUIPMENT_SETS_CHANGED" then
        local ids = {}
        for _, s in ipairs(Gear:Sets()) do ids[s.id] = true end
        Store:PruneSets(ids)
        Refresh()
    elseif event == "BANKFRAME_OPENED" then
        bankOpen = true
        BankSoon()
    elseif event == "BANKFRAME_CLOSED" then
        bankOpen = false
    elseif event == "BAG_UPDATE_DELAYED" then
        if bankOpen then BankSoon() end
        RefreshSoon()
    elseif event == "ITEM_DATA_LOAD_RESULT" then
        if Gear:Loaded((...)) then RefreshSoon() end
    elseif event == "EQUIPMENT_SWAP_FINISHED" then
        Gear:OnSetDone()
    elseif event == "PLAYER_REGEN_DISABLED" then
        Alert:OnCombat(true)
        Refresh()
    elseif event == "PLAYER_REGEN_ENABLED" then
        Alert:OnCombat(false)
        if pending then Queue(1) end
        Refresh()
    end
end)

SLASH_MILKSHAKSONARMORY1 = "/arm"
SLASH_MILKSHAKSONARMORY2 = "/marm"
SLASH_MILKSHAKSONARMORY3 = "/armory"
SLASH_MILKSHAKSONARMORY4 = "/marmory"
SlashCmdList.MILKSHAKSONARMORY = function(msg)
    msg = strtrim((msg or ""):lower())
    if msg == "" or msg == "show" then
        ns:Toggle()
    elseif msg == "config" or msg == "options" then
        ns:OpenOptions()
    elseif msg == "test" then
        Alert:Test()
    elseif msg == "reset" then
        ns:ResetPositions()
    elseif msg:match("^lang") then
        local arg = strtrim(msg:sub(5))
        if arg == "" or arg == "auto" then settings.locale = nil else
            for c in pairs(ns.Locales) do if c:lower() == arg then settings.locale = c end end
        end
        local code = ns:ApplyLocale(settings.locale)
        Say(L.LANG_SET:format(ns.Locales[code]._name, code))
        Refresh()
    else
        Say(L.HELP1)
        Say(L.HELP2)
    end
end

function MilkshaksonArmory_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then ns:OpenOptions() else ns:Toggle() end
end
