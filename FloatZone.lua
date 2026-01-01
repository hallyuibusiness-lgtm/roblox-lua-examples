local part = script.Parent
local forceHeight = part.Size.Y
local playersInZone = {}

local function onTouch(hit)
    local character = hit.Parent
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if humanoid and not playersInZone[character] then
        playersInZone[character] = true

        local root = character:FindFirstChild("HumanoidRootPart")
        if root then
            local floatForce = Instance.new("BodyVelocity")
            floatForce.Name = "FloatForce"
            floatForce.MaxForce = Vector3.new(0, 100000, 0)
            floatForce.Velocity = Vector3.new(0, 20, 0)
            floatForce.Parent = root

            local startY = root.Position.Y
            while playersInZone[character] and root.Position.Y - startY < forceHeight do
                wait(0.1)
            end

            if playersInZone[character] and root:FindFirstChild("FloatForce") then
                root.FloatForce:Destroy()
            end
        end
    end
end

local function onTouchEnded(player)
    if playersInZone[player] then
        playersInZone[player] = nil
        local root = player:FindFirstChild("HumanoidRootPart")
        if root and root:FindFirstChild("FloatForce") then
            root.FloatForce:Destroy()
        end
    end
end

game:GetService("RunService").Heartbeat:Connect(function()
    for character, _ in pairs(playersInZone) do
        local root = character:FindFirstChild("HumanoidRootPart")
        if root and (root.Position - part.Position).Magnitude > (part.Size.Y / 2 + 3) then
            onTouchEnded(character)
        end
    end
end)

part.Touched:Connect(onTouch)