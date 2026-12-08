--[[ //ESP V2.4 — Weaver Module\\ ]]
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

local ESP = {}
ESP.__index = ESP

local DEFAULTS = {
    ESPEnabled          = true,
    ESPShowText         = true,
    ESPMaxDistance      = 500,
    ESPUseDistanceLimit = true,
    ESP_ANCHOR_PART     = "HumanoidRootPart",
    ESP_NAME_FORMAT     = "Split", 
    ESP_STUDS_OFFSET    = Vector3.new(0, 2, 0),  
    ESP_TOP_OFFSET      = Vector3.new(0, 2.5, 0),
    ESP_BOTTOM_OFFSET   = Vector3.new(0, -3, 0), 
    ESP_NAME_WIDTH      = 120,
    ESP_USE_RICHTEXT    = true,
    ESPUseTeamColor     = true,
    ESPFriendColor      = true,
    ESPWhitelist        = {},
    ESPBlacklist        = {},
    INTEGRATION_ENABLED = true,
    SIGHT_THRESHOLD     = 0.1,
    
    HL_FILL_ENABLED        = true,
    HL_OUTLINE_ENABLED     = true,
    HL_FILL_NONE           = 0.9,
    HL_FILL_SEEN           = 0.5,
    HL_FILL_AIMING         = 0.5,
    HL_OUTLINE_DYNAMIC     = true, 
    HL_OUTLINE_NONE        = 0.9,
    HL_OUTLINE_SEEN        = 0.5,
    HL_OUTLINE_AIMING      = 0.5,

    -- Target Part Highlight
    TARGET_HIGHLIGHT_ENABLED = true,
    TARGET_HIGHLIGHT_COLOR_MODE = "Fixed", -- "Fixed" | "Team" | "Health"
    TARGET_HIGHLIGHT_FIXED_COLOR = Color3.fromRGB(255, 100, 100),

    FLASH_ENABLED  = true,
    FLASH_DURATION = 0.6,
    FLASH_CYCLES   = 3,
    FLASH_LOW      = 0.1,
    FLASH_HIGH     = 0.9,
    
    NT_ALPHA_BASE   = 0.6,
    NT_ALPHA_SIGHT  = 0.3,
    NT_ALPHA_LOOK   = 0.0,
    NT_ALPHA_AIM_CONFIRMATION = 0.8, -- Opacity when AimTools targets them
    NT_SIZE_BASE    = 11,
    NT_SIZE_SIGHT   = 14,
    NT_SIZE_LOOK    = 18,
    NT_BOLD_ON_LOOK = true,
    NT_OFFSET_X     = 0,
    NT_OFFSET_Y     = -20,
    NT_LINE_SPACING = -5,

    ESP_SHOW_TOOL        = true,
    ESP_TOOL_FORMAT      = "Brackets",
    ESP_TOOL_COLOR_MODE  = "White",
    ESP_TOOL_FIXED_COLOR = Color3.fromRGB(255, 200, 80),
    ESP_TOOL_SIZE_DELTA  = -1,
    ESP_TOOL_BOLD        = false,

    HB_ENABLED        = true,
    HB_POSITION       = "Left",       
    HB_ORIENTATION    = "Vertical", 
    HB_SCALE_WITH_DISTANCE = true, 
    HB_DISTANCE_SCALE_MIN  = 0.3,
    HB_OFFSET_X       = 0,
    HB_OFFSET_Y       = 0,
    HB_OFFSET_Z       = 0,
    HB_LENGTH         = 60,
    HB_THICKNESS      = 3,
    HB_BG_COLOR       = Color3.fromRGB(20, 20, 20),
    HB_BG_TRANSPARENCY = 0.5,
    HB_FILL_COLOR     = nil,
    HB_ROUNDED        = false,
    HB_CORNER_RADIUS  = 3,
    HB_BORDER         = true,
    HB_BORDER_COLOR   = Color3.fromRGB(0, 0, 0),
    HB_BORDER_THICKNESS = 1,
    HB_USE_TEAM_COLOR_FILL = true,
    HB_USE_TEAM_COLOR_TEXT = false,
    HB_LOWHP_OVERRIDE_ENABLED = true,
    HB_LOWHP_THRESHOLD        = 0.33,
    HB_LOWHP_FILL_TOP         = Color3.fromRGB(255, 0, 0),
    HB_LOWHP_FILL_BOTTOM      = Color3.fromRGB(0, 0, 0),
    HB_LOWHP_TEXT_TOP         = Color3.fromRGB(255, 120, 120),
    HB_LOWHP_TEXT_BOTTOM      = Color3.fromRGB(180, 0, 0),
    HB_ALPHA_BASE  = 0.3,
    HB_ALPHA_SIGHT = 0.15,
    HB_ALPHA_LOOK  = 0.0,
    HB_BG_EXTRA_TRANSPARENCY     = 0.15,
    HB_NUMBER_EXTRA_TRANSPARENCY = 0.0,
    HB_SHOW_NUMBER       = false,
    HB_NUMBER_POSITION   = "Inside",
    HB_NUMBER_SIZE       = 13,
    HB_NUMBER_COLOR      = Color3.fromRGB(255, 255, 255),
    HB_NUMBER_SHOW_MAX   = true,

    CENTER_OVERRIDE_ENABLED = true,
    CENTER_FALLOFF_DEGREES  = 45,
    CENTER_MAX_ALPHA        = 0.95,
    SCALE_ENABLED          = false,
    SCALE_REFERENCE_HEIGHT = 140,
    SCALE_MIN              = 0.7,
    SCALE_MAX              = 1.5,
    UPDATE_INTERVAL = 0,
    _BUS = nil,
}

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function getTeamColor(player)
    local ok, team = pcall(function() return player.Team end)
    if not ok or not team then return nil end
    local ok2, brick = pcall(function() return team.TeamColor end)
    if not ok2 or not brick or brick == BrickColor.new("Neutral") then return nil end
    return brick.Color
end
local function healthGradient(pct) return Color3.fromRGB(255 * (1 - clamp(pct,0,1)), 255 * clamp(pct,0,1), 0) end
local function distanceGradient(dist, maxDist) return Color3.fromRGB(255 * clamp(dist/math.max(maxDist or 1000,1),0,1), 255 * (1 - clamp(dist/math.max(maxDist or 1000,1),0,1)), 0) end
local function hexColor(c) return string.format("#%02X%02X%02X", math.floor(c.R*255), math.floor(c.G*255), math.floor(c.B*255)) end

local function resolveHealthColor(pct, teamColor, cfg, mode)
    if cfg.HB_LOWHP_OVERRIDE_ENABLED and pct < cfg.HB_LOWHP_THRESHOLD then
        local t = pct / math.max(cfg.HB_LOWHP_THRESHOLD, 1e-3)
        if mode == "fill" then return cfg.HB_LOWHP_FILL_BOTTOM:Lerp(cfg.HB_LOWHP_FILL_TOP, t) end
        return cfg.HB_LOWHP_TEXT_BOTTOM:Lerp(cfg.HB_LOWHP_TEXT_TOP, t)
    end
    if mode == "fill" then
        if cfg.HB_USE_TEAM_COLOR_FILL and teamColor then return teamColor end
        if cfg.HB_FILL_COLOR then return cfg.HB_FILL_COLOR end
        return healthGradient(pct)
    end
    if cfg.HB_USE_TEAM_COLOR_TEXT and teamColor then return teamColor end
    return cfg.HB_NUMBER_COLOR
end

function ESP.new(overrides)
    local self = setmetatable({}, ESP)
    self.config = {}
    for k, v in pairs(DEFAULTS) do self.config[k] = v end
    if overrides then
        for k, v in pairs(overrides) do
            if type(v) == "table" and type(self.config[k]) == "table" then
                local merged = {}; for kk, vv in pairs(self.config[k]) do merged[kk] = vv end
                for kk, vv in pairs(v) do merged[kk] = vv end
                self.config[k] = merged
            else self.config[k] = v end
        end
    end
    self._objects, self._connections, self._running, self._lastUpdate, self._nameColors = {}, {}, false, 0, {}
    return self
end

function ESP:_track(conn) self._connections[#self._connections + 1] = conn; return conn end

function ESP:_getNameColor(player)
    local cached = self._nameColors[player]; if cached then return cached end
    local username, display = player.Name:lower(), player.DisplayName:lower()
    local function matches(tbl)
        for _, str in ipairs(tbl) do
            str = str:lower()
            if username:find(str, 1, true) or display:find(str, 1, true) then return true end
        end
        return false
    end
    local color
    if matches(self.config.ESPBlacklist) then color = Color3.fromRGB(255, 0, 0)
    elseif matches(self.config.ESPWhitelist) then color = Color3.fromRGB(255, 255, 0)
    elseif self.config.ESPFriendColor then
        local ok, isFriend = pcall(function() return LocalPlayer:IsFriendsWith(player.UserId) end)
        if ok and isFriend then color = Color3.fromRGB(255, 255, 255) end
    end
    if not color and self.config.ESPUseTeamColor then color = getTeamColor(player) end
    if not color then color = Color3.fromRGB(255, 255, 255) end
    self._nameColors[player] = color
    return color
end

function ESP:_getThreatState(player)
    local cfg = self.config
    if not cfg.INTEGRATION_ENABLED or not cfg._BUS or not cfg._BUS.ViewLines then return "none", 0, false end
    local hit = cfg._BUS.ViewLines.Hit[player] == true
    local vis = cfg._BUS.ViewLines.Visibility[player] or 0
    local seen = vis >= cfg.SIGHT_THRESHOLD
    if hit then return "aiming", vis, true end
    if seen then return "seen", vis, false end
    return "none", vis, false
end

function ESP:_computeScreenScale(char, root)
    if not self.config.SCALE_ENABLED then return 1.0 end
    local cam = workspace.CurrentCamera; if not cam then return 1.0 end
    local head = char:FindFirstChild("Head"); if not head then return 1.0 end
    local headScreen = cam:WorldToViewportPoint(head.Position)
    local feetScreen = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 2.5, 0))
    local h = math.abs(headScreen.Y - feetScreen.Y)
    if h < 1 then return self.config.SCALE_MAX end
    return clamp(self.config.SCALE_REFERENCE_HEIGHT / h, self.config.SCALE_MIN, self.config.SCALE_MAX)
end

function ESP:_centerFactor(worldPos)
    if not self.config.CENTER_OVERRIDE_ENABLED then return 0 end
    local cam = workspace.CurrentCamera; if not cam then return 0 end
    local toTarget = worldPos - cam.CFrame.Position
    local d = toTarget.Magnitude; if d < 1e-4 then return 0 end
    toTarget = toTarget / d
    local dot, cosFalloff = cam.CFrame.LookVector:Dot(toTarget), math.cos(math.rad(self.config.CENTER_FALLOFF_DEGREES))
    if dot <= cosFalloff then return 0 end
    return (dot - cosFalloff) / (1 - cosFalloff)
end

function ESP:_createObject(player)
    if self._objects[player] then return self._objects[player] end
    local cfg = self.config

    local highlight = Instance.new("Highlight")
    highlight.DepthMode, highlight.Enabled, highlight.Parent = Enum.HighlightDepthMode.AlwaysOnTop, false, CoreGui

    local targetHighlight = Instance.new("Highlight")
    targetHighlight.DepthMode, targetHighlight.Enabled, targetHighlight.Parent = Enum.HighlightDepthMode.AlwaysOnTop, false, CoreGui

    local bbTop = Instance.new("BillboardGui")
    bbTop.AlwaysOnTop, bbTop.LightInfluence, bbTop.Size, bbTop.Enabled, bbTop.ClipsDescendants = true, 0, UDim2.fromOffset(100, 32), false, false

    local bbBottom = nil
    if cfg.ESP_NAME_FORMAT == "Split" then
        bbBottom = Instance.new("BillboardGui")
        bbBottom.AlwaysOnTop, bbBottom.LightInfluence, bbBottom.Size, bbBottom.Enabled, bbBottom.ClipsDescendants = true, 0, UDim2.fromOffset(100, 32), false, false
    end

    local function makeLabel(parent, name, isBold)
        local lbl = Instance.new("TextLabel")
        lbl.Name, lbl.RichText, lbl.BackgroundTransparency, lbl.Font = name, cfg.ESP_USE_RICHTEXT, 1, isBold and Enum.Font.GothamBold or Enum.Font.GothamMedium
        lbl.TextScaled, lbl.TextSize, lbl.TextColor3, lbl.TextStrokeTransparency, lbl.TextStrokeColor3 = false, cfg.NT_SIZE_BASE, Color3.new(1,1,1), 0.3, Color3.new(0,0,0)
        lbl.Text, lbl.ClipsDescendants, lbl.Visible, lbl.Parent = "", false, false, parent
        return lbl
    end

    local tool, name, sub = makeLabel(bbTop, "Tool", cfg.ESP_TOOL_BOLD), makeLabel(bbTop, "Name", false), makeLabel(bbTop, "Sub", false)
    if bbBottom then name.Parent = bbBottom end

    local hbBillboard = Instance.new("BillboardGui")
    hbBillboard.AlwaysOnTop, hbBillboard.LightInfluence, hbBillboard.Enabled, hbBillboard.ClipsDescendants = true, 0, false, false

    local hbBack = Instance.new("Frame")
    hbBack.BackgroundColor3, hbBack.BackgroundTransparency, hbBack.BorderSizePixel, hbBack.Visible, hbBack.Parent = cfg.HB_BG_COLOR, cfg.HB_BG_TRANSPARENCY, 0, cfg.HB_ENABLED, hbBillboard
    if cfg.HB_BORDER then
        local stroke = Instance.new("UIStroke"); stroke.Color, stroke.Thickness, stroke.Parent = cfg.HB_BORDER_COLOR, cfg.HB_BORDER_THICKNESS, hbBack
    end
    if cfg.HB_ROUNDED then
        local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(0, cfg.HB_CORNER_RADIUS), hbBack
    end

    local hbFill = Instance.new("Frame")
    hbFill.BackgroundColor3, hbFill.BorderSizePixel, hbFill.Size, hbFill.Parent = Color3.fromRGB(0, 255, 0), 0, UDim2.fromScale(1, 1), hbBack
    if cfg.HB_ROUNDED then
        local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(0, cfg.HB_CORNER_RADIUS), hbFill
    end

    local hbNum
    if cfg.HB_SHOW_NUMBER then
        hbNum = Instance.new("TextLabel")
        hbNum.BackgroundTransparency, hbNum.Font, hbNum.TextScaled, hbNum.TextSize = 1, Enum.Font.GothamBold, false, cfg.HB_NUMBER_SIZE
        hbNum.TextColor3, hbNum.TextStrokeTransparency, hbNum.TextStrokeColor3, hbNum.Text, hbNum.Parent = cfg.HB_NUMBER_COLOR, 0.3, Color3.new(0,0,0), "", hbBillboard
    end

    self._objects[player] = { highlight = highlight, targetHighlight = targetHighlight, bbTop = bbTop, bbBottom = bbBottom, tool = tool, name = name, sub = sub, hbBillboard = hbBillboard, hbBack = hbBack, hbFill = hbFill, hbNum = hbNum, threatState = "none", flashStart = nil }
    return self._objects[player]
end

function ESP:_removeObject(player)
    local obj = self._objects[player]; if not obj then return end
    if obj.highlight then obj.highlight:Destroy() end
    if obj.targetHighlight then obj.targetHighlight:Destroy() end
    if obj.bbTop then obj.bbTop:Destroy() end
    if obj.bbBottom then obj.bbBottom:Destroy() end
    if obj.hbBillboard then obj.hbBillboard:Destroy() end
    self._objects[player], self._nameColors[player] = nil, nil
end

function ESP:_computeFlashTransparency(t)
    local cfg = self.config
    local cycleDur = cfg.FLASH_DURATION / math.max(cfg.FLASH_CYCLES, 1)
    local phase = (t % cycleDur) / cycleDur
    return cfg.FLASH_LOW + (1 - math.abs(2 * phase - 1)) * (cfg.FLASH_HIGH - cfg.FLASH_LOW)
end

function ESP:_applyLayout(obj, scale, threatState, ntSize, dist)
    local cfg = self.config
    local isSplit = (cfg.ESP_NAME_FORMAT == "Split")
    local toolSize = math.max(6, ntSize + cfg.ESP_TOOL_SIZE_DELTA)
    local nameH, subH, toolH, spacing = ntSize + 6, ntSize + 4, toolSize + 6, cfg.NT_LINE_SPACING
    local y, topH = 0, 0
    
    if isSplit then
        topH = subH + (obj.tool.Visible and (toolH + spacing) or 0)
    else
        topH = nameH + spacing + subH + (obj.tool.Visible and (toolH + spacing) or 0)
    end

    obj.bbTop.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, topH)

    if isSplit then
        obj.bbBottom.Size, obj.name.Position, obj.name.Size, obj.name.Visible = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, nameH), UDim2.fromOffset(0, 0), UDim2.fromOffset(cfg.ESP_NAME_WIDTH, nameH), true
        obj.sub.Position, obj.sub.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(cfg.ESP_NAME_WIDTH, subH)
        y = subH + spacing
        if obj.tool.Visible then obj.tool.Position, obj.tool.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(cfg.ESP_NAME_WIDTH, toolH) end
    else
        obj.name.Position, obj.name.Size, y = UDim2.fromOffset(0, 0), UDim2.fromOffset(cfg.ESP_NAME_WIDTH, nameH), nameH + spacing
        obj.sub.Position, obj.sub.Size, y = UDim2.fromOffset(0, y), UDim2.fromOffset(cfg.ESP_NAME_WIDTH, subH), y + subH + spacing
        if obj.tool.Visible then obj.tool.Position, obj.tool.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(cfg.ESP_NAME_WIDTH, toolH) end
    end

    if cfg.HB_ENABLED then
        local scaleFactor = 1
        if cfg.HB_SCALE_WITH_DISTANCE then
            local distRatio = math.clamp(dist / math.max(cfg.ESPMaxDistance, 1), 0, 1)
            scaleFactor = 1 - (1 - cfg.HB_DISTANCE_SCALE_MIN) * distRatio
        end
        local hbLen = cfg.HB_LENGTH * scaleFactor
        local hbThick = cfg.HB_THICKNESS * scaleFactor
        local isVert = (cfg.HB_ORIENTATION == "Vertical")
        local bW, bH = isVert and hbThick or hbLen, isVert and hbLen or hbThick
        obj.hbBillboard.Size, obj.hbBack.Size = UDim2.fromOffset(bW, bH), UDim2.fromScale(1, 1)
        if obj.hbNum then obj.hbNum.Size, obj.hbNum.Position = UDim2.fromScale(1, 1), UDim2.fromScale(0, 0) end
    end
