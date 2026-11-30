-- ProfitCraft: reads ForeverForge Auction's prices (its automatic full scan) and disenchant numbers,
-- when it's installed, so crafting to disenchant can be weighed against buying gear to disenchant on the
-- same yardstick.
--
-- Read-only and optional. Only ForeverForge Auction's own functions are called (ForeverForgeAuction.Market
-- and .DE, the ones its Disenchant tab uses), each one wrapped so a change on its side can't break ours.
-- Nothing of theirs is copied or changed. Without it, everything here returns nil and ProfitCraft uses its
-- own disenchant tables.
local _, ns = ...

local FF = {}
ns.ForeverForge = FF

local WEAPON, ARMOR = 2, 4
local BUYS_TTL = 300 -- seconds; reading the deals walks ForeverForge's whole price book, so not often

local function Auction()
    local a = ForeverForgeAuction
    if type(a) == "table" and type(a.Market) == "table" and type(a.DE) == "table" then return a end
end

function FF.Loaded() return Auction() ~= nil end

-- The lowest buyout ForeverForge Auction last saw for an item (its full scan, browsing, or Auctionator's
-- price when that's newer: Market:Get folds it in), and how many whole days ago. nil when it has none,
-- or when the item comes in random suffixes ("of the Bear"), which it prices per suffix.
function FF.Price(itemID)
    local a = Auction()
    local M = a and a.Market
    if not (M and type(M.Get) == "function") or type(itemID) ~= "number" then return nil end
    if type(M.HasSuffixes) == "function" then
        local ok, has = pcall(M.HasSuffixes, itemID)
        if not ok or has then return nil end
    end
    local ok, e = pcall(M.Get, M, tostring(itemID))
    if not ok or type(e) ~= "table" then return nil end
    local low = tonumber(e.low)
    if not low or low <= 0 then return nil end
    local t = tonumber(e.t)
    local age = t and math.max(0, math.floor((time() - t) / 86400)) or nil
    return math.floor(low + 0.5), age
end

-- Your choices on ForeverForge's Disenchant tab (Arcane Salvager, minimum profit...), or nil.
local function Options(a)
    if type(a.DE.Get) ~= "function" then return nil end
    local ok, o = pcall(a.DE.Get)
    return ok and type(o) == "table" and o or nil
end

-- The same price rules as ForeverForge's Disenchant tab: mats from your scans in the last few days,
-- plus the Arcane Salvager bonus when you ticked it there.
local function BuyOptions(a, o)
    local days = tonumber(a.DE.FRESH_DAYS) or 2
    return { since = time() - days * 86400, salvager = (o and o.salvager) or nil }
end

-- What one `itemID` disenchants into by ForeverForge's reckoning, or nil (not loaded, can't be
-- disenchanted, or a mat has no recent price there):
--   net       average value per item after the AH cut and deposit
--   mats      { item, min, max, chance (fraction), avg (expected count), unit (per mat, after the cut) }
--   salvager  true when the Arcane Salvager bonus is counted
function FF.Disenchant(itemID)
    local a = Auction()
    local M = a and a.Market
    if not (M and type(M.DisenchantSpread) == "function") then return nil end
    local ok, s = pcall(M.DisenchantSpread, M, itemID, nil, BuyOptions(a, Options(a)))
    if not ok or type(s) ~= "table" or not s.avg or (s.missing and #s.missing > 0) then return nil end
    local mats = {}
    for _, line in ipairs(s.lines or {}) do
        local chance = (tonumber(line.chance) or 0) / 100
        if line.itemID and chance > 0 then
            mats[#mats + 1] = { item = line.itemID, min = line.min, max = line.max, chance = chance,
                avg = chance * ((line.min or 0) + (line.max or 0)) / 2, unit = line.each }
        end
    end
    return { net = s.avg, mats = mats, salvager = s.salvager or false }
end

---------------------------------------------------------------------------
-- Buying gear to disenchant: ForeverForge's deals (items in your last scan under their band's value
-- less your minimum profit), boiled down to the best return per band and overall.
---------------------------------------------------------------------------
local buys, buysAt

function FF.Forget() buys, buysAt = nil, nil end

local function BandKey(weapon, upper) return (weapon and "w" or "a") .. tostring(upper) end

-- { best = deal, byBand = { [key] = deal }, count } where deal = { itemID, price, profit, roi, upper, weapon },
-- or nil without ForeverForge Auction.
function FF.Buys()
    if buys and GetTime() - buysAt < BUYS_TTL then return buys end
    local a = Auction()
    if not (a and type(a.DE.Deals) == "function") then return nil end
    local ok, deals = pcall(a.DE.Deals, Options(a))
    local out = { byBand = {}, count = 0 }
    if ok and type(deals) == "table" then
        for _, d in ipairs(deals) do
            local price, profit, band = tonumber(d.price), tonumber(d.profit), d.band
            if price and price > 0 and profit and type(band) == "table" and band.upper then
                local deal = { itemID = d.itemID, price = price, profit = profit, roi = profit / price,
                    upper = band.upper, weapon = band.weapon and true or false }
                out.count = out.count + 1
                local key = BandKey(deal.weapon, deal.upper)
                if not out.byBand[key] or deal.roi > out.byBand[key].roi then out.byBand[key] = deal end
                if not out.best or deal.roi > out.best.roi then out.best = deal end
            end
        end
    elseif not ok then
        ns.ReportError("ForeverForge deals", deals)
    end
    buys, buysAt = out, GetTime()
    return out
end

-- The best buy-to-disenchant deal in the same green band as `itemID` (armor and weapons apart), or nil.
-- ForeverForge's buying is for green gear only.
function FF.BuyForItem(itemID)
    local a = Auction()
    if not (a and type(a.Market.GreenBandOf) == "function") then return nil end
    local _, _, _, _, _, classID = ns.ItemInstant(itemID)
    if classID ~= ARMOR and classID ~= WEAPON then return nil end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, quality, itemLevel = getInfo(itemID)
    if quality ~= 2 or not itemLevel then return nil end
    local ok, upper = pcall(a.Market.GreenBandOf, itemLevel)
    if not ok or not upper then return nil end
    local all = FF.Buys()
    return all and all.byBand[BandKey(classID == WEAPON, upper)] or nil, all
end
