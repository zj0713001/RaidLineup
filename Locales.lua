--[[
    RaidSpot - Locales.lua
    所有界面、提示、菜单文本。简中原文，其他语言默认英文。
    新增语言：复制一个表，改表头，并在 LOCALES 里登记。
]]

local RS = RaidSpot or {}
RaidSpot = RS

local zhCN = {
    ADDON_NAME = "团队编排",
    CHAT_PREFIX = "|cff00ccff团队编排|r ",

    ROLE_LABEL = { TANK = "坦克", HEALER = "治疗", DAMAGER = "输出", NONE = "无" },
    ROLE_NONE_TOOLTIP = "无职责",
    GROUP_LABEL = "小队 %d",
    GROUP_FORMAT = "小队 %s",
    EMPTY_SLOT = "空位 %d",
    DRAG_HINT = "拖动换小队",

    NUMBER_UNITS = {
        { 1e8, "%.2f亿" },
        { 1e4, "%.2f万" },
    },
    ABBREV_OPTIONS = {
        { breakpoint = 100000000, abbreviation = "SECOND_NUMBER_CAP_NO_SPACE", significandDivisor = 1000000, fractionDivisor = 100, abbreviationIsGlobal = true },
        { breakpoint = 10000, abbreviation = "FIRST_NUMBER_CAP_NO_SPACE", significandDivisor = 100, fractionDivisor = 100, abbreviationIsGlobal = true },
        { breakpoint = 1, abbreviation = "", significandDivisor = 1, fractionDivisor = 1, abbreviationIsGlobal = false },
    },

    MAIN_HPS = "主显示为 HPS",
    MAIN_DPS = "主显示为 DPS",
    NO_ROLE_DPS = "未分配职责，主显示为 DPS",
    OFFLINE = "离线",
    TOOLTIP_DRAG_HINT = "拖到空位即可移动，拖到人身上则交换位置",
    TOOLTIP_LAST_BOSS = "上一场 Boss：%s",
    TOOLTIP_LAST = "上一场：%s",
    NONE_WORD = "暂无",
    BOSS_FALLBACK = "Boss",

    MENU_INSPECT = "观察",
    MENU_WHISPER = "密语",
    MENU_TRADE = "交易",
    MENU_OPEN = "团队编排",

    MINIMAP_HIDE_MSG = "小地图按钮已隐藏，输入 /rlineup 可以重新打开面板。输入 /rlineup button 可恢复按钮。",
    MINIMAP_LMB = "左键：打开 / 关闭",
    MINIMAP_DRAG = "拖动：移动按钮",
    MINIMAP_RMB = "右键：隐藏按钮",

    TITLE_COUNT = "团队编排  %d人",
    TITLE_COUNT_DEBUG = "团队编排  %d人  |cffff8844调试|r",
    SUB_DEBUG_LOCK = "调试：模拟没有团长或助理权限，不能拖动",
    SUB_DEBUG = "调试模拟  ·  上一场：%s    同队拖动可改顺序",
    SUB_SOLO = "未组队    ·  /rlineup debug 可模拟团队",
    LEADER = "团长",
    ASSISTANT = "助理",
    MEMBER = "成员",
    SUB_PARTY_ONLY = "小队模式不能调整小队，转成团队后可拖动",
    SUB_NO_PERMISSION = "没有团长或助理权限，不能拖动",
    SUB_COMBAT = "战斗中不能拖动",
    SUB_BOSS_LINE = "%s：%s    输出 DPS / 治疗 HPS",
    LABEL_LAST = "上一场",
    LABEL_RECENT = "最近一场",
    NO_PREVIOUS_BOSS = "暂无上一场 Boss",

    SIM_PLAYER = "玩家",
    SIM_BOSS = "调试首领",
    DEBUG_SAVED_IN_RAID = "调试已记下。当前在团队中，仍显示真实名单；离队后才会模拟。",
    DEBUG_ON = "调试已开启：模拟团队，拖动不会改动真实小队。再输入 /rlineup debug 关闭。",
    DEBUG_OFF = "调试已关闭",
    DEBUG_LOCK_ON = "调试：模拟没有团长或助理权限",
    DEBUG_LOCK_OFF = "调试：模拟团长权限",

    ERR_SIM_LOCK = "调试：正在模拟没有团长或助理权限",
    ERR_NEED_RAID = "需要在团队中",
    ERR_COMBAT = "战斗中不能换小队",
    ERR_NO_PERMISSION = "没有团长或助理权限，不能拖动",
    ERR_MEMBER_MISSING = "找不到这个队员",
    ERR_BAD_GROUP = "目标小队无效",
    ERR_OTHER_IN_COMBAT = "对方正在战斗",
    ERR_MEMBER_LEFT = "队员已经离队",
    ERR_SWAP_TARGET_LEFT = "交换对象已经离队",
    ERR_GROUP_FULL = "目标小队已满",
    ERR_SWAP_FAILED = "交换失败",
    ERR_NO_BRIDGE = "无法在队内换位：至少需要另一个小队有一名在线队友作为中转",
    ERR_GROUP_FULL_SWAP = "目标小队已满，拖到某个人身上可以交换",
    ERR_MOVE_FAILED = "换位失败",

    STATS_UNAVAILABLE = "伤害统计不可用",
    STATS_DISABLED_HINT = "请在选项 > 高级选项中开启伤害统计",
    BOSS_UNKNOWN_NAME = "上一场 Boss",
    STATS_NO_SOURCE = "没有读到个人统计",
    LAST_ENCOUNTER = "上一场",
    STATS_NOT_RECORDED = "还没有上一场 Boss 的伤害统计",
    SLASH_CONFIG_HELP = "拖动标题栏移动窗口。右键小地图按钮可以隐藏按钮，/rlineup 重新打开。",
    SYNC_LOCKED_WAIT = "当前聊天被锁定，位置同步会在脱战后重试。",
    SYNC_FAILED = "位置同步发送失败（错误代码 %s）",
    DIAG_NO_METER = "C_DamageMeter 不存在",
    DIAG_NO_SOURCES = "sources 里没有可读的行",
}

