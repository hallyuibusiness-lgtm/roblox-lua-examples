local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")
local Debris = game:GetService("Debris")

local safeZoneA = Workspace:WaitForChild("A")
local safeZoneB = Workspace:WaitForChild("B")

local npc = script.Parent
local humanoid = npc:WaitForChild("Humanoid")
local hrp = npc:WaitForChild("HumanoidRootPart")

local animationController = humanoid:WaitForChild("Animator")

-- Load animations
local walkAnim = animationController:LoadAnimation(npc.Anims.walk)
walkAnim.Priority = Enum.AnimationPriority.Movement
walkAnim.Looped = true

local idleAnim = animationController:LoadAnimation(npc.Anims.idle)
idleAnim.Priority = Enum.AnimationPriority.Idle
idleAnim.Looped = true

local attackAnim = animationController:LoadAnimation(npc.Anims.attack)
attackAnim.Priority = Enum.AnimationPriority.Action
attackAnim.Looped = false

local hitSound = npc:WaitForChild("HitSound")
local smackSound = npc:WaitForChild("Smack")

-- Footstep sounds
local leftFoot = npc.FootstepBlocks.Left.Sound
local rightFoot = npc.FootstepBlocks.Right.Sound
local isLeftStep = true
local stepTimer = 0
local stepInterval = 0.4

local function playStep()
	local base = isLeftStep and leftFoot or rightFoot
	local step = base:Clone()
	step.Pitch = isLeftStep and 1 or 1.15
	step.Parent = base.Parent
	step:Play()
	Debris:AddItem(step, 2)
	isLeftStep = not isLeftStep
end

-- Set collision groups
local function setCollisionGroup(part, groupName)
	if part and part:IsA("BasePart") then
		part.CollisionGroup = groupName
	end
end

for _, partName in ipairs({"Head", "HumanoidRootPart", "Torso", "LeftLeg", "RightLeg"}) do
	setCollisionGroup(npc:FindFirstChild(partName), "Ai")
end

-- Patrol points
local PATROL_FOLDER = Workspace:WaitForChild("Waypoints")
local PATROL_POINTS = {}
for _, part in ipairs(PATROL_FOLDER:GetChildren()) do
	if part:IsA("BasePart") then
		table.insert(PATROL_POINTS, part.Position)
	end
end

if #PATROL_POINTS == 0 then
	warn("No patrol points found in Waypoints folder!")
end

-- SimplePath
local SimplePath = require(ServerScriptService:WaitForChild("Path"))
local path = SimplePath.new(npc, false, {
	AgentRadius = 2,
	AgentHeight = 6,
	AgentCanJump = true,
	AgentCanClimb = true,
}, {
	JUMP_WHEN_STUCK = true,
	JUMP_ON_WAYPOINT_ACTION_JUMP = true,
	AUTO_PATH_RECOMPUTE_ON_BLOCKED_PATH = true,
})

-- Settings
local ATTACK_RANGE = 6.5
local DETECTION_RANGE = 1000
local ATTACK_COOLDOWN = 1.5
local MAX_FAILED_ATTEMPTS = 3
local PATH_COOLDOWN = 0.25
local PATH_RETRY_DELAY = 2

-- State
local state = "Idle"
local lastAttackTime = 0
local failedAttempts = 0
local lastTargetPosition = nil
local lastPathTime = 0
local lastRetryTime = 0

-- Safe Zone Check
local function isInSafeZone(position)
	for _, zone in ipairs({safeZoneA, safeZoneB}) do
		if zone and zone:IsA("BasePart") then
			local size = zone.Size
			local zonePos = zone.Position
			local minBound = zonePos - (size / 2)
			local maxBound = zonePos + (size / 2)

			if position.X >= minBound.X and position.X <= maxBound.X
				and position.Y >= minBound.Y and position.Y <= maxBound.Y
				and position.Z >= minBound.Z and position.Z <= maxBound.Z then
				return true
			end
		end
	end
	return false
end

