-- =====================================================
-- TH Optimizer 🩸
-- Otimizador local reversível para Roblox.
-- =====================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local LocalPlayer = Players.LocalPlayer

local Optimizer = {
    Settings = {
        DisableParticles = true,
        DisableShadows = true,
        UltraLowGraphics = true,
        RemoveTextures = false,
        LowWaterGraphics = true,
        DisableCameraEffects = true,
        ReduceExplosions = true,
        LowQualityModels = true,
        DistanceBlur = false,
        DistanceBlurStrength = 0.35,
        RemoveHeavyEffects = false,
        GeometricParticles = false,
        GeometricEffects = false,
        MaxFPSMode = false,
    },
    Original = {},
    OriginalWorld = {},
    BeforeMaxFPS = nil,
    ScanQueued = false,
    RescanRequested = false,
}

local EffectClasses = {
    ParticleEmitter = true,
    Trail = true,
    Beam = true,
    Smoke = true,
    Fire = true,
    Sparkles = true,
}

local function Save(instance, property)
    Optimizer.Original[instance] = Optimizer.Original[instance] or {}
    local state = Optimizer.Original[instance]

    if state[property] == nil then
        local ok, value = pcall(function()
            return instance[property]
        end)
        if ok then
            state[property] = value
        end
    end
end

local function Set(instance, property, value)
    pcall(function()
        Save(instance, property)
        instance[property] = value
    end)
end

local function Restore(instance, property)
    local state = Optimizer.Original[instance]
    if state and state[property] ~= nil then
        pcall(function()
            instance[property] = state[property]
        end)
    end
end

local function IsIgnored(instance)
    if not instance or not instance.Parent then
        return true
    end

    local ignored = false
    pcall(function()
        if LocalPlayer.Character and instance:IsDescendantOf(LocalPlayer.Character) then
            ignored = true
            return
        end

        if instance:IsA("BackpackItem")
            or instance:FindFirstAncestorWhichIsA("BackpackItem") then
            ignored = true
        end
    end)
    return ignored
end

local function IsEffect(instance)
    local result = false
    pcall(function()
        result = EffectClasses[instance.ClassName]
            or instance:IsA("PostEffect")
            or instance:IsA("Explosion")
            or instance:IsA("Highlight")
    end)
    return result
end

local function RestoreInstance(instance)
    local state = Optimizer.Original[instance]
    if not state then
        return
    end

    for property in pairs(state) do
        pcall(function()
            instance[property] = state[property]
        end)
    end
end

local function UpdateDistanceBlur()
    local blur = Lighting:FindFirstChild("TH_DistanceBlur")

    if Optimizer.Settings.DistanceBlur then
        if not blur then
            blur = Instance.new("DepthOfFieldEffect")
            blur.Name = "TH_DistanceBlur"
            blur.Parent = Lighting
        end

        blur.Enabled = true
        blur.FarIntensity = Optimizer.Settings.DistanceBlurStrength
        blur.NearIntensity = 0
        blur.InFocusRadius = 35

        local camera = workspace.CurrentCamera
        if camera then
            local distance = (camera.Focus.Position - camera.CFrame.Position).Magnitude
            blur.FocusDistance = math.max(distance, 1)
        end
    elseif blur then
        blur.Enabled = false
    end
end

local function MakeParticlesGeometric(instance)
    if not Optimizer.Settings.GeometricParticles
        or not instance:IsA("ParticleEmitter") then
        return
    end

    pcall(function()
        Save(instance, "Texture")
        Save(instance, "Shape")
        Save(instance, "ShapeStyle")
        Save(instance, "Rotation")
        Save(instance, "RotSpeed")
        Save(instance, "Squash")
        Save(instance, "LightEmission")
        Save(instance, "LightInfluence")

        instance.Texture = "rbxasset://textures/whiteSquare.png"
        instance.Shape = Enum.ParticleEmitterShape.Box
        instance.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
        instance.Rotation = NumberRange.new(0)
        instance.RotSpeed = NumberRange.new(0)
        instance.Squash = NumberSequence.new(0)
        instance.LightEmission = 0
        instance.LightInfluence = 1
    end)
