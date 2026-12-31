# Buffsmith

**Buffs and consumables, without the scavenger hunt.**<br>_Sometimes the real raid mechanic is getting the Mage to press Arcane Intellect._

[![Retail](https://img.shields.io/badge/retail-supported-4c9a7a?style=flat-square)](https://www.curseforge.com/wow/addons/buffsmith) [![WoW Forever](https://img.shields.io/badge/wow%20forever-supported-4c9a7a?style=flat-square)](https://www.curseforge.com/wow/addons/buffsmith) [![Release](https://img.shields.io/github/v/release/consecrated-hammer/Buffsmith?style=flat-square&color=4c9a7a&label=release)](https://github.com/consecrated-hammer/Buffsmith/releases) [![License](https://img.shields.io/badge/license-GPL--3.0-4c9a7a?style=flat-square)](https://github.com/consecrated-hammer/Buffsmith/blob/main/LICENSE.txt)

[![Discord](https://img.shields.io/badge/discord-join-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/z3xKxRygDc) [![GitHub](https://img.shields.io/badge/github-source-6e7681?style=flat-square&logo=github&logoColor=white)](https://github.com/consecrated-hammer/Buffsmith) [![Buy Me a Coffee](https://img.shields.io/badge/buy%20me%20a%20coffee-support-FFDD00?style=flat-square&logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/consecratedhammer)

Questions, bugs or ideas? Come say hi on the [Consecrated Hammer Discord](https://discord.gg/z3xKxRygDc). Bug reports go in `#bug-reports`, or you can open a [GitHub issue](https://github.com/consecrated-hammer/Buffsmith/issues).

---

Buffsmith shows the self-buffs, party buffs and consumables you're missing as a small bar of clickable icons. If something needs attention, it appears. Once it's sorted, it gets out of the way.

## What it does

- **Missing self-buffs**, picked up from your spellbook. Buffs shorter than a minute are listed but start switched off, so things like seals don't nag you.
- **Rogue poisons** on Retail, with separate lethal and non-lethal reminders.
  Each spec remembers the last poison you successfully applied in each group,
  including casts from your action bars. Only learned poisons are offered.
  Any active poison in a group satisfies that reminder until it nears expiry.
  On WoW Forever, poison items appear under Weapon enhancements and coat a
  bare main-hand weapon first, then a bare off-hand weapon. Buffsmith remembers
  flyout choices for each hand and leaves existing coatings in place. These
  item actions pause in combat.
- **Consumables from your bags**, like food, flasks, elixirs, scrolls and weapon enhancements. Drinks and other items that give a timed buff, such as the Keg of Thunderbrew, go under **Other buffs**. Hover a consumable to see your other choices, and whichever you use becomes the new default.
  On Forever, Camp Chair appears when Camp Benefits is missing. Camp Tent
  appears when its Boosted Rest lockout is missing. Both use Other buffs and
  respect item cooldowns and your ignored items.
- **Party buffs.** Buffs you can give to your target, party or pet show up too, and grey out when the game can tell the player is out of range.
  Hover an icon to see who it will be cast on. Under **Tooltips**, enable
  **Show spell descriptions** to include Blizzard's explanation of the spell.
  Descriptions start off; **Show bar tooltips** controls the whole tooltip.
  Food and other bag items show what they give you, like the Well Fed buff;
  **Show item effects** turns that off.
- **Party coverage reminders.** When someone's missing a buff another class in the party could give, an icon says so. Clicking it reports it in chat; it never casts anything.
  On Forever, a party member is only listed after Buffsmith sees a buff
  attributed to them during the current group session. Untrained spells aren't
  assumed from class or level. Blood Pact also requires the pet that supplied it.
  If the client omits the caster, that buff cannot establish availability.
- **Read Leyline.** On Forever, characters who know the racial see it when health
  or mana is below 50% and it is off cooldown. Change its threshold on the Buffs
  page. The reminder uses the normal bar and Next buff key, with the same combat,
  death, flight-path, rested-area and meal rules.
- **Innervate prompt.** Druids get a separate icon for each party member who
  uses mana, or each healer on Retail, where Innervate only works on healers.
  Set **Watch** to **Myself only** to follow your own mana instead.
  Icons stay hidden until someone runs low, then appear, in combat too. Raise
  **Idle opacity** to keep them visible. A hidden icon can still be clicked, so
  place it away from where you click. Clicking one leaves cat or
  bear form first, and a key casts on your first choice. Healers come first,
  then casters, then everyone else with mana, or pick someone under **Buffs >
  Innervate**. On Forever it inspects nearby party members out of combat to see
  their talents. With CheckMark 1.6.0 or later installed, its marking window lets
  you choose who goes first whenever it asks you to mark the party. WoW hides party mana from addons, so Buffsmith can't tell who
  is lowest or ignore an early click. Starts on for Forever, off for Retail.
- **Tracking.** Find Herbs, Find Minerals and other tracking spells can sit on the bar until you turn them on. Gathering tracking starts ticked, class and racial tracking start off.
- **One key for the lot.** Bind **Next buff key** in the game's key bindings and press it to work down the bar one missing buff at a time.
- **Optional thank-you.** Buffsmith can whisper, say, post in party or emote a thanks when someone buffs you. It's off by default.
  **Skip party and raid members** in Thank You settings only skips identified
  group casters. It starts off. Unknown-caster emotes keep following their own
  setting, even when group thanks are skipped. Loading screens and zone
  changes pause thanks while the aura list settles for one second. Existing
  buffs and full aura snapshots become the baseline; new buffs afterward can
  trigger thanks normally. If the client omits the caster's unit token,
  Buffsmith also tries the aura's caster GUID and resolves a matching unit or
  player name. This runs automatically when Thank You is enabled; restricted
  or missing identity data can still prevent a directed reply. Name-based
  emotes depend on the client resolving the player and can become general
  emotes if that player is no longer available.

When you bind the Next buff key through `/buffsmith` → **Key Bindings**, a
mouse-wheel key that already controls camera zoom reveals **Also zoom in** or
**Also zoom out**. Tick it to keep that camera action as well as using the next buff
key. The option starts off and appears only for a detected camera binding;
Buffsmith checks the chosen key's camera command instead of assuming wheel direction.
Clearing or replacing the wheel binding restores the captured camera command.
Camera choices are saved separately for account bindings and each character's
character-specific bindings.
Existing Buffsmith wheel bindings whose original action was already replaced
need to be bound to camera zoom first, then selected again in Buffsmith.

The next buff key, the shared wheel and left-clicked icons recheck readiness
before casting. Readable cooldowns and normal casts outside WoW's current
`SpellQueueWindow` suppress the press without moving to the next buff; channels
and eating/drinking also pause casts. One attempted spell is held through the
short native queue window so repeated input doesn't replace it. This doesn't
create an addon cast queue: timers never cast, and a later key press is still
needed. Buffsmith only reads the queue setting. Unknown or restricted readiness
data preserves native input, so this reduces avoidable errors rather than
silencing every possible game error.

Icons show native cooldown sweeps when timing is readable. If the last used
action leaves the reminder list while cooling down, its icon stays as a
non-casting cooldown display until the cooldown ends. Later unrelated global
cooldowns, including druid form changes, do not bring that old spell icon back. This also applies to
Read Leyline; it does not put a cooling ability into the Next buff key. Cooldowns
use the icon sweep without a separate cooldown text row. There's no casting
or channeling line. Native queue timing stays internal and has no text row.
While eating or drinking, one informational aura icon replaces the food
reminder in its usual slot. It has a duration sweep/countdown when readable,
no action highlight and no alternative-food flyout. The normal food reminder
returns if you stop before gaining the benefit; a satisfied food buff hides the
slot even if you are still eating. There is no persistent Well Fed icon or tick.
Meal progress can remain visible after consuming your last bag item. The Food
category toggle controls this display. Clicking the progress icon does nothing,
and casting stays paused until eating/drinking actually ends.
Unrelated casts don't reveal an otherwise empty bar. Normal visibility, death,
flight-path and rested-area exclusions apply. Recovery abilities such as Read
Leyline are only actionable when ready; ready consumable alternatives keep their
existing selection rules. `/buffsmith debug` reports the latest input decision
and blocked-press count.

The Consumables page lists supported items you own, including those the client
currently marks unavailable. This can happen during travel or other use
restrictions. These items remain configurable but stay out of cast choices until
a readiness update finds them usable. Cooldown and usability events refresh
cached choices without scanning bags or tooltips; readable cooldown expiry also
schedules a shared wakeup, even if no item is currently offered. Diagnostics distinguish discovered
bag contents from currently usable choices. Forever camp benefits and lockouts
are kept separate from consumed-item buffs; an old camp mapping cannot satisfy
a food reminder. Saved food mappings positively identified as class buffs are
also ignored, including localized names and ranked Thorns. Unrecognised legacy
food effects remain intact; the debug report shows retained/ignored mappings. New food-effect learning requires a Well Fed signal, so an
unrelated class buff arriving during eating cannot replace the food timer.

On **Consumables**, use the **Click only** column beside **Remind below** and
**When to show** for any category you want the **Next buff key** to skip.
Reminders for that category still appear under the usual conditions. Click the
icon or a flyout item to use it. All categories are included in the key by
default.

The drag handle stays at a fixed top-left corner while icons, cooldowns and
status rows come and go. The grid grows right and down from there. Dragging the
live bar or on-screen preview saves the same fixed corner. The settings preview has its own position. The changing-size grid no
longer clamps itself back onto the screen, since that would move the handle;
a bar that is clearly off-screen offers a Reset position prompt once its grip
is unreachable. Nothing moves without confirmation. Not now silences that
position for this session; Don't show again disables the warning until you
re-enable Warn when bar is off-screen under Appearance. Checks wait until
combat ends. Use `reset position` at any time outside combat to bring it back.

**Skip PvP-flagged players** is on by default under
**Buffs → Targets**. It filters explicit target, party and pet recipients while
you're unflagged, checks flags again on input, and skips recipients whose flags
can't be read. Self buffs still work. Turning the option off restores previous
recipient selection; already flagged players can buff normally. Guarded external
buff buttons disarm securely on combat entry and rearm after combat. This doesn't
toggle your PvP setting or control a spell's area effects, other addons or manual
casts outside Buffsmith.

**Match rank to their level** is on by default under **Buffs → Targets**, on
Forever only. A buff lands only when its spell level is within 10 of the
recipient's, so Buffsmith casts the highest rank they can take and skips buffs
with no rank low enough. Your own buffs, and anyone whose level can't be read,
get your best rank. Turning it off always casts your best rank.

Party-coverage tooltips rotate through twelve playful provider hints, such as
“Skyward and Mira might have a little magic to spare.” Every line keeps all
eligible names and uncertainty about current availability. A clicked report
uses that hint and retains its existing three-second rate limit. Reports still
require a click; very long reports are shortened to fit the chat byte limit.

Reminders and bound buff actions pause on flight paths and refresh when you
land. Shared wheel zoom still works while there are no usable buff actions.

Thank You cancels pending replies when combat starts or the feature is turned
off. After combat or an unreadable aura snapshot, it quietly refreshes its
baseline. Unknown-caster emotes on Forever use the configured delay and batch
together, with the first queued reply starting the delay. Discovering the caster
later does not send another thanks. Attribution
expires after five seconds. Friendly player nameplates can help the client
identify a caster. When one appears, Buffsmith retries unresolved new buffs
within that original window, using fresh aura source data or a matching caster
GUID. It never guesses from nearby players or changes your nameplate settings.
A pending general emote can become directed; a sent reply is final. `/buffsmith debug` includes up to twelve recent
decisions saved locally, without caster names, so they remain available after
logout. An accepted emote API call still needs an in-game delivery check.

## Getting started

Install, then type `/buffsmith` (or `/bs`) for settings. **Show live preview**, at the top of Appearance, Buffs and Consumables, draws sample icons in a separate preview, so you can check the layout without removing your buffs. Drag it near a settings edge to snap it alongside, or drag away to detach. Visibility > Settings window has **Snap preview to settings**. The settings preview keeps its own position and closes with settings; `/buffsmith preview` with settings closed still lets you place the real bar.

**Appearance → Icon style** changes the look of the bar, its flyouts and
Innervate: Soft, Thin, Pixel, Dark, Class colour or Bold.
With Masque enabled, choose **Masque** there and pick
the ready bar's skin in `/msq`. Its flyouts and preview share the skin.
Faded health and mana recovery reminders keep their built-in art.

On the bar:

- **Left-click** an icon to cast the buff or use the item.
- **Right-click** to dismiss it until you change zones.
- **Shift-right-click** to ignore it for good. Ignored buffs and consumables are listed on the **Ignored** page, where you can bring them back.

Switching a reminder off in settings keeps the row there so you can switch it
back on. Reminders already excluded in 1.16.0 are still under **Ignored**
after updating.

Right-click the minimap button or the drag handle for a quick menu: settings, **Show bar**, **Show drag handle** and **Rescan bags**. If you'd rather it went straight to settings, change **Minimap right-click** on Visibility. The search box at the top of the settings window finds any setting by name.

## Settings

The core pages are **Buffs**, **Consumables**, **Key Bindings**, **Appearance**,
**Tooltips**, **Thank You**, **Ignored** and **Visibility**. Buffs has three tabs:
**Reminders** for self-buffs and thresholds, **Targets** for recipients and party
coverage, and **Tracking** for your tracking spells. **Show food after standing still** is
on Consumables.

**Theme**, at the bottom of the settings window, has twelve looks to choose from, or **Random**. On WoW Forever it starts matched to your race.

Search finds dynamic buff and bag-item rows, reminder thresholds, ignored entries
and the Next buff key. Settings that depend on a disabled feature stay searchable;
selecting one highlights its enabling switch. Thank You only shows controls for
the selected delivery channel, with a local sample under Message. Reminder lists
label their time-left sliders. Each reset names its scope. Appearance preserves
bar position, Visibility preserves the shared window/minimap preferences, and
Consumables preserves your preferred and ignored items. All existing saved keys
and values remain compatible; no settings migration is needed.

On Forever, **Consumables > Travel reminders** lets you opt into checks for
Carrot on a Stick, Mithril Spurs and Riding Skill gloves while mounted.
**Gift of Galloping expiry** shows in the last 24 hours of the active buff.
The reminders appear on the Buffsmith bar.

## Commands

| Command | What it does |
| --- | --- |
| `/buffsmith` or `/bs` | Open settings |
| `/buffsmith toggle` | Show or hide the bar |
| `/buffsmith lock` / `unlock` | Hide or show the drag handle |
| `/buffsmith reset position` | Move the bar back to the centre |
| `/buffsmith preview` | Show or hide the on-screen preview |
| `/buffsmith scan` | Rescan your bags for consumables |

Every Consecrated Hammer addon also has `help`, `version`, `about`, `debug`, `startup`, `minimap`, `reset settings` and `quiz`.

## Combat

By default the bar only shows out of combat. Visibility can be set to **Always**, **Never**, or any mix of **In combat**, **Out of combat**, **Solo**, **In a party** and **In a raid group**.

If you do keep it up in combat, it stays as it was when combat started. Buffsmith deals with protected buttons, and WoW gets rather particular about addons rearranging those mid-fight, so nothing is rescanned or rearranged until combat ends.

## Limits

- Reminders and consumable choices stay hidden while you're dead or a ghost.
- **Tracking on WoW Forever is one at a time.** The game only allows one tracking type there, so you pick which one Buffsmith offers. Selecting a different one puts it on the bar so a click swaps over.
- **Thank-you needs a known caster.** If the game doesn't say who buffed you, Buffsmith won't guess. On WoW Forever that happens more often, and there's an optional untargeted emote for it.
- **A stronger buff wins.** If the game rejects a buff because you already have a stronger one, Buffsmith hides it until you change zones instead of asking again.

## Licence

GPL v3, see [LICENSE.txt](https://github.com/consecrated-hammer/Buffsmith/blob/main/LICENSE.txt). Buffsmith is its own code; it doesn't copy code or data from other buff addons.

## Development

Two TOCs ship in one addon folder: `Buffsmith.toc` for Retail (`120107`) and
`Buffsmith_Camelot.toc` for WoW Forever (`16001`).

WoW runs Lua 5.1, so that is what the checks use:

```sh
docker run --rm -v "$PWD:/addon:ro" -w /addon nickblah/lua:5.1-alpine sh -lc \
  'find /addon -name "*.lua" -print0 | xargs -0 -n1 luac -p \
   && for t in tests/test_*.lua; do lua $t || exit 1; done'
```

`tools/stage_addon.py` copies a runtime-only folder into a client's `AddOns`
directory for local testing.

Hunter aspects on Forever share one reminder family: Hawk, Monkey, Beast,
Cheetah, Pack and Wild. Only learned spells are listed, and any active member
satisfies the family, including aspects excluded from reminders. With no aspect
active, Hawk has priority if learned and enabled; otherwise Monkey is next.
Exclude unwanted choices under Buffs to change which aspect is offered. Missing
aspects are checked again after resurrection; Buffsmith never switches them
automatically.

## Tracking preferences

Buffs > Tracking saves each tracking type for this character by default. Tick
**Shared** beside a tracker to use its account preference across characters.
Changing that type back to character scope preserves your current preference;
other characters keep their own choices. Older account choices are retained
and used when you enable sharing. Other Buffsmith settings keep their existing
scope.

A character with only one tracking type is offered it automatically, including
Find Minerals for a new miner. Explicit Off preferences still take priority.
On Forever, several eligible trackers require an explicit choice; the latest
choice wins when shared and character preferences overlap. Choosing a local
tracker does not disable another shared tracker for your alts. An active
selected tracker needs no reminder.

**Reset character tracking** clears only this character's tracking choices,
including types it no longer knows. Shared preferences and scope settings stay
intact. Ignoring/restoring a tracker uses its chosen scope.

### Update reminders

Visibility > Updates > **Update reminders** tells you when another party, raid
or guild member has a newer stable release. One chat reminder per login names
the newer version and yours, with a pointer to CurseForge. Recent newer versions
are remembered for up to 72 hours. This uses hidden addon messages, not a direct
CurseForge check. Turning it off stops version sharing and reminders. Development,
alpha, beta and test builds neither announce themselves nor show reminders.

### Forever paladin blessings

Buffs > Paladin Blessings has separate priority lists for yourself and each
recipient class. Expand a class and use the arrows beside each buff to reorder learned blessings.
BS works down the list and offers the first missing blessing you know, accounting
for blessings from other paladins. Wisdom is never offered to warriors or rogues.
Default orders favour Might for melee, Wisdom for casters and hunters, and Kings
for druids. Newly learned spells appear automatically; custom orders are retained
and new spells append to them. Default orders adapt as spells are learned.

Open **Assignments** on the Druid row to set the preferred blessing for each
build and turn on **Match Druid blessings to talents**. Matching is off by
default. The default assignments are Wisdom for Balance or Restoration, Might
for Feral damage, and Kings for Feral tanks. Buffsmith inspects nearby Druids
outside combat. It uses the Druid priority list when an assignment can't be
used, talents are unclear, or you choose **Use Druid priority**.

Keep my active blessing starts on: your own blessing is renewed instead of
replaced. Turn it off to allow a higher-priority replacement. If caster attribution
is unavailable, BS waits rather than risk replacing an existing blessing.
Automatic selection can be turned off to choose one learned blessing manually.
Existing ignored spells stay ignored; restore them on Ignored or use Reset blessing
priorities to re-enable blessings. Resetting does not change your other settings.

Righteous Fury has a separate reminder checkbox on this tab once learned. It starts
off because it increases threat; enable it when tanking. Neither these settings
nor the reminder casts automatically. Retail and other classes retain their existing
buff behaviour.

### Forever rogue, druid and shaman controls

Forever rogues get Buffs > Poisons, also linked from Weapon enhancements.
Choose Automatic, Off or an owned usable poison for each hand. Existing per-hand
preferences carry forward. Unavailable choices stay visible with a reason;
Wait for it is the default. Use another available poison allows a ready fallback
without replacing your saved preference. A blocked main hand never blocks a
ready off hand. Existing coatings, including oils and stones, are kept until
they expire. Each click targets one weapon, and the weapon category remains the
master switch. Reset poison choices preserves other weapon preferences, ignored
items and the poison reminder switch.

Forever druids get Buffs > Druid Buffs with independent Mark and Thorns recipient
settings, shown only when learned. They inherit existing Targets settings and
remain limited by those global switches. Reminder enable flags and thresholds
stay shared with Reminders, so changing one page updates the same saved setting.
Thorns can cover Everyone, Assigned tanks or Nobody in the party. Assigned tanks
uses explicit group roles/main-tank assignments only; without one, select a
friendly target deliberately. Pets and yourself have separate choices. Reset
restores recipient defaults from current Targets settings while preserving
ignored spells and renewal thresholds.

Forever shamans get Buffs > Shields. Preferred shield lists learned shields;
Keep my active shield starts on and renews your current shield. Turn it off to
allow replacement with the preferred shield. Existing group preferences and
ignored shields are preserved. Reset shield choices affects only shield choice
and the keep-active preference. Weapon imbues are outside this change.

Retail retains its existing buff and poison models. Native role availability,
layout and secure casts still require in-game acceptance after staging.

### When to show each reminder

Each consumable category and owned item has a When to show selector on the same
row as its reminder controls. Custom rules expand below; effective inherited
rules are explained in the selector tooltip. Buffs and tracking have their own selectors under
Buffs > Reminders / Tracking; paladin blessings and Righteous Fury use their
existing Paladin Blessings tab. Choices are Always, Dungeons and raids, Ready
checks only, and Custom. Individual items can Use category settings; the effective
inherited rule is shown and follows later category edits. Item overrides may
choose different locations, but cannot enable a disabled category or bypass
recipient, death, travel, rested-area, cooldown or combat restrictions.

Custom rules combine Open world, Dungeons, Raids and Battlegrounds / arenas with
an optional ready-check requirement. Locations and the ready condition must both
match. Ready checks allow reminders for 15 seconds from the check's start, then
refresh the bar and next-buff key. Leaving the group clears the window. Unknown
location information never satisfies a restricted location rule.

Existing installations start with Always to preserve availability. New installs
use dungeon/raid reminders for food, flasks, elixirs/other buffs and scrolls;
class buffs, tracking and weapon enhancements remain Always. Known Forever camp
chairs/tents get explicit Always overrides so camping remains available outdoors.
Existing users can choose Apply recommended display rules in Reminders or
Consumables. It resets display rules only, including individual overrides, while
preserving enabled flags, preferences, recipients, layout, thresholds and ignored
entries. Ordinary page resets do not reset these display rules.

Rules filter reminder offers, next-buff candidates, retained cooldown icons and
prepared actions. They do not introduce automatic casts or in-combat aura scans.
