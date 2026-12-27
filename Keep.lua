-- "Save materials": materials you do not want to spend on levelling (Felcloth
-- kept for Mooncloth). Marked account-wide (db.keep[itemID] = true) in this
-- window ("Save materials" in the footer, /jp keep) or with a right click on a
-- material in Julius' list. The planner leaves out the recipes that would use
-- them; recipes with a cooldown stay: they are what you save for.
local _, ns = ...
local L = ns.L
local K = {}
ns.Keep = K

local W, H = 320, 400
local TOP, ROW = 30, 36
local QCOL = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee" }

local P = MilkshaksonUI and MilkshaksonUI.Perf and MilkshaksonUI:Perf()
local frame, scroll, content
local rows = {}

local function DB()
    local db = ns.db
    if db and type(db.keep) ~= "table" then db.keep = {} end
    return db
end

function K:Marked(id)
    local db = DB()
    return (db and id and db.keep[id]) and true or false
end

function K:Count()
    local n, db = 0, DB()
    for _ in pairs(db and db.keep or {}) do n = n + 1 end
    return n
end

-- saved and "sell at a vendor" are opposites: marking one clears the other
function K:Set(id, on)
    local db = DB()
    if not (db and id) then return end
    db.keep[id] = on and true or nil
    if on and ns.Sell and ns.Sell:Marked(id) then ns.Sell:Set(id, false) end
    K:Update()
    if ns.Refresh then ns.Refresh() end
end

local function Info(id)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(f) ~= "function" then return nil end
    local ok, _, _, quality = pcall(f, id)
    return ok and tonumber(quality) or nil
end

local function Icon(id)
    return C_Item and C_Item.GetItemIconByID and ns.Call(C_Item.GetItemIconByID, id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Materials of this character's learned recipes that you have (bank too), of
-- the open profession or, with none open, of every one; plus all marked ones.
function K:Scan()
    local db = DB()
    local items, byID = {}, {}
    if not db then return items end
    local function add(id, uses)
        local e = byID[id]
        if not e then
            e = { id = id, uses = 0, marked = K:Marked(id), count = ns.ItemCount(id, true),
                name = ns.ItemName(id), icon = Icon(id), quality = Info(id) }
            byID[id] = e
            if e.count > 0 or e.marked then items[#items + 1] = e end
        end
        e.uses = e.uses + uses
    end
    local base = ns:Context()
    local snaps = db.snaps and db.snaps[ns.CharKey()] or {}
    local open = base and base.professionName and snaps[base.professionName] and base.professionName
    for name, s in pairs(snaps) do
        if not open or name == open then
            for _, r in ipairs(s.list or {}) do
                if r.learned and not r.skip and r.reagents then
                    for _, g in ipairs(r.reagents) do add(g.itemID, 1) end
                end
            end
        end
    end
    for id in pairs(db.keep) do add(id, 0) end
    table.sort(items, function(a, b)
        if a.marked ~= b.marked then return a.marked end
        if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
        return a.id < b.id
    end)
    return items
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function Row_OnClick(self)
    local e = self.e
    if e then K:Set(e.id, not e.marked) end
end

local function Row_OnEnter(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.id) else GameTooltip:SetText(e.name or "?") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(e.marked and L.KEEP_TIP_ON or L.KEEP_TIP_OFF, 0.6, 0.8, 1, true)
    GameTooltip:Show()
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, content)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("LEFT", 2, 0)
    row.check:SetScript("OnClick", function() Row_OnClick(row) end)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 28, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.count:SetPoint("TOPRIGHT", -6, -5)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("TOPLEFT", 54, -4)
    row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.sub:SetPoint("TOPLEFT", 54, -20)
    row:SetScript("OnClick", Row_OnClick)
    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = row
    return row
end

local function Place(row, y, h)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row:SetHeight(h)
    row:Show()
    return h
end

local function Head(i, text, y)
    local row = GetRow(i)
    row.e = nil
    row.check:Hide(); row.icon:Hide(); row.count:SetText(""); row.sub:SetText("")
    row.name:SetText("|cffffd100" .. text .. "|r")
    row.bg:SetColorTexture(1, 1, 1, 0.06)
    row:EnableMouse(false)
    return Place(row, y, 22)
end

local function ItemRow(i, e, y)
    local row = GetRow(i)
    row.e = e
    row.check:Show(); row.check:SetChecked(e.marked)
    row.icon:SetTexture(e.icon); row.icon:Show()
    row.name:SetText("|cff" .. (QCOL[e.quality or 1] or "ffffff") .. (e.name or ("#" .. e.id)) .. "|r")
    row.count:SetText("x" .. e.count)
    row.sub:SetText(e.uses > 0 and L.SELL_USED:format(e.uses) or "")
    row.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
    row:EnableMouse(true)
    return Place(row, y, ROW)
end

local function Build()
    frame = CreateFrame("Frame", "JuliusProfessionKeep", UIParent, "BackdropTemplate")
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
    tinsert(UISpecialFrames, "JuliusProfessionKeep")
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
    local close = CreateFrame("Button", "JuliusProfessionKeepClose", frame, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:ClearAllPoints()
    close:SetPoint("RIGHT", band, "RIGHT", -2, 0)
    local gear = CreateFrame("Button", "JuliusProfessionKeepGear", frame)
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
    scroll:SetPoint("TOPLEFT", frame.note, "BOTTOMLEFT", -6, -8)
    scroll:SetPoint("BOTTOMRIGHT", -6, 8)
    scroll:EnableMouseWheel(true)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 12, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(math.max(self:GetVerticalScroll() - delta * ROW, 0), max))
    end)
    frame:SetScript("OnShow", function() K:Update() end)
end

local function Draw()
    frame.title:SetText(L.KEEP_TITLE)
    frame.note:SetText(L.KEEP_NOTE)
    local i, y, sec = 0, 0, nil
    for _, e in ipairs(K:Scan()) do
        if sec ~= e.marked then
            sec = e.marked
            i = i + 1; y = y - Head(i, sec and L.KEEP_SEC_ON or L.KEEP_SEC_OFF, y)
        end
        i = i + 1; y = y - ItemRow(i, e, y)
    end
    if i == 0 then i = 1; y = y - Head(i, L.KEEP_EMPTY, y) end
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].e = nil end
    content:SetHeight(math.max(-y, 1))
end

function K:Update()
    if not (frame and frame:IsShown()) then return end
    if P then P:Run("Keep:Update", Draw) else Draw() end
end

function K:Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide() else frame:Show(); frame:Raise() end
end

local pending = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_CLOSE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function()
    if pending or not (frame and frame:IsShown()) then return end
    pending = true
    C_Timer.After(0.4, function() pending = false; K:Update() end)
end)
