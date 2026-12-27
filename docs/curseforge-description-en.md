# RaidLineup

A compact five-slot raid roster editor for **World of Warcraft Retail**.

RaidLineup gives raid leaders and assistants a clean view of every subgroup and lets them reorganize players with drag and drop.

## Features

- Five fixed slots per subgroup, with empty slots kept visible.
- Class colour, role icon, equipped item level, and specialization on hover.
- Last-boss DPS / HPS read from the built-in Blizzard damage meter and saved per character.
- Real drag-and-drop moves and swaps: same-group swaps change the actual raid roster (using a three-way `SwapRaidSubgroup` bridge), not just the addon display.
- Order sharing with other RaidLineup clients in the raid.
- Optional DandersFrames header-order integration.
- Simplified Chinese and English UI.
- Built-in simulated roster for trying the interface safely.

## Usage

- Click the minimap button or type `/rlineup` to open the window.
- Raid leaders / assistants can also right-click their own unit frame and choose **RaidLineup**.
- Drag a player onto another player to swap them, or onto an empty slot to move them.
- Moving requires raid-leader or assistant permission and must be done out of combat.

An in-group swap needs one online player in another subgroup as a temporary bridge. The game has no direct API to assign a player to an in-group slot.

## Slash commands

| Command | Description |
| --- | --- |
| `/rlineup` | Toggle the window |
| `/rlineup button` | Restore the minimap button |
| `/rlineup reset` | Reset the window position |
| `/rlineup debug` | Toggle the simulated roster |
| `/rlineup sync` | Print sync status and resend the current order |
| `/rlineup meter` | Print damage-meter diagnostics |

World of Warcraft is a trademark of Blizzard Entertainment. This addon is not affiliated with or endorsed by Blizzard Entertainment.
