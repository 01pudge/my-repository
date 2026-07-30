-- === Sniper Duels | ESP + Aimlock + Noclip + Speed v11 ===
-- Mobile: draggable + pinch-resizable buttons
-- Rayfield Gen2 | Real executor required

local Rayfield         = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera           = workspace.CurrentCamera
local LocalPlayer      = Players.LocalPlayer

-- ─── Platform ────────────────────────────────────────────────
local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ─── Config ──────────────────────────────────────────────────
local Config = {
    ESP = {
        enabled     = true,
        showBox     = true,
        showName    = true,
        showTracer  = false,
        showHealth  = true,
        boxColor    = Color3.fromRGB(255, 50, 50),
        nameColor   = Color3.fromRGB(255, 255, 255),
        tracerColor = Color3.fromRGB(255, 200, 0),
    },
    Aimlock = {
        enabled   = false,
        fovRadius = 120,
        smoothing = 0.18,
        hitpart   = "Head",
    },
    Noclip = { enabled = false },
    Speed  = { enabled = true, boostedSpeed = 60 },
}

-- ─── FOV Circle ──────────────────────────────────────────────
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness    = 1.5
fovCircle.Color        = Color3.fromRGB(255, 255, 255)
fovCircle.Transparency = 0.85
fovCircle.NumSides     = 64
fovCircle.Filled       = false
fovCircle.Visible      = false

-- ─── Part list + cube corners ────────────────────────────────
local PARTS = {
    "Head","UpperTorso","LowerTorso","HumanoidRootPart",
    "LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm",
    "LeftHand","RightHand","LeftUpperLeg","RightUpperLeg",
    "LeftLowerLeg","RightLowerLeg","LeftFoot","RightFoot",
    "Torso","Left Arm","Right Arm","Left Leg","Right Leg",
}
local CUBE = {
    Vector3.new( 1, 1, 1), Vector3.new(-1, 1, 1),
    Vector3.new( 1,-1, 1), Vector3.new(-1,-1, 1),
    Vector3.new( 1, 1,-1), Vector3.new(-1, 1,-1),
    Vector3.new( 1,-1,-1), Vector3.new(-1,-1,-1),
}

-- ─── Caches ──────────────────────────────────────────────────
local BoundsCache = {}
local HealthCache = {}

local function ComputeBounds(char)
    local minX, minY =  1e9,  1e9
    local maxX, maxY = -1e9, -1e9
    local any = false
    for _, name in ipairs(PARTS) do
        local part = char:FindFirstChild(name)
        if not part or not part:IsA("BasePart") then continue end
        local cf = part.CFrame
        local hx = part.Size.X * 0.5
        local hy = part.Size.Y * 0.5
        local hz = part.Size.Z * 0.5
        for _, c in ipairs(CUBE) do
            local sp = Camera:WorldToViewportPoint(cf * Vector3.new(hx*c.X, hy*c.Y, hz*c.Z))
            if sp.Z > 0 then
                any = true
                if sp.X < minX then minX = sp.X end
                if sp.Y < minY then minY = sp.Y end
                if sp.X > maxX then maxX = sp.X end
                if sp.Y > maxY then maxY = sp.Y end
            end
        end
    end
    if not any then return nil end
    return {
        tl = Vector2.new(minX, minY), br = Vector2.new(maxX, maxY),
        w  = maxX - minX,             h  = maxY - minY,
        cx = (minX + maxX) * 0.5,    cy = (minY + maxY) * 0.5,
    }
end

RunService.Heartbeat:Connect(function()
    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local char = player.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum or hum.Health <= 0 then
            BoundsCache[player] = nil; HealthCache[player] = nil; continue
        end
        BoundsCache[player] = ComputeBounds(char)
        HealthCache[player] = { hp = hum.Health, max = hum.MaxHealth }
    end
end)

-- ─── ESP drawings ────────────────────────────────────────────
local ESPObjects = {}

