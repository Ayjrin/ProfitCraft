-- ProfitCraft: row glows and the tooltip breakdown shared by every window.
local _, ns = ...

local Display = {}
ns.Display = Display

Display.RANKS = {
    [1] = { r = 1.00, g = 0.82, b = 0.00, from = 0.35, to = 0.90, hex = "ffffd100", label = "Most profitable" },
    [2] = { r = 0.80, g = 0.84, b = 0.92, from = 0.20, to = 0.60, hex = "ffc9d1dd", label = "2nd most profitable" },
    [3] = { r = 0.80, g = 0.48, b = 0.18, from = 0.20, to = 0.60, hex = "ffd08a4a", label = "3rd most profitable" },
}
Display.MAX_RANK = #Display.RANKS

---------------------------------------------------------------------------
-- Glow: the game's own row highlight, tinted gold/silver and gently pulsing
---------------------------------------------------------------------------
local FALLBACK_TEXTURE = "Interface\\QuestFrame\\UI-QuestLogTitleHighlight"
local glows = setmetatable({}, { __mode = "k" })

local function HasAtlas(atlas)
    return atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
end

local function CreateGlow(row, atlas)
    local glow = CreateFrame("Frame", nil, row)
    glow:SetAllPoints(row)
    glow:SetFrameLevel(row:GetFrameLevel() + 1)
    local tex = glow:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints(glow)
    if HasAtlas(atlas) then tex:SetAtlas(atlas) else tex:SetTexture(FALLBACK_TEXTURE) end
    tex:SetBlendMode("ADD")
    glow.tex = tex

    local pulse = glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetDuration(0.9)
    fade:SetSmoothing("IN_OUT")
    glow.pulse, glow.fade = pulse, fade
    glow:Hide()
    return glow
end

function Display.SetGlow(row, rank, atlas)
    local glow = glows[row]
    local style = rank and Display.RANKS[rank]
    if not style then
        if glow then glow.pulse:Stop(); glow:Hide() end
        return
    end
    if not glow then
        glow = CreateGlow(row, atlas)
        glows[row] = glow
    end
    if glow.rank ~= rank then
        glow.pulse:Stop()
        glow.tex:SetVertexColor(style.r, style.g, style.b)
        glow.fade:SetFromAlpha(style.from)
        glow.fade:SetToAlpha(style.to)
        glow.rank = rank
    end
    glow:Show()
    if not glow.pulse:IsPlaying() then glow.pulse:Play() end
end

-- Current glow rank on a row (nil when not glowing).
function Display.GlowRank(row)
    local glow = glows[row]
    return glow and glow:IsShown() and glow.rank or nil
end

---------------------------------------------------------------------------
-- Disenchant stripe (Enchanters): a bright purple bar down the left edge of the rows of your three best
-- crafts to disenchant, widest for the best. Separate from the glow, which stays about selling.
---------------------------------------------------------------------------
Display.DE_STRIPES = {
    { width = 5, alpha = 1.00 }, -- best
    { width = 4, alpha = 0.90 },
    { width = 3, alpha = 0.80 },
}
Display.DE_LABELS = { "Best to disenchant", "2nd best to disenchant", "3rd best to disenchant" }
local stripes = setmetatable({}, { __mode = "k" })

local function CreateStripe(row)
    local stripe = CreateFrame("Frame", nil, row) -- takes no mouse, so the row's own hover still works
    stripe:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -2)
    stripe:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 1, 2)
    stripe:SetFrameLevel(row:GetFrameLevel() + 2)
    stripe.tex = stripe:CreateTexture(nil, "OVERLAY")
    stripe.tex:SetAllPoints(stripe)
    stripe.tex:SetColorTexture(0.72, 0.28, 1, 1) -- bright purple
    stripe.tex:SetBlendMode("ADD")
    stripe:Hide()
    return stripe
end

function Display.SetDEBadge(row, rank)
    local stripe = stripes[row]
    local style = rank and Display.DE_STRIPES[rank]
    if not style then
        if stripe then stripe.rank = nil; stripe:Hide() end
        return
    end
    if not stripe then
        stripe = CreateStripe(row)
        stripes[row] = stripe
    end
    stripe:SetWidth(style.width)
    stripe.tex:SetAlpha(style.alpha)
    stripe.rank = rank
    stripe:Show()
end

-- Current disenchant stripe on a row (nil when none).
function Display.DEBadgeRank(row)
    local stripe = stripes[row]
    return stripe and stripe:IsShown() and stripe.rank or nil
