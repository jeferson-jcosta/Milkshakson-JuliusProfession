-- Options panel: Options > AddOns > Milkshakson > Julius Profession
local _, ns = ...
local L = ns.L

function ns:BuildOptions(db)
    local UI = MilkshaksonUI
    if not UI then return end
    local R = function() if ns.Refresh then ns.Refresh() end end

    local root = UI:NewPanel("Julius Profession", L.CFG_DESC)
    if UI.FairPlay then UI:FairPlay(root, ns.localeCode) end -- fair play notice (all Milkshakson addons)
    -- settings grouped in tabs (lib v16; older lib: one long page with sections)
    local function Tab(name, section)
        if UI.Tab then return UI:Tab(root, name) end
        UI:Section(root, section or name)
        return root
    end

    local p = Tab(L.CFG_WINDOW)
    UI:Check(p, L.CFG_AUTOSHOW, nil, function() return db.autoShow end, function(v) db.autoShow = v; R() end)
    UI:Check(p, L.CFG_OPENPROF, L.CFG_OPENPROF_TIP, function() return db.openWithProf end, function(v) db.openWithProf = v; R() end)
    UI:Check(p, L.CFG_ATTACH, L.CFG_ATTACH_TIP, function() return db.attach end, function(v) db.attach = v; R() end)
    UI:Note(p, L.CFG_THEME)
    UI:Radio(p, { { "auto", L.CFG_THEME_AUTO }, { "alliance", L.CFG_THEME_ALLIANCE }, { "horde", L.CFG_THEME_HORDE } },
        function() return db.theme or "auto" end, function(v) db.theme = v; ns.Theme:Apply() end)
    UI:Buttons(p, { { L.CFG_RESET, function() SlashCmdList.JULIUSPROFESSION("reset") end },
        { L.CFG_UNQUIET, function() wipe(db.quietProf); R() end } })
    UI:Buttons(p, { { L.CFG_SELL, function() if ns.Sell then ns.Sell:Toggle() end end },
        { L.CFG_ALTS, function() if ns.Alts then ns.Alts:Toggle() end end } })
    UI:Buttons(p, { { L.KEEP_TITLE, function() if ns.Keep then ns.Keep:Toggle() end end } })

    p = Tab(L.CFG_LIST)
    UI:Check(p, L.CFG_CHEAPEST, L.CFG_CHEAPEST_TIP, function() return db.cheapest end, function(v) db.cheapest = v; R() end)
    UI:Check(p, L.CFG_RICH, L.CFG_RICH_TIP, function() return db.rich end, function(v) db.rich = v; R() end)
    UI:Check(p, L.CFG_YELLOW, nil, function() return db.yellow end, function(v) db.yellow = v; R() end)
    UI:Check(p, L.CFG_GREEN, nil, function() return db.green end, function(v) db.green = v; R() end)
    UI:Check(p, L.CFG_BANK, nil, function() return db.bank end, function(v) db.bank = v; R() end)
    UI:Check(p, L.CFG_TRAINER, nil, function() return db.trainer end, function(v) db.trainer = v; R() end)

    p = Tab(L.TAB_EXTRAS, L.CFG_FAV)
    if UI.Tab then UI:Section(p, L.CFG_FAV) end
    UI:Check(p, L.CFG_FAV_ON, L.CFG_FAV_TIP, function() return db.favAlert end, function(v) db.favAlert = v end)
    UI:Check(p, L.CFG_FAV_SCREEN, nil, function() return db.favScreen end, function(v) db.favScreen = v end)
    UI:Buttons(p, { { L.CFG_FAV_TEST, function() if ns.Fav then ns.Fav:Test() end end } })

    UI:Section(p, L.CFG_USES)
    UI:Check(p, L.CFG_USES_ON, L.CFG_USES_TIP, function() return db.tooltipUses end, function(v) db.tooltipUses = v end)

    p = Tab(L.TAB_GENERAL, L.CFG_HOW)
    if UI.Tab then UI:Section(p, L.CFG_HOW) end
    UI:Note(p, L.CFG_HOW_NOTE)

    UI:Section(p, L.CFG_LANGUAGE)
    UI:Language(p, ns, db, R)
    UI:Buttons(p, { { L.WHATS_NEW, function() if ns.ShowWhatsNew then ns:ShowWhatsNew(true) end end } })

    UI:Support(p)

    ns.optionsPanel = root
    ns.optionsCategory = UI:Register(root, "Julius Profession")
end

function ns:OpenOptions()
    if MilkshaksonUI then MilkshaksonUI:Open(ns.optionsCategory) end
end