local function CreateESP(player)
    if player == LocalPlayer or ESPObjects[player] then return end
    local d = {}; d.box = {}
    for i = 1, 4 do
        local l = Drawing.new("Line")
        l.Thickness = 1.5; l.Transparency = 1; l.Visible = false
        d.box[i] = l
    end
    d.name = Drawing.new("Text")
    d.name.Size = 13; d.name.Center = true; d.name.Outline = true; d.name.Visible = false
    d.hpBG = Drawing.new("Square")
    d.hpBG.Filled = true; d.hpBG.Color = Color3.fromRGB(0,0,0)
    d.hpBG.Transparency = 0.5; d.hpBG.Visible = false
    d.hpFill = Drawing.new("Square")
    d.hpFill.Filled = true; d.hpFill.Transparency = 1; d.hpFill.Visible = false
    d.tracer = Drawing.new("Line")
    d.tracer.Thickness = 1; d.tracer.Transparency = 0.8; d.tracer.Visible = false
    ESPObjects[player] = d
end

local function RemoveESP(player)
    local d = ESPObjects[player]; if not d then return end
    for _, l in ipairs(d.box) do l:Remove() end
    d.name:Remove(); d.hpBG:Remove(); d.hpFill:Remove(); d.tracer:Remove()
    ESPObjects[player] = nil; BoundsCache[player] = nil; HealthCache[player] = nil
end

local function HideAll(d)
    for _, l in ipairs(d.box) do l.Visible = false end
    d.name.Visible = false; d.hpBG.Visible = false
    d.hpFill.Visible = false; d.tracer.Visible = false
end

-- ─── Noclip ──────────────────────────────────────────────────
local noclipConn = nil
local function EnableNoclip()
    noclipConn = RunService.Stepped:Connect(function()
        local char = LocalPlayer.Character; if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end)
end
local function DisableNoclip()
    if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
    local char = LocalPlayer.Character
    if char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true end
        end
    end
end

-- ─── Speed ───────────────────────────────────────────────────
local defaultSpeed, speedActive, speedHeld, speedKeyWasDown = nil, false, false, false
local function GetHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end
local function ApplySpeed()
    local hum = GetHumanoid(); if not hum then return end
    if not speedActive then defaultSpeed = hum.WalkSpeed; speedActive = true end
    hum.WalkSpeed = Config.Speed.boostedSpeed
end
local function RestoreSpeed()
    if not speedActive then return end
    speedActive = false
    local hum = GetHumanoid()
    if hum and defaultSpeed then hum.WalkSpeed = defaultSpeed end
    defaultSpeed = nil
end

RunService.RenderStepped:Connect(function()
    if Config.Speed.enabled then
        local held = UserInputService:IsKeyDown(Enum.KeyCode.E) or speedHeld
        if held and not speedKeyWasDown then ApplySpeed()
        elseif not held and speedKeyWasDown then RestoreSpeed() end
        speedKeyWasDown = held
    elseif speedActive then
        RestoreSpeed(); speedKeyWasDown = false
    end
end)

-- ─── Aimlock held state ───────────────────────────────────────
local aimlockHeld = false

-- ─── Respawn ─────────────────────────────────────────────────
LocalPlayer.CharacterAdded:Connect(function()
    speedActive = false; defaultSpeed = nil
    speedKeyWasDown = false; speedHeld = false
    if Config.Noclip.enabled then
        if noclipConn then noclipConn:Disconnect() end
        EnableNoclip()
    end
end)

-- ─── PC keybinds ─────────────────────────────────────────────
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.V then
        Config.Noclip.enabled = not Config.Noclip.enabled
        if Config.Noclip.enabled then EnableNoclip() else DisableNoclip() end
    end
end)

-- ─── Mobile buttons ──────────────────────────────────────────
-- Each button is independently draggable (1-finger drag on the button)
-- and pinch-resizable (2-finger pinch anywhere — scales the button
-- that was most recently touched).
-- Position and size are stored in absolute pixels so they survive
-- viewport changes — clamped to screen bounds on every drag tick.

