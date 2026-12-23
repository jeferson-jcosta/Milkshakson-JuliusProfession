-- What the guide learns while you play (game API only):
--  * vendors: every item a merchant sells for gold, with its unit price and
--    who sells it (account-wide, so every character benefits);
--  * trainers: the recipes a profession trainer offers and the skill needed.
local _, ns = ...
local L = ns.L

local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d, e, g, h = pcall(f, ...)
    if ok then return a, b, c, d, e, g, h end
end
ns.Call = Call

local function ZoneName()
    local map = C_Map and Call(C_Map.GetBestMapForUnit, "player")
    local info = map and Call(C_Map.GetMapInfo, map)
    return info and info.name or (GetZoneText and GetZoneText()) or "?"
end

---------------------------------------------------------------------------
-- Vendors
---------------------------------------------------------------------------
-- db.vendor[itemID] = { price = copper per unit, npc, zone, seen }
local function ReadMerchantItem(i)
    local id = Call(GetMerchantItemID, i)
    if not id then
        local link = Call(GetMerchantItemLink, i)
        id = link and tonumber(link:match("item:(%d+)"))
    end
    if not id then return nil end
    local price, stack, available, purchasable, extended
    local v = C_MerchantFrame and Call(C_MerchantFrame.GetItemInfo, i)
    if type(v) == "table" then
        price, stack, available, purchasable, extended = v.price, v.stackCount, v.numAvailable, v.isPurchasable, v.hasExtendedCost
    else
        local _, _, p, q, n, usable, ext = Call(GetMerchantItemInfo, i)
        price, stack, available, purchasable, extended = p, q, n, usable, ext
    end
    if type(price) ~= "number" or price <= 0 or extended then return nil end -- gold only
    if purchasable == false then return nil end
    -- Limited stock (numAvailable >= 0) is not a reliable source.
    if type(available) == "number" and available >= 0 then return nil end
    stack = (type(stack) == "number" and stack > 0) and stack or 1
    return id, price / stack
end

function ns:LearnMerchant()
    local db = ns.db
    if not db then return end
    local n = Call(GetMerchantNumItems) or 0
    -- the vendor's name (a secret value in some places: then unknown, never compared)
    local npc = UnitName and UnitName("npc")
    if type(npc) ~= "string" or (issecretvalue and issecretvalue(npc)) then npc = "?" end
    local zone, count = ZoneName(), 0
    for i = 1, n do
        local id, unit = ReadMerchantItem(i)
        if id then
            local cur = db.vendor[id]
            -- keep the cheapest vendor known
            if not cur or unit <= cur.price or cur.npc == npc then
                db.vendor[id] = { price = unit, npc = npc, zone = zone, seen = time and time() or 0 }
            end
            count = count + 1
        end
    end
    if count > 0 then db.merchants[npc .. "|" .. zone] = count end
    return count, npc
end

-- Unit price of an item sold by a vendor, or nil.
function ns:Vendor(itemID)
    return ns.db and ns.db.vendor[itemID]
end

---------------------------------------------------------------------------
-- Trainers
---------------------------------------------------------------------------
-- db.trainers[professionName][recipeName] = { req, cost, status, npc, zone }
function ns:LearnTrainer()
    local db = ns.db
    if not db then return end
    local n = Call(GetNumTrainerServices) or 0
    local npc, zone = (UnitName and UnitName("npc")) or "?", ZoneName()
    local count, best, top = {}, nil, 0       -- the profession this trainer teaches (most of its recipes)
    for i = 1, n do
        local name, status = Call(GetTrainerServiceInfo, i)
        if name and status ~= "header" then
            local skillName, req = Call(GetTrainerServiceSkillReq, i)
            if skillName and type(req) == "number" then
                local cost = Call(GetTrainerServiceCost, i)
                db.trainers[skillName] = db.trainers[skillName] or {}
                db.trainers[skillName][name] = { req = req, cost = cost or 0, status = status, npc = npc, zone = zone }
                count[skillName] = (count[skillName] or 0) + 1
                if count[skillName] > top then best, top = skillName, count[skillName] end
            end
        end
    end
    return best
end

function ns:TrainerRecipes(professionName)
    return ns.db and professionName and ns.db.trainers[professionName]
end

---------------------------------------------------------------------------
-- Your other professions: what each one makes (seen when you opened it),
-- so a Mana Potion is "craft it: Alchemy" for an alchemist.
-- db.crafts[character][itemID] = profession name
---------------------------------------------------------------------------
local function CharKey()
    local name = UnitName and UnitName("player") or "?"
    local realm = GetRealmName and GetRealmName() or ""
    return name .. "-" .. realm
end
ns.CharKey = CharKey

function ns:LearnCrafts(profName, outputs)
    local db = ns.db
    if not (db and profName) then return end
    db.crafts = db.crafts or {}
    local key = CharKey()
    local t = db.crafts[key] or {}
    db.crafts[key] = t
    for id, p in pairs(t) do if p == profName then t[id] = nil end end -- forgotten recipes go
    for id in pairs(outputs) do t[id] = profName end
end

-- The other profession of yours that makes this item, or nil.
function ns:OtherCraft(itemID, currentProf)
    local db = ns.db
    local t = db and db.crafts and db.crafts[CharKey()]
    local p = t and t[itemID]
    if p and p ~= currentProf then return p end
end

---------------------------------------------------------------------------
-- Auction House price: only if Auctionator is installed (optional, its
-- public v1 API). Julius only goes there when it is cheaper than the vendor,
-- or with "Julius with 4 jobs" on.
---------------------------------------------------------------------------
function ns:AHPrice(itemID)
    local A = rawget(_G, "Auctionator")
    local api = type(A) == "table" and type(A.API) == "table" and A.API.v1
    if type(api) ~= "table" or type(api.GetAuctionPriceByItemID) ~= "function" then return nil end
    local ok, v = pcall(api.GetAuctionPriceByItemID, "Milkshakson-JuliusProfession", itemID)
    if ok and type(v) == "number" and v > 0 then return v end
end