end

local function MakeEffectsGeometric(instance)
    if not Optimizer.Settings.GeometricEffects then
        return
    end

    pcall(function()
        if instance:IsA("Beam") then
            Set(instance, "Segments", 1)
            Set(instance, "CurveSize0", 0)
            Set(instance, "CurveSize1", 0)
            Set(instance, "TextureLength", 1)
        elseif instance:IsA("Trail") then
            Set(instance, "MinLength", 0)
            Set(instance, "TextureLength", 1)
        elseif instance:IsA("Smoke")
            or instance:IsA("Fire")
            or instance:IsA("Sparkles") then
            -- Esses efeitos não têm forma quadrada configurável;
            -- desligá-los deixa somente as partículas geométricas.
            Set(instance, "Enabled", false)
        end
    end)
end

local function OptimizeInstance(instance)
    if not instance or not instance.Parent or IsIgnored(instance) then
        return
    end

    if instance == Lighting or instance == MaterialService
        or instance:IsA("Terrain") then
        return
    end

    pcall(function()
        -- Primeiro restaura o estado original; depois aplica as opções atuais.
        RestoreInstance(instance)

        if instance:IsA("ParticleEmitter") then
            if Optimizer.Settings.DisableParticles then
                Set(instance, "Enabled", false)
            else
                Restore(instance, "Enabled")
            end
            MakeParticlesGeometric(instance)
            MakeEffectsGeometric(instance)
        elseif EffectClasses[instance.ClassName]
            and Optimizer.Settings.DisableParticles then
            Set(instance, "Enabled", false)
        else
            MakeEffectsGeometric(instance)
        end

        if Optimizer.Settings.RemoveHeavyEffects and IsEffect(instance)
            and instance.Name ~= "TH_DistanceBlur" then
            if instance:IsA("Explosion") then
                Set(instance, "Visible", false)
                Set(instance, "BlastPressure", 0)
                Set(instance, "BlastRadius", 0)
            elseif instance:IsA("PostEffect") or instance:IsA("Highlight") then
                Set(instance, "Enabled", false)
            elseif instance:IsA("ParticleEmitter")
                or instance:IsA("Trail")
                or instance:IsA("Beam")
                or instance:IsA("Smoke")
                or instance:IsA("Fire")
                or instance:IsA("Sparkles") then
                Set(instance, "Enabled", false)
            end
        end

        if Optimizer.Settings.DisableCameraEffects
            and instance:IsA("PostEffect")
            and instance.Name ~= "TH_DistanceBlur" then
            Set(instance, "Enabled", false)
        end

        if Optimizer.Settings.ReduceExplosions and instance:IsA("Explosion") then
            Set(instance, "BlastPressure", 0)
            Set(instance, "BlastRadius", 0)
            Set(instance, "Visible", false)
        end

        if Optimizer.Settings.UltraLowGraphics and instance:IsA("BasePart") then
            Set(instance, "Material", Enum.Material.Plastic)
            Set(instance, "MaterialVariant", "")
            Set(instance, "Reflectance", 0)
        end

        if Optimizer.Settings.DisableShadows and instance:IsA("BasePart") then
            Set(instance, "CastShadow", false)
        end

        if Optimizer.Settings.UltraLowGraphics and instance:IsA("MeshPart") then
            Set(instance, "RenderFidelity", Enum.RenderFidelity.Performance)
        end

        if (Optimizer.Settings.UltraLowGraphics or Optimizer.Settings.RemoveTextures)
            and instance:IsA("SurfaceAppearance") then
            Set(instance, "Enabled", false)
        elseif (Optimizer.Settings.UltraLowGraphics or Optimizer.Settings.RemoveTextures)
            and (instance:IsA("Texture") or instance:IsA("Decal")) then
            Set(instance, "Transparency", 1)
        end

        if Optimizer.Settings.LowQualityModels and instance:IsA("Model") then
            Set(instance, "LevelOfDetail", Enum.ModelLevelOfDetail.StreamingMesh)
        end
    end)
