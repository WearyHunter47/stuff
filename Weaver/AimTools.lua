--[[ //AimTools V2.7 — Weaver Module\\ ]]
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

local AimTools = {}
AimTools.__index = AimTools

local DEFAULTS = {
    NOCLIP_ENABLED           = false,
    NOCLIP_RADIUS            = 2.5,
    NOCLIP_TRANSPARENCY      = 0.6,
    AIM_CONFIRMATION_ENABLED = false,
    AIM_TEAM_CHECK           = false,
    AIM_RANGE                = 1000,
    AIM_MAX_PENETRATIONS     = 15,
    AIM_CURSOR_RADIUS        = 40,
    AIM_REQUIRE_LOS          = true,
    AIM_TARGET_PARTS         = {"Head", "UpperTorso", "LowerTorso", "Torso", "LeftUpperArm", "RightUpperArm", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "LeftLowerArm", "RightLowerArm"},
    IGNORE_NO_COLLISION      = true,
    AIM_XRAY_ENABLED         = false,
    XRAY_MAX_DISTANCE        = 300,
    XRAY_TARGET_TRANSPARENCY = 0.5,
    XRAY_PREV_TRANSPARENCY   = 0.85,
    XRAY_THICKNESS           = 4,
    XRAY_WIREFRAME_COLOR     = Color3.fromRGB(255, 255, 255),
    XRAY_WIREFRAME_TRANSP    = 0.5,
    UPDATE_INTERVAL          = 0,
    _BUS                     = nil,
}

local PART_MAP = {
    Head = "HEAD", UpperTorso = "UP.TORSO", LowerTorso = "LO.TORSO", HumanoidRootPart = "TORSO", Torso = "TORSO",
    LeftUpperArm = "L.UP.ARM", RightUpperArm = "R.UP.ARM", ["Left Arm"] = "L.ARM", ["Right Arm"] = "R.ARM",
    LeftLowerArm = "L.LOW.ARM", RightLowerArm = "R.LOW.ARM",
    LeftUpperLeg = "L.UP.LEG", RightUpperLeg = "R.UP.LEG", LeftLowerLeg = "L.LOW.LEG", RightLowerLeg = "R.LOW.LEG",
    ["Left Leg"] = "L.LEG", ["Right Leg"] = "R.LEG"
}

function AimTools.new(overrides)
    local self = setmetatable({}, AimTools)
    self.config = {}
    for k, v in pairs(DEFAULTS) do self.config[k] = v end
    if overrides then 
        for k, v in pairs(overrides) do 
            if type(v) == "table" and type(self.config[k]) == "table" then
                local merged = {}; for kk, vv in pairs(self.config[k]) do merged[kk] = vv end
                for kk, vv in pairs(v) do merged[kk] = vv end
                self.config[k] = merged
            else
                self.config[k] = v 
            end
        end
    end
    self._partCache = setmetatable({}, {__mode = "k"})
    self._activeParts = {}
    self._connections = {}
    self._running = false
    self._lastUpdate = 0
    return self
end

function AimTools:_track(conn) self._connections[#self._connections + 1] = conn; return conn end

function AimTools:_resetParts()
    for _, part in ipairs(self._activeParts) do
        local data = self._partCache[part]
        if data then
            data.activeThisFrame = false
            if part and part.Parent then part.LocalTransparencyModifier = data.Transparency end
            if data.Wireframe then data.Wireframe.Parent, data.Wireframe.Adornee = nil, nil end
        end
    end
    table.clear(self._activeParts)
end

function AimTools:_fadePart(part, transparency, showWireframe)
    if not part or not part.Parent or not part:IsA("BasePart") then return end
    local data = self._partCache[part]
    if not data then
        data = { Transparency = part.LocalTransparencyModifier, Wireframe = nil, activeThisFrame = false }
        self._partCache[part] = data
    end
    part.LocalTransparencyModifier = transparency
    if showWireframe then
        if not data.Wireframe then
            data.Wireframe = Instance.new("SelectionBox")
            data.Wireframe.Name, data.Wireframe.LineThickness = "AimTools_Wireframe", 0.02
            data.Wireframe.Color3, data.Wireframe.Transparency, data.Wireframe.SurfaceTransparency = self.config.XRAY_WIREFRAME_COLOR, self.config.XRAY_WIREFRAME_TRANSP, 1
        end
        data.Wireframe.Adornee, data.Wireframe.Parent = part, CoreGui
    end
    if not data.activeThisFrame then data.activeThisFrame = true; table.insert(self._activeParts, part) end
end

function AimTools:_fadeModel(part, transparency, showWireframe)
    local model = part:FindFirstAncestorOfClass("Model")
    if model and model:FindFirstChildOfClass("Humanoid") then return end
    if part.Parent and part.Parent:IsA("Model") then
        for _, child in ipairs(part.Parent:GetChildren()) do
            if child:IsA("BasePart") then self:_fadePart(child, transparency, showWireframe) end
        end
    else self:_fadePart(part, transparency, showWireframe) end
end

function AimTools:_updateNoclip(cam)
    if not self.config.NOCLIP_ENABLED then return end
    local myChar = LocalPlayer.Character
    if not myChar then return end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    local overlapParams = OverlapParams.new()
    overlapParams.FilterType = Enum.RaycastFilterType.Exclude
    overlapParams.FilterDescendantsInstances = { myChar }
    
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = { myChar }

    local camParts = workspace:GetPartBoundsInRadius(cam.CFrame.Position, self.config.NOCLIP_RADIUS, overlapParams)
    for _, p in ipairs(camParts) do self:_fadeModel(p, self.config.NOCLIP_TRANSPARENCY, false) end

    local dir = myRoot.Position - cam.CFrame.Position
    local ray = workspace:Raycast(cam.CFrame.Position, dir, rayParams)
    if ray and ray.Instance then
        self:_fadeModel(ray.Instance, self.config.NOCLIP_TRANSPARENCY, false)
    end
end

function AimTools:_updateAim(cam)
    local bus = self.config._BUS
    if not bus or not bus.ViewLines then return end
    table.clear(bus.ViewLines.ValidTarget)
    if bus.AimTools then 
        bus.AimTools.HasTarget = false
        bus.AimTools.TargetPart = nil
        bus.AimTools.TargetPartReal = nil
        bus.AimTools.TargetPlayer = nil 
    end

    if not self.config.AIM_CONFIRMATION_ENABLED then return end
    local myChar = LocalPlayer.Character
    if not myChar then return end

    local mousePos, camPos = UserInputService:GetMouseLocation(), cam.CFrame.Position
    
    local bestTarget, bestScreenDist = nil, self.config.AIM_CURSOR_RADIUS

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local sameTeam = player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team
            if not (self.config.AIM_TEAM_CHECK and sameTeam) then
                local char = player.Character
                if char then
                    for _, partName in ipairs(self.config.AIM_TARGET_PARTS) do
                        local part = char:FindFirstChild(partName)
                        if part and part:IsA("BasePart") then
                            local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
                            if onScreen then
                                local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                                if screenDist <= bestScreenDist then
                                    
                                    -- Create fresh params for THIS specific part to prevent filtering leaks
                                    local partParams = RaycastParams.new()
                                    partParams.FilterType, partParams.FilterDescendantsInstances, partParams.RespectCanCollide, partParams.IgnoreWater = Enum.RaycastFilterType.Exclude, { myChar }, not self.config.IGNORE_NO_COLLISION, true

                                    local rayOrigin, rayDir, remaining = camPos, (part.Position - camPos).Unit, self.config.AIM_RANGE
                                    local obstructions, hitTarget = {}, false

                                    for i = 1, self.config.AIM_MAX_PENETRATIONS do
                                        local hit = workspace:Raycast(rayOrigin, rayDir * remaining, partParams)
                                        if not hit then break end
                                        remaining = remaining - hit.Distance
                                        local hitPart = hit.Instance
                                        if hitPart:IsDescendantOf(char) then hitTarget = true; break end
                                        
                                        local model = hitPart:FindFirstAncestorOfClass("Model")
                                        if not (model and model:FindFirstChildOfClass("Humanoid")) then table.insert(obstructions, hitPart) end
                                        
                                        table.insert(partParams.FilterDescendantsInstances, hitPart)
                                        rayOrigin = hit.Position + rayDir * 0.1
                                    end

                                    if hitTarget then
                                        -- Save the target regardless of walls so ESP can show the nametag
                                        bestTarget = { player = player, obstructions = obstructions, dist = screenDist, hitPos = part.Position, partName = partName }
                                        bestScreenDist = screenDist
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if bestTarget then
        -- Broadcast the visual target to the ESP (ignores walls)
        if bus.AimTools then 
            bus.AimTools.TargetPlayer = bestTarget.player
            bus.AimTools.TargetPart = PART_MAP[bestTarget.partName] or string.upper(bestTarget.partName)
            bus.AimTools.TargetPartReal = bestTarget.partName
        end

        -- Only confirm the target (Text + ValidTarget flag) if they pass LOS
        local isValidForTargeting = not self.config.AIM_REQUIRE_LOS or #bestTarget.obstructions == 0
        if isValidForTargeting then
            bus.ViewLines.ValidTarget[bestTarget.player] = true
            if bus.AimTools then bus.AimTools.HasTarget = true end
        end

        -- Draw the X-Ray
        if self.config.AIM_XRAY_ENABLED and #bestTarget.obstructions > 0 then
            local targetChar = bestTarget.player.Character
            local targetPos = bestTarget.hitPos
            local distance = (targetPos - camPos).Magnitude
            
            if distance <= self.config.XRAY_MAX_DISTANCE then
                local boxSize = Vector3.new(self.config.XRAY_THICKNESS, self.config.XRAY_THICKNESS, distance)
                local boxCFrame = CFrame.lookAt(camPos, targetPos) * CFrame.new(0, 0, -distance / 2)
                
                local overlapParams = OverlapParams.new()
                overlapParams.FilterType, overlapParams.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { myChar, targetChar }
                
                for _, part in ipairs(workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams)) do
                    local model = part:FindFirstAncestorOfClass("Model")
                    if not (model and model:FindFirstChildOfClass("Humanoid")) then
                        local isClosest = (part.Position - targetPos).Magnitude < 15
                        local transp = isClosest and self.config.XRAY_TARGET_TRANSPARENCY or self.config.XRAY_PREV_TRANSPARENCY
                        self:_fadeModel(part, transp, true)
                    end
                end
            end
        end
    end
end

function AimTools:update()
    local cam = workspace.CurrentCamera
    if not cam then return end
    self:_resetParts()
    local ok1, err1 = pcall(function() self:_updateNoclip(cam) end)
    local ok2, err2 = pcall(function() self:_updateAim(cam) end)
    if not ok1 then warn("[AimTools] Noclip Error: " .. tostring(err1)) end
    if not ok2 then warn("[AimTools] Aim Error: " .. tostring(err2)) end
end

function AimTools:start()
    if self._running then return end
    self._running = true
    self:_track(RunService.RenderStepped:Connect(function()
        if not self._running then return end
        local cfg = self.config
        if cfg.UPDATE_INTERVAL > 0 then
            local now = os.clock()
            if now - self._lastUpdate < cfg.UPDATE_INTERVAL then return end
            self._lastUpdate = now
        end
        self:update()
    end))
end

function AimTools:stop()
    self._running = false
    for i = #self._connections, 1, -1 do self._connections[i]:Disconnect(); self._connections[i] = nil end
    self._connections = {}
    self:_resetParts()
    for part, data in pairs(self._partCache) do
        if part and part.Parent then part.LocalTransparencyModifier = data.Transparency end
        if data.Wireframe then data.Wireframe:Destroy() end
    end
    self._partCache = setmetatable({}, {__mode = "k"})
    self._activeParts = {}
    
    local bus = self.config._BUS
    if bus and bus.ViewLines then table.clear(bus.ViewLines.ValidTarget) end
    if bus and bus.AimTools then 
        bus.AimTools.HasTarget = false
        bus.AimTools.TargetPlayer = nil
        bus.AimTools.TargetPart = nil
        bus.AimTools.TargetPartReal = nil
    end
end

return AimTools
