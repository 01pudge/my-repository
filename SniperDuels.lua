-- === Sniper Duels | ESP + Aimlock + Noclip + Speed v9 ===
-- Rayfield Gen2 | Real executor required

local Rayfield         = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera           = workspace.CurrentCamera
local LocalPlayer      = Players.LocalPlayer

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
    Noclip = {
        enabled = false,
        key     = Enum.KeyCode.V,
    },
    Speed = {
        enabled      = true,
        key          = Enum.KeyCode.E,
        boostedSpeed = 60,   -- walkspeed while holding E
        -- default walkspeed is read from humanoid at runtime, not hardcoded
    },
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
        tl = Vector2.new(minX, minY),
        br = Vector2.new(maxX, maxY),
        w  = maxX - minX,
        h  = maxY - minY,
        cx = (minX + maxX) * 0.5,
        cy = (minY + maxY) * 0.5,
    }
end

-- ─── Heartbeat: bounds + health ──────────────────────────────
RunService.Heartbeat:Connect(function()
    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end

        local char = player.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")

        if not char or not hum or hum.Health <= 0 then
            BoundsCache[player] = nil
            HealthCache[player] = nil
            continue
        end

        BoundsCache[player] = ComputeBounds(char)
        HealthCache[player] = { hp = hum.Health, max = hum.MaxHealth }
    end
end)

-- ─── ESP drawings ────────────────────────────────────────────
local ESPObjects = {}

local function CreateESP(player)
    if player == LocalPlayer or ESPObjects[player] then return end

    local d = {}
    d.box = {}
    for i = 1, 4 do
        local l = Drawing.new("Line")
        l.Thickness    = 1.5
        l.Transparency = 1
        l.Visible      = false
        d.box[i] = l
    end

    d.name = Drawing.new("Text")
    d.name.Size    = 13
    d.name.Center  = true
    d.name.Outline = true
    d.name.Visible = false

    d.hpBG = Drawing.new("Square")
    d.hpBG.Filled       = true
    d.hpBG.Color        = Color3.fromRGB(0, 0, 0)
    d.hpBG.Transparency = 0.5
    d.hpBG.Visible      = false

    d.hpFill = Drawing.new("Square")
    d.hpFill.Filled       = true
    d.hpFill.Transparency = 1
    d.hpFill.Visible      = false

    d.tracer = Drawing.new("Line")
    d.tracer.Thickness    = 1
    d.tracer.Transparency = 0.8
    d.tracer.Visible      = false

    ESPObjects[player] = d
end

local function RemoveESP(player)
    local d = ESPObjects[player]
    if not d then return end
    for _, l in ipairs(d.box) do l:Remove() end
    d.name:Remove(); d.hpBG:Remove(); d.hpFill:Remove(); d.tracer:Remove()
    ESPObjects[player]  = nil
    BoundsCache[player] = nil
    HealthCache[player] = nil
end

local function HideAll(d)
    for _, l in ipairs(d.box) do l.Visible = false end
    d.name.Visible   = false
    d.hpBG.Visible   = false
    d.hpFill.Visible = false
    d.tracer.Visible = false
end

-- ─── Noclip ──────────────────────────────────────────────────
local noclipConn = nil

local function EnableNoclip()
    noclipConn = RunService.Stepped:Connect(function()
        local char = LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                part.CanCollide = false
            end
        end
    end)
end

local function DisableNoclip()
    if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
    local char = LocalPlayer.Character
    if char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = true end
        end
    end
end

-- ─── Speed hold ──────────────────────────────────────────────
-- Reads the humanoid's current WalkSpeed as the "default" the
-- moment E is pressed — so it always restores to whatever the
-- game set, not a hardcoded number that breaks after respawn
-- or if the game changes speed mid-match.
local defaultSpeed  = nil
local speedActive   = false

local function GetHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function ApplySpeed()
    local hum = GetHumanoid()
    if not hum then return end
    if not speedActive then
        defaultSpeed = hum.WalkSpeed   -- snapshot current speed
        speedActive  = true
    end
    hum.WalkSpeed = Config.Speed.boostedSpeed
end

local function RestoreSpeed()
    if not speedActive then return end
    speedActive = false
    local hum = GetHumanoid()
    if hum and defaultSpeed then
        hum.WalkSpeed = defaultSpeed
    end
    defaultSpeed = nil
end

-- Held-key check runs in RenderStepped — no InputBegan/Ended
-- needed, held state is polled directly so it survives focus loss
-- and works cleanly alongside the aimlock T-hold pattern.
local speedKeyWasDown = false

