# Forever++ and nameplates

What Forever++ adds to the game's own nameplates, and which of it is switched on here.

Sources, read 2026-12-18:

- The installed Forever++: `main` of 9 Dec, past 1.10.0 (the `.toc` still says 1.10.0). Its
  code is in `Modules/Units/Nameplates/`, and its option text in `Locales/enUS/Units.lua` and
  `Quests.lua`.
- My settings: `WTF/Account/MCONTENTO/SavedVariables/ForeverPlusPlus.lua`. They are
  account-wide; no character has its own nameplate settings. A setting that isn't saved there
  is at its default.
- The game's settings: `WTF/Account/MCONTENTO/config-cache.wtf`.
- Blizzard's own options: `Blizzard_SettingsDefinitions_Frame/Nameplates.lua` and
  `Camelot/NameplatesOverrides.lua`, from Forever build 1.60.1 (71139).

## What Blizzard already offers

Options > Nameplates in Forever:

- **Which plates show:** enemies, enemy minions and minor enemies, friendly players (with
  their minions), friendly NPCs.
- **Style:** Thin (the default), Large, Block, Cast Focus. Also size, stacking, and whether
  plates stay at the screen edge.
- **Class colors:** health bars for friendly and enemy players; class-colored names for
  friendly players.
- **Friendly players:** "Only Show Names". It's on or off: there is no in-between, like a bar
  only while hurt.
- **Simplify Nameplates:** a smaller plate for friendly players, friendly NPCs, minions and
  minor enemies. It applies everywhere at once.
- **Info Display:** health percent or value, or a rarity icon.
- **Other:** aggro display (bar color or flash), cast bar details, which auras show on which
  plates, debuff scale.

Blizzard does not offer any of these:

- Names and titles on friendly NPC plates without a bar.
- A guild line.
- Quest progress.
- Bar colors for the kind of mob.
- Combo points on the plate: Forever's client leaves out the Rogue and Druid nameplate bars.
- A mouseover highlight: Blizzard only draws one in the Classic style, which Forever's options
  don't list.
- Different settings inside dungeons and outside.

## What Forever++ adds

Everything is one module, **Nameplates**, with seven parts, each with its own on/off switch.
They draw on Blizzard's plates and don't replace them.

The game doesn't let addons touch friendly plates in dungeons and raids. In there, the Player
and NPC parts and the highlight do nothing on friendly plates, and Blizzard draws its own.

| Part | What it does beyond Blizzard | Default | Mine |
|---|---|---|---|
| **Player Nameplates** | Friendly players: just the name, until they're hurt or in combat, then the bar too. Shows their guild under the name, and their level, group role and friend icons beside it. Players who aren't in your group or guild, or friends or recent allies, are dimmed. Optional: colors for group, friend and enemy names and bars, class icon, earned titles, Total RP 3 names. | on | **on** |
| **NPC Nameplates** | The same for friendly NPCs: the name and `<Title>` (e.g. `<Innkeeper>`), with the bar only while hurt or in combat. The name is colored by your reputation with them, as in their tooltip. Players' pets, totems and companions can each be left to Blizzard. Adds a key binding and a minimap-menu toggle for Blizzard's own "Friendly NPC Nameplates" (Blizzard has keys only for enemy and friendly player plates). | on | **on** |
| **Quest Nameplates** | A quest icon and your progress (3/8) beside the bar of a mob you need for a quest. It reads the mob's tooltip. In a party it can add everyone's progress up. A done objective gets a green check. With QuestieDB it also marks mobs that drop a quest item. | on | **on** |
| **Nameplate Colors** | Colors the bar of an enemy NPC by what it is: boss purple, rare light blue, elite orange, casters (mobs with mana) blue. Tapped gray and threat colors still come first. | off | off |
| **Nameplate Combo Points** | Rogues and Druids in Cat Form: dots for your combo points on your target's plate, below the bar or above the name. | on | **on** (does something only on rogue and druid alts) |
| **Nameplate Highlight** | Brightens the bar, or the name on a name-only plate, of the plate under your mouse. | off | off |
| **Dungeon Nameplates** | Turns on Blizzard's Simplify Nameplates only inside dungeons and raids, for the kinds you pick. Outside, your own setting comes back. | off | **on** |

Elsewhere in Forever++, also about nameplates:

- **Rare Alert** (off by default, **on** here) alerts when a rare's nameplate appears. It also
  alerts on target, mouseover and minimap.
- **Class Colors** (part of Unit Frames) shows a "Turn On" button when Blizzard's class-color
  settings for nameplates are off. Here they're already on.
- **Console Variables** has a page of common nameplate CVars: range, spacing, far opacity,
  target size, simplified size, enemy totems and pets.

## My settings in detail

Changed from the defaults:

- **Player Nameplates > Lighter Rogue Yellow: on.** Rogues' class yellow is shown paler, so
  they don't look like neutral NPCs.
- **Dungeon Nameplates: on**, with its default kinds: friendly players and friendly NPCs are
  simplified inside. Minions, minor enemies and battlegrounds are left alone.
- **Quest Nameplates > Progress: Count (3/8).** That's the default, but it's saved as set.
- **NPC Nameplates > Skip Pets / Totems / Companions: off.** Also the defaults, saved as set.
  Pets, totems and companions get the name-and-title plate too.

Everything else is at its default:

- **Players:**
  - Bar when hurt or in combat.
  - Name at 80% of Blizzard's size, in class color.
  - `<Guild>` always, in gray; my own guild in green.
  - Level before the name.
  - Role icons for group members, Battle.net icons for friends, an icon for recent allies.
  - Others dimmed by 30%.
  - Off: class icon, earned titles, colors for group, friend and enemy names, "Only Names in
    Dungeons".
- **NPCs:** bar when hurt or in combat; name colored by reputation; title always shown, in the
  name's color.
- **Quests:**
  - Party progress added up.
  - Done objectives keep a check with the final count.
  - Item drops shown (QuestieDB is installed).
  - Icon by objective type, left of the bar, 90% size, gold count.
- **Combo points:** Blizzard's classic point art, below the bar, 100% size.

My Blizzard settings, which these parts build on:

- Shown: enemy, friendly player and friendly NPC plates, plus friendly players' pets,
  minions, guardians and totems.
- Class-colored bars, for both friendly and enemy players.
- Range: 41 yards on Neph and Svalka, the default on the other characters.
- Svalka: no debuffs on friendly plates.

## Gotchas

- **Player Nameplates changes two of the game's settings while it's on:**
  - Blizzard's class-colored friendly names are turned off (my own value was on). Forever++
    colors names itself, so this only affects Blizzard's name while the bar shows.
  - It also still remembers "friendly player nameplates off" from before I turned them on.
  - So switching Player Nameplates off hides friendly player plates again and brings back
    Blizzard's class-colored names. Turn them back on in Blizzard's options if that happens.
- **Quest icons twice:** Polestar's "Nameplate icons" (`qol.nameplateIcons`) is on too, so quest
  mobs may get Polestar's icon as well as Forever++'s. One of them can go.
- Leatrix Plus's "CombatPlates" is off, so it doesn't fight over the plates.
