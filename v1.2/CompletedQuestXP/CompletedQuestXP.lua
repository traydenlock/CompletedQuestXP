-- Completed Quest XP
-- Displays the total XP reward of all completed quests currently in the quest log.

local ADDON_NAME = ...

local defaults = {
    point = "TOP",
    relPoint = "TOP",
    x = 0,
    y = -120,
    locked = false,
    showPercent = true,
    sound = true,
}

local db
local completedList = {} -- { {title=, xp=}, ... } for the tooltip
local totalXP = 0
local updatePending = false

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function FormatNumber(n)
    local s = tostring(math.floor(n))
    local formatted, k = s, 0
    repeat
        formatted, k = formatted:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until k == 0
    return formatted
end

-- The Forever client can return "secret" values to addons; never do math on them.
local function IsSafeNumber(v)
    if type(v) ~= "number" then return false end
    if issecretvalue and issecretvalue(v) then return false end
    return true
end

local function IsQuestDone(questID)
    if C_QuestLog.IsFailed and C_QuestLog.IsFailed(questID) then
        return false
    end
    -- ReadyForTurnIn also covers objective-less "talk to X" quests.
    if C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(questID) then
        return true
    end
    return C_QuestLog.IsComplete(questID) and true or false
end

local function GetRewardXP(questID)
    if not GetQuestLogRewardXP then return 0 end
    local xp = GetQuestLogRewardXP(questID)
    return IsSafeNumber(xp) and xp or 0
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local frame = CreateFrame("Frame", "CompletedQuestXPFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
frame:SetSize(140, 22)
frame:SetFrameStrata("MEDIUM")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")

if frame.SetBackdrop then
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0, 0, 0, 0.6)
    frame:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
end

local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
text:SetPoint("CENTER")
text:SetText("Quest XP: 0")

frame:SetScript("OnDragStart", function(self)
    if not db.locked then self:StartMoving() end
end)

frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    db.point, db.relPoint, db.x, db.y = point, relPoint, x, y
end)

local CHECK_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"

-- XP still needed to reach the next level, or nil if unknown / max level.
local function GetXPToLevel()
    if IsPlayerAtEffectiveMaxLevel and IsPlayerAtEffectiveMaxLevel() then return nil end
    local cur, max = UnitXP("player"), UnitXPMax("player")
    if not (IsSafeNumber(cur) and IsSafeNumber(max)) or max <= 0 then return nil end
    return max - cur
end

frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Completed Quest XP")
    if #completedList == 0 then
        GameTooltip:AddLine("No completed quests in your log.", 0.7, 0.7, 0.7)
    else
        for _, q in ipairs(completedList) do
            GameTooltip:AddDoubleLine(q.title, FormatNumber(q.xp), 1, 1, 1, 0.6, 0.8, 1)
        end
    end
    local needed = GetXPToLevel()
    if needed then
        GameTooltip:AddLine(" ")
        if totalXP >= needed then
            GameTooltip:AddLine(CHECK_ICON .. " Enough to level up (" .. FormatNumber(totalXP - needed) .. " extra)", 0.2, 1, 0.2)
        else
            GameTooltip:AddLine(FormatNumber(needed - totalXP) .. " more XP needed to level", 1, 0.6, 0.2)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(db.locked and "Locked (/cqxp unlock to move)" or "Drag to move (/cqxp lock)", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end)

frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function ApplyPosition()
    frame:ClearAllPoints()
    frame:SetPoint(db.point, UIParent, db.relPoint, db.x, db.y)
end

-- Level-up "ding" sound: SoundKit 888 (LEVELUP).
local function PlayDing()
    local kit = (SOUNDKIT and SOUNDKIT.LEVELUP) or 888
    PlaySound(kit, "SFX")
end

local wasEnough = false
local alertsReady = false -- suppressed briefly after login so the initial scan doesn't alert

local function CheckThreshold(isEnough)
    if isEnough and not wasEnough and alertsReady then
        print("|cff99ccffCompletedQuestXP|r: " .. CHECK_ICON ..
            " |cff33ff33Your completed quests now have enough XP to reach the next level!|r")
        if db.sound then PlayDing() end
    end
    wasEnough = isEnough
