--[[ //ESP V2.3\\ ]]
-- Decoupled Healthbar billboard (supports Top/Bottom/Left/Right + Offsets).
-- F1 = stop. F2 = fake aiming 2s. F3 = fake seen 2s.

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local BUS = getgenv().ModuleBus

--------------------------------------------------------------------------------
-- MODULE
--------------------------------------------------------------------------------
local ESP = {}
ESP.__index = ESP

local DEFAULTS = {
    ESPEnabled          = true,
    ESPShowText         = true,
    ESPMaxDistance      = 500,
    ESPUseDistanceLimit = true,
    ESP_ANCHOR_PART     = "HumanoidRootPart",
    
    -- Layout Formats: "Horizontal", "Vertical", "Split"
    ESP_NAME_FORMAT     = "Split", 
    
    -- Offsets
    ESP_STUDS_OFFSET    = Vector3.new(0, 2, 0),  
    ESP_TOP_OFFSET      = Vector3.new(0, 2.5, 0),
    ESP_BOTTOM_OFFSET   = Vector3.new(0, -3, 0), 
    
    ESP_NAME_WIDTH      = 120,
    ESP_USE_RICHTEXT    = true,
    ESP_TEXT_DEBUG      = false,

    ESPUseTeamColor = true,
    ESPFriendColor  = true,
    ESPWhitelist    = {},
    ESPBlacklist    = {},

    INTEGRATION_ENABLED = true,
    SIGHT_THRESHOLD     = 0.1,

    HL_NONE_TRANSPARENCY   = 0.9,
    HL_SEEN_TRANSPARENCY   = 0.5,
    HL_AIMING_TRANSPARENCY = 0.5,

    FLASH_ENABLED  = true,
    FLASH_DURATION = 0.6,
    FLASH_CYCLES   = 3,
    FLASH_LOW      = 0.1,
    FLASH_HIGH     = 0.9,

    NT_ALPHA_BASE   = 0.6,
    NT_ALPHA_SIGHT  = 0.3,
    NT_ALPHA_LOOK   = 0.0,
    NT_SIZE_BASE    = 11,
    NT_SIZE_SIGHT   = 14,
    NT_SIZE_LOOK    = 18,
    NT_BOLD_ON_LOOK = true,
    NT_OFFSET_X     = 0,
    NT_OFFSET_Y     = -20,
    NT_LINE_SPACING = -5,
    NT_HIDE_HP_IF_BAR_TEXT = true,

    ESP_SHOW_TOOL        = true,
    ESP_TOOL_FORMAT      = "Brackets",
    ESP_TOOL_USE_TOOLTIP = false,
    ESP_TOOL_COLOR_MODE  = "White",
    ESP_TOOL_FIXED_COLOR = Color3.fromRGB(255, 200, 80),
    ESP_TOOL_SIZE_DELTA  = -1,
    ESP_TOOL_BOLD        = false,

    -- Healthbar Layout & Orientation
    HB_ENABLED        = true,
    HB_POSITION       = "Left",       -- "Top" | "Bottom" | "Left" | "Right"
    HB_ORIENTATION    = "Vertical",-- "Horizontal" | "Vertical"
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
    HB_NUMBER_ALPHA      = 0.0,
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

local DEFAULT_ESP_COLOR = Color3.fromRGB(255, 255, 255)

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function getTeamColor(player)
    local ok, team = pcall(function() return player.Team end)
    if not ok or not team then return nil end
    local ok2, brick = pcall(function() return team.TeamColor end)
    if not ok2 or not brick then return nil end
    if brick == BrickColor.new("Neutral") then return nil end
    return brick.Color
end

local function healthGradient(pct)
    pct = clamp(pct, 0, 1)
    return Color3.fromRGB(255 * (1 - pct), 255 * pct, 0)
end

local function distanceGradient(dist, maxDist)
    local pct = clamp(dist / math.max(maxDist or 1000, 1), 0, 1)
    return Color3.fromRGB(255 * pct, 255 * (1 - pct), 0)
end

local function hexColor(c)
    return string.format("#%02X%02X%02X",
        math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255))
end

local function resolveHealthColor(pct, teamColor, cfg, mode)
    if cfg.HB_LOWHP_OVERRIDE_ENABLED and pct < cfg.HB_LOWHP_THRESHOLD then
        local t = pct / math.max(cfg.HB_LOWHP_THRESHOLD, 1e-3)
        if mode == "fill" then
            return cfg.HB_LOWHP_FILL_BOTTOM:Lerp(cfg.HB_LOWHP_FILL_TOP, t)
        end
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
                local merged = {}
                for kk, vv in pairs(self.config[k]) do merged[kk] = vv end
                for kk, vv in pairs(v) do merged[kk] = vv end
                self.config[k] = merged
            else
                self.config[k] = v
            end
        end
    end
    self._objects     = {}
    self._connections = {}
    self._running     = false
    self._lastUpdate  = 0
    self._nameColors  = {}
    self._debugged    = {}
    self._fakeThreat  = { state = nil, endTime = 0 }
    return self
end

function ESP:_track(conn)
    self._connections[#self._connections + 1] = conn
    return conn
end

function ESP:_getNameColor(player)
    local cached = self._nameColors[player]
    if cached then return cached end
    local username = player.Name:lower()
    local display  = player.DisplayName:lower()
    local function matches(tbl)
        for _, str in ipairs(tbl) do
            str = str:lower()
            if username:find(str, 1, true) or display:find(str, 1, true) then
                return true
            end
        end
        return false
    end
    local color
    if matches(self.config.ESPBlacklist) then
        color = Color3.fromRGB(255, 0, 0)
    elseif matches(self.config.ESPWhitelist) then
        color = Color3.fromRGB(255, 255, 0)
    elseif self.config.ESPFriendColor then
        local ok, isFriend = pcall(function()
            return LocalPlayer:IsFriendsWith(player.UserId)
        end)
        if ok and isFriend then
            color = Color3.fromRGB(255, 255, 255)
        end
    end
    if not color and self.config.ESPUseTeamColor then
        color = getTeamColor(player)
    end
    if not color then color = DEFAULT_ESP_COLOR end
    self._nameColors[player] = color
    return color
end

function ESP:_getHealth(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then return hum.Health end
    return 0
end

function ESP:_getMaxHealth(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.MaxHealth > 0 then return hum.MaxHealth end
    return 100
end

function ESP:_getToolName(char)
    local cfg = self.config
    if not cfg.ESP_SHOW_TOOL then return nil end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return nil end
    local name = tool.Name
    if cfg.ESP_TOOL_USE_TOOLTIP and tool.ToolTip and tool.ToolTip ~= "" then
        name = tool.ToolTip
    end
    return name
end

function ESP:_getThreatState(player)
    local cfg = self.config
    local now = os.clock()
    if self._fakeThreat.state and now < self._fakeThreat.endTime then
        if self._fakeThreat.state == "aiming" then
            return "aiming", 1.0, true
        end
        return "seen", 1.0, false
    end
    if not cfg.INTEGRATION_ENABLED then return "none", 0, false end
    local bus = cfg._BUS
    if not bus or not bus.ViewLines then return "none", 0, false end
    local hit = bus.ViewLines.Hit[player] == true
    local vis = bus.ViewLines.Visibility[player] or 0
    local seen = vis >= cfg.SIGHT_THRESHOLD
    if hit then return "aiming", vis, true end
    if seen then return "seen", vis, false end
    return "none", vis, false
end

function ESP:_computeScreenScale(char, root)
    if not self.config.SCALE_ENABLED then return 1.0 end
    local cam = workspace.CurrentCamera
    if not cam then return 1.0 end
    local head = char:FindFirstChild("Head")
    if not head then return 1.0 end
    local headScreen = cam:WorldToViewportPoint(head.Position)
    local feetScreen = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 2.5, 0))
    local h = math.abs(headScreen.Y - feetScreen.Y)
    if h < 1 then return self.config.SCALE_MAX end
    local raw = self.config.SCALE_REFERENCE_HEIGHT / h
    return clamp(raw, self.config.SCALE_MIN, self.config.SCALE_MAX)
end

function ESP:_centerFactor(worldPos)
    if not self.config.CENTER_OVERRIDE_ENABLED then return 0 end
    local cam = workspace.CurrentCamera
    if not cam then return 0 end
    local toTarget = worldPos - cam.CFrame.Position
    local d = toTarget.Magnitude
    if d < 1e-4 then return 0 end
    toTarget = toTarget / d
    local dot = cam.CFrame.LookVector:Dot(toTarget)
    local cosFalloff = math.cos(math.rad(self.config.CENTER_FALLOFF_DEGREES))
    if dot <= cosFalloff then return 0 end
    return (dot - cosFalloff) / (1 - cosFalloff)
end

--------------------------------------------------------------------------------
-- OBJECT CREATE / DESTROY
--------------------------------------------------------------------------------
function ESP:_createObject(player)
    if self._objects[player] then return self._objects[player] end
    local cfg = self.config

    local highlight = Instance.new("Highlight")
    highlight.DepthMode           = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.FillTransparency    = cfg.HL_NONE_TRANSPARENCY
    highlight.OutlineTransparency = cfg.HL_NONE_TRANSPARENCY
    highlight.Enabled             = false
    highlight.Parent              = CoreGui

    -- Top Billboard (Stats or everything)
    local bbTop = Instance.new("BillboardGui")
    bbTop.AlwaysOnTop       = true
    bbTop.LightInfluence    = 0
    bbTop.Size              = UDim2.fromOffset(100, 32)
    bbTop.Enabled           = false
    bbTop.ClipsDescendants  = false

    -- Bottom Billboard (Name if Split)
    local bbBottom = nil
    if cfg.ESP_NAME_FORMAT == "Split" then
        bbBottom = Instance.new("BillboardGui")
        bbBottom.AlwaysOnTop       = true
        bbBottom.LightInfluence    = 0
        bbBottom.Size              = UDim2.fromOffset(100, 32)
        bbBottom.Enabled           = false
        bbBottom.ClipsDescendants  = false
    end

    local function makeLabel(parent, name, isBold)
        local lbl = Instance.new("TextLabel")
        lbl.Name                   = name
        lbl.RichText               = cfg.ESP_USE_RICHTEXT
        lbl.BackgroundTransparency = 1
        lbl.Font                   = isBold and Enum.Font.GothamBold or Enum.Font.GothamMedium
        lbl.TextScaled             = false
        lbl.TextSize               = cfg.NT_SIZE_BASE
        lbl.TextColor3             = Color3.new(1, 1, 1)
        lbl.TextStrokeTransparency = 0.3
        lbl.TextStrokeColor3       = Color3.new(0, 0, 0)
        lbl.Text                   = ""
        lbl.ClipsDescendants       = false
        lbl.Visible                = false
        lbl.Parent                 = parent
        return lbl
    end

    local tool = makeLabel(bbTop, "Tool", cfg.ESP_TOOL_BOLD)
    local name = makeLabel(bbTop, "Name", false)
    local sub  = makeLabel(bbTop, "Sub", false)

    if bbBottom then
        name.Parent = bbBottom
    end

    -- Independent Healthbar Billboard
    local hbBillboard = Instance.new("BillboardGui")
    hbBillboard.AlwaysOnTop       = true
    hbBillboard.LightInfluence    = 0
    hbBillboard.Enabled           = false
    hbBillboard.ClipsDescendants  = false

    local hbBack = Instance.new("Frame")
    hbBack.BackgroundColor3       = cfg.HB_BG_COLOR
    hbBack.BackgroundTransparency = cfg.HB_BG_TRANSPARENCY
    hbBack.BorderSizePixel        = 0
    hbBack.Visible                = cfg.HB_ENABLED
    hbBack.Parent                 = hbBillboard
    if cfg.HB_BORDER then
        local stroke = Instance.new("UIStroke")
        stroke.Color     = cfg.HB_BORDER_COLOR
        stroke.Thickness = cfg.HB_BORDER_THICKNESS
        stroke.Parent    = hbBack
    end
    if cfg.HB_ROUNDED then
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, cfg.HB_CORNER_RADIUS)
        corner.Parent = hbBack
    end

    local hbFill = Instance.new("Frame")
    hbFill.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    hbFill.BorderSizePixel  = 0
    hbFill.Size             = UDim2.fromScale(1, 1)
    hbFill.Parent           = hbBack
    if cfg.HB_ROUNDED then
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, cfg.HB_CORNER_RADIUS)
        corner.Parent = hbFill
    end

    local hbNum
    if cfg.HB_SHOW_NUMBER then
        hbNum = Instance.new("TextLabel")
        hbNum.BackgroundTransparency = 1
        hbNum.Font                   = Enum.Font.GothamBold
        hbNum.TextScaled             = false
        hbNum.TextSize               = cfg.HB_NUMBER_SIZE
        hbNum.TextColor3             = cfg.HB_NUMBER_COLOR
        hbNum.TextStrokeTransparency = 0.3
        hbNum.TextStrokeColor3       = Color3.new(0, 0, 0)
        hbNum.Text                   = ""
        hbNum.Parent                 = hbBillboard
    end

    self._objects[player] = {
        highlight = highlight, 
        bbTop = bbTop, bbBottom = bbBottom,
        tool = tool, name = name, sub = sub,
        hbBillboard = hbBillboard, hbBack = hbBack, hbFill = hbFill, hbNum = hbNum,
        threatState = "none", flashStart = nil,
    }
    return self._objects[player]
end

function ESP:_removeObject(player)
    local obj = self._objects[player]
    if not obj then return end
    if obj.highlight then obj.highlight:Destroy() end
    if obj.bbTop then obj.bbTop:Destroy() end
    if obj.bbBottom then obj.bbBottom:Destroy() end
    if obj.hbBillboard then obj.hbBillboard:Destroy() end
    self._objects[player] = nil
    self._nameColors[player] = nil
    self._debugged[player] = nil
end

--------------------------------------------------------------------------------
-- LAYOUT
--------------------------------------------------------------------------------
function ESP:_computeFlashTransparency(t)
    local cfg = self.config
    local cycleDur = cfg.FLASH_DURATION / math.max(cfg.FLASH_CYCLES, 1)
    local phase = (t % cycleDur) / cycleDur
    local tri = 1 - math.abs(2 * phase - 1)
    return cfg.FLASH_LOW + tri * (cfg.FLASH_HIGH - cfg.FLASH_LOW)
end

function ESP:_applyLayout(obj, scale, threatState, ntSize)
    local cfg = self.config
    local isSplit = (cfg.ESP_NAME_FORMAT == "Split")
    
    local toolSize = math.max(6, ntSize + cfg.ESP_TOOL_SIZE_DELTA)
    local nameH = ntSize + 6
    local subH = ntSize + 4
    local toolH = toolSize + 6
    local spacing = cfg.NT_LINE_SPACING

    local y = 0
    local topH = 0
    
    if isSplit then
        topH = subH + (obj.tool.Visible and (toolH + spacing) or 0)
    else
        topH = nameH + spacing + subH + (obj.tool.Visible and (toolH + spacing) or 0)
    end

    obj.bbTop.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, topH)

    if isSplit then
        obj.bbBottom.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, nameH)
        obj.name.Position = UDim2.fromOffset(0, 0)
        obj.name.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, nameH)
        obj.name.Visible = true

        obj.sub.Position = UDim2.fromOffset(0, 0)
        obj.sub.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, subH)
        y = subH + spacing
        
        if obj.tool.Visible then
            obj.tool.Position = UDim2.fromOffset(0, y)
            obj.tool.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, toolH)
        end
    else
        obj.name.Position = UDim2.fromOffset(0, 0)
        obj.name.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, nameH)
        y = nameH + spacing

        obj.sub.Position = UDim2.fromOffset(0, y)
        obj.sub.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, subH)
        y = y + subH + spacing

        if obj.tool.Visible then
            obj.tool.Position = UDim2.fromOffset(0, y)
            obj.tool.Size = UDim2.fromOffset(cfg.ESP_NAME_WIDTH, toolH)
        end
    end

    -- Healthbar Geometry (handles orientation natively)
    if cfg.HB_ENABLED then
        local isVert = (cfg.HB_ORIENTATION == "Vertical")
        local bW = isVert and cfg.HB_THICKNESS or cfg.HB_LENGTH
        local bH = isVert and cfg.HB_LENGTH or cfg.HB_THICKNESS
        obj.hbBillboard.Size = UDim2.fromOffset(bW, bH)
        obj.hbBack.Size = UDim2.fromScale(1, 1)
        if obj.hbNum then
            obj.hbNum.Size = UDim2.fromScale(1, 1)
            obj.hbNum.Position = UDim2.fromScale(0, 0)
        end
    end
