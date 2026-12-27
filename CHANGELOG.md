# Changelog - Milkshakson - Julius Profession

## Unreleased
- **Save materials:** mark what you don't want to spend on levelling (e.g. Felcloth for Mooncloth) in the window's footer, with a right click on a material, with `/jp keep` or in Options. Recipes that would use it are left out, also when it would go into something you'd have to craft first; recipes with a cooldown still show. Hover the footer to see what was left out. An item is either saved or marked to sell, not both.

## 0.6.3
- **Top of a rank is not the top of the profession:** at 75/75, 150/150 or 225/225 Julius no longer says "Maxed!"; it tells you to visit a trainer of the profession to learn the next rank (the "don't open with this profession" box only shows at the real top, 300).

## 0.6.2
- **Fix: Lua error at some vendors:** when the game hides the vendor's name (secret value), Julius no longer compares it (it errored "attempt to compare a secret string value").

## 0.6.1
- **Fix: action bar errors ("too many AddOn errors").** To dock beside the profession window, Julius looked at the position of every frame on screen, the action bars included; that could taint the action buttons ("Julius tried to call a protected function" on an action button, then hundreds of cooldown errors in combat). It now skips the game's protected frames and never looks in combat.

## 0.6.0
- **Recipes with a cooldown** (Mooncloth and the like): never the only suggestion any more. Julius shows one craft of it ("x1 · cooldown") together with the best recipe without a cooldown; once made, it moves to "On cooldown" with the time left until you can make it again. The cooldown comes from the game (and is remembered once seen).
- **For your characters** (`/jp alts`, the chest button in the header, or Options): for each of your characters, what your OTHER characters can make for it: gear above what it wears in that slot (item level, its level, an armor or weapon kind it already uses) and the best potion, elixir or food of each kind for its level. Each line says whether the crafter has the materials, another character has them (send by mail), a vendor sells the rest (price), or what is missing; hover for who holds each material. Everything from the game: recipes seen when each character opened its profession, gear and bags (with bank) counted while you play each character.
- **Options in tabs:** the settings page is grouped in tabs (one subject per tab) instead of one long page; the open tab is kept when you change the language (shared MilkshaksonUI v16).

## 0.5.0
- **Sell at a vendor:** mark the profession materials you won't use any more (bag button in the header, `/jp sell`, or Options). At a vendor, "Sell marked" sells them when you click: 12 stacks per click, so everything stays in the vendor's Buyback tab. Each item shows how many of your recipes use it; marked items say so in their tooltip. Never sells by itself, never in combat.

## 0.4.5
- **Maxed profession:** a happy coin (original art) celebrates it, with "Don't open with this profession": the window stops opening with it, while item tooltips and favorite alerts keep working. Options > "Open again for every profession" undoes it.
- **New option "Open when a profession opens"** (on): off, the window only opens with /jp or the minimap addons menu; tooltips, alerts and trainer learning keep working.
- Recipe quantities always come from the game (read again every time the profession opens), so the game's changes to material counts show up the next time each character opens the profession.

## 0.4.4
- **Used in:** food buffs without a stat of their own are read too (spell damage, healing, critical strike, +% experience), and accented words match on every system.
- **Used in:** food and drink that only heal now show it too (`+1054 HP`, `+800 Mana`); numbers with a thousands separator ("1.054") are read right.

## 0.4.3
- **Used in:** each recipe also shows, short, what the item it makes gives (for example `+6 Sta +6 Spi` for a food, the stats of a piece of gear), read from the game in its language.

## 0.4.2
- **Game language:** recipes and professions Julius kept while the game was in another language now show their names in the current game language (taken from the game by ID; English or the old name when the game has none).
- **Used in:** a profession opened with the game in two languages (Tailoring / Alfaiataria) no longer lists its recipes twice; the old copy is dropped the next time you open the profession.
- **Used in:** the recipes your character already learned are shown in green with a check; the quantity on the right keeps the skill colour (orange, yellow, green, grey).

## 0.4.1
- **Fix: "Milkshakson-JuliusProfession tried to call a protected function"** when you right-clicked an item in your bags (opening a box, learning a recipe from a bag). The "Used in" tooltip lines no longer make the game treat your bag buttons as touched by an addon; nothing is added to tooltips in combat.
- **Translation packs:** a separate addon (for example "Milkshakson-Translations") can add a new language without changing this one; the language picker in the options lists it (shared MilkshaksonUI v15, see README).

## 0.4.0
- **Used in (item tooltips):** hover an item (your fish, for example) and the tooltip lists the recipes that use it, yours first (coloured by the skill they still give), then your other characters'. From the professions you opened once on each character. Options > Item tooltips (on).

## 0.3.0

- **Favorite recipes:** mark a recipe with the game's own star in the profession window (your bags, for example). When your bags get every material for it, Julius tells you in chat (or in Milkshakson-Phone) and with a "Ready to craft" card on screen, also with the profession window closed; once, until you can't make it again. Options > Favorite recipes (on), with a test button.

- **Windows fit your monitor:** on a smaller screen (or a bigger UI scale) a window bigger than the screen gets smaller / scaled down to fit and stays inside the screen; again when the resolution or UI scale changes (shared MilkshaksonUI v14).

- **What's new window redesigned:** header in the addon's theme color with its icon, a card per version, headings, quotes and bullets (shared MilkshaksonUI v13). README with emoji headings.

## 0.2.0 (beta)

_"This update cost you two cents!" - Julius_