RunService.RenderStepped:Connect(function()
    if Config.Speed.enabled then
        local down = UserInputService:IsKeyDown(Config.Speed.key)
        if down and not speedKeyWasDown then
            ApplySpeed()
        elseif not down and speedKeyWasDown then
            RestoreSpeed()
        end
        speedKeyWasDown = down
    elseif speedActive then
        RestoreSpeed()
        speedKeyWasDown = false
    end
end)

-- Restore on respawn so speed doesn't ghost-persist after death
LocalPlayer.CharacterAdded:Connect(function()
    speedActive      = false
    defaultSpeed     = nil
    speedKeyWasDown  = false

    if Config.Noclip.enabled then
        if noclipConn then noclipConn:Disconnect() end
        EnableNoclip()
    end
end)

-- ─── Keybind: noclip ─────────────────────────────────────────
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Config.Noclip.key then
        Config.Noclip.enabled = not Config.Noclip.enabled
        if Config.Noclip.enabled then EnableNoclip() else DisableNoclip() end
    end
end)

-- ─── Viewport cache ──────────────────────────────────────────
local VP = Camera.ViewportSize
Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    VP = Camera.ViewportSize
end)

-- ─── RenderStepped: ESP + aimlock ────────────────────────────
RunService.RenderStepped:Connect(function()
    for player, d in pairs(ESPObjects) do
        if not Config.ESP.enabled then
            HideAll(d)
        else
            local b  = BoundsCache[player]
            local hp = HealthCache[player]

            if not b or not hp then
                HideAll(d)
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
                else
                    for _, l in ipairs(d.box) do l.Visible = false end
                end

                if Config.ESP.showName then
                    d.name.Position = Vector2.new(b.cx, b.tl.Y - 16)
                    d.name.Text     = player.DisplayName
                    d.name.Color    = Config.ESP.nameColor
                    d.name.Visible  = true
                else
                    d.name.Visible = false
                end

                if Config.ESP.showHealth then
                    local pct   = math.clamp(hp.hp / hp.max, 0, 1)
                    local barW  = 4
                    local barX  = b.tl.X - barW - 3
                    local hpCol = Color3.fromRGB(
                        math.floor(255*(1-pct)),
                        math.floor(255*pct), 0
                    )
                    d.hpBG.Position   = Vector2.new(barX, b.tl.Y)
                    d.hpBG.Size       = Vector2.new(barW, b.h)
                    d.hpBG.Visible    = true
                    d.hpFill.Position = Vector2.new(barX, b.tl.Y + b.h*(1-pct))
                    d.hpFill.Size     = Vector2.new(barW, b.h*pct)
                    d.hpFill.Color    = hpCol
                    d.hpFill.Visible  = true
                else
                    d.hpBG.Visible   = false
                    d.hpFill.Visible = false
                end

                if Config.ESP.showTracer then
                    d.tracer.From    = Vector2.new(VP.X/2, VP.Y)
                    d.tracer.To      = Vector2.new(b.cx, b.cy)
                    d.tracer.Color   = Config.ESP.tracerColor
                    d.tracer.Visible = true
                else
                    d.tracer.Visible = false
                end
            end
        end
    end

    fovCircle.Position = Vector2.new(VP.X/2, VP.Y/2)
    fovCircle.Radius   = Config.Aimlock.fovRadius
    fovCircle.Visible  = Config.Aimlock.enabled

    if Config.Aimlock.enabled and UserInputService:IsKeyDown(Enum.KeyCode.T) then
        local center    = Vector2.new(VP.X/2, VP.Y/2)
        local best, bestDist = nil, math.huge

        for player, b in pairs(BoundsCache) do
            if not b then continue end
            local dist = (Vector2.new(b.cx, b.cy) - center).Magnitude
            if dist < Config.Aimlock.fovRadius and dist < bestDist then
                bestDist = dist
                best     = player
            end
        end

        if best then
            local char = best.Character
            local part = char and char:FindFirstChild(Config.Aimlock.hitpart)
            if part then
                local sp, on = Camera:WorldToViewportPoint(part.Position)
                if on then
                    local delta = Vector2.new(sp.X, sp.Y) - center
                    mousemoverel(
                        delta.X * Config.Aimlock.smoothing,
                        delta.Y * Config.Aimlock.smoothing
                    )
                end
            end
        end
    end
end)