end

function ESP:_getHealth(char) local hum = char:FindFirstChildOfClass("Humanoid"); return hum and hum.Health or 0 end
function ESP:_getMaxHealth(char) local hum = char:FindFirstChildOfClass("Humanoid"); return hum and hum.MaxHealth > 0 and hum.MaxHealth or 100 end
function ESP:_getToolName(char) local tool = char:FindFirstChildOfClass("Tool"); return tool and tool.Name or nil end

function ESP:_updatePlayer(player, now)
    local cfg = self.config
    local char, root = player.Character, nil
    if char then root = char:FindFirstChild(cfg.ESP_ANCHOR_PART) or char:FindFirstChild("HumanoidRootPart") end
    local head = char and (char:FindFirstChild("Head") or root)
    if not root or not root:IsA("BasePart") then self:_removeObject(player); return end
    
    local myChar, myRoot = LocalPlayer.Character, LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end
    
    local dist = math.floor((myRoot.Position - root.Position).Magnitude)
    if cfg.ESPUseDistanceLimit and dist > cfg.ESPMaxDistance then self:_removeObject(player); return end

    local obj = self:_createObject(player)
    local threatState, vis = self:_getThreatState(player)
    
    local isAimConfirmed = cfg._BUS and cfg._BUS.ViewLines and cfg._BUS.ViewLines.ValidTarget[player] == true
    local targetPartName = cfg._BUS and cfg._BUS.AimTools and cfg._BUS.AimTools.TargetPart

    if threatState == "aiming" and obj.threatState ~= "aiming" and cfg.FLASH_ENABLED then obj.flashStart = now end
    if threatState ~= "aiming" then obj.flashStart = nil end
    obj.threatState = threatState

    local fillTransp, outlineTransp
    if threatState == "none" then
        fillTransp = cfg.HL_FILL_NONE
        outlineTransp = cfg.HL_OUTLINE_DYNAMIC and cfg.HL_OUTLINE_NONE or cfg.HL_OUTLINE_NONE
    elseif threatState == "seen" then
        fillTransp = cfg.HL_FILL_SEEN
        outlineTransp = cfg.HL_OUTLINE_DYNAMIC and cfg.HL_OUTLINE_SEEN or cfg.HL_OUTLINE_NONE
    else
        fillTransp = cfg.HL_FILL_AIMING
        outlineTransp = cfg.HL_OUTLINE_DYNAMIC and cfg.HL_OUTLINE_AIMING or cfg.HL_OUTLINE_NONE
    end

    if obj.flashStart then
        local elapsed = now - obj.flashStart
        if elapsed < cfg.FLASH_DURATION then
            local flashTransp = self:_computeFlashTransparency(elapsed)
            fillTransp = flashTransp
            outlineTransp = flashTransp
        else
            obj.flashStart = nil
            fillTransp = cfg.HL_FILL_AIMING
            outlineTransp = cfg.HL_OUTLINE_DYNAMIC and cfg.HL_OUTLINE_AIMING or cfg.HL_OUTLINE_NONE
        end
    end

    local nameColor = self:_getNameColor(player)
    obj.highlight.Adornee, obj.highlight.Enabled = char, true
    obj.highlight.FillColor, obj.highlight.OutlineColor = nameColor, nameColor
    obj.highlight.FillTransparency    = cfg.HL_FILL_ENABLED and fillTransp or 1
    obj.highlight.OutlineTransparency = cfg.HL_OUTLINE_ENABLED and outlineTransp or 1

    -- Target Part Highlight
    if cfg.TARGET_HIGHLIGHT_ENABLED and isAimConfirmed and targetPartName then
        local partToHighlight = nil
        for _, p in ipairs(char:GetChildren()) do
            if p:IsA("BasePart") then
                local mapped = string.upper(p.Name):gsub("%s", "")
                if mapped:find(targetPartName:gsub("%.", "")) or targetPartName:find(mapped) then
                    partToHighlight = p; break
                end
            end
        end
        if partToHighlight then
            obj.targetHighlight.Adornee = partToHighlight
            obj.targetHighlight.Enabled = true
            
            local thColor
            if cfg.TARGET_HIGHLIGHT_COLOR_MODE == "Team" then thColor = getTeamColor(player) or nameColor
            elseif cfg.TARGET_HIGHLIGHT_COLOR_MODE == "Health" then thColor = healthGradient(self:_getHealth(char) / math.max(self:_getMaxHealth(char), 1))
            else thColor = cfg.TARGET_HIGHLIGHT_FIXED_COLOR end
            
            obj.targetHighlight.FillColor, obj.targetHighlight.OutlineColor = thColor, thColor
            obj.targetHighlight.FillTransparency, obj.targetHighlight.OutlineTransparency = 0.2, 0.0
        else
            obj.targetHighlight.Enabled = false
        end
    else
        obj.targetHighlight.Enabled = false
    end

    local scale = self:_computeScreenScale(char, root)
    local ntAlpha, ntSize
    if threatState == "aiming" then ntAlpha, ntSize = cfg.NT_ALPHA_LOOK, cfg.NT_SIZE_LOOK
    elseif threatState == "seen" then ntAlpha, ntSize = cfg.NT_ALPHA_SIGHT, cfg.NT_SIZE_SIGHT
    else ntAlpha, ntSize = cfg.NT_ALPHA_BASE, cfg.NT_SIZE_BASE end

    local cf = self:_centerFactor(root.Position)
    if cf > 0 then
        -- If Aim Confirmed, use NT_ALPHA_AIM_CONFIRMATION instead of CENTER_MAX_ALPHA
        local targetFadeAlpha = isAimConfirmed and cfg.NT_ALPHA_AIM_CONFIRMATION or cfg.CENTER_MAX_ALPHA
        ntAlpha = ntAlpha + (targetFadeAlpha - ntAlpha) * cf
    end

    local hbAlpha = threatState == "aiming" and cfg.HB_ALPHA_LOOK or (threatState == "seen" and cfg.HB_ALPHA_SIGHT or cfg.HB_ALPHA_BASE)
    local hp, maxHp = self:_getHealth(char), self:_getMaxHealth(char)
    local pct = clamp(hp / math.max(maxHp, 1), 0, 1)
    local teamColor = getTeamColor(player)

    local toolName = self:_getToolName(char)
    if toolName and toolName ~= "" then
        obj.tool.Text = cfg.ESP_TOOL_FORMAT == "Brackets" and ("[" .. toolName .. "]") or toolName
        obj.tool.TextColor3 = cfg.ESP_TOOL_COLOR_MODE == "Fixed" and cfg.ESP_TOOL_FIXED_COLOR or (cfg.ESP_TOOL_COLOR_MODE == "Team" and (teamColor or nameColor) or Color3.fromRGB(255, 255, 255))
        obj.tool.TextTransparency, obj.tool.TextSize, obj.tool.Visible = ntAlpha, math.max(6, ntSize + cfg.ESP_TOOL_SIZE_DELTA), true
    else obj.tool.Visible = false end

    local displayName = player.DisplayName
    if not displayName or displayName == "" then displayName = player.Name end
    obj.name.TextColor3, obj.name.TextTransparency, obj.name.TextSize = nameColor, ntAlpha, ntSize
    obj.name.Font = (threatState == "aiming" and cfg.NT_BOLD_ON_LOOK) and Enum.Font.GothamBold or Enum.Font.GothamMedium

    local hpColor, distColor = healthGradient(pct), distanceGradient(dist, cfg.ESPUseDistanceLimit and cfg.ESPMaxDistance or 1000)
    
    if cfg.ESP_NAME_FORMAT == "Split" or cfg.ESP_NAME_FORMAT == "Vertical" then
        obj.name.Text = displayName
        obj.sub.Text = cfg.ESP_USE_RICHTEXT and string.format('<font color="%s">%d</font> | <font color="%s">%d</font>', hexColor(hpColor), math.floor(hp), hexColor(distColor), dist) or string.format("%d | %d", math.floor(hp), dist)
        obj.sub.Visible = true
    else
        obj.name.Text = cfg.ESP_USE_RICHTEXT and string.format('<font color="%s">%s</font> | <font color="%s">%d</font> | <font color="%s">%d</font>', hexColor(nameColor), displayName, hexColor(hpColor), math.floor(hp), hexColor(distColor), dist) or string.format("%s | %d | %d", displayName, math.floor(hp), dist)
        obj.sub.Visible = false
    end

    if obj.sub.Visible then
        obj.sub.TextSize, obj.sub.TextColor3, obj.sub.TextTransparency, obj.sub.Font = ntSize, nameColor, ntAlpha, obj.name.Font
    end

    if cfg.HB_ENABLED then
        obj.hbBillboard.Parent, obj.hbBillboard.Enabled = root, true
        local baseOffset = Vector3.new(cfg.HB_OFFSET_X, cfg.HB_OFFSET_Y, cfg.HB_OFFSET_Z)
        if cfg.HB_POSITION == "Top" then baseOffset += Vector3.new(0, 3, 0)
        elseif cfg.HB_POSITION == "Bottom" then baseOffset += Vector3.new(0, -3, 0)
        elseif cfg.HB_POSITION == "Left" then baseOffset += Vector3.new(-3, 0, 0)
        elseif cfg.HB_POSITION == "Right" then baseOffset += Vector3.new(3, 0, 0) end
        obj.hbBillboard.StudsOffsetWorldSpace = baseOffset
        
        local fillColor = resolveHealthColor(pct, teamColor, cfg, "fill")
        if cfg.HB_ORIENTATION == "Vertical" then
            obj.hbFill.Size, obj.hbFill.Position, obj.hbFill.AnchorPoint = UDim2.fromScale(1, pct), UDim2.fromScale(0, 1), Vector2.new(0, 1)
        else
            obj.hbFill.Size, obj.hbFill.Position, obj.hbFill.AnchorPoint = UDim2.fromScale(pct, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0)
        end
        obj.hbFill.BackgroundColor3, obj.hbFill.BackgroundTransparency, obj.hbBack.BackgroundTransparency = fillColor, hbAlpha, clamp(hbAlpha + cfg.HB_BG_EXTRA_TRANSPARENCY, 0, 1)
        
        if obj.hbNum then
            obj.hbNum.TextColor3 = resolveHealthColor(pct, teamColor, cfg, "text")
            obj.hbNum.TextTransparency = clamp(hbAlpha + cfg.HB_NUMBER_EXTRA_TRANSPARENCY, 0, 1)
            obj.hbNum.Text = cfg.HB_NUMBER_SHOW_MAX and string.format("%d/%d", math.floor(hp), math.floor(maxHp)) or tostring(math.floor(hp))
        end
    elseif obj.hbBillboard then obj.hbBillboard.Enabled = false end

    obj.bbTop.Parent, obj.bbTop.Enabled = head, true
    if obj.bbBottom then
        obj.bbBottom.Parent, obj.bbBottom.Enabled, obj.bbBottom.StudsOffset = root, true, cfg.ESP_BOTTOM_OFFSET
        obj.bbTop.StudsOffset = cfg.ESP_TOP_OFFSET
    else
        obj.bbTop.StudsOffset = cfg.ESP_STUDS_OFFSET
    end
    self:_applyLayout(obj, scale, threatState, ntSize, dist)
