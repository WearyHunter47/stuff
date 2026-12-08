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

    -- UPDATED: Dynamic Target Acquired positioning
    if self._targetLabel then
        local hasTarget = false
        if cfg._BUS and cfg._BUS.AimTools then hasTarget = cfg._BUS.AimTools.HasTarget end
        if not hasTarget and cfg._BUS and cfg._BUS.ViewLines and cfg._BUS.ViewLines.ValidTarget then
            for _, v in pairs(cfg._BUS.ViewLines.ValidTarget) do if v then hasTarget = true; break end end
        end
        self._targetLabel.Visible = cfg.TARGET_ENABLED and hasTarget
        
        if self._targetLabel.Visible then
            local lowestY = self:_getStackBottom()
            self._targetLabel.Position = UDim2.new(0.5, 0, 0.5, lowestY + cfg.TARGET_OFFSET_Y)
            self._targetLabel.Text = cfg.TARGET_TEXT
            self._targetLabel.TextColor3 = cfg.TARGET_COLOR
        end
    end

    self:_updateArrows(now)

    local finalHudAlpha
    if cfg.ALWAYS_VISIBLE then finalHudAlpha = cfg.ALWAYS_VISIBLE_ALPHA
    elseif cfg.OPACITY_ENABLED then
        local overrideAlwaysOn = cfg.OPACITY_ALWAYS_VISIBLE_BELOW_ENABLED and pct < (cfg.OPACITY_ALWAYS_VISIBLE_BELOW_PCT or 0.33)
        local targetAlpha
        if overrideAlwaysOn then targetAlpha = cfg.OPACITY_MIN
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
    else finalHudAlpha = 0 end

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
    self._hud.GroupTransparency = finalHudAlpha
end