if IsMobile then
    local gui = Instance.new("ScreenGui")
    gui.Name           = "PudgeButtons"
    gui.ResetOnSpawn   = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder   = 999
    pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    local screenSize = Camera.ViewportSize

    Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        screenSize = Camera.ViewportSize
    end)

    -- Default button size in pixels
    local DEFAULT_W = math.floor(screenSize.X * 0.13)
    local DEFAULT_H = math.floor(screenSize.Y * 0.09)
    local MIN_SIZE  = 40
    local MAX_SIZE  = 300

    -- Button definitions: label, color, default position (right side stack)
    local btnDefs = {
        { id="esp",  label="ESP", color=Color3.fromRGB(50,120,255),  x=screenSize.X - DEFAULT_W - 8, y=screenSize.Y*0.32 },
        { id="aim",  label="AIM", color=Color3.fromRGB(255,80,80),   x=screenSize.X - DEFAULT_W - 8, y=screenSize.Y*0.42 },
        { id="spd",  label="SPD", color=Color3.fromRGB(80,200,80),   x=screenSize.X - DEFAULT_W - 8, y=screenSize.Y*0.52 },
        { id="nc",   label="NC",  color=Color3.fromRGB(180,80,255),  x=screenSize.X - DEFAULT_W - 8, y=screenSize.Y*0.62 },
    }

    -- Holds per-button state
    local btnState = {}

    local function MakeDraggableButton(def)
        local state = {
            x = def.x, y = def.y,
            w = DEFAULT_W, h = DEFAULT_H,
            held    = false,   -- for hold-type buttons (AIM/SPD)
            toggled = false,   -- for toggle-type buttons (ESP/NC)
            dragging      = false,
            dragTouchId   = nil,
            dragOffsetX   = 0,
            dragOffsetY   = 0,
            pinching      = false,
            pinchTouchIds = {},
            pinchStartDist = 0,
            pinchStartW    = DEFAULT_W,
            pinchStartH    = DEFAULT_H,
        }

        local frame = Instance.new("Frame")
        frame.BackgroundColor3 = def.color
        frame.BackgroundTransparency = 0.3
        frame.BorderSizePixel = 0
        frame.ZIndex = 10
        frame.Position = UDim2.fromOffset(state.x, state.y)
        frame.Size     = UDim2.fromOffset(state.w, state.h)
        frame.Parent   = gui
        frame.Active   = true  -- receives touch input

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0.18, 0)
        corner.Parent = frame

        local label = Instance.new("TextLabel")
        label.Size              = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.TextColor3        = Color3.fromRGB(255,255,255)
        label.TextScaled        = true
        label.Font              = Enum.Font.GothamBold
        label.Text              = def.label
        label.ZIndex            = 11
        label.Parent            = frame

        -- Resize handle: small square bottom-right corner
        local handle = Instance.new("Frame")
        handle.Size              = UDim2.fromOffset(18, 18)
        handle.Position          = UDim2.new(1, -18, 1, -18)
        handle.BackgroundColor3  = Color3.fromRGB(255,255,255)
        handle.BackgroundTransparency = 0.5
        handle.BorderSizePixel   = 0
        handle.ZIndex            = 12
        handle.Parent            = frame
        handle.Active            = true

        local handleCorner = Instance.new("UICorner")
        handleCorner.CornerRadius = UDim.new(0.3, 0)
        handleCorner.Parent = handle

        -- ── Drag logic (1 finger on button body) ────────────
        -- We track touch IDs so drag and pinch don't interfere
        local function clampPos(x, y)
            x = math.clamp(x, 0, screenSize.X - state.w)
            y = math.clamp(y, 0, screenSize.Y - state.h)
            return x, y
        end

        local function applyPos()
            frame.Position = UDim2.fromOffset(state.x, state.y)
        end

        local function applySize()
            state.w = math.clamp(state.w, MIN_SIZE, MAX_SIZE)
            state.h = math.clamp(state.h, MIN_SIZE, MAX_SIZE)
            frame.Size = UDim2.fromOffset(state.w, state.h)
            handle.Size = UDim2.fromOffset(
                math.clamp(18, 10, state.w * 0.25),
                math.clamp(18, 10, state.h * 0.25)
            )
            handle.Position = UDim2.new(1, -handle.Size.X.Offset, 1, -handle.Size.Y.Offset)
        end

        -- Body touch: drag OR tap-to-toggle/hold
        frame.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Touch then return end

            -- If a second finger lands while already dragging → start pinch
            if state.dragging and #state.pinchTouchIds == 0 then
                -- Convert existing drag touch + this new touch into pinch
                state.pinching = true
                state.pinchTouchIds = { state.dragTouchId, input }
                state.dragging = false
                state.dragTouchId = nil

                local p1 = state.pinchTouchIds[1].Position
                local p2 = state.pinchTouchIds[2].Position
                state.pinchStartDist = (Vector2.new(p1.X,p1.Y) - Vector2.new(p2.X,p2.Y)).Magnitude
                state.pinchStartW    = state.w
                state.pinchStartH    = state.h
                return
            end

            -- Single finger: start drag
            if not state.dragging and not state.pinching then
                state.dragging    = true
                state.dragTouchId = input
                state.dragOffsetX = input.Position.X - state.x
                state.dragOffsetY = input.Position.Y - state.y
            end

            -- Hold-type activation (AIM/SPD)
            if def.id == "aim" then
                aimlockHeld = true
                frame.BackgroundTransparency = 0.05
            elseif def.id == "spd" then
                speedHeld = true
                frame.BackgroundTransparency = 0.05
            end
        end)

        frame.InputChanged:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Touch then return end

            if state.dragging and input == state.dragTouchId then
                local nx, ny = clampPos(
                    input.Position.X - state.dragOffsetX,
                    input.Position.Y - state.dragOffsetY
                )
                state.x, state.y = nx, ny
                applyPos()
            end

            if state.pinching then
                local t1, t2 = state.pinchTouchIds[1], state.pinchTouchIds[2]
                if input == t1 or input == t2 then
                    local p1 = t1.Position
                    local p2 = t2.Position
                    local dist = (Vector2.new(p1.X,p1.Y) - Vector2.new(p2.X,p2.Y)).Magnitude
                    local scale = dist / math.max(state.pinchStartDist, 1)
                    state.w = state.pinchStartW * scale
                    state.h = state.pinchStartH * scale
                    applySize()
                end
            end
        end)

        frame.InputEnded:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Touch then return end

            if state.dragging and input == state.dragTouchId then
                state.dragging    = false
                state.dragTouchId = nil
            end

            if state.pinching then
                for i, t in ipairs(state.pinchTouchIds) do
                    if t == input then
                        table.remove(state.pinchTouchIds, i)
                        break
                    end
                end
                if #state.pinchTouchIds == 0 then
                    state.pinching = false
                end
            end

            -- Toggle-type (ESP/NC) — fire on release (tap)
            if def.id == "esp" then
                Config.ESP.enabled = not Config.ESP.enabled
                state.toggled = Config.ESP.enabled
                frame.BackgroundTransparency = state.toggled and 0.05 or 0.4
                label.Text = state.toggled and "ESP\nON" or "ESP"
            elseif def.id == "nc" then
                Config.Noclip.enabled = not Config.Noclip.enabled
                state.toggled = Config.Noclip.enabled
                if state.toggled then EnableNoclip() else DisableNoclip() end
                frame.BackgroundTransparency = state.toggled and 0.05 or 0.4
                label.Text = state.toggled and "NC\nON" or "NC"
            end

            -- Release hold-type
            if def.id == "aim" then
                aimlockHeld = false
                frame.BackgroundTransparency = 0.3
            elseif def.id == "spd" then
                speedHeld = false
                frame.BackgroundTransparency = 0.3
            end
        end)

        -- ── Resize handle: 1-finger drag to resize ───────────
        local resizeDragId = nil
        local resizeStartX, resizeStartY = 0, 0
        local resizeStartW, resizeStartH = 0, 0

        handle.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Touch then return end
            if resizeDragId then return end
            resizeDragId   = input
            resizeStartX   = input.Position.X
            resizeStartY   = input.Position.Y
            resizeStartW   = state.w
            resizeStartH   = state.h
        end)

        handle.InputChanged:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Touch then return end
            if input ~= resizeDragId then return end
            local dx = input.Position.X - resizeStartX
            local dy = input.Position.Y - resizeStartY
            -- Use the larger delta axis to drive both dimensions uniformly
            local delta = (math.abs(dx) > math.abs(dy)) and dx or dy
            state.w = resizeStartW + delta
            state.h = resizeStartH + delta
            applySize()
        end)

        handle.InputEnded:Connect(function(input)
            if input == resizeDragId then resizeDragId = nil end
        end)

        btnState[def.id] = state
        return frame
    end

    for _, def in ipairs(btnDefs) do
        MakeDraggableButton(def)
    end
