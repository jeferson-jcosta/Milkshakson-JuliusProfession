-- Milkshakson - Julius Profession
-- Level a profession without the Auction House: what to craft next with
-- your bags, NPC-sold materials and what you gather or loot.
local ADDON, ns = ...
local L = ns.L

local PREFIX = "|cff33ff99[Julius]|r "
local W, H = 320, 380
local ROW_H, HEAD_H = 18, 20
local COLOR = { [0] = "ff8040", [1] = "ffff00", [2] = "40c040" }

local defaults = { shown = true, autoShow = true, attach = true, yellow = true, green = false,
    bank = true, trainer = true, cheapest = true, rich = false, point = nil, locale = nil }

local db
local function PlanOpts()
    return { yellow = db.yellow, green = db.green, bank = db.bank, cheapest = db.cheapest, rich = db.rich }
end
local frame, scroll, content, title, empty, prof, bar
local TOP = 30          -- header band (addon name, gear, close)
local SUB = 24          -- profession line + skill bar under it
local rows = {}

local function Money(c)
    c = math.floor((c or 0) + 0.5)
    if GetCoinTextureString then return GetCoinTextureString(c) end
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    return (g > 0 and (g .. "g ") or "") .. (s > 0 and (s .. "s ") or "") .. cp .. "c"
end
ns.Money = Money

local function ProfFrame()
    return _G.ProfessionsFrame or _G.TradeSkillFrame
end

-- The profession window is open: from the game's TRADE_SKILL_SHOW / CLOSE
-- (the profession API keeps answering after it closes, and the game's window
-- is only created the first time it opens, so neither tells it alone).
local profOpen = false

-- Things other addons (or the game) put along the right edge of the
-- profession window, e.g. a column of profession tabs: the window goes after
-- the last one shown there, so nothing is covered. Found by position at run
-- time (frames that start at that edge, overlap it in height and are narrow).
local function EdgeRight(pf)
    local edge, top, bottom = pf:GetRight(), pf:GetTop(), pf:GetBottom()
    if not (edge and top and bottom) then return nil end
    local right = edge
    local function look(f, depth)
        if not f or f == frame or f == pf then return end
        local ok, shown = pcall(f.IsVisible, f)
        if not ok or not shown then return end
        local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
        if l and r and t and b and l >= edge - 24 and l <= right + 8 and r > right
            and r - l <= 160 and t > bottom and b < top then
            right = r
        end
        if depth > 0 and f.GetChildren then
            for _, c in ipairs({ f:GetChildren() }) do look(c, depth - 1) end
        end
    end
    -- twice: a tab that starts right after another one is found on the second pass
    for _ = 1, 2 do
        if pf.GetChildren then for _, c in ipairs({ pf:GetChildren() }) do look(c, 2) end end
        if UIParent.GetChildren then for _, c in ipairs({ UIParent:GetChildren() }) do look(c, 1) end end
    end
    return right - edge
end
ns.EdgeRight = EdgeRight

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function Place()
    frame:ClearAllPoints()
    local pf = ProfFrame()
    if db.attach and pf and pf:IsShown() then
        local ok, dx = pcall(EdgeRight, pf)
        frame:SetPoint("TOPLEFT", pf, "TOPRIGHT", 2 + ((ok and dx) or 0), 0)
    elseif db.point then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.point[1], db.point[2])
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
    end
end

