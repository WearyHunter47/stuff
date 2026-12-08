--[[ //Healthbar V2.4 — Weaver Module\\ ]]
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local Healthbar = {}
Healthbar.__index = Healthbar

local DEFAULTS = {
    CURSOR_OFFSET_X = 0, CURSOR_OFFSET_Y = 60, FOLLOW_CURSOR = true,
    BAR_WIDTH_SCALE = 0.10, BAR_WIDTH_PX = nil, BAR_HEIGHT_SCALE= 0.01, BAR_HEIGHT_PX = 8,
    PAD_X = 100, PAD_TOP = 80, PAD_BOTTOM = 60,
    BAR_FILL_COLOR_AUTO = true, BAR_FILL_COLOR = Color3.fromRGB(0, 255, 0), BAR_FILL_TRANSPARENCY = 0.5,
    BAR_BORDER_AUTO = true, BAR_BORDER_COLOR = Color3.fromRGB(0, 128, 0), BAR_BORDER_OFFSET = 0.5, BAR_BORDER_THICKNESS = 2, BAR_BORDER_TRANSPARENCY = 0,
    BAR_ROUNDED = false, BAR_CORNER_RADIUS = 2, USE_TEAM_COLOR_FILL = false, USE_TEAM_COLOR_BORDER = false,
    LOWHP_OVERRIDE_ENABLED = true, LOWHP_THRESHOLD = 0.30, LOWHP_FILL_TOP = Color3.fromRGB(255, 0, 0), LOWHP_FILL_BOTTOM = Color3.fromRGB(0, 0, 0), LOWHP_BORDER_TOP = Color3.fromRGB(128, 0, 0), LOWHP_BORDER_BOTTOM = Color3.fromRGB(0, 0, 0),
    TEXT_ENABLED = true, TEXT_FORMAT = "PCT", TEXT_SIZE = 13, TEXT_COLOR_AUTO = true, TEXT_COLOR = Color3.fromRGB(255, 255, 255), TEXT_TRANSPARENCY = 0.1, TEXT_FONT = Enum.Font.Gotham, TEXT_BOLD = true, TEXT_LABEL_WIDTH = 220, TEXT_WRAPPED = false,
    TEXT_POSITION = "Below", TEXT_POSITION_GAP = 4, TEXT_OFFSET_X = 0, TEXT_OFFSET_Y = 0, TEXT_STROKE_COLOR_AUTO = true, TEXT_STROKE_COLOR = Color3.fromRGB(0, 0, 0), TEXT_STROKE_TRANSPARENCY = 0.3, TEXT_STROKE_WIDTH = 1,
    PROGRESSION = "Both",
    SHAKE_ENABLED = true, SHAKE_INTENSITY = 6, SHAKE_INTENSITY_PER_DMG = 0.3, SHAKE_MAX = 18, SHAKE_DURATION = 0.10, SHAKE_STYLE = Enum.EasingStyle.Quad, SHAKE_DIRECTION = Enum.EasingDirection.Out, SHAKE_ON_DAMAGE = true, SHAKE_ON_HEAL = true, SHAKE_ROTATE_CIRCULAR = true, SHAKE_ROTATION_DEGREES = 8,
    INDICATOR_ENABLED = true, INDICATOR_DURATION = 1.2, INDICATOR_SIZE = 14, INDICATOR_DAMAGE_COLOR = Color3.fromRGB(255, 80, 80), INDICATOR_HEAL_COLOR = Color3.fromRGB(80, 255, 80), INDICATOR_RISE_HEIGHT = 40, INDICATOR_FALL_HEIGHT = 30, INDICATOR_DRIFT_X = 18, INDICATOR_START_X = 40, INDICATOR_STROKE_TRANSPARENCY = 0.4, INDICATOR_DAMAGE_SIDE = -1, INDICATOR_HEAL_SIDE = 1,
    DPS_ENABLED = true, DPS_MODE = "Weighted", DPS_WINDOW = 5, DPS_DECAY_TIME = 3, DPS_THRESHOLD = 0.5, DPS_MAX_EVENTS = 64, DPS_SIZE = 11, DPS_DAMAGE_COLOR = Color3.fromRGB(255, 120, 120), DPS_HEAL_COLOR = Color3.fromRGB(120, 255, 120), DPS_STROKE_TRANSPARENCY = 0.5, DPS_FONT = Enum.Font.GothamBold, DPS_BOLD = false, DPS_LABEL_WIDTH = 220, DPS_WRAPPED = false, DPS_FOLLOW_TEXT = true, DPS_POSITION = "Below", DPS_POSITION_GAP = 4, DPS_OFFSET_X = 0, DPS_OFFSET_Y = 0,
    TARGET_ENABLED = true, TARGET_TEXT = "Target Acquired", TARGET_SIZE = 12, TARGET_COLOR = Color3.fromRGB(255, 50, 50), TARGET_OFFSET_Y = 16,
    OPACITY_ENABLED = true, OPACITY_MIN = 0.15, OPACITY_FULL_HP_TRANSPARENCY = 0.9, OPACITY_FULL_HP_DELAY = 5, OPACITY_IDLE_FADE_START = 5, OPACITY_IDLE_FADE_END = 30, OPACITY_MAX_IDLE_FADE = 0.70, OPACITY_FADE_IN_RATE = 20, OPACITY_FADE_OUT_RATE = 2, OPACITY_ALWAYS_VISIBLE_BELOW_ENABLED = false, OPACITY_ALWAYS_VISIBLE_BELOW_PCT = 0.33, ALWAYS_VISIBLE = false, ALWAYS_VISIBLE_ALPHA = 0.15,
    PULSE_ENABLED = true, PULSE_DAMAGE_PER_HP = 0.010, PULSE_HEAL_PER_HP = 0.006, PULSE_MAX = 0.40, PULSE_IN_DURATION = 0.12, PULSE_OUT_DURATION = 0.40, PULSE_HEAL_IN_DURATION = 0.35, PULSE_HEAL_OUT_DURATION = 0.70,
    LOWHP_SCALE_ENABLED = true, LOWHP_SCALE_MAX = 1.2, LOWHP_SCALE_AFFECTS_TEXT = true,
    CIRCULAR_ENABLED = true, CIRCULAR_RADIUS = 40, CIRCULAR_SEGMENTS = 12, CIRCULAR_SEG_WIDTH = 2, CIRCULAR_SEG_OVERLAP = 1.8, CIRCULAR_ROUND_ENDS = false, CIRCULAR_START_ANGLE = -72, CIRCULAR_CLOCKWISE = false, CIRCULAR_UNFILLED_COLOR = Color3.fromRGB(40, 40, 40), CIRCULAR_UNFILLED_TRANSPARENCY = 0.4,
    THREAT_ARROWS_ENABLED = true, THREAT_ARROW_IMAGE = "rbxassetid://5052874450", THREAT_ARROW_SIZE = 24, THREAT_ARROW_PADDING = 10, THREAT_ARROW_OFFSET = 100, THREAT_TEXT_SIZE = 12, THREAT_IDLE_MAX_DISTANCE = 0, THREAT_ALPHA_IDLE = 0.9, THREAT_ALPHA_SEEN = 0.5, THREAT_ALPHA_AIMING = 0.1, THREAT_SIGHT_THRESHOLD = 0.1, FLASH_ENABLED = true, FLASH_DURATION = 0.6, FLASH_CYCLES = 3, FLASH_LOW = 0.1, FLASH_HIGH = 0.9,
    UPDATE_INTERVAL = 0, _BUS = nil, _STANDALONE_FORCE_THREAT = nil,
}

local FONT_BOLD_MAP = {
    [Enum.Font.Gotham] = Enum.Font.GothamBold, [Enum.Font.GothamMedium] = Enum.Font.GothamBold, [Enum.Font.GothamSemibold] = Enum.Font.GothamBold, [Enum.Font.SourceSans] = Enum.Font.SourceSansBold, [Enum.Font.SourceSansSemibold] = Enum.Font.SourceSansBold, [Enum.Font.SourceSansLight] = Enum.Font.SourceSansBold, [Enum.Font.Arial] = Enum.Font.ArialBold,
}

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function lerp(a, b, t) return a + (b - a) * t end
local function resolveFont(baseFont, bold) return not bold and baseFont or (FONT_BOLD_MAP[baseFont] or Enum.Font.GothamBold) end
local function healthGradient(pct) return Color3.fromRGB(255 * (1 - clamp(pct,0,1)), 255 * clamp(pct,0,1), 0) end
local function getTeamColor(player) if player and player.Team and player.Team.TeamColor and player.Team.TeamColor ~= BrickColor.new("Neutral") then return player.Team.TeamColor.Color end return nil end
local function getDistanceColor(dist, maxDist) local pct = clamp(dist / math.max(maxDist, 1), 0, 1); return Color3.fromRGB(255 * pct, 255 * (1 - pct), 0) end

function Healthbar.new(overrides)
    local self = setmetatable({}, Healthbar)
    self.config = {}
    for k, v in pairs(DEFAULTS) do self.config[k] = v end
    if overrides then for k, v in pairs(overrides) do self.config[k] = v end end
    self._humanoid, self._character, self._charConn, self._lastHealth = nil, nil, nil, nil
    self._lastChangeTime, self._lastFullHPTime, self._recentChanges, self._currentAlpha = 0, nil, {}, 0.15
    self._barWidthPx, self._barHeightPx, self._hudSize, self._shakeActive = 180, 11, UDim2.fromOffset(380, 151), false
    self._pulseValue, self._ringSegments, self._arrows, self._lastUpdate, self._lastDt, self._lastTick = 1.0, {}, {}, 0, 1/60, os.clock()
    self._connections, self._running = {}, false
    self:_buildUI(); self:_recomputeBaseSize()
    return self
end

function Healthbar:_track(conn) self._connections[#self._connections + 1] = conn; return conn end
function Healthbar:_getLocalTeamColor() return getTeamColor(LocalPlayer) end

function Healthbar:_resolveFillColor(pct)
    local cfg = self.config
    if cfg.LOWHP_OVERRIDE_ENABLED and pct < cfg.LOWHP_THRESHOLD then local t = pct / math.max(cfg.LOWHP_THRESHOLD, 1e-3); return cfg.LOWHP_FILL_BOTTOM:Lerp(cfg.LOWHP_FILL_TOP, t) end
    if cfg.USE_TEAM_COLOR_FILL then local tc = self:_getLocalTeamColor(); if tc then return tc end end
    if cfg.BAR_FILL_COLOR_AUTO then return healthGradient(pct) end
    return cfg.BAR_FILL_COLOR
end

function Healthbar:_resolveBorderColor(pct, fillColor)
    local cfg = self.config
    if cfg.LOWHP_OVERRIDE_ENABLED and pct < cfg.LOWHP_THRESHOLD then local t = pct / math.max(cfg.LOWHP_THRESHOLD, 1e-3); return cfg.LOWHP_BORDER_BOTTOM:Lerp(cfg.LOWHP_BORDER_TOP, t) end
    if cfg.USE_TEAM_COLOR_BORDER then local tc = self:_getLocalTeamColor(); if tc then return tc end end
    if cfg.BAR_BORDER_AUTO then return Color3.new(fillColor.R * cfg.BAR_BORDER_OFFSET, fillColor.G * cfg.BAR_BORDER_OFFSET, fillColor.B * cfg.BAR_BORDER_OFFSET) end
    return cfg.BAR_BORDER_COLOR
end

function Healthbar:_resolveTextColor(pct) return self.config.TEXT_COLOR_AUTO and healthGradient(pct) or self.config.TEXT_COLOR end

function Healthbar:_formatText(hp, maxHp, pct)
    local f, hpI, mI, pI = self.config.TEXT_FORMAT, math.floor(hp), math.floor(maxHp), math.floor(pct * 100 + 0.5)
    if f == "HPMAX_PCT" then return string.format("%d/%d | %d%%", hpI, mI, pI) end
    if f == "HP_PCT" then return string.format("%d | %d%%", hpI, pI) end
    if f == "HPMAX" then return string.format("%d/%d", hpI, mI) end
    if f == "HP" then return tostring(hpI) end
    return string.format("%d%%", pI)
end

function Healthbar:_resolveAnchor(mode, halfW, halfH, gap)
    if mode == "Above" then return 0.5, 1, 0, -halfH - gap elseif mode == "Below" then return 0.5, 0, 0, halfH + gap elseif mode == "Left" then return 1, 0.5, -halfW - gap, 0 elseif mode == "Right" then return 0, 0.5, halfW + gap, 0 else return 0.5, 0.5, 0, 0 end
end

function Healthbar:_getOrbitRadius() return (self.config.CIRCULAR_ENABLED and (self.config.CIRCULAR_RADIUS + self.config.THREAT_ARROW_PADDING) or (self._barWidthPx / 2) + self.config.THREAT_ARROW_PADDING) + (self.config.THREAT_ARROW_OFFSET or 0) end

function Healthbar:_buildUI()
    local cfg = self.config
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.ZIndexBehavior, gui.Parent = "SelfHealthbar", false, true, Enum.ZIndexBehavior.Sibling, LocalPlayer:WaitForChild("PlayerGui")
    self._gui = gui

    local root = Instance.new("Frame"); root.Name, root.BackgroundTransparency, root.Size, root.AnchorPoint, root.Position, root.Parent = "Root", 1, UDim2.fromOffset(2, 2), Vector2.new(0.5, 0.5), UDim2.new(0, 100, 0, 100), gui
    self._root = root

    local hud = Instance.new("CanvasGroup"); hud.Name, hud.BackgroundTransparency, hud.AnchorPoint, hud.Position, hud.Size, hud.GroupTransparency, hud.Parent = "HUD", 1, Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), self._hudSize, 0, root
    self._hud = hud

    local uiScale = Instance.new("UIScale"); uiScale.Scale, uiScale.Parent = 1.0, hud
    self._uiScale = uiScale

    local bar = Instance.new("Frame"); bar.Name, bar.AnchorPoint, bar.Position, bar.Size, bar.BackgroundColor3, bar.BackgroundTransparency, bar.BorderSizePixel, bar.Parent = "Bar", Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(self._barWidthPx, self._barHeightPx), cfg.BAR_FILL_COLOR, cfg.BAR_FILL_TRANSPARENCY, 0, hud
    self._bar = bar

    local stroke = Instance.new("UIStroke"); stroke.Color, stroke.Thickness, stroke.Transparency, stroke.Parent = cfg.BAR_BORDER_COLOR, cfg.BAR_BORDER_THICKNESS, cfg.BAR_BORDER_TRANSPARENCY, bar
    self._stroke = stroke

    if cfg.BAR_ROUNDED then local c = Instance.new("UICorner"); c.CornerRadius, c.Parent = UDim.new(0, cfg.BAR_CORNER_RADIUS), bar end

    local textLabel = Instance.new("TextLabel")
    textLabel.Name, textLabel.BackgroundTransparency, textLabel.AnchorPoint, textLabel.Position, textLabel.Size, textLabel.Font, textLabel.TextScaled, textLabel.TextWrapped = "Text", 1, Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0.5, -self._barHeightPx/2 - cfg.TEXT_POSITION_GAP), UDim2.fromOffset(cfg.TEXT_LABEL_WIDTH, 18), resolveFont(cfg.TEXT_FONT, cfg.TEXT_BOLD), false, cfg.TEXT_WRAPPED
    textLabel.TextSize, textLabel.TextColor3, textLabel.TextTransparency, textLabel.TextStrokeTransparency, textLabel.TextStrokeColor3, textLabel.Text, textLabel.Visible, textLabel.Parent = cfg.TEXT_SIZE, cfg.TEXT_COLOR, cfg.TEXT_TRANSPARENCY, cfg.TEXT_STROKE_TRANSPARENCY, cfg.TEXT_STROKE_COLOR, "", cfg.TEXT_ENABLED, hud
    self._textLabel = textLabel

    local textCounter = Instance.new("UIScale"); textCounter.Scale, textCounter.Parent = 1, textLabel
    self._textCounterScale = textCounter

    self._textUIStroke = nil
    if cfg.TEXT_STROKE_WIDTH and cfg.TEXT_STROKE_WIDTH > 1 then
        local s = Instance.new("UIStroke"); s.ApplyStrokeMode, s.Thickness, s.Color, s.Transparency, s.Parent = Enum.ApplyStrokeMode.Contextual, cfg.TEXT_STROKE_WIDTH, cfg.TEXT_STROKE_COLOR, cfg.TEXT_STROKE_TRANSPARENCY, textLabel
        textLabel.TextStrokeTransparency = 1; self._textUIStroke = s
    end

    local dpsLabel = Instance.new("TextLabel")
    dpsLabel.Name, dpsLabel.BackgroundTransparency, dpsLabel.AnchorPoint, dpsLabel.Position, dpsLabel.Size, dpsLabel.Font, dpsLabel.TextScaled, dpsLabel.TextWrapped = "DPS", 1, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.5, self._barHeightPx/2 + cfg.DPS_POSITION_GAP), UDim2.fromOffset(cfg.DPS_LABEL_WIDTH, 14), resolveFont(cfg.DPS_FONT, cfg.DPS_BOLD), false, cfg.DPS_WRAPPED
    dpsLabel.TextSize, dpsLabel.TextColor3, dpsLabel.TextStrokeTransparency, dpsLabel.TextStrokeColor3, dpsLabel.Text, dpsLabel.Visible, dpsLabel.Parent = cfg.DPS_SIZE, Color3.new(1,1,1), cfg.DPS_STROKE_TRANSPARENCY, Color3.fromRGB(0,0,0), "", false, hud
    self._dpsLabel = dpsLabel

    local dpsCounter = Instance.new("UIScale"); dpsCounter.Scale, dpsCounter.Parent = 1, dpsLabel
    self._dpsCounterScale = dpsCounter

    -- TARGET LABEL (Parented to root, outside the HUD clipping mask)
    local targetLabel = Instance.new("TextLabel")
    targetLabel.Name, targetLabel.BackgroundTransparency, targetLabel.AnchorPoint, targetLabel.Position, targetLabel.Size, targetLabel.Font, targetLabel.TextSize, targetLabel.TextColor3, targetLabel.TextStrokeTransparency, targetLabel.TextStrokeColor3, targetLabel.Text, targetLabel.Visible, targetLabel.Parent = "Target", 1, Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(220, 14), Enum.Font.GothamBold, cfg.TARGET_SIZE, cfg.TARGET_COLOR, 0.5, Color3.fromRGB(0,0,0), cfg.TARGET_TEXT, false, root
    targetLabel.ZIndex = 10
    self._targetLabel = targetLabel

    local circular = Instance.new("Frame"); circular.Name, circular.BackgroundTransparency, circular.AnchorPoint, circular.Position, circular.Size, circular.Visible, circular.Parent = "Circular", 1, Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(cfg.CIRCULAR_RADIUS * 2, cfg.CIRCULAR_RADIUS * 2), cfg.CIRCULAR_ENABLED, hud
    self._circular = circular
    self:_rebuildCircular()

    local arrowContainer = Instance.new("Frame"); arrowContainer.Name, arrowContainer.BackgroundTransparency, arrowContainer.AnchorPoint, arrowContainer.Position, arrowContainer.Size, arrowContainer.Parent = "ArrowContainer", 1, Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(800, 800), root
    self._arrowContainer = arrowContainer