end

local function SaveWorld(property, object)
    if Optimizer.OriginalWorld[property] == nil then
        local ok, value = pcall(function()
            return object[property]
        end)
        if ok then
            Optimizer.OriginalWorld[property] = value
        end
    end
end

local function RestoreWorld(property, object)
    local value = Optimizer.OriginalWorld[property]
    if value ~= nil then
        pcall(function()
            object[property] = value
        end)
    end
end

local function ApplyWorldSettings()
    SaveWorld("GlobalShadows", Lighting)
    SaveWorld("ShadowSoftness", Lighting)
    SaveWorld("FogEnd", Lighting)
    SaveWorld("Brightness", Lighting)
    SaveWorld("ExposureCompensation", Lighting)
    SaveWorld("Use2022Materials", MaterialService)

    if Optimizer.OriginalWorld.RenderQuality == nil then
        pcall(function()
            Optimizer.OriginalWorld.RenderQuality = settings().Rendering.QualityLevel
            Optimizer.OriginalWorld.MeshDetail = settings().Rendering.MeshPartDetailLevel
        end)
    end

    if Optimizer.OriginalWorld.Technology == nil
        and type(gethiddenproperty) == "function" then
        pcall(function()
            Optimizer.OriginalWorld.Technology = gethiddenproperty(Lighting, "Technology")
        end)
    end

    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for _, property in ipairs({"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency"}) do
            SaveWorld("Terrain_" .. property, terrain)
            Optimizer.OriginalWorld["Terrain_" .. property] = Optimizer.OriginalWorld["Terrain_" .. property] or terrain[property]
        end
    end

    if Optimizer.Settings.DisableShadows then
        pcall(function()
            Lighting.GlobalShadows = false
            Lighting.ShadowSoftness = 0
            Lighting.FogEnd = 1000000000
        end)
    else
        RestoreWorld("GlobalShadows", Lighting)
        RestoreWorld("ShadowSoftness", Lighting)
        RestoreWorld("FogEnd", Lighting)
    end

    if Optimizer.Settings.UltraLowGraphics then
        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04
        end)
        pcall(function()
            Lighting.Brightness = 0
            Lighting.ExposureCompensation = -2
            MaterialService.Use2022Materials = false
        end)

        pcall(function()
            if type(sethiddenproperty) == "function" then
                sethiddenproperty(Lighting, "Technology", Enum.Technology.Compatibility)
            end
        end)
    else
        pcall(function()
            settings().Rendering.QualityLevel = Optimizer.OriginalWorld.RenderQuality
            settings().Rendering.MeshPartDetailLevel = Optimizer.OriginalWorld.MeshDetail
        end)
        RestoreWorld("Brightness", Lighting)
        RestoreWorld("ExposureCompensation", Lighting)
        RestoreWorld("Use2022Materials", MaterialService)

        if Optimizer.OriginalWorld.Technology
            and type(sethiddenproperty) == "function" then
            pcall(function()
                sethiddenproperty(Lighting, "Technology", Optimizer.OriginalWorld.Technology)
            end)
        end
    end

    if terrain and Optimizer.Settings.LowWaterGraphics then
        pcall(function()
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0
        end)
        pcall(function()
            if type(sethiddenproperty) == "function" then
                sethiddenproperty(terrain, "Decoration", false)
            end
        end)
    elseif terrain then
        for _, property in ipairs({"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency"}) do
            local value = Optimizer.OriginalWorld["Terrain_" .. property]
            if value ~= nil then
                pcall(function()
                    terrain[property] = value
                end)
            end
        end
    end

    UpdateDistanceBlur()
end

