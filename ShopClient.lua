local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local Player = Players.LocalPlayer
local MainUi = Player.PlayerGui:WaitForChild("Main")
local SkinsFrame = MainUi:WaitForChild("SkinsFrame")
local Exit = SkinsFrame:WaitForChild("Exit")
local PenguinsButton = SkinsFrame:WaitForChild("PenguinsButton")
local OpenButton = MainUi:WaitForChild("ButtonsFrame"):WaitForChild("Skins")
local BagsButton = SkinsFrame:WaitForChild("BagsButton")
local PenguinsScrollingFrame = SkinsFrame:WaitForChild("Penguins")
local BagsScrollingFrame = SkinsFrame:WaitForChild("Bags")
local Blur = game.Lighting:WaitForChild("Blur")

local ShopRemotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestInventory = ShopRemotes:WaitForChild("RequestInventory")
local SelectSkin = ShopRemotes:WaitForChild("SelectSkin")
local PurchaseComplete = ShopRemotes:WaitForChild("PurchaseComplete")
local CheckGroupMembership = ShopRemotes:WaitForChild("CheckGroupMembership")

local penguinFrames = {}
local bagFrames = {}

local productIds = {
	Penguins = {
		Icy = 3494791665,
		Fire = 3494991686
	},
	Bags = {
		Icy = 3494794954
	}
}

local ownedPenguins = {}
local ownedBags = {}
local selectedPenguin = "Penguin"
local selectedBag = "Bag"

local function tweenBlur(targetSize, duration)
	local tween = TweenService:Create(
		Blur,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = targetSize }
	)
	tween:Play()
	return tween
end

local function tweenFrameOpen(frame)
	frame.Visible = true
	frame.Size = UDim2.new(0, 0, 0, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)

	local tween = TweenService:Create(
		frame,
		TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.new(0.581, 0, 0.586, 0) }
	)
	tween:Play()
	return tween
end

local function tweenFrameClose(frame)
	local tween = TweenService:Create(
		frame,
		TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In),
		{ Size = UDim2.new(0, 0, 0, 0) }
	)
	tween:Play()
	tween.Completed:Connect(function()
		frame.Visible = false
	end)
	return tween
end

local function updatePenguinButton(skinName, button, priceLabel)
	local isOwned = table.find(ownedPenguins, skinName) ~= nil
	local isSelected = selectedPenguin == skinName

	if isSelected then
		priceLabel.Text = "SELECTED"
		button.BackgroundColor3 = Color3.fromRGB(85, 255, 0)
	elseif isOwned then
		priceLabel.Text = "SELECT"
		button.BackgroundColor3 = Color3.fromRGB(255, 245, 131)
	elseif skinName == "GroupPenguin" then
		priceLabel.Text = "LIKE GAME + JOIN GROUP"
		button.BackgroundColor3 = Color3.fromRGB(255, 170, 0)
	else
		local productId = productIds.Penguins[skinName]
		if productId then
			local success, productInfo = pcall(function()
				return MarketplaceService:GetProductInfo(productId, Enum.InfoType.Product)
			end)
			priceLabel.Text = success and tostring(productInfo.PriceInRobux) .. " R$" or "???"
		end
		button.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
	end
end

local function updateBagButton(skinName, button, priceLabel)
	local isOwned = table.find(ownedBags, skinName) ~= nil
	local isSelected = selectedBag == skinName

	if isSelected then
		priceLabel.Text = "SELECTED"
		button.BackgroundColor3 = Color3.fromRGB(85, 255, 0)
	elseif isOwned then
		priceLabel.Text = "SELECT"
		button.BackgroundColor3 = Color3.fromRGB(100, 100, 255)
	elseif skinName == "GroupBag" then
		priceLabel.Text = "JOIN GROUP"
		button.BackgroundColor3 = Color3.fromRGB(255, 170, 0)
	else
		local productId = productIds.Bags[skinName]
		if productId then
			local success, productInfo = pcall(function()
				return MarketplaceService:GetProductInfo(productId, Enum.InfoType.Product)
			end)
			priceLabel.Text = success and tostring(productInfo.PriceInRobux) .. " R$" or "???"
		end
		button.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
	end
end