end

function Healthbar:_rebuildCircular()
    for _, seg in ipairs(self._ringSegments) do if seg and seg.Parent then seg:Destroy() end end
    self._ringSegments = {}
    local cfg = self.config
    if not cfg.CIRCULAR_ENABLED then self._bar.Visible, self._circular.Size = true, UDim2.fromOffset(0, 0); return end
    self._bar.Visible, self._circular.Size = false, UDim2.fromOffset(cfg.CIRCULAR_RADIUS * 2, cfg.CIRCULAR_RADIUS * 2)

    local N, R, startRad = math.max(3, cfg.CIRCULAR_SEGMENTS), cfg.CIRCULAR_RADIUS, math.rad(cfg.CIRCULAR_START_ANGLE)
    local arcLen, segLen, segWidth = (2 * math.pi * R) / N, 0, cfg.CIRCULAR_SEG_WIDTH
    segLen = arcLen * cfg.CIRCULAR_SEG_OVERLAP

    for i = 1, N do
        local frac = (i - 1) / N
        if not cfg.CIRCULAR_CLOCKWISE then frac = 1 - frac end
        local angle, x, y = startRad + frac * math.pi * 2, 0, 0
        x, y = math.cos(angle) * R, math.sin(angle) * R

        local seg = Instance.new("Frame")
        seg.Name, seg.AnchorPoint, seg.Position, seg.Size, seg.Rotation, seg.BackgroundColor3, seg.BorderSizePixel, seg.ZIndex, seg.Parent = "Seg_" .. i, Vector2.new(0.5, 0.5), UDim2.new(0.5, x, 0.5, y), UDim2.fromOffset(segLen, segWidth), math.deg(angle) + 90, cfg.BAR_FILL_COLOR, 0, 2 + i, self._circular
        if cfg.CIRCULAR_ROUND_ENDS then local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(0, math.max(1, segWidth / 2)), seg end
        self._ringSegments[i] = seg
    end