function Optimizer.Apply()
    ApplyWorldSettings()

    if Optimizer.ScanQueued then
        Optimizer.RescanRequested = true
        return
    end

    Optimizer.ScanQueued = true
    task.spawn(function()
        local descendants = game:GetDescendants()
        for index, instance in ipairs(descendants) do
            OptimizeInstance(instance)
            if index % 150 == 0 then
                task.wait()
            end
        end

        Optimizer.ScanQueued = false
        if Optimizer.RescanRequested then
            Optimizer.RescanRequested = false
            Optimizer.Apply()
        end
    end)
end

game.DescendantAdded:Connect(function(instance)
    task.defer(OptimizeInstance, instance)
end)

-- =====================================================
-- Menu TH Optimizer 🩸
-- =====================================================

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Theme = {
    TextColor = Color3.fromRGB(235, 235, 235),
    Background = Color3.fromRGB(25, 25, 25),
    Topbar = Color3.fromRGB(32, 32, 32),
    Shadow = Color3.fromRGB(10, 10, 10),
    NotificationBackground = Color3.fromRGB(30, 30, 30),
    NotificationActionsBackground = Color3.fromRGB(55, 55, 55),
    TabBackground = Color3.fromRGB(45, 45, 45),
    TabStroke = Color3.fromRGB(70, 70, 70),
    TabBackgroundSelected = Color3.fromRGB(80, 80, 80),
    TabTextColor = Color3.fromRGB(220, 220, 220),
    SelectedTabTextColor = Color3.fromRGB(255, 255, 255),
    ElementBackground = Color3.fromRGB(35, 35, 35),
    ElementBackgroundHover = Color3.fromRGB(45, 45, 45),
    SecondaryElementBackground = Color3.fromRGB(28, 28, 28),
    ElementStroke = Color3.fromRGB(65, 65, 65),
    SecondaryElementStroke = Color3.fromRGB(55, 55, 55),
    SliderBackground = Color3.fromRGB(75, 22, 28),
    SliderProgress = Color3.fromRGB(210, 35, 50),
    SliderStroke = Color3.fromRGB(240, 65, 80),
    ToggleBackground = Color3.fromRGB(45, 45, 45),
    ToggleEnabled = Color3.fromRGB(205, 35, 50),
    ToggleDisabled = Color3.fromRGB(75, 75, 75),
    ToggleEnabledStroke = Color3.fromRGB(240, 65, 80),
    ToggleDisabledStroke = Color3.fromRGB(110, 110, 110),
    ToggleEnabledOuterStroke = Color3.fromRGB(180, 30, 45),
    ToggleDisabledOuterStroke = Color3.fromRGB(60, 60, 60),
    DropdownSelected = Color3.fromRGB(50, 50, 50),
    DropdownUnselected = Color3.fromRGB(32, 32, 32),
    InputBackground = Color3.fromRGB(35, 35, 35),
    InputStroke = Color3.fromRGB(75, 75, 75),
    PlaceholderColor = Color3.fromRGB(160, 160, 160)
}

local Window = Rayfield:CreateWindow({
    Name = "TH Optimizer 🩸",
    LoadingTitle = "TH Optimizer 🩸",
    LoadingSubtitle = "Performance optimizer",
    Theme = Theme,
    ConfigurationSaving = {Enabled = false},
    Discord = {Enabled = false},
    KeySystem = false
})

