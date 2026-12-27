--[[
    RaidSpot - Core.lua
    读取团队名单、上一场 Boss 的 DPS/HPS，并把拖动结果写成小队换位。

    12.0 之后战斗中的 C_DamageMeter 数值是机密值，不能比较、运算或存盘。
    所以统计只在脱战后读取；新入队、还没有上一场数据的人显示 "-"。
]]

local ADDON = ...

RaidSpot = RaidSpot or {}
local RS = RaidSpot
local L = RS.L

RS.ADDON = ADDON
RS.MAX_GROUPS = 8
RS.MAX_SLOTS = 5
local SYNC_PREFIX = "RaidSpot"

-- Light Damage 当前配置里的窗口色和字体，写死在插件里，避免依赖另一个插件的运行时。
RS.THEME = {
    title = { 0, 0, 0, 0.70 },
    bg = { 0, 0, 0, 0.80 },
    header = { 0, 0, 0, 0.55 },
    row = { 0.06, 0.06, 0.08, 0.55 },
    rowAlt = { 0.09, 0.09, 0.11, 0.45 },
    line = { 0.30, 0.30, 0.35, 0.40 },
    text = { 1, 1, 1, 0.93 },
    muted = { 0.55, 0.55, 0.55, 0.90 },
    dim = { 0.67, 0.67, 0.67, 0.90 },
    accent = { 0.00, 0.80, 1.00, 0.90 },
    dps = { 1.00, 0.82, 0.00 },
    hps = { 0.40, 1.00, 0.40 },
    warn = { 1.00, 0.45, 0.35 },
    font = "Fonts\\ARKai_T.ttf",
    barAlpha = 0.95,
}

RS.ROLE_LABEL = L.ROLE_LABEL

RS.ROLE_ORDER = { TANK = 1, HEALER = 2, DAMAGER = 3, NONE = 4 }

local DEFAULTS = {
    point = "CENTER",
    relPoint = "CENTER",
    x = 0,
    y = 40,
    scale = 1,
    minimap = { hide = false },
}

local function copyDefaults(dst, src)
    if type(dst) ~= "table" then dst = {} end
    for key, value in pairs(src) do
        if type(value) == "table" then
            dst[key] = copyDefaults(dst[key], value)
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
    return dst
end

function RS:ShortName(name)
    if type(name) ~= "string" or name == "" then return nil end
    local short = name:match("^([^%-]+)")
    return short ~= "" and short or name
end

function RS:FullName(name)
    if type(name) ~= "string" or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    local realm = GetRealmName()
    if realm and realm ~= "" then return name .. "-" .. realm end
    return name
end

function RS:NameKey(name)
    local short = self:ShortName(name)
    return short and short:lower() or nil
end

function RS:IsReadable(value)
    if type(value) == "nil" then return true end
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        return ok and accessible == true
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        return ok and not secret
    end
    return true
end

function RS:IsReadableTable(value)
    if type(value) ~= "table" then return self:IsReadable(value) end
    if type(canaccesstable) == "function" then
        local ok, accessible = pcall(canaccesstable, value)
        return ok and accessible == true
    end
    return self:IsReadable(value)
end

function RS:ReadField(container, key)
    if type(container) ~= "table" then return nil end
    local ok, value = pcall(function() return container[key] end)
    if not ok then return nil end
    -- 和 Light Damage 一样：表用 canaccesstable，普通值才用 canaccessvalue。
    if type(value) == "table" then
        if not self:IsReadableTable(value) then return nil end
        return value
    end
    if not self:IsReadable(value) then return nil end
    return value
end

function RS:ReadRaw(container, key)
    if type(container) ~= "table" then return nil end
    local ok, value = pcall(function() return container[key] end)
    if not ok or type(value) == "nil" then return nil end
    return value
end

function RS:FormatNumber(num)
    if type(num) ~= "number" then return "-" end
    local abs = math.abs(num)
    for _, unit in ipairs(L.NUMBER_UNITS) do
        if abs >= unit[1] then return string.format(unit[2], num / unit[1]) end
    end
    return string.format("%.0f", num)
end

function RS:FormatRate(num)
    if type(num) == "nil" then return "-" end
    if self:IsReadable(num) then
        if type(num) ~= "number" or num < 0 then return "-" end
        return self:FormatNumber(num)
    end
    if not self._abbrev then
        if CreateAbbreviateConfig then
            self._abbrev = { config = CreateAbbreviateConfig(L.ABBREV_OPTIONS) }
        end
    end
    if self._abbrev and AbbreviateNumbers then
        local ok, text = pcall(AbbreviateNumbers, num, self._abbrev)
        if ok then return text end
    end
    return num
end

function RS:ClassColor(classFile)
    local colors = RAID_CLASS_COLORS
    local color = classFile and colors and colors[classFile]
    if color then return color.r, color.g, color.b end
    return 0.8, 0.8, 0.8
end

function RS:RoleAtlas(role)
    if role == "TANK" then return "roleicon-tiny-tank" end
    if role == "HEALER" then return "roleicon-tiny-healer" end
    if role == "DAMAGER" then return "roleicon-tiny-dps" end
    return nil
end

function RS:IsSimulating()
    return self.debug == true and not IsInRaid()
end

function RS:HasRaidMovePermission()
    if self:IsSimulating() then return self._simLock ~= true end
    if not IsInRaid() then return false end
    local leader = UnitIsGroupLeader("player")
    local assistant = UnitIsGroupAssistant("player")
    if self:IsReadable(leader) and leader == true then return true end
    if self:IsReadable(assistant) and assistant == true then return true end
    return false
end

function RS:CanMoveRaid()
    if self:IsSimulating() then
        if self._simLock then return false, L.ERR_SIM_LOCK end
        return true
    end
    if not IsInRaid() then return false, L.ERR_NEED_RAID end
    if InCombatLockdown() then return false, L.ERR_COMBAT end
    if not self:HasRaidMovePermission() then
        return false, L.ERR_NO_PERMISSION
    end
    return true
end

-- 存档按角色分开：优先用角色 GUID 做键，读不到时退回 名字@服务器。
function RS:CharacterKey()
    local guid = UnitGUID("player")
    if type(guid) == "string" and guid ~= "" and self:IsReadable(guid) then return guid end
    local name = UnitName("player")
    local realm = GetRealmName()
    if type(name) == "string" and name ~= "" and type(realm) == "string" then
        return name .. "@" .. realm
    end
    return nil
end

function RS:SaveSlotOrder()
    if not self.db or type(self._slotOrder) ~= "table" then return end
    local data = self:CharacterData(true)
    if not data then return end
    local copy = {}
    for key, value in pairs(self._slotOrder) do
        if type(key) == "string" and type(value) == "number" then copy[key] = value end
    end
    data.slotOrder = copy
end

function RS:LoadSlotOrder()
    if self._slotOrder or self:IsSimulating() then return end
    local data = self:CharacterData(false)
    local saved = data and data.slotOrder
    if type(saved) ~= "table" then return end
    local copy = {}
    for key, value in pairs(saved) do
        if type(key) == "string" and type(value) == "number" then copy[key] = value end
    end
    self._slotOrder = copy
end

function RS:CharacterData(create)
    local db = self.db
    if type(db) ~= "table" then return nil end
    local key = self:CharacterKey()
    if not key then return nil end
    local all = db.characters
    if type(all) ~= "table" then
        if not create then return nil end
        all = {}
        db.characters = all
    end
    local data = all[key]
    if type(data) ~= "table" then
        if not create then return nil end
        data = {}
        all[key] = data
    end
    return data
end

