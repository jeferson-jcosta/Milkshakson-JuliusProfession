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
                            diff = e.diff, char = char }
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
    local ok, lines = pcall(U.Lines, U, ItemID(tt, data))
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
