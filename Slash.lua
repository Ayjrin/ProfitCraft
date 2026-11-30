-- ProfitCraft: /craftprofit (alias /cprofit)
--   /craftprofit          top 5 crafts across your professions (ranked by the "Rank glows by" setting)
--   /craftprofit options  open the settings page
--   /craftprofit status   what ProfitCraft has learned so far (for troubleshooting)
--   /craftprofit why      per profession: why crafts glow or don't (prices, profit, the glow bar)
--   /craftprofit de       Enchanters: top 5 crafts to disenchant, next to buying gear to disenchant
--   /craftprofit errors   errors recorded this and earlier sessions ("errors clear" forgets them)
--   /craftprofit reset    forget this character's known recipes (re-open profession windows after)
local _, ns = ...

local function Top()
    local ids = {}
    for rid in pairs(ns.KnownSet()) do ids[#ids + 1] = rid end
    if #ids == 0 then
        ns.Print("Open your profession windows once so I can see your recipes.")
        return
    end
    local list = ns.Engine:Rank(ids)
    if #list == 0 then
        ns.Print("Nothing profitable right now. Open the AH so ForeverForge Auction scans it (or scan with Auctionator) for fresh prices.")
        return
    end
    for i = 1, math.min(5, #list) do
        local res = list[i]
        local r = ns.db.recipes[res.recipeID]
        local prof = r.prof and ns.char.profs[r.prof]
        ns.Print(("%d. %s  |cff40ff40%s|r (%s)  |cff999999%s|r"):format(i, ns.ItemLabel(res.out), ns.Money(res.profit),
            ns.Percent(res.roi), prof and prof.name or ""))
    end
end

-- Crafting to disenchant, best first, each next to buying gear in its band to disenchant (ForeverForge).
local function TopDisenchant()
    if not ns.Engine:EnchantingSkill() then
        ns.Print("Disenchant rankings are for Enchanters.")
        return
    end
    local ids = {}
    for rid in pairs(ns.KnownSet()) do ids[#ids + 1] = rid end
    local list = ns.Engine:DisenchantRank(ids)
    local FF = ns.ForeverForge
    local hasFF = FF and FF.Loaded()
    if #list == 0 then
        ns.Print("Nothing you craft makes a profit disenchanted right now.")
    end
    for i = 1, math.min(5, #list) do
        local e = list[i]
        local deal = hasFF and FF.BuyForItem(e.out)
        local versus = e.de.buyCheaper and ("  |cffff9933cheaper to buy on the AH (%s vs %s to make)|r")
            :format(ns.Money(e.de.ahEach), ns.Money(e.de.makeEach)) or ""
        if deal then
            versus = versus .. (deal.roi > (e.roi or 0) and ("  |cffff9933buying this band pays %s|r"):format(ns.Percent(deal.roi))
                or ("  |cff999999buying this band: %s|r"):format(ns.Percent(deal.roi)))
        end
        ns.Print(("%d. %s  |cffc799ff%s|r (%s)%s"):format(i, ns.ItemLabel(e.out), ns.Money(e.profit), ns.Percent(e.roi), versus))
    end
    if not hasFF then
        ns.Print("Add ForeverForge Auction to compare with buying gear to disenchant.")
        return
    end
    local buys = FF.Buys()
    local best = buys and buys.best
    if best then
        ns.Print(("Best buy & disenchant (ForeverForge): %s at %s, |cff40ff40%s|r (%s return), %d deal(s) in your last scan.")
            :format(ns.ItemLabel(best.itemID), ns.Money(best.price), ns.Money(best.profit), ns.Percent(best.roi), buys.count))
    else
        ns.Print("ForeverForge saw no gear worth buying to disenchant in your last scan.")
    end
end

local function Status()
    local recipes, vendor = 0, 0
    for _ in pairs(ns.db.recipes) do recipes = recipes + 1 end
    for _ in pairs(ns.db.vendor) do vendor = vendor + 1 end
    ns.Print("Prices: " .. (ns.HasPrices() and ("|cff40ff40" .. ns.PriceSources() .. "|r") or "|cffff4040no price addon|r"))
    ns.Print(("Recipes seen: %d   Vendor prices: %d"):format(recipes, vendor))
    for profID, p in pairs(ns.char.profs) do
        local count = 0
        for _ in pairs(ns.char.known[profID] or {}) do count = count + 1 end
        ns.Print(("  %s %s/%s: %d recipes known"):format(p.name or profID, tostring(p.rank), tostring(p.max), count))
    end
    local missing = ns.Data.UnscannedProfessions()
    if #missing > 0 then ns.Print("  Not opened yet: " .. table.concat(missing, ", ")) end
    ns.Print(("Profession window hooked: %s   Trainer hooked: %s   AH tab: %s   AH browse: %s"):format(
        tostring(ns.Professions.hooked), tostring(ns.Trainer.hooked), tostring(ns.AuctionHouse.tabCreated or false),
        tostring(ns.AuctionHouse.browseHooked or false)))
    ns.Print(("What's Training: %s"):format(ns.WhatsTraining.hooked and "hooked"
        or (ns.WhatsTraining.Loaded() and "loaded, open its profession tab once" or "not loaded")))
    ns.Print("LibAHTab: " .. ((LibStub and LibStub("LibAHTab-1-0", true)) and "found" or "missing"))
    local enchanting = ns.Disenchant.PlayerSkill()
    ns.Print("Disenchant values: " .. (enchanting and ("on (Enchanting " .. enchanting .. ")") or "off (no Enchanting)"))
    ns.Print("ForeverForge Auction: " .. (ns.ForeverForge.Loaded() and "|cff40ff40found|r (disenchant values and buy deals)"
        or "not loaded (ProfitCraft's own disenchant tables)"))
    if #ns.db.errors > 0 then ns.Print(("|cffff6060%d error(s) recorded.|r /craftprofit errors"):format(#ns.db.errors)) end
end

-- Why each profession glows (or doesn't): how many known crafts have prices, make money, clear the bars.
local function Why()
    local s = ns.settings
    ns.Print(("Glow bar: %d%% return and %s profit per craft, ranked by %s."):format(s.minReturn, ns.Money(s.minProfit),
        s.rankBy == "profit" and "profit" or "return"))
    local any = false
    for profID, p in pairs(ns.char.profs) do
        local ids = {}
        for rid in pairs(ns.char.known[profID] or {}) do ids[#ids + 1] = rid end
        if #ids > 0 then
            any = true
            local items, priced, profitable, returnOK, both, disenchant = 0, 0, 0, 0, 0, 0
            for _, rid in ipairs(ids) do
                local res = ns.Engine:Evaluate(rid)
                if res then
                    items = items + 1
                    if res.profit then priced = priced + 1 end
                    if res.profit and res.profit > 0 then profitable = profitable + 1 end
                    if ns.Engine.Qualifies(res, true) then returnOK = returnOK + 1 end
                    if ns.Engine.Qualifies(res) then both = both + 1 end
                    if res.de and res.de.profit and res.de.profit > 0 then disenchant = disenchant + 1 end
                end
            end
            ns.Print(("|cffffd100%s|r %s: %d known, %d make items, %d priced, %d profitable, %d clear the return, %d clear both%s")
                :format(p.name or profID, tostring(p.rank), #ids, items, priced, profitable, returnOK, both,
                    disenchant > 0 and (", %d profitable disenchanted"):format(disenchant) or ""))
            local ranking = ns.Engine:ProfessionRanking(profID)
            for i = 1, math.min(3, #ranking.list) do
                local res = ranking.list[i]
                ns.Print(("   %d. %s  %s (%s)%s"):format(i, ns.ItemLabel(res.out), ns.Money(res.profit), ns.Percent(res.roi),
                    ranking.relaxed and "  |cffaaaaaaunder your profit bar|r" or ""))
            end
            for i = 1, math.min(3, #ranking.deList) do
                local e = ranking.deList[i]
                ns.Print(("   |cffc799ffdisenchant %d.|r %s  %s (%s)"):format(i, ns.ItemLabel(e.out), ns.Money(e.profit),
                    ns.Percent(e.roi)))
            end
            if #ranking.list == 0 then
                if priced < items then
                    ns.Print("   Nothing glows. Some products have no AH price: open the AH so ForeverForge Auction scans it (or scan with Auctionator).")
                elseif profitable == 0 then
                    ns.Print("   Nothing glows: no known craft makes money at current prices.")
                else
                    ns.Print(("   Nothing glows: no profitable craft clears the %d%% return bar (lower it in /craftprofit options).")
                        :format(s.minReturn))
                end
            end
        end
    end
    if not any then ns.Print("No recipes yet. Open each profession window once.") end
    local d = ns.db.diag.professions
    if d then
        ns.Print(("Profession window last paint: %d recipe rows, %d glowing%s"):format(d.rows or 0, d.glowing or 0,
            d.foreign and " (viewing someone else's profession)" or ""))
    end
end

local function Errors()
    if #ns.db.errors == 0 then
        ns.Print("No errors recorded.")
        return
    end
    for i, e in ipairs(ns.db.errors) do
        local when = date and e.at and e.at > 0 and date("%b %d %H:%M", e.at) or "?"
        ns.Print(("%d. [%s] %s (x%d): %s"):format(i, when, e.where or "?", e.count or 1, e.err or "?"))
    end
    ns.Print("/craftprofit errors clear forgets them.")
end

SLASH_PROFITCRAFT1 = "/craftprofit"
SLASH_PROFITCRAFT2 = "/cprofit"
SlashCmdList.PROFITCRAFT = function(msg)
    if not ns.IsReady() then return end
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "status" then
        Status()
    elseif msg == "why" then
        Why()
    elseif msg == "de" or msg == "disenchant" then
        TopDisenchant()
    elseif msg == "errors" then
        Errors()
    elseif msg == "errors clear" then
        wipe(ns.db.errors)
        ns.Print("Errors cleared.")
    elseif msg == "options" or msg == "config" then
        ns.Options.Open()
    elseif msg == "reset" then
        wipe(ns.char.known)
        wipe(ns.char.profs)
        ns.Engine:Invalidate()
        ns.Print("Forgot this character's recipes. Open each profession window again.")
    elseif msg == "debug" then
        ns.debug = not ns.debug
        ns.Print("Debug errors " .. (ns.debug and "on" or "off"))
    else
        Top()
    end
end
