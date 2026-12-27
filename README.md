# 🪙 Milkshakson - Julius Profession

Level your professions the cheap way, **without the Auction House**: the addon tells you what to craft next with what is in your bags, materials sold by NPCs and what you gather or loot.

## ⚙️ How it works

Open one of your professions: the Julius window opens next to it.

- **Craft now (bags + vendor)**: recipes that still give skill points and that you can make right now with your bags, plus materials an NPC sells. Orange first (skill-up guaranteed), then yellow; cheapest vendor cost first. `x12` = how many you can make with what you have; `vendor` = everything is sold by NPCs.
- **Gather / loot first**: recipes that still give points but need materials you don't have and no NPC sells. The row shows what is missing.
- **Learn at the trainer**: recipes your trainer offers that you haven't learned and that would still give skill points (green = can learn now). A recipe is skipped when the game shows it grey, or when it needs no more skill than one you know that is already grey. Suggested only when, once learned, it would be the next one to craft (better colour or cheaper). **At the trainer** Julius opens too: what to learn now, then the next skill steps (from your recipes as seen the last time you opened that profession).

**Julius mode** (on by default, like Julius counting every copper): only the cheapest option of each list. Cheapest = gold paid at vendors plus what a vendor would pay for the materials you use (no Auction House). Turn it off in the options to see every option.

**Julius doesn't go to the Auction House**: a recipe that needs something only the AH sells (a consumable like a Mana Potion, not made by any of your professions) is left out. The AH is used only when it is cheaper than the vendor (price from Auctionator, if installed). **Julius with 4 jobs** (off; the checkbox at the bottom of the window, or the options) brings those recipes back; beside it the window says how many recipes are hidden because they need the AH (hover for which). Materials in your bank count (option). Materials one of your other professions makes show as "craft it: Alchemy" (seen when you open that profession).

Each recipe shows its materials under the name, one by one (icon + have/need); hover one for the item and where it comes from (bags / bank, vendor with NPC name, zone and price, one of your own recipes, or gather/loot). Hover the recipe for the item it makes, with its stats as in your bags. Click to select it in the profession window (highlighted here, also when you pick it in the game's window). Trainer recipes say why to learn them. A maxed profession: Julius won't spend another cent.

**Used in** (item tooltips): hover any item, in your bags for example, and the tooltip lists the recipes that take it as a material, yours first (the ones you learned in green with a check, the quantity coloured by the skill they still give), then your other characters'. Each recipe also shows, short, what it gives (+6 Sta +6 Spi). Got fish and don't know what they're for? Hover them. Recipes come from the professions you opened once on each character.

Only the game's own information is used (no other addon, no database):

- your recipes and their colour, from the profession window;
- your bags (and bank, optional);
- **what it learns while you play**: talk to a vendor once and it remembers what that vendor sells and the price; talk to your trainer once and it remembers the recipes. This is kept for the whole account, so all your characters benefit.

So the more vendors and trainers you visit, the better the guide gets.

## ⌨️ Commands

| Command | |
| --- | --- |
| `/jp` (also `/mjp`, `/julius`) | Show / hide |
| `/jp config` | Options |
| `/jp reset` | Reset the position |
| `/jp sell` | Items marked to sell at a vendor (also the bag button in the header) |
| `/jp keep` | Save materials: what you don't want to spend on levelling (also in the footer, or right click a material) |
| `/jp alts` | For your characters: upgrades and potions your other characters can make for each one, and where the materials are (also the chest button in the header) |
| `/jp vendors` | How many vendor items are known |
| `/jp lang <code\|auto>` | Language |

## 🛠️ Options

Optional: **SkillUp Forever** — when installed, its skill bands (yellow / green / grey) are shown and used for the colour of recipes to learn.

Options > AddOns > **Milkshakson > Julius Profession**: show with the profession window, open when a profession opens (off: only by /jp; tooltips and alerts keep working), attach to it, only the cheapest (Julius mode), include yellow/green recipes, count the bank, show trainer recipes, language.

## 📄 License

MIT

## 🌐 Translation packs

English and Portuguese come with the addon (Options > Language; Auto follows your game client). Another language can come from a separate addon, without changing this one: it fills

```lua
MilkshaksonLocalePacks = MilkshaksonLocalePacks or {}
MilkshaksonLocalePacks["Milkshakson-JuliusProfession"] = MilkshaksonLocalePacks["Milkshakson-JuliusProfession"] or {}
MilkshaksonLocalePacks["Milkshakson-JuliusProfession"].deDE = { _name = "Deutsch", --[[ keys of Locales/enUS.lua ]] }
```

Missing keys stay in English. Named `Milkshakson-Translations`, it loads before the addon. Names of the game's things (zones, dungeons, items) always come from the game, in your client's language.