end

---------------------------------------------------------------------------
-- Tooltip breakdown
---------------------------------------------------------------------------
local GRAY, WHITE, PURPLE = { 0.6, 0.6, 0.6 }, { 1, 1, 1 }, { 0.78, 0.6, 1 }

-- What the batch disenchants into: each mat's chance and count, its average AH value, then the AH cut.
local function AddDisenchant(tt, de, yield)
    local items = yield ~= 1 and (" (" .. ns.Qty(yield) .. " items)") or ""
    if de.unknown then
        tt:AddDoubleLine("Disenchants into", "not known yet", 0.8, 0.8, 0.8, GRAY[1], GRAY[2], GRAY[3])
        tt:AddLine("Blue items under item level 21 are new in WoW Forever; nobody has published what they give.",
            GRAY[1], GRAY[2], GRAY[3], true)
        return
    end
    if de.source == "ff" then
        tt:AddDoubleLine("Disenchants into, after AH cut" .. items, ns.Money(de.value), 0.8, 0.8, 0.8, 1, 1, 1)
    elseif de.gross then
        tt:AddDoubleLine("Disenchants into (average)" .. items, ns.Money(de.gross), 0.8, 0.8, 0.8, 1, 1, 1)
    else
        tt:AddDoubleLine("Disenchants into" .. items, "missing prices", 0.8, 0.8, 0.8, 1, 0.3, 0.3)
    end
    for _, m in ipairs(de.mats) do
        local count = m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)
        local left = ("    %d%%  %sx %s"):format(math.floor(m.chance * 100 + 0.5), count, ns.ItemLabel(m.item))
        if m.unit then
            tt:AddDoubleLine(left, ns.Money(m.avg * m.unit * yield), 0.9, 0.9, 0.9, 1, 1, 1)
        else
            tt:AddDoubleLine(left, "no price", 0.9, 0.9, 0.9, 1, 0.3, 0.3)
        end
    end
    if de.source == "ff" then
        tt:AddLine("   ForeverForge's values" .. (de.salvager and ", with the Arcane Salvager bonus" or ""),
            GRAY[1], GRAY[2], GRAY[3])
    elseif de.cut then
        tt:AddDoubleLine("AH cut on mats (" .. ns.Percent(ns.Cut()) .. ")", ns.Money(-de.cut), 0.8, 0.8, 0.8, 1, 0.55, 0.55)
    end
end

