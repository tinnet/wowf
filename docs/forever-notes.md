# WoW Forever notes

Things we learned about the Forever client (1.60.x) that differ from Classic or
aren't obvious from the API docs. Add to this when something surprises us, with
where it came from and when. How to look up the API itself is in CLAUDE.md.

## Client and UI

- The main action bar is Blizzard's gamepad-style bar (`Blizzard_GamepadActionBars`,
  loaded for game type `camelot`), even with mouse and keyboard. It caches the
  `autoLootDefault` CVar through `CVarCallbackRegistry`, so setting that CVar from addon
  code taints it (SnapLoot got blamed for a blocked interact action, 2026-11-09).
- `C_CVar.SetCVar` is blocked in combat for at least the `SoftTargetInteract*` CVars
  (`ADDON_ACTION_BLOCKED: SpaceFish tried to call the protected function SetCVar()`, caught
  by Forever++'s ErrorCatcher, 2026-11-22). Defer CVar changes to `PLAYER_REGEN_ENABLED`.
- Some API returns are secret values (`issecretvalue`), e.g. `UnitInRange` always,
  auras in combat. In combat even `UNIT_AURA`'s payload is: `info.isFullUpdate` is a secret
  boolean and `info.addedAuras` a secret table, and just testing them (`if
  info.isFullUpdate`) is a Lua error (KindHands, Forever++ ErrorCatcher, 2026-11-28).
  Check fields with `issecretvalue` before touching them. Reading a secret aura with
  `C_UnitAuras.GetAuraDataByIndex` doesn't return secret values, it errors ("Auras cannot
  be accessed when secret while tainted by '<Addon>'"), e.g. on a party member who is in
  combat while you aren't (KindHands, ErrorCatcher, 2026-11-29). Ask
  `C_Secrets.ShouldUnitAuraIndexBeSecret(unit, i, filter)` /
  `ShouldUnitAuraInstanceBeSecret` first. Use `C_Spell.IsSpellInRange(spell, unit)` for range checks.
- Vendors have a Sell Junk button; addons can call `C_MerchantFrame.SellAllJunkItems()`
  (check `C_MerchantFrame.IsSellAllJunkEnabled()`).
- Settings panel (`Settings.RegisterVerticalLayoutCategory`, `RegisterAddOnSetting`,
  `RegisterProxySetting`, `CreateCheckbox`) works for addons; proxy defaults can be
  functions.
- `/reload` re-reads the addon folder: newly linked addons load and `.toc` edits apply
  (new `## IconTexture` lines showed up) without restarting the game (2026-11-09).
- Full auction house dump (`C_AuctionHouse.ReplicateItems`): `REPLICATE_ITEM_LIST_UPDATE`
  fires hundreds of times for one dump, always with the same `GetNumReplicateItems()`
  (214,178 auctions on 2026-11-11, Alliance), so read once and ignore the repeats. Replicate
  indexes start at 0, and the buyout from `GetReplicateItemInfo` is for the whole stack.
  Auctionator's default full scan is the "summary" browse search, not this dump; its
  "alternate slower scan mode" option switches to the dump. Sources: our own
  RichPeopleBoatMoney (retired 2026-12-02), and CraftProfit's comments (`AHAdapter.lua`,
  measured by its author).
  In the dump (2026-11-11): the seller (`owner`) is always empty, almost every auction is
  buyout-only (min bid and increment 0), and items the client hasn't loaded come back
  with quality -1 and no link (~14%), though item ID and prices are there.
