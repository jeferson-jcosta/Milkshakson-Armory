-- Release notes shown once after an update (MilkshaksonUI:WhatsNew) and by the
-- "What's new" button in Options. Newest first; en = English, pt = Portuguese.
-- At each release: add the new version on top (from CHANGELOG.md).
local ADDON, ns = ...

ns.NOTES = {
    { v = "0.1.0",
      en = {
        "**Welcome to Armory!** The right gear for each dungeon and raid.",
        "**Items:** `/arm`, drag an item to the window and mark the places and the spec it is for. Several at once: mark them in the list (worn, bags, bank).",
        "**Sets:** the game's own equipment sets, each with its places and spec, plus a default one.",
        "**Warning when you walk in:** wrong item worn, right one left in the bags, or the set not all on. **Swap** fixes it with one click, out of combat.",
        "Try the warning with `/arm test`.",
      },
      pt = {
        "**Bem-vindo ao Armory!** O equipamento certo para cada masmorra e raide.",
        "**Itens:** `/arm`, arraste um item para a janela e marque os lugares e a spec para os quais ele serve. Vários de uma vez: marque na lista (equipados, bolsas, banco).",
        "**Conjuntos:** os conjuntos do próprio jogo, cada um com seus lugares e spec, e um padrão.",
        "**Aviso ao entrar:** item errado equipado, o certo esquecido na bolsa ou conjunto incompleto. **Trocar** resolve com um clique, fora de combate.",
        "Teste o aviso com `/arm test`.",
      } },
}

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "?"
end

function ns:ShowWhatsNew(force)
    local UI = MilkshaksonUI
    if not (UI and UI.WhatsNew) then return end
    UI:WhatsNew({ title = "Armory", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), notes = ns.NOTES,
        db = MilkshaksonArmoryDB and MilkshaksonArmoryDB.settings, lang = ns.localeCode, force = force })
end

-- Options > About: the addon's description (About.lua, same text as the README / CurseForge page)
function ns:ShowAbout()
    local UI = MilkshaksonUI
    if not (UI and UI.About and ns.ABOUT) then return end
    UI:About({ title = "Armory", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), about = ns.ABOUT, lang = ns.localeCode })
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    f:UnregisterAllEvents()
    ns:ShowWhatsNew(false)
end)
