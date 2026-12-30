-- Options panel: Options > AddOns > Milkshakson > Armory
local _, ns = ...
local L = ns.L

function ns:BuildOptions(db)
    local UI = MilkshaksonUI
    if not UI then return end
    local R = function() if ns.Refresh then ns.Refresh() end end

    local root = UI:NewPanel("Armory", L.CFG_DESC)
    if UI.FairPlay then UI:FairPlay(root, ns.localeCode) end -- fair play notice (all Milkshakson addons)

    local function Check(p, label, key, tip)
        UI:Check(p, label, tip, function() return db[key] end, function(v) db[key] = v; ns.Changed() end)
    end

    local p = UI:Tab(root, L.CFG_ALERTS)
    Check(p, L.CFG_WRONG, "warnWrong", L.CFG_WRONG_TIP)
    Check(p, L.CFG_BRING, "warnBring", L.CFG_BRING_TIP)
    Check(p, L.CFG_SETS, "warnSets", L.CFG_SETS_TIP)
    UI:Section(p, L.CFG_WHERE)
    Check(p, L.DUNGEONS, "inDungeons")
    Check(p, L.RAIDS, "inRaids")
    UI:Section(p, L.CFG_ALERT)
    UI:Check(p, L.CFG_SOUND, nil, function() return db.sound end, function(v) db.sound = v end)
    UI:Buttons(p, {
        { L.CFG_TEST, function() ns.Alert:Test() end },
        { L.CFG_RESET, function() ns:ResetPositions() end },
    })

    p = UI:Tab(root, L.CFG_GEAR)
    UI:Note(p, L.CFG_HOW)
    UI:Buttons(p, { { L.CFG_OPEN, function() ns:Toggle(true) end } })
    UI:Section(p, L.CFG_SPECS)
    UI:Note(p, L.CFG_SPECS_NOTE)
    UI:Buttons(p, {
        { L.CFG_SPEC_N:format(1), function() ns:AskSpecName(1) end },
        { L.CFG_SPEC_N:format(2), function() ns:AskSpecName(2) end },
    })

    p = UI:Tab(root, L.TAB_GENERAL)
    UI:Buttons(p, { { L.ABOUT, function() ns:ShowAbout() end }, { L.WHATS_NEW, function() ns:ShowWhatsNew(true) end } })
    UI:Section(p, L.CFG_LOOK)
    UI:Note(p, L.CFG_THEME)
    UI:Radio(p, { { "auto", L.CFG_THEME_AUTO }, { "alliance", L.CFG_THEME_ALLIANCE }, { "horde", L.CFG_THEME_HORDE } },
        function() return db.theme or "auto" end, function(v) db.theme = v; ns.Theme:Apply() end)
    UI:Section(p, L.CFG_LANGUAGE)
    UI:Language(p, ns, db, R)
    UI:Support(p)

    ns.optionsPanel = root
    ns.optionsCategory = UI:Register(root, "Armory")
end

function ns:OpenOptions()
    if MilkshaksonUI then MilkshaksonUI:Open(ns.optionsCategory) end
end
