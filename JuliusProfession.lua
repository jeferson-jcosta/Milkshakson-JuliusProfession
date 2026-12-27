-- Milkshakson - Julius Profession
-- Level a profession without the Auction House: what to craft next with
-- your bags, NPC-sold materials and what you gather or loot.
local ADDON, ns = ...
local L = ns.L

local PREFIX = "|cff33ff99[Julius]|r "
local W, H = 340, 430
local ROW_H, HEAD_H, REC_H, GAP = 20, 24, 44, 8   -- note row, section header, recipe row (2 lines), between sections
local FOOT = 46                                    -- footer: "4 jobs" + "only my bags" checks, what is hidden under them
local COLOR = { [0] = "ff8040", [1] = "ffff00", [2] = "40c040" }

local defaults = { shown = true, autoShow = true, attach = true, yellow = true, green = false,
    bank = true, trainer = true, cheapest = true, rich = false, point = nil, locale = nil,
    favAlert = true, favScreen = true, tooltipUses = true, openWithProf = true, quietProf = {} }

local db
local function PlanOpts()
    return { yellow = db.yellow, green = db.green, bank = db.bank, cheapest = db.cheapest, rich = db.rich }
end
local frame, scroll, content, title, empty, prof, bar, skillText, jobsCheck, bagsCheck, hiddenBtn, keepBtn
local TOP = 30          -- header band (addon name, gear, close)
local SUB = 50          -- profession line + skill bar under it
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
-- At a profession trainer (TRAINER_SHOW / TRAINER_CLOSED): which profession it teaches.
local trainerOpen, trainerProf = false, nil
local function TrainerMode() return trainerOpen and not profOpen and trainerProf ~= nil end

-- Things other addons (or the game) put along the right edge of the
-- profession window, e.g. a column of profession tabs: the window goes after
-- the last one shown there, so nothing is covered. Found by position at run
-- time (frames that start at that edge, overlap it in height and are narrow).
-- Never touches protected frames (action bars, their buttons...): reading the
-- position of one from addon code tainted the action buttons (2026-12-20:
-- ADDON_ACTION_BLOCKED MultiBarBottomLeftButton1:SetShown, then ~1000
-- SetCooldown "secret values" errors). Not in combat at all.
local lastEdge = 0
local function EdgeRight(pf)
    if InCombatLockdown and InCombatLockdown() then return lastEdge end
    local edge, top, bottom = pf:GetRight(), pf:GetTop(), pf:GetBottom()
    if not (edge and top and bottom) then return nil end
    local right = edge
    local function look(f, depth)
        if not f or f == frame or f == pf then return end
        if f.IsForbidden and f:IsForbidden() then return end
        if f.IsProtected then
            local okP, prot, explicit = pcall(f.IsProtected, f)
            if not okP or prot or explicit then return end
        end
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
    lastEdge = right - edge
    return lastEdge