end

function ESP:update()
    local cfg = self.config
    if not cfg.ESPEnabled then
        for _, obj in pairs(self._objects) do
            if obj.highlight then obj.highlight.Enabled = false end
            if obj.targetHighlight then obj.targetHighlight.Enabled = false end
            if obj.bbTop then obj.bbTop.Enabled = false end
            if obj.bbBottom then obj.bbBottom.Enabled = false end
            if obj.hbBillboard then obj.hbBillboard.Enabled = false end
        end
        return
    end
    local myChar = LocalPlayer.Character
    if not myChar or not myChar:FindFirstChild("HumanoidRootPart") then
        for player in pairs(self._objects) do self:_removeObject(player) end
        return
    end
    local now = os.clock()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then self:_updatePlayer(player, now) end
    end
    for player in pairs(self._objects) do
        if not player.Parent then self:_removeObject(player) end
    end
end

function ESP:start()
    if self._running then return end
    self._running = true
    self:_track(RunService.Heartbeat:Connect(function()
        if not self._running then return end
        local cfg = self.config
        if cfg.UPDATE_INTERVAL > 0 then
            local now = os.clock()
            if now - self._lastUpdate < cfg.UPDATE_INTERVAL then return end
            self._lastUpdate = now
        end
        local ok, err = pcall(self.update, self)
        if not ok then warn("[ESP] update error: " .. tostring(err)) end
    end))
    self:_track(Players.PlayerRemoving:Connect(function(player) self:_removeObject(player) end))
    self:_track(LocalPlayer.CharacterAdded:Connect(function() for p in pairs(self._objects) do self:_removeObject(p) end end))
end

function ESP:stop()
    self._running = false
    for i = #self._connections, 1, -1 do self._connections[i]:Disconnect(); self._connections[i] = nil end
    for player in pairs(self._objects) do self:_removeObject(player) end
end

return ESP