- The combat log is closed to addons the way it is on retail Midnight:
  `COMBAT_LOG_EVENT_UNFILTERED` is marked `HasRestrictions` and `GetCurrentEventInfo` only
  exists in the secure/internal combat log docs. So "who buffed me" comes from `UNIT_AURA`,
  whose `AuraData` has `sourceUnit` (a unit token, nil when the caster has none) but no
  source GUID or name (API docs, 2026-11-11; KindHands' window).
- Almost every item button (bags, bank, loot, mail, trade, guild bank, auction house
  rows, quest rewards) shows its item through the global `SetItemButtonQuality(button,
  quality, itemIDOrLink)`, also with no item to clear it, so one `hooksecurefunc` on it
  reaches them all. The merchant calls the button's own method instead; hook
  `MerchantFrameItem_UpdateQuality(item, link)` for it. Forever loads the `Mainline`
  versions of these frames (Blizzard_UIPanels_Game toc; CrateExpectations, 2026-11-16).
- Since a maintenance in mid-November 2026, attaching an item no longer fills an empty mail
  subject with its name, even with every addon disabled and though `GetSendMailItem(i)`
  returns the name (`/run` checked, 2026-11-23); calling `SendMailFrame_Update()` by hand
  doesn't fill it either. Reported: https://github.com/ClassicWoWCommunity/forever-bugs/issues/575
  and the Blizzard forums. Fixed again by 2026-12-02 (seen by the player); our workaround,
  SubjectToChange, was retired then.
- A secure button with `type` "spell" and `unit` set to a nameplate token (KindHands'
  leveling mode, also mouseover/softfriend) does nothing when clicked, no error (seen by the
  player, 2026-11-28). Party units and your target work. Manners says `[@nameplateN]` and
  `[@Name]` for non-group players don't resolve either and uses `/target Name`, `/cast`,
  `/targetlasttarget`; it also says `UnitName`'s second return on Forever is a surname,
  joined with a space for `/target` (Manners 1.13.1 `Prompt/Macro.lua`, `Core.lua`; the
  surname part not checked by us). On 2026-12-01 (build 71139) `/target Alphonze` didn't
  find "Alphonze Elric": the full name is needed, and `UnitName` apparently no longer gave
  the surname. `UnitNameUnmodified("target")` returns `"Alphonze", "Elric"` (`/dump`,
  2026-12-01); Blizzard builds full names from it too (`NameUtil.GetUnmodifiedUnitFullName`).
- World map drawings: Forever's gamepad interface reads the world map from secure code as it
  opens and closes (`MapCanvasMixin:OnHide`, `FrameControlsManager`, then the protected
  `SetPreferredGamepadInteractTarget`), so anything an addon writes into the map's tables (a
  data provider, a pin from `AcquirePin`, fields set by calling map methods) gets those calls
  blocked. It also hooks `CreateFrame` and rebuilds an open panel's buttons when the new
  frame's parent is on it. Safe pattern: frames of your own made with no parent, then
  `SetParent(map:GetCanvas())`; only read the map; plain frames, no Button and no
  OnMouseDown/OnMouseUp, so its navigation doesn't scan them. Source: Polestar 0.4.5
  `Nav/MapCanvas.lua` and `Core/Init.lua` comments (read 2026-12-10; not reproduced by us).
  LostAndFound's pins follow it.
- OpenMap (v0.8.19) in combat: while the map is stitched and open in a fight, it moves its art
  onto a view frame of its own (level 9200) and sets Blizzard's canvas see-through
  (`sc.Child:SetAlpha(0)`, `Map/OwnView.lua` `OwnViewStart`); `OwnViewStop` restores it when the
  fight ends. Anything parented to `map:GetCanvas()` vanishes until then. Only HereBeDragons
  icons are carried onto that view; the public `OpenMapAPI` (version 7) gives no access to it
  (`GetPadMap` covers only the controller view). Seen in game with LostAndFound's circles
  (2026-12-14).
- Secure action buttons honor the `useOnKeyDown` attribute; with it `false` and
  `RegisterForClicks("AnyUp")`, key bindings and `/click Button` both fire once.
- `MuteSoundFile(fileID)` works although it isn't in the API docs. The spell fizzle sounds
  (no game setting; "Enable Error Speech" only covers the voice lines) are file IDs
  569772–569776 (FizzleHolyA, FireA, NatureA, FrostA, ShadowA; from Leatrix Plus 1.60.40
  `Leatrix_Plus_Mute.lua`). Muting them silenced fizzles in game (NoFizzle, 2026-12-08).

## Settings players change

- Options > Controls > "Loot Key" (called "Auto Loot Key" while Auto Loot is off) can be
  set to None, which removes the Shift bypass for auto loot entirely. Not a bug in an
  addon if Shift does nothing (2026-11-09).

## Game data

- `C_GossipInfo.ForceGossip()` is true for plain vendors with greeting text (Gorbold
  Steelhand, Auberdine: one option "I would like to buy from you.", 2026-11-09), so it
  isn't a useful "don't auto-pick" signal.
- Waylaid Crates (Merchant's Favor): a revealed crate's tooltip lists the bundles it
  takes after its "Use:" line, one per line (`- 6 Bolt of Woolen Cloth`), sometimes inside
  the Use line's own text with `\r\n` breaks (Forever++'s WaylaidCrates module). 30
  shipments in 7 kinds (ore, ingots, herbs, parts, textiles, fabrics, curiosities), one
  bundle fills a crate: https://www.method.gg/wow-forever/how-to-get-waylaid-crates-and-merchants-favor-in-wow-forever
  (3 Nov 2026, beta data; read 2026-11-16). Not yet checked against a crate in game.
  Crates can be traded and mailed until they're filled (seen in game by the player,
  2026-11-16), so alts can mail theirs to one character who fills and turns them in.