-- Crafting to disenchant next to buying gear to disenchant (ForeverForge's deals in the same band).
local function AddBuyCompare(tt, res)
    local FF = ns.ForeverForge
    if not (FF and FF.Loaded() and res.de and res.de.roi) then return end
    local deal = FF.BuyForItem(res.out)
    if deal then
        tt:AddDoubleLine("Buy & disenchant this band", ns.Percent(deal.roi) .. " return", 0.8, 0.8, 0.8, 1, 1, 1)
        if deal.roi > res.de.roi then
            tt:AddLine(("Buying %s at %s pays more than crafting it (ForeverForge)."):format(ns.ItemName(deal.itemID),
                ns.Money(deal.price)), 1, 0.6, 0.2, true)
        else
            tt:AddLine("Crafting it pays more than buying gear in this band (ForeverForge).", 0.4, 1, 0.4, true)
        end
    elseif res.de.quality == 2 then
        tt:AddLine("ForeverForge saw no gear in this band under its buy price.", GRAY[1], GRAY[2], GRAY[3], true)
    end
end

-- Cheapest price to buy one (AH or vendor), or nil.
local function BuyPrice(way)
    if way.ah and way.vendor then return math.min(way.ah, way.vendor) end
    return way.ah or way.vendor
end

-- One gray line under a reagent when there's a choice between crafting and buying it: which way is
-- cheaper and by how much. `way` is a plan part or Engine:ReagentCost result; nil when there's no choice.
local function ChoiceText(way, qty)
    local buy = BuyPrice(way)
    if way.source == "craft" then
        if not buy then return "craft them: none for sale" end
        return ("craft them: %s each vs %s to buy, saves %s"):format(ns.Money(way.unit or way.cost), ns.Money(buy),
            ns.Money((buy - (way.unit or way.cost)) * qty))
    elseif way.craftCost then
        return ("buy them: crafting costs %s each"):format(ns.Money(way.craftCost))
    end
end

-- "(have 9)": green when your bags and bank already cover `qty`.
local function HaveText(itemID, qty)
    local have = ns.ItemCount(itemID)
    if have <= 0 then return "" end
    return (have >= qty - 1e-6 and " |cff40ff40" or " |cff999999") .. "(have " .. have .. ")|r"
end

local function AddPlan(tt, parts, multiplier, depth)
    local indent = ("    "):rep(depth)
    for _, p in ipairs(parts) do
        local qty = p.qty * multiplier
        local left = indent .. ns.Qty(qty) .. "x " .. ns.ItemLabel(p.item) .. (depth == 1 and HaveText(p.item, qty) or "")
        if p.missing then
            tt:AddDoubleLine(left, "no price", 0.9, 0.9, 0.9, 1, 0.3, 0.3)
        else
            local total = ns.Money(p.unit * qty)
            if p.source == "craft" then
                tt:AddDoubleLine(left, "craft " .. total, 0.9, 0.9, 0.9, 0.45, 0.8, 1)
            elseif p.source == "vendor" then
                tt:AddDoubleLine(left, "vendor " .. total, 0.9, 0.9, 0.9, 1, 1, 0.6)
            else
                tt:AddDoubleLine(left, "AH " .. total, 0.9, 0.9, 0.9, 1, 1, 1)
            end
            local choice = ChoiceText(p, qty)
            if choice then tt:AddLine(indent .. "   " .. choice, GRAY[1], GRAY[2], GRAY[3]) end
            if p.source == "craft" and p.plan and depth < 3 then
                AddPlan(tt, p.plan.parts, qty / p.plan.yield, depth + 1)
            end
        end
    end
end

-- The profession window's Shop button: each reagent the cheapest way (craft the Bolts from Linen Cloth, or
-- buy the Bolts), then exactly what gets shopped for, less what you have.
function Display.AddShoppingLines(tt, rid, crafts)
    tt:AddLine("|cffffd100ProfitCraft|r   shop the cheapest way" .. (crafts > 1 and (" for " .. crafts .. " crafts") or ""))
    local res = ns.HasPrices() and ns.Engine:Evaluate(rid)
    if not res then
        tt:AddLine(ns.HasPrices() and "Can't price this recipe." or "No price addon loaded, so there are no prices.",
            GRAY[1], GRAY[2], GRAY[3], true)
        return
    end
    AddPlan(tt, res.plan.parts, crafts, 1)
    local buy, vendor = ns.AuctionHouse.Needs({ res.plan }, crafts)
    local function Names(list)
        local t = {}
        for _, it in ipairs(list) do t[#t + 1] = it.need .. "x " .. ns.ItemName(it.item) end
        return table.concat(t, ", ")
    end
    tt:AddLine(" ")
    if #buy == 0 then
        tt:AddLine("Nothing to buy on the AH: you have it all.", 0.4, 1, 0.4, true)
    else
        tt:AddLine("Buy on the AH: " .. Names(buy), 1, 1, 1, true)
    end
    if #vendor > 0 then tt:AddLine("From a vendor: " .. Names(vendor), 1, 1, 0.6, true) end
    local hint
    if not ns.AuctionHouse.CanMakeLists() then
        hint = "Click: list them in chat, then Shift+click one to search for it."
    elseif AuctionHouseFrame and AuctionHouseFrame:IsShown() then
        hint = "Click: search for them now in Auctionator's Shopping tab."
    else
        hint = "Click: make the \"ProfitCraft\" shopping list for the AH."
    end
    tt:AddLine(hint, 0.4, 0.8, 1, true)
    tt:AddLine("How many: the count box next to Create All.", GRAY[1], GRAY[2], GRAY[3], true)
end

-- ProfitCraft section for a reagent (hovered in the profession window): every way to get it, cheapest first.
-- `need` = how many the selected recipe uses (optional).
function Display.AddReagentLines(tt, itemID, need)
    local way = ns.Engine:ReagentCost(itemID)
    tt:AddLine(" ")
    tt:AddLine("|cffffd100ProfitCraft|r   getting " .. ns.ItemColoredName(itemID))
    if not way then
        tt:AddLine("No price yet: not on the AH in your last scan, no vendor seen, and you don't craft it.",
            GRAY[1], GRAY[2], GRAY[3], true)
        return
    end
    local options = {}
    if way.craftCost then
        local r = ns.db.recipes[way.craftRecipeID]
        local from = {}
        for _, reagent in ipairs(r and r.reagents or {}) do from[#from + 1] = reagent.qty .. "x " .. ns.ItemName(reagent.item) end
        local yield = r and ns.Data.Yield(r) or 1
        options[#options + 1] = { cost = way.craftCost, label = "Craft" .. (#from > 0 and (" from " .. table.concat(from, ", ")) or "")
            .. (yield ~= 1 and (" (makes " .. ns.Qty(yield) .. ")") or ""), source = "craft" }
    end
    if way.ah then options[#options + 1] = { cost = way.ah, label = "Buy on the AH", source = "ah" } end
    if way.vendor then options[#options + 1] = { cost = way.vendor, label = "Buy from a vendor", source = "vendor" } end
    table.sort(options, function(a, b) return a.cost < b.cost end)
    for i, o in ipairs(options) do
        local bright = i == 1
        tt:AddDoubleLine((bright and "" or "|cff999999") .. o.label .. (bright and "" or "|r"), ns.Money(o.cost) .. " each",
            1, 1, 1, bright and 1 or 0.6, bright and 1 or 0.6, bright and 1 or 0.6)
    end
    if #options > 1 then
        local best, next = options[1], options[2]
        local verb = best.source == "craft" and "Craft it" or (best.source == "vendor" and "Buy it from a vendor" or "Buy it on the AH")
        tt:AddLine(("%s: saves %s each over the next way."):format(verb, ns.Money(next.cost - best.cost)), 0.4, 1, 0.4, true)
    end
    local have = ns.ItemCount(itemID)
    if need and need > 0 then
        tt:AddLine(("You have %d, this recipe uses %s."):format(have, ns.Qty(need)),
            have >= need and 0.4 or 0.9, have >= need and 1 or 0.9, have >= need and 0.4 or 0.9)
    elseif have > 0 then
        tt:AddLine(("You have %d."):format(have), 0.9, 0.9, 0.9)
    end
end

-- Two short lines for a craft with a purple stripe: what it costs and makes disenchanted, then how.
function Display.AddDisenchantNote(tt, res, rank)
    local de = res.de
    if not (de and de.profit) then return end
    local steps = {}
    if de.buyCheaper then
        -- the same item is cheaper on the AH than making it: say so, with the numbers for buying it
        tt:AddLine(("%s: buy it on the AH for %s (making it costs %s), profit %s (%s)"):format(Display.DE_LABELS[rank],
            ns.Money(de.ahEach), ns.Money(de.makeEach), ns.Money(de.ahProfit), ns.Percent(de.ahRoi)),
            PURPLE[1], PURPLE[2], PURPLE[3], true)
        steps[1] = "buy " .. ns.ItemName(res.out) .. " on the AH"
    else
        local ah = de.ahEach and (" (AH " .. ns.Money(de.ahEach) .. ")") or ""
        tt:AddLine(("%s: make it for %s%s, profit %s (%s)"):format(Display.DE_LABELS[rank], ns.Money(res.plan.cost), ah,
            ns.Money(de.profit), ns.Percent(de.roi)), PURPLE[1], PURPLE[2], PURPLE[3], true)
        local made = {}
        for _, p in ipairs(res.plan.parts) do
            if p.source == "craft" then made[#made + 1] = ns.ItemName(p.item) end
        end
        if #made > 0 then steps[1] = "make the " .. table.concat(made, " and ") .. " yourself" end
        steps[#steps + 1] = "craft it"
    end
    steps[#steps + 1] = "disenchant it"
    local main = de.mats and de.mats[1]
    steps[#steps + 1] = main and ("sell the mats (mostly " .. ns.ItemName(main.item) .. ")") or "sell the mats"
    tt:AddLine("How: " .. table.concat(steps, ", ") .. ".", 0.85, 0.85, 0.85, true)
end

-- Adds the ProfitCraft section for recipe `rid` to tooltip `tt`.
-- opts: rank, relaxed (rank came from the low-skill fallback), step, notLearned, header,
--       trainCost (trainer fee) or recipeCost (AH price of the recipe item),
--       patternItem, patternStatus ("known"/"other"/nil), patternNeed ({prof, level, rank} when skill is too low)
function Display.AddRecipeLines(tt, rid, opts)
    opts = opts or {}
    if opts.header ~= false then
        tt:AddLine(" ")
        local title = "|cffffd100ProfitCraft|r"
        local style = opts.rank and Display.RANKS[opts.rank]
        if style then title = title .. "   |c" .. style.hex .. style.label .. "|r" end
        tt:AddLine(title)
    end

    if not ns.HasPrices() then
        tt:AddLine("No price addon loaded (ForeverForge Auction or Auctionator), so there are no prices.", 1, 0.3, 0.3, true)
        return
    end

    local res = ns.Engine:Evaluate(rid)
    if not res then
        tt:AddLine("Doesn't make an item you can sell.", GRAY[1], GRAY[2], GRAY[3], true)
        return
    end
    local plan = res.plan

    if opts.notLearned then tt:AddLine("You haven't learned this yet.", GRAY[1], GRAY[2], GRAY[3]) end

    -- Purple stripe: a short note on top saying why, and how
    if opts.deRank and Display.DE_LABELS[opts.deRank] then Display.AddDisenchantNote(tt, res, opts.deRank) end

    -- Profit and return from selling the item
    local de = res.de
    local function ProfitText(profit, roi)
        local color = profit >= 0 and "|cff40ff40" or "|cffff4040"
        local text = color .. ns.Money(profit) .. "|r"
        if roi then text = text .. "  |cffaaaaaa(" .. ns.Percent(roi) .. " return)|r" end
        return text
    end
    if res.profit then
        tt:AddDoubleLine("Profit per craft", ProfitText(res.profit, res.roi), WHITE[1], WHITE[2], WHITE[3])
    end

    -- Sale side: listed price, then what the auction house keeps
    local makes = plan.yield ~= 1 and (" (makes " .. ns.Qty(plan.yield) .. ")") or ""
    if res.sell then
        tt:AddDoubleLine("Sells for" .. makes, ns.Money(res.sellGross), 0.8, 0.8, 0.8, 1, 1, 1)
        tt:AddDoubleLine("AH cut (" .. ns.Percent(ns.Cut()) .. ")", ns.Money(-res.sellCut), 0.8, 0.8, 0.8, 1, 0.55, 0.55)
        local age = ns.AHAge(res.out)
        if age and age >= 2 then
            tt:AddLine(("   price is %d days old, rescan the AH"):format(age), 1, 0.6, 0.2)
        end
    else
        tt:AddLine(ns.ItemName(res.out) .. " has no AH price yet. Open the AH so ForeverForge Auction scans it (or scan with Auctionator).", 1, 0.6, 0.2, true)
    end

    -- Disenchant side (only Enchanters get res.de): its own profit, never mixed into the one above
    if de then
        if de.profit then
            tt:AddDoubleLine("Profit per craft, disenchanted", ProfitText(de.profit, de.roi), PURPLE[1], PURPLE[2], PURPLE[3])
        end
        -- make it, or buy that same item on the AH to disenchant?
        if de.makeEach and de.ahEach then
            tt:AddDoubleLine("Make it  vs  buy it on the AH", ns.Money(de.makeEach) .. "  vs  " .. ns.Money(de.ahEach) .. " each",
                0.8, 0.8, 0.8, 1, 1, 1)
            if de.buyCheaper then
                tt:AddLine(("Buy it on the AH to disenchant: saves %s each, profit %s (%s)."):format(
                    ns.Money(de.makeEach - de.ahEach), ns.Money(de.ahProfit), ns.Percent(de.ahRoi)), 1, 0.6, 0.2, true)
            end
        end
        AddDisenchant(tt, de, plan.yield)
        AddBuyCompare(tt, res)
    end

    -- Cost side
    if plan.complete then
        tt:AddDoubleLine("Reagent cost (cheapest way)", ns.Money(-plan.cost), 0.8, 0.8, 0.8, 1, 0.55, 0.55)
    else
        tt:AddDoubleLine("Reagent cost", "missing prices", 0.8, 0.8, 0.8, 1, 0.3, 0.3)
    end
    AddPlan(tt, plan.parts, 1, 1)

    -- Posting guidance. Enchanters: below what the mats fetch, disenchanting pays more than the sale.
    if res.breakEven and res.sell then
        local floor, disenchantFloor = res.breakEven, false
        -- the listing price whose sale nets what disenchanting does
        local deFloor = de and (de.net and de.net / (1 - ns.Cut()) or de.each)
        if deFloor and deFloor > floor then floor, disenchantFloor = deFloor, true end
        -- round up so the shown price always covers costs (to the silver above 10g, where copper isn't shown)
        floor = math.ceil(floor - 1e-9)
        if floor >= 100000 then floor = math.ceil(floor / 100) * 100 end
        tt:AddDoubleLine("Don't sell below", ns.Money(floor) .. " each", 0.8, 0.8, 0.8, 1, 0.82, 0)
        if disenchantFloor then
            tt:AddLine("   below that, disenchanting it pays more", GRAY[1], GRAY[2], GRAY[3])
        end
    end
    local minReturn = (ns.settings or ns.DEFAULTS).minReturn or 0
    if res.profit and res.profit > 0 and res.roi and res.roi * 100 < minReturn then
        tt:AddLine(("Thin margin (under %d%% return): one undercut can wipe out the profit."):format(minReturn),
            1, 0.6, 0.2, true)
    end

    -- Glowing only because nothing here cleared the minimum profit (see Engine:GlowRanks)
    if opts.rank and opts.relaxed then
        local floor = (ns.settings or ns.DEFAULTS).minProfit or 0
        tt:AddLine(("Nothing here clears your %s minimum profit yet, so this is the best of the rest."):format(
            ns.Money(floor)), GRAY[1], GRAY[2], GRAY[3], true)
    end

    -- Trainer / buying the recipe: payback on what it costs to learn
    local learnCost = opts.trainCost or opts.recipeCost
    if learnCost and learnCost > 0 then
        tt:AddDoubleLine(opts.trainCost and "Training cost" or "Recipe on the AH", ns.Money(learnCost),
            0.8, 0.8, 0.8, 1, 1, 1)
        if res.profit and res.profit > 0 then
            tt:AddLine(("Pays for itself after %d craft(s)."):format(math.ceil(learnCost / res.profit)), 0.4, 1, 0.4)
        end
    end

    -- Recipe items: learn it or sell it?
    if opts.patternItem then
        local patternPrice = ns.AHPrice(opts.patternItem)
        local net = patternPrice and patternPrice * (1 - ns.Cut())
        if net then
            tt:AddDoubleLine("This recipe item sells for", ns.Money(net), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        local need = opts.patternNeed
        if need and opts.patternStatus ~= "known" and opts.patternStatus ~= "other" then
            tt:AddLine(("Needs %s %d to learn (you have %d)."):format(need.prof, need.level, need.rank), 1, 0.5, 0.25, true)
        end
        if opts.patternStatus == "known" then
            tt:AddLine("You already know this recipe" .. (net and ", so sell it." or "."), 1, 0.82, 0, true)
        elseif opts.patternStatus == "other" then
            tt:AddLine("Not one of your professions" .. (net and ", so sell it." or "."), 1, 0.82, 0, true)
        elseif res.profit and res.profit > 0 and need then
            tt:AddLine("Worth learning once you reach that skill.", 0.4, 1, 0.4, true)
        elseif res.profit and res.profit > 0 then
            if net then
                tt:AddLine(("Learning beats selling it after %d craft(s)."):format(math.ceil(net / res.profit)),
                    0.4, 1, 0.4, true)
            else
                tt:AddLine("Worth learning: every craft makes a profit.", 0.4, 1, 0.4, true)
            end
        elseif res.profit then
            tt:AddLine(net and "Crafting loses money, so sell the recipe instead."
                or "Crafting loses money, so don't bother learning it.", 1, 0.4, 0.4, true)
        end
    end

    -- Multi-step hint
    if opts.step then
        local top = ns.db.recipes[opts.step.top]
        local style = Display.RANKS[opts.step.rank]
        if top and style then
            tt:AddLine("Step in your |c" .. style.hex .. style.label:lower() .. "|r craft: " .. (top.name or "?"), 0.9, 0.9, 0.9, true)
        end
    end

    -- only nudge when it could fill a gap (a reagent we couldn't price)
    local missing = plan.complete and {} or ns.Data.UnscannedProfessions()
    if #missing > 0 then
        tt:AddLine("Open your " .. table.concat(missing, ", ") .. " window once to use it for multi-step crafts.",
            GRAY[1], GRAY[2], GRAY[3], true)
    end
end

-- Shows our section on a list row: append to Blizzard's tooltip if it already opened one.
function Display.ShowForRow(row, title, rid, opts)
    local tt = GameTooltip
    if not tt:IsOwned(row) then
        tt:SetOwner(row, "ANCHOR_RIGHT")
        if title then tt:AddLine(title, 1, 1, 1) end
    end
    Display.AddRecipeLines(tt, rid, opts)
    tt:Show()
end
