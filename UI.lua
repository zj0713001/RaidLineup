--[[
    RaidSpot - UI.lua
    小地图按钮 + 小队面板。外观对齐 Light Damage 当前配置：
    黑底、白字、ARKai_T、职业色条、THICKOUTLINE 数字。
]]

local RS = RaidSpot
local T = RS.THEME
local L = RS.L

local ROW_H = 22
local ROW_GAP = 1
local HEADER_H = 18
local TITLE_H = 22
local PAD = 6
local GROUP_W = 248
local COLS = 2

local function font(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(T.font, size, flags or "OUTLINE")
    fs:SetTextColor(unpack(T.text))
    fs:SetWordWrap(false)
    if fs.SetMaxLines then fs:SetMaxLines(1) end
    return fs
end

local function fill(frame, color, layer)
    local tex = frame:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetAllPoints()
    tex:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    return tex
end

function RS:CreateWindow()
    if self.frame then return end

    local frame = CreateFrame("Frame", "RaidSpotFrame", UIParent, "BackdropTemplate")
    frame:SetSize(GROUP_W * COLS + PAD * 3, 360)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(20)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(false)
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = nil, edgeSize = 0 })
    frame:SetBackdropColor(T.bg[1], T.bg[2], T.bg[3], T.bg[4])
    frame:SetClipsChildren(true)
    frame:Hide()
    self.frame = frame

    local db = self.db or {}
    frame:SetScale(db.scale or 1)
    frame:SetPoint(db.point or "CENTER", UIParent, db.relPoint or "CENTER", db.x or 0, db.y or 40)

    local title = CreateFrame("Frame", nil, frame)
    title:SetHeight(TITLE_H)
    title:SetPoint("TOPLEFT")
    title:SetPoint("TOPRIGHT")
    fill(title, T.title)
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function() frame:StartMoving() end)
    title:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint()
        if RS.db then
            RS.db.point, RS.db.relPoint, RS.db.x, RS.db.y = point, relPoint, x, y
        end
    end)
    self.titleBar = title

    self.titleText = font(title, 11, "OUTLINE")
    self.titleText:SetPoint("LEFT", 8, 0)
    self.titleText:SetJustifyH("LEFT")
    self.titleText:SetText(L.ADDON_NAME)

    local close = CreateFrame("Button", nil, title)
    close:SetSize(18, TITLE_H)
    close:SetPoint("RIGHT", -2, 0)
    close.label = font(close, 13, "OUTLINE")
    close.label:SetPoint("CENTER")
    close.label:SetText("×")
    close.label:SetTextColor(0.55, 0.55, 0.55)
    close:SetScript("OnEnter", function() close.label:SetTextColor(1, 0.35, 0.35) end)
    close:SetScript("OnLeave", function() close.label:SetTextColor(0.55, 0.55, 0.55) end)
    close:SetScript("OnClick", function() frame:Hide() end)

    local hint = font(title, 9, "OUTLINE")
    hint:SetPoint("RIGHT", close, "LEFT", -4, 0)
    hint:SetTextColor(unpack(T.dim))
    hint:SetText(L.DRAG_HINT)
    self.dragHint = hint
    self.titleText:SetPoint("RIGHT", hint, "LEFT", -8, 0)

    local sub = CreateFrame("Frame", nil, frame)
    sub:SetHeight(16)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT")
    sub:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT")
    fill(sub, { 0.04, 0.04, 0.05, 0.95 })
    self.subText = font(sub, 9, "OUTLINE")
    self.subText:SetPoint("LEFT", 8, 0)
    self.subText:SetPoint("RIGHT", -8, 0)
    self.subText:SetJustifyH("LEFT")
    self.subText:SetTextColor(unpack(T.accent))
    self.subBar = sub

    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", PAD, -PAD)
    body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    self.body = body

    self.groups = {}
    for group = 1, RS.MAX_GROUPS do
        self.groups[group] = self:CreateGroup(body, group)
    end

    frame:SetScript("OnShow", function() RS:Refresh() end)
    self:CreateDragGhost()
end

