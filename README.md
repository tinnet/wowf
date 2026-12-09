# wowf

Small personal addons for WoW Forever (client 1.60.x, `## Interface: 16001`).

| Addon | What it does |
|-------|--------------|
| [RankUp](RankUp/) | Replaces lower spell ranks on your action bars with the highest rank you know. Runs on login, when you learn a spell, and when talent points change. `/rankup` for options (ignore list for deliberate downranks). |
| [SpaceFish](SpaceFish/) | Minimap button (or `/spacefish`) opens a small window. While it's open, Space casts Fishing and the next press reels in; Shift+Space jumps. Shows lure time left. Also listed in the minimap's addon menu. On first run the button picks the biggest free gap around the minimap; `/spacefish minimap` re-picks. Closing it (X, Escape, button) gives Space back. Combat always gives Space back to jump. The window's "i" shows on hover the Fishing skill this zone needs so no fish get away, next to yours (rank plus pole and lure, green when it's enough); levels are from timesaver.gg's Forever guide, not checked in game, and unknown places say so. The window's "Swap to fishing pole" checkbox (off) puts on your best pole while the window is open and your weapons back when it closes or a fight starts (also at the next login if you logged out with it open); if you change weapons yourself meanwhile, it leaves yours on. The lure timer only counts an enchant on a pole, so rogue poisons don't show as lures. |
| [QuestSparkle](QuestSparkle/) | Keeps the game's own loot sparkle on quest items switched on (`outlineModeShowLootEffectWhenDisabled`): sets it at login and again after a graphics preset change resets it. Nothing else, no options. |
| [SnapLoot](SnapLoot/) | Fast loot: when auto loot applies, takes every slot at once on `LOOT_READY`. Leaves locked (roll) slots, bind-on-pickup confirmations and full bags to the normal loot window. Options > AddOns > SnapLoot has an on/off toggle and shows (read-only) the game's own Auto Loot setting. |
| [KindHands](KindHands/) | A button that shows who to buff next and with what (spell icon, their name, why); click it to cast. All classes. It looks at your friendly target, then you, then people who buffed you in the last 5 minutes, then your party or raid, and picks the first one in range missing a buff of yours, at a rank they can take. Out of combat only: it hides when a fight starts. Right-drag to move it. The minimap button (also in the minimap's addon menu, or `/kindhands toggle`) shows or hides it; right-click opens the options. The same button works from a key (Options > Keybindings > AddOns) or `/kindhands macro` (an account-wide macro on your cursor), even while hidden. `/kindhands` says what the next press casts, or why nothing (who's out of range, or everyone in reach has your buffs). Someone who buffed you and has no unit any more (not grouped, no nameplate) is buffed by name when you have no target: one press targets them, casts what they lacked when they buffed you, and clears the target. Strangers nearby are also cast on by name (the game won't cast on a nameplate unit), then your own target comes back; someone a press can't find is skipped for 30 seconds. In a crowd it sticks with the person it shows until they're buffed or gone. The game only says who buffed you when it has a unit for them, so friendly player nameplates help. Options > AddOns > KindHands: "Show the button", "Only buffs that suit them" (turn off to hand out anything you have), "Blessing of Kings first" (Paladins; off: Might for melee including you, Wisdom for casters, Kings for whoever already has those from another Paladin), "Also buff myself", "Buff back people who buff you" (on) and "Leveling mode: anyone nearby" (off; any player with a nameplate, your mouseover or soft target, after your group; needs friendly player nameplates; skips players flagged for PvP unless you are). |
| [NoSmallTalk](NoSmallTalk/) | When an NPC's chat window has exactly one option and no quests (vendor, trainer, flight master, banker), picks it so you go straight to the shop. Leaves alone quest-marked options and ones you can't pick or that cost or give something. Options that ask for gold still ask. Hold Shift while talking to see the window. `/nosmalltalk` says why the last window wasn't skipped. No options. |
| [NoFizzle](NoFizzle/) | Mutes the spell fizzle sounds that play when a cast fails (Holy, Fire, Nature, Frost, Shadow). The game's "Enable Error Speech" setting only covers the voice lines. Uses `MuteSoundFile`, which is missing from Blizzard's API docs but works for other Forever addons. Disable it and relog to hear them again. No options. |
| [BargainBin](BargainBin/) | Finds auctions that cost less than a vendor pays for them. Reads every full auction house dump (its Scan button or Auctionator's slower scan mode; once per 15 minutes, the game's limit) and lists the items that pay in a panel next to the auction house, best profit first, with the session's total bought and what it sells for. Click an item to look up its current auctions, then each further click buys one that still pays (stackables sold as pooled units: one click to get the final price, one to confirm). Only auctions earning at least 1s count (a full scan is full of crafted greens listed a few copper under vendor price). Vendor prices are the client's. `/bargainbin` toggles the panel. No options. |
| [DustToDust](DustToDust/) | Finds weapons and armor on the auction house worth more disenchanted than they cost. A panel next to the auction house (its Dust tab shows or hides it): Scan runs three quick searches (greens, blues, purples) and prices every item from its disenchant table bucket without asking the server about each item, so the game doesn't stall. Material prices come from its own check of the 24 materials when the panel opens (at most every 5 minutes; "Check prices" forces one), or Auctionator's when those are as recent; a material is worth what selling it brings (a copper under the cheapest, minus the auction house cut and the deposit) unless "I use the materials myself" is on. Columns: price, disenchant value, profit, chance of a loss (exact, from every possible result), and the Enchanting skill needed when yours is too low. "Only deals" keeps profit of at least 1s and 10% of the price with at most 50% loss chance (all in Options > AddOns > DustToDust, with the cut and the deposit duration). Click a row to buy its cheapest auction at the price shown, no prompt (the price is looked up when the mouse rests on it; a higher price turns the row orange and takes one click to accept); right-click opens it in the auction house, Shift-click links it. Tooltips on gear show the disenchant value. It records what your disenchants give; `/dtd data` compares that with the table (from warcraft.wiki.gg, not checked on Forever yet), `/dtd prices` lists material prices. See [SPEC.md](DustToDust/SPEC.md). |
| [CrateExpectations](CrateExpectations/) | Puts a small crate in a corner of every item a Waylaid Crate takes, wherever Blizzard shows an item button: bags, bank, merchant, loot, mail, trade, guild bank, auction house. Item tooltips get a line naming the shipments and counts ("Waylaid Crate: Apprentice Herbs (20)"). All 30 shipments are built in (method.gg's list, beta data, English item names); any crate you hover in game is read from its tooltip and saved account-wide, so changed or new shipments get picked up. Options > AddOns > CrateExpectations (or `/crates`): on/off, corner (bottom left by default, since top left has the junk coin and upgrade arrows and bottom right the stack count), size, tooltip line. |
| [PriceIsRight](PriceIsRight/) | Searches Auctionator's price database by item name (or item ID). `/pir` (or `/pir copper ore`, or the minimap's addon menu) opens a window: a search box and every matching item Auctionator has a price for, with its last price. Hover an item for its normal tooltip; click it for everything Auctionator keeps on it: last price and how old it is, vendor price, price per day (lowest, highest lowest, how many were up) and your own posts, plus a pinned item tooltip next to the window. Shift-click links the item in chat. Reads Auctionator's internal table (its public API has no item list), so a big Auctionator update could break it; the window says so when it can't read it. |
| [TimeWellSpent](TimeWellSpent/) | /played for every character on the account. `/aplayed` (same command as AccountPlayed; also `/tws` or the minimap's addon menu) opens a window: one row per class with its total, share and a bar, and its characters under it (click a class to fold it). Each character is recorded when you log in on it: the addon asks for /played at login without printing it to chat, counts the current character up while you play, and saves that on logout, so totals are never a session behind. Hover a character for level and last played; right-click to forget it. No options. |
| [LibraryCard](LibraryCard/) | Mages only: records every Study cast, where it worked or failed, with the game's error text, the map position, zone and subzone (account-wide). Also notes where Study becomes usable or unusable as you walk (only while you carry a Light Feather), in case that follows the library rule. Chat says what it recorded. `/librarycard` lists places (worked first), `/librarycard flips` the usability changes, `/librarycard reset` clears. No options. |
| [DressCode](DressCode/) | Shows what your characters are wearing, alts included. Bagnon and Bagnonium (through BagBrother) save every character's equipped gear but never show it; DressCode reads that. `/dresscode` (or `/altgear`, or the minimap's addon menu) opens a window: your characters on the left (highest level first, class-colored), the picked one's 19 slots on the right like the character sheet, with name and item level. Hover a slot for the item tooltip, Shift-click links it. It starts on an alt, not the one you're playing. A character shows up after it has logged in once with BagBrother on; its gear is as of its last login. Needs BagBrother (comes with Bagnon/Bagnonium). No options, saves nothing. |

## Setup

Tools are managed with [mise](https://mise.jdx.dev/) (`mise.toml`): `just`, Lua 5.1,
lua-language-server, StyLua, and lefthook.

```sh
mise install     # install the tools
just setup       # fetch WoW API annotations, install git hooks
just link        # symlink the addons into the game
```

The AddOns folder is derived from `WOW_DIR`, the folder that contains `_forever_`.
The defaults are `C:/Program Files (x86)/World of Warcraft` on Windows,
`/Applications/World of Warcraft` on macOS, and a Wine prefix at
`~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft` on Linux. To use a
different location, set `WOW_DIR` in your environment or in a `.env` file (gitignored).
`just status` prints the path in use.

Every recipe runs its tools through `mise exec`, so you don't need mise activated in
your shell. If it isn't, run just itself with `mise exec -- just <recipe>`.

## Recipes

| Recipe | What it does |
|--------|--------------|
| `just` | Lists all recipes. |
| `just link` | Puts each addon into `…/_forever_/Interface/AddOns`. An addon is any folder `Name/` that contains `Name/Name.toc`. On Linux and macOS it creates symlinks, so edits show up after a `/reload`. On Windows it makes full copies instead, because symlinks there need Developer Mode. Each copy is replaced fresh on every run, so files you delete in the repo disappear too, and it's marked with a `.wowf-copy` file. Rerun it after every change. A folder with the same name that this repo didn't create is skipped, never overwritten. Set `LINK_MODE=copy` or `LINK_MODE=symlink` to override the mode. |
| `just unlink` | Removes what `link` created: symlinks into this repo and marked copies. Other addons aren't touched. |
| `just status` | Shows the AddOns path and mode in use, and which addons came from this repo. |
| `just setup` | Clones or updates into `.cache/` (gitignored): Blizzard's UI source and generated API docs for the Forever client ([Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source), `forever` branch, `Interface/AddOns` only, ~60 MB), plus annotations for lua-language-server: [Ketho/vscode-wow-api](https://github.com/Ketho/vscode-wow-api) for the game API, events, and widgets, and the `forever` branch of [NumyAddon/FramexmlAnnotations](https://github.com/NumyAddon/FramexmlAnnotations) for Blizzard's UI code. Both are MIT licensed. Installs [busted](https://lunarmodules.github.io/busted/) 2.2.0 into `.cache/rocks` with LuaRocks. Also installs the lefthook git hooks. Rerun it after a game patch. |
| `just check` | Syntax-checks every addon `.lua` with the real Lua 5.1 `luac` (the game's Lua version, which rejects 5.2+ syntax such as `goto` and `//`). Then checks every registered event and `C_*` function against Forever's own API docs (`scripts/check-api.lua`). Then checks each addon's `.toc` (`scripts/check-toc.lua`): named after its folder, one `## Interface:` with a single Forever number (160xx) that every `.toc` shares, every listed file exists, and every `.lua`/`.xml` in the folder is listed (or pulled in by a listed `.xml`; `Bindings.xml` loads on its own). Then runs `lua-language-server --check` for undefined globals, typos, and wrong argument types. Runs `setup` first if the annotations are missing. Exits non-zero if it finds problems. |
| `just test` | Runs the busted unit tests in `tests/` (`*_spec.lua`). They cover plain logic that doesn't call the game, such as KindHands' buff choice in `KindHands/Logic.lua`; nothing in the game API is faked. |
| `just fmt` | Formats addon Lua with StyLua (`.stylua.toml`: 4 spaces, 100 columns). |
| `just fmt-check` | Fails if anything isn't formatted. Changes nothing. |

## Git hooks

[lefthook](https://lefthook.dev/) (`lefthook.yml`) runs on every commit that touches `.lua` files (check also on `.toc` and `.xml` files):

1. **fmt**: StyLua formats the staged files, and the changes are re-staged into the commit. This never fails the commit.
2. **check**: runs `just check`. The commit is blocked if it reports problems.
3. **test**: runs `just test`. The commit is blocked if a test fails.

Skip the hooks once with `LEFTHOOK=0 git commit …`.

## The Forever API

Forever uses the modern, retail-style API (`C_Spell`, `C_SpellBook`, …), not the Classic
one. See [CLAUDE.md](CLAUDE.md#forever-api-where-the-truth-is) for where to look things up.
[`types/forever.lua`](types/forever.lua) only declares a few UI globals the annotations miss.

## In-game testing

`/console scriptErrors 1` shows Lua errors. `/reload` loads code changes, `.toc` edits
and newly linked addons.