-- ─── Player lifecycle ─────────────────────────────────────────
local function HookPlayer(player)
    if player == LocalPlayer then return end
    player.CharacterAdded:Connect(function()
        task.wait(0.5)
        RemoveESP(player)
        CreateESP(player)
    end)
    if player.Character then CreateESP(player) end
end

Players.PlayerAdded:Connect(HookPlayer)
Players.PlayerRemoving:Connect(RemoveESP)
for _, p in ipairs(Players:GetPlayers()) do HookPlayer(p) end

-- ─── Rayfield Gen2 UI ─────────────────────────────────────────
local window = Rayfield:CreateWindow({
    name     = "Sniper Duels",
    subtitle = "made by PUDGE",
    configuration = { autoSave=true, autoLoad=true, fileName="SniperDuels_Pudge" },
})

local espTab = window:CreateTab({ name="ESP", icon=0 })

espTab:CreateToggle({ name="Enable ESP",      value=Config.ESP.enabled,    flag="esp_on",
    callback=function(v) Config.ESP.enabled=v end })
espTab:CreateToggle({ name="Show Box",        value=Config.ESP.showBox,    flag="esp_box",
    callback=function(v) Config.ESP.showBox=v end })
espTab:CreateToggle({ name="Show Name",       value=Config.ESP.showName,   flag="esp_name",
    callback=function(v) Config.ESP.showName=v end })
espTab:CreateToggle({ name="Show Tracer",     value=Config.ESP.showTracer, flag="esp_tracer",
    callback=function(v) Config.ESP.showTracer=v end })
espTab:CreateToggle({ name="Show Health Bar", value=Config.ESP.showHealth, flag="esp_hp",
    callback=function(v) Config.ESP.showHealth=v end })

espTab:CreateColorPicker({ name="Box Color",    color=Config.ESP.boxColor,    flag="esp_boxcol",
    callback=function(c) Config.ESP.boxColor=c end })
espTab:CreateColorPicker({ name="Name Color",   color=Config.ESP.nameColor,   flag="esp_namecol",
    callback=function(c) Config.ESP.nameColor=c end })
espTab:CreateColorPicker({ name="Tracer Color", color=Config.ESP.tracerColor, flag="esp_tracercol",
    callback=function(c) Config.ESP.tracerColor=c end })

local aimTab = window:CreateTab({ name="Aimlock", icon=0 })

aimTab:CreateToggle({ name="Enable Aimlock", value=Config.Aimlock.enabled, flag="aim_on",
    callback=function(v) Config.Aimlock.enabled=v; fovCircle.Visible=v end })
aimTab:CreateSlider({ name="FOV Radius", range={30,600}, increment=5,
    value=Config.Aimlock.fovRadius, suffix="px", flag="aim_fov",
    callback=function(v) Config.Aimlock.fovRadius=v end })
aimTab:CreateSlider({ name="Smoothing", range={1,100}, increment=1,
    value=math.floor(Config.Aimlock.smoothing*100), suffix="%", flag="aim_smooth",
    description="Lower = smoother. Higher = snappier.",
    callback=function(v) Config.Aimlock.smoothing=v/100 end })
aimTab:CreateToggle({ name="Target Head (off = body)", value=true, flag="aim_head",
    callback=function(v) Config.Aimlock.hitpart=v and "Head" or "HumanoidRootPart" end })

local miscTab = window:CreateTab({ name="Misc", icon=0 })

miscTab:CreateToggle({ name="Noclip  [V]", value=Config.Noclip.enabled, flag="nc_on",
    callback=function(v)
        Config.Noclip.enabled = v
        if v then EnableNoclip() else DisableNoclip() end
    end
})

miscTab:CreateToggle({ name="Speed Hold  [E]", value=Config.Speed.enabled, flag="spd_on",
    callback=function(v)
        Config.Speed.enabled = v
        if not v then RestoreSpeed() end
    end
})

miscTab:CreateSlider({ name="Boost Speed", range={16, 250}, increment=2,
    value=Config.Speed.boostedSpeed, suffix=" ws", flag="spd_val",
    description="WalkSpeed applied while holding E. Default game speed is ~16.",
    callback=function(v)
        Config.Speed.boostedSpeed = v
        -- If already holding E, apply immediately
        if speedActive then
            local hum = GetHumanoid()
            if hum then hum.WalkSpeed = v end
        end
    end
})

task.wait(1)
window:Notify({
    title   = "Sniper Duels",
    content = "made by PUDGE  |  Hold E = Speed  |  V = Noclip  |  T = Aimlock",
    duration = 5,
})
