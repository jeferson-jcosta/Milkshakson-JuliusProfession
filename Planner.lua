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

ns.ItemCount = ItemCount

local function ItemName(itemID)
    local name = (C_Item and C_Item.GetItemNameByID and Call(C_Item.GetItemNameByID, itemID))
        or (GetItemInfo and Call(GetItemInfo, itemID))
    return name
end
ns.ItemName = ItemName

-- What a vendor pays for one (GetItemInfo's sellPrice): the value of a
-- material you already have or gather, since the guide never uses the AH.
local function SellPrice(itemID)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(f) ~= "function" then return 0 end
    local ok, v = pcall(function() return select(11, f(itemID)) end)
    return (ok and type(v) == "number" and v > 0) and v or 0
end
ns.SellPrice = SellPrice

-- Can you gather or loot it yourself? Trade goods, reagents, gems and misc
-- (cloth, herbs, ore, elementals...) yes; a consumable, a weapon or armour
-- (a Mana Potion) is made by someone else: that is the Auction House.
-- Unknown class: not blocked (no data, no guess).
local FARMABLE = { [3] = true, [5] = true, [7] = true, [15] = true }
local function Farmable(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(f) ~= "function" then return true end
    local ok, classID = pcall(function() return select(6, f(itemID)) end)
    if not ok or type(classID) ~= "number" then return true end
    return FARMABLE[classID] == true
end
ns.Farmable = Farmable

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

-- Last profession rank of this client (Artisan): below it, the game's max is
-- the cap of the rank you have, and a trainer teaches the next one.
ns.PROF_CAP = 300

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

-- The colours the player asked for (orange always; yellow / green by option).
local function Wanted(d, canSkillUp, opts)
    return canSkillUp ~= false and d ~= nil and d ~= TRIVIAL
        and (d == ORANGE or (d == YELLOW and opts.yellow) or (d == GREEN and opts.green))
end

-- Skill bands of a recipe: the skill where it turns yellow, green and grey.
-- All of them from the optional SkillUp Forever addon (its own data table)
-- when it is installed; otherwise only the grey point the game gives
-- (maxTrivialLevel). nil: nothing known.
function ns.Bands(recipeID, grey)
    local A = rawget(_G, "SkillUpForever")
    local api = type(A) == "table" and type(A.API) == "table" and A.API
    if recipeID and api and type(api.RecipeSkill) == "function" then
        local ok, t = pcall(api.RecipeSkill, recipeID)
        if ok and type(t) == "table" and tonumber(t.grey) and tonumber(t.yellow) and tonumber(t.green) then
            return { orange = tonumber(t.orange), yellow = tonumber(t.yellow), green = tonumber(t.green),
                grey = tonumber(t.grey), full = true }
        end
    end
    if tonumber(grey) and grey > 0 then return { grey = grey } end
end

-- the colour a recipe has at a skill, from its bands (nil: not enough known)
local function BandDiff(b, skill)
    if not b then return nil end
    if b.grey and skill >= b.grey then return TRIVIAL end
    if not b.full then return nil end
    if skill >= b.green then return GREEN end
    if skill >= b.yellow then return YELLOW end
    return ORANGE
end

-- A recipe with a cooldown (Mooncloth: one every few days): what the game
-- says. has = it has one (on cooldown now, charges, a base cooldown on its
-- spell, or seen on cooldown before: db.cdSeen); left = seconds until it can
-- be made again (0 = ready); charges = crafts left when it uses charges.
function ns.RecipeCD(id)
    local has, left, charges = false, 0, nil
    local get = C_TradeSkillUI and C_TradeSkillUI.GetRecipeCooldown
    if get then
        local ok, cd, _, ch, maxCh = pcall(get, id)
        if ok then
            cd, ch, maxCh = tonumber(cd) or 0, tonumber(ch), tonumber(maxCh)
            if maxCh and maxCh > 0 then
                has, charges = true, ch or 0
                if charges > 0 then cd = 0 end
            end
            if cd > 0 then has, left = true, cd end
        end
    end
    if not has and GetSpellBaseCooldown then
        local ok, ms = pcall(GetSpellBaseCooldown, id)
        -- a craft with a cooldown of a minute or more (not the global cooldown)
        if ok and (tonumber(ms) or 0) >= 60000 then has = true end
    end
    local db = ns.db
    if db then
        db.cdSeen = db.cdSeen or {}
        if has then db.cdSeen[id] = true elseif db.cdSeen[id] then has = true end
    end
    return has, left, charges
end

-- What the planner needs from the open profession, kept per character and
-- profession (db.snaps), so the trainer can be planned with the profession
-- window closed (the game only answers while it is open).
local function Snapshot()
    local base, child = ns:Context()
    if not base then return nil end
    local s = { name = base.professionName or child.professionName or "?", list = {}, loc = GetLocale and GetLocale() or nil }
    s.skill, s.max = ns.SkillOf(base, child)
    local dumped = false
    for _, id in ipairs(Call(C_TradeSkillUI.GetAllRecipeIDs) or {}) do
        local info = Call(C_TradeSkillUI.GetRecipeInfo, id)
        if info and info.name and InLine(id, base, child) then
            -- diagnostics: which fields the game gives for a recipe (looking for
            -- the skill where it turns grey, e.g. maxTrivialLevel), one learned recipe
            if ns.db and info.learned and not dumped then
                dumped = true
                local d = { name = info.name }
                for k, v in pairs(info) do
                    if type(v) == "number" or type(v) == "boolean" then d[k] = v end
                end
                ns.db.infoFields = d
            end
            local reagents, output = Reagents(id)
            local cd, left, charges
            if info.learned then cd, left, charges = ns.RecipeCD(id) end
            local now = time and time() or 0
            s.list[#s.list + 1] = { cd = cd or nil, cdUntil = (cd and left > 0) and (now + left) or nil,
                charges = cd and charges or nil, id = id, name = info.name, learned = info.learned and true or false,
                diff = info.relativeDifficulty, canSkillUp = info.canSkillUp, icon = info.icon,
                grey = (tonumber(info.maxTrivialLevel) or 0) > 0 and info.maxTrivialLevel or nil,
                ups = info.numSkillUps, reagents = reagents or false, output = output,
                fav = info.favorite and true or nil,           -- the game's star (Favorites.lua)
                skip = (info.isRecraft or info.isSalvageRecipe or info.isGatheringRecipe or info.isDummyRecipe) and true or nil }
        end
    end
    return s
end

local function Snaps()
    local db = ns.db
    if not db then return {} end
    db.snaps = db.snaps or {}
    local key = ns.CharKey()
    db.snaps[key] = db.snaps[key] or {}
    return db.snaps[key]
end

-- the kept snapshot of a profession (nil: never opened on this character)
function ns:Snap(profName)
    return profName and Snaps()[profName]
end

-- Kept snapshots carry the names in the game language they were saved in.
-- Once per game language: recipe and profession names from the game by ID
-- (the recipe ID is a spell), the snapshot re-keyed under the profession's
-- current name. A name the game does not give stays as it was.
local function GameName(f, ...)
    if not f then return nil end
    local ok, v = pcall(f, ...)
    if ok and type(v) == "table" then v = v.name or v.professionName end
    if ok and type(v) == "string" and v ~= "" and not (issecretvalue and issecretvalue(v)) then return v end
end
function ns:LocalizeSnaps()
    local db = ns.db
    local loc = GetLocale and GetLocale() or "enUS"
    if not db or type(db.snaps) ~= "table" then return 0 end
    local changed = 0
    for _, profs in pairs(db.snaps) do
        if type(profs) == "table" then
            local moves = {}
            for key, s in pairs(profs) do
                if type(s) == "table" and s.loc ~= loc then
                    for _, e in ipairs(s.list or {}) do
                        local n = e.id and (GameName(C_Spell and C_Spell.GetSpellName, e.id)
                            or GameName(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo, e.id))
                        if n and n ~= e.name then e.name = n; changed = changed + 1 end
                    end
                    local first = s.list and s.list[1] and s.list[1].id
                    -- the base profession's name, as the snapshot is keyed (Tailoring, not its expansion tier)
                    local get = first and C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoByRecipeID
                    local ok, pi = false, nil
                    if get then ok, pi = pcall(get, first) end
                    local pn = ok and type(pi) == "table" and (pi.parentProfessionName or pi.professionName) or nil
                    if type(pn) == "string" and pn ~= "" and not (issecretvalue and issecretvalue(pn)) then s.name = pn end
                    s.loc = loc
                    if s.name and s.name ~= key then moves[#moves + 1] = key end
                end
            end
            for _, key in ipairs(moves) do
                local s = profs[key]
                local o = profs[s.name]
                profs[key] = nil
                if not o or (tonumber(s.t) or 0) > (tonumber(o.t) or 0)
                    or ((tonumber(s.t) or 0) == (tonumber(o.t) or 0) and (tonumber(s.skill) or 0) > (tonumber(o.skill) or 0)) then
                    profs[s.name] = s
                end
            end
        end
    end
    if ns.Uses then ns.Uses:Dirty() end
    return changed
end

-- At the trainer: the plan from the kept snapshot, with today's skill (from
-- the spellbook's profession list when it answers). nil: never opened here.
function ns:PlanTrainer(opts, profName)
    local s = ns:Snap(profName)
    if not s then return nil end
    local fake = { professionName = profName }
    local skill, max = ns.SkillOf(fake, fake)
    local view = setmetatable({}, { __index = s })
    if max > 0 then view.skill, view.max = skill, max end
    local plan = ns:Plan(opts, view)
    if plan then plan.atTrainer = true end
    return plan
end

-- materials list copied: a plan writes into it (have, kind...), the snapshot stays clean
local function Copy(list)
    if not list then return nil end
    local t = {}
    for k, g in ipairs(list) do t[k] = { itemID = g.itemID, qty = g.qty } end
    return t
end

-- Returns a plan:{ name, skill, max, now = {...}, farm = {...}, trainer = {...},
-- learned = {name=diff or true} }. opts.cheapest: only the cheapest of each list.
-- snap: plan from a kept snapshot (at the trainer) instead of the open window.
function ns:Plan(opts, snap)
    local s = snap
    if not s then
        s = Snapshot()
        if not s then return nil end
        local all = Snaps()
        -- the same profession kept under its name in another game language
        -- (Tailoring / Alfaiataria): same recipe ids -> drop the old one
        local first = s.list[1] and s.list[1].id
        for name, o in pairs(all) do
            if name ~= s.name and first and type(o) == "table" then
                for _, e in ipairs(o.list or {}) do
                    if e.id == first then all[name] = nil; break end
                end
            end
        end
        s.t = time and time() or nil
        all[s.name] = s
        if ns.Uses then ns.Uses:Dirty() end -- item tooltips ("used in") read the snapshots
    end
    local plan = {
        name = s.name,
        now = {}, farm = {}, learned = {}, hiddenAH = {}, hiddenKeep = {}, trainer = {},
    }
    plan.skill, plan.max = s.skill or 0, s.max or 0
    -- at the top: nothing more to spend on this one
    if plan.max > 0 and plan.skill >= plan.max then
        plan.maxed = true
        -- top of the current rank only (75/150/225): a trainer teaches the next one
        plan.capped = plan.max < ns.PROF_CAP
        plan.trainerKnown = ns:TrainerRecipes(plan.name) ~= nil
        return plan
    end
    -- pass 1: learned recipes and what they make; recipes not learned yet
    -- (the game may list them with their colour) for the trainer list
    local recipes, makes, unlearned, learnedDiff = {}, {}, {}, {}
    -- the game's colour for recipes not learned yet is checked once you learn
    -- one at the same skill: easier than it said -> not trusted any more
    -- (seen: a trainer recipe listed orange that was green once learned)
    local db = ns.db or {}
    db.trainSeen = db.trainSeen or {}
    for _, e in ipairs(s.list) do
        if not e.learned then
            unlearned[e.name] = { id = e.id, icon = e.icon, diff = e.diff, canSkillUp = e.canSkillUp,
                output = e.output, reagents = e.reagents, grey = e.grey }
        elseif not e.skip then
            local grey = e.diff == TRIVIAL or e.canSkillUp == false
            plan.learned[e.name] = grey and "grey" or true
            learnedDiff[e.name] = grey and TRIVIAL or e.diff
            local seen = db.trainSeen[e.name]
            if seen and not snap then
                local d = learnedDiff[e.name]
                if seen.skill == plan.skill and type(d) == "number" and d > seen.diff then db.unlearnedColour = false end
                db.trainSeen[e.name] = nil
            end
            if e.reagents then
                local r = { id = e.id, name = e.name, icon = e.icon, diff = e.diff, canSkillUp = e.canSkillUp,
                    skillUps = e.ups or 1, reagents = Copy(e.reagents), output = e.output,
                    bands = ns.Bands(e.id, e.grey), cd = e.cd, cdUntil = e.cdUntil, charges = e.charges }
                recipes[#recipes + 1] = r
                if r.output and not makes[r.output] then makes[r.output] = r end
            end
        end
    end

    local outputs = {}
    for _, r in ipairs(recipes) do if r.output then outputs[r.output] = true end end
    ns:LearnCrafts(plan.name, outputs)

    -- The material you save (Keep.lua) a recipe would spend: one of its own, or
    -- of a recipe you'd have to craft first. A recipe with a cooldown may use
    -- it: that is what it is saved for (Felcloth -> Mooncloth).
    local function Saved(r, depth)
        if r.cd or not ns.Keep then return nil end
        for _, g in ipairs(r.reagents) do
            if ns.Keep:Marked(g.itemID) then return g.itemID end
            local m = makes[g.itemID]
            if m and m ~= r and depth < 4 and not ns:Vendor(g.itemID) and ItemCount(g.itemID, opts.bank) < g.qty then
                local id = Saved(m, depth + 1)
                if id then return id end
            end
        end
    end

    -- How to get a recipe's materials and what it costs (for known recipes and
    -- the trainer's). false = it needs the Auction House and Julius has 1 job.
    -- cost = gold paid at the vendor; value = what a vendor would pay for the
    -- materials you use from bags / gathering.
    local function Source(r)
        local saved = Saved(r, 0)
        if saved then
            plan.hiddenKeep[#plan.hiddenKeep + 1] = { name = r.name, item = saved, train = r.train }
            return false
        end
        do
            local cost, value, canNow, missing, vendorOnly, skip = 0, 0, math.huge, {}, true, false
            for _, g in ipairs(r.reagents) do
                g.have = ItemCount(g.itemID, opts.bank)
                g.bags = opts.bank and ItemCount(g.itemID, false) or g.have
                g.inBank = math.max(0, g.have - g.bags)             -- the game's window counts bags only
                g.vendor = ns:Vendor(g.itemID)
                g.ah = ns:AHPrice(g.itemID)
                local maker = makes[g.itemID]
                g.craft = (maker and maker ~= r) and maker or nil
                if not g.craft then
                    local other = ns:OtherCraft(g.itemID, plan.name)
                    if other then g.craft = { name = other, other = true } end
                end
                if g.vendor and g.ah and g.ah < g.vendor.price then
                    g.kind = "ah"                       -- cheaper at the AH than at the vendor
                    cost = cost + g.qty * g.ah
                elseif g.vendor then
                    g.kind = "vendor"
                    cost = cost + g.qty * g.vendor.price
                elseif not g.craft and not Farmable(g.itemID) and g.have < g.qty then
                    -- only the Auction House sells it: Julius doesn't go there
                    if not opts.rich then
                        plan.hiddenAH[#plan.hiddenAH + 1] = { name = r.name, item = g.itemID, train = r.train }
                        return false
                    end
                    r.needsAH = true
                    g.kind = "ah"
                    cost = cost + g.qty * (g.ah or 0)
                    if not g.ah then r.noPrice = true end
                else
                    g.kind = g.craft and "craft" or "farm"
                    vendorOnly = false
                    value = value + g.qty * SellPrice(g.itemID)
                    canNow = math.min(canNow, math.floor(g.have / g.qty))
                    if g.have < g.qty then missing[#missing + 1] = g end
                end
            end
            r.cost, r.value, r.total, r.missing, r.vendorOnly = cost, value, cost + value, missing, vendorOnly
            r.canNow = vendorOnly and math.huge or canNow
            return true
        end
    end

    -- pass 2: recipes that still give points, and how to source them.
    -- A recipe with a cooldown: one craft (or its charges), then wait; while it
    -- waits it is listed apart (plan.cooldown), never as the way up.
    plan.cooldown = {}
    local clock = time and time() or 0
    for _, r in ipairs(recipes) do
        if Wanted(r.diff, r.canSkillUp, opts) and Source(r) then
            if r.cd and ((r.cdUntil and r.cdUntil > clock) or r.charges == 0) then
                r.wait = r.cdUntil and (r.cdUntil - clock) or nil
                plan.cooldown[#plan.cooldown + 1] = r
            else
                if r.cd then r.canNow = math.min(r.canNow, math.max(1, r.charges or 1)) end
                if r.canNow > 0 then plan.now[#plan.now + 1] = r else plan.farm[#plan.farm + 1] = r end
            end
        end
    end

    local function order(a, b)
        if a.diff ~= b.diff then return a.diff < b.diff end           -- orange first
        if (a.noPrice or false) ~= (b.noPrice or false) then return not a.noPrice end
        if a.total ~= b.total then return a.total < b.total end       -- then the cheapest
        if #a.missing ~= #b.missing then return #a.missing < #b.missing end
        if a.canNow ~= b.canNow then return a.canNow > b.canNow end
        return (a.name or "") < (b.name or "")
    end
    table.sort(plan.now, order)
    table.sort(plan.farm, order)
    -- the best way up with what you know (what Julius mode shows first)
    -- (what you can make now; gathering only when it gives a better colour)
    -- A cooldown recipe is never the way up on its own: the first without one
    -- is (it may be the cooldown one when there is nothing else).
    local function Steady(list)
        for _, r in ipairs(list) do if not r.cd then return r end end
        return list[1]
    end
    local best = Steady(plan.now)
    local farm1 = Steady(plan.farm)
    if farm1 and (not best or farm1.diff < best.diff) then best = farm1 end
    plan.best = best
    -- only cooldown recipes give points: the trainer is judged as if there were none
    if best and best.cd then best = nil end

    -- trainer: recipes not learned yet that would give skill points.
    -- Colour from the game when it lists the recipe; otherwise a recipe that
    -- needs no more skill than one you know that is already grey is grey too.
    local t = ns:TrainerRecipes(plan.name)
    local craftable = best ~= nil              -- something without a cooldown to make or gather for
    if t then
        local greyReq = 0
        for name, e in pairs(t) do
            if plan.learned[name] == "grey" and e.req and e.req > greyReq then greyReq = e.req end
        end
        plan.greyReq = greyReq
        local trust = db.unlearnedColour ~= false
        -- A recipe that needs no more skill than one you know is at least as
        -- easy as it: Hood (skill 145) is green -> Belt (skill 140) is green too.
        local function Floor(req)
            local d, from
            for n2, e2 in pairs(t) do
                local ld = learnedDiff[n2]
                if type(ld) == "number" and e2.req and e2.req >= req and (not d or ld > d) then d, from = ld, n2 end
            end
            return d, from
        end
        -- would it be what Julius shows to craft once learned? (same order as the
        -- lists: better colour, or same colour and cheaper; gathering only beats
        -- what you can make now with a better colour)
        local now1 = Steady(plan.now)
        local function Worth(c)
            if not best then return true end
            local why
            if c.diff < best.diff then why = { "BETTER", best.name }
            elseif c.diff == best.diff and not c.noPrice and c.total < (best.total or 0) then why = { "CHEAPER", best.name }
            else return false end
            if c.canNow <= 0 and now1 and not (c.diff < now1.diff) then return false end
            return why
        end
        for name, e in pairs(t) do
            local u = unlearned[name]
            local diff, like = u and trust and u.diff or nil, nil
            -- its bands, when known, say the colour it will have once learned
            -- (now, or at the skill you can learn it)
            local bands = u and ns.Bands(u.id, u.grey)
            local bd = bands and BandDiff(bands, math.max(plan.skill, e.req or 0))
            if bd ~= nil then
                diff = bd
            elseif e.req then
                local fd, from = Floor(e.req)
                if fd and (diff == nil or fd > diff) then diff, like = fd, { fd, from } end
            end
            local gives
            if diff ~= nil then gives = Wanted(diff, bd == nil and u and u.canSkillUp or nil, opts)
            else gives = e.req ~= nil and e.req > greyReq end
            if gives and not plan.learned[name] and e.status ~= "used" and e.req and e.req <= plan.max then
                local tr = { name = name, req = e.req, cost = e.cost or 0, npc = e.npc, zone = e.zone,
                    now = e.req <= plan.skill, diff = diff, icon = u and u.icon, output = u and u.output,
                    recipeID = u and u.id, bands = bands, banded = bd ~= nil }
                -- its materials, judged as the known recipes (vendor, bags, AH...)
                local reagents = u and Copy(u.reagents or nil)
                local ok = true
                if reagents then
                    tr.r = { name = name, reagents = reagents, diff = diff, train = true, bands = bands }
                    ok = Source(tr.r)
                end
                -- worth learning? (learnable later: shown as what comes next)
                local better
                if ok and tr.now and best then
                    if diff == nil or not tr.r then ok = false               -- can't compare: what you know will do
                    else better = Worth(tr.r); ok = better and true or false end
                end
                if ok then
                    -- why learn it (what the game tells, in order of weight)
                    tr.why = {}
                    if not tr.now then tr.why[#tr.why + 1] = { "LATER", e.req, plan.skill } end
                    if not craftable then tr.why[#tr.why + 1] = { "NOTHING" } end
                    if better then tr.why[#tr.why + 1] = better end
                    if like then tr.why[#tr.why + 1] = { "LIKE", like[1], like[2] }
                    elseif diff ~= nil then tr.why[#tr.why + 1] = { "COLOR", diff }
                    else tr.why[#tr.why + 1] = { "GUESS", greyReq } end
                    if tr.r and tr.r.needsAH then tr.why[#tr.why + 1] = { "AH" } end
                    plan.trainer[#plan.trainer + 1] = tr
                    -- checked when you learn it (see pass 1)
                    if u and u.diff ~= nil and trust and tr.now then
                        db.trainSeen[name] = { diff = u.diff, skill = plan.skill }
                    end
                end
            end
        end
        -- learnable now first, the cheapest of them; then the nearest skill
        table.sort(plan.trainer, function(a, b)
            if a.now ~= b.now then return a.now end
            if a.now and a.cost ~= b.cost then return a.cost < b.cost end
            if a.req ~= b.req then return a.req < b.req end
            if a.cost ~= b.cost then return a.cost < b.cost end
            return a.name < b.name
        end)
    end
    plan.trainerKnown = t ~= nil
    plan.trainerAll = plan.trainer          -- every one (the trainer view groups them by skill)

    -- Julius mode: only the cheapest way up. Gathering is shown only when
    -- nothing can be made now or it gives a better colour.
    -- A cooldown recipe comes with the best one without a cooldown (one craft
    -- of it, then the other).
    if opts.cheapest then
        local function Keep(list)
            local first, steady = list[1], Steady(list)
            if first and first.cd and steady ~= first then return { first, steady }, steady end
            return { first }, first
        end
        local now, nowS = Keep(plan.now)
        local farm, farmS = Keep(plan.farm)
        plan.now = now
        -- gathering: when nothing can be made now, it gives a better colour,
        -- or all you can make now has a cooldown
        plan.farm = (farmS and (not nowS or nowS.cd or farmS.diff < nowS.diff)) and farm or {}
        plan.trainer = { plan.trainer[1] }
    end
    return plan
end
