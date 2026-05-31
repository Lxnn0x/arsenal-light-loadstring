-- Rayfield Library laden
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
   Name = "Arsenal Light",
   Icon = 0, -- Icon in Topbar. Can use Lucide Icons (string) or Roblox Image (number). 0 to use no icon (default).
   LoadingTitle = "Loading...",
   LoadingSubtitle = "by Slex",
   ShowText = "Rayfield", -- for mobile users to unhide Rayfield, change if you'd like
   Theme = "Amethyst", -- Check https://docs.sirius.menu/rayfield/configuration/themes

   ToggleUIKeybind = "K", -- The keybind to toggle the UI visibility (string like "K" or Enum.KeyCode)

   DisableRayfieldPrompts = false,
   DisableBuildWarnings = false, -- Prevents Rayfield from emitting warnings when the script has a version mismatch with the interface.

   -- ScriptID = "sid_xxxxxxxxxxxx", -- Your Script ID from developer.sirius.menu — enables analytics, managed keys, and script hosting

   ConfigurationSaving = {
      Enabled = true,
      FolderName = nil, -- Create a custom folder for your hub/game
      FileName = "Slex Hub"
   },

   Discord = {
      Enabled = false, -- Prompt the user to join your Discord server if their executor supports it
      Invite = "noinvitelink", -- The Discord invite code, do not include Discord.gg/. E.g. Discord.gg/ABCD would be ABCD
      RememberJoins = true -- Set this to false to make them join the Discord every time they load it up
   },

   KeySystem = true, -- Set this to true to use our key system
   KeySettings = {
      Title = "Arsenal Light | Key",
      Subtitle = "Key System | Arsenal Light",
      Note = "Join the discord for key!", -- Use this to tell the user how to get a key
      FileName = "Key", -- It is recommended to use something unique, as other scripts using Rayfield may overwrite your key file
      SaveKey = true, -- The user's key will be saved, but if you change the key, they will be unable to use your script
      GrabKeyFromSite = false, -- If this is true, set Key below to the RAW site you would like Rayfield to get the key from
      Key = {"2026"} -- List of keys that the system will accept, can be RAW file links (pastebin, github, etc.) or simple strings ("hello", "key22")
   }
})

if game.PlaceId == 286090429 then
    Rayfield:Notify({
       Title = "Found Arsenal",
       Content = "Have Fun!!",
       Duration = 6.5,
       Image = 4483362458,
})

else
    Rayfield:Notify({
       Title = "Wrong Game!!!",
       Content = "This script is for Arsenal",
       Duration = 6.5,
       Image = 4483362458,
})

task.wait(0.5)
Rayfield.Destroy()
end

local MainTab = Window:CreateTab("Main", 4483362458)

-- Services & Variablen
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- Globale Einstellungen (Einstellbar über das Menü)
_G.ESPEnabled = false
_G.TeamCheck = false

_G.AimbotEnabled = false
_G.AimbotTeamCheck = false
_G.AimbotVisibleCheck = false
_G.AimbotFOV = 100
_G.ShowFOVCircle = false

local boxes = {}
local holdingRightClick = false

-- FOV Kreis erstellen
local FOVCircle = Drawing.new("Circle")
FOVCircle.Color = Color3.fromRGB(255, 255, 255)
FOVCircle.Thickness = 1
FOVCircle.NumSides = 64
FOVCircle.Filled = false
FOVCircle.Visible = false

-- =================================================================
-- ESP LOGIK
-- =================================================================
local function createBox(player)
    if boxes[player] then return end
    local outline = Drawing.new("Square")
    outline.Color = Color3.fromRGB(0, 0, 0)
    outline.Thickness = 3
    outline.Filled = false
    outline.Visible = false

    local box = Drawing.new("Square")
    box.Color = Color3.fromRGB(255, 255, 255)
    box.Thickness = 1
    box.Filled = false
    box.Visible = false

    boxes[player] = {box = box, outline = outline}
end

local function removeBox(player)
    if boxes[player] then
        boxes[player].box:Remove()
        boxes[player].outline:Remove()
        boxes[player] = nil
    end
end

-- =================================================================
-- AIMBOT UTILS
-- =================================================================

-- Prüft, ob eine Wand zwischen der Kamera und dem Ziel-Kopf ist
local function isPlayerVisible(targetCharacter, targetPart)
    if not targetCharacter or not targetPart then return false end
    
    local raycastParams = RaycastParams.new()
    -- Ignoriere dich selbst und das Ziel (damit Zubehörteile den Test nicht blockieren)
    raycastParams.FilterDescendantsInstances = {LocalPlayer.Character, targetCharacter}
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    raycastParams.IgnoreWater = true
    
    local startPos = Camera.CFrame.Position
    local endPos = targetPart.Position
    local direction = endPos - startPos
    
    local raycastResult = workspace:Raycast(startPos, direction, raycastParams)
    
    -- Wenn kein Hindernis getroffen wurde, ist der Spieler sichtbar
    return raycastResult == nil
end