function RS:CreateGroup(parent, group)
    local col = (group - 1) % COLS
    local row = math.floor((group - 1) / COLS)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetSize(GROUP_W, HEADER_H + (ROW_H + ROW_GAP) * RS.MAX_SLOTS + 2)
    box:SetPoint("TOPLEFT", col * (GROUP_W + PAD), -row * (box:GetHeight() + PAD))
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    box:SetBackdropColor(0.03, 0.03, 0.04, 0.65)
    box.group = group

    local head = CreateFrame("Frame", nil, box)
    head:SetHeight(HEADER_H)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head.bg = fill(head, T.header)
    local line = head:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetColorTexture(T.line[1], T.line[2], T.line[3], T.line[4])

    head.label = font(head, 10, "OUTLINE")
    head.label:SetPoint("LEFT", 6, 0)
    head.label:SetText(string.format(L.GROUP_LABEL, group))
    head.label:SetTextColor(unpack(T.text))

    head.count = font(head, 9, "OUTLINE")
    head.count:SetPoint("RIGHT", -6, 0)
    head.count:SetTextColor(unpack(T.muted))
    head.count:SetText("0/5")

    box.header = head
    box.rows = {}
    for slot = 1, RS.MAX_SLOTS do
        box.rows[slot] = self:CreateRow(box, group, slot)
    end

    return box
end

function RS:CreateRow(box, group, slot)
    local row = CreateFrame("Button", nil, box)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 1, -(HEADER_H + (slot - 1) * (ROW_H + ROW_GAP)))
    row:SetPoint("TOPRIGHT", -1, -(HEADER_H + (slot - 1) * (ROW_H + ROW_GAP)))
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.group = group
    row.slot = slot

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(0.06, 0.06, 0.08, 0.35)

    row.fill = row:CreateTexture(nil, "BORDER")
    row.fill:SetPoint("TOPLEFT", 0, -1)
    row.fill:SetPoint("BOTTOMLEFT", 0, 1)
    row.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.fill:SetWidth(1)

    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT", 0, -1)
    row.bar:SetPoint("BOTTOMLEFT", 0, 1)
    row.bar:SetWidth(3)
    row.bar:SetColorTexture(0.3, 0.3, 0.3, 0.8)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("LEFT", 7, 0)

    row.name = font(row, 12, "OUTLINE")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWidth(92)

    row.role = font(row, 11, "OUTLINE")
    row.role:SetPoint("LEFT", row.name, "RIGHT", 2, 0)
    row.role:SetWidth(36)
    row.role:SetJustifyH("RIGHT")
    row.role:SetTextColor(unpack(T.muted))

    row.value = font(row, 11, "THICKOUTLINE")
    row.value:SetPoint("RIGHT", -6, 0)
    row.value:SetJustifyH("RIGHT")
    row.value:SetWidth(72)

    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.06)

    row:SetScript("OnEnter", function(self)
        if self.member then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            RS:FillTooltip(self.member)
            GameTooltip:Show()
        end
        if RS._drag and (not self.member or self.member.key ~= RS._drag.member.key) then
            self.bg:SetColorTexture(0.12, 0.32, 0.52, 0.72)
        end
    end)
    row:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not RS._drag then RS:PaintRow(self) end
    end)
    row:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not self.member then return end
        local canMove, why = RS:CanMoveRaid()
        if not canMove then
            RS:Print(why)
            return
        end
        local member, source = self.member, self
        if RS._pressTimer then RS._pressTimer:Cancel() end
        RS._pressTimer = C_Timer.NewTimer(0.15, function()
            RS._pressTimer = nil
            if not IsMouseButtonDown("LeftButton") then return end
            if not RS:HasRaidMovePermission() then
                RS:Print(L.ERR_NO_PERMISSION)
                return
            end
            RS:BeginDrag(member, source)
        end)
    end)
    row:SetScript("OnMouseUp", function(_, button)
        if RS._pressTimer then RS._pressTimer:Cancel(); RS._pressTimer = nil end
        if button == "LeftButton" and RS._drag then
            RS:FinishDrag()
        elseif button == "RightButton" and not RS._drag then
            RS:ShowRowMenu(row)
        end
    end)
    return row
end

