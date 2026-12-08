--[[ //ViewLines V2 — Weaver Module\\ ]]
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local ViewLines = {}
ViewLines.__index = ViewLines

local DEFAULTS = {
    FOV_DEGREES  = 90,
    SAMPLE_PARTS = {
        "Head", "UpperTorso", "LowerTorso", "Torso",
        "LeftUpperArm", "RightUpperArm", "Left Arm", "Right Arm",
    },
    SHOW_SIGHT_BEAM        = true,
    HIDE_SIGHT_WHEN_AIMED  = true,
    VISIBLE_COLOR          = Color3.fromRGB(255, 45, 45),
    BLOCKED_COLOR          = Color3.fromRGB(80, 80, 80),
    VISIBLE_WIDTH          = 0.15,
    BLOCKED_WIDTH          = 0.05,
    SIGHT_ALPHA_UNVIEWED   = 0.75,
    SIGHT_ALPHA_VIEWED     = 0.05,
    SHOW_LOOK_BEAM         = true,
    LOOK_COLOR             = Color3.fromRGB(60, 140, 255),
    LOOK_HIT_COLOR         = Color3.fromRGB(255, 40, 40),
    LOOK_TRANSPARENCY_NEAR = 0.10,
    LOOK_TRANSPARENCY_FAR  = 0.95,
    LOOK_WIDTH             = 0.18,
    LOOK_RANGE             = 150,
    LOOK_CLAMP_TO_WALL     = true,
    LOOK_HIT_RADIUS        = 1.5,
    SHOW_LOOK_DOT          = true,
    LOOK_DOT_SIZE          = 0.35,
    LOOK_DOT_ALPHA         = 0.1,
    TEAM_CHECK             = true,
    IGNORE_WATER           = true,
    MAX_DISTANCE           = 0,
    BEAM_OCCLUDE_ENABLED   = true,
    BEAM_OCCLUDE_THRESHOLD = 0.85,
    BEAM_OCCLUDE_MIN_ALPHA = 0.9,
    UPDATE_INTERVAL        = 0.05,
    _BUS                   = nil,
}

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function eyeOf(head)
    local look = head.CFrame.LookVector
    return head.Position + look * (head.Size.Z * 0.5), look
end

local function applyBeamOcclusion(cfg, worldA, worldB, baseAlpha)
    if not cfg.BEAM_OCCLUDE_ENABLED then return baseAlpha end
    local cam = workspace.CurrentCamera
    if not cam then return baseAlpha end
    local camPos, camLook = cam.CFrame.Position, cam.CFrame.LookVector
    local facing = 0
    if worldA then
        local toA = worldA - camPos
        local dA  = toA.Magnitude
        if dA > 1e-3 then facing = math.max(facing, camLook:Dot(toA / dA)) end
    end
    if worldA and worldB then
        local mid  = (worldA + worldB) * 0.5
        local toM  = mid - camPos
        local dM   = toM.Magnitude
        if dM > 1e-3 then facing = math.max(facing, camLook:Dot(toM / dM)) end
    end
    local thresh = cfg.BEAM_OCCLUDE_THRESHOLD or 0.85
    if facing <= thresh then return baseAlpha end
    local factor = (facing - thresh) / math.max(1 - thresh, 1e-3)
    local minA   = cfg.BEAM_OCCLUDE_MIN_ALPHA or 0.9
    return clamp(baseAlpha + (minA - baseAlpha) * factor, 0, 1)
end

function ViewLines.new(overrides)
    local self = setmetatable({}, ViewLines)
    self.config = {}
    for k, v in pairs(DEFAULTS) do self.config[k] = v end
    if overrides then
        for k, v in pairs(overrides) do self.config[k] = v end
    end
    self._entries, self._connections, self._running, self._lastUpdate = {}, {}, false, 0
    return self
end

function ViewLines:_track(conn) self._connections[#self._connections + 1] = conn; return conn end

function ViewLines:_rayParams(ignoreChar)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = { ignoreChar }
    p.IgnoreWater = self.config.IGNORE_WATER
    return p
end

function ViewLines:_isHostile(player)
    if player == LocalPlayer then return false end
    if self.config.TEAM_CHECK and player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team then return false end
    return true
end

function ViewLines:_getSamplePoints(char)
    local pts = {}
    for _, name in ipairs(self.config.SAMPLE_PARTS) do
        local part = char:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            pts[#pts + 1] = { pos = part.Position, radius = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5 }
        end
    end
    if #pts == 0 then
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then pts[1] = { pos = root.Position, radius = 1.5 } end
    end
    return pts
end

function ViewLines:_publishToBus(player, hit, vis)
    local bus = self.config._BUS
    if not bus or not bus.ViewLines then return end
    bus.ViewLines.Hit[player] = hit
    bus.ViewLines.Visibility[player] = vis
end

function ViewLines:_publishClear(player)
    local bus = self.config._BUS
    if not bus or not bus.ViewLines then return end
    bus.ViewLines.Hit[player] = nil
    bus.ViewLines.Visibility[player] = nil
end

function ViewLines:_publishClearAll()
    local bus = self.config._BUS
    if not bus or not bus.ViewLines then return end
    bus.ViewLines.Hit, bus.ViewLines.Visibility = {}, {}
end

function ViewLines:_ensureEntry(player, myRoot)
    local char = player.Character
    if not char then return nil end
    local head = char:FindFirstChild("Head")
    if not head or not head:IsA("BasePart") then return nil end
    if not myRoot or not myRoot:IsA("BasePart") then return nil end

    local e = self._entries[player]
    if e and e.viewerHead == head and e.myRoot == myRoot and e.viewerHead.Parent and e.myRoot.Parent then return e end
    if e then self:_cleanup(player) end

    local cfg = self.config
    local sa = Instance.new("Attachment"); sa.Parent = head
    local sb = Instance.new("Attachment"); sb.Parent = myRoot

    local sight = Instance.new("Beam")
    sight.Attachment0, sight.Attachment1 = sa, sb
    sight.FaceCamera, sight.LightEmission, sight.LightInfluence = true, 1, 0
    sight.Width0, sight.Width1 = cfg.BLOCKED_WIDTH, cfg.BLOCKED_WIDTH
    sight.Color = ColorSequence.new(cfg.BLOCKED_COLOR)
    sight.Transparency = NumberSequence.new(cfg.SIGHT_ALPHA_UNVIEWED)
    sight.Parent = workspace

    local lookFace = Instance.new("Attachment")
    lookFace.Position = Vector3.new(0, 0, -head.Size.Z * 0.5)
    lookFace.Parent = head

    local lookTip = Instance.new("Attachment")
    lookTip.Position = Vector3.new(0, 0, -head.Size.Z * 0.5 - cfg.LOOK_RANGE)
    lookTip.Parent = head

    local lookBeam = Instance.new("Beam")
    lookBeam.Attachment0, lookBeam.Attachment1 = lookFace, lookTip
    lookBeam.FaceCamera, lookBeam.LightEmission, lookBeam.LightInfluence = true, 1, 0
    lookBeam.Width0, lookBeam.Width1 = cfg.LOOK_WIDTH, cfg.LOOK_WIDTH
    lookBeam.Color = ColorSequence.new(cfg.LOOK_COLOR)
    lookBeam.Transparency = NumberSequence.new(cfg.LOOK_TRANSPARENCY_NEAR)
    lookBeam.Enabled = cfg.SHOW_LOOK_BEAM
    lookBeam.Parent = workspace

    local dotPart
    if cfg.SHOW_LOOK_DOT then
        dotPart = Instance.new("Part")
        dotPart.Shape = Enum.PartType.Ball
        dotPart.Size = Vector3.new(cfg.LOOK_DOT_SIZE, cfg.LOOK_DOT_SIZE, cfg.LOOK_DOT_SIZE)
        dotPart.Anchored, dotPart.CanCollide, dotPart.CanQuery, dotPart.CanTouch, dotPart.CastShadow = true, false, false, false, false
        dotPart.Material = Enum.Material.Neon
        dotPart.Color = cfg.LOOK_COLOR
        dotPart.Transparency = cfg.LOOK_DOT_ALPHA
        dotPart.Parent = workspace
    end

    self._entries[player] = {
        sightBeam = sight, sightAttViewer = sa, sightAttMine = sb,
        viewerHead = head, myRoot = myRoot,
        lookBeam = lookBeam, lookAttFace = lookFace, lookAttTip = lookTip,
        dotPart = dotPart,
    }
    return self._entries[player]
end

function ViewLines:_cleanup(player)
    local e = self._entries[player]
    if not e then return end
    for _, obj in ipairs({ e.sightBeam, e.sightAttViewer, e.sightAttMine, e.lookBeam, e.lookAttFace, e.lookAttTip, e.dotPart }) do
        if obj then pcall(function() obj:Destroy() end) end
    end
    self._entries[player] = nil
    self:_publishClear(player)
end

function ViewLines:_cleanupAll()
    for player in pairs(self._entries) do self:_cleanup(player) end
    self:_publishClearAll()
end

function ViewLines:_evaluateVisibility(viewerChar, viewerHead, myChar, mySamples)
    if #mySamples == 0 then return 0 end
    local eye, look = eyeOf(viewerHead)
    local params, cosHalf = self:_rayParams(viewerChar), math.cos(math.rad(self.config.FOV_DEGREES * 0.5))
    local hits = 0
    for _, s in ipairs(mySamples) do
        local toSample = s.pos - eye
        local dist = toSample.Magnitude
        if dist > 0.001 then
            local dir = toSample / dist
            if look:Dot(dir) >= cosHalf then
                local res = workspace:Raycast(eye, toSample, params)
                if res == nil or res.Instance:IsDescendantOf(myChar) then hits += 1 end
            end
        end
    end
    return hits / #mySamples
end

function ViewLines:_lookBeamHitsMe(viewerChar, viewerHead, myChar, mySamples)
    local eye, look = eyeOf(viewerHead)
    local range, radius = self.config.LOOK_RANGE, self.config.LOOK_HIT_RADIUS
    local params = self:_rayParams(viewerChar)
    for _, s in ipairs(mySamples) do
        local toSample = s.pos - eye
        local t = clamp(toSample:Dot(look), 0, range)
        local closest = eye + look * t
        if (s.pos - closest).Magnitude <= s.radius + radius then
            local res = workspace:Raycast(eye, s.pos - eye, params)
            if res == nil or res.Instance:IsDescendantOf(myChar) then return true end
        end
    end
    return false
end

function ViewLines:_updateLookGeometry(entry, viewerHead, viewerChar)
    local cfg = self.config
    local eye, look = eyeOf(viewerHead)
    local length = cfg.LOOK_RANGE
    if cfg.LOOK_CLAMP_TO_WALL then
        local res = workspace:Raycast(eye, look * cfg.LOOK_RANGE, self:_rayParams(viewerChar))
        if res then length = (res.Position - eye).Magnitude end
    end
    local endWorld = eye + look * length
    entry.lookAttTip.Position = viewerHead.CFrame:PointToObjectSpace(endWorld)
    if entry.dotPart and entry.dotPart.Parent then entry.dotPart.CFrame = CFrame.new(endWorld) end
    return endWorld, length
end

function ViewLines:_applySightAppearance(beam, vis)
    local cfg = self.config
    local color, width, transparency
    if vis <= 0 then
        color, width, transparency = cfg.BLOCKED_COLOR, cfg.BLOCKED_WIDTH, cfg.SIGHT_ALPHA_UNVIEWED
    elseif vis >= 1 then
        color, width, transparency = cfg.VISIBLE_COLOR, cfg.VISIBLE_WIDTH, cfg.SIGHT_ALPHA_VIEWED
    else
        color = cfg.BLOCKED_COLOR:Lerp(cfg.VISIBLE_COLOR, vis)
        width = cfg.BLOCKED_WIDTH + (cfg.VISIBLE_WIDTH - cfg.BLOCKED_WIDTH) * vis
        transparency = cfg.SIGHT_ALPHA_UNVIEWED + (cfg.SIGHT_ALPHA_VIEWED - cfg.SIGHT_ALPHA_UNVIEWED) * vis
    end
    local a0, a1 = beam.Attachment0.WorldPosition, beam.Attachment1.WorldPosition
    beam.Color, beam.Width0, beam.Width1 = ColorSequence.new(color), width, width
    beam.Transparency = NumberSequence.new(applyBeamOcclusion(cfg, a0, a1, transparency))
end

function ViewLines:_applyLookAppearance(entry, hit, length)
    local cfg = self.config
    entry.lookBeam.Color = ColorSequence.new(hit and cfg.LOOK_HIT_COLOR or cfg.LOOK_COLOR)
    local ratio = clamp(length / math.max(cfg.LOOK_RANGE, 1e-3), 0, 1)
    local tipT = cfg.LOOK_TRANSPARENCY_NEAR + (cfg.LOOK_TRANSPARENCY_FAR - cfg.LOOK_TRANSPARENCY_NEAR) * ratio
    local a0, a1 = entry.lookAttFace.WorldPosition, entry.lookAttTip.WorldPosition
    local occludedNear = applyBeamOcclusion(cfg, a0, a1, cfg.LOOK_TRANSPARENCY_NEAR)
    entry.lookBeam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, occludedNear), NumberSequenceKeypoint.new(1, tipT) })
    if entry.dotPart and entry.dotPart.Parent then
        entry.dotPart.Color = hit and cfg.LOOK_HIT_COLOR or cfg.LOOK_COLOR
        entry.dotPart.Transparency = applyBeamOcclusion(cfg, a0, a1, cfg.LOOK_DOT_ALPHA)
    end
end

function ViewLines:update()
    local cfg = self.config
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myChar or not myRoot then self:_cleanupAll(); return end
    local mySamples = self:_getSamplePoints(myChar)

    for player, e in pairs(self._entries) do
        if not player.Parent or not player.Character or e.myRoot ~= myRoot or not e.viewerHead.Parent or not e.myRoot.Parent then
            self:_cleanup(player)
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            if not self:_isHostile(player) then
                self:_cleanup(player)
            else
                local theirChar = player.Character
                if theirChar then
                    local distOk = true
                    if cfg.MAX_DISTANCE > 0 then
                        local theirRoot = theirChar:FindFirstChild("HumanoidRootPart")
                        if theirRoot then distOk = (myRoot.Position - theirRoot.Position).Magnitude <= cfg.MAX_DISTANCE end
                    end
                    if distOk then
                        local e = self:_ensureEntry(player, myRoot)
                        if e then
                            local head = e.viewerHead
                            local _, length = self:_updateLookGeometry(e, head, theirChar)
                            local hit = self:_lookBeamHitsMe(theirChar, head, myChar, mySamples)
                            self:_applyLookAppearance(e, hit, length)
                            local vis = self:_evaluateVisibility(theirChar, head, myChar, mySamples)
                            self:_publishToBus(player, hit, vis)
                            if cfg.HIDE_SIGHT_WHEN_AIMED and hit then
                                e.sightBeam.Enabled = false
                            else
                                e.sightBeam.Enabled = cfg.SHOW_SIGHT_BEAM
                                self:_applySightAppearance(e.sightBeam, vis)
                            end
                        end
                    else
                        self:_cleanup(player)
                    end
                else
                    self:_cleanup(player)
                end
            end
        end
    end
end

function ViewLines:start()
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
        if not ok then warn("[ViewLines] update error: " .. tostring(err)) end
    end))
    self:_track(LocalPlayer.CharacterAdded:Connect(function() self:_cleanupAll() end))
    self:_track(Players.PlayerRemoving:Connect(function(player) self:_cleanup(player) end))
end

function ViewLines:stop()
    self._running = false
    for i = #self._connections, 1, -1 do
        self._connections[i]:Disconnect()
        self._connections[i] = nil
    end
    self:_cleanupAll()
end

return ViewLines
