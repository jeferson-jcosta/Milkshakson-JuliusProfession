-- "Sell at a vendor": profession materials you will not use any more.
-- You mark them (account-wide, db.sell[itemID] = true) in the list window
-- ("Sell at a vendor", /jp sell, the coin button in Julius' header); at a
-- vendor a "Sell marked" button sells them when YOU click it, 12 stacks per
-- click at most: the vendor keeps the last 12 sold to buy back, so a click
-- can always be undone. Nothing is ever sold by itself (fair play).
local _, ns = ...
local L = ns.L
local S = {}
ns.Sell = S

local W, H = 320, 420
local TOP, FOOT, ROW = 30, 58, 36
local BUYBACK = 12                         -- the vendor keeps the last 12 sold
local PROF_CLASS = { [5] = true, [7] = true } -- reagents, trade goods
local QCOL = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee" }

local P = MilkshaksonUI and MilkshaksonUI.Perf and MilkshaksonUI:Perf()
local function Run(name, fn, ...)
    if P then return P:Run(name, fn, ...) end
    return fn(...)
end

local atMerchant = false
local frame, scroll, content, total, sellBtn, mbtn
local rows = {}

local function DB()
    local db = ns.db
    if db and type(db.sell) ~= "table" then db.sell = {} end
    return db
end

function S:Marked(id)
    local db = DB()
    return (db and id and db.sell[id]) and true or false
end

function S:Set(id, on)
    local db = DB()
    if not (db and id) then return end
    db.sell[id] = on and true or nil
    if on and ns.Keep and ns.Keep:Marked(id) then ns.Keep:Set(id, false) end -- saved or sold, not both
    S:Update()
end

local function Money(c) return ns.Money and ns.Money(c) or tostring(c) end

local function ClassOf(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(f) ~= "function" then return nil end
    local ok, _, _, _, _, _, classID = pcall(f, id)
    return ok and classID or nil
end

-- a material for a profession: trade goods / reagents, or one a recipe of
-- yours (any character) takes
local function IsProf(id)
    if PROF_CLASS[ClassOf(id) or -1] then return true end
    local idx = ns.Uses and ns.Uses.Index and ns.Uses:Index()
    return idx and idx[id] ~= nil or false
end

-- how many of this character's learned recipes take it
local function MyUses(id)
    local n = 0
    local me = ns.CharKey and ns.CharKey()
    for _, r in ipairs(ns.Uses and ns.Uses:For(id) or {}) do
        if r.char == me and r.learned then n = n + 1 end
    end
    return n
end

-- the bags: profession items (and anything marked), stacked per item
local function BagLast()
    return (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + ((NUM_REAGENTBAG_SLOTS or 0) > 0 and 1 or 0)
end

function S:Scan()
    local C = C_Container
    local items, byID = {}, {}
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return items end
    for bag = 0, BagLast() do
        local ok, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, (ok and tonumber(n)) or 0 do
            local ok2, info = pcall(C.GetContainerItemInfo, bag, slot)
            local id = ok2 and type(info) == "table" and info.itemID
            if id and not info.hasNoValue then
                local e = byID[id]
                if not e then
                    local price = ns.SellPrice and ns.SellPrice(id) or 0
                    if price > 0 and (S:Marked(id) or IsProf(id)) then
                        e = { id = id, count = 0, price = price, icon = info.iconFileID, quality = info.quality,
                            name = (ns.ItemName and ns.ItemName(id)) or info.itemName, slots = {} }
                        byID[id] = e
                        items[#items + 1] = e
                    else
                        byID[id] = false
                    end
                end
                if e then
                    e.count = e.count + (info.stackCount or 1)
                    e.slots[#e.slots + 1] = { bag = bag, slot = slot, locked = info.isLocked }
                end
            end
        end
    end
    for _, e in ipairs(items) do e.marked = S:Marked(e.id); e.uses = MyUses(e.id) end
    -- marked first, then the most valuable
    table.sort(items, function(a, b)
        if a.marked ~= b.marked then return a.marked end
        local av, bv = a.count * a.price, b.count * b.price
        if av ~= bv then return av > bv end
        return (a.name or "") < (b.name or "")
    end)
    return items
end

-- marked items in the bags: stacks, total value
function S:Pending(items)
    local stacks, value, n = 0, 0, 0
    for _, e in ipairs(items or S:Scan()) do
        if e.marked then
            n = n + 1
            stacks = stacks + #e.slots
            value = value + e.count * e.price
        end
    end
    return stacks, value, n
end

local function MerchantOpen()
    local mf = _G.MerchantFrame
    return atMerchant and (not mf or mf:IsShown())
end

-- Sell the marked stacks: only from a click of yours at a vendor, never in
-- combat, 12 stacks at most (all of them can be bought back).
function S:SellNow()
    if not MerchantOpen() then print("|cff33ff99[Julius]|r " .. L.SELL_NEED_VENDOR); return 0 end
    if InCombatLockdown and InCombatLockdown() then return 0 end
    local use = C_Container and C_Container.UseContainerItem
    if type(use) ~= "function" then return 0 end
    local sold, value = 0, 0
    for _, e in ipairs(S:Scan()) do
        if e.marked then
            for _, s in ipairs(e.slots) do
                if sold >= BUYBACK then break end
                if not s.locked then
                    local info = C_Container.GetContainerItemInfo(s.bag, s.slot)
                    if info and info.itemID == e.id then          -- still the same item there
                        use(s.bag, s.slot)
                        sold = sold + 1
                        value = value + (info.stackCount or 1) * e.price
                    end
                end
            end
        end
    end
    if sold > 0 then print("|cff33ff99[Julius]|r " .. L.SELL_DONE:format(sold, Money(value))) end
    return sold, value
end

---------------------------------------------------------------------------
-- List window
---------------------------------------------------------------------------
local function Row_OnEnter(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.id) else GameTooltip:SetText(e.name or "?") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(e.marked and L.SELL_TIP_ON or L.SELL_TIP_OFF, 0.6, 0.8, 1, true)
    GameTooltip:Show()
end

local function Row_OnClick(self)
    local e = self.e
    if e then S:Set(e.id, not e.marked) end
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(0, 0, 0, 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("LEFT", 2, 0)
    row.check:SetScript("OnClick", function() Row_OnClick(row) end)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 28, 0)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("TOPRIGHT", -6, -5)
    row.right:SetJustifyH("RIGHT")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("TOPLEFT", 54, -4)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.sub:SetPoint("TOPLEFT", 54, -20)
    row.sub:SetPoint("RIGHT", -6, 0)
    row.sub:SetJustifyH("LEFT")
    row:SetScript("OnClick", Row_OnClick)
    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = row
    return row
end

local function Head(i, text, y)
    local row = GetRow(i)
    row.e = nil
    row.check:Hide(); row.icon:Hide(); row.right:SetText(""); row.sub:SetText("")
    row.text:SetText("|cffffd100" .. text .. "|r")
    row.bg:SetColorTexture(1, 1, 1, 0.06)
    row:EnableMouse(false)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row:SetHeight(22)
    row:Show()
    return 22
end

local function ItemRow(i, e, y)
    local row = GetRow(i)
    row.e = e
    row.check:Show(); row.check:SetChecked(e.marked)
    row.icon:SetTexture(e.icon); row.icon:Show()
    row.text:SetText("|cff" .. (QCOL[e.quality or 1] or "ffffff") .. (e.name or ("#" .. e.id)) .. "|r")
    row.right:SetText("x" .. e.count .. "  " .. Money(e.count * e.price))
    row.sub:SetText(e.uses > 0 and ("|cffff9966" .. L.SELL_USED:format(e.uses) .. "|r") or L.SELL_UNUSED)
    row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
    row:EnableMouse(true)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row:SetHeight(ROW)
    row:Show()
    return ROW
end

local function Build()
    frame = CreateFrame("Frame", "JuliusProfessionSell", UIParent, "BackdropTemplate")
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
    frame:SetPoint("CENTER", UIParent, "CENTER", -200, 0)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(frame) end
    tinsert(UISpecialFrames, "JuliusProfessionSell")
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
    local close = CreateFrame("Button", "JuliusProfessionSellClose", frame, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:ClearAllPoints()
    close:SetPoint("RIGHT", band, "RIGHT", -2, 0)
    local gear = CreateFrame("Button", "JuliusProfessionSellGear", frame)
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
    scroll:SetPoint("TOPLEFT", 6, -(TOP + 40))
    scroll:SetPoint("BOTTOMRIGHT", -6, FOOT + 6)
    scroll:EnableMouseWheel(true)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 12, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(math.max(self:GetVerticalScroll() - delta * ROW, 0), max))
    end)

    local fline = frame:CreateTexture(nil, "ARTWORK")
    fline:SetPoint("BOTTOMLEFT", 4, FOOT + 2)
    fline:SetPoint("BOTTOMRIGHT", -4, FOOT + 2)
    fline:SetHeight(1)
    ns.Theme:Skin(fline, "accent", 0.5)
    total = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    total:SetPoint("BOTTOMLEFT", 12, 36)
    total:SetPoint("RIGHT", -12, 0)
    total:SetJustifyH("LEFT")
    sellBtn = CreateFrame("Button", "JuliusProfessionSellNow", frame, "UIPanelButtonTemplate")
    sellBtn:SetSize(W - 24, 24)
    sellBtn:SetPoint("BOTTOM", 0, 8)
    sellBtn:SetScript("OnClick", function() S:SellNow() end)
    sellBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.SELL_BUTTON, 1, 0.82, 0)
        GameTooltip:AddLine(MerchantOpen() and L.SELL_BTN_TIP or L.SELL_NEED_VENDOR, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sellBtn:SetScript("OnLeave", GameTooltip_Hide)
    frame:SetScript("OnShow", function() S:Update() end)
end

local function Draw(items)
    frame.title:SetText(L.SELL_TITLE)
    frame.note:SetText(L.SELL_NOTE)
    local i, y = 0, 0
    local marked, other = {}, {}
    for _, e in ipairs(items) do if e.marked then marked[#marked + 1] = e else other[#other + 1] = e end end
    -- marked items not in these bags: still listed, to unmark
    local db = DB()
    for id in pairs(db and db.sell or {}) do
        local here = false
        for _, e in ipairs(marked) do if e.id == id then here = true end end
        if not here then
            marked[#marked + 1] = { id = id, count = 0, price = ns.SellPrice and ns.SellPrice(id) or 0, marked = true,
                name = ns.ItemName and ns.ItemName(id), uses = MyUses(id), slots = {},
                icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil }
        end
    end
    if #marked > 0 then
        i = i + 1; y = y - Head(i, L.SELL_SEC_MARKED, y)
        for _, e in ipairs(marked) do i = i + 1; y = y - ItemRow(i, e, y) end
    end
    if #other > 0 then
        i = i + 1; y = y - Head(i, L.SELL_SEC_OTHER, y)
        for _, e in ipairs(other) do i = i + 1; y = y - ItemRow(i, e, y) end
    end
    if i == 0 then i = i + 1; y = y - Head(i, L.SELL_EMPTY, y) end
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].e = nil end
    content:SetHeight(math.max(-y, 1))
    local stacks, value = S:Pending(items)
    total:SetText(L.SELL_TOTAL:format(stacks, Money(value)))
    sellBtn:SetText(L.SELL_BUTTON .. (stacks > 0 and (" (" .. math.min(stacks, BUYBACK) .. ")") or ""))
    sellBtn:SetEnabled(MerchantOpen() and stacks > 0)
end

---------------------------------------------------------------------------
-- The button on the vendor's window
---------------------------------------------------------------------------
local function MerchantButton()
    local mf = _G.MerchantFrame
    if mbtn or not mf then return mbtn end
    mbtn = CreateFrame("Button", "JuliusProfessionSellMerchant", mf, "UIPanelButtonTemplate")
    mbtn:SetSize(190, 22)
    mbtn:SetPoint("TOPRIGHT", mf, "BOTTOMRIGHT", 0, -2)
    mbtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mbtn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then S:Toggle() else S:SellNow() end
    end)
    mbtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.SELL_BUTTON, 1, 0.82, 0)
        for _, e in ipairs(S:Scan()) do
            if e.marked then
                GameTooltip:AddDoubleLine((e.name or ("#" .. e.id)) .. " x" .. e.count, Money(e.count * e.price), 1, 1, 1, 1, 1, 1)
            end
        end
        GameTooltip:AddLine(L.SELL_BTN_TIP, 0.6, 0.8, 1, true)
        GameTooltip:AddLine(L.SELL_RIGHT, 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    mbtn:SetScript("OnLeave", GameTooltip_Hide)
    mbtn:Hide()
    return mbtn
end

-- redraw what is shown (list window, vendor button)
function S:Update()
    local listShown = frame and frame:IsShown()
    local b = atMerchant and MerchantButton()
    if not listShown and not b then return end
    Run("Sell:Update", function()
        local items = S:Scan()
        if listShown then Draw(items) end
        if b then
            local stacks = S:Pending(items)
            b:SetText(L.SELL_BUTTON .. " (" .. math.min(stacks, BUYBACK) .. ")")
            b:SetShown(stacks > 0)
        end
    end)
end

function S:Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show(); frame:Raise() end
end

local pending = false
local function Later()
    if pending then return end
    pending = true
    C_Timer.After(0.2, function() pending = false; S:Update() end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if P and not S.attached then P:Attach(ns.db); S.attached = true end
    if event == "MERCHANT_SHOW" then
        atMerchant = true
    elseif event == "MERCHANT_CLOSED" then
        atMerchant = false
        if mbtn then mbtn:Hide() end
    end
    Later()
end)
