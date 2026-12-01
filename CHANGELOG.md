# Changelog - Milkshakson - Julius Profession

## Unreleased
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