local function Build()
    frame = CreateFrame("Frame", "JuliusProfessionFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        frame:SetBackdropColor(0, 0, 0, 0.85)
    end
    ns.Theme:Skin(frame, "window", 150, 0.9)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) if not db.attach then self:StartMoving() end end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local left, top = self:GetLeft(), self:GetTop()
        if left and top then db.point = { left * s, top * s } end
        Place()
    end)
    tinsert(UISpecialFrames, "JuliusProfessionFrame")
    frame:Hide()

    -- header band: addon icon + "Milkshakson - Julius Profession", gear and close on one line
    local band = frame:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT", 4, -4)
    band:SetPoint("TOPRIGHT", -4, -4)
    band:SetHeight(TOP - 4)
    ns.Theme:Skin(band, "accent", 0.22)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", band, "BOTTOMLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT", 0, 0)
    line:SetHeight(1)
    ns.Theme:Skin(line, "accent", 0.7)
    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetSize(18, 18)
    logo:SetPoint("LEFT", band, "LEFT", 5, 0)
    logo:SetTexture("Interface\\Icons\\INV_Misc_Coin_02") -- Julius counts every copper
    logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local brand = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    brand:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    brand:SetText("Milkshakson -")
    title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", brand, "RIGHT", 4, 0)
    title:SetText(L.TITLE)
    frame.title = title
    ns.Theme:Skin(title, "title")

    -- close and gear: same size, centered on the band
    local close = CreateFrame("Button", "JuliusProfessionClose", frame, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:ClearAllPoints()
    close:SetPoint("RIGHT", band, "RIGHT", -2, 0)
    close:SetScript("OnClick", function() db.shown = false; frame:Hide() end)
    local gear = CreateFrame("Button", "JuliusProfessionGear", frame)
    gear:SetSize(18, 18)
    gear:SetPoint("RIGHT", close, "LEFT", -4, 0)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    gear:SetScript("OnClick", function() ns:OpenOptions() end)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.OPTIONS_TIP)
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", GameTooltip_Hide)

    -- "Julius with 4 jobs" (may use the Auction House): on / off right here
    local jobs = CreateFrame("Button", "JuliusProfessionJobs", frame)
    frame.jobs = jobs
    jobs:SetSize(18, 18)
    -- theme (faction crest): click Alliance / Horde, right click my faction
    local theme = ns.Theme:Switch(frame)
    frame.theme = theme
    theme:SetSize(18, 18)
    theme:SetPoint("RIGHT", gear, "LEFT", -4, 0)
    jobs:SetPoint("RIGHT", theme, "LEFT", -4, 0)
    jobs.tex = jobs:CreateTexture(nil, "ARTWORK")
    jobs.tex:SetAllPoints()
    jobs.tex:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    jobs.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    jobs:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    function jobs:Update()
        local on = db and db.rich
        self.tex:SetDesaturated(not on)
        self.tex:SetAlpha(on and 1 or 0.6)
    end
    local function JobsTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.CFG_RICH, 1, 0.82, 0)
        GameTooltip:AddLine(db.rich and L.JOBS_ON or L.JOBS_OFF, 1, 1, 1)
        GameTooltip:AddLine(L.CFG_RICH_TIP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end
    jobs:SetScript("OnClick", function(self)
        db.rich = not db.rich
        self:Update()
        JobsTip(self)
        ns.Refresh()
    end)
    jobs:SetScript("OnEnter", JobsTip)
    jobs:SetScript("OnLeave", GameTooltip_Hide)
    title:SetPoint("RIGHT", jobs, "LEFT", -6, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)

    -- the profession: name, skill and a bar (as the game's own window shows it)
    prof = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.prof = prof
    prof:SetPoint("TOPLEFT", 10, -(TOP + 5))
    prof:SetJustifyH("LEFT")
    bar = CreateFrame("StatusBar", nil, frame)
    bar:SetPoint("LEFT", prof, "RIGHT", 8, 0)
    bar:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
    bar:SetHeight(8)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.25, 0.45, 1)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0, 0, 0, 0.6)
    bar:Hide()

    empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", 10, -(TOP + SUB + 4))
    empty:SetPoint("RIGHT", -10, 0)
    empty:SetJustifyH("LEFT")

    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 6, -(TOP + SUB))
    scroll:SetPoint("BOTTOMRIGHT", -6, 8)
    scroll:EnableMouseWheel(true)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 12, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(math.max(self:GetVerticalScroll() - delta * ROW_H * 2, 0), max))
    end)
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function DiffText(d)
    if d == ns.DIFF.ORANGE then return L.DIFF_ORANGE end
    if d == ns.DIFF.YELLOW then return L.DIFF_YELLOW end
    return L.DIFF_GREEN
end