- **What's new** popup after each update (once), and a "What's new" button in the options; every update opens with Julius's line.
- **Up to which skill a recipe gives points**: recipes to learn show where they turn yellow, green and grey (e.g. "Yellow at 180 · green at 195 · grey at 210"), also in every recipe tooltip. With **SkillUp Forever** installed (optional) all three come from its data and make the colour of trainer recipes exact; without it, only the grey point the game gives ("Gives points until skill 210"). Trainer recipes already grey by the time you can learn them are no longer suggested.
- Notes in the window (e.g. "Visit your trainer once...") are shown whole, wrapped, no longer cut with "...".
- **Opens at the trainer too**: talking to the trainer of one of your professions opens Julius beside it with what to learn now (at your skill) and, below, the next skill steps (the next 4 skill levels where the trainer has something worth it). It plans from your recipes as seen the last time you opened that profession (kept per character). (Fixed: it didn't open when the trainer's list arrived a moment after its window.)
- **Recipes to learn look like recipes to craft**: their materials under the name (icon + have/need) and the same tooltip (item stats, skill-up chance, each material and where it comes from, cost), then why to learn it.
- **Always in front** while open: other addons' windows (e.g. a quest tracker) no longer cover it; menus and tooltips still show above it.
- **A suggested recipe to learn is what you craft next**: it is suggested only if, once learned, it would be the one shown to craft (better colour, or same colour and cheaper; one you would have to gather for only beats what you can make now with a better colour). The colour of a recipe not learned yet is checked against the ones you know: one needing no more skill than a recipe already green for you is green too. And if the game listed a recipe orange that turns out easier once learned, its colours for unlearned recipes are no longer trusted.
- **The reason to learn is shown whole** under the recipe (wraps onto more lines, no "...").
- **Click a material you can craft** (e.g. Bolt of Silk Cloth under a recipe) to open its recipe in the profession window.
- **Trainer suggestions judged like your recipes**: a recipe to learn is suggested only if its materials don't need the Auction House (unless "Julius with 4 jobs" is on; otherwise it is listed among the hidden ones) and it is worth it: a better colour or cheaper per craft than the best you can make now (the reason is written under it). Recipes you can learn later are still shown as what comes next.
- **"Only my bags" checkbox** in the window's footer (the same as the "count the bank" option): on, only your bags count, as in the game's window. **Bank icon** beside a material when part of what you have is in the bank (go get it first).
- **New look**: sections with a coloured band and space between them; every recipe on two lines — name, status and cost on top, **its materials one by one below** (icon + have/need, the item's tooltip on hover, with bags / bank / vendor / where to get it).
- **Skill bar** thick, with the skill (163 / 225) above it and the percentage on it; the part still to go in grey.
- **Selected recipe highlighted**: the one you click here, or pick in the game's profession window.
- **Trainer: why learn it**, written under the recipe (its colour in the game, nothing else gives points, learnable at skill X...), all reasons in the tooltip.
- **"Julius with 4 jobs" is now a checkbox at the bottom** of the window (the bag button in the header is gone), with what it changes beside it: "2 hidden: need the AH" (hover for which ones) or "Nothing here needs the AH". Materials in the bank count, so a Mana Potion in the bank doesn't need the AH.
- **Maxed profession**: "Julius won't spend another cent leveling it."
- **Theme Alliance / Horde** (blue / red, as the other Milkshakson addons): window, header band and title in the theme colors, faction crest behind the list; switch in the header (click Alliance / Horde, right click your faction) and "Window colors" in the options. Addon icon: a coin.
- **Julius mode** (on by default): only the cheapest option to craft (and to gather, when it gives a better colour) and the cheapest recipe to learn. Cheapest = gold at vendors + vendor sell value of the materials you use. Option "Only the cheapest" turns it off.
- **Trainer list without useless recipes**: recipes that would not give skill points are no longer suggested (grey in the game, or needing no more skill than a recipe you know that is already grey). Training cost shown on the row.
- **Hover shows the item**: the tooltip shows the item the recipe makes with its stats, as in the bags, then the materials.
- Window icon: a coin.
- **Julius doesn't go to the Auction House**: recipes that need something only the AH sells (e.g. a Mana Potion) are left out, unless it is in your bags or one of your other professions makes it. The AH is used only when it is cheaper than the vendor (Auctionator price, optional). New option **"Julius with 4 jobs"** (off) brings them back — also a bag button in the window header to turn it on/off (coloured = on).
- **New header**: the window says whose it is (addon icon + "Milkshakson - Julius Profession"), with the **gear (options)** and close button on the same line, same size, aligned. Under it, the profession with its skill and a progress bar.
- **Fixed "0/0" skill** in the header: the game can give the profession tier as 0/0; now the real skill is shown (e.g. Tailoring 163/225).
- **Click a suggestion to select it** in the profession window (it used to do nothing with the window already open).
- **No longer opens by itself**: the window only opens with the profession window (it used to pop up on bag, merchant or skill changes while no profession was open).
- **No longer covers the tabs beside the profession window**: it is placed after whatever sits on that window's right edge (for example another addon's column of profession tabs), found at run time.
- **Fair play notice** at the top of the options page (and in About): the addon follows the game's rules, only shows what the game already tells you, every action needs your own click. MilkshaksonUI v12.
- Options: changing the language changes the options page right away (it used to need /reload) — MilkshaksonUI v9.
- Options: "Buy me a coffee" moved to the top of the page, highlighted, with PayPal and PIX buttons that show the link ready to copy (addons can't open the browser). Shared UI library v8.

## 0.1.0
- First version: what to craft next to level a profession without the Auction House (bags, NPC-sold materials, gather/loot), learned vendors and trainers, window attached to the profession window, enUS + ptBR.