end

-- ─── Viewport + RenderStepped ────────────────────────────────
local VP = Camera.ViewportSize
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    VP = Camera.ViewportSize
end)

RunService.RenderStepped:Connect(function()
    for player, d in pairs(ESPObjects) do
        if not Config.ESP.enabled then
            HideAll(d)
        else
            local b  = BoundsCache[player]
            local hp = HealthCache[player]
            if not b or not hp then HideAll(d)
            else
                if Config.ESP.showBox then
                    local segs = {
                        {Vector2.new(b.tl.X,b.tl.Y), Vector2.new(b.br.X,b.tl.Y)},
                        {Vector2.new(b.br.X,b.tl.Y), Vector2.new(b.br.X,b.br.Y)},
                        {Vector2.new(b.br.X,b.br.Y), Vector2.new(b.tl.X,b.br.Y)},
                        {Vector2.new(b.tl.X,b.br.Y), Vector2.new(b.tl.X,b.tl.Y)},
                    }
                    for i, seg in ipairs(segs) do
                        d.box[i].From    = seg[1]
                        d.box[i].To      = seg[2]
                        d.box[i].Color   = Config.ESP.boxColor
                        d.box[i].Visible = true
                    end
                else for _, l in ipairs(d.box) do l.Visible = false end end

                if Config.ESP.showName then
                    d.name.Position = Vector2.new(b.cx, b.tl.Y - 16)
                    d.name.Text     = player.DisplayName
                    d.name.Color    = Config.ESP.nameColor
                    d.name.Visible  = true
                else d.name.Visible = false end

                if Config.ESP.showHealth then
                    local pct   = math.clamp(hp.hp / hp.max, 0, 1)
                    local barW  = 4
                    local barX  = b.tl.X - barW - 3
                    local hpCol = Color3.fromRGB(math.floor(255*(1-pct)), math.floor(255*pct), 0)
                    d.hpBG.Position   = Vector2.new(barX, b.tl.Y)
                    d.hpBG.Size       = Vector2.new(barW, b.h)
                    d.hpBG.Visible    = true
                    d.hpFill.Position = Vector2.new(barX, b.tl.Y + b.h*(1-pct))
                    d.hpFill.Size     = Vector2.new(barW, b.h*pct)
                    d.hpFill.Color    = hpCol
                    d.hpFill.Visible  = true
                else d.hpBG.Visible = false; d.hpFill.Visible = false end

                if Config.ESP.showTracer then
                    d.tracer.From    = Vector2.new(VP.X/2, VP.Y)
                    d.tracer.To      = Vector2.new(b.cx, b.cy)
                    d.tracer.Color   = Config.ESP.tracerColor
                    d.tracer.Visible = true
                else d.tracer.Visible = false end
            end
        end
    end

    fovCircle.Position = Vector2.new(VP.X/2, VP.Y/2)
    fovCircle.Radius   = Config.Aimlock.fovRadius
    fovCircle.Visible  = Config.Aimlock.enabled

    local aimlockDown = UserInputService:IsKeyDown(Enum.KeyCode.T) or aimlockHeld
    if Config.Aimlock.enabled and aimlockDown then
        local center    = Vector2.new(VP.X/2, VP.Y/2)
        local best, bestDist = nil, math.huge
        for player, b in pairs(BoundsCache) do
            if not b then continue end
            local dist = (Vector2.new(b.cx, b.cy) - center).Magnitude
            if dist < Config.Aimlock.fovRadius and dist < bestDist then
                bestDist = dist; best = player
            end
        end
        if best then
            local char = best.Character
            local part = char and char:FindFirstChild(Config.Aimlock.hitpart)
            if part then
                local sp, on = Camera:WorldToViewportPoint(part.Position)
                if on then
                    local delta = Vector2.new(sp.X, sp.Y) - center
                    mousemoverel(delta.X * Config.Aimlock.smoothing, delta.Y * Config.Aimlock.smoothing)
                end
            end
        end
    end
end)