local enUS = {
    ADDON_NAME = "Raid Lineup",
    CHAT_PREFIX = "|cff00ccffRaid Lineup|r ",

    ROLE_LABEL = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS", NONE = "None" },
    ROLE_NONE_TOOLTIP = "No role",
    GROUP_LABEL = "Group %d",
    GROUP_FORMAT = "Group %s",
    EMPTY_SLOT = "Empty %d",
    DRAG_HINT = "Drag to regroup",

    NUMBER_UNITS = {
        { 1e9, "%.2fB" },
        { 1e6, "%.2fM" },
        { 1e3, "%.1fK" },
    },
    ABBREV_OPTIONS = {
        { breakpoint = 1000000000, abbreviation = "B", significandDivisor = 10000000, fractionDivisor = 100, abbreviationIsGlobal = false },
        { breakpoint = 1000000, abbreviation = "M", significandDivisor = 10000, fractionDivisor = 100, abbreviationIsGlobal = false },
        { breakpoint = 1000, abbreviation = "K", significandDivisor = 10, fractionDivisor = 100, abbreviationIsGlobal = false },
        { breakpoint = 1, abbreviation = "", significandDivisor = 1, fractionDivisor = 1, abbreviationIsGlobal = false },
    },

    MAIN_HPS = "Showing HPS",
    MAIN_DPS = "Showing DPS",
    NO_ROLE_DPS = "No role set, showing DPS",
    OFFLINE = "Offline",
    TOOLTIP_DRAG_HINT = "Drop on an empty slot to move, or on a player to swap",
    TOOLTIP_LAST_BOSS = "Last boss: %s",
    TOOLTIP_LAST = "Last: %s",
    NONE_WORD = "None",
    BOSS_FALLBACK = "Boss",

    MENU_INSPECT = "Inspect",
    MENU_WHISPER = "Whisper",
    MENU_TRADE = "Trade",
    MENU_OPEN = "Raid Lineup",

    MINIMAP_HIDE_MSG = "Minimap button hidden. Type /rlineup to open the panel, or /rlineup button to restore the button.",
    MINIMAP_LMB = "Left-click: Open / Close",
    MINIMAP_DRAG = "Drag: Move button",
    MINIMAP_RMB = "Right-click: Hide button",

    TITLE_COUNT = "Raid Lineup  %d players",
    TITLE_COUNT_DEBUG = "Raid Lineup  %d  |cffff8844DEBUG|r",
    SUB_DEBUG_LOCK = "Debug: simulating no leader/assistant permission",
    SUB_DEBUG = "Debug  ·  Last: %s    Same-group drag reorders",
    SUB_SOLO = "Solo    ·  /rlineup debug for a simulated raid",
    LEADER = "Leader",
    ASSISTANT = "Assistant",
    MEMBER = "Member",
    SUB_PARTY_ONLY = "Party mode can't move subgroups — convert to raid to drag",
    SUB_NO_PERMISSION = "Leader or assistant permission required to drag",
    SUB_COMBAT = "Can't drag in combat",
    SUB_BOSS_LINE = "%s: %s    Damage DPS / Healing HPS",
    LABEL_LAST = "Last",
    LABEL_RECENT = "Recent",
    NO_PREVIOUS_BOSS = "No previous boss yet",

    SIM_PLAYER = "Player",
    SIM_BOSS = "Debug Boss",
    SIM_NAMES = {
        "Aurelia", "Cinder", "Dusk", "Hawk", "Brakka", "Linden", "Kestrel", "Thunder",
        "Vigil", "Vex", "Liora", "Frost", "Feral", "Rook", "Sable", "Bramble", "Newbie",
    },
    DEBUG_SAVED_IN_RAID = "Debug enabled. You're in a raid, so the real roster is still shown; simulation starts after leaving the group.",
    DEBUG_ON = "Debug enabled: simulated roster — dragging won't touch your real raid. Type /rlineup debug again to turn it off.",
    DEBUG_OFF = "Debug off",
    DEBUG_LOCK_ON = "Debug: simulating no leader/assistant permission",
    DEBUG_LOCK_OFF = "Debug: simulating raid leader permission",

    ERR_SIM_LOCK = "Debug: simulating no leader/assistant permission",
    ERR_NEED_RAID = "Must be in a raid",
    ERR_COMBAT = "Can't move players in combat",
    ERR_NO_PERMISSION = "Leader or assistant permission required to drag",
    ERR_MEMBER_MISSING = "Player not found",
    ERR_BAD_GROUP = "Invalid target group",
    ERR_OTHER_IN_COMBAT = "That player is in combat",
    ERR_MEMBER_LEFT = "Player has left the group",
    ERR_SWAP_TARGET_LEFT = "Swap target has left the group",
    ERR_GROUP_FULL = "Target group is full",
    ERR_SWAP_FAILED = "Swap failed",
    ERR_NO_BRIDGE = "Can't swap in this group: need an online player in another group as a bridge",
    ERR_GROUP_FULL_SWAP = "Target group is full — drop on a player to swap",
    ERR_MOVE_FAILED = "Move failed",

    STATS_UNAVAILABLE = "Damage meter unavailable",
    STATS_DISABLED_HINT = "Enable the damage meter in Options > Advanced",
    BOSS_UNKNOWN_NAME = "Last boss",
    STATS_NO_SOURCE = "No personal stats found",
    LAST_ENCOUNTER = "Last fight",
    STATS_NOT_RECORDED = "No damage stats saved for the last boss yet",
    SLASH_CONFIG_HELP = "Drag the title bar to move the window. Right-click the minimap button to hide it; /rlineup reopens the panel.",
    SYNC_LOCKED_WAIT = "Chat is locked; position sync will retry after combat.",
    SYNC_FAILED = "Position sync failed (error %s)",
    DIAG_NO_METER = "C_DamageMeter is not available",
    DIAG_NO_SOURCES = "No readable rows in sources",
}

local LOCALES = {
    zhCN = zhCN,
    enUS = enUS,
}

RS.LOCALES = LOCALES
local locale = GetLocale and GetLocale() or "enUS"
RS.LOCALE = locale
RS.L = LOCALES[locale] or enUS
