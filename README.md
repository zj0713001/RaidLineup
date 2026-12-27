# RaidLineup · 团队编排

![RaidLineup](docs/banner.png)

[English](#english) · [中文](#中文)

RaidLineup is a compact five-slot raid roster editor for **World of Warcraft Retail**. It gives raid leaders and assistants a clear view of every subgroup, and lets them move players around with drag and drop.

一款面向**魔兽世界正式服**的五格小队名单编排插件。团长和助理可以在一个窗口里看清每个小队的职责、装等和上一场 Boss 数据，并直接拖动换位。

---

## English

### Features

- **Five-slot subgroups** — every subgroup shows five fixed slots; empty slots stay visible so you can plan the whole group at a glance.
- **At-a-glance information** — class colour, role icon, equipped item level, and specialization on the tooltip.
- **Last-boss DPS / HPS** — reads the Blizzard damage meter after an encounter and keeps a per-character snapshot of the last boss. No third-party meter is required.
- **Drag and drop** — drag a player onto another player to swap them; drag onto an empty slot to move them.
  - In-group swaps are **real raid-roster changes**, not just a local display: RaidLineup uses a three-way `SwapRaidSubgroup` bridge so the server roster itself changes for everyone.
  - Cross-group moves and swaps use the normal `SetRaidSubgroup` / `SwapRaidSubgroup` APIs.
- **Raid-wide order sharing** — the slot layout is sent to other RaidLineup clients in the raid with a compact addon message, so assistants see the same layout.
- **DandersFrames support** — when DandersFrames is loaded, RaidLineup pushes its order to the raid group headers.
- **Bilingual** — Simplified Chinese and English UI, following the game client language.
- **Debug / simulation mode** — a built-in fake 17-person roster lets you try the UI without touching the real raid.
- **Minimap button** — draggable; right-click the button to hide it.

### Installation

1. Download the release ZIP from the [Releases](../../releases) page.
2. Extract it to `World of Warcraft\_retail_\Interface\AddOns\` so the folder is `AddOns\RaidSpot\`.
3. Restart the game or type `/reload`.

The addon has no required dependencies. [DandersFrames](https://www.curseforge.com/wow/addons/danders-frames) is optional.

### Usage

- Click the **minimap button**, or type `/rlineup` (`/raidlineup` also works) to toggle the window.
- Raid leaders and assistants can also right-click their own unit frame and choose **RaidLineup**.
- Drag a player onto another player in the same or a different subgroup to swap them; drag onto an empty slot to move them.
- Only the raid leader or an assistant can move players, and moves must be made out of combat.

In-group swaps use a member of another subgroup as a temporary bridge. At least one online player from another subgroup is therefore required for an in-group swap (the game has no direct "put this player in slot N" API).

### Slash commands

| Command | Description |
| --- | --- |
| `/rlineup` or `/raidlineup` | Toggle the window |
| `/rlineup button` | Restore the minimap button |
| `/rlineup reset` | Reset the window to the centre of the screen |
| `/rlineup debug` | Toggle the simulated roster |
| `/rlineup debug on` / `debug off` | Turn the simulated roster on / off |
| `/rlineup debug lock` | Lock the simulated roster so it keeps showing |
| `/rlineup sync` | Print sync status and resend the current order |
| `/rlineup meter` | Print damage-meter diagnostics |
| `/rlineup config` | Show configuration help and open the window |

### Notes

- Item level and specialization are read through the game's inspection API, with a small rate-limited queue and a saved cache. A tooltip may show cached data until the next inspection finishes.
- Boss numbers come from Blizzard's built-in damage meter and are snapshotted when an encounter ends. Values that the game exposes as secret numbers are shown only as safe placeholders.
- The addon folder name and saved variable (`RaidSpotDB`) stay `RaidSpot` for compatibility with earlier test builds.
- Screenshot player names are blurred on purpose.

### Screenshots

![RaidLineup main window](docs/screenshot-main.png)

*The main window during a 28-player raid. Player names have been blurred for privacy.*

### Disclaimer

World of Warcraft is a trademark of Blizzard Entertainment. This addon is not affiliated with or endorsed by Blizzard Entertainment.

---

## 中文

### 功能

- **五格小队名单** — 每个小队固定显示 5 个槽位，空位也保留，方便提前看清整个小队的安排。
- **一眼看清信息** — 职业颜色、职责图标、当前装备等级，鼠标悬停还能看到专精。
- **上一场 Boss 的 DPS / HPS** — 读取暴雪内置伤害统计，按角色保存上一场 Boss 的快照，不需要装第三方伤害统计。
- **拖动换位** — 把人拖到另一个人身上是交换位置；拖到空位是移动。
  - 同小队换位会**真正修改游戏团队名单的位置**，不是只改本地显示：插件会借别的小队的在线成员做中转，连续三次 `SwapRaidSubgroup`，让服务器名单本身发生变化，其他人也看得到。
  - 跨小队移动和交换使用 `SetRaidSubgroup` / `SwapRaidSubgroup`。
- **团内同步顺序** — 通过紧凑的插件消息把槽位顺序发给团里其他 RaidLineup 客户端，助理看到的是同一套顺序。
- **支持 DandersFrames** — 检测到 DandersFrames 时，会把顺序写入它的团队框架分组标题。
- **中英双语** — 界面文字跟随游戏客户端语言。
- **调试 / 模拟模式** — 内置 17 人的假团队，可以在不碰真实团队的情况下试用界面。
- **小地图按钮** — 可拖动；右键按钮可以隐藏。

### 安装

1. 从 [Releases](../../releases) 页面下载发布 ZIP。
2. 解压到 `World of Warcraft\_retail_\Interface\AddOns\`，最终路径为 `AddOns\RaidSpot\`。
3. 重启游戏或输入 `/reload`。

没有必需的前置插件；[DandersFrames](https://www.curseforge.com/wow/addons/danders-frames) 为可选。

### 使用

- 点击**小地图按钮**，或输入 `/rlineup`（`/raidlineup` 也可以）开关窗口。
- 团长或助理也可以右键自己的头像，在菜单里选择 **团队编排**。
- 把玩家拖到同队或别队的玩家身上即可交换位置；拖到空位即可移动。
- 只有团长或助理可以移动玩家，而且必须在脱战状态下操作。

同小队换位需要从其他小队借一名在线成员做中转。如果全团只有一个小队，就没有中转可用（游戏本身没有“把某个人放到本队第 N 位”的直接接口）。

### 命令

| 命令 | 说明 |
| --- | --- |
| `/rlineup` 或 `/raidlineup` | 开关窗口 |
| `/rlineup button` | 重新显示小地图按钮 |
| `/rlineup reset` | 把窗口重置到屏幕中央 |
| `/rlineup debug` | 开关模拟团队 |
| `/rlineup debug on` / `debug off` | 打开 / 关闭模拟团队 |
| `/rlineup debug lock` | 锁定模拟团队，让它一直显示 |
| `/rlineup sync` | 输出同步状态并立即重发当前顺序 |
| `/rlineup meter` | 输出伤害统计诊断信息 |
| `/rlineup config` | 显示配置提示并打开窗口 |

### 注意

- 装等和专精通过游戏的观察接口获取，使用了限速队列和本地缓存；观察还没完成时，悬停提示可能暂时显示缓存数据。
- Boss 数据来自暴雪内置伤害统计，在战斗结束时保存快照；游戏以“秘密值”形式提供的数据只会显示安全占位符。
- 插件文件夹名和存档变量（`RaidSpotDB`）仍保留为 `RaidSpot`，以兼容之前的测试版本。
- 截图中的玩家名字已做模糊处理。

### 截图

![团队编排主界面](docs/screenshot-main.png)

*28 人团队中的主界面。为保护隐私，玩家名字已模糊处理。*

### 声明

《魔兽世界》是暴雪娱乐的商标。本插件与暴雪娱乐无关联，也未获其认可或支持。

---

## License / 许可

MIT License — see [LICENSE](LICENSE).
