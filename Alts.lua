-- "For your characters": what your OTHER characters can make for each of your
-- characters - gear that beats what that character wears (item level in that
-- slot, its level, a kind of armor/weapon it already uses) and the best
-- potion / elixir / food of each kind for its level - and whether the
-- materials are there: the crafter has them, another character has them
-- (send by mail), a vendor sells what is missing (price), or what is missing.
-- All from the game: recipes from db.snaps (kept when each character opened
-- its profession), item data from GetItemInfo, and per character
-- (db.chars[key], saved while you play it): level, item level per equipped
-- slot, the armor/weapons it wears, and how many of each recipe material it
-- holds (bags + bank). A character shows up after you log in on it once.
local _, ns = ...
local L = ns.L
local A = {}
ns.Alts = A

local W, H = 380, 460
local TOP, ROW = 30, 40
local GEAR_PER_SLOT, CONSUMABLES = 2, 8
local QCOL = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "
local MAIL = "|TInterface\\MailFrame\\UI-MailIcon:0|t "
local COIN = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t "

local P = MilkshaksonUI and MilkshaksonUI.Perf and MilkshaksonUI:Perf()
local function Run(name, fn, ...)
    if P then return P:Run(name, fn, ...) end
    return fn(...)
end
local Call = function(f, ...) if type(f) ~= "function" then return nil end local ok, a, b, c, d, e, g, h = pcall(f, ...) if ok then return a, b, c, d, e, g, h end end

-- equip slot(s) of an item kind; rings and trinkets: the weaker of the two
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}
local ARMOR_SLOTS = { 1, 3, 5, 6, 7, 8, 9, 10 }   -- the slots that tell cloth / leather / mail / plate