end

function ESP:_updatePlayer(player, now)
    local cfg = self.config
    local char = player.Character
    if not char then self:_removeObject(player); return end
    local root = char:FindFirstChild(cfg.ESP_ANCHOR_PART) or char:FindFirstChild("HumanoidRootPart")
    local head = char:FindFirstChild("Head") or root
    if not root or not root:IsA("BasePart") then self:_removeObject(player); return end
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end
    local dist = math.floor((myRoot.Position - root.Position).Magnitude)
    if cfg.ESPUseDistanceLimit and dist > cfg.ESPMaxDistance then
        self:_removeObject(player); return
    end

    local obj = self:_createObject(player)
    local threatState, vis, aimedAtMe = self:_getThreatState(player)

    local prevState = obj.threatState
    if threatState == "aiming" and prevState ~= "aiming" and cfg.FLASH_ENABLED then
        obj.flashStart = now
    end
    if threatState ~= "aiming" then obj.flashStart = nil end
    obj.threatState = threatState

    local hlTransp
    if obj.flashStart and threatState == "aiming" then
        local elapsed = now - obj.flashStart
        if elapsed < cfg.FLASH_DURATION then
            hlTransp = self:_computeFlashTransparency(elapsed)
        else
            obj.flashStart = nil
            hlTransp = cfg.HL_AIMING_TRANSPARENCY
        end
    else
        if threatState == "none" then hlTransp = cfg.HL_NONE_TRANSPARENCY
        elseif threatState == "seen" then hlTransp = cfg.HL_SEEN_TRANSPARENCY
        else hlTransp = cfg.HL_AIMING_TRANSPARENCY end
    end

    local nameColor = self:_getNameColor(player)
    obj.highlight.Adornee             = char
    obj.highlight.Enabled             = true
    obj.highlight.FillColor           = nameColor
    obj.highlight.OutlineColor        = nameColor
    obj.highlight.FillTransparency    = hlTransp
    obj.highlight.OutlineTransparency = hlTransp

    local scale = self:_computeScreenScale(char, root)

    local ntAlpha, ntSize
    if threatState == "aiming" then
        ntAlpha = cfg.NT_ALPHA_LOOK; ntSize = cfg.NT_SIZE_LOOK
    elseif threatState == "seen" then
        ntAlpha = cfg.NT_ALPHA_SIGHT; ntSize = cfg.NT_SIZE_SIGHT
    else
        ntAlpha = cfg.NT_ALPHA_BASE; ntSize = cfg.NT_SIZE_BASE
    end

    local cf = self:_centerFactor(root.Position)
    if cf > 0 then
        ntAlpha = ntAlpha + (cfg.CENTER_MAX_ALPHA - ntAlpha) * cf
    end

    local hbAlpha
    if threatState == "aiming" then hbAlpha = cfg.HB_ALPHA_LOOK
    elseif threatState == "seen" then hbAlpha = cfg.HB_ALPHA_SIGHT
    else hbAlpha = cfg.HB_ALPHA_BASE end

    local hp    = self:_getHealth(char)
    local maxHp = self:_getMaxHealth(char)
    local pct   = clamp(hp / math.max(maxHp, 1), 0, 1)
    local teamColor = getTeamColor(player)

    -- Tool text
    local toolName = self:_getToolName(char)
    if toolName and toolName ~= "" then
        local display = cfg.ESP_TOOL_FORMAT == "Brackets" and ("[" .. toolName .. "]") or toolName
        obj.tool.Text = display
        local toolColor
        if cfg.ESP_TOOL_COLOR_MODE == "Fixed" then toolColor = cfg.ESP_TOOL_FIXED_COLOR
        elseif cfg.ESP_TOOL_COLOR_MODE == "Team" then toolColor = teamColor or nameColor
        else toolColor = Color3.fromRGB(255, 255, 255) end
        obj.tool.TextColor3       = toolColor
        obj.tool.TextTransparency = ntAlpha
        obj.tool.TextSize         = math.max(6, ntSize + cfg.ESP_TOOL_SIZE_DELTA)
        obj.tool.Visible          = true
    else
        obj.tool.Visible = false
    end

    -- Name & Stats text
    local displayName = player.DisplayName
    if not displayName or displayName == "" then displayName = player.Name end
    obj.name.TextColor3       = nameColor
    obj.name.TextTransparency = ntAlpha
    obj.name.TextSize         = ntSize
    obj.name.Font             = (threatState == "aiming" and cfg.NT_BOLD_ON_LOOK)
                                and Enum.Font.GothamBold or Enum.Font.GothamMedium

    local hpColor   = healthGradient(pct)
    local distColor = distanceGradient(dist, cfg.ESPUseDistanceLimit and cfg.ESPMaxDistance or 1000)
    
    if cfg.ESP_NAME_FORMAT == "Split" then
        obj.name.Text = displayName
        if cfg.ESP_USE_RICHTEXT then
            obj.sub.Text = string.format('<font color="%s">%d</font> | <font color="%s">%d</font>',
                hexColor(hpColor), math.floor(hp), hexColor(distColor), dist)
        else
            obj.sub.Text = string.format("%d | %d", math.floor(hp), dist)
        end
        obj.sub.Visible = true
    elseif cfg.ESP_NAME_FORMAT == "Vertical" then
        obj.name.Text = displayName
        if cfg.ESP_USE_RICHTEXT then
            obj.sub.Text = string.format('<font color="%s">%d</font> | <font color="%s">%d</font>',
                hexColor(hpColor), math.floor(hp), hexColor(distColor), dist)
        else
            obj.sub.Text = string.format("%d | %d", math.floor(hp), dist)
        end
        obj.sub.Visible = true
    else -- Horizontal
        local finalText
        if cfg.ESP_USE_RICHTEXT then
            finalText = string.format('<font color="%s">%s</font> | <font color="%s">%d</font> | <font color="%s">%d</font>',
                hexColor(nameColor), displayName, hexColor(hpColor), math.floor(hp), hexColor(distColor), dist)
        else
            finalText = string.format("%s | %d | %d", displayName, math.floor(hp), dist)
        end
        obj.name.Text = finalText
        obj.sub.Visible = false
    end

    if obj.sub.Visible then
        obj.sub.TextSize = ntSize
        obj.sub.TextColor3 = nameColor
        obj.sub.TextTransparency = ntAlpha
        obj.sub.Font = obj.name.Font
    end

    -- Healthbar Logic (Now with independent positioning & orientation)
    if cfg.HB_ENABLED then
        obj.hbBillboard.Parent = root
        obj.hbBillboard.Enabled = true
        
        -- Calculate world offset based on config
        local baseOffset = Vector3.new(cfg.HB_OFFSET_X, cfg.HB_OFFSET_Y, cfg.HB_OFFSET_Z)
        if cfg.HB_POSITION == "Top" then
            baseOffset = baseOffset + Vector3.new(0, 3, 0)
        elseif cfg.HB_POSITION == "Bottom" then
            baseOffset = baseOffset + Vector3.new(0, -3, 0)
        elseif cfg.HB_POSITION == "Left" then
            baseOffset = baseOffset + Vector3.new(-3, 0, 0)
        elseif cfg.HB_POSITION == "Right" then
            baseOffset = baseOffset + Vector3.new(3, 0, 0)
        end
        obj.hbBillboard.StudsOffsetWorldSpace = baseOffset
        
        local fillColor = resolveHealthColor(pct, teamColor, cfg, "fill")
        
        -- Apply Fill orientation
        if cfg.HB_ORIENTATION == "Vertical" then
            obj.hbFill.Size     = UDim2.fromScale(1, pct)
            obj.hbFill.Position = UDim2.fromScale(0, 1)
            obj.hbFill.AnchorPoint = Vector2.new(0, 1)
        else
            obj.hbFill.Size     = UDim2.fromScale(pct, 1)
            obj.hbFill.Position = UDim2.fromScale(0, 0)
            obj.hbFill.AnchorPoint = Vector2.new(0, 0)
        end
        
        obj.hbFill.BackgroundColor3       = fillColor
        obj.hbFill.BackgroundTransparency = hbAlpha
        obj.hbBack.BackgroundTransparency = clamp(hbAlpha + cfg.HB_BG_EXTRA_TRANSPARENCY, 0, 1)
        
        if obj.hbNum then
            obj.hbNum.TextColor3 = resolveHealthColor(pct, teamColor, cfg, "text")
            obj.hbNum.TextTransparency = clamp(hbAlpha + cfg.HB_NUMBER_EXTRA_TRANSPARENCY, 0, 1)
            obj.hbNum.Text = cfg.HB_NUMBER_SHOW_MAX
                and string.format("%d/%d", math.floor(hp), math.floor(maxHp))
                or tostring(math.floor(hp))
        end
    else
        if obj.hbBillboard then obj.hbBillboard.Enabled = false end
    end

    -- Apply Parents & Base Offsets
    obj.bbTop.Parent = head
    obj.bbTop.Enabled = true
    
    if obj.bbBottom then
        obj.bbBottom.Parent = root
        obj.bbBottom.Enabled = true
        obj.bbBottom.StudsOffset = cfg.ESP_BOTTOM_OFFSET
        obj.bbTop.StudsOffset = cfg.ESP_TOP_OFFSET
    else
        obj.bbTop.StudsOffset = cfg.ESP_STUDS_OFFSET
    end

    self:_applyLayout(obj, scale, threatState, ntSize)