-- ─── Player lifecycle ─────────────────────────────────────────
local function HookPlayer(player)
    if player == LocalPlayer then return end
    player.CharacterAdded:Connect(function()
        task.wait(0.5); RemoveESP(player); CreateESP(player)
    end)
    if player.Character then CreateESP(player) end
end
Players.PlayerAdded:Connect(HookPlayer)
Players.PlayerRemoving:Connect(RemoveESP)
for _, p in ipairs(Players:GetPlayers()) do HookPlayer(p) end

-- ─── Rayfield Gen2 UI ─────────────────────────────────────────
local window = Rayfield:CreateWindow({
    name = "Sniper Duels", subtitle = "made by PUDGE",
    configuration = { autoSave=true, autoLoad=true, fileName="SniperDuels_Pudge" },
})

local espTab = window:CreateTab({ name="ESP", icon=0 })
espTab:CreateToggle({ name="Enable ESP",      value=Config.ESP.enabled,    flag="esp_on",    callback=function(v) Config.ESP.enabled=v end })
espTab:CreateToggle({ name="Show Box",        value=Config.ESP.showBox,    flag="esp_box",   callback=function(v) Config.ESP.showBox=v end })
espTab:CreateToggle({ name="Show Name",       value=Config.ESP.showName,   flag="esp_name",  callback=function(v) Config.ESP.showName=v end })
espTab:CreateToggle({ name="Show Tracer",     value=Config.ESP.showTracer, flag="esp_tracer",callback=function(v) Config.ESP.showTracer=v end })
espTab:CreateToggle({ name="Show Health Bar", value=Config.ESP.showHealth, flag="esp_hp",    callback=function(v) Config.ESP.showHealth=v end })
espTab:CreateColorPicker({ name="Box Color",    color=Config.ESP.boxColor,    flag="esp_boxcol",    callback=function(c) Config.ESP.boxColor=c end })
espTab:CreateColorPicker({ name="Name Color",   color=Config.ESP.nameColor,   flag="esp_namecol",   callback=function(c) Config.ESP.nameColor=c end })
espTab:CreateColorPicker({ name="Tracer Color", color=Config.ESP.tracerColor, flag="esp_tracercol", callback=function(c) Config.ESP.tracerColor=c end })