local function getNearestPlayer()
	local closestPlayer = nil
	local shortestDistance = DETECTION_RANGE

	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if char and char:FindFirstChild("HumanoidRootPart") and char:FindFirstChild("Humanoid") and char.Humanoid.Health > 0 then
			local safeFlag = char:FindFirstChild("SafeZone")
			if safeFlag and safeFlag.Value == false then -- Only target if NOT in SafeZone
				local hrpPos = char.HumanoidRootPart.Position
				local dist = (hrp.Position - hrpPos).Magnitude
				if dist < shortestDistance then
					closestPlayer = char
					shortestDistance = dist
				end
			end
		end
	end

	return closestPlayer, shortestDistance
end

local function attackPlayer(target)
	local targetHumanoid = target:FindFirstChild("Humanoid")
	local targetHRP = target:FindFirstChild("HumanoidRootPart")

	if not (targetHumanoid and targetHRP) then return end
	if targetHumanoid.Health <= 0 then return end
	if tick() - lastAttackTime < ATTACK_COOLDOWN then return end

	lastAttackTime = tick()

	path:Stop()
	humanoid:Move(Vector3.zero)  -- Stop completely

	local direction = (targetHRP.Position - hrp.Position).Unit
	local flatDirection = Vector3.new(direction.X, 0, direction.Z)
	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flatDirection)

	attackAnim:Play()
	task.delay(0.25, function()
		if targetHumanoid and targetHumanoid.Health > 0 then
			local distance = (hrp.Position - targetHRP.Position).Magnitude
			if distance <= ATTACK_RANGE then
				hitSound:Play()
				smackSound:Play()
				targetHumanoid:TakeDamage(100)
			end
		end
	end)
end

-- Patrol
local function startPatrol()
	if #PATROL_POINTS == 0 then return end
	state = "Patrolling"
	local point = PATROL_POINTS[math.random(1, #PATROL_POINTS)]
	path:Run(point)
end

-- Fallback
local function moveDirectlyTo(pos)
	print("Fallback: MoveTo() used.")
	state = "FallbackMove"
	humanoid:MoveTo(pos)
end

-- Path Events
path.Reached:Connect(function()
	failedAttempts = 0
	if state == "Patrolling" then
		task.wait(1)
		startPatrol()
	end
end)

path.Error:Connect(function()
	warn("Path error!")
	failedAttempts += 1
	if failedAttempts >= MAX_FAILED_ATTEMPTS and tick() - lastRetryTime > PATH_RETRY_DELAY then
		print("Too many failures, fallback.")
		moveDirectlyTo(lastTargetPosition)
		lastRetryTime = tick()
		failedAttempts = 0
	end
end)

path.Blocked:Connect(function()
	warn("Path blocked.")
end)

game:BindToClose(function()
	print("Game is closing.")
end)

local wasMoving = false

RunService.Heartbeat:Connect(function()
	local target, distance = getNearestPlayer()

	if target then
		local targetHRP = target:FindFirstChild("HumanoidRootPart")
		if targetHRP then
			local targetPos = targetHRP.Position
			lastTargetPosition = targetPos

			if distance <= ATTACK_RANGE then
				if state ~= "Attacking" then
					path:Stop()
					state = "Attacking"
				end
				attackPlayer(target)
			else
				if (tick() - lastPathTime) > PATH_COOLDOWN or state ~= "Chasing" then
					if humanoid:GetState() == Enum.HumanoidStateType.Freefall then return end
					state = "Chasing"
					failedAttempts = 0
					lastPathTime = tick()

					local success = pcall(function()
						path:Run(targetPos)
					end)

					if not success then
						warn("pcall path:Run() failed.")
						moveDirectlyTo(targetPos)
					end
				end
			end
		end
	else
		if state ~= "Patrolling" and state ~= "FallbackMove" then
			path:Stop()
			startPatrol()
		end
	end

	local velocity = hrp.Velocity
	local isMoving = velocity.Magnitude > 1

	if isMoving and not wasMoving then
		walkAnim:Play()
		idleAnim:Stop()
	elseif not isMoving and wasMoving then
		walkAnim:Stop()
		idleAnim:Play()
	end

	if isMoving then
		local dt = RunService.Heartbeat:Wait()
		stepTimer += dt
		if stepTimer >= stepInterval then
			playStep()
			stepTimer = 0
		end
	else
		stepTimer = 0
	end

	wasMoving = isMoving
end)