end

function ESP:update()
    local cfg = self.config
    local now = os.clock()
    if not cfg.ESPEnabled then
        for _, obj in pairs(self._objects) do
            if obj.highlight then obj.highlight.Enabled = false end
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
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            self:_updatePlayer(player, now)
        end
    end
    for player in pairs(self._objects) do
        if not player.Parent then self:_removeObject(player) end
    end
end

function ESP:start()
    if self._running then return end
    self._running = true
    self:_track(RunService.Heartbeat:Connect(function()
        local cfg = self.config
        if cfg.UPDATE_INTERVAL > 0 then
            local now = os.clock()
            if now - self._lastUpdate < cfg.UPDATE_INTERVAL then return end
            self._lastUpdate = now
        end
        local ok, err = pcall(self.update, self)
        if not ok then warn("[ESP] update error: " .. tostring(err)) end
    end))
    self:_track(Players.PlayerRemoving:Connect(function(player)
        self:_removeObject(player)
    end))
    self:_track(LocalPlayer.CharacterAdded:Connect(function()
        for player in pairs(self._objects) do self:_removeObject(player) end
    end))
end

function ESP:stop()
    if not self._running then return end
    self._running = false
    for i = #self._connections, 1, -1 do
        local c = self._connections[i]
        self._connections[i] = nil
        if typeof(c) == "RBXScriptConnection" then c:Disconnect() end
    end
    self._connections = {}
    for player in pairs(self._objects) do self:_removeObject(player) end
end

--------------------------------------------------------------------------------
-- BOOT
--------------------------------------------------------------------------------
print("[ESP] ESP V2.3 (Decoupled Healthbar)")
local esp = ESP.new({ _BUS = BUS, ESP_SHOW_TOOL = true, HB_ENABLED = true })
esp:start()

local inputConn
inputConn = UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F1 then
        esp:stop()
        inputConn:Disconnect()
        print("[ESP] stopped.")
    elseif input.KeyCode == Enum.KeyCode.F2 then
        esp._fakeThreat = { state = "aiming", endTime = os.clock() + 2 }
        print("[ESP] fake aiming ON for 2s")
    elseif input.KeyCode == Enum.KeyCode.F3 then
        esp._fakeThreat = { state = "seen", endTime = os.clock() + 2 }
        print("[ESP] fake seen ON for 2s")
    end
end)
