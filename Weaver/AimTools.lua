--[[ //AimTools V2.1\\ ]]
-- Noclip (multi-part wall support), Aim Confirmation (Fuzzy), and Aim X-Ray (Wireframe).
-- F1 = stop. F2 = toggle noclip. F3 = toggle Aim Confirmation. F4 = toggle Aim X-Ray.

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local BUS = getgenv().ModuleBus

-- Ensure bus exists
BUS = BUS or {}
BUS.ViewLines = BUS.ViewLines or { ValidTarget = {}, Active = false }
BUS.ViewLines.ValidTarget = BUS.ViewLines.ValidTarget or {}
BUS.AimTools = BUS.AimTools or { HasTarget = false }

--------------------------------------------------------------------------------
-- DEFAULTS
--------------------------------------------------------------------------------
local DEFAULTS = {
    -- Noclip Cam
    NOCLIP_ENABLED        = false,
    NOCLIP_RADIUS         = 2.5,
    NOCLIP_TRANSPARENCY   = 0.6,

    -- Aim Confirmation (Fuzzy Aim)
    AIM_CONFIRMATION_ENABLED = false,
    AIM_RANGE                = 1000,
    AIM_MAX_PENETRATIONS     = 15,
    AIM_CURSOR_RADIUS        = 80,     -- Pixels. "Fuzzy" aim assist radius.
    IGNORE_NO_COLLISION      = true,   -- Skip parts with CanCollide = false during aim raycast

    -- Aim X-Ray
    AIM_XRAY_ENABLED         = false,
    XRAY_MAX_DISTANCE        = 300,
    XRAY_TARGET_TRANSPARENCY = 0.5,    -- The wall right in front of the target
    XRAY_PREV_TRANSPARENCY   = 0.85,   -- Walls further back
    XRAY_THICKNESS           = 4,
    XRAY_WIREFRAME_COLOR     = Color3.fromRGB(255, 255, 255),
    XRAY_WIREFRAME_TRANSP    = 0.5,

    UPDATE_INTERVAL       = 0, -- 0 = smooth every frame
}

--------------------------------------------------------------------------------
-- MODULE
--------------------------------------------------------------------------------
local AimTools = {}
AimTools.__index = AimTools

function AimTools.new(overrides)
    local self = setmetatable({}, AimTools)
    self.config = {}
    for k, v in pairs(DEFAULTS) do self.config[k] = v end
    if overrides then
        for k, v in pairs(overrides) do self.config[k] = v end
    end

    -- Object pooling caches
    self._partCache = setmetatable({}, {__mode = "k"}) -- Weak keys so destroyed parts GC properly
    self._activeParts = {} -- Parts faded *this* frame
    
    self._connections = {}
    self._running = false
    self._lastUpdate = 0

    return self
end

function AimTools:_track(conn)
    self._connections[#self._connections + 1] = conn
    return conn
end

--------------------------------------------------------------------------------
-- PART FADING & WIREFRAMES
--------------------------------------------------------------------------------
function AimTools:_resetParts()
    for _, part in ipairs(self._activeParts) do
        local data = self._partCache[part]
        if data then
            data.activeThisFrame = false
            
            -- Restore original transparency
            if part and part.Parent then
                part.LocalTransparencyModifier = data.Transparency
            end
            
            -- Hide wireframe (don't destroy it!)
            if data.Wireframe then
                data.Wireframe.Parent = nil
                data.Wireframe.Adornee = nil
            end
        end
    end
    table.clear(self._activeParts)
end

function AimTools:_fadePart(part, transparency, showWireframe)
    if not part or not part.Parent or not part:IsA("BasePart") then return end
    
    -- Grab from cache, or create a new cache entry if it's the first time we've seen this part
    local data = self._partCache[part]
    if not data then
        data = {
            Transparency = part.LocalTransparencyModifier,
            Wireframe = nil,
            activeThisFrame = false
        }
        self._partCache[part] = data
    end

    part.LocalTransparencyModifier = transparency
    
    -- Handle wireframe creation/pooling
    if showWireframe then
        if not data.Wireframe then
            data.Wireframe = Instance.new("SelectionBox")
            data.Wireframe.Name = "AimTools_Wireframe"
            data.Wireframe.LineThickness = 0.02
            data.Wireframe.Color3 = self.config.XRAY_WIREFRAME_COLOR
            data.Wireframe.Transparency = self.config.XRAY_WIREFRAME_TRANSP
            data.Wireframe.SurfaceTransparency = 1
        end
        data.Wireframe.Adornee = part
        data.Wireframe.Parent = CoreGui
    end
    
    -- Add to active list if we haven't already this frame
    if not data.activeThisFrame then
        data.activeThisFrame = true
        table.insert(self._activeParts, part)
    end
end

function AimTools:_fadeModel(part, transparency, showWireframe)
    -- Safety check: Do not fade other characters/humanoids
    local model = part:FindFirstAncestorOfClass("Model")
    if model and model:FindFirstChildOfClass("Humanoid") then return end

    if part.Parent and part.Parent:IsA("Model") then
        for _, child in ipairs(part.Parent:GetChildren()) do
            if child:IsA("BasePart") then
                self:_fadePart(child, transparency, showWireframe)
            end
        end
    else
        self:_fadePart(part, transparency, showWireframe)
    end
end

--------------------------------------------------------------------------------
-- NOCLIP
--------------------------------------------------------------------------------
function AimTools:_updateNoclip(cam)
    if not self.config.NOCLIP_ENABLED then return end
    local myChar = LocalPlayer.Character
    if not myChar then return end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    local overlapParams = OverlapParams.new()
    overlapParams.FilterType = Enum.RaycastFilterType.Exclude
    overlapParams.FilterDescendantsInstances = { myChar }

    -- 1. Radius around the camera (for when the camera clips into a corner)
    local camParts = workspace:GetPartBoundsInRadius(
        cam.CFrame.Position, 
        self.config.NOCLIP_RADIUS, 
        overlapParams
    )

    local seen = {}
    for _, p in ipairs(camParts) do seen[p] = true end

    -- 2. Volumetric Box from Camera to Character (catches multiple walls/layers)
    local camPos = cam.CFrame.Position
    local charPos = myRoot.Position
    local distance = (charPos - camPos).Magnitude
    
    if distance > 0.5 then
        -- Create a box that is NOCLIP_RADIUS thick, and as long as the distance
        local boxSize = Vector3.new(self.config.NOCLIP_RADIUS * 2, self.config.NOCLIP_RADIUS * 2, distance)
        -- Center the box halfway between the camera and character
        local boxCFrame = CFrame.lookAt(camPos, charPos) * CFrame.new(0, 0, -distance / 2)
        
        local boxParts = workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams)
        
        -- Add any new parts we found to the list
        for _, p in ipairs(boxParts) do
            if not seen[p] then
                table.insert(camParts, p)
                seen[p] = true
            end
        end
    end

    -- Fade everything we found
    for _, part in ipairs(camParts) do
        self:_fadeModel(part, self.config.NOCLIP_TRANSPARENCY, false)
    end
end

--------------------------------------------------------------------------------
-- AIM CONFIRMATION
--------------------------------------------------------------------------------
function AimTools:_updateAim(cam)
    table.clear(BUS.ViewLines.ValidTarget)
    BUS.AimTools.HasTarget = false

    if not self.config.AIM_CONFIRMATION_ENABLED then return end
    local myChar = LocalPlayer.Character
    if not myChar then return end

    local mousePos = UserInputService:GetMouseLocation()
    local camPos = cam.CFrame.Position

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { myChar }
    params.RespectCanCollide = not self.config.IGNORE_NO_COLLISION
    params.IgnoreWater = true

    local bestTarget = nil
    local bestScreenDist = self.config.AIM_CURSOR_RADIUS

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local head = char and char:FindFirstChild("Head")
            if head then
                local screenPos, onScreen = cam:WorldToViewportPoint(head.Position)
                if onScreen then
                    local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                    if screenDist <= bestScreenDist then
                        local rayOrigin = camPos
                        local rayDir = (head.Position - camPos).Unit
                        local remaining = self.config.AIM_RANGE
                        local obstructions = {}
                        local hitTarget = false

                        for i = 1, self.config.AIM_MAX_PENETRATIONS do
                            local hit = workspace:Raycast(rayOrigin, rayDir * remaining, params)
                            if not hit then break end

                            remaining = remaining - hit.Distance
                            local hitPart = hit.Instance
                            
                            if hitPart:IsDescendantOf(char) then
                                hitTarget = true
                                break
                            end

                            local hitModel = hitPart:FindFirstAncestorOfClass("Model")
                            local isHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid")
                            
                            if not isHumanoid then
                                table.insert(obstructions, hitPart)
                            end
                            
                            table.insert(params.FilterDescendantsInstances, hitPart)
                            rayOrigin = hit.Position + rayDir * 0.1
                        end

                        if hitTarget then
                            bestTarget = { player = player, obstructions = obstructions, dist = screenDist }
                            bestScreenDist = screenDist
                        end
                    end
                end
            end
        end
    end

    if bestTarget then
        BUS.ViewLines.ValidTarget[bestTarget.player] = true
        BUS.AimTools.HasTarget = true

        -- Only apply X-Ray if the target is within the maximum distance
        if self.config.AIM_XRAY_ENABLED and #bestTarget.obstructions > 0 then
            local targetChar = bestTarget.player.Character
            local targetPos = targetChar.Head.Position
            local distance = (targetPos - camPos).Magnitude
            
            if distance <= self.config.XRAY_MAX_DISTANCE then
                -- Create a "Fat Ray" (a box) from camera to target to catch all complex walls
                local boxSize = Vector3.new(self.config.XRAY_THICKNESS, self.config.XRAY_THICKNESS, distance)
                local boxCFrame = CFrame.lookAt(camPos, targetPos) * CFrame.new(0, 0, -distance / 2)
                
                local overlapParams = OverlapParams.new()
                overlapParams.FilterType = Enum.RaycastFilterType.Exclude
                overlapParams.FilterDescendantsInstances = { myChar, targetChar }
                
                local partsInBox = workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams)
                
                for _, part in ipairs(partsInBox) do
                    local model = part:FindFirstAncestorOfClass("Model")
                    if not (model and model:FindFirstChildOfClass("Humanoid")) then
                        local distToTarget = (part.Position - targetPos).Magnitude
                        local isClosest = distToTarget < 15 
                        local transp = isClosest and self.config.XRAY_TARGET_TRANSPARENCY or self.config.XRAY_PREV_TRANSPARENCY
                        
                        self:_fadeModel(part, transp, true)
                    end
                end
            end
        end
    end
end

--------------------------------------------------------------------------------
-- UPDATE
--------------------------------------------------------------------------------
function AimTools:update()
    local cam = workspace.CurrentCamera
    if not cam then return end

    self:_resetParts()
    
    local ok1, err1 = pcall(function() self:_updateNoclip(cam) end)
    local ok2, err2 = pcall(function() self:_updateAim(cam) end)
    
    if not ok1 then warn("[AimTools] Noclip Error: " .. tostring(err1)) end
    if not ok2 then warn("[AimTools] Aim Error: " .. tostring(err2)) end
end

--------------------------------------------------------------------------------
-- LIFECYCLE
--------------------------------------------------------------------------------
function AimTools:start()
    if self._running then return end
    self._running = true
    self:_track(RunService.RenderStepped:Connect(function()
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
    if not self._running then return end
    self._running = false

    for i = #self._connections, 1, -1 do
        local c = self._connections[i]
        self._connections[i] = nil
        if typeof(c) == "RBXScriptConnection" then c:Disconnect() end
    end
    self._connections = {}
    
    -- Restore all active parts
    self:_resetParts()
    
    -- Destroy all pooled wireframes and restore remaining parts in the cache
    for part, data in pairs(self._partCache) do
        if part and part.Parent then
            part.LocalTransparencyModifier = data.Transparency
        end
        if data.Wireframe then
            data.Wireframe:Destroy()
        end
    end
    self._partCache = setmetatable({}, {__mode = "k"})
    self._activeParts = {}
    
    table.clear(BUS.ViewLines.ValidTarget)
    BUS.AimTools.HasTarget = false
end

--------------------------------------------------------------------------------
-- BOOT
--------------------------------------------------------------------------------
print("[AimTools] V2.1 Loaded (Aim Confirmation + Aim X-Ray)")
print("[AimTools] F1 = stop | F2 = Noclip | F3 = Aim Confirmation | F4 = Aim X-Ray")

local aimtools = AimTools.new()
aimtools:start()

local inputConn
inputConn = UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.F1 then
        aimtools:stop()
        inputConn:Disconnect()
        print("[AimTools] stopped.")
    elseif input.KeyCode == Enum.KeyCode.F2 then
        aimtools.config.NOCLIP_ENABLED = not aimtools.config.NOCLIP_ENABLED
        print("[AimTools] Noclip: " .. tostring(aimtools.config.NOCLIP_ENABLED))
    elseif input.KeyCode == Enum.KeyCode.F3 then
        aimtools.config.AIM_CONFIRMATION_ENABLED = not aimtools.config.AIM_CONFIRMATION_ENABLED
        print("[AimTools] Aim Confirmation: " .. tostring(aimtools.config.AIM_CONFIRMATION_ENABLED))
    elseif input.KeyCode == Enum.KeyCode.F4 then
        aimtools.config.AIM_XRAY_ENABLED = not aimtools.config.AIM_XRAY_ENABLED
        print("[AimTools] Aim X-Ray: " .. tostring(aimtools.config.AIM_XRAY_ENABLED))
    end
end)