end

function Healthbar:_healthbarWidthPx() return self.config.CIRCULAR_ENABLED and (self.config.CIRCULAR_RADIUS * 2) or self._barWidthPx end

function Healthbar:_positionText()
    local cfg = self.config
    local halfW, halfH = cfg.CIRCULAR_ENABLED and cfg.CIRCULAR_RADIUS or self._barWidthPx/2, cfg.CIRCULAR_ENABLED and cfg.CIRCULAR_RADIUS or self._barHeightPx/2
    local ax, ay, sx, sy = self:_resolveAnchor(cfg.TEXT_POSITION, halfW, halfH, cfg.TEXT_POSITION_GAP)
    local tl = self._textLabel
    tl.AnchorPoint, tl.Position, tl.Font, tl.TextWrapped, tl.Size = Vector2.new(ax, ay), UDim2.new(0.5, sx + (cfg.TEXT_OFFSET_X or 0), 0.5, sy + (cfg.TEXT_OFFSET_Y or 0)), resolveFont(cfg.TEXT_FONT, cfg.TEXT_BOLD), cfg.TEXT_WRAPPED, UDim2.fromOffset(cfg.TEXT_LABEL_WIDTH, tl.Size.Y.Offset)
end

function Healthbar:_positionDps()
    local cfg = self.config
    local halfW, halfH = cfg.CIRCULAR_ENABLED and cfg.CIRCULAR_RADIUS or self._barWidthPx/2, cfg.CIRCULAR_ENABLED and cfg.CIRCULAR_RADIUS or self._barHeightPx/2
    local dl = self._dpsLabel
    if cfg.DPS_FOLLOW_TEXT and cfg.TEXT_ENABLED then
        local _, _, sx, sy = self:_resolveAnchor(cfg.TEXT_POSITION, halfW, halfH, cfg.TEXT_POSITION_GAP)
        local hpX, hpY, stack = sx + (cfg.TEXT_OFFSET_X or 0), sy + (cfg.TEXT_OFFSET_Y or 0), self._textLabel.Size.Y.Offset
        local dpsAnchorY, dpsY = 0, 0
        if cfg.TEXT_POSITION == "Above" then dpsAnchorY, dpsY = 1, hpY - stack else dpsAnchorY, dpsY = 0, hpY + stack end
        dl.AnchorPoint, dl.Position = Vector2.new(0.5, dpsAnchorY), UDim2.new(0.5, hpX + (cfg.DPS_OFFSET_X or 0), 0.5, dpsY + (cfg.DPS_OFFSET_Y or 0))
    else
        local ax, ay, sx, sy = self:_resolveAnchor(cfg.DPS_POSITION, halfW, halfH, cfg.DPS_POSITION_GAP)
        dl.AnchorPoint, dl.Position = Vector2.new(ax, ay), UDim2.new(0.5, sx + (cfg.DPS_OFFSET_X or 0), 0.5, sy + (cfg.DPS_OFFSET_Y or 0))
    end
    dl.Font, dl.TextWrapped, dl.Size = resolveFont(cfg.DPS_FONT, cfg.DPS_BOLD), cfg.DPS_WRAPPED, UDim2.fromOffset(cfg.DPS_LABEL_WIDTH, dl.Size.Y.Offset)