function RS:FillTooltip(member)
    RS:AttachGear(member)
    local r, g, b = RS:ClassColor(member.classFile)
    GameTooltip:AddLine(member.name or member.shortName or "?", r, g, b)
    local bits = {}
    bits[#bits + 1] = string.format(L.GROUP_FORMAT, member.subgroup or "?")
    bits[#bits + 1] = RS.ROLE_LABEL[member.role] or L.ROLE_NONE_TOOLTIP
    local identity = RS:IdentityText(member)
    if identity then bits[#bits + 1] = identity end
    local ilvl = RS:IlvlText(member)
    if ilvl ~= "" then bits[#bits + 1] = ilvl end
    GameTooltip:AddLine(table.concat(bits, "  ·  "), 0.8, 0.8, 0.8)

    local boss = self._boss
    if not boss or not boss.available then
        GameTooltip:AddLine(string.format(L.TOOLTIP_LAST_BOSS, (boss and (boss.name or boss.reason)) or L.NONE_WORD), 0.7, 0.7, 0.7)
        GameTooltip:AddLine("DPS  -    HPS  -", 0.55, 0.55, 0.55)
    else
        local row = RS:StatsFor(member, boss)
        GameTooltip:AddLine(string.format(L.TOOLTIP_LAST, boss.name or L.BOSS_FALLBACK), 0.85, 0.85, 0.85)
        local function metricLine(label, value, r, g, b)
            if type(value) == "nil" or not RS:IsReadable(value) then value = "-" end
            GameTooltip:AddDoubleLine(label, value, r, g, b, 1, 1, 1)
        end
        metricLine("DPS", row and RS:FormatRate(row.dps), T.dps[1], T.dps[2], T.dps[3])
        metricLine("HPS", row and RS:FormatRate(row.hps), T.hps[1], T.hps[2], T.hps[3])
        if member.role == "HEALER" then
            GameTooltip:AddLine(L.MAIN_HPS, 0.55, 0.55, 0.55)
        elseif member.role == "TANK" or member.role == "DAMAGER" then
            GameTooltip:AddLine(L.MAIN_DPS, 0.55, 0.55, 0.55)
        else
            GameTooltip:AddLine(L.NO_ROLE_DPS, 0.55, 0.55, 0.55)
        end
    end
    if not member.online then
        GameTooltip:AddLine(L.OFFLINE, 1, 0.4, 0.4)
    end
    if RS:CanMoveRaid() then
        GameTooltip:AddLine(L.TOOLTIP_DRAG_HINT, 0.45, 0.75, 1)
    end
end

function RS:PaintRow(row)
    local member = row.member
    if not member then
        -- 空槽位也要看得见，这样每队的 5 个位置是固定的。
        row.bg:SetColorTexture(0.10, 0.10, 0.13, 0.42)
        row.bar:SetColorTexture(0.34, 0.34, 0.40, 0.55)
        row.fill:SetWidth(1)
        row.fill:SetVertexColor(0, 0, 0, 0)
        row.icon:Hide()
        row.name:SetText(string.format(L.EMPTY_SLOT, row.slot or 0))
        row.name:SetTextColor(T.dim[1], T.dim[2], T.dim[3], 0.55)
        row.role:SetText("")
        row.value:SetText("")
        row:EnableMouse(RS._drag ~= nil)
        return
    end

    local alt = row.slot % 2 == 0
    local bg = alt and T.rowAlt or T.row
    local alpha = member.online and 1 or 0.45
    row.bg:SetColorTexture(bg[1], bg[2], bg[3], (bg[4] or 0.5) * (member.online and 1 or 0.7))
    local cr, cg, cb = RS:ClassColor(member.classFile)
    row.bar:SetColorTexture(cr, cg, cb, T.barAlpha * alpha)

    local atlas = RS:RoleAtlas(member.role)
    if atlas and row.icon.SetAtlas then
        row.icon:SetAtlas(atlas)
        row.icon:Show()
    else
        row.icon:Hide()
    end
    row.icon:SetVertexColor(1, 1, 1, alpha)

    RS:AttachGear(member)
    row.name:SetText(member.shortName or "?")
    row.name:SetTextColor(cr, cg, cb, alpha)
    row.role:SetText(RS:IlvlText(member))
    row.role:SetTextColor(T.muted[1], T.muted[2], T.muted[3], alpha)

    local text, kind = RS:MetricText(member, self._boss)
    if type(text) == "nil" then text = "-" end
    -- 机密字符串不能比较、拼接，只能原样交给 SetText。
    local isSecret = not RS:IsReadable(text)
    local hasValue = kind ~= nil and (isSecret or text ~= "-")
    row.value:SetText(text)
    local color = T.dim
    if hasValue and kind == "hps" then color = T.hps
    elseif hasValue and kind == "dps" then color = T.dps end
    row.value:SetTextColor(color[1], color[2], color[3], alpha)

    local width = 1
    local stat = RS:StatsFor(member, self._boss)
    local boss = self._boss
    local amount, maxAmount
    if kind == "hps" then
        amount = stat and stat.hps
        maxAmount = boss and boss.maxHps
    elseif kind == "dps" then
        amount = stat and stat.dps
        maxAmount = boss and boss.maxDps
    end
    local rowWidth = row:GetWidth()
    if rowWidth and rowWidth > 4 and RS:IsReadable(amount) and RS:IsReadable(maxAmount)
        and type(amount) == "number" and type(maxAmount) == "number" and maxAmount > 0 then
        width = math.max(1, rowWidth * math.min(1, amount / maxAmount))
    elseif hasValue then
        width = math.max(1, rowWidth * 0.35)
    end
    row.fill:SetWidth(width)
    row.fill:SetVertexColor(cr, cg, cb, (hasValue and 0.55 or 0) * alpha)
    row:EnableMouse(true)
end

function RS:CreateDragGhost()
    local ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetSize(160, ROW_H)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetFrameLevel(100)
    ghost.bg = fill(ghost, { 0.05, 0.05, 0.07, 0.92 })
    ghost.bar = ghost:CreateTexture(nil, "ARTWORK")
    ghost.bar:SetPoint("TOPLEFT")
    ghost.bar:SetPoint("BOTTOMLEFT")
    ghost.bar:SetWidth(3)
    ghost.name = font(ghost, 12, "OUTLINE")
    ghost.name:SetPoint("LEFT", 8, 0)
    ghost.name:SetPoint("RIGHT", -6, 0)
    ghost:Hide()
    self.ghost = ghost

    self.dragDriver = CreateFrame("Frame")
    self.dragDriver:Hide()
    self.dragDriver:SetScript("OnUpdate", function()
        local drag = RS._drag
        if not drag then
            ghost:Hide()
            RS.dragDriver:Hide()
            return
        end
        if not IsMouseButtonDown("LeftButton") then
            RS:FinishDrag()
            return
        end
        if not RS:HasRaidMovePermission() or InCombatLockdown() then
            RS:Print(InCombatLockdown() and L.ERR_COMBAT or L.ERR_NO_PERMISSION)
            RS:EndDrag()
            RS:Refresh()
            return
        end
        local x, y = GetCursorPosition()
        local scale = ghost:GetEffectiveScale()
        ghost:ClearAllPoints()
        ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale + 18, y / scale - 8)
        RS:HighlightDrop(RS:HitTest())
    end)
end

function RS:BeginDrag(member, row)
    local canMove, why = self:CanMoveRaid()
    if not canMove then
        self:Print(why)
        return
    end
    self._drag = { member = member, from = member.subgroup }
    self.ghost.name:SetText((member.shortName or "?") .. "  →")
    local r, g, b = self:ClassColor(member.classFile)
    self.ghost.name:SetTextColor(r, g, b)
    self.ghost.bar:SetColorTexture(r, g, b, 1)
    self.ghost:Show()
    self.dragDriver:Show()
    if row then row:SetAlpha(0.35) end
    self._dragRow = row
end

function RS:EndDrag()
    if self._dragRow then self._dragRow:SetAlpha(1) end
    self._drag = nil
    self._dragRow = nil
    self._hoverKey = nil
    if self.ghost then self.ghost:Hide() end
    if self.dragDriver then self.dragDriver:Hide() end
end

local function cursorInside(frame, cursorX, cursorY)
    if not frame or not frame.GetRect then return false end
    local scale = frame:GetEffectiveScale()
    if not scale or scale == 0 then return false end
    local left, bottom, width, height = frame:GetRect()
    if not left then return false end
    local x, y = cursorX / scale, cursorY / scale
    return x >= left and x <= left + width and y >= bottom and y <= bottom + height
end

function RS:HitTest()
    if not self.groups then return nil, nil, nil end
    local cursorX, cursorY = GetCursorPosition()
    for group = 1, RS.MAX_GROUPS do
        local box = self.groups[group]
        if box:IsShown() and cursorInside(box, cursorX, cursorY) then
            local firstEmpty
            for slot = 1, RS.MAX_SLOTS do
                local row = box.rows[slot]
                if not row.member and not firstEmpty then firstEmpty = slot end
                if cursorInside(row, cursorX, cursorY) then
                    -- 光标落在具体某一行：有人的行是“交换”，空行是“放进这个槽位”。
                    return group, row.member, slot
                end
            end
            return group, nil, firstEmpty
        end
    end
    return nil, nil, nil
end

function RS:HighlightDrop(group, target, slot)
    local key = group and (group .. ":" .. ((target and target.key) or ("s" .. tostring(slot or "-")))) or nil
    if key == self._hoverKey then return end
    self._hoverKey = key
    for g = 1, RS.MAX_GROUPS do
        local box = self.groups[g]
        if box:IsShown() then
            for slotIndex = 1, RS.MAX_SLOTS do
                self:PaintRow(box.rows[slotIndex])
            end
            if g == group then
                box:SetBackdropColor(0.08, 0.16, 0.24, 0.85)
            else
                box:SetBackdropColor(0.03, 0.03, 0.04, 0.65)
            end
        end
    end
    if not group then return end
    local box = self.groups[group]
    local row = slot and box.rows[slot]
    if not row then return end
    local mine = self._drag and row.member and row.member.key == self._drag.member.key
    if mine then return end
    if (target and row.member and row.member.key == target.key) or (not target and not row.member) then
        row.bg:SetColorTexture(0.12, 0.32, 0.52, 0.72)
    end
end

function RS:FinishDrag()
    if not self._drag then return end
    local group, target, slot = self:HitTest()
    if not group then
        self:EndDrag()
        self:Refresh()
        return
    end
    self:DropOn(group, target, slot)
end

function RS:ShowRowMenu(row)
    local member = row and row.member
    if not member or not member.unit or InCombatLockdown() then return end
    if not MenuUtil or not MenuUtil.CreateContextMenu then return end
    MenuUtil.CreateContextMenu(row, function(_, root)
        root:CreateTitle(member.shortName or member.name or "")
        root:CreateButton(L.MENU_INSPECT, function()
            if UnitExists(member.unit) then InspectUnit(member.unit) end
        end)
        root:CreateButton(L.MENU_WHISPER, function()
            ChatFrame_OpenChat("/w " .. (member.name or "") .. " ")
        end)
        root:CreateButton(L.MENU_TRADE, function()
            if UnitExists(member.unit) then InitiateTrade(member.unit) end
        end)
    end)
end

function RS:DropOn(group, target, slot)
    local drag = self._drag
    if not drag or not drag.member then return end
    local member = drag.member
    self:EndDrag()
    if target and target.key == member.key then
        self:Refresh()
        return
    end
    local moved, why = self:MoveMember(member, group, target, slot)
    if not moved and why then self:Print(why) end
    C_Timer.After(0.2, function() RS:Refresh() end)
    self:Refresh()
end

function RS:Layout(roster)
    local shown = {}
    local visible = 0
    if not roster.inGroup then
        shown[1] = true
        visible = 1
    elseif not roster.inRaid then
        shown[1] = true
        visible = 1
    else
        local last = 1
        for group = 1, RS.MAX_GROUPS do
            if #roster.groups[group] > 0 then last = group end
        end
        -- 至少显示到有人的最后一队，再多留一个空队方便拖进去。
        last = math.min(RS.MAX_GROUPS, math.max(2, last + 1))
        if last % 2 == 1 then last = last + 1 end
        for group = 1, last do
            shown[group] = true
            visible = visible + 1
        end
    end

    local placed = 0
    for group = 1, RS.MAX_GROUPS do
        local box = self.groups[group]
        if shown[group] then
            local col = placed % COLS
            local row = math.floor(placed / COLS)
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", col * (GROUP_W + PAD), -row * (box:GetHeight() + PAD))
            box:Show()
            placed = placed + 1
        else
            box:Hide()
        end
    end

    local rows = math.max(1, math.ceil(placed / COLS))
    local height = TITLE_H + 16 + PAD * 2 + rows * (self.groups[1]:GetHeight() + PAD) - PAD
    self.frame:SetSize(GROUP_W * math.min(COLS, placed) + PAD * (math.min(COLS, placed) + 1), height)
end

function RS:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    local roster = self:GetRoster()
    if not self._boss or self._boss._stale or not self._boss.available then
        self._boss = self:GetLastBossStats()
    end
    local boss = self._boss

    if roster.simulated then
        self.titleText:SetText(string.format(L.TITLE_COUNT_DEBUG, roster.count))
        if self._simLock then
            self.subText:SetText(L.SUB_DEBUG_LOCK)
        else
            local bossName = boss and boss.name or L.SIM_BOSS
            self.subText:SetText(string.format(L.SUB_DEBUG, bossName))
        end
    elseif not roster.inGroup then
        self.titleText:SetText(L.ADDON_NAME)
        self.subText:SetText(L.SUB_SOLO)
    else
        local lead = (UnitIsGroupLeader("player") and L.LEADER) or (UnitIsGroupAssistant("player") and L.ASSISTANT) or L.MEMBER
        self.titleText:SetText(string.format(L.TITLE_COUNT, roster.count))
        if not roster.inRaid then
            self.subText:SetText(L.SUB_PARTY_ONLY)
        elseif not self:HasRaidMovePermission() then
            self.subText:SetText(L.SUB_NO_PERMISSION)
        elseif InCombatLockdown() then
            self.subText:SetText(L.SUB_COMBAT)
        elseif boss.available then
            local label = boss.matched and L.LABEL_LAST or L.LABEL_RECENT
            self.subText:SetText(string.format(L.SUB_BOSS_LINE, label, boss.name or L.BOSS_FALLBACK))
        else
            self.subText:SetText((boss.reason or L.NO_PREVIOUS_BOSS) .. "    ·  " .. lead)
        end
    end
    if self.dragHint then
        local canDrag = roster.inRaid and self:HasRaidMovePermission() and not InCombatLockdown()
        if canDrag then
            self.dragHint:SetText(L.DRAG_HINT)
            self.dragHint:SetTextColor(T.dim[1], T.dim[2], T.dim[3], T.dim[4] or 1)
        else
            self.dragHint:SetText("")
        end
    end

    self:Layout(roster)
    for group = 1, RS.MAX_GROUPS do
        local box = self.groups[group]
        if not box:IsShown() then
        else
            local members = self:GroupSlots(roster, group)
            local count = #(roster.groups[group] or {})
            box.header.count:SetText(count .. "/" .. RS.MAX_SLOTS)
            box.header.label:SetTextColor(1, 1, 1, count > 0 and 0.93 or 0.45)
            for slot = 1, RS.MAX_SLOTS do
                local row = box.rows[slot]
                row.member = members[slot]
                self:PaintRow(row)
            end
            box:SetBackdropColor(0.03, 0.03, 0.04, 0.65)
        end
    end
end

function RS:Toggle(forceShow)
    self:CreateWindow()
    if forceShow then
        self.frame:Show()
        return
    end
    if self.frame:IsShown() then self.frame:Hide() else self.frame:Show() end
end

function RS:SetupMinimap()
    if self.button then return end
    local button = CreateFrame("Button", "RaidSpotMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture(136477) -- Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(21, 21)
    -- 金圈纹理的圆心在按钮中心偏右下 (0.65, -0.23)，对齐它。
    icon:SetPoint("CENTER", 0.65, -0.23)
    if not icon:SetTexture("Interface\\AddOns\\RaidSpot\\Media\\icon.tga") then
        icon:SetAtlas("groupfinder-icon-role-large-leader")
    end
    icon:SetVertexColor(1, 1, 1, 1)
    button.icon = icon

    local overlay = button:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetPoint("TOPLEFT")
    overlay:SetTexture(136430) -- Interface\\Minimap\\MiniMap-TrackingBorder

    local function place()
        local angle = (RS.db and RS.db.minimap and RS.db.minimap.angle) or 220
        local radius = (Minimap:GetWidth() / 2) + 5
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", math.cos(math.rad(angle)) * radius, math.sin(math.rad(angle)) * radius)
    end
    button:SetScript("OnDragStart", function(self)
        self.dragging = true
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            RS.db.minimap.angle = angle
            place()
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self.dragging = false
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            RS.db.minimap.hide = true
            button:Hide()
            RS:Print(L.MINIMAP_HIDE_MSG)
            return
        end
        RS:Toggle()
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L.ADDON_NAME, 1, 1, 1)
        GameTooltip:AddLine(L.MINIMAP_LMB, 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L.MINIMAP_DRAG, 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L.MINIMAP_RMB, 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.button = button
    place()
    if self.db and self.db.minimap and self.db.minimap.hide then button:Hide() else button:Show() end

    if RS.InstallFrameOrderHook then RS:InstallFrameOrderHook() end

    if Menu and Menu.ModifyMenu and not RS._unitMenu then
        RS._unitMenu = true
        Menu.ModifyMenu("MENU_UNIT_SELF", function(_, root)
            if not RS:HasRaidMovePermission() then return end
            root:CreateDivider()
            root:CreateButton(L.MENU_OPEN, function()
                if RS.Toggle then RS:Toggle(true) end
            end)
        end)
    end

    local old = SlashCmdList.RAIDSPOT
    SlashCmdList.RAIDSPOT = function(msg)
        msg = (msg or ""):lower()
        if msg:find("button") or msg:find("minimap") then
            RS.db.minimap.hide = false
            button:Show()
            place()
            return
        end
        old(msg)
    end
end
