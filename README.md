# ProfitCraft

A World of Warcraft: Forever addon that tells you what's most profitable to craft, using auction house
prices from ForeverForge Auction or Auctionator and your own profession data. Profit is figured through multi-step chains
(ore → bars → final item), and it recommends only crafts you can actually make. It stays out of the way:
no new windows, just glows and tooltips on the game's existing menus, plus one AH tab.

- **Gold glow** = best, **silver** = 2nd, **bronze** = 3rd (for selling).
- **Purple glow** (Enchanters) = the best thing you can make to disenchant.
- Hover anything highlighted (and most things that aren't) for the full buy/craft/sell breakdown.

## Install

Needs a price addon: **ForeverForge Auction** (scans the AH by itself when you open it) and/or
**[Auctionator](https://www.curseforge.com/wow/addons/auctionator)**. Either one is enough; the recommended
setup is both (see [Setup](#setup) and [Which price addons?](#which-price-addons) below).
**What's Training?** (by Sveng) is optional: with it, its Professions tab gets glows too.

The addon goes in WoW Forever's AddOns folder, in a folder named exactly `ProfitCraft`:

- macOS: `/Applications/World of Warcraft/_forever_/Interface/AddOns/`
- Windows: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\` (or wherever WoW is installed)

**With git** (easiest to update):

```
cd "/Applications/World of Warcraft/_forever_/Interface/AddOns"
git clone https://github.com/Ayjrin/ProfitCraft.git
```

Update later with `git pull` inside the `ProfitCraft` folder, then `/reload` in game.

**Without git**: on GitHub, **Code → Download ZIP**, unzip it into the AddOns folder and rename the folder from
`ProfitCraft-main` to `ProfitCraft`. The game won't load it under any other name.

## Setup

Do this once per character. Nothing needs configuring inside ProfitCraft; its settings
(Esc → Options → AddOns → ProfitCraft) only change how picky the glows are.

1. **Install the addons** into the AddOns folder (above): `ProfitCraft`, **ForeverForge Auction**, and
   **Auctionator** (recommended, for its shopping lists and Search button). On the character select screen,
   click **AddOns** and make sure all of them are ticked.
2. **Let ForeverForge Auction do the scanning.** In its settings (Settings » Auction) keep
   **"Scan the auction house when you open it"** on. In Auctionator, **don't press its scan button**: Blizzard
   allows one full scan every 15 minutes per account, and Auctionator doesn't scan unless you press it.
3. **Open the AH once** and wait a few seconds for ForeverForge's scan to finish (if it doesn't start, press
   its **SCAN AH** button or type `/ffah scan`). That's where every price comes from. (No ForeverForge? Press
   Auctionator's scan button instead.)
4. **Open each profession window once.** That's how ProfitCraft learns your recipes, including the
   unlearned ones, which trainer and recipe recommendations need.
5. **Open a trade goods vendor once.** Vendor prices (thread, vials, flux) are recorded automatically.
   Until then those reagents fall back to AH prices, or show "no price".
6. **Check it:** type `/craftprofit status`. It should say `Prices: ForeverForge Auction + Auctionator` (or
   one of them) and list your professions. Then open a profession window: your best crafts glow.

Re-open the AH now and then so prices stay fresh; tooltips warn when a price is 2+ days old.

**Where things show up:** glows and hover breakdowns in the profession window, at the trainer and on recipe
items; the **Shop cheapest** button under the reagents of the selected recipe (below Auctionator's cost line
when Auctionator is on); and a **Profit** tab at the bottom of the AH window.

## What it does, window by window

| Where | What you get |
|---|---|
| **Profession window** | Gold/silver/bronze on your best known recipes in that profession. Hover any recipe for profit, return %, sale price, AH cut, reagent cost broken down by buy vs. craft, and a "don't sell below" price. Intermediate recipes say when they're a step in your best craft. A **Shop cheapest** button under the reagents shops for the selected recipe's reagents the cheapest way (below). |
| **Profession trainer** | Gold/silver/bronze on what to train first (recipes you can learn now). Tooltip adds training cost and how many crafts it takes to pay that back. |
| **What's Training → Professions tab** (the side tab What's Training adds to the profession window) | Gold/silver/bronze on the recipes in its **Available now** section: what to go train or buy first, from any source (trainer, vendor, drop, quest). Follows its search and filters. Hover adds the breakdown, the training cost (or the recipe item's AH price) and the payback. Needs What's Training; does nothing without it. |
| **Recipe items** (patterns, plans, formulas, anywhere: bags, AH, vendors, chat links) | What it teaches, profit per craft, what the recipe item itself sells for, and a verdict: learn it, sell it, already known, not your profession, or needs more skill. |
| **AH browse results** (e.g. the Recipes category) | Gold/silver/bronze on the best recipe items you can learn right now (your skill meets the item's "Requires X (N)" line and you don't know it yet). |
| **AH → Profit tab** | Every profitable craft you know, with sortable columns: Craft, Profession, Reagent cost, Sells for, AH cut, Profit, Return. Tick crafts, set "Crafts of each", press **Create Shopping List** to get an Auctionator shopping list of the reagents (without Auctionator: **List Reagents in Chat**). Enchanters get a **Sell / Disenchant** switch (below). |

### Disenchanting (Enchanters only)

If you have Enchanting, every craft that makes a green, blue or purple armor or weapon is also valued
**disenchanted**: what its dust, essences and shards would sell for on the AH, on average. Without Enchanting
none of this appears anywhere.

Selling stays exactly as it was: **gold/silver/bronze glows, "Profit per craft" and the Sell view are always
about selling the item.** Disenchanting is ranked on its own:

- **Profession window**: a **purple glow** on the one best craft to disenchant in that profession (same order
  and thresholds as the gold/silver/bronze glows: return or profit, minimum return, minimum profit). Its hover
  says "Best to disenchant", what it costs, the profit and how. If that craft is already gold, silver or bronze
  for selling, it keeps that glow and its hover adds "Also the best thing you can make to disenchant".
- **Tooltip**: "Profit per craft" (selling), then "Profit per craft, disenchanted" with the mats (chance, count,
  value of each) and, with ForeverForge Auction, how buying gear in the same band to disenchant compares.
  "Don't sell below" rises to the mats' value, since below that disenchanting pays more.
- **AH → Profit tab → Disenchant**: only crafts that can be disenchanted, ranked by profit disenchanted. Columns:
  Reagent cost, Disenchanted (mats after the AH cut), **Buy & DE**, Profit, Return. A line above the list puts
  your best craft-to-disenchant return next to ForeverForge's best buy-to-disenchant return and says which pays
  more. Shopping lists work the same as in the Sell view.
- **Make it or buy it?** Sometimes the finished item is cheaper on the AH than making it. The tooltip shows
  "Make it vs buy it on the AH" side by side, the disenchant note and its "How" switch to buying when that's
  cheaper, and the Disenchant view's **Item on AH** column turns orange ("buy 30c").
- `/craftprofit de`: your top 5 crafts to disenchant, each against buying in its band, and ForeverForge's best buy.
- **Skill doesn't matter**: in WoW Forever any Enchanter can disenchant any item, whatever its level.
- **Never disenchantable**: wands you craft (the Enchanters' Magic and Mystic Wands can't be disenchanted, and
  they're the only wands anyone can craft), shirts, tabards, and the few gear items the game flags. They get no
  disenchant value and never glow purple.
- **Blue items under item level 21** are new in Forever and nobody has published what they give yet, so they show
  "not known yet" and get no disenchant value.
- `/craftprofit why` lists the best crafts to disenchant per profession. `/craftprofit status` says whether
  disenchant values are on and whether ForeverForge Auction was found.

#### With ForeverForge Auction (optional)

When ForeverForge Auction is installed, ProfitCraft reads its numbers so crafting and buying to disenchant are
judged on the same yardstick:

- **Disenchant value**: ForeverForge's own (your disenchant odds once it has learned them, the Arcane Salvager
  bonus if you ticked it on its Disenchant tab, mats priced after the cut from your scans of the last 2 days).
  Where it has no value (a mat with no recent price), ProfitCraft's own tables are used.
- **Buy & DE**: ForeverForge's deals: green gear in your last scan under its band's value less your minimum
  profit (both set on its Disenchant tab). Return = deal profit ÷ buy price. Matched to a craft by band (item
  level range, armor and weapons apart). It only buys greens, so blues and purples show "-".
- Read-only: ProfitCraft only calls ForeverForge's functions and never changes anything of it. If one of them
  fails, the comparison is left out and the error is recorded (`/craftprofit errors`).

### Getting the reagents: craft or buy?

- **Recipe tooltips** list each reagent the cheapest way, and when there's a choice a gray line says why: "craft
  them: 20c each vs 50c to buy, saves 90c" or "buy them: crafting costs 60c each". Reagents you already have show
  "(have 9)", green when it's enough.
- **Recipe details in the profession window**: hover the product for the full breakdown, or a reagent for every
  way to get it (craft from what, AH, vendor), cheapest first, how much it saves, and what you have against what
  the recipe uses. Only your own recipes count as "craft": a Tailor who knows Bolt of Woolen Cloth gets that option.
- **Shop cheapest** (under the reagents in the profession window): hover it for the breakdown of the selected
  recipe (Bolts or Linen Cloth, and why) and exactly what it will buy, for as many crafts as the count box says.
  Intermediates already in your bags are used first (9 Bolts in your bags: no Linen Cloth for those). Click:
  with the AH open it searches for them in Auctionator's Shopping tab, like Auctionator's own Search button
  but the cheapest way; with the AH closed it makes the "ProfitCraft" shopping list for later; without
  Auctionator it lists them in chat. Auctionator's Search button is still there and searches the reagents exactly
  as the recipe lists them.

### The shopping list

- Contains the **reagents** for the ticked crafts × "Crafts of each".
- Reagents you can craft more cheaply than you can buy them are broken down, so you buy Linen Cloth, not Bolts.
- Anything already in your bags or bank is subtracted, intermediates too (Bolts you have aren't re-bought as Linen).
- Vendor items aren't added; the tab tells you what to buy from a vendor instead.
- Named "ProfitCraft" (replaced each time). After creating it, the addon switches to Auctionator's Shopping tab.
- Without Auctionator the same list is printed in chat as item links (see [Which price addons?](#which-price-addons)).

## Which price addons?

ProfitCraft reads **ForeverForge Auction**'s price book and **Auctionator**'s prices and, per item, uses
whichever saw it more recently. ForeverForge already takes Auctionator's price when that's newer, so with both
installed one scan from either one is enough. TradeSkillMaster isn't used.

**Recommended:** keep both. Let ForeverForge Auction do the scanning (it does it by itself) and keep
Auctionator for its shopping lists and the profession window's Search button. Auctionator doesn't scan unless
you press its scan button, so it costs nothing; just don't press it.

Blizzard's rules that matter here:
- **One full scan per 15 minutes per Blizzard account**, shared by every addon and character. Only the addon that
  starts it gets the results. ForeverForge Auction runs one by itself when you open the AH and it's due
  (Settings » Auction » "Scan the auction house when you open it"), so there's nothing to click. Pressing
  Auctionator's scan button too won't get a scan until the 15 minutes are up.
- **Searches are rate-limited by the server**, shared by all addons. Several addons searching at once slow each
  other down.
- **Every purchase, post and cancel needs your own click or key press.** No addon can buy or post by itself.

**Without Auctionator:** sell with ForeverForge Auction's **Posting** tab (SCAN BAGS, then POST NEXT, one per
click or bound key) and manage listings in **My auctions** (CANCEL NEXT UNDERCUT). ProfitCraft carries its own
copy of LibAHTab, so the Profit tab stays. Its button becomes **List Reagents in Chat**: the reagents to buy are
printed as item links; Shift+click one to search for it in ForeverForge's Browse.

## The math

All prices are the **last-scanned lowest price** per item, ForeverForge Auction's or Auctionator's, whichever is newer.

```
Sells for      = AH price of the product × number the recipe makes
AH cut         = Sells for × 5%                 (what the auction house keeps when it sells)
Reagent cost   = sum of each reagent at its cheapest source (see below)
Profit         = Sells for − AH cut − Reagent cost
Return %       = Profit ÷ Reagent cost
Don't sell below = Reagent cost ÷ (number made × 95%)   per item, rounded up
```

**Cheapest source per reagent**: the lowest of
1. buying it on the AH,
2. buying it from a vendor (recorded when you've opened that merchant),
3. crafting it with a recipe you know, valued the same way, recursively, up to 4 steps deep.
   Cycles (e.g. lesser ↔ greater essences) are detected and skipped.

The AH **deposit** is ignored: you get it back when the item sells and lose it only if the auction expires.

**Disenchanted** (Enchanters, green/blue/purple armor and weapons):

```
Mats value     = sum over the item's mats of  chance × average count × AH price   (× number made)
AH cut         = Mats value × 5%
Profit         = Mats value − AH cut − Reagent cost
Return         = Profit ÷ Reagent cost
```

With ForeverForge Auction, Mats value − AH cut is its after-cut value instead. Buying to disenchant:

```
Buy & DE return = (band's value after the cut − buy price) ÷ buy price      (ForeverForge's best deal in the band)
```

By item level:

- **Green armor**: 75% dust, 20% essence, 5% shard (ilvl 5–15: 80/20, no shard; 21–25: 75/15/10).
  **Green weapons** swap the dust and essence chances (mostly essences).
- **Blue**: always one shard (item level 21+). **Purple** (item level 40+): 2–4 shards, or Nexus Crystals from 56.

Where this comes from:

- **What can be disenchanted, and the skill needed**: the game's own `ItemDisenchantLoot` table for WoW Forever,
  live build 1.60.1.70959, read from [wago.tools](https://wago.tools/db2/ItemDisenchantLoot?build=1.60.1.70959).
  Armor and weapons only; green and blue from item level 5, purple from 40, up to 99. The skill column is 0 on
  every row, which matches the Forever guides: Enchanting 1 disenchants anything.
- **What each bracket gives**: that lives on the server, not in the game files. These are the Classic tables, and
  Wowhead's WoW Forever loot counts match them for greens (e.g. Heavy Linen Gloves 78% Strange Dust / 22% Lesser
  Magic Essence; Hillman's Shoulders 77% Soul Dust / 19% Greater Astral Essence / 5% Large Glimmering Shard).

### Profit vs. return: worked example

| | Reagents | Sells for | AH cut | Profit | Return |
|---|---|---|---|---|---|
| A | 10g | 11g | −55s | **45s** | 4.5% |
| B | 2s | 4s | −20c | **1s 80c** | 90% |

- A makes more per craft, but one 5% undercut (someone listing at 10g 45s) turns it into a loss.
- B needs 25 sales to match one A sale, but risks 50s instead of 10g and survives undercuts.
- **Limited gold → rank by return. Limited buyers → rank by profit.**
- The real limit is usually how many will sell. That's the one thing we can't see: the auction house
  shows what's listed, not what sold. You bring that knowledge by what you tick in the
  Profit tab.

### Which crafts glow

A craft has to clear **both** thresholds, then the top 3 by the chosen ranking glow:

- **Minimum return** (default 15%): filters thin-margin traps like A.
- **Minimum profit per craft** (default 1 silver): filters tiny wins like "buy for 1c, sell for 3c" (200%).
  It's 1s rather than 5s because early-level crafts rarely clear 5s, and nothing would glow.

Crafts below the thresholds still appear in the Profit tab (with the return % in orange) and still show
full tooltips. They just don't glow.

**Low-skill fallback**: when *nothing* in a list clears the minimum profit (normal early on, when every
craft is worth copper), the best crafts that still clear the minimum return glow anyway, and their tooltip
says so. The minimum return is never relaxed: thin margins don't glow.

## Settings

Game Menu → Options → AddOns → **ProfitCraft** (or `/craftprofit options`). Account-wide.

| Setting | Default | What it does |
|---|---|---|
| Rank glows by | **Return %** | Return % or Profit per craft. Also the Profit tab's default sort. |
| Minimum return | 15% | A craft needs at least this return to glow. |
| Minimum profit per craft | 1 silver | A craft needs at least this profit to glow. 0 turns it off. |
| Auction house cut | 5% | Change it if Forever's AH keeps a different share. |

"Reset to defaults" is on the same page.

## Slash commands

| Command | Does |
|---|---|
| `/craftprofit` (or `/cprofit`) | Top 5 crafts across your professions, ranked by your setting |
| `/craftprofit options` | Opens the settings page |
| `/craftprofit status` | What it has learned: which price addons were found, recipes seen, professions scanned, which windows hooked (including What's Training) |
| `/craftprofit why` | Per profession: how many known crafts make items, have prices, make money, clear the return bar, clear both, and the top 3. Says in plain words why nothing glows when nothing does. |
| `/craftprofit errors` | Errors ProfitCraft has hit (kept across reloads). `/craftprofit errors clear` forgets them. |
| `/craftprofit reset` | Forget this character's known recipes (then reopen profession windows) |
| `/craftprofit debug` | Print every error to chat as it happens (normally each kind is announced once per session) |

## Troubleshooting

Nothing glows, or hovering shows no ProfitCraft section:

1. `/craftprofit why` with the profession window open. It tells you whether it's missing prices, nothing
   being profitable, the glow bar, or a window it couldn't hook.
2. `/craftprofit errors`. Errors are never swallowed silently: the first of each kind is announced in chat.
3. Errors and the last thing each window did are also written to the saved-variables file on `/reload` or
   logout (`ProfitCraftDB.errors`, `ProfitCraftDB.diag`), so they can be read outside the game.

## How it's built

| File | Job |
|---|---|
| `ProfitCraft.toc` | Interface 16001 (WoW Forever), load order, saved variables |
| `Libs/` | LibStub (public domain) and LibAHTab (MIT, by plusmouse), so the Profit tab works without Auctionator |
| `Core.lua` | Namespace, events, settings defaults, prices (newest of ForeverForge Auction and Auctionator), money/percent formatting |
| `Data.lua` | Reads recipes from the open profession window (`C_TradeSkillUI`), records vendor prices |
| `ForeverForge.lua` | Optional, read-only bridge to ForeverForge Auction: its prices, disenchant values and buy-to-disenchant deals |
| `Disenchant.lua` | Disenchanting tables, your Enchanting skill, what an item's mats sell for |
| `Engine.lua` | Cost/profit/return math, multi-step chains, ranking and glow thresholds |
| `Display.lua` | The pulsing glow and the shared tooltip breakdown |
| `Professions.lua` | Hooks the profession window's recipe list, reagent tooltips and the Shop cheapest button |
| `Trainer.lua` | Hooks the trainer list, maps trainer services to recipes |
| `WhatsTraining.lua` | Hooks What's Training's recipe list (its Professions tab) |
| `RecipeItems.lua` | Recipe-item → recipe lookup, skill requirement parsing, item tooltips |
| `AuctionHouse.lua` | Profit tab, shopping list, AH browse highlights |
| `Options.lua` | Options → AddOns page |
| `Slash.lua` | `/craftprofit` |
| `Tests/harness.lua` | Offline tests (not loaded by the game) |

**Saved data** (`WTF/Account/<account>/SavedVariables/ProfitCraft.lua` and per character):
- `ProfitCraftDB.recipes`: recipe definitions seen in any profession window (account-wide; they're static)
- `ProfitCraftDB.vendor`: vendor price per item
- `ProfitCraftDB.settings`: the options above
- `ProfitCraftDB.errors` / `.diag`: the last 10 errors and what each window last painted, for troubleshooting
- `ProfitCraftCharDB.known` / `.profs`: per character, which recipes you know and your skill levels

### What we learned about the WoW Forever client

- Interface `16001`, addon load type `camelot`, build 1.60.1, product code `wowf`.
- It's a modern client: the professions window is the Dragonflight-style `ProfessionsFrame`
  (`CraftingPage.RecipeList.ScrollBox`), the trainer is the modern `ClassTrainerFrame.ScrollBox`, and the AH
  is the modern `AuctionHouseFrame` / `C_AuctionHouse`.
- `C_TradeSkillUI.GetRecipeSchematic` works for unlearned recipes. The trainer exposes
  `GetTrainerServiceItemLink` and `C_TooltipInfo.GetTrainerService`, but no reagents, so reagents come
  from the profession window scan.
- `GetMerchantItemInfo` doesn't exist; vendor prices use `C_MerchantFrame.GetItemInfo`.
- Options pages are registered with `Settings.RegisterCanvasLayoutCategory`, like other addons on this client.
- The CurseForge app updates all the addons it manages in one go, so "it broke overnight" can be another
  addon's update, not a game patch. The game build is in `.build.info` in the World of Warcraft folder.
- Game tables for this client (DB2) are on [wago.tools](https://wago.tools) under the product `wowf`.

### What's Training

What's Training (by Sveng) has no public API, so ProfitCraft reads only its frames, defensively; an update
on its side can switch this feature off but not break the rest:
- `WhatsTrainingCraftingRecipeList` (its recipe page inside `ProfessionsFrame`), `.scrollBox` (a tree
  ScrollBox), `.Filter` (runs on every search, filter and data change), and
  `.categoryNodes[1]:GetData().items` (the filtered "Available now" entries).
- Recipe rows carry `row.data = { recipe = { spell, creates, cost, teach }, category, professionID, profession }`.
  `spell` is the recipe ID; category 1 is "Available now".
- Its row `OnEnter` owns the tooltip (`SetSpellByID`); ProfitCraft appends after it.

### Auctionator rules

Auctionator's source asks that it not be used as a reference for other code. ProfitCraft copies none of
it and only uses what Auctionator publishes for other addons:
- `Auctionator.API.v1`: `GetAuctionPriceByItemID`, `GetAuctionAgeByItemID`, `ConvertToSearchString`, `CreateShoppingList`.
- **LibAHTab** (`LibStub("LibAHTab-1-0")`), plusmouse's MIT-licensed tab library, to add the Profit tab without
  tainting the AH. ProfitCraft embeds its own copy (`Libs/LibAHTab`, with its license); LibStub keeps whichever
  copy is newest.

## Testing

Needs [LuaJIT](https://luajit.org) (`brew install luajit` on macOS). From the `ProfitCraft` folder:

```
luajit Tests/harness.lua .
```

The harness stubs the WoW API, loads every file in TOC order, and checks the math (including examples A and B
above), glows in each window, tooltips, the Profit tab and shopping list, and settings. It does **not** prove
the frame names and layout match the real client; that needs an in-game check. Syntax check alone:
`for f in *.lua; do luajit -b "$f" /dev/null; done`.

## Known limits / not yet verified in game

- The Profit tab's spacing inside the AH window is a best guess; may need nudging.
- Assumes you can buy at, and sell at, the last-scanned lowest price (no undercut, no market depth).
- Ignores the AH deposit, and the chance an item doesn't sell.
- Recipes with a random yield use the average.
- A profession you've never opened can't be used for multi-step crafts. Tooltips say so when it matters.
- Recipe items are matched to recipes by name ("Pattern: X" → "X"), then by product name.
- Disenchant drop rates are the Classic ones, confirmed by Forever loot counts for greens only. Blues and purples
  haven't been checked against Forever data. Blue items under item level 21 (new in Forever) aren't valued.
- The Forever-only **Arcane Salvager** (Enchanting 140) is only counted through ForeverForge Auction (tick it on
  its Disenchant tab). Without it, your real yields next to a Salvager are higher than shown.
- Disenchant mats are valued at the AH price only (3 lesser essences = 1 greater isn't used), and a mat with no
  price leaves the whole disenchant value as "missing prices", same as reagents.
- Items that can't be disenchanted despite being green gear (rare in Classic) aren't detected.

## Ideas for later

- Count the deposit (and its risk) using posting duration.
- A rough "competition" hint from how many are listed when you search an item.
- Shopping list for the finished products, to price-check them before crafting.

## Changelog

- **1.5.1**: Disenchanting gets one **purple glow** on the single best craft to disenchant instead of edge
  stripes on the top three. If that craft already glows gold/silver/bronze for selling, it keeps the medal and
  its hover says it's also the best thing you can make to disenchant. Crafted wands (the Enchanters' Magic and
  Mystic Wands), shirts and tabards are never counted as disenchantable. **Shop cheapest** moved under the
  reagents (it overlapped Create All). README: step-by-step setup.
- **1.5.0**: Selling and disenchanting are ranked apart again: glows and "Profit per craft" are always about
  selling. Enchanters get a purple edge stripe on their best crafts to disenchant,
  a Sell / Disenchant switch on the Profit tab, and `/craftprofit de`. With ForeverForge Auction, disenchant
  values come from it and each craft is compared with buying gear in the same band to disenchant.
  Prices also come from ForeverForge Auction's automatic scan (newest of it and Auctionator wins), so
  Auctionator is optional: without it, the Profit tab stays (embedded LibAHTab) and reagents list in chat.
  **Shop cheapest** button in the profession window: the cheapest-way reagents (Linen or Bolts), searched in
  Auctionator or put on the shopping list; intermediates in your bags are used before buying their reagents.
- **1.4.0**: Disenchant values for Enchanters: each green/blue/purple gear craft is valued sold and disenchanted,
  and profit (glows, Profit tab, `/craftprofit`) uses whichever pays more. Tooltip lists the mats and a sell-or-
  disenchant verdict; the Profit tab gets a Disenchant column. Nothing changes for characters without Enchanting.
  Brackets and skill (none needed) from Forever's live `ItemDisenchantLoot` table; drop rates checked against
  Wowhead's Forever loot counts.
- **1.3.0**: Gold/silver/bronze in What's Training's Professions tab, with training cost and payback on hover.
  Low-skill fallback when nothing clears the minimum profit. Errors are recorded and announced instead of
  swallowed; a failed ranking no longer takes hover tooltips down with it. Profession rows not caught by the
  scan are read on hover. `/craftprofit why`, `/craftprofit errors`.
- **1.2.0**: Return % everywhere, "Sells for" and "AH cut" shown separately, "Don't sell below" price,
  thin-margin warning, sortable Profit tab columns, glow thresholds, Options page (rank by return by default),
  this README, tests moved into `Tests/`.
- **1.1.0**: Coin icons, bronze 3rd place, AH Profit tab + Auctionator shopping lists, AH recipe highlights
  limited to what you can learn at your skill.
- **1.0.0**: Profession window and trainer glows, multi-step costing, recipe item tooltips, `/craftprofit`.
