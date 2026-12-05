-- Favorite recipes: the game's own star in the profession window (e.g. your
-- bags). Kept in the profession snapshot, so with the window closed Julius
-- still counts the materials in your bags; when a favorite turns makeable it
-- tells you (chat, or Milkshakson-Phone when installed) and with a card on screen.
local _, ns = ...
local F = {}
ns.Fav = F

local issecret = function(v) local f = issecretvalue return f ~= nil and f(v) or false end
local function Call(f, ...) if type(f) ~= "function" then return nil end local ok, a = pcall(f, ...) if ok then return a end end

local function Bags(itemID)
    local n = (C_Item and C_Item.GetItemCount and Call(C_Item.GetItemCount, itemID, false))
        or (GetItemCount and Call(GetItemCount, itemID, false))
    return (type(n) == "number" and not issecret(n)) and n or 0
end

-- how many times the bags make it (the game crafts from the bags)
function F.Makes(reagents)
    if type(reagents) ~= "table" or #reagents == 0 then return 0 end
    local n = math.huge
    for _, g in ipairs(reagents) do n = math.min(n, math.floor(Bags(g.itemID) / g.qty)) end
    return n == math.huge and 0 or n
end

-- the open profession: the star of each recipe into its snapshot
function F:SyncFlags()
    if not (ns.Context and ns.Snap and C_TradeSkillUI) then return end
    local base, child = ns:Context()
    if not base then return end
    local s = ns:Snap(base.professionName or child.professionName)
    if not s then return end
    for _, e in ipairs(s.list) do
        local info = Call(C_TradeSkillUI.GetRecipeInfo, e.id)
        if info then e.fav = (info.favorite and not issecret(info.favorite)) and true or nil end
    end
end

-- every favorite of this character: { name, icon, prof, n }
function F:List()
    local db = ns.db
    local out = {}
    local snaps = db and db.snaps and db.snaps[ns.CharKey()]
    if not snaps then return out end
    for prof, s in pairs(snaps) do
        for _, e in ipairs(s.list or {}) do
            if e.fav and e.learned then
                out[#out + 1] = { id = e.id, name = e.name, icon = e.icon, prof = prof, n = F.Makes(e.reagents) }
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- a favorite that just turned makeable -> alert (once, until it can't again)
function F:Check()
    local db = ns.db
    if not db or db.favAlert == false then return end
    db.favState = db.favState or {}
    local key = ns.CharKey()
    db.favState[key] = db.favState[key] or {}
    local st = db.favState[key]
    local ready = {}
    for _, r in ipairs(F:List()) do
        if r.n > 0 and (st[r.id] or 0) == 0 then ready[#ready + 1] = r end
        st[r.id] = r.n
    end
    if #ready > 0 then F:Alert(ready) end
    return ready
end

---------------------------------------------------------------------------
-- The alert: a line in chat (or Phone) and a card on screen
---------------------------------------------------------------------------
local card
local function Card()
    local L = ns.L
    local f = CreateFrame("Button", "JuliusProfessionFavAlert", UIParent)
    f:SetSize(300, 64)
    f:SetPoint("TOP", UIParent, "TOP", 0, -190)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.07, 0.94)
    f.accent = f:CreateTexture(nil, "ARTWORK")
    f.accent:SetPoint("TOPLEFT"); f.accent:SetPoint("BOTTOMLEFT"); f.accent:SetWidth(3)
    f.accent:SetColorTexture(1, 0.82, 0, 1)
    f.glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.glow:SetPoint("TOPLEFT", 3, 0); f.glow:SetPoint("BOTTOMLEFT", 3, 0); f.glow:SetWidth(120)
    f.glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    if f.glow.SetGradient and CreateColor then
        pcall(f.glow.SetGradient, f.glow, "HORIZONTAL", CreateColor(1, 0.82, 0, 0.22), CreateColor(1, 0.82, 0, 0))
    else
        f.glow:SetVertexColor(1, 0.82, 0, 0.1)
    end
    f.ring = f:CreateTexture(nil, "ARTWORK")
    f.ring:SetSize(42, 42)
    f.ring:SetPoint("LEFT", 11, 0)
    f.ring:SetColorTexture(1, 0.82, 0, 0.9)
    f.icon = f:CreateTexture(nil, "ARTWORK", nil, 1)
    f.icon:SetPoint("TOPLEFT", f.ring, 2, -2)
    f.icon:SetPoint("BOTTOMRIGHT", f.ring, -2, 2)
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.label:SetPoint("TOPLEFT", f.ring, "TOPRIGHT", 10, -1)
    f.label:SetTextColor(1, 0.82, 0)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.name:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -2)
    f.name:SetPoint("RIGHT", -10, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
    f.sub:SetPoint("RIGHT", -10, 0)
    f.sub:SetJustifyH("LEFT")
    f:SetScript("OnClick", function(self) self:Hide() end)
    f:SetScript("OnEnter", function(self) self.hold = true; self:SetAlpha(1) end)
    f:SetScript("OnLeave", function(self) self.hold = false end)
    f:SetScript("OnUpdate", function(self, el)
        if self.hold then return end
        self.left = (self.left or 0) - (el or 0)
        if self.left <= 0 then self:Hide()
        elseif self.left < 1.5 then self:SetAlpha(self.left / 1.5) end
    end)
    f:Hide()
    return f
end

function F:Alert(ready)
    local L, db = ns.L, ns.db or {}
    for _, r in ipairs(ready) do
        local line = L.FAV_CHAT:format(r.name, r.n, r.prof)
        if not (type(MilkshaksonPhone_AddonMessage) == "function" and MilkshaksonPhone_AddonMessage("Julius", line)) then
            print("|cff33ff99[Julius]|r " .. line)
        end
    end
    if db.favScreen == false then return end
    card = card or Card()
    local r = ready[1]
    card.label:SetText(L.FAV_TITLE)
    card.icon:SetTexture(r.icon or 134400)
    card.name:SetText(r.name .. (r.n > 1 and ("  |cffffffffx" .. r.n .. "|r") or ""))
    card.sub:SetText(#ready > 1 and L.FAV_MORE:format(#ready - 1) or r.prof or "")
    card.left = 10
    card:SetAlpha(1)
    card:Show()
    if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_PROFESSIONS_WINDOW_OPEN) or 12867, "Master") end
end

function F:Test()
    local L = ns.L
    F:Alert({ { name = L.FAV_TEST_NAME, icon = 133652, prof = L.FAV_TEST_PROF, n = 2 } })
end

---------------------------------------------------------------------------
-- Events: bags change (checked a moment later), the star changes
---------------------------------------------------------------------------
local pending = false
local function Soon()
    if pending then return end
    pending = true
    local run = function() pending = false; F:SyncFlags(); F:Check() end
    if C_Timer and C_Timer.After then C_Timer.After(1, run) else run() end
end
F.Soon = Soon

local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "TRADE_SKILL_FAVORITES_CHANGED", "TRADE_SKILL_LIST_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
    if not ns.db then return end
    local ok, err = pcall(Soon)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end)
