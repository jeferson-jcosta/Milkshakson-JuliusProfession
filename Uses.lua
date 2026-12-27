-- "Used in": hovering an item shows the recipes that take it as a material,
-- from the recipe lists Julius keeps of each profession you opened (db.snaps,
-- per character; the game only gives recipes while a profession is open).
-- Your own recipes first (learned ones green with a check, the quantity coloured
-- by how much skill they still give), then
-- your other characters'. Option db.tooltipUses (on).
local _, ns = ...
local U = {}
ns.Uses = U

local MAX_LINES = 6
local COL = { [0] = "ff8040", [1] = "ffff00", [2] = "40c040", [3] = "808080" }
local LEARNED = "40ff40"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "
local issecret = function(v) local f = issecretvalue return f ~= nil and f(v) or false end

local index, dirty = nil, true
function U:Dirty() dirty = true end

-- itemID -> { { prof, name, qty, learned, diff, char }, ... }
function U:Index()
    if index and not dirty then return index end
    index, dirty = {}, false
    local db = ns.db
    for char, profs in pairs(db and type(db.snaps) == "table" and db.snaps or {}) do
        -- a profession may be kept twice, under its name in two game languages:
        -- newest (or higher skill) first, a recipe id only once per character
        local order = {}
        for prof, s in pairs(type(profs) == "table" and profs or {}) do
            if type(s) == "table" then order[#order + 1] = { prof = prof, s = s } end
        end
        table.sort(order, function(a, b)
            local at, bt = tonumber(a.s.t) or 0, tonumber(b.s.t) or 0
            if at ~= bt then return at > bt end
            local ak, bk = tonumber(a.s.skill) or 0, tonumber(b.s.skill) or 0
            if ak ~= bk then return ak > bk end
            return tostring(a.prof) < tostring(b.prof)
        end)
        local seen = {}
        for _, o in ipairs(order) do
            local prof, s = o.prof, o.s
            for _, e in ipairs(s.list or {}) do
                local dup = e.id and seen[e.id]
                if e.id then seen[e.id] = true end
                if type(e.reagents) == "table" and not e.skip and not dup then
                    for _, g in ipairs(e.reagents) do
                        local t = index[g.itemID]
                        if not t then t = {}; index[g.itemID] = t end
                        t[#t + 1] = { prof = s.name or prof, name = e.name, qty = g.qty, learned = e.learned,
                            diff = e.diff, char = char, output = e.output }
                    end
                end
            end
        end
    end
    return index
end

-- the recipes using an item, this character's first: learned before unlearned,
-- more skill first (orange, yellow, green, grey), then by name
function U:For(itemID)
    local list = itemID and self:Index()[itemID]
    if not list then return {} end
    local me = ns.CharKey and ns.CharKey()
    local out = {}
    for _, r in ipairs(list) do out[#out + 1] = r end
    table.sort(out, function(a, b)
        local am, bm = a.char == me, b.char == me
        if am ~= bm then return am end
        if a.prof ~= b.prof then return a.prof < b.prof end
        if (a.learned and true or false) ~= (b.learned and true or false) then return a.learned and true or false end
        local ad, bd = tonumber(a.diff) or 9, tonumber(b.diff) or 9
        if ad ~= bd then return ad < bd end
        return a.name < b.name
    end)
    return out
end

-- What the made item gives, short ("+6 Sta +6 Spi"), from the game:
-- equipment = the item's stats (GetItemStats); food, potions, elixirs = the
-- numbers next to a stat name in its use effect (the game's own text, parsed
-- with the game's stat names). Labels in the addon's language. Cached per item;
-- nothing cached while the game has not loaded the item/spell yet.
local STAT_KEYS = {   -- GetItemStats key -> our label key
    ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
    ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", ITEM_MOD_SPELL_POWER_SHORT = "SP",
    ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_HIT_RATING_SHORT = "HIT",
    ITEM_MOD_HASTE_RATING_SHORT = "HASTE",
}
local ORDER = { "STR", "AGI", "STA", "INT", "SPI", "SP", "SD", "HEAL", "AP", "CRIT", "HIT", "HASTE", "XP", "HP", "MP" }
local PERCENT = { XP = true }
-- effect words the game has no global for, per game language (only to read the game's text)
local PHRASES = {
    enUS = { SD = { "spell damage" }, HEAL = { "healing" }, XP = { "experience" }, CRIT = { "critical strike" } },
    ptBR = { SD = { "dano mágico" }, HEAL = { "cura" }, XP = { "experiência" }, CRIT = { "acerto crítico" } },
}
PHRASES.enGB = PHRASES.enUS
PHRASES.ptPT = PHRASES.ptBR
-- the game's stat names, only to read the game's effect text (HP/MP: food and drink)
local TEXT_NAMES = { STR = "SPELL_STAT1_NAME", AGI = "SPELL_STAT2_NAME", STA = "SPELL_STAT3_NAME",
    INT = "SPELL_STAT4_NAME", SPI = "SPELL_STAT5_NAME", SP = "ITEM_MOD_SPELL_POWER_SHORT",
    AP = "ITEM_MOD_ATTACK_POWER_SHORT", HP = "HEALTH", MP = "MANA" }
local effects = {}

local function Format(vals)
    local L, out = ns.L, {}
    for _, k in ipairs(ORDER) do
        if vals[k] and vals[k] ~= 0 then
            out[#out + 1] = (vals[k] > 0 and "+" or "") .. vals[k] .. (PERCENT[k] and "%" or "") .. " " .. (L["STAT_" .. k] or k)
        end
    end
    return #out > 0 and table.concat(out, " ") or false
end

-- a number as the game writes it: "1.054" / "1,054" (thousands) -> 1054
local function Numbers(s) -- in order of position
    local t, i = {}, 1
    while true do
        local a, b = s:find("%d[%d%.,]*", i)
        if not a then break end
        local txt = s:sub(a, b):gsub("[%.,]+$", "")
        t[#t + 1] = tonumber((txt:gsub("[%.,]", "")))
        i = b + 1
    end
    return t
end

-- numbers in the effect text: for each stat name, the nearest number before it
-- in the same sentence ("gain 6 Stamina and Spirit"), else the first after it.
-- Sentences end at ". " (a dot inside "1.054" is not an end); the first value wins.
-- A-Z only: the C lower() can break accented UTF-8 letters on some systems
local function Lower(s) return (s:gsub("[A-Z]", string.lower)) end

function U.ParseEffect(text)
    if type(text) ~= "string" or text == "" or (issecret(text)) then return nil end
    local vals, any = {}, false
    local words = {} -- { key, text } : the game's names, then our own words for this game language
    for k, g in pairs(TEXT_NAMES) do
        local name = rawget(_G, g)
        if type(name) == "string" and name ~= "" then words[#words + 1] = { k, Lower(name) } end
    end
    for k, list in pairs(PHRASES[GetLocale and GetLocale() or "enUS"] or PHRASES.enUS) do
        for _, w in ipairs(list) do words[#words + 1] = { k, w } end
    end
    for sentence in (Lower(text) .. " "):gsub("%.%s", "\n"):gmatch("[^\n]+") do
        for _, w in ipairs(words) do
            local k = w[1]
            local p = sentence:find(w[2], 1, true)
            if p and not vals[k] then
                local before = Numbers(sentence:sub(1, p - 1))
                local n = before[#before] or Numbers(sentence:sub(p))[1]
                if n then vals[k] = n; any = true end
            end
        end
    end
    return any and vals or nil
end

function U.Effect(itemID)
    itemID = tonumber(itemID)
    if not itemID then return nil end
    if effects[itemID] ~= nil then return effects[itemID] or nil end
    local info = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    local okI, name = false, nil
    if info then okI, name = pcall(info, itemID) end
    if not (okI and name) then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
        return nil -- not loaded yet: next hover
    end
    local link = "item:" .. itemID
    local vals = {}
    local get = (C_Item and C_Item.GetItemStats) or rawget(_G, "GetItemStats")
    local ok, stats = false, nil
    if get then ok, stats = pcall(get, link) end
    if ok and type(stats) == "table" then
        for key, v in pairs(stats) do
            local k = STAT_KEYS[key]
            if k and tonumber(v) then vals[k] = (vals[k] or 0) + tonumber(v) end
        end
    end
    if not next(vals) then
        local gs = (C_Item and C_Item.GetItemSpell) or rawget(_G, "GetItemSpell")
        local sid
        if gs then local okS, _, id = pcall(gs, itemID); sid = okS and id or nil end
        if sid then
            local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(sid)
            if not desc or desc == "" then
                if C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, sid) end
                return nil -- the game loads it: next hover
            end
            vals = U.ParseEffect(desc) or {}
        end
    end
    effects[itemID] = Format(vals)
    return effects[itemID] or nil
end

local function Short(char)
    return (tostring(char):match("^([^%-]+)")) or tostring(char)
end

-- lines for the tooltip: { left, right } ...
function U:Lines(itemID)
    local L = ns.L
    local list = self:For(itemID)
    if #list == 0 then return nil end
    local me = ns.CharKey and ns.CharKey()
    local lines, lastHead = {}, nil
    for i, r in ipairs(list) do
        if #lines >= MAX_LINES then
            lines[#lines + 1] = { "|cff9d9d9d" .. L.USES_MORE:format(#list - i + 1) .. "|r" }
            break
        end
        local head = r.prof .. (r.char ~= me and (" (" .. Short(r.char) .. ")") or "")
        -- learned by this character: green with a check; the skill colour goes to the quantity
        local mine = r.char == me and r.learned
        local name = mine and (CHECK .. "|cff" .. LEARNED .. r.name .. "|r") or ("|cff9d9d9d" .. r.name .. "|r")
        if r.char == me and not r.learned then name = name .. " |cff9d9d9d" .. L.USES_UNLEARNED .. "|r" end
        local okE, eff = pcall(U.Effect, r.output)
        if okE and eff then name = name .. " |cff1eff00" .. eff .. "|r" end
        local qty = "x" .. r.qty
        if mine and COL[tonumber(r.diff)] then qty = "|cff" .. COL[tonumber(r.diff)] .. qty .. "|r" end
        lines[#lines + 1] = { (head ~= lastHead and ("|cffffd100" .. head .. ":|r ") or "   ") .. name, qty }
        lastHead = head
    end
    return lines
end

local function ItemID(tt, data)
    local id = data and data.id
    if (not id or issecret(id)) and tt and tt.GetItem then
        local ok, _, link = pcall(tt.GetItem, tt)
        id = ok and link and not issecret(link) and tonumber(link:match("item:(%d+)")) or nil
    end
    if issecret(id) then return nil end
    return tonumber(id)
end

-- Only lines are added. Never tt:Show() here: this runs inside the game's own
-- tooltip code (a bag slot's OnEnter); calling Show from it tainted the bag
-- button, and the next click on a bag item was blocked ("Milkshakson-
-- JuliusProfession tried to call a protected function", 0.4.0). The game
-- sizes and shows the tooltip itself after the post-calls.
function U.OnTooltip(tt, data)
    local db = ns.db
    if not db or db.tooltipUses == false or not tt or not tt.AddLine then return end
    if tt.IsForbidden and tt:IsForbidden() then return end
    if InCombatLockdown and InCombatLockdown() then return end -- nothing of ours near protected code in combat
    local id = ItemID(tt, data)
    -- marked in "Sell at a vendor" (Sell.lua)
    if ns.Sell and ns.Sell:Marked(id) then
        tt:AddLine("|cff33ff99Julius|r: |TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t " .. ns.L.SELL_MARKED_TT, 1, 0.82, 0)
    end
    if ns.Keep and ns.Keep:Marked(id) then tt:AddLine("|cff33ff99Julius|r: " .. ns.L.KEEP_MARKED_TT, 1, 0.82, 0) end
    local ok, lines = pcall(U.Lines, U, id)
    if not ok or not lines then return end
    tt:AddLine(" ")
    tt:AddLine("|cff33ff99Julius|r: " .. ns.L.USES_TITLE)
    for _, l in ipairs(lines) do
        if l[2] and tt.AddDoubleLine then tt:AddDoubleLine(l[1], l[2], 1, 1, 1, 0.7, 0.7, 0.7)
        else tt:AddLine(l[1]) end
    end
end

-- the game's tooltip processor (modern client); the old script as fallback
local hooked = false
function U:Hook()
    if hooked then return end
    hooked = true
    local P = rawget(_G, "TooltipDataProcessor")
    local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if P and P.AddTooltipPostCall and itemType then
        P.AddTooltipPostCall(itemType, function(tt, data) U.OnTooltip(tt, data) end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt) U.OnTooltip(tt) end)
        if ItemRefTooltip then pcall(ItemRefTooltip.HookScript, ItemRefTooltip, "OnTooltipSetItem", function(tt) U.OnTooltip(tt) end) end
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        U:Hook()
        if ns.LocalizeSnaps then pcall(ns.LocalizeSnaps, ns) end -- recipe names in the game's language
    end
    dirty = true
end)
