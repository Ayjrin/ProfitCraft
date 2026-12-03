-- ProfitCraft: glows + tooltips on the profession window's recipe list. Enchanters also get a purple glow
-- on their one best craft to disenchant (unless it's already gold/silver/bronze: then its hover says so).
local _, ns = ...

local Professions = { hooked = false }
ns.Professions = Professions

local ROW_ATLAS = "Professions_Recipe_Hover" -- the list's own hover highlight, if this client has it
local rowHooked = setmetatable({}, { __mode = "k" })
local hookedBox, frameHooked

local function ScrollBox()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    return page and page.RecipeList and page.RecipeList.ScrollBox
end

local function RowRecipeInfo(row)
    if not row.GetElementData then return nil end
    local ok, node = pcall(row.GetElementData, row)
    if not ok or type(node) ~= "table" then return nil end
    local data = (node.GetData and node:GetData()) or node.data or node
    return type(data) == "table" and data.recipeInfo or nil
end

local function CurrentRanking()
    if ns.Data.IsForeign() then return nil end
    local profID = ns.Data.CurrentProfession()
    return profID and ns.Engine:ProfessionRanking(profID) or nil
end

-- 1 when `rid` is the best craft to disenchant here, else nil (only the best one is shown in this window).
local function BestDE(ranking, rid)
    return ranking and rid and ranking.deRanks[rid] == 1 and 1 or nil
end

-- Our definition of a row's recipe; reads it straight from the game if the scan hasn't caught it yet.
local function EnsureRecipe(info)
    if ns.db.recipes[info.recipeID] then return true end
    local def = ns.Data.ReadSchematic(info.recipeID)
    if not (def and def.out) then return false end
    def.name = info.name or def.name
    def.prof = ns.Data.CurrentProfession()
    ns.db.recipes[info.recipeID] = def
    ns.Data.MarkIndexDirty()
    return true
end

local function ShowTooltip(row)
    local info = RowRecipeInfo(row)
    if not info or not info.recipeID or not ns.IsReady() or not EnsureRecipe(info) then return end
    local ok, ranking = ns.Safe("profession glows", CurrentRanking)
    if not ok then ranking = nil end
    ns.Display.ShowForRow(row, info.name, info.recipeID, {
        rank = ranking and ranking.ranks[info.recipeID],
        relaxed = ranking and ranking.relaxed,
        step = ranking and ranking.steps[info.recipeID],
        deRank = BestDE(ranking, info.recipeID),
        notLearned = info.learned == false,
    })
end

local function OnEnter(row) ns.Safe("profession tooltip", ShowTooltip, row) end

---------------------------------------------------------------------------
-- Item tooltips inside the profession window's recipe details: the product gets the full breakdown,
-- each reagent gets every way to get it (craft / AH / vendor) and which is cheaper.
---------------------------------------------------------------------------
local function InsideProfessions(frame)
    for _ = 1, 30 do
        if not frame then return false end
        if frame == ProfessionsFrame then return true end
        frame = frame.GetParent and frame:GetParent() or nil
    end
    return false
end

local function SchematicForm()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    return page and page.SchematicForm
end

local function SelectedRecipeInfo()
    local form = SchematicForm()
    if not form then return nil end
    if form.GetRecipeInfo then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and type(info) == "table" and info.recipeID then return info end
    end
    local info = form.currentRecipeInfo
    return type(info) == "table" and info.recipeID and info or nil
end

local function SelectedRecipeID()
    local info = SelectedRecipeInfo()
    return info and info.recipeID
end

-- Called for every item tooltip (RecipeItems.lua's hook). Returns true when it added a section.
function Professions.ItemTooltip(tt, itemID)
    if tt ~= GameTooltip or not ns.IsReady() or not (ProfessionsFrame and ProfessionsFrame:IsShown()) then return false end
    local owner = tt.GetOwner and tt:GetOwner()
    if not owner or rowHooked[owner] or not InsideProfessions(owner) then return false end -- list rows add their own
    local rid = SelectedRecipeID()
    local r = rid and ns.db.recipes[rid]
    if not r then return false end
    if r.out == itemID then
        local ok, ranking = ns.Safe("profession glows", CurrentRanking)
        if not ok then ranking = nil end
        ns.Display.AddRecipeLines(tt, rid, {
            rank = ranking and ranking.ranks[rid],
            relaxed = ranking and ranking.relaxed,
            step = ranking and ranking.steps[rid],
            deRank = BestDE(ranking, rid),
        })
        return true
    end
    for _, reagent in ipairs(r.reagents or {}) do
        if reagent.item == itemID then
            ns.Display.AddReagentLines(tt, itemID, reagent.qty)
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- "Shop cheapest" button under the reagents: shops for the selected recipe's reagents the cheapest way
-- (Linen Cloth instead of Bolts when you craft the Bolts for less), less what you have, for as many as
-- the count box says. Hover it for the breakdown. Auctionator's own Search button still searches the
-- reagents as the recipe lists them.
---------------------------------------------------------------------------
local shopButton, formHooked

-- Under the reagents (below Auctionator's cost line and Search button when they're there), well away from
-- the Create / Create All row at the bottom.
local function PlaceShopButton(page, form)
    shopButton:ClearAllPoints()
    local auctionator = _G.AuctionatorCraftingInfoProfessionsFrame
    if auctionator and auctionator.IsShown and auctionator:IsShown() and auctionator:GetParent() == form then
        shopButton:SetPoint("TOPLEFT", auctionator, "BOTTOMLEFT", 0, -6)
        return
    end
    local below = form.Reagents
    if below and below.IsShown and below:IsShown() then
        local optional = form.OptionalReagents
        if optional and optional.IsShown and optional:IsShown() and optional.GetBottom and below.GetBottom
            and (optional:GetBottom() or 0) < (below:GetBottom() or 0) then
            below = optional
        end
        shopButton:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -8)
    elseif page.CreateAllButton then
        shopButton:SetPoint("BOTTOMRIGHT", page.CreateAllButton, "TOPRIGHT", 0, 6) -- above it, never beside
    else
        shopButton:SetPoint("TOPRIGHT", form, "TOPRIGHT", -12, -12)
    end
end

local function CraftCount()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local box = page and page.CreateMultipleInputBox
    if box and box.GetValue then
        local ok, n = pcall(box.GetValue, box)
        n = ok and tonumber(n)
        if n and n >= 1 then return math.floor(n) end
    end
    return 1
end

-- The selected recipe, when ProfitCraft can shop for it, or nil.
local function ShopRecipe()
    if not ns.IsReady() or ns.Data.IsForeign() then return nil end
    local info = SelectedRecipeInfo()
    if not info or not EnsureRecipe(info) then return nil end
    local r = ns.db.recipes[info.recipeID]
    return r and r.reagents and #r.reagents > 0 and info.recipeID or nil
end

local function OnShopClick(attempt)
    local rid = ShopRecipe()
    local res = rid and ns.Engine:Evaluate(rid)
    if not res then
        ns.Print("Nothing to shop for: ProfitCraft can't price this recipe yet.")
        return
    end
    local message, retry = ns.AuctionHouse.Shop({ res.plan }, CraftCount(), attempt, true)
    if retry then
        C_Timer.After(0.5, function() ns.Safe("shop button", OnShopClick, (attempt or 1) + 1) end)
        return
    end
    ns.Print(message)
end

local function OnShopEnter(self)
    local rid = ShopRecipe()
    if not rid then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    ns.Display.AddShoppingLines(GameTooltip, rid, CraftCount())
    GameTooltip:Show()
end

function Professions.UpdateShopButton()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form = page and page.SchematicForm
    if not form then return end
    if not shopButton then
        shopButton = CreateFrame("Button", "ProfitCraftShopButton", form, "UIPanelButtonTemplate")
        if shopButton.SetFrameLevel and form.GetFrameLevel then shopButton:SetFrameLevel(form:GetFrameLevel() + 20) end
        shopButton:SetSize(110, 22)
        shopButton:SetText("Shop cheapest")
        shopButton:SetScript("OnClick", function() ns.Safe("shop button", OnShopClick, 1) end)
        shopButton:SetScript("OnEnter", function(self) ns.Safe("shop button", OnShopEnter, self) end)
        shopButton:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    if not formHooked and type(form.Init) == "function" then
        formHooked = true
        hooksecurefunc(form, "Init", function() ns.Safe("shop button", Professions.UpdateShopButton) end)
    end
    local show = ShopRecipe() ~= nil
    if show then PlaceShopButton(page, form) end
    shopButton:SetShown(show)
end

local function OnLeave(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function HookRow(row)
    if rowHooked[row] then return end
    rowHooked[row] = true
    row:HookScript("OnEnter", OnEnter)
    row:HookScript("OnLeave", OnLeave)
end

function Professions.Paint()
    local box = ScrollBox()
    if not box or not box:IsVisible() or not ns.IsReady() then return end
    -- Hover first: tooltips keep working even if the ranking below fails.
    box:ForEachFrame(HookRow)
    ns.Safe("shop button", Professions.UpdateShopButton)
    local ok, ranking = ns.Safe("profession glows", CurrentRanking)
    if not ok then ranking = nil end
    local rows, glowing, badges = 0, 0, 0
    box:ForEachFrame(function(row)
        local info = RowRecipeInfo(row)
        local rid = info and info.recipeID
        local rank = rid and ranking and ranking.ranks[rid] or nil
        local deBest = BestDE(ranking, rid) ~= nil
        if info then rows = rows + 1 end
        if rank then glowing = glowing + 1 end
        if deBest then badges = badges + 1 end
        -- gold/silver/bronze for selling; purple for the best craft to disenchant when it isn't one of those
        ns.Display.SetGlow(row, rank, ROW_ATLAS, deBest)
    end)
    ns.db.diag.professions = {
        prof = ns.Data.CurrentProfession(), foreign = ns.Data.IsForeign(), rows = rows, glowing = glowing, badges = badges,
        known = ranking and ranking.known, profitable = ranking and #ranking.list, relaxed = ranking and ranking.relaxed,
    }
end

function Professions.TryHook()
    local box = ScrollBox()
    if not box or box == hookedBox or type(box.Update) ~= "function" then return end
    hookedBox = box
    Professions.hooked = true
    hooksecurefunc(box, "Update", Professions.Paint)
    if not frameHooked then
        frameHooked = true
        ProfessionsFrame:HookScript("OnShow", function()
            ns.Data.ScheduleScan()
            C_Timer.After(0, Professions.Paint)
        end)
    end
    Professions.Paint()
end

local function HookAndPaint()
    Professions.TryHook()
    Professions.Paint()
end

ns.OnDataChanged(Professions.Paint)
ns.On("ADDON_LOADED", Professions.TryHook)
ns.On("PLAYER_LOGIN", Professions.TryHook)
ns.On("TRADE_SKILL_SHOW", function() C_Timer.After(0, HookAndPaint) end)
ns.On("TRADE_SKILL_LIST_UPDATE", function() ns.Debounce("professions-paint", 0.1, HookAndPaint) end)