end

function Healthbar:_recomputeBaseSize()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
    local cfg = self.config
    self._barWidthPx = cfg.BAR_WIDTH_PX or vp.X * cfg.BAR_WIDTH_SCALE
    self._barHeightPx = cfg.BAR_HEIGHT_PX or vp.Y * cfg.BAR_HEIGHT_SCALE
    self._hudSize = UDim2.fromOffset(self:_healthbarWidthPx() + cfg.PAD_X * 2, self._barHeightPx + cfg.PAD_TOP + cfg.PAD_BOTTOM)
    self._hud.Size, self._bar.Size = self._hudSize, UDim2.fromOffset(self._barWidthPx, self._barHeightPx)
    self:_positionText(); self:_positionDps()
end

function Healthbar:_computeLowHpScale(pct) return not self.config.LOWHP_SCALE_ENABLED and 1.0 or (1.0 + ((self.config.LOWHP_SCALE_MAX or 1.2) - 1.0) * (1.0 - pct)) end

function Healthbar:_createArrow(player)
    if self._arrows[player] then return self._arrows[player] end
    local cfg = self.config
    local frame = Instance.new("Frame"); frame.Name, frame.AnchorPoint, frame.BackgroundTransparency, frame.Size, frame.Visible, frame.Parent = "Arrow_" .. player.Name, Vector2.new(0.5, 0.5), 1, UDim2.fromOffset(cfg.THREAT_ARROW_SIZE, cfg.THREAT_ARROW_SIZE), false, self._arrowContainer
    local arrow = Instance.new("ImageLabel"); arrow.Size, arrow.BackgroundTransparency, arrow.Image, arrow.ImageColor3, arrow.ImageTransparency, arrow.Parent = UDim2.fromScale(1, 1), 1, cfg.THREAT_ARROW_IMAGE, Color3.new(1,1,1), 0, frame
    local nameLabel = Instance.new("TextLabel"); nameLabel.AnchorPoint, nameLabel.Position, nameLabel.Size, nameLabel.BackgroundTransparency, nameLabel.Font, nameLabel.TextSize, nameLabel.TextColor3, nameLabel.TextStrokeTransparency, nameLabel.Text, nameLabel.Visible, nameLabel.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 1, 2), UDim2.fromOffset(100, 14), 1, Enum.Font.GothamBold, cfg.THREAT_TEXT_SIZE, Color3.new(1,1,1), 0.5, "", false, frame
    local distLabel = Instance.new("TextLabel"); distLabel.AnchorPoint, distLabel.Position, distLabel.Size, distLabel.BackgroundTransparency, distLabel.Font, distLabel.TextSize, distLabel.TextColor3, distLabel.TextStrokeTransparency, distLabel.Text, distLabel.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 1, 2), UDim2.fromOffset(100, 14), 1, Enum.Font.GothamMedium, cfg.THREAT_TEXT_SIZE - 2, Color3.new(1,1,1), 0.5, "", frame
    self._arrows[player] = { frame = frame, arrow = arrow, nameLabel = nameLabel, distLabel = distLabel, threatState = "none", flashStart = nil }
    return self._arrows[player]
