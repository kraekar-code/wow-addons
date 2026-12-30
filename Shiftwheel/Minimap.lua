local _, ns = ...
if not ns.active then return end

-- Left click opens the options, right click shows or hides the boxes that move
-- the wheel and the bars, and dragging slides the button around the minimap.
local button = CreateFrame("Button", "ShiftwheelMinimapButton", Minimap)
button:SetSize(32, 32)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetTexture(ns.MEDIA .. "icon")
icon:SetSize(21, 21)
icon:SetPoint("CENTER")
local round = button:CreateMaskTexture()
round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
round:SetAllPoints(icon)
icon:AddMaskTexture(round)
local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(54, 54)
border:SetPoint("TOPLEFT")

function ns.PlaceMinimapButton()
	local angle = math.rad(ShiftwheelDB.minimapAngle)
	local radius = Minimap:GetWidth() / 2 + 6
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", radius * math.cos(angle), radius * math.sin(angle))
	button:SetShown(ShiftwheelDB.minimapShown)
end

local function FollowCursor()
	local x, y = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local cursorX, cursorY = GetCursorPosition()
	ShiftwheelDB.minimapAngle = math.deg(math.atan2(cursorY / scale - y, cursorX / scale - x))
	ns.PlaceMinimapButton()
end

button:SetScript("OnDragStart", function(self)
	GameTooltip:Hide()
	self:SetScript("OnUpdate", FollowCursor)
end)
button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
button:SetScript("OnClick", function(_, mouseButton)
	if mouseButton == "RightButton" then ns.SetMoving(not ns.moving) else ns.ToggleOptions() end
end)
button:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("Shiftwheel")
	GameTooltip:AddLine(ns.L.MINIMAP_HINT, 1, 1, 1)
	GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)