local function Instant(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or rawget(_G, "GetItemInfoInstant")
    local _, _, _, equipLoc, icon, classID, subID = Call(f, id)
    return equipLoc, icon, classID, subID
end

-- quality, item level, required level (nil while the game has not loaded it)
local function Info(id)
    local f = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    local name, link, quality, ilvl, minLevel = Call(f, id)
    if not name then
        if C_Item and C_Item.RequestLoadItemDataByID then Call(C_Item.RequestLoadItemDataByID, id) end
        return nil
    end
    local d = C_Item and C_Item.GetDetailedItemLevelInfo and Call(C_Item.GetDetailedItemLevelInfo, link or id)
    return name, quality, tonumber(d) or tonumber(ilvl) or 0, tonumber(minLevel) or 0
end

local function DB()
    local db = ns.db
    if db and type(db.chars) ~= "table" then db.chars = {} end
    return db
end

local function Short(key) return (tostring(key):match("^([^%-]+)")) or tostring(key) end
A.Short = Short

---------------------------------------------------------------------------
-- What this character is: level, equipped item levels, kinds worn, stock
---------------------------------------------------------------------------
function A:Record()
    local db = DB()
    if not db or not ns.CharKey then return end
    local key = ns.CharKey()
    local c = db.chars[key] or {}
    db.chars[key] = c
    c.level = UnitLevel and UnitLevel("player") or c.level
    c.class = UnitClass and select(2, UnitClass("player")) or c.class
    c.t = time and time() or 0
    local slots, weapons, armor = {}, {}, 0
    c.shield, c.holdable = nil, nil
    for s = 1, 19 do
        local link = GetInventoryItemLink and Call(GetInventoryItemLink, "player", s)
        if link then
            local _, _, ilvl = Info(link)
            slots[s] = ilvl or (c.slots and c.slots[s]) or nil  -- not loaded yet: keep what we knew
            local equipLoc, _, classID, subID = Instant(link)
            if classID == 2 and (s == 16 or s == 17 or s == 18) and subID then weapons[subID] = true end
            if s == 17 and equipLoc == "INVTYPE_SHIELD" then c.shield = true end
            if s == 17 and equipLoc == "INVTYPE_HOLDABLE" then c.holdable = true end
            if classID == 4 and subID and subID >= 1 and subID <= 4 then
                for _, a in ipairs(ARMOR_SLOTS) do if a == s and subID > armor then armor = subID end end
            end
        else
            slots[s] = 0
        end
    end
    c.slots, c.weapons, c.armor = slots, weapons, armor > 0 and armor or 1
    -- how many of each material your recipes (any character) take: bags + bank
    local stock = {}
    local idx = ns.Uses and ns.Uses:Index() or {}
    local count = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
    for id in pairs(idx) do
        local n = tonumber((Call(count, id, true))) or 0
        if n > 0 then stock[id] = n end
    end
    c.stock = stock
end

---------------------------------------------------------------------------
-- Materials: who has them, what a vendor sells
---------------------------------------------------------------------------
local RANK = { has = 1, mail = 2, buy = 3, missing = 4 }

function A:Status(crafter, reagents)
    local chars = DB().chars
    local function have(c, id) local s = chars[c] and chars[c].stock return s and s[id] or 0 end
    local all = true
    for _, g in ipairs(reagents) do if have(crafter, g.itemID) < g.qty then all = false end end
    if all then return { kind = "has", rank = 1 } end
    local missing, from, seen = {}, {}, {}
    for _, g in ipairs(reagents) do
        local need = g.qty - have(crafter, g.itemID)
        if need > 0 then
            local keys = {}
            for c in pairs(chars) do if c ~= crafter then keys[#keys + 1] = c end end
            table.sort(keys)
            for _, c in ipairs(keys) do
                local h = have(c, g.itemID)
                if h > 0 and need > 0 then
                    need = need - h
                    if not seen[c] then seen[c] = true; from[#from + 1] = c end
                end
            end
            if need > 0 then missing[#missing + 1] = { itemID = g.itemID, qty = need } end
        end
    end
    if #missing == 0 then return { kind = "mail", rank = 2, from = from } end
    local cost, buyable = 0, true
    for _, m in ipairs(missing) do
        local v = ns.Vendor and ns:Vendor(m.itemID)
        if v and tonumber(v.price) then cost = cost + v.price * m.qty else buyable = false end
    end
    if buyable then return { kind = "buy", rank = 3, cost = cost, from = from, missing = missing } end
    return { kind = "missing", rank = 4, from = from, missing = missing }
end

---------------------------------------------------------------------------
-- What the others can make for one character
---------------------------------------------------------------------------
local function Usable(c, equipLoc, classID, subID)
    if classID == 4 then
        if equipLoc == "INVTYPE_CLOAK" then return true end
        if equipLoc == "INVTYPE_SHIELD" then return c.shield == true end
        if equipLoc == "INVTYPE_HOLDABLE" then return c.holdable == true end
        if subID == 0 then return true end                         -- rings, necks, trinkets
        return subID >= 1 and subID <= 4 and subID <= (c.armor or 1) -- what you wear or lighter
    elseif classID == 2 then
        return c.weapons and c.weapons[subID] == true or false       -- a weapon kind you use
    end
    return false
end

local function SlotLevel(c, equipLoc)
    local low
    for _, s in ipairs(SLOTS[equipLoc] or {}) do
        local v = c.slots and c.slots[s]
        if v == nil then return nil end                              -- not known: no guess
        if not low or v < low then low = v end
    end
    return low
end

-- the recipes each other character learned, one per item made
local function Crafts(target)
    local db = DB()
    local out, seen = {}, {}
    for char, profs in pairs(type(db.snaps) == "table" and db.snaps or {}) do
        if char ~= target and type(profs) == "table" then
            for prof, s in pairs(profs) do
                for _, e in ipairs(type(s) == "table" and s.list or {}) do
                    local k = char .. ":" .. tostring(e.output)
                    if e.learned and not e.skip and e.output and type(e.reagents) == "table" and not seen[k] then
                        seen[k] = true
                        out[#out + 1] = { char = char, prof = s.name or prof, recipe = e.name, id = e.id,
                            output = e.output, reagents = e.reagents, icon = e.icon }
                    end
                end
            end
        end
    end
    return out
end

-- kind of effect of a consumable ("+6 Sta +6 Spi" -> "Sta Spi"): the best of each kind wins
local function EffectKind(output)
    local ok, eff = pcall(ns.Uses.Effect, output)
    if not (ok and eff) then return nil, nil end
    return (eff:gsub("[%+%-]?%d+%%?%s*", "")), eff
end

function A:For(target)
    local db = DB()
    local c = db and db.chars[target]
    if not c then return nil end
    local gear, cons = {}, {}
    A.waiting = false
    -- the same item from two characters: the one with the materials closer at hand
    local best = {}
    for _, r in ipairs(Crafts(target)) do
        local equipLoc, icon, classID, subID = Instant(r.output)
        local name, quality, ilvl, minLevel = Info(r.output)
        if not name then
            A.waiting = true
        elseif minLevel <= (c.level or 0) then
            local e
            if (classID == 2 or classID == 4) and SLOTS[equipLoc] and Usable(c, equipLoc, classID, subID) then
                local cur = SlotLevel(c, equipLoc)
                if cur and ilvl > cur then
                    e = { kind = "gear", group = (SLOTS[equipLoc][1] == 11 or SLOTS[equipLoc][1] == 13) and equipLoc
                        or tostring(SLOTS[equipLoc][1]), cur = cur }
                end
            elseif classID == 0 then
                local kind, eff = EffectKind(r.output)
                -- unknown effect: only recent ones (an old potion of your level-10 days is no help)
                if kind or minLevel >= (c.level or 0) - 10 then
                    e = { kind = "cons", group = tostring(subID) .. ":" .. (kind or tostring(r.output)), eff = eff }
                end
            end
            if e then
                e.output, e.name, e.quality, e.ilvl, e.minLevel = r.output, name, quality, ilvl, minLevel
                e.icon = (C_Item and C_Item.GetItemIconByID and Call(C_Item.GetItemIconByID, r.output)) or icon or r.icon
                e.char, e.prof, e.reagents = r.char, r.prof, r.reagents
                e.status = A:Status(r.char, r.reagents)
                if not e.eff then local _, eff = EffectKind(r.output) e.eff = eff end
                local o = best[r.output]
                if not o or e.status.rank < o.status.rank then
                    best[r.output] = e
                end
            end
        end
    end
    for _, e in pairs(best) do
        local t = e.kind == "gear" and gear or cons
        t[e.group] = t[e.group] or {}
        table.insert(t[e.group], e)
    end
    local outG, outC = {}, {}
    for _, list in pairs(gear) do
        -- per slot: the best item level first, then the materials closest at hand
        table.sort(list, function(a, b)
            if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
            if a.status.rank ~= b.status.rank then return a.status.rank < b.status.rank end
            return a.name < b.name
        end)
        for i = 1, math.min(GEAR_PER_SLOT, #list) do outG[#outG + 1] = list[i] end
    end
    for _, list in pairs(cons) do
        -- per kind of effect: the one for the highest level
        table.sort(list, function(a, b)
            if a.minLevel ~= b.minLevel then return a.minLevel > b.minLevel end
            if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
            if a.status.rank ~= b.status.rank then return a.status.rank < b.status.rank end
            return a.name < b.name
        end)
        outC[#outC + 1] = list[1]
    end
    local function order(a, b)
        if a.status.rank ~= b.status.rank then return a.status.rank < b.status.rank end
        local ag, bg = a.ilvl - (a.cur or 0), b.ilvl - (b.cur or 0)
        if ag ~= bg then return ag > bg end
        return a.name < b.name
    end
    table.sort(outG, order)
    table.sort(outC, order)
    while #outC > CONSUMABLES do table.remove(outC) end
    return outG, outC
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local frame, scroll, content
local rows = {}

local function Money(c) return ns.Money and ns.Money(c) or tostring(c) end
local function ItemName(id) return (ns.ItemName and ns.ItemName(id)) or ("#" .. tostring(id)) end

function A.StatusText(st, crafter)
    if st.kind == "has" then return CHECK .. "|cff40ff40" .. L.ALTS_HAS:format(Short(crafter)) .. "|r" end
    local names = {}
    for _, c in ipairs(st.from or {}) do names[#names + 1] = Short(c) end
    if st.kind == "mail" then return MAIL .. "|cffffff00" .. L.ALTS_MAIL:format(table.concat(names, ", ")) .. "|r" end
    if st.kind == "buy" then return COIN .. "|cff66ccff" .. L.ALTS_BUY:format(Money(st.cost)) .. "|r" end
    local miss = {}
    for _, m in ipairs(st.missing or {}) do miss[#miss + 1] = ItemName(m.itemID) .. " x" .. m.qty end
    return "|cff9d9d9d" .. L.ALTS_MISSING:format(table.concat(miss, ", ")) .. "|r"
end

local function Row_OnEnter(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.output) else GameTooltip:SetText(e.name) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cff33ff99Julius|r: " .. L.ALTS_MADE_BY:format(e.prof, Short(e.char)), 1, 0.82, 0)
    local chars = DB().chars
    for _, g in ipairs(e.reagents) do
        local who = {}
        local keys = {}
        for c in pairs(chars) do keys[#keys + 1] = c end
        table.sort(keys)
        for _, c in ipairs(keys) do
            local n = chars[c].stock and chars[c].stock[g.itemID]
            if n and n > 0 then who[#who + 1] = Short(c) .. " " .. n end
        end
        local v = ns.Vendor and ns:Vendor(g.itemID)
        if v and tonumber(v.price) then who[#who + 1] = L.ALTS_VENDOR .. " " .. Money(v.price) end
        GameTooltip:AddDoubleLine(ItemName(g.itemID) .. " x" .. g.qty, #who > 0 and table.concat(who, ", ") or "-",
            1, 1, 1, 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine(A.StatusText(e.status, e.char), 1, 1, 1, true)
    GameTooltip:Show()
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, content)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(0, 0, 0, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("TOPLEFT", 6, -7)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("TOPRIGHT", -6, -5)
    row.right:SetJustifyH("RIGHT")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("TOPLEFT", 36, -4)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.sub:SetPoint("TOPLEFT", 36, -21)
    row.sub:SetPoint("RIGHT", -6, 0)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = row
    return row
end

local function Put(row, y, h)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row:SetHeight(h)
    row:Show()
    return h
end

local function Head(i, text, y, alpha)
    local row = GetRow(i)
    row.e = nil
    row.icon:Hide(); row.right:SetText(""); row.sub:SetText("")
    row.text:SetText(text)
    row.bg:SetColorTexture(1, 1, 1, alpha or 0.06)
    row:EnableMouse(false)
    return Put(row, y, 22)
end

local function ItemRow(i, e, y)
    local row = GetRow(i)
    row.e = e
    row.icon:SetTexture(e.icon); row.icon:Show()
    row.text:SetText("|cff" .. (QCOL[e.quality or 1] or "ffffff") .. e.name .. "|r"
        .. (e.eff and (" |cff1eff00" .. e.eff .. "|r") or ""))
    if e.kind == "gear" then
        row.right:SetText(L.ALTS_ILVL:format(e.cur, e.ilvl))
    else
        row.right:SetText(e.minLevel > 0 and L.ALTS_LEVEL:format(e.minLevel) or "")
    end
    row.sub:SetText("|cffffd100" .. e.prof .. " (" .. Short(e.char) .. ")|r  " .. A.StatusText(e.status, e.char))
    row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
    row:EnableMouse(true)
    return Put(row, y, ROW)
end

local function ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and c.colorStr or "ffffd100"
end

-- this character first, then the others by name
local function Order()
    local db = DB()
    local me = ns.CharKey and ns.CharKey()
    local keys = {}
    for k in pairs(db.chars) do if k ~= me then keys[#keys + 1] = k end end
    table.sort(keys)
    if me and db.chars[me] then table.insert(keys, 1, me) end
    return keys
end

local function Draw()
    frame.title:SetText(L.ALTS_TITLE)
    frame.note:SetText(L.ALTS_NOTE)
    local db = DB()
    local i, y, any = 0, 0, false
    for _, key in ipairs(Order()) do
        local c = db.chars[key]
        local gear, cons = A:For(key)
        i = i + 1
        y = y - Head(i, "|c" .. ClassColor(c.class) .. Short(key) .. "|r |cff9d9d9d" .. L.ALTS_CHAR_LEVEL:format(c.level or 0) .. "|r", y, 0.12)
        if gear and #gear > 0 then
            i = i + 1; y = y - Head(i, "|cffffd100" .. L.ALTS_SEC_GEAR .. "|r", y, 0.03)
            for _, e in ipairs(gear) do i = i + 1; y = y - ItemRow(i, e, y); any = true end
        end
        if cons and #cons > 0 then
            i = i + 1; y = y - Head(i, "|cffffd100" .. L.ALTS_SEC_CONS .. "|r", y, 0.03)
            for _, e in ipairs(cons) do i = i + 1; y = y - ItemRow(i, e, y); any = true end
        end
        if not ((gear and #gear > 0) or (cons and #cons > 0)) then
            i = i + 1; y = y - Head(i, "|cff9d9d9d" .. L.ALTS_NONE .. "|r", y, 0)
        end
    end
    if not any and i <= 2 then i = i + 1; y = y - Head(i, "|cff9d9d9d" .. L.ALTS_EMPTY .. "|r", y, 0) end
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].e = nil end
    content:SetHeight(math.max(-y, 1))
end

local function Build()
    frame = CreateFrame("Frame", "JuliusProfessionAlts", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        frame:SetBackdropColor(0, 0, 0, 0.85)
    end
    ns.Theme:Skin(frame, "window", 150, 0.9)
    frame:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(frame) end
    tinsert(UISpecialFrames, "JuliusProfessionAlts")
    frame:Hide()

    local band = frame:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT", 4, -4)
    band:SetPoint("TOPRIGHT", -4, -4)
    band:SetHeight(TOP - 4)
    ns.Theme:Skin(band, "accent", 0.22)
    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetSize(18, 18)
    logo:SetPoint("LEFT", band, "LEFT", 5, 0)
    logo:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local brand = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    brand:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    brand:SetText("Milkshakson -")
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", brand, "RIGHT", 4, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    ns.Theme:Skin(title, "title")
    frame.title = title
    local close = CreateFrame("Button", "JuliusProfessionAltsClose", frame, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:ClearAllPoints()
    close:SetPoint("RIGHT", band, "RIGHT", -2, 0)
    local gear = CreateFrame("Button", "JuliusProfessionAltsGear", frame)
    gear:SetSize(18, 18)
    gear:SetPoint("RIGHT", close, "LEFT", -4, 0)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    gear:SetScript("OnClick", function() ns:OpenOptions() end)
    local theme = ns.Theme:Switch(frame)
    frame.theme = theme
    theme:SetSize(18, 18)
    theme:SetPoint("RIGHT", gear, "LEFT", -4, 0)
    title:SetPoint("RIGHT", theme, "LEFT", -6, 0)

    frame.note = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.note:SetPoint("TOPLEFT", 12, -(TOP + 6))
    frame.note:SetPoint("RIGHT", -12, 0)
    frame.note:SetJustifyH("LEFT")
    frame.note:SetWordWrap(true)

    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 6, -(TOP + 48))
    scroll:SetPoint("BOTTOMRIGHT", -6, 8)
    scroll:EnableMouseWheel(true)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 12, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(math.max(self:GetVerticalScroll() - delta * ROW, 0), max))
    end)
    frame:SetScript("OnShow", function() A:Record(); A:Update() end)
end

function A:Update()
    if not (frame and frame:IsShown()) then return end
    Run("Alts:Update", Draw)
end

function A:Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show(); frame:Raise() end
end

-- bags, gear and level: saved a moment after they change (one pass for a burst)
local pending = false
local function Later(delay)
    if pending then return end
    pending = true
    C_Timer.After(delay or 2, function()
        pending = false
        Run("Alts:Record", function() A:Record() end)
        A:Update()
    end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
    "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED", "TRADE_SKILL_CLOSE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if P and not A.attached then P:Attach(ns.db); A.attached = true end
    if event == "GET_ITEM_INFO_RECEIVED" then
        -- only while the window waits for items the game had not loaded
        if A.waiting and frame and frame:IsShown() then Later(0.5) end
        return
    end
    Later(event == "PLAYER_LOGIN" and 5 or 2)
end)