end

function Healthbar:_computeFlashTransparency(t)
    local cfg = self.config
    local cycleDur = cfg.FLASH_DURATION / math.max(cfg.FLASH_CYCLES, 1)
    local phase = (t % cycleDur) / cycleDur
    return cfg.FLASH_LOW + (1 - math.abs(2 * phase - 1)) * (cfg.FLASH_HIGH - cfg.FLASH_LOW)
end

function Healthbar:_getThreatState(player)
    local cfg = self.config
    if cfg._STANDALONE_FORCE_THREAT then
        local forced = cfg._STANDALONE_FORCE_THREAT
        if forced == "aiming" then return "aiming", 1.0 end
        if forced == "seen" then return "seen", 1.0 end
        return "none", 0
    end
    if not cfg._BUS or not cfg._BUS.ViewLines then return "none", 0 end
    local hit = cfg._BUS.ViewLines.Hit[player] == true
    local vis = cfg._BUS.ViewLines.Visibility[player] or 0
    local seen = vis >= cfg.THREAT_SIGHT_THRESHOLD
    if hit then return "aiming", vis end
    if seen then return "seen", vis end
    return "none", vis
end

function Healthbar:_updateArrows(now)
    local cfg = self.config
    local cam = workspace.CurrentCamera
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not cfg.THREAT_ARROWS_ENABLED or not cam or not myRoot then for _, data in pairs(self._arrows) do data.frame.Visible = false end return end
    local orbitRadius = self:_getOrbitRadius()

    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local data = self._arrows[player]
        if not root then if data then data.frame.Visible = false end continue end
        local threatState, vis = self:_getThreatState(player)
        local dist = (myRoot.Position - root.Position).Magnitude
        local include = threatState ~= "none"
        if not include and cfg.THREAT_IDLE_MAX_DISTANCE > 0 and dist <= cfg.THREAT_IDLE_MAX_DISTANCE then include = true end
        if not include then if data then data.frame.Visible = false end continue end

        data = self:_createArrow(player)
        local rel = cam.CFrame:PointToObjectSpace(root.Position)
        local angle = math.atan2(rel.X, -rel.Z)
        local x, y = math.sin(angle) * orbitRadius, -math.cos(angle) * orbitRadius
        local rotDeg = math.deg(angle)
        data.frame.Position, data.frame.Rotation = UDim2.new(0.5, x, 0.5, y), rotDeg
        data.nameLabel.Rotation, data.distLabel.Rotation = -rotDeg, -rotDeg

        if threatState == "aiming" and data.threatState ~= "aiming" and cfg.FLASH_ENABLED then data.flashStart = now end
        if threatState ~= "aiming" then data.flashStart = nil end
        data.threatState = threatState

        local alpha
        if data.flashStart then
            local elapsed = now - data.flashStart
            if elapsed < cfg.FLASH_DURATION then alpha = self:_computeFlashTransparency(elapsed) else data.flashStart, alpha = nil, cfg.THREAT_ALPHA_AIMING end
        else
            if threatState == "aiming" then alpha = cfg.THREAT_ALPHA_AIMING elseif threatState == "seen" then alpha = cfg.THREAT_ALPHA_SEEN else alpha = cfg.THREAT_ALPHA_IDLE end
        end

        data.arrow.ImageTransparency, data.nameLabel.TextTransparency, data.distLabel.TextTransparency = alpha, alpha, alpha
        data.nameLabel.TextColor3 = getTeamColor(player) or Color3.new(1,1,1)
        data.distLabel.TextColor3 = getDistanceColor(dist, 500)

        local displayName = player.DisplayName
        if not displayName or displayName == "" then displayName = player.Name end
        if threatState == "aiming" or threatState == "seen" then
            data.nameLabel.Text, data.nameLabel.Visible, data.distLabel.Position = displayName, true, UDim2.new(0.5, 0, 1, 14)
        else
            data.nameLabel.Visible, data.distLabel.Position = false, UDim2.new(0.5, 0, 1, 2)
        end
        data.distLabel.Text, data.frame.Visible = string.format("%d", math.floor(dist)), true
    end

    for player, data in pairs(self._arrows) do
        if not player.Parent then data.frame:Destroy(); self._arrows[player] = nil end
    end
end