local function updateAllButtons()
	for skinName, data in pairs(penguinFrames) do
		updatePenguinButton(skinName, data.button, data.priceLabel)
	end
	for skinName, data in pairs(bagFrames) do
		updateBagButton(skinName, data.button, data.priceLabel)
	end
end

local function setupPenguinFrame(skinName, frame)
	local button = frame:WaitForChild("Buy")
	local priceLabel = button:WaitForChild("price")

	penguinFrames[skinName] = { button = button, priceLabel = priceLabel }

	button.MouseButton1Click:Connect(function()
		if table.find(ownedPenguins, skinName) then
			SelectSkin:FireServer("Penguin", skinName)
			selectedPenguin = skinName
			updateAllButtons()
		elseif skinName == "GroupPenguin" then
			local success, isInGroup = pcall(function()
				return CheckGroupMembership:InvokeServer()
			end)
			if not (success and isInGroup) then
				game:GetService("GuiService"):OpenBrowserWindow("https://www.roblox.com/groups/224443249")
			end
		else
			local productId = productIds.Penguins[skinName]
			if productId then
				MarketplaceService:PromptProductPurchase(Player, productId)
			end
		end
	end)
end

local function setupBagFrame(skinName, frame)
	local button = frame:WaitForChild("Buy")
	local priceLabel = button:WaitForChild("price")

	bagFrames[skinName] = { button = button, priceLabel = priceLabel }

	button.MouseButton1Click:Connect(function()
		if table.find(ownedBags, skinName) then
			SelectSkin:FireServer("Bag", skinName)
			selectedBag = skinName
			updateAllButtons()
		elseif skinName == "GroupBag" then
			local success, isInGroup = pcall(function()
				return CheckGroupMembership:InvokeServer()
			end)
			if not (success and isInGroup) then
				game:GetService("GuiService"):OpenBrowserWindow("https://www.roblox.com/groups/224443249")
			end
		else
			local productId = productIds.Bags[skinName]
			if productId then
				MarketplaceService:PromptProductPurchase(Player, productId)
			end
		end
	end)
end

table.insert(ownedPenguins, "Penguin")
table.insert(ownedBags, "Bag")

setupPenguinFrame("Penguin", PenguinsScrollingFrame:WaitForChild("Penguin"))
setupPenguinFrame("Icy", PenguinsScrollingFrame:WaitForChild("Icy"))
setupPenguinFrame("Fire", PenguinsScrollingFrame:WaitForChild("Fire"))
setupPenguinFrame("GroupPenguin", PenguinsScrollingFrame:WaitForChild("GroupPenguin"))

setupBagFrame("Bag", BagsScrollingFrame:WaitForChild("Bag"))
setupBagFrame("Icy", BagsScrollingFrame:WaitForChild("Icy"))
setupBagFrame("GroupBag", BagsScrollingFrame:WaitForChild("GroupBag"))

PenguinsButton.MouseButton1Click:Connect(function()
	PenguinsScrollingFrame.Visible = true
	BagsScrollingFrame.Visible = false
end)

BagsButton.MouseButton1Click:Connect(function()
	PenguinsScrollingFrame.Visible = false
	BagsScrollingFrame.Visible = true
end)

local isShopOpen = false

local function openShop()
	if isShopOpen then return end
	isShopOpen = true
	tweenBlur(16, 0.3)
	tweenFrameOpen(SkinsFrame)
	RequestInventory:FireServer()
end

local function closeShop()
	if not isShopOpen then return end
	isShopOpen = false
	tweenBlur(0, 0.3)
	tweenFrameClose(SkinsFrame)
end

Exit.MouseButton1Click:Connect(closeShop)

RequestInventory.OnClientEvent:Connect(function(penguins, bags, selPenguin, selBag)
	ownedPenguins = penguins
	ownedBags = bags
	selectedPenguin = selPenguin or "Penguin"
	selectedBag = selBag or "Bag"
	updateAllButtons()
end)

PurchaseComplete.OnClientEvent:Connect(function(skinType, skinName)
	if skinType == "Penguin" then
		table.insert(ownedPenguins, skinName)
		selectedPenguin = skinName
	else
		table.insert(ownedBags, skinName)
		selectedBag = skinName
	end
	updateAllButtons()
end)

OpenButton.MouseButton1Click:Connect(openShop)
