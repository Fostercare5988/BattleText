# BattleText

Your own fight as text that scrolls up beside your character, for World of
Warcraft 1.12.1: hits on you on the left, your hits on the right, notices
above, and a few short alerts.

## Features

- **Hits on you and your hits**: melee, spells and damage over time, each kind
  of miss, heals with the healer's name, falling and the other environment
  damage, interrupts (`Interrupt! [Fireball]`, `Interrupted [Frostbolt]`) and
  your dispels (`Dispel! [Polymorph]`, `Dispel failed`). Spell damage takes its school's colour, player names their class
  colour, and a spell's icon shows beside its line (a spell the game gives a
  placeholder icon, such as a fire weapon's Fire Strike, takes its school's).
- **Partial effects**: absorbed, blocked, resisted, crushing and glancing, and
  the overheal in `<>`. A heal over time that healed nothing is not shown, nor
  (unless you untick it) a heal that healed nothing.
- **Crits pop** in the middle of their area and shake there.
- **Merging**: like lines within 0.3 s become one line, such as
  `350 [3 Hits, 1 Crit]`.
- **Notices**: buffs and debuffs gained, stacks gained and lost, faded,
  entering and leaving combat, power gained or drained, combo points, honor,
  reputation, skill-ups, XP, killing blows, extra attacks (`Sword
  Specialization!`), resurrections with the caster's name, and gear worn down
  by a spell.
- **Loot, money, creature emotes and your enemy target's buffs** (off until
  you tick them): `+2 [Linen Cloth]` for items you loot, receive or make, from
  the quality you choose; the money you gain, in coins; what creatures and
  bosses do; `+[Blessing of Protection] (Halfwit)` when your hostile target
  gains a buff.
