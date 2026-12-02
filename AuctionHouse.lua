-- ProfitCraft: auction house integration.
--   * "Profit" tab (next to Auctionator's tabs): your profitable crafts with sortable columns; tick the
--     ones you want and turn their reagents into an Auctionator shopping list. Enchanters get a
--     Sell / Disenchant switch: the Disenchant view ranks crafts by what they make disenchanted and,
--     with ForeverForge Auction, puts buying gear to disenchant next to it.
--   * Browse results (e.g. the Recipes category): gold/silver/bronze on the best recipe items you can
--     learn at your current skill and don't know yet.
local ADDON, ns = ...

local AH = {}
ns.AuctionHouse = AH

local TAB_ID = "ProfitCraft"
local LIST_NAME = "ProfitCraft"
local ROW_HEIGHT = 22
local NAME_LEFT = 52 -- checkbox + icon

-- Right-hand columns, right to left, and which view shows each ("sell" or "de").
-- "Buy & DE" also needs ForeverForge Auction.
local BOTH = { sell = true, de = true }
local COLUMNS = {
    { key = "roi", title = "Return", width = 50, views = BOTH },
    { key = "profit", title = "Profit", width = 84, views = BOTH },
    { key = "buy", title = "Buy & DE", width = 64, views = { de = true }, ff = true },
    { key = "cut", title = "AH cut", width = 72, views = { sell = true } },
    { key = "de", title = "Disenchanted", width = 84, views = { de = true } },
    { key = "ah", title = "Item on AH", width = 72, views = { de = true } },
    { key = "sells", title = "Sells for", width = 84, views = { sell = true } },
    { key = "cost", title = "Reagent cost", width = 84, views = BOTH },
    { key = "prof", title = "Profession", width = 84, left = true, views = BOTH },
}
local FIRST_RIGHT, GAP = -8, 6
local BAR_HEIGHT = 22 -- the Sell / Disenchant switch above the list (Enchanters only)
local offsets = {}    -- column key -> right edge offset from the row's right edge (nil = hidden)
local layoutKey       -- the layout currently applied (view, bar, ForeverForge)

local function AuctionatorAPI() return Auctionator and Auctionator.API and Auctionator.API.v1 end
local function TabLib() return LibStub and LibStub("LibAHTab-1-0", true) end

---------------------------------------------------------------------------
-- Shopping list
---------------------------------------------------------------------------
-- Walks a plan down to what you actually buy: crafted steps become their own reagents, after using any
-- of that intermediate you already have (9 Bolts in your bags: no Linen Cloth bought for those).
-- `left` = how many of each intermediate your bags and bank still have.
local function Collect(plan, crafts, buy, vendor, left)
    for _, part in ipairs(plan.parts) do
        local qty = part.qty * crafts
        if part.source == "craft" and part.plan then
            if left[part.item] == nil then left[part.item] = ns.ItemCount(part.item) end
            local use = math.min(left[part.item], qty)
            left[part.item] = left[part.item] - use
            qty = qty - use
            if qty > 1e-6 then Collect(part.plan, math.ceil(qty / part.plan.yield - 1e-6), buy, vendor, left) end
        elseif part.source == "vendor" then
            vendor[part.item] = (vendor[part.item] or 0) + qty
        else
            buy[part.item] = (buy[part.item] or 0) + qty
        end
    end
end

-- What to buy for `crafts` of each plan, the cheapest way, less what's in your bags and bank:
-- buy (AH) and vendor lists of { item, need }, sorted by name, and how many AH reagents you already have.
function AH.Needs(plans, crafts)
    local buy, vendor, left = {}, {}, {}
    for _, plan in ipairs(plans) do Collect(plan, crafts, buy, vendor, left) end
    local function List(t)
        local out, owned = {}, 0
        for itemID, qty in pairs(t) do
            local need = math.ceil(qty - 1e-6) - ns.ItemCount(itemID)
            if need > 0 then out[#out + 1] = { item = itemID, need = need } else owned = owned + 1 end
        end
        table.sort(out, function(a, b) return ns.ItemName(a.item) < ns.ItemName(b.item) end)
        return out, owned
    end
    local buyList, owned = List(buy)
    return buyList, (List(vendor)), owned
end

local function OpenShoppingTab()
    local lib = TabLib()
    local state = lib and lib.internalState
    if not state or not state.usedIDs then return false end
    for id, button in pairs(state.usedIDs) do
        local text = (button.GetText and button:GetText() or ""):lower()
        if id ~= TAB_ID and (id:lower():find("shopping") or text:find("shopping")) then
            return (pcall(lib.SetSelected, lib, id))
        end
    end
    return false
end

local function ItemLink(itemID)
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not info then return nil end
    local ok, _, link = pcall(info, itemID)
    return ok and link or nil
end

-- Can Auctionator make shopping lists for us? Without it the reagents go to chat instead.
function AH.CanMakeLists()
    local api = AuctionatorAPI()
    return api and api.CreateShoppingList and api.ConvertToSearchString and true or false
end

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() and true or false end

-- Shops for `crafts` of each plan the cheapest way. Returns a status message, or nil + true when item
-- names are still loading (call again shortly).
--   searchNow + AH open + Auctionator: searches them at once in Auctionator's Shopping tab
--   Auctionator: a "ProfitCraft" shopping list, ready for the AH
--   no Auctionator: the reagents listed in chat as item links, which Shift+click searches for
--   (ForeverForge Auction's Browse, or Blizzard's own search box)
function AH.Shop(plans, crafts, attempt, searchNow)
    attempt = attempt or 1
    local api = AH.CanMakeLists() and AuctionatorAPI() or nil
    local buy, vendor, owned = AH.Needs(plans, crafts)

    local items, loading = {}, false
    local nameOf = C_Item and C_Item.GetItemNameByID or GetItemInfo
    for _, it in ipairs(buy) do
        local name = nameOf(it.item)
        local link = not api and ItemLink(it.item) or nil
        if not name or (not api and not link) then
            loading = true
            if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(it.item) end
        end
        items[#items + 1] = { name = name or ns.ItemName(it.item), need = it.need, link = link or ns.ItemName(it.item) }
    end
    if loading and attempt < 4 then return nil, true end

    local vendorText = {}
    for _, v in ipairs(vendor) do vendorText[#vendorText + 1] = v.need .. "x " .. ns.ItemName(v.item) end

    local message
    if #items == 0 then
        message = "You already have every auction house reagent in your bags or bank."
    elseif api and searchNow and AHOpen() and api.MultiSearchAdvanced then
        local terms = {}
        for _, it in ipairs(items) do terms[#terms + 1] = { searchString = it.name, isExact = true, quantity = it.need } end
        local ok, err = pcall(api.MultiSearchAdvanced, ADDON, terms)
        if not ok then return "Couldn't start the search: " .. tostring(err) end
        message = ("Searching %d reagent(s) in Auctionator's Shopping tab."):format(#items)
    elseif api then
        local strings = {}
        for _, it in ipairs(items) do
            local ok, term = pcall(api.ConvertToSearchString, ADDON, { searchString = it.name, isExact = true, quantity = it.need })
            if ok and term then strings[#strings + 1] = term end
        end
        local ok, err = pcall(api.CreateShoppingList, ADDON, LIST_NAME, strings)
        if not ok then return "Couldn't create the shopping list: " .. tostring(err) end
        message = ("Shopping list \"%s\" created with %d item(s)."):format(LIST_NAME, #strings)
        if not AHOpen() then
            message = message .. " It's in Auctionator's Shopping tab at the AH."
        elseif not OpenShoppingTab() then
            message = message .. " Find it in Auctionator's Shopping tab."
        end
    else
        ns.Print("Reagents to buy (Shift+click one to search for it):")
        for _, it in ipairs(items) do ns.Print(("   %dx %s"):format(it.need, it.link)) end
        message = ("Listed %d reagent(s) in chat. Shift+click one there to search for it."):format(#items)
    end
    if #items > 0 and owned > 0 then message = message .. (" Skipped %d you already have."):format(owned) end
    if #vendorText > 0 then message = message .. "\nBuy from a vendor: " .. table.concat(vendorText, ", ") end
    return message
end

-- The Profit tab's button: a shopping list for the ticked crafts.
function AH.CreateShoppingList(recipeResults, crafts, attempt)
    if #recipeResults == 0 then return "Tick at least one craft first." end
    local plans = {}
    for i, res in ipairs(recipeResults) do plans[i] = res.plan end
    return AH.Shop(plans, crafts, attempt, false)
end

---------------------------------------------------------------------------
-- Profit tab
---------------------------------------------------------------------------
local panel
local rows, results, glowRanks, selected = {}, {}, {}, {}
local offset, defaultsPicked, fit = 0, {}, 0
local sortKey, sortAscending -- nil = follow the "Rank glows by" setting
local view = "sell"          -- "sell", or "de" for Enchanters who picked Disenchant

-- Which view the tab shows: Disenchant only for Enchanters who picked it.
local function CurrentView()
    if ns.settings.profitView == "de" and ns.Engine:EnchantingSkill() then return "de" end
    return "sell"
end

local function HasFF() return ns.ForeverForge and ns.ForeverForge.Loaded() or false end

-- ForeverForge's best buy-to-disenchant deal in the same band as this craft's item, or nil.
local function BuyDeal(entry)
    if not HasFF() then return nil end
    return ns.ForeverForge.BuyForItem(entry.out)
end

local function ProfName(res)
    local r = ns.db.recipes[res.recipeID]
    local prof = r and r.prof and ns.char.profs[r.prof]
    return prof and prof.name or ""
end

local SORT_VALUE = {
    name = function(res) return ns.ItemName(res.out):lower() end,
    prof = function(res) return ProfName(res):lower() end,
    cost = function(res) return res.plan.cost end,
    sells = function(res) return res.gross or 0 end,
    de = function(res) return res.value or 0 end, -- Disenchant view entries: the batch's mats after the cut
    cut = function(res) return res.cut or 0 end,
    buy = function(res) local deal = BuyDeal(res); return deal and deal.roi or -1 end,
    ah = function(res) return res.de and res.de.ahEach or 0 end,
    profit = function(res) return res.profit end,
    roi = function(res) return res.roi or 0 end,
}

local function ActiveSort()
    if sortKey then return sortKey, sortAscending end
    return (ns.settings.rankBy == "profit") and "profit" or "roi", false
end

local function SortResults()
    local key, ascending = ActiveSort()
    local value = SORT_VALUE[key]
    table.sort(results, function(a, b)
        local va, vb = value(a), value(b)
        if va ~= vb then
            if ascending then return va < vb end
            return va > vb
        end
        return ns.Engine.Compare(a, b)
    end)
end

local function Rebuild()
    local ids = {}
    for rid in pairs(ns.KnownSet()) do ids[#ids + 1] = rid end
    if view == "de" then
        results = ns.Engine:DisenchantRank(ids)
        glowRanks = ns.Engine:DisenchantRanks(ids)
    else
        results = ns.Engine:Rank(ids)
        glowRanks = ns.Engine:GlowRanks(ids)
    end
    if not defaultsPicked[view] and #results > 0 then
        for rid in pairs(glowRanks) do selected[rid] = true end
        defaultsPicked[view] = true
    end
    SortResults()
    offset = math.max(0, math.min(offset, #results - fit))
end

local function SelectedResults()
    local list = {}
    for _, res in ipairs(results) do
        if selected[res.recipeID] then list[#list + 1] = res end
    end
    return list
end

local function UpdateFooter()
    if not panel then return end
    local picked = SelectedResults()
    local crafts = ns.settings.crafts
    if #picked == 0 then
        panel.summary:SetText("Tick the crafts you want to buy reagents for.")
    else
        local cost, profit = 0, 0
        for _, res in ipairs(picked) do
            cost = cost + res.plan.cost * crafts
            profit = profit + res.profit * crafts
        end
        panel.summary:SetText(("%d craft(s) x%d:  reagents %s   profit |cff40ff40%s|r (%s)"):format(
            #picked, crafts, ns.Money(cost), ns.Money(profit), ns.Percent(cost > 0 and profit / cost or math.huge)))
    end
    panel.create:SetEnabled(#picked > 0)
end

local function Scroll(delta)
    local maxOffset = math.max(0, #results - fit)
    offset = math.max(0, math.min(offset - delta * 3, maxOffset))
    AH.Refresh()
end

local function PlaceCells(row)
    for _, col in ipairs(COLUMNS) do
        local fs, right = row.cells[col.key], offsets[col.key]
        fs:ClearAllPoints()
        if right then
            fs:SetPoint("RIGHT", row, "RIGHT", right, 0)
            fs:Show()
        else
            fs:Hide()
        end
    end
end

local function PlaceHeader(header, col)
    local right = offsets[col.key]
    header:ClearAllPoints()
    if right then
        header:SetPoint("BOTTOMRIGHT", header:GetParent(), "TOPRIGHT", right, 4)
        header:Show()
    else
        header:Hide()
    end
end

-- Lays the columns out for the view; the Sell / Disenchant switch takes a strip above the list
-- for Enchanters.
local function ApplyLayout(newView, showBar, hasFF)
    layoutKey = newView .. tostring(showBar) .. tostring(hasFF)
    wipe(offsets)
    local right = FIRST_RIGHT
    for _, col in ipairs(COLUMNS) do
        if col.views[newView] and (hasFF or not col.ff) then
            offsets[col.key] = right
            right = right - col.width - GAP
        end
    end
    for _, col in ipairs(COLUMNS) do PlaceHeader(panel.headers[col.key], col) end
    for _, row in ipairs(rows) do PlaceCells(row) end
    if sortKey and sortKey ~= "name" and not offsets[sortKey] then sortKey, sortAscending = nil, nil end

    panel.list:ClearAllPoints()
    panel.list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, showBar and -BAR_HEIGHT or 0)
    panel.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 44)
    panel.bar:SetShown(showBar)
    if showBar then
        local on, off = newView == "de" and panel.deButton or panel.sellButton,
            newView == "de" and panel.sellButton or panel.deButton
        on:LockHighlight(); off:UnlockHighlight()
    end
end

local function CreateRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    if index % 2 == 0 then
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, 0.03)
    end

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.check:SetScript("OnClick", function(self)
        if row.res then selected[row.res.recipeID] = self:GetChecked() and true or nil end
        UpdateFooter()
    end)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)

    row.cells = {}
    for _, col in ipairs(COLUMNS) do
        local fs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        fs:SetWidth(col.width)
        fs:SetJustifyH(col.left and "LEFT" or "RIGHT")
        fs:SetWordWrap(false)
        row.cells[col.key] = fs
    end
    PlaceCells(row)
    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.name:SetPoint("LEFT", row, "LEFT", NAME_LEFT, 0)
    row.name:SetPoint("RIGHT", row.cells.prof, "LEFT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row:SetScript("OnClick", function() row.check:Click() end)
    row:SetScript("OnEnter", function(self)
        if self.res then
            local opts = view == "de" and { deRank = self.rank } or { rank = self.rank }
            ns.Display.ShowForRow(self, ns.ItemName(self.res.out), self.res.recipeID, opts)
        end
    end)
    row:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)
    return row
end

local function EnsureRows()
    local height = panel.list:GetHeight() or 0
    fit = height > ROW_HEIGHT and math.floor((height - 8) / ROW_HEIGHT) or 16
    for i = #rows + 1, fit do rows[i] = CreateRow(panel.list.content, i) end
end

local function PaintHeaders()
    local key, ascending = ActiveSort()
    for headerKey, header in pairs(panel.headers) do
        local active = headerKey == key
        header.label:SetTextColor(1, active and 1 or 0.82, active and 1 or 0) -- white when sorted, gold otherwise
        header.arrow:SetShown(active)
        if active then
            if ascending then header.arrow:SetTexCoord(0, 0.5625, 0, 1) else header.arrow:SetTexCoord(0, 0.5625, 1, 0) end
        end
    end
end

local DIM, PURPLE, ORANGE, GREEN = "|cff808080", "|cffc799ff", "|cffff9933", "|cff40ff40"

-- "Buy & DE" cell: ForeverForge's best buy-to-disenchant return in this item's band. Orange with "buy"
-- when buying beats crafting it, dimmed when crafting wins, "-" when it saw nothing to buy.
local function BuyCell(entry)
    local deal = BuyDeal(entry)
    if not deal then return DIM .. "-|r" end
    if deal.roi > (entry.roi or 0) then return ORANGE .. "buy " .. ns.Percent(deal.roi) .. "|r" end
    return DIM .. ns.Percent(deal.roi) .. "|r"
end

-- One line above the list: the best return from crafting to disenchant against buying to disenchant.
local function Banner()
    if view ~= "de" then return "" end
    local best
    for _, entry in ipairs(results) do
        if not best or (entry.roi or 0) > (best.roi or 0) then best = entry end
    end
    local craft = best and ("Craft & DE best: " .. GREEN .. ns.Percent(best.roi) .. "|r (" .. ns.ItemName(best.out) .. ")")
        or "Craft & DE: nothing profitable"
    if not HasFF() then
        return craft .. DIM .. "    Add ForeverForge Auction to compare with buying gear to disenchant.|r"
    end
    local buys = ns.ForeverForge.Buys()
    local deal = buys and buys.best
    if not deal then return craft .. DIM .. "    Buy & DE: ForeverForge saw nothing worth buying in your last scan.|r" end
    local text = craft .. "    Buy & DE best (ForeverForge): " .. GREEN .. ns.Percent(deal.roi) .. "|r"
    if not best or deal.roi > (best.roi or 0) then return text .. ORANGE .. "  -> buying pays more|r" end
    return text .. GREEN .. "  -> crafting pays more|r"
end

-- Cells for one row of the Sell view (`res` from Engine:Rank) or the Disenchant view (Engine:DisenchantRank).
local function FillCells(row, res)
    row.cells.cost:SetText(ns.Money(res.plan.cost))
    if view == "de" then
        row.cells.de:SetText(PURPLE .. ns.Money(res.value) .. "|r")
        row.cells.buy:SetText(BuyCell(res))
        -- the same item on the AH: orange "buy" when that's cheaper than making it
        local ah = res.de.ahEach
        if not ah then
            row.cells.ah:SetText(DIM .. "-|r")
        elseif res.de.buyCheaper then
            row.cells.ah:SetText(ORANGE .. "buy " .. ns.Money(ah) .. "|r")
        else
            row.cells.ah:SetText(DIM .. ns.Money(ah) .. "|r")
        end
    else
        row.cells.sells:SetText(res.gross and ns.Money(res.gross) or (DIM .. "no price|r"))
        row.cells.cut:SetText("|cffff8c8c" .. ns.Money(-(res.cut or 0)) .. "|r")
    end
    row.cells.profit:SetText(GREEN .. ns.Money(res.profit) .. "|r")
    local thin = (res.roi or 0) * 100 < (ns.settings.minReturn or 0)
    row.cells.roi:SetText((thin and ORANGE or GREEN) .. ns.Percent(res.roi) .. "|r")
end

AH.rows = rows -- for the offline tests

function AH.Refresh()
    if not panel or not panel:IsShown() or not ns.IsReady() then return end
    local showBar = ns.Engine:EnchantingSkill() ~= nil
    local newView, hasFF = CurrentView(), HasFF()
    if newView ~= view then view, offset = newView, 0 end
    if layoutKey ~= view .. tostring(showBar) .. tostring(hasFF) then ApplyLayout(view, showBar, hasFF) end
    EnsureRows()
    Rebuild()
    panel.banner:SetText(Banner())
    for i, row in ipairs(rows) do
        local res = i <= fit and results[i + offset] or nil
        row.res = res
        if res then
            local r = ns.db.recipes[res.recipeID]
            row.icon:SetTexture(ns.ItemIcon(res.out) or (r and r.icon))
            row.name:SetText(ns.ItemColoredName(res.out))
            row.cells.prof:SetText(ProfName(res))
            FillCells(row, res)
            row.check:SetChecked(selected[res.recipeID] or false)
            row.rank = glowRanks[res.recipeID]
            ns.Display.SetGlow(row, row.rank)
            row:Show()
        else
            row.rank = nil
            ns.Display.SetGlow(row, nil)
            row:Hide()
        end
    end
    if #results == 0 then
        local nothing = view == "de" and "Nothing you craft makes a profit disenchanted yet."
            or "Nothing profitable yet."
        panel.empty:SetText(ns.HasPrices()
            and (nothing .. "\nForeverForge Auction scans the auction house by itself when you open it (or scan with"
                .. " Auctionator). Open each of your profession windows once.")
            or "No price addon loaded (ForeverForge Auction or Auctionator), so there are no prices.")
        panel.empty:Show()
    else
        panel.empty:Hide()
    end
    panel.more:SetText(#results > fit and ("%d-%d of %d, scroll for more"):format(offset + 1,
        math.min(offset + fit, #results), #results) or "")
    PaintHeaders()
    UpdateFooter()
end

local HEADER_HELP = {
    sells = "What the crafted item sells for on the AH.",
    de = "What the item's disenchanted mats sell for on the AH, on average, after the AH cut.",
    ah = "The same item's price on the AH. Orange \"buy\" when buying it to disenchant is cheaper than making it; "
        .. "dimmed when making it is cheaper.",
    buy = "ForeverForge Auction's best return from buying green gear in this item's band to disenchant. "
        .. "Orange \"buy\" when buying pays more than crafting it; dimmed when crafting wins; - when it saw nothing "
        .. "worth buying in your last scan.",
    profit = "Sell view: from selling the item. Disenchant view: from disenchanting it and selling the mats.",
}

local function CreateHeader(parent, key, title, col)
    local header = CreateFrame("Button", nil, parent)
    header:SetHeight(16)
    if col then
        header:SetWidth(col.width) -- placed by ApplyLayout
    else
        header:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", NAME_LEFT, 4)
        header:SetWidth(160)
    end
    header.label = header:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    header.label:SetText(title)
    header.arrow = header:CreateTexture(nil, "ARTWORK")
    header.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
    header.arrow:SetSize(9, 8)
    header.arrow:Hide()
    if col and not col.left then
        header.label:SetPoint("RIGHT", header, "RIGHT", 0, 0)
        header.arrow:SetPoint("RIGHT", header.label, "LEFT", -2, 0)
    else
        header.label:SetPoint("LEFT", header, "LEFT", 0, 0)
        header.arrow:SetPoint("LEFT", header.label, "RIGHT", 2, 0)
    end
    header:SetScript("OnClick", function()
        local current, ascending = ActiveSort()
        if current == key then
            sortKey, sortAscending = key, not ascending
        else
            -- text columns start A-Z, numbers start biggest first
            sortKey, sortAscending = key, (key == "name" or key == "prof")
        end
        offset = 0
        AH.Refresh()
    end)
    header:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if HEADER_HELP[key] then GameTooltip:AddLine(HEADER_HELP[key], 1, 0.82, 0, true) end
        GameTooltip:AddLine("Click to sort, click again to flip", 1, 1, 1)
        GameTooltip:Show()
    end)
    header:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.headers[key] = header
end

local function SetStatus(text)
    panel.status:SetText(text or "")
end

local function OnCreateClicked(attempt)
    local message, retry = AH.CreateShoppingList(SelectedResults(), ns.settings.crafts, attempt)
    if retry then
        SetStatus("Loading item names...")
        C_Timer.After(0.5, function() OnCreateClicked((attempt or 1) + 1) end)
        return
    end
    SetStatus(message)
end

local function BuildPanel()
    panel = CreateFrame("Frame", "ProfitCraftAuctionPanel", AuctionHouseFrame)
    panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 12, -52)
    panel:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -12, 30)
    panel:Hide()
    panel.headers = {}

    local okInset, list = pcall(CreateFrame, "Frame", nil, panel, "InsetFrameTemplate")
    if not okInset or not list then list = CreateFrame("Frame", nil, panel) end
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0) -- moved down for the switch by ApplyLayout
    list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 44)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)
    list.content = CreateFrame("Frame", nil, list)
    list.content:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4)
    list.content:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -4, 4)
    panel.list = list

    CreateHeader(list.content, "name", "Craft")
    for _, col in ipairs(COLUMNS) do CreateHeader(list.content, col.key, col.title, col) end

    -- Sell / Disenchant switch (Enchanters), above the column headers, with the comparison beside it
    local bar = CreateFrame("Frame", nil, panel)
    bar:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", 0, 0)
    bar:SetHeight(BAR_HEIGHT)
    bar:Hide()
    panel.bar = bar
    local function ViewButton(text, value, tip)
        local button = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
        button:SetSize(90, 20)
        button:SetText(text)
        button:SetScript("OnClick", function()
            ns.settings.profitView = value
            SetStatus("")
            AH.Refresh()
        end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(tip, 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return button
    end
    panel.sellButton = ViewButton("Sell", "sell", "Crafts ranked by selling the item.")
    panel.sellButton:SetPoint("LEFT", bar, "LEFT", 0, 0)
    panel.deButton = ViewButton("Disenchant", "de",
        "Crafts ranked by disenchanting the item and selling the mats, next to buying gear to disenchant.")
    panel.deButton:SetPoint("LEFT", panel.sellButton, "RIGHT", 4, 0)
    panel.banner = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.banner:SetPoint("LEFT", panel.deButton, "RIGHT", 12, 0)
    panel.banner:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    panel.banner:SetJustifyH("LEFT")
    panel.banner:SetWordWrap(false)

    panel.empty = list:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("CENTER")
    panel.empty:SetWidth(420)

    panel.more = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    panel.more:SetPoint("TOPRIGHT", list, "BOTTOMRIGHT", -4, -2)

    -- footer
    local countLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    countLabel:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 6, 12)
    countLabel:SetText("Crafts of each:")

    local count = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    count:SetSize(36, 20)
    count:SetPoint("LEFT", countLabel, "RIGHT", 10, 0)
    count:SetAutoFocus(false)
    count:SetNumeric(true)
    count:SetMaxLetters(3)
    count:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    count:SetScript("OnEditFocusLost", function(self)
        local n = math.max(1, tonumber(self:GetText()) or 1)
        ns.settings.crafts = n
        self:SetText(tostring(n))
        UpdateFooter()
    end)
    count:SetScript("OnTextChanged", function(self, userInput)
        local n = tonumber(self:GetText())
        if userInput and n then
            ns.settings.crafts = math.max(1, n)
            UpdateFooter()
        end
    end)
    panel.count = count

    panel.create = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    panel.create:SetSize(180, 22)
    panel.create:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 10)
    panel.create:SetText(AH.CanMakeLists() and "Create Shopping List" or "List Reagents in Chat")
    panel.create:SetScript("OnClick", function() OnCreateClicked(1) end)

    local refresh = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    refresh:SetSize(90, 22)
    refresh:SetPoint("RIGHT", panel.create, "LEFT", -6, 0)
    refresh:SetText("Refresh")
    refresh:SetScript("OnClick", function()
        ns.Engine:Invalidate()
        SetStatus("")
        AH.Refresh()
    end)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", count, "TOPRIGHT", 16, 6)
    panel.summary:SetPoint("RIGHT", refresh, "LEFT", -10, 0)
    panel.summary:SetJustifyH("LEFT")

    panel.status = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    panel.status:SetPoint("TOPLEFT", panel.summary, "BOTTOMLEFT", 0, -3)
    panel.status:SetPoint("RIGHT", refresh, "LEFT", -10, 0)
    panel.status:SetJustifyH("LEFT")

    panel:SetScript("OnShow", function()
        count:SetText(tostring(ns.settings.crafts))
        AH.Refresh()
    end)
end

function AH.TryCreateTab()
    if panel or not AuctionHouseFrame or not ns.IsReady() then return end
    local lib = TabLib()
    if not lib or lib:DoesIDExist(TAB_ID) then return end
    BuildPanel()
    local ok, err = pcall(lib.CreateTab, lib, TAB_ID, panel, "Profit", "ProfitCraft - Most Profitable Crafts")
    if not ok and ns.debug then ns.Print("couldn't add the AH tab:", err) end
    AH.tabCreated = ok
end

-- Called when the "Rank glows by" setting changes: the tab follows it again.
function AH.ResetSort()
    sortKey, sortAscending = nil, nil
    offset = 0
end

---------------------------------------------------------------------------
-- Browse results: highlight learnable, profitable recipe items
---------------------------------------------------------------------------
local browseRanks, browseDirty, browseHooked = {}, true, false

local function BrowseBox()
    local frame = AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
    return frame and frame.ItemList and frame.ItemList.ScrollBox
end

local function RowItemID(row)
    local data
    if row.GetElementData then
        local ok, d = pcall(row.GetElementData, row)
        if ok then data = d end
    end
    if type(data) ~= "table" then data = row.rowData end
    local key = type(data) == "table" and data.itemKey
    return key and key.itemID or nil
end

local function RecomputeBrowse()
    browseDirty = false
    wipe(browseRanks)
    if not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then return end
    local ranks = ns.RecipeItems.ProfessionRanks()
    local candidates, seen = {}, {}
    for _, result in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
        local itemID = result.itemKey and result.itemKey.itemID
        if itemID and not seen[itemID] then
            seen[itemID] = true
            local rid = ns.RecipeItems.Lookup(itemID)
            if rid and ns.RecipeItems.LearnStatus(itemID, rid, ranks) == "learnable" then
                local res = ns.Engine:Evaluate(rid)
                if ns.Engine.Qualifies(res) then candidates[#candidates + 1] = { item = itemID, res = res } end
            end
        end
    end
    table.sort(candidates, function(a, b) return ns.Engine.Compare(a.res, b.res) end)
    for i = 1, math.min(ns.Display.MAX_RANK, #candidates) do browseRanks[candidates[i].item] = i end
end

function AH.BrowseRank(itemID)
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return nil end
    return browseRanks[itemID]
end

function AH.PaintBrowse()
    local box = BrowseBox()
    if not box or not box:IsVisible() or not ns.IsReady() then return end
    if browseDirty then RecomputeBrowse() end
    box:ForEachFrame(function(row)
        local itemID = RowItemID(row)
        ns.Display.SetGlow(row, itemID and browseRanks[itemID] or nil)
    end)
end

local function BrowseChanged()
    browseDirty = true
    C_Timer.After(0, AH.PaintBrowse)
    -- item tooltips (skill requirements) may still be loading; look again shortly
    ns.Debounce("browse-late", 1, function()
        browseDirty = true
        AH.PaintBrowse()
    end)
end

function AH.TryHookBrowse()
    if browseHooked then return end
    local box = BrowseBox()
    if not box or type(box.Update) ~= "function" then return end
    browseHooked = true
    AH.browseHooked = true
    hooksecurefunc(box, "Update", AH.PaintBrowse)
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
ns.On("AUCTION_HOUSE_SHOW", function()
    C_Timer.After(0, function()
        AH.TryCreateTab()
        AH.TryHookBrowse()
        BrowseChanged()
    end)
end)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", BrowseChanged)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", BrowseChanged)
ns.OnDataChanged(function()
    browseDirty = true
    AH.PaintBrowse()
    AH.Refresh()
end)