- Blessing of Kings is baseline: every Paladin trains it at level 20 (Classic: a
  Protection talent), and it lasts 1 hour. Source: Forever spell DB and guides, e.g.
  https://wow-forever.gg/db/spells/20217-blessing-of-kings/ (checked 2026-11-09).
- Forever realms have layering. Layers are separate per world, and Forever's starter
  islands are instance maps of their own directly under Azeroth (947): Zephras Isle
  (UiMap 2521, plus a second, parentless row 2665) and Darkspear Islands (2524). Players
  there can't share a layer with the continents, so a layer number on an island means
  nothing on the mainland. Source: AutoLayer 1.9.15's `AutoLayer_Camelot.toc`
  (`## Interface: 16001`) and `layerSegmentOverrides` in `AutoLayer.lua`, which cites
  Questie's `docs/forever-development.md` for the map IDs
  (https://github.com/iraizo/AutoLayer, read 2026-11-22). Not checked in game.
  Layering seems to be per zone: a group invite only moves you to the leader's layer
  when the leader is in your zone (AutoLayer issue #143 and its 1.9.16 fix, from player
  reports and its contributor's testing; Blizzard hasn't documented it).
- NPC GUIDs don't show the layer, unlike Classic Era. Of `Creature-0-A-B-C-npcID-spawn`,
  only B (the map: 36 Deadmines, 2999 Ruins of Lordaeron, 3065 Hall of Thanes) is shared. A (up to ~60000)
  and C (up to ~16.7 million) differ for every creature, even within one Deadmines run
  (ForeverDungeonJournal's saved GUIDs) and among NPCs in Stormwind's Trade District while
  standing on one layer (LayerCake saw 19 different C values within a minute, 2026-11-22).
  So the Classic trick (Nova World Buffs: C is the layer's zone ID) can't work here.
- The mage spell Study (1302508, one Light Feather) needs spell focus 2309 "Library"
  (`SpellCastingRequirements.RequiresSpellFocus`), the same mechanism as an Anvil or a Forge:
  you must stand near a Library focus game object, not in a zone or subzone. Where those
  objects are isn't in the client: `GameObjects.db2` only has doodads (type 5), and spawns
  are server-side, so they can't be datamined, only found in game (LibraryCard). Source:
  wago.tools DB2 CSVs for build 1.60.1.71309 (`wowf`), read 2026-12-05.
  Casting it away from one fails with "Requires Library." (LibraryCard, Westfall, 2026-12-05).
  It worked in Stormwind at 51.7, 74.5 (map 1453; subzone "The Canals", not "Mage Quarter";
  LibraryCard, 2026-12-05).
- Classic spell IDs (rank 1) still name the same spells, e.g. 20217 Kings; names should
  still come from `C_Spell.GetSpellName` so other client languages work.
- Forever characters have surnames, and `UnitFullName("player")` returns the surname as its
  second value (where retail returns the realm). BagBrother keys Forever characters as
  "Name Surname" under the ruleset ("PvE", "PvP", "RP-PvE", "Harcore" [sic]) instead of a
  realm, and saves each one's equipped items in `BrotherBags[ruleset][owner].equip[1..19]`
  (BagBrother 12.1.16 `core/api/owners.lua`, `core/features/caching.lua`, and our own
  SavedVariables, 2026-12-07; DressCode reads it).
- The Valor family quests start from items dropped by four Forever-only Duskwood mobs: Lost
  Stalker 272260 (Ira's Dagger 281143, quest 96137), Lost Knight 272291 (Grant's Shield 281147,
  79362), Lost Watcher 272273 (Merrick's Bow 281142, 96138), Lost Defender 272284 (Silvia's
  Sword 281145, 79363); "The Valor Family" itself is 96139. Polestar's Codex lists them as
  ordinary NPCs with 37/26/23/17 spawn points, not as rares, so rare alerts (Polestar's,
  Forever++'s) never fire for them (Polestar_QuestDB and Polestar_Codex 0.4.5, read
  2026-12-10). Their classification in game not checked yet. Matching their NPC ID from
  `UnitGUID` on nameplate/mouseover/target works: LostAndFound alerted on one right away
  (seen by the player, 2026-12-10). Its secure button with `type` "macro" and
  `/targetexact <NPC name>` targeted the mob when clicked out of combat (2026-12-10; in
  combat not tried).