-- Findet den besten Spieler im FOV
local function getClosestPlayerToCursor()
    local closestPlayer = nil
    local shortestDistance = math.huge
    local mousePos = UserInputService:GetMouseLocation()

    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        
        -- Team Check für Aimbot
        if _G.AimbotTeamCheck and player.Team == LocalPlayer.Team then continue end
        
        local character = player.Character
        local head = character and character:FindFirstChild("Head")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        
        if head and humanoid and humanoid.Health > 0 then
            local screenPos, onScreen = Camera:WorldToViewportPoint(head.Position)
            
            if onScreen then
                -- Distanz vom Cursor zum Spieler auf dem Bildschirm berechnen
                local magnitude = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                
                -- Liegt der Spieler innerhalb des eingestellten FOV?
                if magnitude <= _G.AimbotFOV and magnitude < shortestDistance then
                    
                    -- Sichtbarkeits-Check (falls aktiv)
                    if _G.AimbotVisibleCheck then
                        if isPlayerVisible(character, head) then
                            shortestDistance = magnitude
                            closestPlayer = head
                        end
                    else
                        shortestDistance = magnitude
                        closestPlayer = head
                    end
                end
            end
        end
    end
    return closestPlayer
end

-- =================================================================
-- HAUPTSCHLEIFE (RENDERSTEPPED)
-- =================================================================
RunService.RenderStepped:Connect(function()
    local mousePos = UserInputService:GetMouseLocation()
    
    -- 1. FOV Kreis updaten
    if _G.AimbotEnabled and _G.ShowFOVCircle then
        FOVCircle.Position = mousePos
        FOVCircle.Radius = _G.AimbotFOV
        FOVCircle.Visible = true
    else
        FOVCircle.Visible = false
    end

    -- 2. Aimbot Ausführung
    if _G.AimbotEnabled and holdingRightClick then
        local target = getClosestPlayerToCursor()
        if target then
            -- Kamera weich oder direkt auf das Ziel ausrichten (CFrame.lookAt)
            Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, target.Position)
        end
    end

    -- 3. ESP Update Logik
    for player, drawings in pairs(boxes) do
        if not _G.ESPEnabled or player == LocalPlayer then
            drawings.box.Visible = false
            drawings.outline.Visible = false
            continue
        end

        if _G.TeamCheck and player.Team == LocalPlayer.Team then
            drawings.box.Visible = false
            drawings.outline.Visible = false
            continue
        end

        local character = player.Character
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")

        if rootPart and humanoid and humanoid.Health > 0 then
            local position, onScreen = Camera:WorldToViewportPoint(rootPart.Position)

            if onScreen then
                local distance = (Camera.CFrame.Position - rootPart.Position).Magnitude
                local scale = 1 / (distance * math.tan(math.rad(Camera.FieldOfView / 2))) * 100

                local sizeX = 25 * scale
                local sizeY = 40 * scale
                local posX = position.X - sizeX / 2
                local posY = position.Y - sizeY / 2

                drawings.outline.Size = Vector2.new(sizeX, sizeY)
                drawings.outline.Position = Vector2.new(posX, posY)
                drawings.outline.Visible = true

                drawings.box.Size = Vector2.new(sizeX, sizeY)
                drawings.box.Position = Vector2.new(posX, posY)
                drawings.box.Visible = true
            else
                drawings.box.Visible = false
                drawings.outline.Visible = false
            end
        else
            drawings.box.Visible = false
            drawings.outline.Visible = false
        end
    end
end)

-- Mausklick Erkennung (Rechte Maustaste)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        holdingRightClick = true
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        holdingRightClick = false
    end
end)

-- Spieler-Events für ESP
for _, player in ipairs(Players:GetPlayers()) do createBox(player) end
Players.PlayerAdded:Connect(createBox)
Players.PlayerRemoving:Connect(removeBox)

-- =================================================================
-- RAYFIELD INTERFACE CONTROLS
-- =================================================================

-- ESP Sektion
local SectionESP = MainTab:CreateSection("Visuals")

MainTab:CreateToggle({
   Name = "Box Esp",
   CurrentValue = false,
   Flag = "BoxESP",
   Callback = function(Value) _G.ESPEnabled = Value end,
})

MainTab:CreateToggle({
   Name = "Team Check",
   CurrentValue = false,
   Flag = "TeamCheckESP",
   Callback = function(Value) _G.TeamCheck = Value end,
})

-- Aimbot Sektion
local SectionAim = MainTab:CreateSection("Aimbot (Rechte Maustaste halten)")

MainTab:CreateToggle({
   Name = "Aimbot (hold right click)",
   CurrentValue = false,
   Flag = "AimbotActive",
   Callback = function(Value) _G.AimbotEnabled = Value end,
})

MainTab:CreateToggle({
   Name = "Aimbot Team Check",
   CurrentValue = false,
   Flag = "AimbotTeam",
   Callback = function(Value) _G.AimbotTeamCheck = Value end,
})

MainTab:CreateToggle({
   Name = "Visible Check",
   CurrentValue = false,
   Flag = "AimbotVis",
   Callback = function(Value) _G.AimbotVisibleCheck = Value end,
})

MainTab:CreateToggle({
   Name = "FOV",
   CurrentValue = false,
   Flag = "AimbotShowFOV",
   Callback = function(Value) _G.ShowFOVCircle = Value end,
})

MainTab:CreateSlider({
   Name = "Aimbot FOV Größe",
   Range = {10, 500},
   Increment = 5,
   Suffix = "px",
   CurrentValue = 100,
   Flag = "AimbotFOVSize",
   Callback = function(Value) _G.AimbotFOV = Value end,
})
