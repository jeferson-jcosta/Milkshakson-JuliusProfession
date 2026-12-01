-- Planner: from the open profession, which known recipes still give skill
-- points and how to make them without the Auction House.
-- Every material is one of:
--   bags   - you have it (bank too, if enabled)
--   vendor - an NPC sells it (learned when you visited that vendor)
--   craft  - one of your own recipes makes it
--   farm   - anything else: gather it or loot it
local _, ns = ...
local Call = ns.Call

local RD = Enum and Enum.TradeskillRelativeDifficulty or {}
local ORANGE = RD.Optimal or 0
local YELLOW = RD.Medium or 1
local GREEN = RD.Easy or 2
local TRIVIAL = RD.Trivial or 3
ns.DIFF = { ORANGE = ORANGE, YELLOW = YELLOW, GREEN = GREEN, TRIVIAL = TRIVIAL }

-- The open profession (your own; not a linked/guild/NPC view).
function ns:Context()
    local api = C_TradeSkillUI
    if not api then return nil end
    for _, name in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
        if type(api[name]) == "function" and Call(api[name]) then return nil end
    end
    local base = Call(api.GetBaseProfessionInfo)
    if not (base and base.professionID) then return nil end
    local child = Call(api.GetChildProfessionInfo)
    if not (child and child.professionID) then child = base end
    return base, child
end

local function ItemCount(itemID, bank)
    local n = (C_Item and C_Item.GetItemCount and Call(C_Item.GetItemCount, itemID, bank))
        or (GetItemCount and Call(GetItemCount, itemID, bank))
    return n or 0
end

local function ItemName(itemID)
    local name = (C_Item and C_Item.GetItemNameByID and Call(C_Item.GetItemNameByID, itemID))
        or (GetItemInfo and Call(GetItemInfo, itemID))
    return name
end
ns.ItemName = ItemName

local function InLine(id, base, child)
    local f = C_TradeSkillUI.IsRecipeInSkillLine
    if type(f) ~= "function" then return true end
    return Call(f, id, child.professionID) ~= false or Call(f, id, base.professionID) == true
end

-- Required reagents of a recipe: { {itemID, qty}, ... } or nil if it has
-- alternatives/currencies the guide cannot plan.
local function Reagents(id)
    local s = Call(C_TradeSkillUI.GetRecipeSchematic, id, false)
    if not (s and type(s.reagentSlotSchematics) == "table") then return nil end
    local list, byID = {}, {}
    for _, slot in ipairs(s.reagentSlotSchematics) do
        if slot.required ~= false then
            local r = slot.reagents and slot.reagents[1]
            local qty = slot.quantityRequired
            if not (r and r.itemID and type(qty) == "number" and qty > 0) then return nil end
            if byID[r.itemID] then
                byID[r.itemID].qty = byID[r.itemID].qty + qty
            else
                byID[r.itemID] = { itemID = r.itemID, qty = qty }
                list[#list + 1] = byID[r.itemID]
            end
        end
    end
    return list, s.outputItemID, s.quantityMin
end

-- Skill and max of the open profession. The child (tier) info can come with
-- 0/0 (seen in game: "Tailoring 0/0" while the game showed 163/225), so the
-- first one with a max wins; last, the spellbook's profession list by name.
function ns.SkillOf(base, child)
    for _, p in ipairs({ child, base }) do
        if p and (tonumber(p.maxSkillLevel) or 0) > 0 then return p.skillLevel or 0, p.maxSkillLevel end
    end
    if GetProfessions and GetProfessionInfo then
        local list = { Call(GetProfessions) }
        for k = 1, 6 do
            local idx = list[k]
            if idx then
                local name, _, rank, maxRank = Call(GetProfessionInfo, idx)
                if name and name == base.professionName and (maxRank or 0) > 0 then return rank or 0, maxRank end
            end
        end
    end
    return 0, 0
end

-- Returns a plan:{ base, child, skill, max, now = {...}, farm = {...}, learned = {name=true} }
function ns:Plan(opts)
    local base, child = ns:Context()
    if not base then return nil end
    local plan = {
        name = base.professionName or child.professionName or "?",
        now = {}, farm = {}, learned = {},
    }
    plan.skill, plan.max = ns.SkillOf(base, child)
    local ids = Call(C_TradeSkillUI.GetAllRecipeIDs) or {}

    -- pass 1: learned recipes and what they make
    local recipes, makes = {}, {}
    for _, id in ipairs(ids) do
        local info = Call(C_TradeSkillUI.GetRecipeInfo, id)
        if info and info.learned and InLine(id, base, child)
            and not (info.isRecraft or info.isSalvageRecipe or info.isGatheringRecipe or info.isDummyRecipe) then
            plan.learned[info.name or ""] = true
            local reagents, output = Reagents(id)
            if reagents then
                local r = { id = id, name = info.name, icon = info.icon, diff = info.relativeDifficulty,
                    canSkillUp = info.canSkillUp, skillUps = info.numSkillUps or 1, reagents = reagents, output = output }
                recipes[#recipes + 1] = r
                if output and not makes[output] then makes[output] = r end
            end
        end
    end

    -- pass 2: recipes that still give points, and how to source them
    for _, r in ipairs(recipes) do
        local d = r.diff
        local wanted = r.canSkillUp ~= false and d ~= nil and d ~= TRIVIAL
            and (d == ORANGE or (d == YELLOW and opts.yellow) or (d == GREEN and opts.green))
        if wanted then
            local cost, canNow, missing, vendorOnly = 0, math.huge, {}, true
            for _, g in ipairs(r.reagents) do
                g.have = ItemCount(g.itemID, opts.bank)
                g.vendor = ns:Vendor(g.itemID)
                local maker = makes[g.itemID]
                g.craft = (maker and maker ~= r) and maker or nil
                if g.vendor then
                    g.kind = "vendor"
                    cost = cost + g.qty * g.vendor.price
                else
                    g.kind = g.craft and "craft" or "farm"
                    vendorOnly = false
                    canNow = math.min(canNow, math.floor(g.have / g.qty))
                    if g.have < g.qty then missing[#missing + 1] = g end
                end
            end
            r.cost, r.missing, r.vendorOnly = cost, missing, vendorOnly
            r.canNow = vendorOnly and math.huge or canNow
            if r.canNow > 0 then plan.now[#plan.now + 1] = r else plan.farm[#plan.farm + 1] = r end
        end
    end

    local function order(a, b)
        if a.diff ~= b.diff then return a.diff < b.diff end           -- orange first
        if a.cost ~= b.cost then return a.cost < b.cost end           -- cheapest at the vendor
        if #a.missing ~= #b.missing then return #a.missing < #b.missing end
        if a.canNow ~= b.canNow then return a.canNow > b.canNow end
        return (a.name or "") < (b.name or "")
    end
    table.sort(plan.now, order)
    table.sort(plan.farm, order)

    -- trainer: recipes not learned yet, nearest skill first
    plan.trainer = {}
    local t = ns:TrainerRecipes(plan.name)
    if t then
        for name, e in pairs(t) do
            if not plan.learned[name] and e.status ~= "used" and e.req and e.req <= plan.max then
                plan.trainer[#plan.trainer + 1] = { name = name, req = e.req, cost = e.cost, npc = e.npc, zone = e.zone,
                    now = e.req <= plan.skill }
            end
        end
        table.sort(plan.trainer, function(a, b)
            if a.req ~= b.req then return a.req < b.req end
            return a.name < b.name
        end)
    end
    plan.trainerKnown = t ~= nil
    return plan
end