local function AddLogo()
    local logoUrl = "https://cdn.discordapp.com/attachments/1576252260160241804/1576622788909990098/50c7037b50fdb9b7741a6b0c5319c6e3.gif?ex=6b0d97e5&is=6b0c4665&hm=c1969996f2333453ca81422e3afdd9cfc26ec89f4e9f2ad58719fce5ec6bdc25&"
    local logoAsset = logoUrl
    local localPath = "TH_Optimizer_logo.gif"

    pcall(function()
        if type(writefile) == "function" and type(getcustomasset) == "function" then
            if type(isfile) ~= "function" or not isfile(localPath) then
                writefile(localPath, game:HttpGet(logoUrl))
            end
            logoAsset = getcustomasset(localPath)
        end
    end)

    pcall(function()
        local logoGui = Instance.new("ScreenGui")
        logoGui.Name = "TH_Optimizer_Logo"
        logoGui.ResetOnSpawn = false
        logoGui.IgnoreGuiInset = true
        logoGui.DisplayOrder = 999

        local logo = Instance.new("ImageLabel")
        logo.Name = "AnimatedCatLogo"
        logo.BackgroundTransparency = 1
        logo.Size = UDim2.fromOffset(48, 48)
        logo.Position = UDim2.fromOffset(12, 12)
        logo.Image = logoAsset
        logo.ScaleType = Enum.ScaleType.Fit
        logo.Parent = logoGui

        logoGui.Parent = game:GetService("CoreGui")
    end)
end

AddLogo()

local Tab = Window:CreateTab("Main", 4483362458)
Tab:CreateSection("Performance Options")

Tab:CreateButton({
    Name = "Apply Optimization Now",
    Callback = function()
        Optimizer.Apply()
    end,
})

local function Toggle(name, flag, default, setting)
    Tab:CreateToggle({
        Name = name,
        CurrentValue = default,
        Flag = flag,
        Callback = function(value)
            Optimizer.Settings[setting] = value
            Optimizer.Apply()
        end,
    })
end

Toggle("Disable Particles", "DisableParticles", true, "DisableParticles")
Toggle("Remove Heavy Effects", "RemoveHeavyEffects", false, "RemoveHeavyEffects")
Toggle("Disable Shadows", "DisableShadows", true, "DisableShadows")
Toggle("Ultra Low Graphics", "UltraLowGraphics", true, "UltraLowGraphics")
Toggle("Remove Textures", "RemoveTextures", false, "RemoveTextures")
Toggle("Low Water Graphics", "LowWaterGraphics", true, "LowWaterGraphics")
Toggle("Disable Camera Effects", "DisableCameraEffects", true, "DisableCameraEffects")
Toggle("Reduce Explosions", "ReduceExplosions", true, "ReduceExplosions")
Toggle("Low Quality Models", "LowQualityModels", true, "LowQualityModels")
Toggle("Distance Blur", "DistanceBlur", false, "DistanceBlur")
Toggle("Geometric Particles", "GeometricParticles", false, "GeometricParticles")
Toggle("Geometric Effects", "GeometricEffects", false, "GeometricEffects")

Tab:CreateToggle({
    Name = "Maximum FPS Mode",
    CurrentValue = false,
    Flag = "MaxFPSMode",
    Callback = function(value)
        Optimizer.Settings.MaxFPSMode = value

        local names = {
            "DisableParticles",
            "DisableShadows",
            "UltraLowGraphics",
            "LowWaterGraphics",
            "DisableCameraEffects",
            "ReduceExplosions",
            "LowQualityModels",
        }

        if value then
            Optimizer.BeforeMaxFPS = {}
            for _, name in ipairs(names) do
                Optimizer.BeforeMaxFPS[name] = Optimizer.Settings[name]
                Optimizer.Settings[name] = true
            end
        elseif Optimizer.BeforeMaxFPS then
            for _, name in ipairs(names) do
                Optimizer.Settings[name] = Optimizer.BeforeMaxFPS[name]
            end
            Optimizer.BeforeMaxFPS = nil
        end

        Optimizer.Apply()
    end,
})

Tab:CreateSection("Rendering")
Tab:CreateSlider({
    Name = "Distance Blur Strength",
    Range = {0, 1},
    Increment = 0.05,
    Suffix = "%",
    CurrentValue = 0.35,
    Flag = "DistanceBlurStrength",
    Callback = function(value)
        Optimizer.Settings.DistanceBlurStrength = value
        Optimizer.Apply()
    end,
})

Optimizer.Apply()