end
ns.EdgeRight = EdgeRight

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function Place()
    frame:ClearAllPoints()
    local tf = TrainerMode() and _G.ClassTrainerFrame
    local pf = ProfFrame()
    if db.attach and tf and tf:IsShown() then
        frame:SetPoint("TOPLEFT", tf, "TOPRIGHT", 2, 0)
    elseif db.attach and pf and pf:IsShown() and not TrainerMode() then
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
    -- always in front while open (other addons' trackers sit on HIGH);
    -- menus and tooltips stay above it (FULLSCREEN_DIALOG / TOOLTIP)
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
    frame:SetMovable(true)
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(frame) end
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

    -- theme (faction crest): click Alliance / Horde, right click my faction
    local theme = ns.Theme:Switch(frame)
    frame.theme = theme
    theme:SetSize(18, 18)
    theme:SetPoint("RIGHT", gear, "LEFT", -4, 0)
    -- "Sell at a vendor": the materials you marked (Sell.lua)
    local sell = CreateFrame("Button", "JuliusProfessionSellOpen", frame)
    sell:SetSize(18, 18)
    sell:SetPoint("RIGHT", theme, "LEFT", -4, 0)
    sell:SetNormalTexture("Interface\\Icons\\INV_Misc_Bag_10")
    sell:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    sell:SetScript("OnClick", function() if ns.Sell then ns.Sell:Toggle() end end)
    sell:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.SELL_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.SELL_OPEN_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sell:SetScript("OnLeave", GameTooltip_Hide)
    -- "For your characters": what your other characters can make for each one (Alts.lua)
    local alts = CreateFrame("Button", "JuliusProfessionAltsOpen", frame)
    alts:SetSize(18, 18)
    alts:SetPoint("RIGHT", sell, "LEFT", -4, 0)
    alts:SetNormalTexture("Interface\\Icons\\INV_Chest_Cloth_17")
    alts:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    alts:SetScript("OnClick", function() if ns.Alts then ns.Alts:Toggle() end end)
    alts:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.ALTS_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.ALTS_OPEN_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    alts:SetScript("OnLeave", GameTooltip_Hide)
    title:SetPoint("RIGHT", alts, "LEFT", -6, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)

    -- the profession: name and skill on one line, a thick bar under it with
    -- the part done filled and the percentage written on it
    prof = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.prof = prof
    prof:SetPoint("TOPLEFT", 12, -(TOP + 8))
    prof:SetJustifyH("LEFT")
    skillText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.skillText = skillText
    skillText:SetPoint("TOPRIGHT", -12, -(TOP + 8))
    skillText:SetJustifyH("RIGHT")
    local barBorder = frame:CreateTexture(nil, "BORDER")
    barBorder:SetPoint("TOPLEFT", 11, -(TOP + 25))
    barBorder:SetPoint("TOPRIGHT", -11, -(TOP + 25))
    barBorder:SetHeight(16)
    barBorder:SetColorTexture(0, 0, 0, 1)
    bar = CreateFrame("StatusBar", nil, frame)
    frame.bar = bar
    bar:SetPoint("TOPLEFT", barBorder, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", barBorder, "BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0.22, 0.22, 0.24, 1)      -- the part still to go: grey, clearly not filled
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    bar.border = barBorder
    bar:Hide()
    barBorder:Hide()

    empty = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.empty = empty
    empty:SetPoint("TOPLEFT", 14, -(TOP + SUB + 10))
    empty:SetPoint("RIGHT", -14, 0)
    empty:SetJustifyH("LEFT")

    -- maxed profession: our own happy coin (original art, Media/HappyCoin.tga),
    -- the text under it and "don't open with this profession" (tips and alerts stay)
    local party = CreateFrame("Frame", "JuliusProfessionMaxed", frame)
    frame.maxed = party
    party:SetPoint("TOPLEFT", 14, -(TOP + SUB + 10))
    party:SetPoint("RIGHT", -14, 0)
    party:SetHeight(110)
    party.coin = party:CreateTexture(nil, "ARTWORK")
    party.coin:SetSize(96, 96)
    party.coin:SetPoint("TOP", 0, -4)
    party.coin:SetTexture("Interface\\AddOns\\Milkshakson-JuliusProfession\\Media\\HappyCoin")
    party.quiet = CreateFrame("CheckButton", "JuliusProfessionQuiet", frame, "UICheckButtonTemplate")
    party.quiet:SetSize(22, 22)
    party.quiet.label = party.quiet:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    party.quiet.label:SetPoint("LEFT", party.quiet, "RIGHT", 2, 0)
    party.quiet:SetScript("OnClick", function(self)
        local name = rawget(party, "prof")
        if name then db.quietProf[name] = self:GetChecked() and true or nil end
    end)
    party.quiet:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.QUIET_LABEL, 1, 0.82, 0)
        GameTooltip:AddLine(L.QUIET_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    party.quiet:SetScript("OnLeave", GameTooltip_Hide)
    party:Hide()
    party.quiet:Hide()

    -- footer: "Julius with 4 jobs" (may use the Auction House) and what it hides
    local fline = frame:CreateTexture(nil, "ARTWORK")
    fline:SetPoint("BOTTOMLEFT", 4, FOOT + 4)
    fline:SetPoint("BOTTOMRIGHT", -4, FOOT + 4)
    fline:SetHeight(1)
    ns.Theme:Skin(fline, "accent", 0.5)
    jobsCheck = CreateFrame("CheckButton", "JuliusProfessionJobs", frame, "UICheckButtonTemplate")
    frame.jobs = jobsCheck
    jobsCheck:SetSize(22, 22)
    jobsCheck:SetPoint("BOTTOMLEFT", 8, 24)
    jobsCheck.label = jobsCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    jobsCheck.label:SetPoint("LEFT", jobsCheck, "RIGHT", 2, 0)
    local function JobsTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.CFG_RICH, 1, 0.82, 0)
        GameTooltip:AddLine(db.rich and L.JOBS_ON or L.JOBS_OFF, 1, 1, 1, true)
        GameTooltip:AddLine(L.CFG_RICH_TIP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end
    jobsCheck:SetScript("OnClick", function(self)
        db.rich = self:GetChecked() and true or false
        JobsTip(self)
        ns.Refresh()
    end)
    jobsCheck:SetScript("OnEnter", JobsTip)
    jobsCheck:SetScript("OnLeave", GameTooltip_Hide)
    -- "Only my bags": the bank does not count (the same setting as in the options)
    bagsCheck = CreateFrame("CheckButton", "JuliusProfessionBags", frame, "UICheckButtonTemplate")
    frame.bags = bagsCheck
    bagsCheck:SetSize(22, 22)
    bagsCheck:SetPoint("BOTTOMLEFT", 176, 24)
    bagsCheck.label = bagsCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bagsCheck.label:SetPoint("LEFT", bagsCheck, "RIGHT", 2, 0)
    local function BagsTip(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.BAGS_LABEL, 1, 0.82, 0)
        GameTooltip:AddLine(L.BAGS_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end
    bagsCheck:SetScript("OnClick", function(self)
        db.bank = not self:GetChecked()
        BagsTip(self)
        ns.Refresh()
    end)
    bagsCheck:SetScript("OnEnter", BagsTip)
    bagsCheck:SetScript("OnLeave", GameTooltip_Hide)
    -- "Save materials" (Keep.lua): how many are saved; click for the list
    keepBtn = CreateFrame("Button", "JuliusProfessionKeepOpen", frame)
    frame.keep = keepBtn
    keepBtn:SetPoint("BOTTOMRIGHT", -12, 5)
    keepBtn:SetSize(120, 16)
    keepBtn.text = keepBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    keepBtn.text:SetPoint("RIGHT")
    keepBtn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    keepBtn:SetScript("OnClick", function() if ns.Keep then ns.Keep:Toggle() end end)
    keepBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.KEEP_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.KEEP_NOTE, 1, 1, 1, true)
        local list = rawget(self, "list") or {}
        if #list > 0 then GameTooltip:AddLine(L.KEEP_HIDDEN, 1, 0.82, 0) end
        for _, h in ipairs(list) do
            local name = h.train and L.HIDDEN_TRAIN:format(h.name or "?") or (h.name or "?")
            GameTooltip:AddLine(L.HIDDEN_LINE:format(name, ns.ItemName(h.item) or ("#" .. h.item)), 1, 1, 1, true)
        end
        GameTooltip:AddLine(L.KEEP_CLICK, 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    keepBtn:SetScript("OnLeave", GameTooltip_Hide)
    hiddenBtn = CreateFrame("Button", nil, frame)
    frame.hidden = hiddenBtn
    hiddenBtn:SetPoint("BOTTOMLEFT", 12, 5)
    hiddenBtn:SetPoint("RIGHT", keepBtn, "LEFT", -6, 0)
    hiddenBtn:SetHeight(16)
    hiddenBtn.text = hiddenBtn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hiddenBtn.text:SetPoint("LEFT")
    hiddenBtn.text:SetPoint("RIGHT")
    hiddenBtn.text:SetWordWrap(false)
    hiddenBtn.text:SetJustifyH("LEFT")
    hiddenBtn:SetScript("OnEnter", function(self)
        local list = self.list
        if not (list and #list > 0) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.HIDDEN_TITLE, 1, 0.82, 0)
        for _, h in ipairs(list) do
            local name = h.train and L.HIDDEN_TRAIN:format(h.name or "?") or (h.name or "?")
            GameTooltip:AddLine(L.HIDDEN_LINE:format(name, ns.ItemName(h.item) or ("#" .. h.item)), 1, 1, 1, true)
        end
        GameTooltip:AddLine(L.HIDDEN_HOW, 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    hiddenBtn:SetScript("OnLeave", GameTooltip_Hide)

    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 6, -(TOP + SUB))
    scroll:SetPoint("BOTTOMRIGHT", -6, FOOT + 8)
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

-- Up to which skill a recipe still gives points: "yellow 180 · green 195 · grey 210"
-- (all from SkillUp Forever when installed; the grey point alone from the game).
local function BandsText(b)
    if not b or not b.grey then return nil end
    if b.full then
        return L.BANDS:format("|cffffff00" .. b.yellow .. "|r", "|cff40c040" .. b.green .. "|r", "|cff9d9d9d" .. b.grey .. "|r")
    end
    return L.BANDS_GREY:format("|cff9d9d9d" .. b.grey .. "|r")
end
ns.BandsText = BandsText

local function SourceLine(g)
    local name = ns.ItemName(g.itemID) or ("#" .. g.itemID)
    local parts = { ("%dx %s"):format(g.qty, name),
        (g.inBank or 0) > 0 and L.SRC_BAGS_BANK:format(g.bags or 0, g.inBank) or L.SRC_BAGS:format(g.have or 0) }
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

-- Why learn a trainer recipe, one line per reason (planner gives the keys).
local function WhyText(w)
    local k = w[1]
    if k == "LATER" then return L.WHY_LATER:format(w[2], w[3]) end
    if k == "NOTHING" then return L.WHY_NOTHING end
    if k == "COLOR" then
        if w[2] == ns.DIFF.ORANGE then return L.WHY_ORANGE end
        if w[2] == ns.DIFF.YELLOW then return L.WHY_YELLOW end
        return L.WHY_GREEN
    end
    if k == "GUESS" then return w[2] > 0 and L.WHY_GUESS:format(w[2]) or L.WHY_UNKNOWN end
    if k == "BETTER" then return L.WHY_BETTER:format(w[2] or "?") end
    if k == "CHEAPER" then return L.WHY_CHEAPER:format(w[2] or "?") end
    if k == "LIKE" then
        local c = w[2] == ns.DIFF.ORANGE and L.COL_ORANGE or w[2] == ns.DIFF.YELLOW and L.COL_YELLOW or L.COL_GREEN
        return L.WHY_LIKE:format(w[3] or "?", c)
    end
    if k == "AH" then return L.TIP_NEEDS_AH end
    return ""
end

local function Row_OnEnter(self)
    local r, t = rawget(self, "recipe"), rawget(self, "train")
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    -- the item made, skill-up chance and every material with where it comes from
    local function Recipe(x)
        if x.diff ~= nil then GameTooltip:AddLine(L.TIP_SKILLUP:format(DiffText(x.diff)), 1, 1, 1) end
        local bt = BandsText(x.bands)
        if bt then GameTooltip:AddLine(bt, 0.85, 0.85, 0.85, true) end
        if x.needsAH then GameTooltip:AddLine(L.TIP_NEEDS_AH, 1, 0.5, 0.3, true) end
        if x.cd then GameTooltip:AddLine(L.TIP_CD, 1, 0.82, 0.3, true) end
        for _, g in ipairs(x.reagents) do
            local col = (g.kind == "vendor" or g.kind == "ah") and { 0.6, 0.9, 1 } or (g.have >= g.qty and { 0.4, 1, 0.4 } or { 1, 0.6, 0.4 })
            GameTooltip:AddLine(SourceLine(g), col[1], col[2], col[3], true)
        end
        if (x.cost or 0) > 0 then
            local n = x.vendorOnly and 5 or math.max(1, math.min(x.canNow or 1, 20))
            GameTooltip:AddLine(L.TIP_SHOP:format(n, Money(x.cost * n)), 0.8, 0.8, 0.8, true)
        end
        if (x.value or 0) > 0 then GameTooltip:AddLine(L.TIP_VALUE:format(Money(x.value)), 0.8, 0.8, 0.8, true) end
    end
    if r then
        ItemTip(r.output, r.name)
        Recipe(r)
        GameTooltip:AddLine(L.TIP_CLICK, 0.5, 0.8, 1)
    elseif t then
        ItemTip(t.output, t.name)
        if t.r then Recipe(t.r); GameTooltip:AddLine(" ") end
        GameTooltip:AddLine(L.WHY_TITLE, 1, 0.82, 0)
        for _, w in ipairs(t.why or {}) do GameTooltip:AddLine("- " .. WhyText(w), 1, 1, 1, true) end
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

-- The recipe selected (clicked here or in the game's window): highlighted.
ns.selected = nil
local Refresh

local function Row_OnClick(self)
    local r = self.recipe
    if r then
        ns.selected = r.id
        ns.SelectRecipe(r.id)
        if Refresh then Refresh() end
    end
end

local function ItemIcon(itemID)
    return (C_Item and C_Item.GetItemIconByID and ns.Call(C_Item.GetItemIconByID, itemID))
        or (GetItemIcon and ns.Call(GetItemIcon, itemID)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- One material under the recipe name: icon + "have/need", the item's tooltip.
local CHIP_W = 58
local BANK_ICON = " |TInterface\\Minimap\\Tracking\\Banker:12:12|t"
local KEEP_ICON = " |TInterface\\LFGFrame\\UI-LFG-ICON-LOCK:12:12|t"   -- saved (Keep.lua)
local function Chip_OnEnter(self)
    local g = rawget(self, "g")   -- (rawget: frames may answer unknown keys)
    if not g then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ItemTip(g.itemID, ns.ItemName(g.itemID))
    local col = (g.kind == "vendor" or g.kind == "ah") and { 0.6, 0.9, 1 } or (g.have >= g.qty and { 0.4, 1, 0.4 } or { 1, 0.6, 0.4 })
    GameTooltip:AddLine(SourceLine(g), col[1], col[2], col[3], true)
    GameTooltip:AddLine(ns.Keep and ns.Keep:Marked(g.itemID) and L.KEEP_CHIP_ON or L.KEEP_CHIP_OFF, 1, 0.82, 0.3, true)
    if g.craft and g.craft.id then GameTooltip:AddLine(L.TIP_CHIP_CRAFT:format(g.craft.name or "?"), 0.5, 0.8, 1, true) end
    GameTooltip:Show()
end

-- a material one of your recipes makes: the click opens that recipe; right
-- click: save it (not spent on levelling) / stop saving it
local function Chip_OnClick(self, row, button)
    local g = rawget(self, "g")
    if button == "RightButton" then
        if g and ns.Keep then ns.Keep:Set(g.itemID, not ns.Keep:Marked(g.itemID)) end
        return
    end
    if g and g.craft and g.craft.id then
        ns.selected = g.craft.id
        ns.SelectRecipe(g.craft.id)
        if Refresh then Refresh() end
    else
        Row_OnClick(row)
    end
end

local function GetChip(row, k)
    row.chips = rawget(row, "chips") or {}
    if row.chips[k] then return row.chips[k] end
    local c = CreateFrame("Button", nil, row)
    c:SetSize(CHIP_W, 18)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(16, 16)
    c.icon:SetPoint("LEFT", 0, 0)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.count = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.count:SetPoint("LEFT", c.icon, "RIGHT", 3, 0)
    c:SetScript("OnEnter", Chip_OnEnter)
    c:SetScript("OnLeave", GameTooltip_Hide)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnClick", function(self, button) Chip_OnClick(self, row, button) end)
    row.chips[k] = c
    return c
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW_H)
    -- background: a faint band on every other row; section headers get the theme colour
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.band = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.band:SetAllPoints()
    ns.Theme:Skin(row.band, "accent", 0.28)
    row.sel = row:CreateTexture(nil, "BORDER")
    row.sel:SetAllPoints()
    ns.Theme:Skin(row.sel, "accent", 0.22)
    row.selBar = row:CreateTexture(nil, "ARTWORK")
    row.selBar:SetPoint("TOPLEFT"); row.selBar:SetPoint("BOTTOMLEFT")
    row.selBar:SetWidth(3)
    ns.Theme:Skin(row.selBar, "accent", 1)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetJustifyH("RIGHT")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.head = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.head:SetPoint("LEFT", 8, 0)
    ns.Theme:Skin(row.head, "title")
    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(true)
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

-- reset a pooled row to: nothing shown but what the kind sets
local function Clear(row)
    row.recipe, row.train = nil, nil
    row.text:SetWordWrap(false)
    row.icon:Hide(); row.text:SetText(""); row.right:SetText(""); row.head:SetText(""); row.sub:SetText("")
    row.band:Hide(); row.sel:Hide(); row.selBar:Hide()
    row.bg:SetColorTexture(0, 0, 0, 0)
    for _, c in ipairs(rawget(row, "chips") or {}) do c:Hide(); c.g = nil end
end

-- top line of a two-line row: icon, name, right text
local function TopLine(row)
    row.icon:ClearAllPoints(); row.icon:SetPoint("TOPLEFT", 8, -4)
    row.right:ClearAllPoints(); row.right:SetPoint("TOPRIGHT", -8, -7)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.sub:ClearAllPoints()
    row.sub:SetPoint("TOPLEFT", 32, -26)
    row.sub:SetWidth(W - 12 - 32 - 8)   -- fixed width: the reason wraps, whole
end

local function HeaderRow(row, text, y)
    Clear(row)
    row.band:Show()
    row.head:SetText(text)
    row:EnableMouse(false)
    Place_(row, y, HEAD_H)
end

local function NoteRow(row, text, y)
    Clear(row)
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", 10, -4)
    row.text:SetWidth(W - 12 - 18)
    row.text:SetWordWrap(true)              -- the whole note, on as many lines as it takes
    row.text:SetText("|cff9d9d9d" .. text .. "|r")
    local h = math.max(ROW_H, math.ceil(tonumber(row.text:GetStringHeight()) or 12) + 8)
    row:EnableMouse(false)
    Place_(row, y, h)
    return h
end

local function Stripe(row, n)
    if n % 2 == 0 then row.bg:SetColorTexture(1, 1, 1, 0.035) end
end

-- seconds -> "3d 4h" / "5h 20m" / "12m"
local function Duration(s)
    s = math.max(0, math.floor(tonumber(s) or 0))
    local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
    if d > 0 then return ("%dd %dh"):format(d, h) end
    if h > 0 then return ("%dh %dm"):format(h, m) end
    return ("%dm"):format(math.max(1, m))
end

local Chips
local function RecipeRow(row, r, y, n)
    Clear(row)
    row.recipe = r
    TopLine(row)
    Stripe(row, n)
    row.icon:SetTexture(r.icon)
    row.icon:Show()
    row.text:SetText("|cff" .. (COLOR[r.diff] or "ffffff") .. (r.name or "?") .. "|r")
    local right
    if r.cd and (r.wait or r.charges == 0) then
        right = r.wait and L.CD_READY_IN:format(Duration(r.wait)) or L.CD_TAG
    elseif r.cd and r.canNow > 0 then
        right = L.CAN_MAKE:format(r.canNow) .. " · " .. L.CD_TAG
    elseif r.canNow > 0 then
        right = r.vendorOnly and L.UNLIMITED or L.CAN_MAKE:format(r.canNow)
    else
        local m = r.missing[1]
        right = m and (m.kind == "craft" and L.CRAFT_FIRST_SHORT or L.MISSING_SHORT) or ""
    end
    if r.cost > 0 then right = right .. "  " .. Money(r.cost) end
    row.right:SetText(right)
    Chips(row, r.reagents)
    local on = ns.selected ~= nil and ns.selected == r.id
    row.sel:SetShown(on); row.selBar:SetShown(on)
    row:EnableMouse(true)
    Place_(row, y, REC_H)
end

-- the materials, one by one, under the name
function Chips(row, reagents)   -- (local, declared above RecipeRow)
    local x = 32
    for k, g in ipairs(reagents) do
        local c = GetChip(row, k)
        c.g = g
        c.icon:SetTexture(ItemIcon(g.itemID))
        local col = (g.kind == "vendor" or g.kind == "ah") and "99e6ff" or (g.have >= g.qty and "66ff66" or "ff9966")
        -- the bank icon when what you have is (partly) in the bank: go get it first
        local bank = (g.inBank or 0) > 0 and (g.bags or 0) < g.qty and BANK_ICON or ""
        if ns.Keep and ns.Keep:Marked(g.itemID) then bank = bank .. KEEP_ICON end
        c.count:SetText(("|cff%s%d/%d|r%s"):format(col, math.min(g.have, 999), g.qty, bank))
        local w = 19 + math.ceil(c.count:GetStringWidth() or 30)
        c:SetWidth(w)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", row, "TOPLEFT", x, -24)
        x = x + w + 10
        c:Show()
    end
end

local function TrainerRow(row, t, y, n)
    Clear(row)
    row.train = t
    TopLine(row)
    Stripe(row, n)
    row.icon:SetTexture(t.icon or "Interface\\Icons\\INV_Misc_Book_09")
    row.icon:Show()
    row.text:SetText((t.now and "|cff40ff40" or "|cff9d9d9d") .. t.name .. "|r")
    row.right:SetText(L.TRAINER_REQ:format(t.req) .. ((t.cost or 0) > 0 and ("  " .. Money(t.cost)) or ""))
    -- its materials under the name (as a recipe to craft), then the reason
    local top = 26
    if t.r and t.r.reagents and #t.r.reagents > 0 then
        Chips(row, t.r.reagents)
        top = 46
        row.sub:ClearAllPoints()
        row.sub:SetPoint("TOPLEFT", 32, -top)
    end
    -- why: the first reason on the row, all of them in the tooltip
    -- up to which skill it gives points, then why: the first reason, all in the tooltip
    local w = t.why and t.why[1]
    local lines = {}
    local bt = BandsText(t.bands)
    if bt then lines[#lines + 1] = "|cffd0d0d0" .. bt .. "|r" end
    if w then lines[#lines + 1] = "|cffd0d0d0" .. WhyText(w) .. "|r" end
    row.sub:SetText(table.concat(lines, "\n"))
    -- the whole reason, on as many lines as it takes
    local h = math.max(REC_H, top + math.ceil(tonumber(row.sub:GetStringHeight()) or 12) + 6)
    row:EnableMouse(true)
    Place_(row, y, h)
    return h
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
-- footer: the "4 jobs" check and what it hides (or that nothing needs the AH)
local function Footer(plan)
    jobsCheck:SetChecked(db.rich and true or false)
    jobsCheck.label:SetText(L.JOBS_LABEL)
    bagsCheck:SetChecked(not db.bank)
    bagsCheck.label:SetText(L.BAGS_LABEL)
    local list, txt = plan and plan.hiddenAH or {}, ""
    if plan and not plan.maxed then
        if db.rich then txt = L.RICH_ON
        elseif #list > 0 then txt = "|cffff9966" .. L.HIDDEN_AH:format(#list) .. "|r"
        else txt = L.HIDDEN_NONE end
    end
    hiddenBtn.list = list
    hiddenBtn.text:SetText(txt)
    local kept = ns.Keep and ns.Keep:Count() or 0
    keepBtn.list = plan and plan.hiddenKeep or {}
    keepBtn.text:SetText(kept > 0 and L.KEEP_COUNT:format(kept) or L.KEEP_TITLE)
    keepBtn:SetWidth(math.ceil(tonumber(keepBtn.text:GetStringWidth()) or 110) + 4)
end

function Refresh()
    if not (db and frame) then return end
    local pf = ProfFrame()
    local open = profOpen and ns:Context() ~= nil and (not pf or pf:IsShown())
    local atTrainer = not open and TrainerMode()
    if not (db.shown and (open or atTrainer or not db.autoShow)) then frame:Hide(); return end

    local plan
    if open then plan = ns:Plan(PlanOpts())
    elseif atTrainer then plan = ns:PlanTrainer(PlanOpts(), trainerProf) end
    -- not opened with the profession (option, or this profession muted on its
    -- maxed screen): the plan above still ran, so tooltips and alerts stay fresh
    if plan and not ns.manual and (not db.openWithProf or db.quietProf[plan.name]) then frame:Hide(); return end
    local party = frame.maxed
    party:SetShown(plan and plan.maxed or false)
    party.quiet:SetShown(plan and plan.maxed and not plan.capped or false)
    empty:ClearAllPoints()
    if plan and plan.maxed then
        party.prof = plan.name
        party.quiet:SetChecked(db.quietProf[plan.name] and true or false)
        party.quiet.label:SetText(L.QUIET_LABEL)
        empty:SetPoint("TOPLEFT", party, "BOTTOMLEFT", 0, -6)
        empty:SetPoint("RIGHT", -14, 0)
        empty:SetJustifyH("CENTER")
    else
        empty:SetPoint("TOPLEFT", 14, -(TOP + SUB + 10))
        empty:SetPoint("RIGHT", -14, 0)
        empty:SetJustifyH("LEFT")
    end
    local i, y = 0, 0
    if plan then
        prof:SetText(plan.name)
        local pct = plan.max > 0 and math.floor(plan.skill * 100 / plan.max) or 0
        skillText:SetText(L.SKILL_OF:format(plan.skill, plan.max))
        local a = ns.Theme:Get().accent
        bar:SetStatusBarColor(a[1], a[2], a[3])
        bar:SetMinMaxValues(0, math.max(1, plan.max))
        bar:SetValue(plan.skill)
        bar.text:SetText(pct .. "%")
        bar:SetShown(plan.max > 0)
        bar.border:SetShown(plan.max > 0)
        local function section(label, list, fn)
            if #list == 0 then return end
            if i > 0 then y = y - GAP end
            i = i + 1; HeaderRow(GetRow(i), label, y); y = y - HEAD_H
            for n, e in ipairs(list) do i = i + 1; y = y - (fn(GetRow(i), e, y, n) or REC_H) end
        end
        if plan.maxed then
            if plan.capped then
                empty:SetText(L.CAPPED_TITLE .. "\n\n" .. L.CAPPED:format(plan.name, plan.skill, plan.max))
            else
                empty:SetText(L.MAXED_TITLE .. "\n\n" .. L.MAXED:format(plan.name, plan.skill, plan.max))
            end
        elseif plan.atTrainer then
            -- at the trainer: what to learn now, then the next skill steps
            local now, later, steps = {}, {}, {}
            for _, t in ipairs(plan.trainerAll or {}) do
                if t.now then now[#now + 1] = t
                else
                    if not later[t.req] then later[t.req] = {}; steps[#steps + 1] = t.req end
                    table.insert(later[t.req], t)
                end
            end
            table.sort(steps)
            local function cut(list) return (db.cheapest and #list > 1) and { list[1] } or list end
            section(L.SEC_TRAIN_NOW:format(plan.skill), cut(now), TrainerRow)
            if #now == 0 then
                i = i + 1; HeaderRow(GetRow(i), L.SEC_TRAIN_NOW:format(plan.skill), y); y = y - HEAD_H
                i = i + 1; y = y - NoteRow(GetRow(i), L.TRAIN_NONE, y)
            end
            for k = 1, math.min(#steps, 4) do
                section(L.SEC_TRAIN_AT:format(steps[k]), cut(later[steps[k]]), TrainerRow)
            end
            empty:SetText("")
        else
            section(L.SEC_NOW, plan.now, RecipeRow)
            section(L.SEC_FARM, plan.farm, RecipeRow)
            section(L.SEC_COOLDOWN, plan.cooldown or {}, RecipeRow)
            if db.trainer then
                if plan.trainerKnown then
                    section(L.SEC_TRAINER, plan.trainer, TrainerRow)
                else
                    if i > 0 then y = y - GAP end
                    i = i + 1; HeaderRow(GetRow(i), L.SEC_TRAINER, y); y = y - HEAD_H
                    i = i + 1; y = y - NoteRow(GetRow(i), L.SEC_TRAINER_NONE, y)
                end
            end
            empty:SetText(#plan.now + #plan.farm + #(plan.cooldown or {}) == 0
                and (#plan.hiddenKeep > 0 and L.KEEP_ALL:format(#plan.hiddenKeep) or L.NOTHING) or "")
        end
    else
        prof:SetText("")
        skillText:SetText("")
        bar:Hide(); bar.border:Hide()
        empty:SetText(atTrainer and L.TRAIN_NO_SNAP:format(trainerProf) or L.NO_PROFESSION)
    end
    Footer(plan)
    empty:SetShown(empty:GetText() ~= "" and i == 0)
    if plan and plan.maxed then
        empty:Show()
        party.quiet:ClearAllPoints()
        party.quiet:SetPoint("TOP", empty, "BOTTOM", -80, -12)
    end
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].recipe, rows[j].train = nil, nil end
    content:SetHeight(math.max(-y, 1))
    Place()
    if not frame:IsShown() then frame:Raise() end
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
    "MERCHANT_SHOW", "MERCHANT_UPDATE", "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED" }) do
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
        db.keep = db.keep or {}         -- itemID -> true: saved, not spent on levelling (Keep.lua)
        db.sell = db.sell or {}         -- itemID -> true: marked to sell at a vendor (Sell.lua)
        ns.db = db
        ns:ApplyLocale(db.locale)
        ns.Theme:Init(db)
        Build()
        -- a recipe picked in the game's profession window: highlighted here too
        -- (the game's own callback, read only)
        if EventRegistry and EventRegistry.RegisterCallback then
            pcall(EventRegistry.RegisterCallback, EventRegistry, "ProfessionsRecipeListMixin.Event.OnRecipeSelected",
                function(_, info)
                    local id = type(info) == "table" and info.recipeID
                    if id and id ~= ns.selected then ns.selected = id; RequestRefresh() end
                end, ns)
        end
        if ns.BuildOptions then ns:BuildOptions(db) end
        return
    end
    if not db then return end
    if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        local n, npc = ns:LearnMerchant()
        if event == "MERCHANT_SHOW" and n and n > 0 and db.debug then print(PREFIX .. L.LEARNED_VENDOR:format(n, npc or "?")) end
        RequestRefresh()
    elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then
        local p = ns:LearnTrainer()
        if event == "TRAINER_SHOW" then ns.atNPC = true end
        -- a profession trainer (its recipes have a skill requirement): what to
        -- learn there opens too. The list can come empty on TRAINER_SHOW and
        -- arrive with TRAINER_UPDATE, so both are looked at while you're there.
        db.lastTrainer = { t = time and time() or 0, event = event, prof = p,
            n = ns.Call(GetNumTrainerServices) or -1, snap = p and ns:Snap(p) ~= nil or false }
        if ns.atNPC and p and not trainerOpen then
            trainerOpen, trainerProf = true, p
            if db.autoShow then db.shown = true end
        end
        RequestRefresh()
    elseif event == "TRAINER_CLOSED" then
        local was = TrainerMode()
        trainerOpen, trainerProf, ns.atNPC = false, nil, false
        ns.manual = false
        if was and db.autoShow then frame:Hide() else RequestRefresh() end
    elseif event == "TRADE_SKILL_SHOW" then
        profOpen = true
        if db.autoShow then db.shown = true end
        RequestRefresh()
        -- other addons add their tabs beside the window a moment later: place again
        C_Timer.After(1, function() if profOpen and frame:IsShown() then Place() end end)
    elseif event == "TRADE_SKILL_CLOSE" then
        profOpen = false
        ns.manual = false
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
        ns.manual = db.shown   -- opened by hand: shown even where it doesn't open by itself
        if db.shown then Refresh() else frame:Hide() end
    elseif msg == "config" or msg == "options" then
        ns:OpenOptions()
    elseif msg == "reset" then
        db.point = nil
        print(PREFIX .. L.RESET)
        Refresh()
    elseif msg == "sell" or msg == "vender" then
        if ns.Sell then ns.Sell:Toggle() end
    elseif msg == "keep" or msg == "guardar" then
        if ns.Keep then ns.Keep:Toggle() end
    elseif msg == "alts" or msg == "personagens" then
        if ns.Alts then ns.Alts:Toggle() end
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
        print(PREFIX .. L.HELP4)
        print(PREFIX .. L.HELP5)
        print(PREFIX .. L.HELP6)
    end
end

function JuliusProfession_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then ns:OpenOptions() else SlashCmdList.JULIUSPROFESSION("") end
end
