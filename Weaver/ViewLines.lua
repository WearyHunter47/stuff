--[[ //ViewLines V2 — Standalone Test (no UI, no getgenv, no executor APIs)\\ ]]
-- Paste anywhere: executor, LocalScript in StarterPlayerScripts, whatever.
-- Debug output is print()-only. F1 stops. Beams are the visual confirmation.

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

--------------------------------------------------------------------------------
-- ENV SHIM (works in Studio, executors, anywhere)
--------------------------------------------------------------------------------
local ENV = (function()
    if type(getgenv) == "function" then
        local ok, e = pcall(getgenv)
        if ok and e then return e end
    end
    if type(shared) == "table" then return shared end
    return _G
end)()

ENV.ModuleBus = ENV.ModuleBus or {}
ENV.ModuleBus.ViewLines = ENV.ModuleBus.ViewLines or {
    Hit = {}, Visibility = {}, Active = false,
}
ENV.ModuleBus.ViewLines.Hit        = ENV.ModuleBus.ViewLines.Hit        or {}
ENV.ModuleBus.ViewLines.Visibility = ENV.ModuleBus.ViewLines.Visibility or {}

local BUS = ENV.ModuleBus

--------------------------------------------------------------------------------
-- VIEWLINES V2 MODULE
--------------------------------------------------------------------------------
local ViewLines = {}
ViewLines.__index = ViewLines

local DEFAULTS = {
    -- detection
    FOV_DEGREES  = 90,
    SAMPLE_PARTS = {
        "Head",
        "UpperTorso", "LowerTorso", "Torso",
        "LeftUpperArm", "RightUpperArm",
        "Left Arm",     "Right Arm",
    },
    -- sight beam
    SHOW_SIGHT_BEAM        = true,
    HIDE_SIGHT_WHEN_AIMED  = true,
    VISIBLE_COLOR          = Color3.fromRGB(255, 45, 45),
    BLOCKED_COLOR          = Color3.fromRGB(80, 80, 80),
    VISIBLE_WIDTH          = 0.15,
    BLOCKED_WIDTH          = 0.05,
    SIGHT_ALPHA_UNVIEWED   = 0.75,
    SIGHT_ALPHA_VIEWED     = 0.05,
    -- look beam
    SHOW_LOOK_BEAM         = true,
    LOOK_COLOR             = Color3.fromRGB(60, 140, 255),
    LOOK_HIT_COLOR         = Color3.fromRGB(255, 40, 40),
    LOOK_TRANSPARENCY_NEAR = 0.10,
    LOOK_TRANSPARENCY_FAR  = 0.95,
    LOOK_WIDTH             = 0.18,
    LOOK_RANGE             = 150,
    LOOK_CLAMP_TO_WALL     = true,
    LOOK_HIT_RADIUS        = 1.5,
    -- look dot
    SHOW_LOOK_DOT          = true,
    LOOK_DOT_SIZE          = 0.35,
    LOOK_DOT_ALPHA         = 0.1,
    -- filters
    TEAM_CHECK             = true,
    IGNORE_WATER           = true,
    MAX_DISTANCE           = 0,
    -- beam occlusion
    BEAM_OCCLUDE_ENABLED   = true,
    BEAM_OCCLUDE_THRESHOLD = 0.85,
    BEAM_OCCLUDE_MIN_ALPHA = 0.9,
    -- throttle
    UPDATE_INTERVAL        = 0.05,
    -- injected at construction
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
    local camPos  = cam.CFrame.Position
    local camLook = cam.CFrame.LookVector
    local facing  = 0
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
    self._entries     = {}
    self._connections = {}
    self._running     = false
    self._lastUpdate  = 0
    return self
end

function ViewLines:_track(conn)
    self._connections[#self._connections + 1] = conn
    return conn
end

function ViewLines:_rayParams(ignoreChar)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = { ignoreChar }
    p.IgnoreWater = self.config.IGNORE_WATER
    return p
end

function ViewLines:_isHostile(player)
    if player == LocalPlayer then return false end
    if self.config.TEAM_CHECK
        and player.Team and LocalPlayer.Team
        and player.Team == LocalPlayer.Team
    then return false end
    return true
end

function ViewLines:_getSamplePoints(char)
    local pts = {}
    for _, name in ipairs(self.config.SAMPLE_PARTS) do
        local part = char:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            pts[#pts + 1] = {
                pos    = part.Position,
                radius = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5,
            }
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
    bus.ViewLines.Hit        = bus.ViewLines.Hit        or {}
    bus.ViewLines.Visibility = bus.ViewLines.Visibility or {}
    bus.ViewLines.Hit[player]        = hit
    bus.ViewLines.Visibility[player] = vis
end

function ViewLines:_publishClear(player)
    local bus = self.config._BUS
    if not bus or not bus.ViewLines then return end
    if bus.ViewLines.Hit        then bus.ViewLines.Hit[player]        = nil end
    if bus.ViewLines.Visibility then bus.ViewLines.Visibility[player] = nil end
end

function ViewLines:_publishClearAll()
    local bus = self.config._BUS
    if not bus or not bus.ViewLines then return end
    bus.ViewLines.Hit        = {}
    bus.ViewLines.Visibility = {}
end

function ViewLines:_ensureEntry(player, myRoot)
    local char = player.Character
    if not char then return nil end
    local head = char:FindFirstChild("Head")
    if not head or not head:IsA("BasePart") then return nil end
    if not myRoot or not myRoot:IsA("BasePart") then return nil end

    local e = self._entries[player]
    if e
        and e.viewerHead == head
        and e.myRoot == myRoot
        and e.viewerHead.Parent
        and e.myRoot.Parent
    then return e end
    if e then self:_cleanup(player) end

    local cfg = self.config
    local sa = Instance.new("Attachment"); sa.Parent = head
    local sb = Instance.new("Attachment"); sb.Parent = myRoot

    local sight = Instance.new("Beam")
    sight.Attachment0    = sa
    sight.Attachment1    = sb
    sight.FaceCamera     = true
    sight.LightEmission  = 1
    sight.LightInfluence = 0
    sight.Width0         = cfg.BLOCKED_WIDTH
    sight.Width1         = cfg.BLOCKED_WIDTH
    sight.Color          = ColorSequence.new(cfg.BLOCKED_COLOR)
    sight.Transparency   = NumberSequence.new(cfg.SIGHT_ALPHA_UNVIEWED)
    sight.Parent         = workspace

    local lookFace = Instance.new("Attachment")
    lookFace.Position = Vector3.new(0, 0, -head.Size.Z * 0.5)
    lookFace.Parent   = head

    local lookTip = Instance.new("Attachment")
    lookTip.Position = Vector3.new(0, 0, -head.Size.Z * 0.5 - cfg.LOOK_RANGE)
    lookTip.Parent   = head

    local lookBeam = Instance.new("Beam")
    lookBeam.Attachment0    = lookFace
    lookBeam.Attachment1    = lookTip
    lookBeam.FaceCamera     = true
    lookBeam.LightEmission  = 1
    lookBeam.LightInfluence = 0
    lookBeam.Width0         = cfg.LOOK_WIDTH
    lookBeam.Width1         = cfg.LOOK_WIDTH
    lookBeam.Color          = ColorSequence.new(cfg.LOOK_COLOR)
    lookBeam.Transparency   = NumberSequence.new(cfg.LOOK_TRANSPARENCY_NEAR)
    lookBeam.Enabled        = cfg.SHOW_LOOK_BEAM
    lookBeam.Parent         = workspace

    local dotPart
    if cfg.SHOW_LOOK_DOT then
        dotPart = Instance.new("Part")
        dotPart.Shape        = Enum.PartType.Ball
        dotPart.Size         = Vector3.new(cfg.LOOK_DOT_SIZE, cfg.LOOK_DOT_SIZE, cfg.LOOK_DOT_SIZE)
        dotPart.Anchored     = true
        dotPart.CanCollide   = false
        dotPart.CanQuery     = false
        dotPart.CanTouch     = false
        dotPart.CastShadow   = false
        dotPart.Material     = Enum.Material.Neon
        dotPart.Color        = cfg.LOOK_COLOR
        dotPart.Transparency = cfg.LOOK_DOT_ALPHA
        dotPart.Parent       = workspace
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
    for _, obj in ipairs({
        e.sightBeam, e.sightAttViewer, e.sightAttMine,
        e.lookBeam, e.lookAttFace, e.lookAttTip,
        e.dotPart,
    }) do
        if obj then pcall(function() obj:Destroy() end) end
    end
    self._entries[player] = nil
    self:_publishClear(player)
end

function ViewLines:_cleanupAll()
    local list = {}
    for p in pairs(self._entries) do list[#list + 1] = p end
    for _, p in ipairs(list) do self:_cleanup(p) end
    self:_publishClearAll()
end

function ViewLines:_evaluateVisibility(viewerChar, viewerHead, myChar, mySamples)
    if #mySamples == 0 then return 0 end
    local eye, look = eyeOf(viewerHead)
    local params    = self:_rayParams(viewerChar)
    local cosHalf   = math.cos(math.rad(self.config.FOV_DEGREES * 0.5))
    local hits      = 0
    for _, s in ipairs(mySamples) do
        local toSample = s.pos - eye
        local dist     = toSample.Magnitude
        if dist > 0.001 then
            local dir = toSample / dist
            if look:Dot(dir) >= cosHalf then
                local res = workspace:Raycast(eye, toSample, params)
                if res == nil or res.Instance:IsDescendantOf(myChar) then
                    hits += 1
                end
            end
        end
    end
    return hits / #mySamples
end

function ViewLines:_lookBeamHitsMe(viewerChar, viewerHead, myChar, mySamples)
    local eye, look = eyeOf(viewerHead)
    local range     = self.config.LOOK_RANGE
    local radius    = self.config.LOOK_HIT_RADIUS
    local params    = self:_rayParams(viewerChar)
    for _, s in ipairs(mySamples) do
        local toSample = s.pos - eye
        local t        = clamp(toSample:Dot(look), 0, range)
        local closest  = eye + look * t
        local d        = (s.pos - closest).Magnitude
        if d <= s.radius + radius then
            local res = workspace:Raycast(eye, s.pos - eye, params)
            if res == nil or res.Instance:IsDescendantOf(myChar) then
                return true
            end
        end
    end
    return false
end

function ViewLines:_updateLookGeometry(entry, viewerHead, viewerChar)
    local cfg = self.config
    local eye, look = eyeOf(viewerHead)
    local length = cfg.LOOK_RANGE
    if cfg.LOOK_CLAMP_TO_WALL then
        local params = self:_rayParams(viewerChar)
        local res = workspace:Raycast(eye, look * cfg.LOOK_RANGE, params)
        if res then length = (res.Position - eye).Magnitude end
    end
    local endWorld = eye + look * length
    entry.lookAttTip.Position = viewerHead.CFrame:PointToObjectSpace(endWorld)
    if entry.dotPart and entry.dotPart.Parent then
        entry.dotPart.CFrame = CFrame.new(endWorld)
    end
    return endWorld, length
end

function ViewLines:_applySightAppearance(beam, vis)
    local cfg = self.config
    local color, width, transparency
    if vis <= 0 then
        color        = cfg.BLOCKED_COLOR
        width        = cfg.BLOCKED_WIDTH
        transparency = cfg.SIGHT_ALPHA_UNVIEWED
    elseif vis >= 1 then
        color        = cfg.VISIBLE_COLOR
        width        = cfg.VISIBLE_WIDTH
        transparency = cfg.SIGHT_ALPHA_VIEWED
    else
        color = cfg.BLOCKED_COLOR:Lerp(cfg.VISIBLE_COLOR, vis)
        width = cfg.BLOCKED_WIDTH + (cfg.VISIBLE_WIDTH - cfg.BLOCKED_WIDTH) * vis
        transparency = cfg.SIGHT_ALPHA_UNVIEWED
            + (cfg.SIGHT_ALPHA_VIEWED - cfg.SIGHT_ALPHA_UNVIEWED) * vis
    end
    local a0 = beam.Attachment0 and beam.Attachment0.WorldPosition
    local a1 = beam.Attachment1 and beam.Attachment1.WorldPosition
    transparency = applyBeamOcclusion(cfg, a0, a1, transparency)
    beam.Color        = ColorSequence.new(color)
    beam.Transparency = NumberSequence.new(transparency)
    beam.Width0       = width
    beam.Width1       = width
end

function ViewLines:_applyLookAppearance(entry, hit, length)
    local cfg = self.config
    local color = hit and cfg.LOOK_HIT_COLOR or cfg.LOOK_COLOR
    entry.lookBeam.Color = ColorSequence.new(color)
    local ratio = clamp(length / math.max(cfg.LOOK_RANGE, 1e-3), 0, 1)
    local tipT  = cfg.LOOK_TRANSPARENCY_NEAR
        + (cfg.LOOK_TRANSPARENCY_FAR - cfg.LOOK_TRANSPARENCY_NEAR) * ratio
    local a0 = entry.lookAttFace and entry.lookAttFace.WorldPosition
    local a1 = entry.lookAttTip  and entry.lookAttTip.WorldPosition
    local occludedNear = applyBeamOcclusion(cfg, a0, a1, cfg.LOOK_TRANSPARENCY_NEAR)
    entry.lookBeam.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, occludedNear),
        NumberSequenceKeypoint.new(1, tipT),
    })
    if entry.dotPart and entry.dotPart.Parent then
        entry.dotPart.Color        = color
        entry.dotPart.Transparency = applyBeamOcclusion(cfg, a0, a1, cfg.LOOK_DOT_ALPHA)
    end
end

function ViewLines:update()
    local cfg    = self.config
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myChar or not myRoot then
        self:_cleanupAll()
        return
    end
    local mySamples = self:_getSamplePoints(myChar)

    local stale = {}
    for player, e in pairs(self._entries) do
        if not player.Parent
            or not player.Character
            or e.myRoot ~= myRoot
            or not e.viewerHead.Parent
            or not e.myRoot.Parent
        then stale[#stale + 1] = player end
    end
    for _, player in ipairs(stale) do self:_cleanup(player) end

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
                        if theirRoot then
                            distOk = (myRoot.Position - theirRoot.Position).Magnitude
                                <= cfg.MAX_DISTANCE
                        end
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
        local cfg = self.config
        if cfg.UPDATE_INTERVAL > 0 then
            local now = os.clock()
            if now - self._lastUpdate < cfg.UPDATE_INTERVAL then return end
            self._lastUpdate = now
        end
        local ok, err = pcall(self.update, self)
        if not ok then
            warn("[VL] update error: " .. tostring(err))
        end
    end))
    self:_track(LocalPlayer.CharacterAdded:Connect(function()
        self:_cleanupAll()
    end))
    self:_track(Players.PlayerRemoving:Connect(function(player)
        self:_cleanup(player)
    end))
end

function ViewLines:stop()
    for i = #self._connections, 1, -1 do
        local c = self._connections[i]
        self._connections[i] = nil
        if typeof(c) == "RBXScriptConnection" then c:Disconnect() end
    end
    self._connections = {}
    self:_cleanupAll()
    self._running = false
end

--------------------------------------------------------------------------------
-- BOOT + DIAGNOSTICS
--------------------------------------------------------------------------------
print("[VL] ===========================================")
print("[VL] ViewLines V2 Standalone (no UI, print debug)")
print("[VL] LocalPlayer: " .. LocalPlayer.Name)

local viewlines = ViewLines.new({ _BUS = BUS })
viewlines:start()
BUS.ViewLines.Active = true

-- report what we see right now
do
    local myChar = LocalPlayer.Character
    if myChar then
        local found, missing = {}, {}
        for _, name in ipairs(viewlines.config.SAMPLE_PARTS) do
            if myChar:FindFirstChild(name) then
                table.insert(found, name)
            else
                table.insert(missing, name)
            end
        end
        print(("[VL] Sample parts found (%d/%d): %s")
            :format(#found, #viewlines.config.SAMPLE_PARTS, table.concat(found, ", ")))
        if #missing > 0 then
            print(("[VL]   missing (expected for other rig): %s")
                :format(table.concat(missing, ", ")))
        end
    else
        print("[VL] Character not loaded yet — will hook on spawn")
    end

    local others = 0
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then others += 1 end
    end
    print(("[VL] Other players present: %d"):format(others))
    if others == 0 then
        print("[VL] WARNING: no other players — nothing to detect. Use an alt or a friend.")
    end
end
print("[VL] F1 to stop.")
print("[VL] ===========================================")

--------------------------------------------------------------------------------
-- DEBUG PRINT LOOP (change-based, no spam)
--------------------------------------------------------------------------------
local lastState = {}
local lastAlive = 0

RunService.Heartbeat:Connect(function()
    local bus = BUS
    if not bus or not bus.ViewLines then return end

    -- per-player change reporting
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local hit = bus.ViewLines.Hit[player] == true
            local vis = bus.ViewLines.Visibility[player] or 0
            local prev = lastState[player]
            if not prev
                or prev.hit ~= hit
                or math.abs(prev.vis - vis) > 0.2
            then
                print(("[VL] %-16s  hit=%-5s  vis=%.2f")
                    :format(player.Name, tostring(hit), vis))
                lastState[player] = { hit = hit, vis = vis }
            end
        end
    end

    -- purge state for players who left
    for player in pairs(lastState) do
        if not player.Parent then
            lastState[player] = nil
        end
    end

    -- heartbeat every 5s so we know it's alive even when nothing changes
    local now = os.clock()
    if now - lastAlive > 5 then
        lastAlive = now
        local tracked = 0
        for _ in pairs(viewlines._entries) do tracked += 1 end
        print(("[VL] alive — %d entries tracked"):format(tracked))
    end
end)

--------------------------------------------------------------------------------
-- KILL SWITCH
--------------------------------------------------------------------------------
local killConn
killConn = UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F1 then
        killConn:Disconnect()
        viewlines:stop()
        BUS.ViewLines.Active = false
        print("[VL] stopped.")
    end
end)
