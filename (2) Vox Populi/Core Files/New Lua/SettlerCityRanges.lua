-- Show the combined working area of known nearby cities while a settler is selected.
local MAX_DISTANCE = 18
local STYLE = "SettlerCityRange"
local lastPlotIndex
local dirty = true

local function ClearRanges()
	if lastPlotIndex then
		Events.ClearHexHighlightStyle(STYLE)
		lastPlotIndex = nil
	end
end

local function HighlightCity(city, teamID, highlighted)
	for i = 0, city:GetNumCityPlots() - 1 do
		local plot = city:GetCityIndexPlot(i)
		if plot and not highlighted[plot:GetIndex()] and plot:IsRevealed(teamID, false) then
			highlighted[plot:GetIndex()] = true
			local hex = ToHexFromGrid({x = plot:GetX(), y = plot:GetY()})
			Events.SerialEventHexHighlight(hex, true, nil, STYLE)
		end
	end
end

local function ShowRanges(origin)
	local teamID = Game.GetActiveTeam()
	local x, y = origin:GetX(), origin:GetY()
	local highlighted = {}

	for playerID = 0, GameDefines.MAX_CIV_PLAYERS - 1 do
		local player = Players[playerID]
		if player:IsAlive() then
			for city in player:Cities() do
				if Map.PlotDistance(x, y, city:GetX(), city:GetY()) <= MAX_DISTANCE
					and city:Plot():IsRevealed(teamID, false) then
					HighlightCity(city, teamID, highlighted)
				end
			end
		end
	end
end

local function UpdateRanges()
	if IsGameCoreBusy() then
		return
	end
	ContextPtr:ClearUpdate()

	-- CanFound checks a specific tile. Keep the outline even on invalid sites.
	local unit = UI.GetHeadSelectedUnit()
	if not unit or unit:GetOwner() ~= Game.GetActivePlayer() or not unit:IsFound() or UI.IsCityScreenUp() then
		return ClearRanges()
	end

	local origin = unit:GetPlot()
	if not origin then
		return ClearRanges()
	end
	if dirty or lastPlotIndex ~= origin:GetIndex() then
		ClearRanges()
		lastPlotIndex = origin:GetIndex()
		dirty = false
		ShowRanges(origin)
	end
end

-- Coalesce selection and movement notifications and read game objects only when safe.
local function RequestUpdate()
	ContextPtr:SetUpdate(UpdateRanges)
end

local function InvalidateRanges()
	if lastPlotIndex and not dirty then
		dirty = true
		RequestUpdate()
	end
end

local function UpdateIfActive()
	if lastPlotIndex then
		RequestUpdate()
	end
end

Events.SequenceGameInitComplete.Add(RequestUpdate)
Events.UnitSelectionChanged.Add(RequestUpdate)
Events.UnitSelectionCleared.Add(RequestUpdate)
Events.SerialEventUnitInfoDirty.Add(RequestUpdate)
Events.LocalMachineUnitPositionChanged.Add(UpdateIfActive)
Events.SerialEventUnitTeleportedToHex.Add(UpdateIfActive)
Events.SerialEventUnitDestroyed.Add(UpdateIfActive)
Events.SerialEventEnterCityScreen.Add(ClearRanges)
Events.SerialEventExitCityScreen.Add(RequestUpdate)
Events.GameplaySetActivePlayer.Add(ClearRanges)
Events.HexFOWStateChanged.Add(InvalidateRanges)
Events.SerialEventCityCreated.Add(InvalidateRanges)
Events.SerialEventCityDestroyed.Add(InvalidateRanges)
Events.SerialEventCityCaptured.Add(InvalidateRanges)