local aimTab = window:CreateTab({ name="Aimlock", icon=0 })
aimTab:CreateToggle({ name="Enable Aimlock", value=Config.Aimlock.enabled, flag="aim_on",
    callback=function(v) Config.Aimlock.enabled=v; fovCircle.Visible=v end })
aimTab:CreateSlider({ name="FOV Radius", range={30,600}, increment=5, value=Config.Aimlock.fovRadius, suffix="px", flag="aim_fov",
    callback=function(v) Config.Aimlock.fovRadius=v end })
aimTab:CreateSlider({ name="Smoothing", range={1,100}, increment=1, value=math.floor(Config.Aimlock.smoothing*100), suffix="%", flag="aim_smooth",
    description="Lower = smoother. Higher = snappier.", callback=function(v) Config.Aimlock.smoothing=v/100 end })
aimTab:CreateToggle({ name="Target Head (off = body)", value=true, flag="aim_head",
    callback=function(v) Config.Aimlock.hitpart=v and "Head" or "HumanoidRootPart" end })

local miscTab = window:CreateTab({ name="Misc", icon=0 })
miscTab:CreateToggle({ name="Noclip  [V / NC btn]", value=Config.Noclip.enabled, flag="nc_on",
    callback=function(v) Config.Noclip.enabled=v; if v then EnableNoclip() else DisableNoclip() end end })
miscTab:CreateToggle({ name="Speed Hold  [E / SPD btn]", value=Config.Speed.enabled, flag="spd_on",
    callback=function(v) Config.Speed.enabled=v; if not v then RestoreSpeed() end end })
miscTab:CreateSlider({ name="Boost Speed", range={16,250}, increment=2, value=Config.Speed.boostedSpeed, suffix=" ws", flag="spd_val",
    description="WalkSpeed while holding E or SPD button.",
    callback=function(v)
        Config.Speed.boostedSpeed=v
        if speedActive then local hum=GetHumanoid(); if hum then hum.WalkSpeed=v end end
    end })

task.wait(1)
window:Notify({
    title   = "Sniper Duels",
    content = IsMobile
        and "made by PUDGE  |  Drag buttons to move  |  Pinch or pull handle to resize"
        or  "made by PUDGE  |  T=Aim  E=Speed  V=Noclip",
    duration = 6,
})