function Healthbar:_spawnIndicator(delta)
    local cfg = self.config
    if not cfg.INDICATOR_ENABLED then return end
    local isDamage, amount = delta < 0, math.abs(delta)
    if amount < 0.5 then return end
    local side = isDamage and cfg.INDICATOR_DAMAGE_SIDE or cfg.INDICATOR_HEAL_SIDE
    local color = isDamage and cfg.INDICATOR_DAMAGE_COLOR or cfg.INDICATOR_HEAL_COLOR
    local text = string.format(isDamage and "-%d" or "+%d", math.floor(amount + 0.5))

    local label = Instance.new("TextLabel")
    label.AnchorPoint, label.BackgroundTransparency, label.Size, label.Font, label.TextSize, label.TextColor3, label.TextStrokeTransparency, label.TextStrokeColor3, label.Text, label.ZIndex, label.Parent = Vector2.new(0.5, 0.5), 1, UDim2.fromOffset(80, 20), Enum.Font.GothamBold, cfg.INDICATOR_SIZE, color, cfg.INDICATOR_STROKE_TRANSPARENCY, Color3.new(0,0,0), text, 20, self._hud
    local startX = cfg.INDICATOR_START_X * side
    label.Position = UDim2.new(0.5, startX, 0.5, 0)
    local drift, peakY, endY = math.random(-cfg.INDICATOR_DRIFT_X, cfg.INDICATOR_DRIFT_X), -cfg.INDICATOR_RISE_HEIGHT, cfg.INDICATOR_FALL_HEIGHT

    TweenService:Create(label, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, startX + drift, 0.5, peakY) }):Play()
    task.delay(0.35, function()
        if not label.Parent then return end
        local t = TweenService:Create(label, TweenInfo.new(cfg.INDICATOR_DURATION - 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, startX + drift, 0.5, endY), TextTransparency = 1, TextStrokeTransparency = 1 })
        t:Play(); t.Completed:Connect(function() label:Destroy() end)
    end)
end

function Healthbar:_triggerShake(deltaMagnitude, maxHP)
    local cfg = self.config
    if not cfg.SHAKE_ENABLED or self._shakeActive then return end
    local intensity = math.min(cfg.SHAKE_INTENSITY + deltaMagnitude * cfg.SHAKE_INTENSITY_PER_DMG, cfg.SHAKE_MAX)
    local angle = math.random() * math.pi * 2
    local dx, dy = math.cos(angle) * intensity, math.sin(angle) * intensity
    self._shakeActive = true

    local t1 = TweenService:Create(self._hud, TweenInfo.new(cfg.SHAKE_DURATION, cfg.SHAKE_STYLE, cfg.SHAKE_DIRECTION), { Position = UDim2.new(0.5, dx, 0.5, dy) })
    t1:Play()
    if cfg.SHAKE_ROTATE_CIRCULAR and cfg.CIRCULAR_ENABLED and self._circular and maxHP and maxHP > 0 then
        local fraction = clamp(deltaMagnitude / maxHP, 0, 1)
        local direction = (dx >= 0) and 1 or -1
        local rotDeg = direction * (cfg.SHAKE_ROTATION_DEGREES or 8) * fraction
        self._circular.Rotation = 0
        local rotTween = TweenService:Create(self._circular, TweenInfo.new(cfg.SHAKE_DURATION, cfg.SHAKE_STYLE, cfg.SHAKE_DIRECTION), { Rotation = rotDeg })
        rotTween:Play(); rotTween.Completed:Connect(function() TweenService:Create(self._circular, TweenInfo.new(cfg.SHAKE_DURATION * 1.5, cfg.SHAKE_STYLE, cfg.SHAKE_DIRECTION), { Rotation = 0 }):Play() end)
    end
    t1.Completed:Connect(function()
        local back = TweenService:Create(self._hud, TweenInfo.new(cfg.SHAKE_DURATION * 1.5, cfg.SHAKE_STYLE, cfg.SHAKE_DIRECTION), { Position = UDim2.new(0.5, 0, 0.5, 0) })
        back:Play(); back.Completed:Connect(function() self._shakeActive = false end)
    end)
end

function Healthbar:_triggerPulse(delta, maxHP)
    local cfg = self.config
    if not cfg.PULSE_ENABLED or maxHP <= 0 then return end
    local isDamage, amount = delta < 0, math.abs(delta)
    local factor = isDamage and amount * cfg.PULSE_DAMAGE_PER_HP or amount * cfg.PULSE_HEAL_PER_HP
    factor = math.min(factor, cfg.PULSE_MAX)
    if factor <= 0.001 then return end
    self._pulseTarget = 1 + factor
    self._pulseInDur = isDamage and cfg.PULSE_IN_DURATION or cfg.PULSE_HEAL_IN_DURATION
    self._pulseOutDur = isDamage and cfg.PULSE_OUT_DURATION or cfg.PULSE_HEAL_OUT_DURATION
    self._pulseStart, self._pulsePhase = os.clock(), "in"
end

function Healthbar:_onHealthChanged(newHP, maxHP)
    if self._lastHealth == nil then self._lastHealth = newHP; return end
    local delta = newHP - self._lastHealth
    self._lastHealth, self._lastChangeTime, self._lastFullHPTime = newHP, os.clock(), nil
    if math.abs(delta) < 0.01 then return end

    table.insert(self._recentChanges, { t = os.clock(), delta = delta })
    while #self._recentChanges > self.config.DPS_MAX_EVENTS do table.remove(self._recentChanges, 1) end
    self._currentAlpha = math.min(self._currentAlpha, self.config.OPACITY_MIN + 0.05)

    local cfg = self.config
    if delta < 0 and cfg.SHAKE_ON_DAMAGE then self:_triggerShake(math.abs(delta), maxHP)
    elseif delta > 0 and cfg.SHAKE_ON_HEAL then self:_triggerShake(math.abs(delta), maxHP) end
    self:_triggerPulse(delta, maxHP); self:_spawnIndicator(delta)
end

function Healthbar:_hookCharacter(char)
    if not char then return end
    if self._character == char and self._humanoid and self._humanoid.Parent then return end
    if self._charConn then pcall(function() self._charConn:Disconnect() end); self._charConn = nil end
    self._character = char
    local hum = char:FindFirstChild("Humanoid")
    if not hum then self._humanoid = nil; return end
    self._humanoid, self._lastHealth, self._recentChanges, self._lastChangeTime, self._lastFullHPTime = hum, hum.Health, {}, os.clock(), nil
    self._charConn = hum.HealthChanged:Connect(function(hp) self:_onHealthChanged(hp, hum.MaxHealth) end)
end

