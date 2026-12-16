# Raid Consumes

An addon for World of Warcraft: Forever. It puts the consumables your class brings to a raid on one bar, shows how many of each you carry, and lets you use them with a click, including in combat.

The bar is shown in raids. Outside raids it is hidden, unless you ask it to remind you when something is running low.

![The bar of a Retribution Paladin: one icon per kind of consumable, with the number carried and the time left of each buff](images/bar.png)

*An illustration of the bar, drawn from the addon's own layout. The number at the bottom of an icon is how many you carry; the time at the top is how long its buff still lasts.*

## What it does

Each kind of consumable has one icon. All flasks share one, all food shares one, and Dark Rune and Demonic Rune share one. The number on the icon is everything you carry of that kind, and a click uses the first one in the list that you have. The tooltip shows the number of each.

Every class starts out with its own list. The list follows your talent tree when the addon can tell which one you are in, and you can tick any kind on or off per character.

An icon also shows how long the buff of that consumable still lasts on you. The time turns orange when it is running out (under 5 minutes, or the number you set) and red in the last minute.

For reminders you set a number per group: flasks, elixirs, food, potions and other. One tick box above the groups turns every reminder off at once; the groups keep their settings. Outside raids the bar then shows only the icons that are down to that number or fewer, under the line "Running low - time to restock".

![The reminder outside a raid](images/reminder.png)

*A screenshot from the game: the reminder, with nearly everything at 0.*

Rogues get one poison button on the bar. Left-click puts poison on the main hand and right-click on the off hand, and the button shows the time left on each weapon. Hold the mouse over it for a list of poisons.

Shamans get an imbue button on the bar that casts the weapon imbue you picked and shows the time left, and next to it a Water Shield button that casts Water Shield and shows how long the shield lasts. A tick box on the Imbue tab turns the Water Shield button off.

The poison button and the imbue button are shown everywhere, so that you can keep your weapons up outside raids too; the consumables join them in a raid. A tick box in the settings puts them back to raids only.

Goblin Sapper Charge is only shown to characters with Engineering 205 or more, and target dummies to characters with Engineering 85 or more.

Thrown explosives are two icons: Dynamite (Dense Dynamite, SAF-T Clever Dynamite) and Grenade or bomb, the ones that also stun (Thorium Grenade, Iron Grenade, Dark Iron Bomb and their EZ-Thro versions). All seven jujus can be picked. None of these is on a class's starting list: tick them in the Consumables tab.

## Install

Install it from CurseForge.

To install it by hand, download this repository as a ZIP, unpack it into `World of Warcraft\_forever_\Interface\AddOns`, rename the folder to `RaidConsumes` and restart the game.

## Use

Click the minimap button, or type `/rcons settings`, for the settings window. It has four tabs.

Settings holds the size of the bar, the icons per row and the reminders. Consumables lists every kind the addon knows with the items in it, how many you carry, and a tick box that puts the kind on the bar; the talent tree is chosen there too. Poisons is for rogues and Imbue for shamans, and each sets up that class's weapon button.

| Settings | Consumables |
| --- | --- |
| ![The Settings tab: size of the bar, icons per row and the reminders](images/settings.png) | ![The Consumables tab: every kind with its items, how many you carry and a tick box](images/consumables.png) |

| Poisons (rogues) | Imbue (shamans) |
| --- | --- |
| ![The Poisons tab: the poison of each hand](images/poisons.png) | ![The Imbue tab: the weapon imbue the button casts](images/imbue.png) |

*Screenshots from the game, taken on a paladin: the line at the bottom of the last two says that this character does not get that button.*

Right-click an icon to use the item. For weapon oils and stones, left-click is the main hand and right-click the off hand.

Shift-left-click an icon while the auction house is open to search it for that item.

The bar is locked in place. To move it, hold Shift and drag an icon with the left button. Or untick "Lock the bar" on the Settings tab or type `/rcons lock`. A green cover then lies over the bar: drag it where you want the bar, and right-click it to lock the bar again.

| Command | What it does |
| --- | --- |
| `/rcons` | Show or hide the bar by hand, wherever you are |
| `/rcons settings` | The settings window |
| `/rcons all` | Every consumable, or only what you carry |
| `/rcons when instance \| group \| always` | Where the bar is shown: inside a raid instance, in a raid group, or always |
| `/rcons row <number>` | Icons per row |
| `/rcons scale <number>` | Size of the bar, 1 is normal |
| `/rcons buffed [minutes]` | Hide an icon while its buff is on you, until that many minutes are left |
| `/rcons combat` | Hide the bar while you are in combat, or keep it |
| `/rcons lock` | Lock the bar where it is, or unlock it to drag it |
| `/rcons reset` | Put the bar back in the middle of the screen |
| `/rcons minimap` | Show or hide the minimap button |
| `/rcons spec` | Which talent tree the addon found for you, and how |
| `/rcons help` | The list of commands in the chat window, with what each is set to now |

`/raidconsumes` works in place of `/rcons`.

## Good to know

In combat the numbers, colours and cooldowns keep updating, but the game does not let an addon show, hide or move clickable buttons then. Icons that appear, disappear or change item do so when combat ends.

The Settings tab can hide the icon of a consumable while its buff is on you. The icon comes back when the buff has the number of minutes left that you choose.

If you do not use consumables in a fight, the Settings tab has a tick box that hides the bar while you are in combat.

The lists per class and talent tree are a first guess. Tick what you use on the Consumables tab.

This is an early version. The item lists come from data for WoW Forever and have not all been checked in the game. If an icon does nothing or shows the wrong item, please open an issue with the name of the item.

## Author

alanzyr
