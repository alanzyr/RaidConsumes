# Raid Consumes

## 0.27.0

- The bags are counted only when the game says they changed. Before, every item of the bar was counted again for each buff, cooldown and change of gear.
- Fewer frame spikes. The bar counted your bags and read your buffs again every time the game told of a change, which in a raid is many times a second. It now does each of those at most five times a second.
- The rogue's poison button and the shaman's imbue button no longer react when somebody else in the raid changes gear, only when you do.
- The bar no longer reacts when the game reads up on items that are not on it, as it does all the time for other addons.

## 0.26.0

- The food icon follows the Well Fed buff by its name, so its timer shows for any food, also one the addon does not list.
- The food icon is off the bar while you are Well Fed and comes back when the buff is gone. With "Hide a buffed icon until" ticked it comes back at the minutes chosen there, like the other icons.

## 0.25.0

- A right-click on an icon now uses the item. A left-click no longer does, so a stray click does not drink a flask. Weapon oils and stones, the rogue's poison button and the shaman's imbue and Water Shield buttons are as before: left-click the main hand, right-click the off hand, or left-click to cast.
- Shift-left-click an icon while the auction house is open to search it for that item: the sort you carry, or else the first of its kind. Outside a raid the bar shows what runs low, which is what you are there to buy.
- Hold Shift and drag an icon with the left button to move the bar, also while it is locked. Not in combat.
- Pick which item an icon shows and uses first: click it in the list on the Consumables tab (it turns gold; click again to undo). With Greater Strength picked, the strength icon shows it instead of Elixir of the Grizzly when you carry none, and uses it first when you carry both. Saved per character.
- After an update a small window says what is new, until you press OK. `/rcons news` shows it again.
- New kinds to tick on the Consumables tab: Potion of Demon Slaying, Potion of Beast Slaying, Potion of Elemental Purging, Oil of Immolation, and "Physical damage +1" (Elixir of Minor Force and Bogling Root on one icon).
- Major Discolored Healing Potion is on the healing potion icon, after Major Healing Potion.

## 0.24.0

- Shamans get a Water Shield button on the bar, in the cell after the imbue button. A click casts Water Shield, and the button shows how long the shield on you lasts: a red edge and a mark when you have none, orange in its last minute. It is shown where the imbue button is shown.
- The tick box "A Water Shield button on the bar" on the Imbue tab turns it off. Only shamans see the tick box.

## 0.23.0

- New setting: "Hide a buffed icon until ... minutes are left". When it is ticked, the icon of a consumable leaves the bar once its buff is on you, and comes back when the buff has the number of minutes left that you typed in (5 to begin with). It is off until you tick it. `/rcons buffed` turns it on and off, `/rcons buffed 10` sets the minutes.
- The game lets no clickable icon appear or disappear in combat, so an icon you use in a fight goes when the fight ends, and a buff that runs low in a fight gets its icon back when the fight ends.

## 0.22.0

- Shadow Oil and Frost Oil are part of the "Weapon oil or stone" icon. They are first in the list, Shadow Oil before Frost Oil, so a click uses one of them when you carry it together with another oil or stone.

## 0.21.0

- The rogue's poison button and the shaman's imbue button are now shown everywhere, not only in raids. The consumables still appear when you enter a raid. To have the button in raids only, as before, untick "Always show the poison or imbue button" in the settings, or type `/rcons weapon`.

## 0.20.0

New consumables to pick in the Consumables tab. None of them is on a class's starting list, so tick the ones you want.

- **Dynamite.** One icon for the explosives that only do damage: Dense Dynamite and SAF-T Clever Dynamite.
- **Grenade or bomb.** One icon for the explosives that also stun: Thorium Grenade, EZ-Thro Thorium Grenade, Dark Iron Bomb, EZ-Thro Dark Bomb and Iron Grenade. A click uses the first one in that order that you carry.
- **Target dummy.** Masterwork, Advanced and plain Target Dummy share one icon. It is shown to characters with Engineering 85 or more.
- **Jujus.** Juju Guile, Juju Ember, Juju Chill, Juju Flurry and Juju Escape join Juju Power. Juju Might is still part of the Attack Power elixir icon.

The timers on the five new jujus look for the Classic buffs. If a timer does not show after you use one, please report it.

## 0.19.0

- One tick box in the settings turns every "running low" reminder off.

## 0.18.0

- The bar can be locked. Unlocked, you move it by dragging a cover over it; shift-drag is gone.
