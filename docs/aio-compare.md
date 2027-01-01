# All-in-one addons for Forever: a comparison

A small review of three all-in-one addons and a leveling guide addon. They were checked for
quality, safety and performance, then compared by feature.

- **Second pass, 2026-12-09:** the zips in `.cache/` (Leatrix Plus 1.60.41, Forever++ `main`,
  OneForAll 6.12.0, Polestar 0.4.5), compared with the copies from the first pass.
- **First pass, 2026-11-11:** the copies in `~/src/github.com/tinnet/AIOAddons/`.

Both were skims: pattern searches over all the code, plus a closer read wherever something stood
out. Not a line-by-line review.

## Versions and size

| Addon | 2026-11-11 | 2026-12-09 | Lua lines | Lua loaded at login |
|---|---|---|---|---|
| [Leatrix Plus](https://www.curseforge.com/wow/addons/leatrix-plus) (Leatrix) | 1.60.30 | 1.60.41 (9 Dec) | 41k → 55k | 2.4 → 3.3 MB |
| [Forever++](https://www.curseforge.com/wow/addons/foreverplusplus) (xIGBClutchIx) | 1.5.0 | `main` of 8 Dec, past 1.10.0 (29 Nov) | 64k → 189k | 2.5 → 8.5 MB |
| [OneForAll](https://www.curseforge.com/wow/addons/oneforall-forever) (Smoergi) | 6.2.5 | 6.12.0 (8 Dec) | 92k → 164k | 6.1 → 10.4 MB |
| [Polestar](https://www.curseforge.com/wow/addons/polestar) (0xFitz) | 0.3.6 | 0.4.5 | 645k → 942k (core 107k → 195k) | 6.2 → 15.1 MB |

"Loaded at login" counts the Lua of every folder that isn't load-on-demand. It roughly tracks
memory use and login time.

In four weeks the three new addons have grown to between 1.5 and 3 times their size. The
Forever++ zip is its `main` branch, not a release: it has a long "Unreleased" section on top of
1.10.0. Polestar is now 219 MB on disk (it was 102 MB). 30 MB of that is a Doom port, and 25 MB
is 3D arrow textures (see below).

## Corrections to the first pass

The first pass got these defaults wrong. They were already wrong in the November versions:

- **Leatrix turns nothing on by default.** Every feature starts off; only sub-options under a
  feature start ticked (e.g. "use guild funds" under auto repair). Forever++'s own notes on
  Leatrix say the same.
- **Polestar's party sharing is on by default, not opt-in.** It includes plain party chat lines
  that everyone in the group sees (see Polestar below). Its sell junk, repair, skip-gossip and
  fast loot are on by default too.
- **OneForAll does have auto repair, sell junk, auto quests, gossip skip, auto invites and
  duel decline.** They are all off by default.
- **Forever++'s AutoGossip was off by default** in 1.5.0 too.

## Leatrix Plus

- **New since 1.60.30:**
  - Enhance XP bar (themes, second bar, auto-switch to the reputation you're grinding,
    kills to level).
  - Hide bag bar.
  - Item level and talent spec in player tooltips.
  - A summon window with a countdown and pause.
  - Your own list of transforms to remove.
  - New list editors, with import and export, for sell junk exceptions and muted sounds.
  - Minimap header themes.
  - Flight times updated almost daily.
- **Quality:** unchanged. Still one big file, one author, and a dated, readable changelog.
- **Safety:**
  - Unchanged: no addon messages, no hidden channels, no code loaded from strings. Its one
    `RunScript` runs a fixed text that opens Edit Mode.
  - `/ltp al` still sets `autoLootDefault` (the SnapLoot taint trap), but only when you type it.
  - "Help contribute flight times" is pre-ticked under Show flight times (which is off). It
    prompts you to send in missing times; it doesn't send anything itself.
- **Performance:** a few more OnUpdate scripts (24 → 41) for the new windows. Still the lightest.
- **Defaults:** everything off.

## Forever++

- **New since 1.5.0** (the modules were also regrouped into fewer, bigger ones):
  - Smart Macros: buff, food and potion macros that keep themselves up to date.
  - Whisper Window, Chat Sounds, Currency Bar (gold of every character), Combat Alert.
  - Auction House: its own price scan, a Waylaid Crate list, bundle costs, quick posting.
  - Mail helpers, Mounts (auto dismount), Fishing (double-click cast), Enchanting (one-key
    disenchant).
  - Compass Bar, Waypoints (`/way`).
  - With the QuestieDB addon: Quest Pins on the map, and Townsfolk (innkeepers, trainers and
    so on, on the map).
  - Quest Item Button, Rare Alert, Target Markers (a ring of raid icons), Unit Frames
    (class colors).
  - Edit Mode helpers, Hide and Fade, Text Style.
  - Controller Mode: separate setups for controller and keyboard.
  - Bank Snapshot, Trainer Spells beside the spellbook.
  - Developer tools: Taint Watcher, CPU Profiler, Console Variables, memory test.
  - "API Compatibility" (off by default) pretends to be Auctionator or Questie for addons that
    need one of them.
  - A versioned public API for other addons.
- **Quality:**
  - Still the best-built of the three new ones.
  - The repo has 25k lines of tests, a checker script, and `AGENTS.md`/`CLAUDE.md`: openly
    AI-assisted, but with the guardrails to match.
  - New features ship off and marked NEW, and a setting you changed survives later changes to
    its default.
  - It knows which of its features overlap with Leatrix Plus, Questie, Baganator and others,
    and says so in its settings. It turns nothing off by itself.
  - `pcall` 96 → 156. That's far fewer for its size than OneForAll.
- **Safety:**
  - Still no addon messages and no channels. It only writes in chat when you reply in the
    Whisper Window.
  - It loads QuestieDB's data strings with `loadstring`, but in an empty environment.
  - Error Catcher (on) still replaces the game's error handler and passes errors on.
  - New: when a module needs a Blizzard setting on, its options show a "Turn On" button, which
    calls `C_CVar.SetCVar` after combat. On Fast Loot that button sets `autoLootDefault`: the
    same taint risk as above, but only when clicked.
- **Performance:**
  - Biggest growth at login (2.5 → 8.5 MB, partly six languages of text).
  - OnUpdate scripts 20 → 55, repeating timers 2 → 4.
  - It ships its own CPU profiler to check this.
- **Defaults:**
  - On: Fast Loot, Auto Repair, Spell Ranks (marks only), Best Quest Reward, the quest tracker
    restyle, Error Catcher.
  - Off: AutoQuest, AutoGossip, Auto Sell Junk, Highest Rank on Bars (swaps ranks), Smart
    Macros, Fishing, Quest Item Sparkles.

## OneForAll

- **New since 6.2.5** (ten minor releases, each with dozens of betas):
  - Dungeons:
    - Attunements and keys for every dungeon and raid.
    - A dungeon tracker with the dungeon's quests and loot rolls.
    - "Quest preparation": where to pick up every quest for a dungeon before you go in.
    - Quest givers, rares and paths on the dungeon maps.
    - Stratholme split into its two halves.
  - Gear:
    - Gear Sets: its own sets, not the game's equipment manager.
    - A Gear Planner that searches all gear.
    - BiS lists from wowtbc.gg, shown in tooltips by default.
    - Pawn and your own stat weights.
  - Auction house:
    - An OneForAll tab with a "Cheap Upgrade Scan" that buys an item when you click Accept.
    - Auctionator or TSM prices.
  - Characters overview: level, gear, professions, reputation, bags and bank of every
    character.
  - Professions: a Skill-Up guide, a Merchant's Favor calculator (with Waylaid Crates),
    cooldown alerts, gathering helpers, trainers.
  - Travel: boat and zeppelin timers, and which flight masters you haven't learned.
  - Buff reminder, "Thanks for buffs" (the `/thank` emote), Guild Games (Death Roll and the
    like).
  - Info bar: takes LibDataBroker elements; other addons can add plugin pages.
  - Tarnished Undermine Reals, a seasonal banner, a Ko-fi/Discord button, and a news window
    after every update (on).
- **Quality:**
  - Still the weakest.
  - `pcall` 321 → 525, still wrapped around nearly everything, which hides its own bugs.
  - The comments are still a log of user requests, often naming which default someone asked
    for ("user 07.12.2026: standardmaessig an").
  - Ships no tests, though its comments name a test folder.
- **Safety and privacy:**
  - **`guildMap` is still on by default.** It sends your zone and map position to your guild
    every 5–60 seconds.
  - **New: Attunements is always on and has no switch.** At login and after every step, it
    tells your guild which attunement quests you've done and which keys you hold, and it asks
    the guild for theirs when you open the page.
  - Also: version check, dungeon quest sharing in parties, and profiles by whisper. Guild Games
    talks to the guild too, but it's off by default.
  - The hidden recipe channel `OFAShare3` is still off. At login it still leaves that channel
    and the older ones.
  - Its auto loot switch still sets `autoLootDefault` when flipped.
- **Performance:**
  - The heaviest at login after Polestar (10.4 MB).
  - Repeating timers 5 → 11, most only while a window or the tracker is shown. The guild map
    timer runs whenever you're in a guild.

## Polestar (leveling guide)

- **New since 0.3.6:**
  - Free mode: your own quest log as the guide, plus a guide that hands in your finished
    quests.
  - Profession and gathering guides, quest-chain guides, dungeon guides with a tracker and
    attunements.
  - It buys on the auction house what the guide's next steps need, and has a disenchant
    helper.
  - A trainer panel and a level-up card with your new spells. It also lists old spell ranks on
    your bars and swaps them from that card.
  - Danger areas and escort steps on the route, and a ground trail of sparkles along it.
  - Group Finder (off by default): finds players on your quests through a hidden channel.
  - 10 skins, gamepad support, Turkish.
  - **Freedoom Arcade:** three Doom levels to play on a flight (30 MB, loaded only when you
    press Play).
  - It installs as 27 folders, down from 30. The race guide folders are gone: delete every old
    `Polestar*` folder before updating.
- **Quality:**
  - Still seriously engineered. Guide and dungeon data runs through `loadstring` only in an
    empty environment.
  - It registers events through a guard, so an event Forever doesn't have can't break it.
  - Most of it is load-on-demand, but the core alone is 195k lines now.
- **Safety:**
  - **Party sharing is on by default.** In a party it sends your quest progress to other
    Polestar users as hidden addon messages.
  - **It also posts plain party chat lines that everyone sees**, e.g.
    "{star} Polestar: [Plagued Lands] Plagued Hide 5/5", "...is ready to turn in", and "looted
    [item], which starts [quest]". The first time, it tells you where to turn this off
    (Settings > Questing > Quests > Group).
  - While party sharing is on, it also says hello to your guild with its version number.
  - Off by default: the Group Finder, which joins the public channel `PSGroupFinder`. With an
    option on, it also whispers your map position to players on the same quest.
  - Off by default: sharing travel info.
- **Performance:**
  - Now the heaviest at login: 15 MB of Lua (it was 6 MB).
  - About 20 repeating timers, nearly all of them only while something is happening (a flight,
    a timed quest, a group).
- **Defaults:**
  - On: auto accept and turn in quests, sell junk, auto repair, skip gossip, pick the step's
    gossip option, fast loot, restock, offering gear upgrades.
  - It only stands aside for EllesmereUI, not for anything we run.

## Feature matrix

✔ = has it, ★ = on by default, (off) = there but off by default.

Our addons: Snap = SnapLoot (Eno’s Toolbox), NST = NoSmallTalk (Eno’s Toolbox), Rank = RankUp (Eno’s Toolbox), KH = KindHands, Fish = SpaceFish,
Crate = CrateExpectations (Eno’s Toolbox), Sparkle = QuestSparkle (Eno’s Toolbox), DC = DressCode (Eno’s Toolbox).

| Feature | Leatrix | Forever++ | OneForAll | Polestar | Clashes with ours |
|---|---|---|---|---|---|
| Auto repair | (off) | ✔★ | (off) | ✔★ | |
| Auto sell junk | (off) | (off) | (off) | ✔★ | |
| Fast loot | (off) | ✔★ | – (auto loot switch) | ✔★ | Snap |
| Skip NPC chat window | (off) | (off) | (off) | ✔★ | NST |
| Auto accept / turn in quests | (off) | (off) | (off) | ✔★ | |
| Best quest reward | – | ✔★ | ✔★ (sell price) | ✔★ (highlight) | |
| Quest icons on map / nameplates | – | ✔ (QuestieDB) | ✔★ | ✔★ | |
| Leveling guide with arrow and route | – | – | – | ✔★ | |
| Dungeon bosses, loot, quests | – | – | ✔★ | ✔ | |
| Attunements | – | – | ✔★ (tells guild) | ✔ | |
| Talent planner | – | ✔ | ✔ | ✔ | |
| Gear upgrades / stat weights | – | ✔ | ✔★ (+ BiS, gear sets) | ✔★ | |
| Alt overview | – | gold, bank | ✔ (gear, bags, rep) | ✔ (rested, level) | DC |
| Spell rank help | – | marks ★, swap (off) | – | list ★, swap on click | Rank |
| Buff help | – | Smart Buff macro (off) | reminder (you pick the buffs) | – | KH |
| Fishing helper | – | double-click (off) | – | – | Fish |
| AH prices in tooltip | – | ✔ (own scan or Auctionator) | ✔ (Auctionator / TSM) | – | |
| AH buying helper | – | – | cheap upgrades | guide shopping | |
| Waylaid Crates | – | AH list, bundle costs | Favor calculator | – | Crate marks ingredients separately |
| Quest item sparkles | – | (off) | ✔★ | – | Sparkle |
| Disenchant | – | prices, one-key DE (off) | DE mats (off) | helper | |
| Profession helpers | – | ✔ | ✔ (skill-up guide, Favor) | profession guides | |
| Gathering-node map | – | ✔★ | helpers | gathering guides | |
| Library Books tracker | – | – | ✔★ | – | |
| Hunter pets | – | – | ✔ | – | |
| Flight timer | (off) | ✔★ | ✔★ (+ boats) | ✔ | |
| Reveal map / coordinates | (off) | ✔ | ✔★ | ✔ | |
| Waypoints / arrow | – | `/way` ★ | – | ✔★ | |
| Minimap tweaks / button collector | (off) | (off) | ✔ | – | |
| Chat tweaks | (off) | ✔ (+ whisper window) | ✔ | – | |
| Mute sounds / CVar editor | (off) | CVar page (off) | – | – | |
| XP bar | (off) | ✔★ | – | ✔★ | |
| Rare alerts | – | (off) | in dungeons | ✔ | |
| Controller support | – | (off) | – | ✔ | |
| Mini-games | – | – | Guild Games (off) | Doom on flights | |
| Profile export / import | ✔ (lists) | ✔ | ✔ | guide imports | |
| Public API for other addons | – | ✔ | ✔ | ✔ | |
| Talks to other players | – | – | ✔★ (guild position, attunements) | ✔★ (party chat, guild hello) | |
| Lua error catcher | – | ✔★ | ✔ | – | |

## For our setup

- **Forever++** is still the best fit if we want an all-in-one. SnapLoot steps aside
  when its Fast Loot is active. Leave Highest Rank on Bars,
  Smart Buff, Fishing and Quest Item Sparkles off, or they'd double RankUp, KindHands,
  SpaceFish and QuestSparkle. Wait for the next release rather than running `main`.
- **OneForAll** is still the place for dungeon, attunement, Library Books and profession data.
  It now talks to the guild in two ways: `guildMap` can be turned off; the attunement sharing
  can't. Its quest item sparkles (on) do what QuestSparkle does; harmless twice.
- **Polestar:** before running it in a group, turn off its party chat lines, unless the group
  should see your quest progress in chat. NoSmallTalk pauses when Skip Gossip is enabled.
  SnapLoot steps aside when Polestar fast loot is active.
- **Leatrix** is the safe one: nothing on until you pick it, no network, slow and steady.
- **Don't stack them:** the overlap got bigger, not smaller. All four have flight timers, three
  have talent planners and gear advice, three can auto-accept quests.