function RS:GetRoster()
    if self:IsSimulating() then return self:BuildSimRoster() end
    local members = {}
    local byKey = {}
    local groups = {}
    for group = 1, self.MAX_GROUPS do groups[group] = {} end

    local inRaid = IsInRaid()
    local count = GetNumGroupMembers() or 0
    if not inRaid and not IsInGroup() then
        count = 1
    end

    if inRaid then
        for index = 1, count do
            local name, rank, subgroup, level, classDisplay, classFile, zone, online, isDead, role, isML, combatRole =
                GetRaidRosterInfo(index)
            if self:IsReadable(name) and type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT then
                subgroup = (self:IsReadable(subgroup) and type(subgroup) == "number") and subgroup or 1
                if subgroup < 1 or subgroup > self.MAX_GROUPS then subgroup = 1 end
                local lootRole = (self:IsReadable(role) and type(role) == "string" and role ~= "") and role or nil
                local combat = (self:IsReadable(combatRole) and type(combatRole) == "string" and combatRole ~= "" and combatRole ~= "NONE") and combatRole or nil
                local unit = "raid" .. index
                local specRole = UnitGroupRolesAssigned(unit)
                if not self:IsReadable(specRole) or specRole == "NONE" or specRole == "" then specRole = nil end
                local member = {
                    index = index,
                    unit = unit,
                    name = name,
                    fullName = self:FullName(name),
                    shortName = self:ShortName(name),
                    key = self:NameKey(name),
                    rank = (self:IsReadable(rank) and rank) or 0,
                    subgroup = subgroup,
                    level = (self:IsReadable(level) and level) or 0,
                    classFile = (self:IsReadable(classFile) and classFile) or nil,
                    classDisplay = (self:IsReadable(classDisplay) and classDisplay) or nil,
                    online = online ~= false,
                    isDead = isDead == true,
                    role = specRole or combat or "NONE",
                    lootRole = lootRole,
                    isPlayer = UnitIsUnit(unit, "player"),
                    guid = UnitGUID(unit),
                }
                members[#members + 1] = member
                if member.key then byKey[member.key] = member end
                local bucket = groups[member.subgroup]
                bucket[#bucket + 1] = member
            end
        end
    else
        local units = { "player" }
        if IsInGroup() then
            for index = 1, 4 do units[#units + 1] = "party" .. index end
        end
        for _, unit in ipairs(units) do
            if UnitExists(unit) then
                local name = GetUnitName(unit, true) or UnitName(unit)
                if self:IsReadable(name) and type(name) == "string" and name ~= "" then
                    local _, classFile = UnitClass(unit)
                    local role = UnitGroupRolesAssigned(unit)
                    if not self:IsReadable(role) or role == "NONE" then role = "NONE" end
                    local member = {
                        index = nil,
                        unit = unit,
                        name = name,
                        fullName = self:FullName(name),
                        shortName = self:ShortName(name),
                        key = self:NameKey(name),
                        rank = UnitIsGroupLeader(unit) and 2 or 0,
                        subgroup = 1,
                        classFile = classFile,
                        online = UnitIsConnected(unit) ~= false,
                        isDead = UnitIsDeadOrGhost(unit) == true,
                        role = role,
                        isPlayer = UnitIsUnit(unit, "player"),
                        guid = UnitGUID(unit),
                    }
                    members[#members + 1] = member
                    if member.key then byKey[member.key] = member end
                    groups[1][#groups[1] + 1] = member
                end
            end
        end
    end

    local roster = {
        inRaid = inRaid,
        inGroup = IsInGroup() or inRaid,
        count = #members,
        members = members,
        byKey = byKey,
        groups = groups,
    }

    if inRaid and self._slotOrder then
        local stale = false
        for _, member in ipairs(members) do
            if member.key then
                local value = self._slotOrder[member.key]
                if value then
                    local slot = value - member.subgroup * 10
                    if slot < 1 or slot > self.MAX_SLOTS then
                        stale = true
                        break
                    end
                end
            end
        end
        if stale then
            -- 别的团长/助理在游戏框体里换了分组：本地槽位顺序已经对不上游戏，
            -- 丢掉它，按游戏当前名单顺序重新建立，免得把新位置盖住。
            self._slotOrder = nil
            self:CaptureOrder(roster)
            self:SaveSlotOrder()
        end
    end

    for group = 1, self.MAX_GROUPS do
        self:SortGroupMembers(groups[group])
    end

    return roster
end

function RS:FindMember(roster, name)
    if not roster or not name then return nil end
    local key = self:NameKey(name)
    if key and roster.byKey[key] then return roster.byKey[key] end
    return nil
end

-- 上一场 Boss：战斗中不读数字。脱战后从已结束的会话里找最近一场遭遇战。
function RS:ReadLiveBossStats()
    if self:IsSimulating() then return self:BuildSimBoss() end
    local stats = {
        available = false,
        reason = nil,
        name = nil,
        duration = nil,
        sessionID = nil,
        byKey = {},
    }

    if not C_DamageMeter or not C_DamageMeter.GetAvailableCombatSessions then
        stats.reason = L.STATS_UNAVAILABLE
        return stats
    end
    if C_DamageMeter.IsDamageMeterAvailable then
        local ok, available = pcall(C_DamageMeter.IsDamageMeterAvailable)
        if ok and available == false then
            stats.reason = L.STATS_DISABLED_HINT
            return stats
        end
    end
    if InCombatLockdown() and self._boss and self._boss.available and next(self._boss.byKey) then
        return self._boss
    end

    local charData = self:CharacterData(false)
    local encounterID = charData and charData.lastEncounterID
    local encounterName = charData and charData.lastEncounterName
    local sessionTypes = Enum and Enum.DamageMeterSessionType
    local meterTypes = Enum and Enum.DamageMeterType
    local currentType = sessionTypes and sessionTypes.Current or nil
    stats.matched = encounterName ~= nil
    stats.name = encounterName or L.BOSS_UNKNOWN_NAME
    stats.encounterID = encounterID
    if not currentType or not C_DamageMeter.GetCombatSessionFromType then
        stats.reason = L.STATS_UNAVAILABLE
        return stats
    end

    local function sourceCount(sources)
        if type(sources) ~= "table" then return 0 end
        local count = #sources
        if count > 0 then return count end
        local reported = self:ReadField(sources, "n") or self:ReadField(sources, "numEntries")
        if type(reported) == "number" and reported > 0 then return reported end
        return 0
    end

    -- 只读暴雪当前的战斗会话；是否 Boss 战由 ENCOUNTER_END 标记（_bossPending）决定。
    -- 不再退回 Overall，否则会把小怪和全程混进来。
    local function readSources(meterType)
        if not meterTypes then return nil end
        local meter = meterTypes[meterType]
        if not meter then return nil end
        local ok, session = pcall(C_DamageMeter.GetCombatSessionFromType, currentType, meter)
        if not ok or type(session) ~= "table" or not self:IsReadableTable(session) then return nil end
        local sources = session.combatSources
        if type(sources) ~= "table" or not self:IsReadableTable(sources) then return nil end
        local duration = session.durationSeconds
        if type(duration) ~= "number" and C_DamageMeter.GetSessionDurationSeconds then
            local okDuration, value = pcall(C_DamageMeter.GetSessionDurationSeconds, currentType)
            if okDuration and type(value) == "number" then duration = value end
        end
        return sources, duration
    end

    local function absorb(sources, field, duration)
        if not sources then return end
        local seconds = (type(duration) == "number" and duration > 0 and duration) or stats.duration
        local count = sourceCount(sources)
        for index = 1, count do
            local source = sources[index]
            if type(source) == "table" and self:IsReadableTable(source) then
                -- 和 Light Damage 的 FillBarsFromAPI 一样直接读字段：
                -- 表本身可读即可，字段值可能是机密值，不能拿去做比较或运算。
                local name = source.name
                local nameReadable = self:IsReadable(name)
                if nameReadable and (type(name) ~= "string" or name == "") then nameReadable = false end
                if not nameReadable then
                    -- 机密名字：自己能用玩家名补上，其他队友没法匹配就跳过。
                    local localFlag = source.isLocalPlayer
                    if self:IsReadable(localFlag) and localFlag == true then
                        name = UnitName("player")
                    else
                        name = nil
                    end
                end
                if name then
                    local amount = source.amountPerSecond
                    local total = source.totalAmount
                    local amountReadable = self:IsReadable(amount)
                    local totalReadable = self:IsReadable(total)
                    local amountType = type(amount)
                    local value
                    if amountType ~= "nil" and (not amountReadable or amountType == "number") then
                        if not amountReadable then
                            -- 机密值原样保留，显示时交给 AbbreviateNumbers。
                            value = amount
                        elseif amount > 0 then
                            value = amount
                        end
                    end
                    if type(value) == "nil" and totalReadable and type(total) == "number"
                        and total > 0 and type(seconds) == "number" and seconds > 0 then
                        value = total / seconds
                    end
                    if type(value) ~= "nil" then
                        local classFile = source.classFilename
                        if not self:IsReadable(classFile) or type(classFile) ~= "string" then classFile = nil end
                        local keys = { self:NameKey(name), self:NameKey(self:FullName(name)) }
                        for _, key in ipairs(keys) do
                            if key then
                                local row = stats.byKey[key]
                                if not row then
                                    row = { name = name }
                                    stats.byKey[key] = row
                                end
                                row[field] = value
                                if classFile then row.classFile = classFile end
                            end
                        end
                    end
                end
            end
        end
    end

    local damageSources, damageDuration = readSources("DamageDone")
    local healSources, healDuration = readSources("HealingDone")
    if type(damageDuration) == "number" and damageDuration > 0 then stats.duration = damageDuration end
    absorb(damageSources, "dps", damageDuration)
    absorb(healSources, "hps", healDuration)
    local maxDps, maxHps = 0, 0
    for _, row in pairs(stats.byKey) do
        if self:IsReadable(row.dps) and type(row.dps) == "number" and row.dps > maxDps then maxDps = row.dps end
        if self:IsReadable(row.hps) and type(row.hps) == "number" and row.hps > maxHps then maxHps = row.hps end
    end
    stats.maxDps, stats.maxHps = maxDps, maxHps
    if next(stats.byKey) == nil then
        stats.available = false
        stats.reason = L.STATS_NO_SOURCE
    else
        stats.available = true
    end
    return stats
end

-- 和 Light Damage 的归档一样：暴雪伤害统计在重载/重登后会清空，所以脱战后
-- 把可读的那一场存进自己的存档，之后面板优先读实时会话，读不到再用存档。
function RS:SaveBossStats(stats)
    if not self.db or type(stats) ~= "table" or type(stats.byKey) ~= "table" then return end
    local copy = {
        name = type(stats.name) == "string" and stats.name or nil,
        duration = type(stats.duration) == "number" and stats.duration or nil,
        maxDps = type(stats.maxDps) == "number" and stats.maxDps or 0,
        maxHps = type(stats.maxHps) == "number" and stats.maxHps or 0,
        byKey = {},
        time = time(),
    }
    local any = false
    for key, row in pairs(stats.byKey) do
        local entry = {}
        if type(row.name) == "string" and self:IsReadable(row.name) then entry.name = row.name end
        if type(row.classFile) == "string" and self:IsReadable(row.classFile) then entry.classFile = row.classFile end
        for _, field in ipairs({ "dps", "hps" }) do
            local value = row[field]
            -- 只有可读的普通数值能存进 SavedVariables，机密值不能落盘。
            if type(value) == "number" and self:IsReadable(value) then
                entry[field] = value
                any = true
            end
        end
        if entry.dps ~= nil or entry.hps ~= nil then copy.byKey[key] = entry end
    end
    if not any then return end
    local data = self:CharacterData(true)
    if data then data.lastBossStats = copy end
end

function RS:LoadBossStats()
    local data = self:CharacterData(false)
    local saved = data and data.lastBossStats
    if type(saved) ~= "table" or type(saved.byKey) ~= "table" then return nil end
    if type(saved.name) ~= "string" then saved.name = L.LAST_ENCOUNTER end
    return {
        available = true,
        cached = true,
        name = saved.name,
        duration = saved.duration,
        byKey = saved.byKey,
        maxDps = saved.maxDps or 0,
        maxHps = saved.maxHps or 0,
        matched = true,
    }
end

function RS:GetLastBossStats()
    if self:IsSimulating() then return self:BuildSimBoss() end
    -- 只有 ENCOUNTER_END 之后、脱战前那次读取才算 Boss 战，并顺手存档。
    if self._bossPending and not InCombatLockdown() then
        local live = self:ReadLiveBossStats()
        if live and live.available then
            self:SaveBossStats(live)
            self._bossPending = nil
            return live
        end
    end
    local saved = self:LoadBossStats()
    if saved then return saved end
    local empty = { available = false, byKey = {}, maxDps = 0, maxHps = 0 }
    local charData = self:CharacterData(false)
    local encounterName = charData and charData.lastEncounterName
    if encounterName then
        empty.name = encounterName
        empty.reason = L.STATS_NOT_RECORDED
    else
        empty.reason = L.NO_PREVIOUS_BOSS
    end
    return empty
end

-- 脱战后即使面板没开也存一份上一场 Boss 的数据，重载后还能显示。
-- 只处理 ENCOUNTER_END 标记过的那一场，普通小怪战不会覆盖存档。
function RS:CaptureBossStats()
    if InCombatLockdown() or self:IsSimulating() then return false end
    if not self._bossPending then return false end
    local live = self:ReadLiveBossStats()
    if live and live.available then
        self:SaveBossStats(live)
        self._bossPending = nil
        return true
    end
    return false
end

function RS:StatsFor(member, boss)
    if not member or not boss or not boss.available or not boss.byKey then return nil end
    local keys = {
        member.key,
        self:NameKey(member.name),
        self:NameKey(member.fullName),
        self:NameKey(member.shortName),
    }
    for _, key in ipairs(keys) do
        if key and boss.byKey[key] then return boss.byKey[key] end
    end
    return nil
end

function RS:MetricText(member, boss)
    local row = self:StatsFor(member, boss)
    if not row then return "-", nil end
    if member.role == "HEALER" then
        return self:FormatRate(row.hps), "hps"
    end
    return self:FormatRate(row.dps), "dps"
end

-- 目标小队是 5 个固定槽位：拖到空位就占那个槽位，拖到人身上就和那个人换槽位。
function RS:MoveMember(member, targetGroup, swapWith, slot)
    if self:IsSimulating() then return self:MoveSimMember(member, targetGroup, swapWith, slot) end
    local ok, reason = self:CanMoveRaid()
    if not ok then return false, reason end
    if not member or not member.index then return false, L.ERR_MEMBER_MISSING end
    if type(targetGroup) ~= "number" or targetGroup < 1 or targetGroup > self.MAX_GROUPS then
        return false, L.ERR_BAD_GROUP
    end
    local function unitInCombat(unit)
        if not unit then return false end
        local ok, value = pcall(UnitAffectingCombat, unit)
        return ok and self:IsReadable(value) and value == true
    end
    if unitInCombat(member.unit) then return false, L.ERR_OTHER_IN_COMBAT end
    if swapWith and unitInCombat(swapWith.unit) then return false, L.ERR_OTHER_IN_COMBAT end

    local roster = self:GetRoster()
    local live = self:FindMember(roster, member.name)
    if not live or not live.index then return false, L.ERR_MEMBER_LEFT end
    if not self._slotOrder then self:CaptureOrder(roster) end

    local sourceGroup = live.subgroup or 1
    local other
    if swapWith then
        other = self:FindMember(roster, swapWith.name)
        if not other or not other.index then return false, L.ERR_SWAP_TARGET_LEFT end
        if other.key == live.key then return true end
        if other.subgroup ~= targetGroup then other = nil end
    end
    local targetSlots = self:GroupSlots(roster, targetGroup)

    if targetGroup == sourceGroup then
        if other then
            return self:SwapWithinGroup(live, other, roster)
        else
            if type(slot) ~= "number" or targetSlots[slot] then
                slot = nil
                for index = 1, self.MAX_SLOTS do
                    if not targetSlots[index] then slot = index break end
                end
            end
            if type(slot) ~= "number" then return false, L.ERR_GROUP_FULL end
            self._slotOrder[live.key] = sourceGroup * 10 + slot
        end
        -- 把全部小队都按当前面板顺序重写一次 DF 的 header，修正之前的顺序不一致。
        self:SaveSlotOrder()
        self:ReapplyFrameOrders()
        self:BroadcastOrderSnapshot()
        return true
    end

    if other then
        local sa, sb = self:SlotOf(live, sourceGroup), self:SlotOf(other, targetGroup)
        local swapped = pcall(SwapRaidSubgroup, live.index, other.index)
        if not swapped then return false, L.ERR_SWAP_FAILED end
        if sa and sb then
            self._slotOrder[live.key] = targetGroup * 10 + sb
            self._slotOrder[other.key] = sourceGroup * 10 + sa
        end
        -- 等 GROUP_ROSTER_UPDATE 把新分组送回来后再广播完整槽位。
        self:SaveSlotOrder()
        self._syncPendingBroadcast = true
        return true
    end

    if #(roster.groups[targetGroup] or {}) >= self.MAX_SLOTS then
        return false, L.ERR_GROUP_FULL_SWAP
    end
    if type(slot) ~= "number" or targetSlots[slot] then
        slot = nil
        for index = 1, self.MAX_SLOTS do
            if not targetSlots[index] then slot = index break end
        end
    end
    if type(slot) ~= "number" then
        return false, L.ERR_GROUP_FULL_SWAP
    end
    local moved = pcall(SetRaidSubgroup, live.index, targetGroup)
    if not moved then return false, L.ERR_MOVE_FAILED end
    self._slotOrder[live.key] = targetGroup * 10 + slot
    self:SaveSlotOrder()
    self._syncPendingBroadcast = true
    return true
end

-- 同小队换位没有直接 API。借另一个小队的在线成员做中转，连续三次 SwapRaidSubgroup：
-- A↔C、C↔B、A↔C，最后 A 和 B 就真的在游戏团队名单里互换位置（MRT 的同队换位也是这个办法）。
function RS:SwapWithinGroup(member, other, roster)
    local bridge
    for _, candidate in ipairs(roster.members) do
        if candidate.index and candidate.index ~= member.index and candidate.index ~= other.index
            and candidate.online ~= false and candidate.subgroup ~= member.subgroup
            and not candidate.isPlayer then
            bridge = candidate
            break
        end
    end
    if not bridge then return false, L.ERR_NO_BRIDGE end
    local ok = pcall(SwapRaidSubgroup, member.index, bridge.index)
    if ok then ok = pcall(SwapRaidSubgroup, bridge.index, other.index) end
    if ok then ok = pcall(SwapRaidSubgroup, member.index, bridge.index) end
    if not ok then return false, L.ERR_SWAP_FAILED end
    -- 记住交换前两人的位置，等 GROUP_ROSTER_UPDATE 到达并确认真的对调后，再按实际名单重建。
    local function position(rosterArg, group, key)
        local pos = 0
        for _, m in ipairs(rosterArg.members) do
            if m.subgroup == group then
                pos = pos + 1
                if m.key == key then return pos end
            end
        end
    end
    local group = member.subgroup
    self._slotOrder = nil
    self._awaitingSwapOrder = {
        group = group,
        a = member.key, b = other.key,
        pa = position(roster, group, member.key),
        pb = position(roster, group, other.key),
        at = GetTime(),
    }
    local data = self:CharacterData(true)
    if data then data.slotOrder = nil end
    return true
end

function RS:SlotOf(member, group)
    if not member or not member.key or not self._slotOrder then return nil end
    group = group or member.subgroup
    local value = self._slotOrder[member.key]
    if type(value) ~= "number" or type(group) ~= "number" then return nil end
    local slot = value - group * 10
    if slot >= 1 and slot <= self.MAX_SLOTS then return slot end
    return nil
end

-- 按槽位返回 1..5 的成员表，中间的空位是 nil；固定槽位就是靠这个保留的。
function RS:GroupSlots(roster, group)
    local slots, placed = {}, {}
    local ordered = self:OrderedGroup(roster, group)
    for _, member in ipairs(ordered) do
        local slot = self:SlotOf(member, group)
        if slot and not slots[slot] then
            slots[slot] = member
            placed[member] = true
        end
    end
    for _, member in ipairs(ordered) do
        if not placed[member] then
            for slot = 1, self.MAX_SLOTS do
                if not slots[slot] then
                    slots[slot] = member
                    placed[member] = true
                    break
                end
            end
        end
    end
    return slots
end

function RS:PushGroupOrder(group, roster)
    local keys = {}
    for _, member in ipairs(self:OrderedGroup(roster, group)) do
        if member.key then keys[#keys + 1] = member.key end
    end
    if #keys > 0 then return self:PushFrameOrder(group, keys, roster) end
    return false
end

function RS:OrderedKeys(group, roster, movingKey, beforeKey)
    local keys = {}
    for _, member in ipairs(self:OrderedGroup(roster, group)) do
        if member.key and member.key ~= movingKey then keys[#keys + 1] = member.key end
    end
    local insertAt = #keys + 1
    if beforeKey then
        for index, key in ipairs(keys) do
            if key == beforeKey then insertAt = index break end
        end
    end
    if movingKey then table.insert(keys, insertAt, movingKey) end
    return keys
end

function RS:SortGroupMembers(list)
    local order = self._slotOrder
    table.sort(list, function(a, b)
        if order and a.key and b.key then
            local sa, sb = order[a.key], order[b.key]
            if sa and sb and sa ~= sb then return sa < sb end
            if sa and not sb then return true end
            if sb and not sa then return false end
        end
        local ia, ib = a.index or 99, b.index or 99
        if ia ~= ib then return ia < ib end
        return (a.shortName or "") < (b.shortName or "")
    end)
    return list
end

function RS:OrderedGroup(roster, group)
    local members = {}
    for _, member in ipairs(roster.groups[group] or {}) do
        members[#members + 1] = member
    end
    return self:SortGroupMembers(members)
end

function RS:CaptureOrder(roster)
    self._slotOrder = {}
    for group = 1, self.MAX_GROUPS do
        local members = self:OrderedGroup(roster, group)
        for slot, member in ipairs(members) do
            if member.key then self._slotOrder[member.key] = group * 10 + slot end
        end
    end
end

function RS:ApplySlotOrder(group, keys)
    self._slotOrder = self._slotOrder or {}
    for slot, key in ipairs(keys) do
        if key then self._slotOrder[key] = group * 10 + slot end
    end
end

function RS:PlaceInGroup(member, targetGroup, beforeKey, roster)
    if not self._slotOrder then self:CaptureOrder(roster) end
    local keys = {}
    for _, other in ipairs(self:OrderedGroup(roster, targetGroup)) do
        if other.key and other.key ~= member.key then keys[#keys + 1] = other.key end
    end
    local insertAt = #keys + 1
    if beforeKey then
        for index, key in ipairs(keys) do
            if key == beforeKey then insertAt = index break end
        end
    end
    table.insert(keys, insertAt, member.key)
    self:ApplySlotOrder(targetGroup, keys)
    return keys
end

function RS:HeaderName(member)
    if member.isPlayer then
        local name = UnitName("player")
        if type(name) == "string" and name ~= "" then return name end
    end
    return member.name
end

function RS:PushFrameOrder(group, keys, roster)
    local DF = DandersFrames
    if not DF or not DF.raidSeparatedHeaders or InCombatLockdown() then return false end
    local header = DF.raidSeparatedHeaders[group]
    if not header or not header.SetAttribute then return false end
    local names = {}
    for _, key in ipairs(keys) do
        local member = roster.byKey[key]
        if member then names[#names + 1] = self:HeaderName(member) end
    end
    if #names == 0 then return false end
    local nameList = table.concat(names, ",")
    local ok = pcall(function()
        header:SetAttribute("groupBy", nil)
        header:SetAttribute("groupingOrder", nil)
        header:SetAttribute("groupFilter", nil)
        header:SetAttribute("roleFilter", nil)
        header:SetAttribute("strictFiltering", nil)
        header:SetAttribute("nameList", nameList)
        header:SetAttribute("sortMethod", "NAMELIST")
    end)
    if ok and DF.ClearHeaderAttributeCache then pcall(DF.ClearHeaderAttributeCache, DF, header) end
    if ok and header.IsShown and header:IsShown() then
        -- DF 自己改排序时会 Hide/Show 一次来重建安全框；只 SetAttribute 不一定马上生效。
        pcall(function()
            header:Hide()
            header:Show()
        end)
        if DF.SetHeaderChildrenEventsEnabled then
            pcall(DF.SetHeaderChildrenEventsEnabled, DF, header, true)
        end
    end
    return ok
end

-- DandersFrames 每次名单更新都会重新按它自己的规则排序；我们拖动过的槽位顺序
-- 要在它排完之后再写回去，否则跨队移动后又会变成随机位置。
function RS:ReapplyFrameOrders()
    local DF = DandersFrames
    if not DF or InCombatLockdown() or not self._slotOrder then return end
    if self:IsSimulating() or not IsInRaid() then return end
    local roster = self:GetRoster()
    if not roster or not roster.inRaid then return end
    for group = 1, self.MAX_GROUPS do
        if #(roster.groups[group] or {}) > 0 then
            self:PushGroupOrder(group, roster)
        end
    end
end

function RS:InstallFrameOrderHook()
    if self._frameOrderHooked then return end
    local DF = DandersFrames
    if not DF or type(hooksecurefunc) ~= "function" or type(DF.ApplyRaidGroupSorting) ~= "function" then return end
    self._frameOrderHooked = true
    hooksecurefunc(DF, "ApplyRaidGroupSorting", function()
        if RS._slotOrder then RS:ReapplyFrameOrders() end
    end)
end

-- 同队内的槽位顺序是本地显示，不走游戏团队 API，所以要靠插件消息广播给同团其他装了
-- RaidSpot 的人。消息只带 40 个 raid index（8 队 × 5 槽），< 255 字节；收到后再按
-- 当前名单映射回成员并校验发送者是不是团长/助理。
local function chatMessagingLocked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked == true then return true end
    end
    return false
end

function RS:RequestOrderBroadcast(delay)
    self._syncPendingBroadcast = true
    if self._syncRetryTimer then return end
    self._syncRetryTimer = C_Timer.NewTimer(math.max(0.05, delay or 0.25), function()
        self._syncRetryTimer = nil
        if not self._syncPendingBroadcast then return end
        self._syncPendingBroadcast = false
        self:BroadcastOrderSnapshot()
    end)
end

function RS:SendOrderMessage(message)
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false, -1 end
    if chatMessagingLocked() then return false, 11 end -- Enum.SendAddonMessageResult.AddOnMessageLockdown
    local lastResult = -1
    -- 团队聊天主用 RAID；副本里 RAID 不通时再试 INSTANCE_CHAT。
    for _, channel in ipairs({ "RAID", "INSTANCE_CHAT" }) do
        local ok, result = pcall(C_ChatInfo.SendAddonMessage, SYNC_PREFIX, message, channel)
        if ok and (result == 0 or result == true) then
            self._lastSyncChannel = channel
            return true, 0
        end
        if ok then lastResult = result or -1 end
    end
    return false, lastResult
end

function RS:BroadcastOrderSnapshot()
    if not IsInRaid() or self:IsSimulating() then return false end
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
    local roster = self:GetRoster()
    local flat = {}
    for group = 1, self.MAX_GROUPS do
        local slots = self:GroupSlots(roster, group)
        for slot = 1, self.MAX_SLOTS do
            local member = slots[slot]
            flat[#flat + 1] = tostring(member and member.index or 0)
        end
    end
    local message = "A1|" .. table.concat(flat, ",")
    local sent, code = self:SendOrderMessage(message)
    self._lastSyncResult = code
    self._lastSyncAt = GetTime()
    if sent then
        self._syncPendingBroadcast = false
        self._syncLockNotified = false
        self._syncFailNotified = false
        return true
    end
    if code == 11 then
        if not self._syncLockNotified then
            self._syncLockNotified = true
            self:Print(L.SYNC_LOCKED_WAIT)
        end
        self:RequestOrderBroadcast(2)
    elseif code == 3 then
        self:RequestOrderBroadcast(3)
    elseif code == 5 then
        self._syncPendingBroadcast = false
    else
        if not self._syncFailNotified then
            self._syncFailNotified = true
            self:Print(string.format(L.SYNC_FAILED, tostring(code)))
        end
        self:RequestOrderBroadcast(3)
    end
    return false
end

function RS:ApplyOrderSnapshot(text)
    local payload = type(text) == "string" and text:match("^A1|([%d,]+)$")
    if not payload or not IsInRaid() then return false end
    local values = {}
    for value in payload:gmatch("%d+") do values[#values + 1] = tonumber(value) end
    if #values ~= self.MAX_GROUPS * self.MAX_SLOTS then return false end
    local roster = self:GetRoster()
    local byIndex = {}
    for _, member in ipairs(roster.members) do
        if member.index then byIndex[member.index] = member end
    end
    local seen, assignments, count = {}, {}, 0
    for pos, index in ipairs(values) do
        if index > 0 then
            local member = byIndex[index]
            if not member or seen[index] then return false end
            local group = math.floor((pos - 1) / self.MAX_SLOTS) + 1
            local slot = (pos - 1) % self.MAX_SLOTS + 1
            if member.subgroup ~= group then return false end
            seen[index] = true
            count = count + 1
            assignments[#assignments + 1] = { key = member.key, value = group * 10 + slot }
        end
    end
    if count ~= #roster.members then return false end
    self._slotOrder = self._slotOrder or {}
    for _, item in ipairs(assignments) do
        if item.key then self._slotOrder[item.key] = item.value end
    end
    return true
end

function RS:OnAddonSync(text, sender)
    if type(text) ~= "string" or not IsInRaid() then return end
    if not text:match("^A1|") then return end
    local roster = self:GetRoster()
    local senderMember = sender and self:FindMember(roster, sender)
    if not senderMember or (senderMember.rank or 0) < 1 then return end
    self._lastSyncRecvAt = GetTime()
    self._lastSyncRecvSender = sender
    if self:ApplyOrderSnapshot(text) then
        self._pendingSyncText = nil
        self:SaveSlotOrder()
        if self.Refresh then self:Refresh() end
        self:ReapplyFrameOrders()
    else
        -- 名单事件可能比聊天消息晚到一点，先记着，下一次 GROUP_ROSTER_UPDATE 再试。
        self._pendingSyncText = text
        self._pendingSyncAt = GetTime()
    end
end

local SIM_CAST = {
    { "圣光", "PALADIN", "HEALER", 1, 210000, 860000, 65, 692 },
    { "火舞", "MAGE", "DAMAGER", 1, 2140000, 36000, 63, 704 },
    { "暗影", "WARLOCK", "DAMAGER", 1, 1980000, 28000, 265, 698 },
    { "猎风", "HUNTER", "DAMAGER", 1, 1760000, 22000, 254, 689 },
    { "石肤", "DEATHKNIGHT", "TANK", 2, 640000, 150000, 250, 681 },
    { "林歌", "DRUID", "HEALER", 2, 180000, 920000, 105, 690 },
    { "猫步", "ROGUE", "DAMAGER", 2, 1880000, 18000, 261, 703 },
    { "雷鸣", "SHAMAN", "DAMAGER", 2, 1660000, 74000, 263, 686 },
    { "惩戒", "PALADIN", "DAMAGER", 2, 1540000, 96000, 70, 695 },
    { "复仇", "DEMONHUNTER", "TANK", 3, 710000, 120000, 581, 688 },
    { "生命", "EVOKER", "HEALER", 3, 240000, 780000, 1468, 691 },
    { "霜语", "MAGE", "DAMAGER", 3, 2030000, 31000, 64, 706 },
    { "野性", "DRUID", "DAMAGER", 3, 1710000, 64000, 103, 684 },
    { "武器", "WARRIOR", "DAMAGER", 3, 1490000, 27000, 71, 679 },
    { "暗牧", "PRIEST", "HEALER", 4, 160000, 690000, 257, 687 },
    { "酒仙", "MONK", "TANK", 4, 580000, 210000, 268, 682 },
    { "新入队", "HUNTER", "DAMAGER", 4 },
}

function RS:EnsureSim()
    if self._sim then return self._sim end
    local people = {}
    local seen = {}
    local function add(name, classFile, role, group, dps, hps, isPlayer, specID, ilvl)
        local key = self:NameKey(name)
        if not key or seen[key] then return end
        seen[key] = true
        people[#people + 1] = {
            name = name,
            classFile = classFile,
            role = role,
            group = group,
            dps = dps,
            hps = hps,
            isPlayer = isPlayer and true or false,
            online = true,
            specID = specID,
            ilvl = ilvl,
        }
    end
    local playerName = UnitName("player") or L.SIM_PLAYER
    local _, playerClass = UnitClass("player")
    local playerRole = UnitGroupRolesAssigned("player")
    if not self:IsReadable(playerRole) or playerRole == "NONE" or playerRole == "" then
        playerRole = "DAMAGER"
    end
    local playerSpec, playerIlvl
    if GetSpecialization and GetSpecializationInfo then
        local specIndex = GetSpecialization()
        if specIndex then playerSpec = select(1, GetSpecializationInfo(specIndex)) end
    end
    if GetAverageItemLevel then
        local _, equipped = GetAverageItemLevel()
        if type(equipped) == "number" then playerIlvl = math.floor(equipped) end
    end
    add(playerName, playerClass or "WARRIOR", playerRole, 1, 1860000, 90000, true, playerSpec, playerIlvl or 700)
    for index, row in ipairs(SIM_CAST) do
        local name = (L.SIM_NAMES and L.SIM_NAMES[index]) or row[1]
        add(name, row[2], row[3], row[4], row[5], row[6], false, row[7], row[8])
    end
    self._sim = { people = people, boss = L.SIM_BOSS }
    return self._sim
end

function RS:BuildSimRoster()
    local sim = self:EnsureSim()
    local members, byKey, groups = {}, {}, {}
    for group = 1, self.MAX_GROUPS do groups[group] = {} end
    for index, person in ipairs(sim.people) do
        local group = person.group or 1
        if group < 1 or group > self.MAX_GROUPS then group = 1 end
        local classDisplay = person.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[person.classFile]
        local member = {
            index = index,
            unit = person.isPlayer and "player" or nil,
            name = person.name,
            fullName = person.name,
            shortName = self:ShortName(person.name),
            key = self:NameKey(person.name),
            rank = person.isPlayer and 2 or 0,
            subgroup = group,
            classFile = person.classFile,
            classDisplay = classDisplay,
            online = person.online ~= false,
            isDead = false,
            role = person.role or "NONE",
            isPlayer = person.isPlayer,
            simulated = true,
            specID = person.specID,
            ilvl = person.ilvl,
        }
        members[#members + 1] = member
        if member.key then byKey[member.key] = member end
        groups[group][#groups[group] + 1] = member
    end
    for group = 1, self.MAX_GROUPS do self:SortGroupMembers(groups[group]) end
    return {
        inRaid = true,
        inGroup = true,
        simulated = true,
        count = #members,
        members = members,
        byKey = byKey,
        groups = groups,
    }
end

function RS:BuildSimBoss()
    local sim = self:EnsureSim()
    local stats = {
        available = true,
        matched = true,
        simulated = true,
        name = sim.boss or L.SIM_BOSS,
        byKey = {},
        maxDps = 0,
        maxHps = 0,
    }
    for _, person in ipairs(sim.people) do
        local key = self:NameKey(person.name)
        if key and (type(person.dps) == "number" or type(person.hps) == "number") then
            stats.byKey[key] = { name = person.name, dps = person.dps, hps = person.hps, classFile = person.classFile }
            if type(person.dps) == "number" and person.dps > stats.maxDps then stats.maxDps = person.dps end
            if type(person.hps) == "number" and person.hps > stats.maxHps then stats.maxHps = person.hps end
        end
    end
    return stats
end

function RS:MoveSimMember(member, targetGroup, swapWith, slot)
    local ok, reason = self:CanMoveRaid()
    if not ok then return false, reason end
    if type(targetGroup) ~= "number" or targetGroup < 1 or targetGroup > self.MAX_GROUPS then
        return false, L.ERR_BAD_GROUP
    end
    local sim = self:EnsureSim()
    local function find(name)
        local key = self:NameKey(name)
        for _, person in ipairs(sim.people) do
            if self:NameKey(person.name) == key then return person end
        end
    end
    local live = find(member and member.name)
    if not live then return false, L.ERR_MEMBER_LEFT end
    local roster = self:BuildSimRoster()
    if not self._slotOrder then self:CaptureOrder(roster) end
    local liveKey = self:NameKey(live.name)
    local sourceGroup = live.group

    local other
    if swapWith then
        other = find(swapWith.name)
        if not other then return false, L.ERR_SWAP_TARGET_LEFT end
        if other == live then return true end
        if other.group ~= targetGroup then other = nil end
    end
    local targetSlots = self:GroupSlots(roster, targetGroup)

    if sourceGroup == targetGroup then
        if other then
            local otherKey = self:NameKey(other.name)
            local sa = self:SlotOf(member, sourceGroup)
            local sb = self._slotOrder[otherKey] and (self._slotOrder[otherKey] - targetGroup * 10) or nil
            if sa and sb then
                self._slotOrder[liveKey] = sourceGroup * 10 + sb
                self._slotOrder[otherKey] = sourceGroup * 10 + sa
            end
        else
            if type(slot) ~= "number" or targetSlots[slot] then
                slot = nil
                for index = 1, self.MAX_SLOTS do
                    if not targetSlots[index] then slot = index break end
                end
            end
            if type(slot) ~= "number" then return false, L.ERR_GROUP_FULL end
            self._slotOrder[liveKey] = sourceGroup * 10 + slot
        end
        return true
    end

    if other then
        local otherKey = self:NameKey(other.name)
        local sa = self:SlotOf(member, sourceGroup)
        local sb = self._slotOrder[otherKey] and (self._slotOrder[otherKey] - targetGroup * 10) or nil
        live.group, other.group = other.group, live.group
        if sa and sb then
            self._slotOrder[liveKey] = targetGroup * 10 + sb
            self._slotOrder[otherKey] = sourceGroup * 10 + sa
        end
        return true
    end

    local count = 0
    for _, person in ipairs(sim.people) do
        if person.group == targetGroup then count = count + 1 end
    end
    if count >= self.MAX_SLOTS then return false, L.ERR_GROUP_FULL_SWAP end
    if type(slot) ~= "number" or targetSlots[slot] then
        slot = nil
        for index = 1, self.MAX_SLOTS do
            if not targetSlots[index] then slot = index break end
        end
    end
    if type(slot) ~= "number" then return false, L.ERR_GROUP_FULL_SWAP end
    live.group = targetGroup
    self._slotOrder[liveKey] = targetGroup * 10 + slot
    return true
end

function RS:SetDebug(enabled)
    self.debug = enabled and true or false
    self._boss = nil
    if self.debug then
        self:EnsureSim()
        if IsInRaid() then
            self:Print(L.DEBUG_SAVED_IN_RAID)
        else
            self:Print(L.DEBUG_ON)
        end
        if self.Toggle then self:Toggle(true) else if self.Refresh then self:Refresh() end end
    else
        self:Print(L.DEBUG_OFF)
        if self.Refresh then self:Refresh() end
    end
end

local INSPECT_TTL = 300
local INSPECT_WINDOW = 10
local INSPECT_MAX_REQUESTS = 5
local INSPECT_MIN_GAP = 0.35
local INSPECT_TIMEOUT = 4.0

function RS:SpecName(specID)
    if type(specID) ~= "number" or specID <= 0 or not GetSpecializationInfoByID then return nil end
    local ok, _, name = pcall(GetSpecializationInfoByID, specID)
    if ok and type(name) == "string" and name ~= "" then return name end
    return nil
end

function RS:ClassLabel(member)
    if member.classDisplay and member.classDisplay ~= "" then return member.classDisplay end
    if member.classFile and LOCALIZED_CLASS_NAMES_MALE then
        return LOCALIZED_CLASS_NAMES_MALE[member.classFile]
    end
    return nil
end

function RS:IdentityText(member)
    local className = self:ClassLabel(member)
    local specName = member.specName or self:SpecName(member.specID)
    if className and specName then return className .. "  ·  " .. specName end
    return className or specName
end

function RS:IlvlText(member)
    local ilvl = member and member.ilvl
    if type(ilvl) == "number" and ilvl > 0 then return tostring(math.floor(ilvl)) end
    return ""
end

function RS:EnsureInspect()
    if self._inspect then return end
    self._gear = self._gear or {}
    self._inspectQueue = {}
    self._inspectSeen = {}
    self._inspectTimes = self._inspectTimes or {}
    self._inspectUnits = self._inspectUnits or {}
    self._inspectHead = 1
    local driver = CreateFrame("Frame")
    driver:RegisterEvent("INSPECT_READY")
    driver:SetScript("OnEvent", function(_, _, guid)
        self:OnInspectReady(guid)
    end)
    self._inspect = driver
    -- 观察是共享通道：不管谁发的 NotifyInspect（包括 Light Damage），
    -- 收到 INSPECT_READY 后都把结果收下来，并计入频率窗口。
    if not self._inspectHooked and type(hooksecurefunc) == "function" and type(NotifyInspect) == "function" then
        self._inspectHooked = true
        hooksecurefunc("NotifyInspect", function(unit)
            self:NoteInspectRequest(unit)
        end)
    end
end

function RS:NoteInspectRequest(unit)
    self._inspectTimes = self._inspectTimes or {}
    self._inspectTimes[#self._inspectTimes + 1] = GetTime()
    self._inspectUnits = self._inspectUnits or {}
    local ok, guid = pcall(UnitGUID, unit)
    if ok and type(guid) == "string" and self:IsReadable(guid) and guid ~= "" then
        self._inspectUnits[guid] = unit
    end
end

function RS:SaveGearCache(guid, gear)
    if type(guid) ~= "string" or not self.db or type(gear) ~= "table" then return end
    if not self:IsReadable(gear.ilvl) or type(gear.ilvl) ~= "number" or gear.ilvl <= 0 then return end
    local cache = self.db.gearCache
    if type(cache) ~= "table" then
        cache = {}
        self.db.gearCache = cache
    end
    cache[guid] = {
        ilvl = gear.ilvl,
        specID = (self:IsReadable(gear.specID) and type(gear.specID) == "number") and gear.specID or nil,
        time = time(),
    }
end

function RS:LoadGearCache(guid)
    local cache = self.db and self.db.gearCache
    local saved = type(cache) == "table" and cache[guid] or nil
    if type(saved) ~= "table" or type(saved.ilvl) ~= "number" or saved.ilvl <= 0 then return nil end
    -- 先拿上次的数值显示；at 设成过期，一打开面板就会在后台重新观察。
    return { ilvl = saved.ilvl, specID = saved.specID, at = -INSPECT_TTL }
end

function RS:GearFor(member)
    if not member then return nil end
    if member.simulated then
        return { ilvl = member.ilvl, specID = member.specID, specName = self:SpecName(member.specID) }
    end
    self:EnsureInspect()
    if member.isPlayer then self:ReadLocalGear() end
    local guid = member.guid
    local gear = guid and self._gear[guid]
    if not gear and guid then
        gear = self:LoadGearCache(guid)
        if gear then self._gear[guid] = gear end
    end
    if member.unit and member.online ~= false and not self:IsSimulating() then
        self:WantGear(member)
    end
    return gear
end

function RS:ReadLocalGear()
    local guid = UnitGUID("player")
    if type(guid) ~= "string" then return end
    -- 装备/专精事件可能早于首次打开面板；这里先保证 _gear 已经初始化。
    self:EnsureInspect()
    local gear = self._gear[guid] or {}
    self._gear[guid] = gear
    if GetSpecialization and GetSpecializationInfo then
        local specIndex = GetSpecialization()
        if specIndex then
            local specID = GetSpecializationInfo(specIndex)
            if type(specID) == "number" and specID > 0 then gear.specID = specID end
        end
    end
    if GetAverageItemLevel then
        local _, equipped = GetAverageItemLevel()
        if type(equipped) == "number" and equipped > 0 then gear.ilvl = math.floor(equipped) end
    end
    gear.at = GetTime()
    gear.retryAt = nil
    self:SaveGearCache(guid, gear)
end

function RS:WantGear(member)
    local guid = member.guid
    local unit = member.unit
    if not guid or not unit or member.isPlayer then return end
    local gear = self._gear[guid]
    local now = GetTime()
    if gear and gear.ilvl and gear.specID and now - (gear.at or 0) < INSPECT_TTL then return end
    if self._inspectSeen[guid] then return end
    if now < (gear and gear.retryAt or 0) then return end
    self._inspectSeen[guid] = true
    self._inspectQueue[#self._inspectQueue + 1] = { unit = unit, guid = guid }
    self:PumpInspect()
end

function RS:ScheduleInspectWake(delay)
    if self._inspectTimer and self._inspectTimer.Cancel then
        self._inspectTimer:Cancel()
    end
    self._inspectTimer = nil
    self._inspectTimer = C_Timer.NewTimer(math.max(0.05, delay), function()
        self._inspectTimer = nil
        local pending = self._inspectPending
        if pending and GetTime() - (pending.sentAt or 0) >= INSPECT_TIMEOUT then
            -- 没等到结果（服务器限流或请求被别人顶掉）。留在 seen 里防止重复排队，
            -- 把原请求放回队尾，等窗口允许时再试。
            self._inspectPending = nil
            self._inspectQueue[#self._inspectQueue + 1] = pending
        end
        self:PumpInspect()
    end)
end

function RS:PumpInspect()
    if not self._inspect then return end
    if self._inspectPending then return end
    if InCombatLockdown() or UnitAffectingCombat("player") then return end
    if InspectFrame and InspectFrame.IsShown and InspectFrame:IsShown() then
        self:ScheduleInspectWake(1.0)
        return
    end
    local now = GetTime()
    local kept = {}
    for _, sentAt in ipairs(self._inspectTimes or {}) do
        if now - sentAt < INSPECT_WINDOW then kept[#kept + 1] = sentAt end
    end
    self._inspectTimes = kept
    if #kept >= INSPECT_MAX_REQUESTS then
        self:ScheduleInspectWake(kept[1] + INSPECT_WINDOW - now + 0.05)
        return
    end
    if kept[#kept] and now - kept[#kept] < INSPECT_MIN_GAP then
        self:ScheduleInspectWake(INSPECT_MIN_GAP - (now - kept[#kept]) + 0.05)
        return
    end

    while self._inspectHead <= #self._inspectQueue do
        local request = self._inspectQueue[self._inspectHead]
        self._inspectHead = self._inspectHead + 1
        local skip = false
        if not UnitExists(request.unit) then
            skip = true
        else
            local okGuid, currentGUID = pcall(UnitGUID, request.unit)
            if not okGuid or currentGUID ~= request.guid or not CanInspect(request.unit) then
                skip = true
            else
                local gear = self._gear[request.guid]
                if gear and gear.ilvl and gear.specID and now - (gear.at or 0) < INSPECT_TTL then
                    -- 别的插件的观察结果已经到了，跳过这一条。
                    skip = true
                end
            end
        end
        if skip then
            self._inspectSeen[request.guid] = nil
        else
            self._inspectPending = request
            request.sentAt = now
            local ok = pcall(NotifyInspect, request.unit)
            if not ok then
                self._inspectPending = nil
                self._inspectSeen[request.guid] = nil
            else
                self:ScheduleInspectWake(INSPECT_TIMEOUT)
            end
            return
        end
    end

    if self._inspectHead > 40 then
        self._inspectQueue = {}
        self._inspectHead = 1
    end
end

function RS:OnInspectReady(guid)
    if type(guid) ~= "string" then return end
    local request = self._inspectPending
    local isOurs = request and request.guid == guid
    if InCombatLockdown() or UnitAffectingCombat("player") then
        if isOurs then
            self._inspectPending = nil
            self._inspectQueue[#self._inspectQueue + 1] = request
        end
        return
    end
    local unit = isOurs and request.unit or (self._inspectUnits and self._inspectUnits[guid])
    if not unit or not UnitExists(unit) then return end
    local okGuid, currentGUID = pcall(UnitGUID, unit)
    if not okGuid or currentGUID ~= guid then return end

    local gear = self._gear[guid] or {}
    self._gear[guid] = gear
    local got = false
    if C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel then
        local ok, ilvl = pcall(C_PaperDollInfo.GetInspectItemLevel, unit)
        if ok and self:IsReadable(ilvl) and type(ilvl) == "number" and ilvl > 0 then
            gear.ilvl = math.floor(ilvl)
            got = true
        end
    end
    if GetInspectSpecialization then
        local ok, specID = pcall(GetInspectSpecialization, unit)
        if ok and self:IsReadable(specID) and type(specID) == "number" and specID > 0 then
            gear.specID = specID
            got = true
        end
    end
    if got then
        gear.at = GetTime()
        self:SaveGearCache(guid, gear)
        if type(gear.ilvl) ~= "number" or type(gear.specID) ~= "number" then
            gear.retryAt = gear.at + 60
        else
            gear.retryAt = nil
        end
    else
        gear.retryAt = GetTime() + 60
    end
    if self._inspectUnits then self._inspectUnits[guid] = nil end
    if isOurs then
        self._inspectPending = nil
        self._inspectSeen[guid] = nil
    end
    if isOurs and ClearInspectPlayer then pcall(ClearInspectPlayer) end
    if self.Refresh then self:Refresh() end
    self:PumpInspect()
end

function RS:AttachGear(member)
    local gear = self:GearFor(member)
    if not gear then return member end
    member.ilvl = gear.ilvl
    member.specID = gear.specID
    member.specName = gear.specName or self:SpecName(gear.specID)
    return member
end

function RS:DumpSync()
    local registered = false
    if C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered then
        local ok, value = pcall(C_ChatInfo.IsAddonMessagePrefixRegistered, SYNC_PREFIX)
        registered = ok and value == true
    end
    local locked = chatMessagingLocked()
    self:Print(string.format("sync: prefix=%s locked=%s lastResult=%s lastChannel=%s lastRecv=%s",
        tostring(registered), tostring(locked), tostring(self._lastSyncResult),
        tostring(self._lastSyncChannel), self._lastSyncRecvAt and ("yes " .. tostring(self._lastSyncRecvSender)) or "no"))
    if IsInRaid() then
        self:BroadcastOrderSnapshot()
    else
        self:Print("not in a raid")
    end
end

function RS:DumpMeter()
    local function say(text) self:Print(text) end
    local function state(value)
        if type(value) == "nil" then return "nil" end
        if not self:IsReadable(value) then return "secret " .. type(value) end
        if type(value) == "table" then
            return self:IsReadableTable(value) and "table" or "secret-table"
        end
        return type(value) .. "=" .. tostring(value)
    end
    if not C_DamageMeter then say(L.DIAG_NO_METER) return end
    if C_DamageMeter.IsDamageMeterAvailable then
        local ok, available, reason = pcall(C_DamageMeter.IsDamageMeterAvailable)
        say("available " .. tostring(ok) .. " " .. state(available) .. " " .. state(reason))
    end
    local meter = Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageDone
    local current = Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current
    say("DamageDone=" .. tostring(meter) .. " Current=" .. tostring(current) .. " combat=" .. tostring(InCombatLockdown()))
    if current and meter and C_DamageMeter.GetCombatSessionFromType then
        local ok, session = pcall(C_DamageMeter.GetCombatSessionFromType, current, meter)
        say("FromType " .. tostring(ok) .. " " .. state(session))
        if ok and type(session) == "table" then
            local sources = self:ReadField(session, "combatSources")
            say("total " .. state(self:ReadField(session, "totalAmount"))
                .. " max " .. state(self:ReadField(session, "maxAmount"))
                .. " dur " .. state(self:ReadField(session, "durationSeconds"))
                .. " sources " .. state(sources) .. " n=" .. tostring(type(sources) == "table" and #sources or "-"))
            if type(sources) == "table" then
                local shown = 0
                for index = 1, math.max(#sources, 8) do
                    local source = sources[index]
                    if type(source) == "table" then
                        shown = shown + 1
                        say(index .. " " .. state(self:ReadField(source, "name"))
                            .. " amt " .. state(self:ReadField(source, "totalAmount"))
                            .. " rate " .. state(self:ReadField(source, "amountPerSecond"))
                            .. " local " .. state(self:ReadField(source, "isLocalPlayer"))
                            .. " class " .. state(self:ReadField(source, "classFilename")))
                        if shown >= 3 then break end
                    end
                end
                if shown == 0 then say(L.DIAG_NO_SOURCES) end
            end
        end
    end
    if C_DamageMeter.GetAvailableCombatSessions then
        local ok, sessions = pcall(C_DamageMeter.GetAvailableCombatSessions)
        say("sessions " .. tostring(ok) .. " " .. state(sessions) .. " n=" .. tostring(type(sessions) == "table" and #sessions or "-"))
        if ok and type(sessions) == "table" then
            local startAt = math.max(1, #sessions - 2)
            for index = startAt, #sessions do
                local info = sessions[index]
                say("session " .. index
                    .. " id " .. state(self:ReadField(info, "sessionID"))
                    .. " name " .. state(self:ReadField(info, "name"))
                    .. " dur " .. state(self:ReadField(info, "durationSeconds")))
            end
        end
    end
    local boss = self:GetLastBossStats()
    local rows = 0
    if boss and boss.byKey then for _ in pairs(boss.byKey) do rows = rows + 1 end end
    say("parsed " .. tostring(boss and boss.name) .. " rows=" .. rows .. " max=" .. tostring(boss and boss.maxDps))
end

function RS:Print(text)
    DEFAULT_CHAT_FRAME:AddMessage(L.CHAT_PREFIX .. tostring(text))
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
eventFrame:RegisterEvent("ENCOUNTER_END")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED")
eventFrame:RegisterEvent("DAMAGE_METER_RESET")
eventFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4, arg5)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        RaidSpotDB = copyDefaults(RaidSpotDB, DEFAULTS)
        RS.db = RaidSpotDB
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            pcall(C_ChatInfo.RegisterAddonMessagePrefix, SYNC_PREFIX)
        end
        return
    end
    if event == "CHAT_MSG_ADDON" then
        if arg1 == SYNC_PREFIX and type(arg2) == "string"
            and (arg3 == "RAID" or arg3 == "PARTY" or arg3 == "INSTANCE_CHAT") then
            RS:OnAddonSync(arg2, arg4)
        end
        return
    end
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        RaidSpotDB = copyDefaults(RaidSpotDB, DEFAULTS)
        RS.db = RaidSpotDB
        if RS.SetupMinimap then RS:SetupMinimap() end
        if RS.LoadSlotOrder then RS:LoadSlotOrder() end
        if RS.CaptureBossStats then RS:CaptureBossStats() end
        return
    end
    if event == "ENCOUNTER_END" then
        RS.db = RS.db or RaidSpotDB
        if RS.db and RS:IsReadable(arg1) and RS:IsReadable(arg2) then
            local charData = RS:CharacterData(true)
            if charData then
                charData.lastEncounterID = arg1
                charData.lastEncounterName = arg2
                charData.lastEncounterDifficulty = RS:IsReadable(arg3) and arg3 or nil
                charData.lastEncounterSize = RS:IsReadable(arg4) and arg4 or nil
                charData.lastEncounterSuccess = arg5 == 1
                charData.lastEncounterTime = time()
                RS._bossPending = true
            end
        end
    end
    local leavingCombat = event == "PLAYER_REGEN_ENABLED" or event == "DAMAGE_METER_RESET"
    local statsReady = not InCombatLockdown() and (
        event == "DAMAGE_METER_COMBAT_SESSION_UPDATED" or event == "ENCOUNTER_END")
    if leavingCombat or statsReady or event == "GROUP_ROSTER_UPDATE" then RS._boss = nil end
    if not InCombatLockdown() and (event == "PLAYER_REGEN_ENABLED" or event == "ENCOUNTER_END"
        or event == "DAMAGE_METER_COMBAT_SESSION_UPDATED") then
        if RS.CaptureBossStats then RS:CaptureBossStats() end
    end
    if event == "PLAYER_REGEN_ENABLED" and RS.PumpInspect then RS:PumpInspect() end
    if event == "PLAYER_SPECIALIZATION_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then
        if RS.ReadLocalGear then RS:ReadLocalGear() end
    end
    if RS.Refresh then RS:Refresh() end
    if event == "GROUP_ROSTER_UPDATE" then
        local pendingSwap = RS._awaitingSwapOrder
        if type(pendingSwap) == "table" then
            local roster = RS:GetRoster()
            local pa, pb, pos = nil, nil, 0
            for _, member in ipairs(roster.members) do
                if member.subgroup == pendingSwap.group then
                    pos = pos + 1
                    if member.key == pendingSwap.a then pa = pos end
                    if member.key == pendingSwap.b then pb = pos end
                end
            end
            if (pa == pendingSwap.pb and pb == pendingSwap.pa) or GetTime() - pendingSwap.at > 3 then
                RS._awaitingSwapOrder = nil
                RS:CaptureOrder(roster)
                RS:SaveSlotOrder()
                RS:ReapplyFrameOrders()
                if RS.Refresh then RS:Refresh() end
                RS:BroadcastOrderSnapshot()
            end
        end
        if RS._syncPendingBroadcast and not RS._syncRetryTimer then
            RS:RequestOrderBroadcast(0.25)
        end
        local pending = RS._pendingSyncText
        if pending then
            if GetTime() - (RS._pendingSyncAt or 0) <= 3 and RS:ApplyOrderSnapshot(pending) then
                RS._pendingSyncText = nil
                if RS.Refresh then RS:Refresh() end
                RS:ReapplyFrameOrders()
            elseif GetTime() - (RS._pendingSyncAt or 0) > 3 then
                RS._pendingSyncText = nil
            end
        end
    end
end)

SLASH_RAIDSPOT1 = "/raidlineup"
SLASH_RAIDSPOT2 = "/rlineup"
SlashCmdList.RAIDSPOT = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "meter" or msg == "diag" then
        RS:DumpMeter()
        return
    end
    if msg == "sync" then
        RS:DumpSync()
        return
    end
    if msg == "config" or msg == "options" then
        RS:Print(L.SLASH_CONFIG_HELP)
        if RS.Toggle then RS:Toggle(true) end
        return
    end
    if msg == "debug" or msg == "sim" then
        RS:SetDebug(not RS.debug)
        return
    end
    if msg == "debug on" or msg == "sim on" then
        RS:SetDebug(true)
        return
    end
    if msg == "debug off" or msg == "sim off" then
        RS:SetDebug(false)
        return
    end
    if msg == "debug lock" then
        RS.debug = true
        RS._simLock = not RS._simLock
        RS._boss = nil
        RS:Print(RS._simLock and L.DEBUG_LOCK_ON or L.DEBUG_LOCK_OFF)
        if RS.Toggle then RS:Toggle(true) elseif RS.Refresh then RS:Refresh() end
        return
    end
    if msg == "reset" then
        if RS.db then
            RS.db.point, RS.db.relPoint, RS.db.x, RS.db.y = "CENTER", "CENTER", 0, 40
        end
        if RS.frame then
            RS.frame:ClearAllPoints()
            RS.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        end
        return
    end
    if RS.Toggle then RS:Toggle() end
end