local function SourceLine(g)
    local name = ns.ItemName(g.itemID) or ("#" .. g.itemID)
    local parts = { ("%dx %s"):format(g.qty, name), L.SRC_BAGS:format(g.have or 0) }
    if g.kind == "ah" then
        parts[#parts + 1] = g.ah and L.SRC_AH:format(Money(g.ah)) or L.SRC_AH_NOPRICE
    elseif g.kind == "vendor" then
        parts[#parts + 1] = L.SRC_VENDOR_NPC:format(Money(g.vendor.price), g.vendor.npc or "?", g.vendor.zone or "?")
    elseif g.kind == "craft" then
        parts[#parts + 1] = L.SRC_CRAFT:format(g.craft.name or "?")
    else
        parts[#parts + 1] = L.SRC_FARM
    end
    return table.concat(parts, " - ")
end

-- The item the recipe makes, as the game shows it in the bags (stats and
-- all); our lines follow below. Without an item: the recipe name as title.
local function ItemTip(itemID, name)
    if itemID and GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, itemID) then
        GameTooltip:AddLine(" ")
    else
        GameTooltip:SetText(name or "?", 1, 0.82, 0)
    end
end

local function Row_OnEnter(self)
    local r, t = self.recipe, self.train
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if r then
        ItemTip(r.output, r.name)
        GameTooltip:AddLine(L.TIP_SKILLUP:format(DiffText(r.diff)), 1, 1, 1)
        for _, g in ipairs(r.reagents) do
            local col = (g.kind == "vendor" or g.kind == "ah") and { 0.6, 0.9, 1 } or (g.have >= g.qty and { 0.4, 1, 0.4 } or { 1, 0.6, 0.4 })
            GameTooltip:AddLine(SourceLine(g), col[1], col[2], col[3], true)
        end
        if r.cost > 0 then
            local n = r.vendorOnly and 5 or math.max(1, math.min(r.canNow, 20))
            GameTooltip:AddLine(L.TIP_SHOP:format(n, Money(r.cost * n)), 0.8, 0.8, 0.8, true)
        end
        if (r.value or 0) > 0 then GameTooltip:AddLine(L.TIP_VALUE:format(Money(r.value)), 0.8, 0.8, 0.8, true) end
        GameTooltip:AddLine(L.TIP_CLICK, 0.5, 0.8, 1)
    elseif t then
        ItemTip(t.output, t.name)
        if t.diff ~= nil then GameTooltip:AddLine(L.TIP_SKILLUP:format(DiffText(t.diff)), 1, 1, 1) end
        GameTooltip:AddLine(L.TRAINER_REQ:format(t.req) .. (t.now and (" - " .. L.TRAINER_NOW) or ""), 1, 1, 1)
        if t.cost and t.cost > 0 then GameTooltip:AddLine(L.TRAINER_COST:format(Money(t.cost)), 1, 1, 1) end
        GameTooltip:AddLine(L.TRAINER_SEEN:format(t.npc or "?", t.zone or "?"), 0.8, 0.8, 0.8)
    end
    GameTooltip:Show()
end

-- Select a recipe in the game's profession window (as clicking it in its list).
-- The game's recipe list first; C_TradeSkillUI.OpenRecipe last (it opens the
-- window on the recipe, but does not change the selection once it is open).
-- What worked is kept in db.lastSelect (diagnostics, not verified in game yet).
function ns.SelectRecipe(id)
    local d = { t = time and time() or 0, id = id, steps = {} }
    if db then db.lastSelect = d end
    local api = C_TradeSkillUI
    local info = api and ns.Call(api.GetRecipeInfo, id)
    local pf = _G.ProfessionsFrame
    local page = pf and pf:IsShown() and pf.CraftingPage
    local list = page and page.RecipeList
    if info and list and type(list.SelectRecipe) == "function" then
        local ok, err = pcall(list.SelectRecipe, list, info, true)
        d.steps[#d.steps + 1] = "list " .. tostring(ok) .. (ok and "" or (" " .. tostring(err)))
        if ok then return "list" end
    end
    if info and page and type(page.SelectRecipe) == "function" then
        local ok, err = pcall(page.SelectRecipe, page, info)
        d.steps[#d.steps + 1] = "page " .. tostring(ok) .. (ok and "" or (" " .. tostring(err)))
        if ok then return "page" end
    end
    if api and api.OpenRecipe then
        local ok = pcall(api.OpenRecipe, id)
        d.steps[#d.steps + 1] = "open " .. tostring(ok)
        if ok then return "open" end
    end
    return nil
end

local function Row_OnClick(self)
    local r = self.recipe
    if r then ns.SelectRecipe(r.id) end
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW_H)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("LEFT", 4, 0)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetJustifyH("RIGHT")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", Row_OnClick)
    rows[i] = row
    return row
end

local function Place_(row, y, h)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row:SetHeight(h)
    row:Show()
end

local function HeaderRow(row, text, y)
    row.recipe, row.train = nil, nil
    row.icon:Hide()
    row.text:SetText("|cffffd200" .. text .. "|r")
    row.right:SetText("")
    row:EnableMouse(false)
    Place_(row, y, HEAD_H)
end

local function RecipeRow(row, r, y)
    row.recipe, row.train = r, nil
    row.icon:SetTexture(r.icon)
    row.icon:Show()
    row.text:SetText("|cff" .. (COLOR[r.diff] or "ffffff") .. (r.name or "?") .. "|r")
    local right
    if r.canNow > 0 then
        right = r.vendorOnly and L.UNLIMITED or L.CAN_MAKE:format(r.canNow)
    else
        local m = r.missing[1]
        local what = m and ((m.qty - m.have) .. "x " .. (ns.ItemName(m.itemID) or "?"))
        right = m and (m.kind == "craft" and L.CRAFT_FIRST or L.MISSING):format(what) or ""
    end
    if r.cost > 0 then right = right .. "  " .. Money(r.cost) end
    row.right:SetText(right)
    row:EnableMouse(true)
    Place_(row, y, ROW_H)
end

local function TrainerRow(row, t, y)
    row.recipe, row.train = nil, t
    if t.icon then row.icon:SetTexture(t.icon); row.icon:Show() else row.icon:Hide() end
    row.text:SetText((t.now and "|cff40ff40" or "|cff9d9d9d") .. t.name .. "|r")
    row.right:SetText(L.TRAINER_REQ:format(t.req) .. ((t.cost or 0) > 0 and ("  " .. Money(t.cost)) or ""))
    row:EnableMouse(true)
    Place_(row, y, ROW_H)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function Refresh()
    if not (db and frame) then return end
    local pf = ProfFrame()
    local open = profOpen and ns:Context() ~= nil and (not pf or pf:IsShown())
    if not (db.shown and (open or not db.autoShow)) then frame:Hide(); return end

    frame.jobs:Update()
    local plan = open and ns:Plan(PlanOpts())
    local i, y = 0, 0
    if plan then
        prof:SetText(L.HEADER:format(plan.name, plan.skill, plan.max))
        bar:SetMinMaxValues(0, math.max(1, plan.max))
        bar:SetValue(plan.skill)
        bar:SetShown(plan.max > 0)
        local function section(label, list, fn)
            if #list == 0 then return end
            i = i + 1; HeaderRow(GetRow(i), label, y); y = y - HEAD_H
            for _, e in ipairs(list) do i = i + 1; fn(GetRow(i), e, y); y = y - ROW_H end
        end
        section(L.SEC_NOW, plan.now, RecipeRow)
        section(L.SEC_FARM, plan.farm, RecipeRow)
        if db.trainer then
            if plan.trainerKnown then
                section(L.SEC_TRAINER, plan.trainer, TrainerRow)
            elseif #plan.now + #plan.farm == 0 or plan.skill < plan.max then
                i = i + 1; HeaderRow(GetRow(i), L.SEC_TRAINER, y); y = y - HEAD_H
                i = i + 1
                local row = GetRow(i)
                row.recipe, row.train = nil, nil
                row.icon:Hide(); row.right:SetText("")
                row.text:SetText("|cff9d9d9d" .. L.SEC_TRAINER_NONE .. "|r")
                row:EnableMouse(false)
                Place_(row, y, ROW_H); y = y - ROW_H
            end
        end
        empty:SetText(#plan.now + #plan.farm == 0 and L.NOTHING or "")
    else
        prof:SetText("")
        bar:Hide()
        empty:SetText(L.NO_PROFESSION)
    end
    empty:SetShown(empty:GetText() ~= "" and i == 0)
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].recipe, rows[j].train = nil, nil end
    content:SetHeight(math.max(-y, 1))
    Place()
    frame:Show()
end
ns.Refresh = Refresh

local pending = false
local function RequestRefresh()
    if pending then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; Refresh() end)
end
ns.RequestRefresh = RequestRefresh

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGED", "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "BAG_UPDATE_DELAYED",
    "MERCHANT_SHOW", "MERCHANT_UPDATE", "TRAINER_SHOW", "TRAINER_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        JuliusProfessionDB = JuliusProfessionDB or {}
        db = JuliusProfessionDB
        for k, v in pairs(defaults) do if db[k] == nil then db[k] = v end end
        db.vendor = db.vendor or {}
        db.merchants = db.merchants or {}
        db.trainers = db.trainers or {}
        ns.db = db
        ns:ApplyLocale(db.locale)
        ns.Theme:Init(db)
        Build()
        if ns.BuildOptions then ns:BuildOptions(db) end
        return
    end
    if not db then return end
    if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        local n, npc = ns:LearnMerchant()
        if event == "MERCHANT_SHOW" and n and n > 0 and db.debug then print(PREFIX .. L.LEARNED_VENDOR:format(n, npc or "?")) end
        RequestRefresh()
    elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
        ns:LearnTrainer()
        RequestRefresh()
    elseif event == "TRADE_SKILL_SHOW" then
        profOpen = true
        if db.autoShow then db.shown = true end
        RequestRefresh()
        -- other addons add their tabs beside the window a moment later: place again
        C_Timer.After(1, function() if profOpen and frame:IsShown() then Place() end end)
    elseif event == "TRADE_SKILL_CLOSE" then
        profOpen = false
        if db.autoShow then frame:Hide() else RequestRefresh() end
    else
        RequestRefresh()
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_JULIUSPROFESSION1 = "/jp"
SLASH_JULIUSPROFESSION2 = "/mjp"
SLASH_JULIUSPROFESSION3 = "/julius"
SlashCmdList.JULIUSPROFESSION = function(msg)
    msg = strtrim((msg or ""):lower())
    if msg == "" then
        db.shown = not (frame:IsShown())
        if db.shown then Refresh() else frame:Hide() end
    elseif msg == "config" or msg == "options" then
        ns:OpenOptions()
    elseif msg == "reset" then
        db.point = nil
        print(PREFIX .. L.RESET)
        Refresh()
    elseif msg == "vendors" then
        local n, m = 0, 0
        for _ in pairs(db.vendor) do n = n + 1 end
        for _ in pairs(db.merchants) do m = m + 1 end
        print(PREFIX .. L.VENDORS:format(n, m))
    elseif msg == "debug" then
        db.debug = not db.debug
        local plan = ns:Plan(PlanOpts())
        if not plan then print(PREFIX .. L.NO_PROFESSION); return end
        print(PREFIX .. ("%s %d/%d now=%d farm=%d trainer=%d"):format(plan.name, plan.skill, plan.max, #plan.now, #plan.farm, #plan.trainer))
        for _, list in ipairs({ plan.now, plan.farm }) do
            for _, r in ipairs(list) do
                local src = {}
                for _, g in ipairs(r.reagents) do src[#src + 1] = g.itemID .. "x" .. g.qty .. ":" .. g.kind .. "(" .. g.have .. ")" end
                print(("  #%d %s diff=%s ups=%s can=%s cost=%d | %s"):format(r.id, r.name or "?", tostring(r.diff),
                    tostring(r.skillUps), r.canNow == math.huge and "inf" or tostring(r.canNow), r.cost, table.concat(src, " ")))
            end
        end
    elseif msg:match("^lang") then
        local arg = strtrim(msg:sub(5))
        local available = table.concat(ns:AvailableLocales(), ", ")
        if arg == "" or arg == "auto" then
            db.locale = nil
            local code = ns:ApplyLocale(nil)
            print(PREFIX .. L.LANG_AUTO:format(ns.Locales[code]._name, code))
        else
            local code
            for c in pairs(ns.Locales) do if c:lower() == arg then code = c end end
            if code then
                db.locale = code
                ns:ApplyLocale(code)
                print(PREFIX .. L.LANG_SET:format(ns.Locales[code]._name, code))
            else
                print(PREFIX .. L.LANG_UNKNOWN:format(arg, available))
            end
        end
        Refresh()
    else
        print(PREFIX .. L.HELP1)
        print(PREFIX .. L.HELP2)
        print(PREFIX .. L.HELP3:format(table.concat(ns:AvailableLocales(), ", ")))
    end
end

function JuliusProfession_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then ns:OpenOptions() else SlashCmdList.JULIUSPROFESSION("") end
end