function Healthbar:_computeRate(now)
    local cfg = self.config
    while #self._recentChanges > 0 and now - self._recentChanges[1].t > math.max(cfg.DPS_WINDOW, cfg.DPS_DECAY_TIME) do table.remove(self._recentChanges, 1) end
    if cfg.DPS_MODE == "Instant" then
        if #self._recentChanges == 0 then return 0 end
        local last = self._recentChanges[#self._recentChanges]
        local age = now - last.t; if age >= cfg.DPS_DECAY_TIME then return 0 end
        return last.delta * (1 - age / cfg.DPS_DECAY_TIME)
    end
    local sum = 0
    for _, e in ipairs(self._recentChanges) do
        local age = now - e.t
        if cfg.DPS_MODE == "Weighted" then if age < cfg.DPS_DECAY_TIME then sum = sum + e.delta * (1 - age / cfg.DPS_DECAY_TIME) end
        else if now - e.t <= cfg.DPS_WINDOW then sum = sum + e.delta end end
    end
    return cfg.DPS_MODE == "Weighted" and sum or sum / math.max(cfg.DPS_WINDOW, 1)
end

function Healthbar:_getStackBottom()
    local cfg = self.config
    local halfW, halfH
    if cfg.CIRCULAR_ENABLED then
        halfW, halfH = cfg.CIRCULAR_RADIUS, cfg.CIRCULAR_RADIUS
    else
        halfW, halfH = self._barWidthPx/2, self._barHeightPx/2
    end
    
    local lowest = halfH
    
    if cfg.TEXT_ENABLED then
        local _, ay, _, sy = self:_resolveAnchor(cfg.TEXT_POSITION, halfW, halfH, cfg.TEXT_POSITION_GAP)
        local textY = sy + (cfg.TEXT_OFFSET_Y or 0)
        local textH = self._textLabel.Size.Y.Offset
        local textBottom = 0
        if ay == 1 then textBottom = textY 
        elseif ay == 0 then textBottom = textY + textH
        else textBottom = textY + textH/2 end
        if textBottom > lowest then lowest = textBottom end
    end
    
    if cfg.DPS_ENABLED and self._dpsLabel.Visible then
        local _, ay, _, sy = self:_resolveAnchor(cfg.DPS_POSITION, halfW, halfH, cfg.DPS_POSITION_GAP)
        local dpsY = sy + (cfg.DPS_OFFSET_Y or 0)
        local dpsH = self._dpsLabel.Size.Y.Offset
        local dpsBottom = 0
        if ay == 1 then dpsBottom = dpsY
        elseif ay == 0 then dpsBottom = dpsY + dpsH
        else dpsBottom = dpsY + dpsH/2 end
        if dpsBottom > lowest then lowest = dpsBottom end
    end
    
    return lowest
end

function Healthbar:update()
    local now = os.clock()
    local hum = self._humanoid
    local cfg = self.config

    if not self._gui or not self._gui.Parent then
        if self._gui then pcall(function() self._gui:Destroy() end) end
        self:_buildUI(); self:_recomputeBaseSize()
    end

    local myChar = LocalPlayer.Character
    if myChar and (myChar ~= self._character or not hum or not hum.Parent or hum.Health <= 0) then self:_hookCharacter(myChar); hum = self._humanoid end
    if not hum or not hum.Parent or hum.Health <= 0 then
        self._hud.GroupTransparency = 1
        for _, data in pairs(self._arrows) do data.frame.Visible = false end
        return
    end

    local hp, maxHP = hum.Health, math.max(hum.MaxHealth, 1)
    local pct = clamp(hp / maxHP, 0, 1)
    local mode = cfg.PROGRESSION
    if mode == "Both" then self._bar.AnchorPoint, self._bar.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0)
    elseif mode == "Right" then self._bar.AnchorPoint, self._bar.Position = Vector2.new(0, 0.5), UDim2.new(0.5, -self._barWidthPx/2, 0.5, 0)
    elseif mode == "Left" then self._bar.AnchorPoint, self._bar.Position = Vector2.new(1, 0.5), UDim2.new(0.5, self._barWidthPx/2, 0.5, 0) end

    if cfg.CIRCULAR_ENABLED then
        local N, litCount, fillColor = cfg.CIRCULAR_SEGMENTS, math.floor(cfg.CIRCULAR_SEGMENTS * pct + 0.5), self:_resolveFillColor(pct)
        for i, seg in ipairs(self._ringSegments) do
            if i <= litCount then seg.BackgroundColor3, seg.BackgroundTransparency = fillColor, 0
            else seg.BackgroundColor3, seg.BackgroundTransparency = cfg.CIRCULAR_UNFILLED_COLOR, cfg.CIRCULAR_UNFILLED_TRANSPARENCY end
        end
    else
        self._bar.Size = UDim2.fromOffset(self._barWidthPx * pct, self._barHeightPx)
        local fillColor = self:_resolveFillColor(pct)
        self._bar.BackgroundColor3, self._stroke.Color = fillColor, self:_resolveBorderColor(pct, fillColor)
    end

    if cfg.TEXT_ENABLED then
        local tl = self._textLabel
        tl.Visible, tl.Text = true, self:_formatText(hp, maxHP, pct)
        local textC = self:_resolveTextColor(pct)
        tl.TextColor3 = textC
        local strokeC = cfg.TEXT_STROKE_COLOR_AUTO and textC or cfg.TEXT_STROKE_COLOR
        if self._textUIStroke then self._textUIStroke.Color = strokeC else tl.TextStrokeColor3 = strokeC end
    else self._textLabel.Visible = false end

    if cfg.DPS_ENABLED then
        local rate = self:_computeRate(now)
        local rounded = math.floor(math.abs(rate) * 10 + 0.5) / 10
        if rounded < cfg.DPS_THRESHOLD then self._dpsLabel.Visible = false
        else
            self._dpsLabel.Visible = true
            if rate < 0 then self._dpsLabel.Text, self._dpsLabel.TextColor3 = string.format("%.1f DPS", rounded), cfg.DPS_DAMAGE_COLOR
            else self._dpsLabel.Text, self._dpsLabel.TextColor3 = string.format("%.1f HPS", rounded), cfg.DPS_HEAL_COLOR end
        end
    else self._dpsLabel.Visible = false end

    -- TARGET ACQUIRED LOGIC
    local hasTarget = false
    if cfg._BUS and cfg._BUS.AimTools then hasTarget = cfg._BUS.AimTools.HasTarget end
    if not hasTarget and cfg._BUS and cfg._BUS.ViewLines and cfg._BUS.ViewLines.ValidTarget then
        for _, v in pairs(cfg._BUS.ViewLines.ValidTarget) do if v then hasTarget = true; break end end
    end

    -- DYNAMIC OPACITY
    local finalHudAlpha
    if cfg.ALWAYS_VISIBLE then finalHudAlpha = cfg.ALWAYS_VISIBLE_ALPHA
    elseif cfg.OPACITY_ENABLED then
        local overrideAlwaysOn = cfg.OPACITY_ALWAYS_VISIBLE_BELOW_ENABLED and pct < (cfg.OPACITY_ALWAYS_VISIBLE_BELOW_PCT or 0.33)
        local targetAlpha
        
        if hasTarget then
            targetAlpha = cfg.OPACITY_MIN
            self._lastChangeTime = now
            if self._currentAlpha > cfg.OPACITY_MIN then
                self._currentAlpha = cfg.OPACITY_MIN
            end
        elseif overrideAlwaysOn then 
            targetAlpha = cfg.OPACITY_MIN
        elseif pct >= 0.999 then
            if not self._lastFullHPTime then self._lastFullHPTime = now end
            targetAlpha = (now - self._lastFullHPTime > cfg.OPACITY_FULL_HP_DELAY) and cfg.OPACITY_FULL_HP_TRANSPARENCY or cfg.OPACITY_MIN
        else
            self._lastFullHPTime = nil
            local idle = now - self._lastChangeTime
            if idle < cfg.OPACITY_IDLE_FADE_START then targetAlpha = cfg.OPACITY_MIN
            else
                local span = math.max(cfg.OPACITY_IDLE_FADE_END - cfg.OPACITY_IDLE_FADE_START, 1e-3)
                targetAlpha = lerp(cfg.OPACITY_MIN, cfg.OPACITY_MAX_IDLE_FADE, clamp((idle - cfg.OPACITY_IDLE_FADE_START) / span, 0, 1))
            end
        end
        
        local dt, rate = self._lastDt or (1/60), (targetAlpha < self._currentAlpha) and cfg.OPACITY_FADE_IN_RATE or cfg.OPACITY_FADE_OUT_RATE
        self._currentAlpha = self._currentAlpha + (targetAlpha - self._currentAlpha) * math.min(dt * rate, 1)
        finalHudAlpha = clamp(self._currentAlpha, 0, 1)
    else 
        finalHudAlpha = 0 
    end

    self._hud.GroupTransparency = finalHudAlpha

    -- UPDATE TARGET LABEL (Using finalHudAlpha for opacity)
    if self._targetLabel then
        self._targetLabel.Visible = cfg.TARGET_ENABLED and hasTarget
        
        if self._targetLabel.Visible then
            local lowestY = self:_getStackBottom()
            self._targetLabel.Position = UDim2.new(0.5, 0, 0.5, lowestY + cfg.TARGET_OFFSET_Y)
            
            local targetPart = cfg._BUS.AimTools and cfg._BUS.AimTools.TargetPart
            local partStr = targetPart and ("[" .. targetPart .. "] ") or ""
            
            self._targetLabel.Text = partStr .. cfg.TARGET_TEXT
            self._targetLabel.TextColor3 = cfg.TARGET_COLOR
            self._targetLabel.TextTransparency = finalHudAlpha
            self._targetLabel.TextStrokeTransparency = math.min(1, finalHudAlpha + 0.5)
        end
    end

    self:_updateArrows(now)

    if self._pulseStart then
        local elapsed = now - self._pulseStart
        if self._pulsePhase == "in" then
            local t = clamp(elapsed / self._pulseInDur, 0, 1)
            self._pulseValue = lerp(1.0, self._pulseTarget, t)
            if t >= 1 then self._pulsePhase, self._pulseStart = "out", now end
        else
            local t = clamp(elapsed / self._pulseOutDur, 0, 1)
            self._pulseValue = lerp(self._pulseTarget, 1.0, t)
            if t >= 1 then self._pulseValue, self._pulseStart = 1.0, nil end
        end
    end

    local lowHpScale = self:_computeLowHpScale(pct)
    local combinedScale = lowHpScale * self._pulseValue
    if self._uiScale then self._uiScale.Scale = combinedScale end
    local counter = (cfg.LOWHP_SCALE_AFFECTS_TEXT == false) and (1 / math.max(combinedScale, 1e-3)) or 1
    if self._textCounterScale then self._textCounterScale.Scale = counter end
    if self._dpsCounterScale then self._dpsCounterScale.Scale = counter end