- **Alerts**: Windfury! (when a Windfury Totem gives you an extra attack), Low
  Health! and Low Mana! (at the share you choose), Clearcasting! (mage, shaman
  and druid), and the ready alerts (Riposte!, Overpower!, Revenge!, Execute! and
  the like) the moment the spell can
  be used on your target, only for spells you know (a window that opens
  during the spell's cooldown shows when the cooldown ends).
- **Cooldowns ready** (off until you tick it): "Vanish ready!" when one of your
  spells, trinkets or potions comes off a cooldown of 3 seconds or more (you
  choose the seconds). A spell hidden in notices says nothing.
- **Areas your way**: make areas of your own, name them, and give each area
  (the three too) its path (straight up, straight down, an arc to either side,
  or in place), side, height, speed, font, text size, outline and
  transparency; crits pop in the middle or scroll with the rest.
- **Each line your way**: every kind of line (your melee hit, a dodge on you,
  +Combat, Low Health! and some 60 more) can be switched off, sent to another
  area, given its own text (`%a` amount, `%s` spell, `%n` name), colour, size
  and crit size, or made to pop like a crit.
- **Numbers**: separate minimums for damage, heals and power; plain, grouped
  (12,345) or short (12K) numbers; overkill; each partial effect on or off.
- **Collect ticks**: damage over time, heals over time and power gains of one
  spell collect for the seconds you choose and show as one line. A spell can
  have its own seconds, never merge, or show under another name (on its
  notices too).
- **Triggers**: lines of your own. Pick when: an aura gained (or reaching a
  number of stacks) or fading, on you or your target; your or your target's
  health or power falling below a share; a spell lighting up (Overpower,
  Riposte, Revenge); a spell you cast; your target starting a cast; a crit
  of at least a number; a dodge, parry or block of yours, or your attack
  dodged or parried. Then what shows: text, colour, size, area, pop and a
  sound, and whether only in combat. A new target already low shows at once.
- **Sounds**: any kind of line and any trigger can play one of 13 game sounds
  (raid warning, ready check, bells, gong and more).
- **Profiles**: named sets of every setting on the account. Switch, copy,
  rename, reset, and move one to another account as a line of text (Export,
  then Import there).
- **Hidden spells**: a list of spells whose lines never show, everywhere or
  only in your hits, hits on you or notices. Type a name (part of one works:
  `Totem`) or a spell ID, or pick from the spells you have seen since you
  logged in. It starts with Strength of Earth, Stoneskin, Healing Stream, Mana
  Spring, Lightning Shield, Judgement of Wisdom and Vigor.

The game moves and fades the text itself (animation groups), so no addon code
runs between messages.

## Settings

`/bt`, the minimap button, or Game Menu > AddOn Options > BattleText. Five
short pages:

- **Show battle text**: everything on or off; `/bt on` and `/bt off` do the same.
- **BattleText**: the text size, scroll speed, font (Inter Bold or one of the
  game's four) and spell icons; **Move text areas** (drag a handle to move an
  area, right-click it to put it back) and **Test** (`/bt test`); a button for
  each tab of the BattleText window: Lines, Areas, Hidden spells, Spells,
  Triggers and Profiles (also `/bt lines`, `/bt areas`, `/bt filters`,
  `/bt spells`, `/bt triggers`, `/bt profiles`); the minimap button (click it
  to turn battle text on or off, move the areas or test; right-click it for the
  settings; drag it round the minimap).
- **Alerts**: a switch for each, the Low Health! and Low Mana! shares,
  Cooldowns ready and the shortest cooldown that says ready.
- **Hits**: hits on you and your hits by melee, spells, damage over time,
  misses, heals and heals over time.
- **Numbers**: hide damage, heals and power below the sizes you choose; number
  style; overkill; hide full overheals; collect ticks; merge like lines or
  show each at once; each partial effect.
- **Notices**: each kind (buffs and debuffs, combat, power, combo points, all
  mana gains, extra attacks and more, XP and skill-ups, honor and reputation,
  killing blows, loot and its smallest quality, money, creature emotes, your
  enemy target's buffs).

The game's own damage numbers are the game's "Show damage" setting.

## What it calls

ClassicAPI only: the combat log (`COMBAT_LOG_EVENT`,
`CombatLogGetCurrentEventInfo`, `CombatLogAddFilter`), animation groups,
`SetFormattedText` (the game writes each line's numbers), `strcmputf8i`,
`C_Spell.IsSpellReactiveReady`, `C_Spell.GetSpellCooldown`,
`C_Spell.GetSpellTexture`, `GetSpellBaseCooldown`, `UNIT_SPELLCAST_SUCCEEDED`,
`GetItemCooldown`, `GetItemIcon`, `C_Item.GetItemQualityByID`,
`GetCoinTextureString`, `PlaySoundFile`, `UnitAffectingCombat`, `MenuUtil`,
`GetPlayerInfoByGUID`, `C_ClassColor.GetClassColor`, `PLAYER_IN_COMBAT_CHANGED`,
`FACTION_STANDING_CHANGED`, `UNIT_POWER_UPDATE`, `RegisterUnitEvent`,
`C_Timer.After` and the Settings window. NamPower: `GetSpellIdCooldown`, which
ties a trinket's or potion's spell to its item. SuperWoW and UnitXP are not
used. Loot is read from the game's own chat lines: no event names the item.

The client has one combat log filter. BattleText sets it to you at login, so
the fights of others never reach any addon's `COMBAT_LOG_EVENT`. An addon that
needs every event listens to `COMBAT_LOG_EVENT_UNFILTERED`, which the filter
does not touch.

## Requirements

- World of Warcraft 1.12.1 (build 5875).
- [ClassicAPI](https://github.com/brues-code/ClassicAPI).
- [NamPower](https://github.com/brues-code/nampower).

## Install or update

1. With WoW closed, download `BattleText.zip` from the
   [latest release](https://github.com/Fostercare5988/BattleText/releases/latest).
2. Extract it into `Interface/AddOns`, so the TOC is at
   `Interface/AddOns/BattleText/BattleText.toc`.