end

local function UpdateText()
    local s = "Quest XP: |cffffffff" .. FormatNumber(totalXP) .. "|r"
    if db.showPercent then
        local maxXP = UnitXPMax("player")
        if IsSafeNumber(maxXP) and maxXP > 0 and totalXP > 0 then
            s = s .. string.format(" |cff99ccff(%.0f%%)|r", totalXP / maxXP * 100)
        end
    end
    local needed = GetXPToLevel()
    local isEnough = needed ~= nil and totalXP > 0 and totalXP >= needed
    if isEnough then
        s = s .. " " .. CHECK_ICON
    end
    CheckThreshold(isEnough)
    text:SetText(s)
    frame:SetWidth(math.max(100, text:GetStringWidth() + 20))
end

---------------------------------------------------------------------------
-- Quest scanning
---------------------------------------------------------------------------
local function Scan()
    updatePending = false
    wipe(completedList)
    totalXP = 0

    -- C_QuestLog.GetNumQuestLogEntries returns (numEntries, numQuests).
    local numEntries = C_QuestLog.GetNumQuestLogEntries()

    for i = 1, numEntries do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and not info.isHidden and info.questID and info.questID > 0 then
            if IsQuestDone(info.questID) then
                local xp = GetRewardXP(info.questID)
                if xp > 0 then
                    totalXP = totalXP + xp
                    completedList[#completedList + 1] = { title = info.title or ("Quest " .. info.questID), xp = xp }
                end
            end
        end
    end

    table.sort(completedList, function(a, b) return a.xp > b.xp end)
    UpdateText()
end

local function RequestScan()
    if updatePending then return end
    updatePending = true
    C_Timer.After(0.25, Scan) -- throttle: QUEST_LOG_UPDATE fires in bursts
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_REMOVED")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("PLAYER_XP_UPDATE")

frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        CompletedQuestXPDB = CompletedQuestXPDB or {}
        db = CompletedQuestXPDB
        for k, v in pairs(defaults) do
            if db[k] == nil then db[k] = v end
        end
        ApplyPosition()
        UpdateText()
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Quest data can trickle in after login/reload; record the starting
        -- state silently, then start alerting on real crossings.
        alertsReady = false
        C_Timer.After(5, function() alertsReady = true end)
        RequestScan()
    elseif event == "UNIT_QUEST_LOG_CHANGED" then
        if arg1 == "player" then RequestScan() end
    elseif event == "PLAYER_XP_UPDATE" then
        UpdateText() -- only the % changes
    else
        RequestScan()
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_COMPLETEDQUESTXP1 = "/cqxp"
SlashCmdList["COMPLETEDQUESTXP"] = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "lock" then
        db.locked = true
        print("|cff99ccffCompletedQuestXP|r: frame locked.")
    elseif msg == "unlock" then
        db.locked = false
        print("|cff99ccffCompletedQuestXP|r: frame unlocked, drag to move.")
    elseif msg == "reset" then
        db.point, db.relPoint, db.x, db.y = defaults.point, defaults.relPoint, defaults.x, defaults.y
        ApplyPosition()
        print("|cff99ccffCompletedQuestXP|r: position reset.")
    elseif msg == "percent" then
        db.showPercent = not db.showPercent
        UpdateText()
        print("|cff99ccffCompletedQuestXP|r: percent of level " .. (db.showPercent and "shown." or "hidden."))
    elseif msg == "sound" then
        db.sound = not db.sound
        print("|cff99ccffCompletedQuestXP|r: level-up sound " .. (db.sound and "on." or "off."))
        if db.sound then PlayDing() end
    elseif msg == "test" then
        print("|cff99ccffCompletedQuestXP|r: " .. CHECK_ICON ..
            " |cff33ff33Your completed quests now have enough XP to reach the next level!|r (test)")
        if db.sound then PlayDing() end
    elseif msg == "hide" then
        frame:Hide()
    elseif msg == "show" then
        frame:Show()
        RequestScan()
    else
        print("|cff99ccffCompletedQuestXP|r commands: /cqxp lock | unlock | reset | percent | sound | test | show | hide")
    end
end