end

function Healthbar:_tick()
    local now = os.clock()
    self._lastDt, self._lastTick = now - (self._lastTick or now), now
    local cfg = self.config
    if cfg.UPDATE_INTERVAL > 0 then
        if now - self._lastUpdate < cfg.UPDATE_INTERVAL then return end
        self._lastUpdate = now
    end
    self:update()
end

function Healthbar:start()
    if self._running then return end
    self._running, self._lastTick = true, os.clock()
    self:_track(UserInputService.InputChanged:Connect(function(input)
        if not self._running then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement and self.config.FOLLOW_CURSOR then
            self._root.Position = UDim2.new(0, input.Position.X + self.config.CURSOR_OFFSET_X, 0, input.Position.Y + self.config.CURSOR_OFFSET_Y)
        end
    end))
    local m = UserInputService:GetMouseLocation()
    self._root.Position = UDim2.new(0, m.X + self.config.CURSOR_OFFSET_X, 0, m.Y + self.config.CURSOR_OFFSET_Y)
    if LocalPlayer.Character then self:_hookCharacter(LocalPlayer.Character) end
    self:_track(LocalPlayer.CharacterAdded:Connect(function(char) self:_hookCharacter(char) end))
    self:_track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function() self:_recomputeBaseSize() end))
    self:_track(RunService.RenderStepped:Connect(function() if self._running then self:_tick() end end))
end

function Healthbar:stop()
    self._running = false
    for i = #self._connections, 1, -1 do self._connections[i]:Disconnect(); self._connections[i] = nil end
    self._connections = {}
    if self._charConn then pcall(function() self._charConn:Disconnect() end); self._charConn = nil end
    if self._gui then pcall(function() self._gui:Destroy() end); self._gui = nil end
end

function Healthbar:setConfig(partial)
    if not partial then return end
    local circularChanged = false
    for k, v in pairs(partial) do
        self.config[k] = v
        if k == "CIRCULAR_ENABLED" or k == "CIRCULAR_RADIUS"
            or k == "CIRCULAR_SEGMENTS" or k == "CIRCULAR_SEG_WIDTH"
            or k == "CIRCULAR_SEG_OVERLAP" or k == "CIRCULAR_ROUND_ENDS"
            or k == "CIRCULAR_START_ANGLE" or k == "CIRCULAR_CLOCKWISE" then
            circularChanged = true
        end
    end
    if circularChanged then self:_rebuildCircular() end
    self:_recomputeBaseSize()
end

return Healthbar
