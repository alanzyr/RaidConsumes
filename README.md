# Raid Consumes

An addon for World of Warcraft: Forever. It puts the consumables your class brings to a raid on one bar, shows how many of each you carry, and lets you use them with a click, also in combat.

The bar is shown in raids. Outside raids it stays out of the way, unless you ask it to remind you when something is running low.

![The bar of a Retribution Paladin: one icon per kind of consumable, with the number carried and the time left of each buff](images/bar.png)

*An illustration of the bar, drawn from the addon's own layout. The number at the bottom of an icon is how many you carry; the time at the top is how long its buff still lasts.*

## What it does

- **One icon per kind of consumable.** All flasks share one icon, all food shares one, Dark Rune and Demonic Rune share one, and so on. The number on the icon is everything you carry of that kind, and a click uses the first one in the list that you have. The tooltip shows the number of each.
- **Every class.** Each class starts out with its own list, and the list follows your talent tree when the addon can tell which one you are in. You can tick any kind on or off per character.
- **Timers.** Each icon shows how long the buff of that consumable still lasts on you. The time turns orange when it is running out (under 5 minutes, or the number you set) and red in the last minute.
- **Reminders.** Per group (flasks, elixirs, food, potions, other) you set a number. Outside raids the bar then shows only the icons that are down to that number or fewer, under the line "Running low - time to restock".

  ![The reminder outside a raid](images/reminder.png)

  *A screenshot from the game: the reminder, with nearly everything at 0.*

- **Rogues** get one poison button on the bar: left-click the main hand, right-click the off hand, with the time left on each weapon. Hold the mouse over it for a list of poisons.
- **Shamans** get an imbue button on the bar that casts the weapon imbue you picked and shows the time left.
- **Goblin Sapper Charge** is only shown to characters with Engineering 205 or more.

## Install

Copy the folder `RaidConsumes` into `World of Warcraft\_forever_\Interface\AddOns` and restart the game.

## Use

Click the minimap button, or type `/rcons settings`, for the settings window. It has these tabs:

- **Settings**: size of the bar, icons per row, and the reminders.
- **Consumables**: every kind the addon knows, the items in it, how many you carry, and a tick box that puts the kind on the bar. The talent tree is chosen here too.
- **Poisons** (rogues) and **Imbue** (shamans): the weapon buttons.

| Settings | Consumables |
| --- | --- |
| ![The Settings tab: size of the bar, icons per row and the reminders](images/settings.png) | ![The Consumables tab: every kind with its items, how many you carry and a tick box](images/consumables.png) |

| Poisons (rogues) | Imbue (shamans) |
| --- | --- |
| ![The Poisons tab: the poison of each hand](images/poisons.png) | ![The Imbue tab: the weapon imbue the button casts](images/imbue.png) |

*Screenshots from the game, taken on a paladin: the line at the bottom of the last two says that this character does not get that button.*

Left-click an icon to use the item. For weapon oils and stones, left-click is the main hand and right-click the off hand. Shift-drag any icon to move the bar.

| Command | What it does |
| --- | --- |
| `/rcons` | Show or hide the bar by hand, wherever you are |
| `/rcons settings` | The settings window |
| `/rcons all` | Every consumable, or only what you carry |
| `/rcons when instance \| group \| always` | Where the bar is shown: inside a raid instance, in a raid group, or always |
| `/rcons row <number>` | Icons per row |
| `/rcons scale <number>` | Size of the bar, 1 is normal |
| `/rcons reset` | Put the bar back in the middle of the screen |
| `/rcons minimap` | Show or hide the minimap button |
| `/rcons spec` | Which talent tree the addon found for you, and how |

## Good to know

- **In combat** the numbers, colours and cooldowns follow along, but the game does not let an addon show, hide or move clickable buttons then. Icons that appear, disappear or change item do so when combat ends.
- **The lists per class and talent tree are a first guess.** Tick what you use on the Consumables tab.
- **Early version.** The item lists come from data for WoW Forever and have not all been checked in the game. If an icon does nothing or shows the wrong item, please open an issue with the name of the item.

## Author

alanzyr
