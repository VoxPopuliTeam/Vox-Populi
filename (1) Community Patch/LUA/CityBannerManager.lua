print("This is the modded CityBannerManager from Community Patch");

include("IconSupport");
include("InfoTooltipInclude");
include("CityStateStatusHelper");
include("VPUI_core");
include("CPK.lua");

local L = Locale.Lookup;

local IconHookupOrDefault = VP.IconHookupOrDefault;

local Color = CPK.Text.Color;
local Show = CPK.UI.Control.Show;
local Hide = CPK.UI.Control.Hide;
local Enable = CPK.UI.Control.Enable;
local Refresh = CPK.UI.Control.Refresh;
local ArgsEach = CPK.Args.Each;
local CustomModOptionEnabled = CPK.Misc.CustomModOptionEnabled;
local InstanceManager = CPK.UI.Control.Instance.Manager;

local WORLD_POSITION_OFFSET = {x = 0, y = 0, z = 35};

--- @enum FOWStates
local FOWStates = {
	UNEXPLORED = 0,
	EXPLORED = 1,
	VISIBLE = 2,
};

local MOD_BALANCE_VP = CustomModOptionEnabled("BALANCE_VP");
local NUM_CORPORATIONS = #GameInfo.Corporations;

local tMinorTraitTooltipKey = {
	[MinorCivTraitTypes.MINOR_CIV_TRAIT_CULTURED] = "TXT_KEY_CITY_STATE_CULTURED_TT_ANNEXED",
	[MinorCivTraitTypes.MINOR_CIV_TRAIT_MILITARISTIC] = "TXT_KEY_CITY_STATE_MILITARISTIC_NO_UU_TT_ANNEXED",
	[MinorCivTraitTypes.MINOR_CIV_TRAIT_MARITIME] = "TXT_KEY_CITY_STATE_MARITIME_TT_ANNEXED",
	[MinorCivTraitTypes.MINOR_CIV_TRAIT_MERCANTILE] = "TXT_KEY_CITY_STATE_MERCANTILE_TT_ANNEXED",
	[MinorCivTraitTypes.MINOR_CIV_TRAIT_RELIGIOUS] = "TXT_KEY_CITY_STATE_RELIGIOUS_TT_ANNEXED",
};

local tooltipInstance = {};
TTManager:GetTypeControlTable("CityBannerTooltip", tooltipInstance);

--- @type table<string, fun(pCity: City): string>
local tTooltipTextFunc = {
	BannerButton = GetCityBannerButtonTooltip,
	ReligiousIcon = GetReligionTooltip,
	ConnectedIcon = GetCityConnectionTooltip,
	IndustrialConnectedIcon = GetCityIndustrialConnectionTooltip,
	CityHasFranchise = GetCityFranchiseTooltip,
	UnhappyIcon = GetCityUnhappinessTooltip,
};

--- @param control Control Void1 and Void2 need to be set to PlayerID and CityID respectively
--- @return City | nil
local function GetCityFromControl(control)
	local pPlayer = Players[control:GetVoid1()];
	return pPlayer and pPlayer:GetCityByID(control:GetVoid2());
end

--- Handle the behavior when a city banner is clicked.
--- @param ePlayer PlayerId
--- @param iCityID CityId
local function OnBannerClick(ePlayer, iCityID)
	local pPlayer = Players[ePlayer];
	local pPlot = pPlayer:GetCityByID(iCityID):Plot();
	local eActivePlayer = Game.GetActivePlayer();

	-- Active player city
	if ePlayer == eActivePlayer then
		UI.DoSelectCityAtPlot(pPlot);

	-- Another player, which has been met
	elseif Teams[Game.GetActiveTeam()]:IsHasMet(pPlayer:GetTeam()) then
		if not pPlayer:IsMajorCiv() then
			UI.DoSelectCityAtPlot(pPlot);
		else
			-- Do nothing if it's not the active player's turn or the game is still processing
			if not Players[eActivePlayer]:IsTurnActive() or Game.IsProcessingMessages() then
				return;
			end

			if pPlayer:IsHuman() then
				Events.OpenPlayerDealScreenEvent(ePlayer);
			else
				UI.SetRepeatActionPlayer(ePlayer);
				UI.ChangeStartDiploRepeatCount(1);
				pPlayer:DoBeginDiploWithHuman();
			end
		end
	end
end

--- @param ePlayer PlayerId
--- @param iCityID CityId
local function InitCityRangeStrike(ePlayer, iCityID)
	assert(ePlayer == Game.GetActivePlayer(), "Leftover range strike button on other players");

	UI.ClearSelectionList();

	Events.InitCityRangeStrike(ePlayer, iCityID);
end

--- Shorthand to set tooltip callbacks for all controls
--- @param instance ControlInstance
local function SetupTooltipCallbacks(instance)
	for strControl, TooltipFunc in pairs(tTooltipTextFunc) do
		if instance[strControl] then
			instance[strControl]:SetToolTipType("CityBannerTooltip");
			instance[strControl]:SetToolTipCallback(function (control)
				local pCity = GetCityFromControl(control);
				if pCity then
					tooltipInstance.CityBannerTooltipText:SetText(TooltipFunc(pCity));
					tooltipInstance.CityBannerTooltipGrid:DoAutoSize();
				end
			end);
		end
	end
end

-- Always call SetBannerVisibility() after acquiring an instance.
-- That decides whether the banner's appearance needs to be updated.
local teamInstanceManager = InstanceManager.New({
	instance = "TeamCityBanner",
	onCreated = function (instance)
		instance.BannerButton:RegisterCallback(Mouse.eLClick, OnBannerClick);
		instance.CityRangeStrikeButton:RegisterCallback(Mouse.eLClick, InitCityRangeStrike);
		SetupTooltipCallbacks(instance);
	end,
	onAcquire = function (instance)
		Hide(instance.Anchor);
	end,
});

-- Always call SetBannerVisibility() after acquiring an instance.
-- That decides whether the banner's appearance needs to be updated.
local otherInstanceManager = InstanceManager.New({
	instance = "OtherCityBanner",
	onCreated = function (instance)
		instance.BannerButton:RegisterCallback(Mouse.eLClick, OnBannerClick);
		SetupTooltipCallbacks(instance);
	end,
	onAcquire = function (instance)
		Hide(instance.Anchor);
	end,
});

local svRangeStrikeInstanceManager = InstanceManager.New({
	instance = "SVRangeStrikeButton",
	onCreated = function (instance)
		instance.CityRangeStrikeButton:RegisterCallback(Mouse.eLClick, InitCityRangeStrike);
	end,
});

--- @class CityBanner
--- @field PlayerID PlayerId
--- @field CityID CityId
--- @field IsActiveTeam boolean
--- @field Instance ControlInstance
--- @field SVInstance ControlInstance
--- @field Hex Vector2

--- @type table<PlayerId, table<CityId, CityBanner>>
local g_cityBanners = {};
for ePlayer = 0, GameDefines.MAX_PLAYERS - 1 do
	g_cityBanners[ePlayer] = {};
end

--- Run Func for every city banner on the map
--- @param Func fun(banner: CityBanner)
local function ForEachCityBanner(Func)
	for ePlayer = 0, GameDefines.MAX_PLAYERS - 1 do
		for _, banner in pairs(g_cityBanners[ePlayer]) do
			Func(banner)
		end
	end
end

--- @param banner CityBanner
--- @return boolean
local function ShouldBannerBeActiveTeamVersion(banner)
	local eTeam = Players[banner.PlayerID]:GetTeam();
	if Players[Game.GetActivePlayer()]:IsObserver() then
		local eObserverUIOverridePlayer = Game:GetObserverUIOverridePlayer();
		if eObserverUIOverridePlayer == -1 then -- global observer mode
			return true;
		else
			return eTeam == Players[eObserverUIOverridePlayer]:GetTeam();
		end
	end

	return eTeam == Game.GetActiveTeam();
end

--- @param vColor Vector4
--- @param fAlpha number
--- @return Vector4 # The new color
local function GetColorWithAlpha(vColor, fAlpha)
	return {
		x = vColor.x,
		y = vColor.y,
		z = vColor.z,
		w = fAlpha,
	};
end

local function OpenProductionPopup(iCityID)
	-- Verify city exists
	if Players[Game.GetActivePlayer()]:GetCityByID(iCityID) then
		Events.SerialEventGameMessagePopup({
			Type = ButtonPopupTypes.BUTTONPOPUP_CHOOSEPRODUCTION,
			Data1 = iCityID,
			Data2 = -1,
			Data3 = -1,
			Option1 = false,
			Option2 = false,
		});
	end
end

--- Determine whether to show the Range Strike Button
--- @param pCity City?
--- @return boolean
local function ShouldShowRangeStrikeButton(pCity)
	if not pCity then
		return false;
	end

	if pCity:GetOwner() ~= Game.GetActivePlayer() then
		return false;
	end

	return pCity:CanRangeStrikeNow();
end

--- Show/hide the range strike icon
--- @param banner CityBanner
local function UpdateRangeStrikeButton(banner)
	local instance = banner.Instance;
	local svInstance = banner.SVInstance;
	local bHide = not ShouldShowRangeStrikeButton(Players[banner.PlayerID]:GetCityByID(banner.CityID));

	instance.CityRangeStrikeButton:SetHide(bHide);
	instance.CityRangeStrikeAnim:SetHide(bHide);
	if svInstance then
		svInstance.CityRangeStrikeButton:SetHide(bHide);
		svInstance.CityRangeStrikeAnim:SetHide(bHide);
	end
end

--- Refresh the health bar
--- @param banner CityBanner
--- @param iDamage integer
--- @param iMaxDamage integer
local function RefreshCityDamage(banner, iDamage, iMaxDamage)
	local iHealthPercent = 1 - (iDamage / iMaxDamage);
	local instance = banner.Instance;

	instance.CityBannerHealthBar:SetPercent(iHealthPercent);
	if iHealthPercent > 0.66 then
		instance.CityBannerHealthBar:SetFGColor(Color.Green:Vec4());
	elseif iHealthPercent > 0.33 then
		instance.CityBannerHealthBar:SetFGColor(Color.Yellow:Vec4());
	else
		instance.CityBannerHealthBar:SetFGColor(Color.Red:Vec4());
	end

	instance.CityBannerHealthBarBase:SetHide(iDamage == 0);
	instance.CityBannerHealthBar:SetHide(iDamage == 0);
end

--- Change the width of the banner based on the length of the city name
--- @param instance ControlInstance
local function ResizeBanner(instance)
	-- Just in case
	Refresh(instance.NameStack);

	local iWidth = instance.NameStack:GetSizeX();

	-- Only other teams' banners have this control
	if not instance.CityBannerBaseFrame then
		-- Active team banners are wider
		iWidth = iWidth + 60;
		instance.CityBannerBackgroundIcon:SetSizeX(iWidth);
		instance.CityBannerButtonGlow:SetSizeX(iWidth);
		instance.CityBannerButtonBase:SetSizeX(iWidth);
	else
		iWidth = iWidth + 10;
		instance.CityBannerBaseFrame:SetSizeX(iWidth);
	end

	instance.BannerButton:SetSizeX(iWidth);
	instance.CityBannerBackground:SetSizeX(iWidth);
	instance.CityBannerBackgroundHL:SetSizeX(iWidth);

	instance.BannerButton:ReprocessAnchoring();
	instance.NameStack:ReprocessAnchoring();
end

--- @param eMajor PlayerId
--- @param eMinor PlayerId
--- @param instance ControlInstance
--- @param vMinorColor Vector4
local function SetUpMinorMeter(eMajor, eMinor, instance, vMinorColor)
	-- If we're neutral, show the minor's own colors
	if GetCityStateStatusType(eMajor, eMinor) == "MINOR_FRIENDSHIP_STATUS_NEUTRAL" then
		Hide(instance.StatusIconBG);
		instance.StatusIcon:SetOffsetX(-5);
		instance.StatusIcon:SetColor(vMinorColor);
	else
		Show(instance.StatusIconBG);
		instance.StatusIcon:SetOffsetX(0);
		instance.StatusIcon:SetColor(Color.White:Vec4());
	end

	-- If influence is 0, don't bother showing the meter
	instance.StatusMeterFrame:SetHide(Players[eMinor]:GetMinorCivFriendshipWithMajor(eMajor) == 0);

	UpdateCityStateStatusUI(eMajor, eMinor, instance.PositiveStatusMeter, instance.NegativeStatusMeter, instance.StatusMeterMarker, instance.StatusIconBG);
end

--- Update banner to reflect latest city info.
--- Make sure this function is called immediately after a banner is unhidden.
--- @param banner CityBanner
local function RefreshCityBanner(banner)
	-- Skip if banner is hidden
	if banner.Instance.Anchor:IsHidden() then
		return;
	end

	-- This can be called out of order before the instances are swapped.
	-- Skipping the refresh for now; this should be called when swapping the instances anyway.
	if ShouldBannerBeActiveTeamVersion(banner) ~= banner.IsActiveTeam then
		return;
	end

	local pPlayer = Players[banner.PlayerID];
	local eActivePlayer = Game:GetActivePlayer();
	local bActivePlayer = (banner.PlayerID == eActivePlayer);
	local bMinor = pPlayer:IsMinorCiv();
	local pCity = pPlayer:GetCityByID(banner.CityID);

	assert(pCity);

	local bHasSpy = false;
	local bHasDiplomat = false;
	local strSpyName;
	local strSpyRank;
	for _, tSpy in ipairs(Players[eActivePlayer]:GetEspionageSpies()) do
		if tSpy.CityX == pCity:GetX() and tSpy.CityY == pCity:GetY() then
			if tSpy.IsDiplomat then
				bHasDiplomat = true;
			else
				bHasSpy = true;
			end
			strSpyName = L(tSpy.Name);
			strSpyRank = L(tSpy.Rank);
			break;
		end
	end

	-- Update colors
	local vColor1, vColor2 = pPlayer:GetPlayerColors();
	if bMinor then
		vColor1, vColor2 = vColor2, vColor1;
	end

	local vBackgroundColor = GetColorWithAlpha(vColor2, 0.7);
	local vTextColor = GetColorWithAlpha(vColor1, 1);
	local instance = banner.Instance;

	instance.CityBannerBackground:SetColor(vBackgroundColor);
	if banner.IsActiveTeam then
		instance.CityBannerBGLeftHL:SetColor(vBackgroundColor);
		instance.CityBannerBGRightHL:SetColor(vBackgroundColor);
		instance.CityBannerRightBackground:SetColor(vBackgroundColor);
		instance.CityBannerLeftBackground:SetColor(vBackgroundColor);
		instance.CityProductionName:SetColor(GetColorWithAlpha(vColor1, 200 / 255), 0);
	else
		instance.RightBackground:SetColor(vBackgroundColor);
		instance.LeftBackground:SetColor(vBackgroundColor);
	end

	instance.CityName:SetColor(vTextColor, 0);
	instance.CityName:SetColor(GetColorWithAlpha(Color.Black:Vec4(), 0.5), 1);
	instance.CityName:SetColor(GetColorWithAlpha(Color.White:Vec4(), 0.5), 2);

	-- Update name
	local strCityName = pCity:GetName();
	local strUpperCityName = Locale.ToUpper(strCityName);

	local bCapital = pCity:IsCapital();
	if bCapital then
		if bMinor then
			if pPlayer:IsMarried(eActivePlayer) then
				strUpperCityName = "[ICON_RES_MARRIAGE]" .. strUpperCityName;
			end
		else
			strUpperCityName = "[ICON_CAPITAL]" .. strUpperCityName;
		end
	end

	instance.CityName:SetText(strUpperCityName);

	instance.ReligiousIconContainer:SetHide(pCity:GetReligiousMajority() == ReligionTypes.NO_RELIGION);

	ResizeBanner(instance);

	-- Connected to capital?
	local bBlockaded = pCity:IsBlockaded();
	if banner.IsActiveTeam then
		if bCapital or bBlockaded then
			Hide(instance.ConnectedIcon, instance.IndustrialConnectedIcon);
		elseif pCity:IsIndustrialConnectedToCapital() then
			Show(instance.IndustrialConnectedIcon);
			Hide(instance.ConnectedIcon);
		elseif pCity:IsConnectedToCapital() then
			Show(instance.ConnectedIcon);
			Hide(instance.IndustrialConnectedIcon);
		else
			Hide(instance.ConnectedIcon, instance.IndustrialConnectedIcon);
		end
	end

	-- Blockaded
	local iSappedTurns = pCity:GetSappedTurns();
	instance.BlockadedIcon:SetHide(not bBlockaded or iSappedTurns > 0);
	instance.SappedIcon:SetHide(not bBlockaded or iSappedTurns <= 0);
	instance.SappedIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_SAPPED", pCity:GetSappedTurns());

	-- Being razed
	if pCity:IsRazing() then
		instance.RazingIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_BURNING", pCity:GetRazingTurns());
		Show(instance.RazingIcon);
	else
		Hide(instance.RazingIcon);
	end

	-- In resistance
	if pCity:IsResistance() then
		instance.ResistanceIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_RESISTANCE", pCity:GetResistanceTurns());
		Show(instance.ResistanceIcon);
	else
		Hide(instance.ResistanceIcon);
	end

	-- Puppet status
	local bPuppet = pCity:IsPuppet();
	instance.PuppetIcon:SetHide(not bPuppet);
	if bPuppet then
		if bActivePlayer then
			if pPlayer:MayNotAnnex() then
				instance.PuppetIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_PUPPET");
			else
				instance.PuppetIcon:SetToolTipString(L("TXT_KEY_CITY_PUPPET") .. "[NEWLINE][NEWLINE]" .. L("TXT_KEY_CITY_ANNEX_TT"));
			end
		else
			instance.PuppetIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_PUPPET_OTHER");
		end
	end

	-- Annexed City-States
	local pOriginalOwner = Players[pCity:GetOriginalOwner()];
	if pPlayer:IsAnnexedCityStatesGiveYields() and pOriginalOwner:IsMinorCiv() then
		local eMinorTrait = pOriginalOwner:GetMinorCivTrait();
		instance.CityStateIcon:LocalizeAndSetToolTip(tMinorTraitTooltipKey[eMinorTrait]);

		-- Special handling for militaristic
		if eMinorTrait == MinorCivTraitTypes.MINOR_CIV_TRAIT_MILITARISTIC then
			local eUniqueUnit = pOriginalOwner:GetMinorCivUniqueUnit();
			if eUniqueUnit ~= -1 then
				local kUnitInfo = GameInfo.Units[eUniqueUnit];
				local strPrereqTech = kUnitInfo.PrereqTech;
				if strPrereqTech then
					instance.CityStateIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_STATE_MILITARISTIC_TT_ANNEXED",
						kUnitInfo.Description, GameInfo.Technologies[strPrereqTech].Description);
				else
					instance.CityStateIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_STATE_MILITARISTIC_NO_PREREQ_TT_ANNEXED", kUnitInfo.Description);
				end
			end
		end

		Show(instance.CityStateIcon);
	else
		Hide(instance.CityStateIcon);
	end

	instance.OccupiedIcon:SetHide(pCity:IsNoOccupiedUnhappiness() or not pCity:IsOccupied());
	instance.CityIsMined:SetHide(not pCity:IsMined());

	-- Has office?
	local eCorporation = pPlayer:GetCorporation();
	local bHasCorporation = (eCorporation ~= CorporationTypes.NO_CORPORATION);
	instance.CityHasOffice:SetHide(not pCity:HasOffice());
	if bHasCorporation then
		local kCorporationInfo = GameInfo.Corporations[eCorporation];
		if pCity == Game.GetCorporationHeadquarters(eCorporation) then
			instance.CityHasOffice:LocalizeAndSetToolTip("TXT_KEY_CORPORATION_OFFICEHQ_TT_FULL",
				kCorporationInfo.Description, kCorporationInfo.Help, strCityName);
		elseif pCity:HasOffice() then
			instance.CityHasOffice:LocalizeAndSetToolTip("TXT_KEY_CORPORATION_OFFICE_TT_FULL",
				kCorporationInfo.Description, kCorporationInfo.BonusHelp, strCityName);
		else
			instance.CityHasOffice:SetToolTipString("");
		end
	end

	-- Has franchise?
	Hide(instance.CityHasFranchise);
	if Game.GetNumCorporationsFounded() > 1 then
		for eLoopCorporation = 0, NUM_CORPORATIONS - 1 do
			local eFounder = Game.GetCorporationFounder(eLoopCorporation);
			if eFounder ~= -1 and pCity:IsFranchised(eFounder) then
				Show(instance.CityHasFranchise);
				break;
			end
		end
	end

	instance.CityCanAirlift:SetHide(not pCity:CanAirlift());
	instance.CityCanSealift:SetHide(not pCity:CanSealift());
	instance.CityHasObstacle:SetHide(not pCity:IsBorderObstacleLand());

	if banner.IsActiveTeam then
		instance.CityIsAutomated:SetHide(not (pCity:IsProductionAutomated() and pPlayer:IsHuman() and not bPuppet));

		-- Unhappy?
		if MOD_BALANCE_VP then
			local iDelta = pCity:getHappinessDelta();
			instance.UnhappyIcon:SetHide(iDelta > 0);
			if iDelta < 0 then
				instance.UnhappyIcon:SetText("[ICON_HAPPINESS_3]");
			elseif iDelta == 0 then
				instance.UnhappyIcon:SetText("[ICON_HAPPINESS_NEUTRAL]");
			end
		end
	end

	instance.SpyIcon:SetHide(not bHasSpy);
	if bHasSpy then
		local strTextKey = "TXT_KEY_CITY_SPY_OTHER_CIV_TT";
		if bActivePlayer then
			strTextKey = "TXT_KEY_CITY_SPY_YOUR_CITY_TT";
		elseif bMinor then
			strTextKey = "TXT_KEY_CITY_SPY_CITY_STATE_TT";
		end
		instance.SpyIcon:LocalizeAndSetToolTip(strTextKey, strSpyRank, strSpyName, pCity:GetName());
	end

	instance.DiplomatIcon:SetHide(not bHasDiplomat);
	if bHasDiplomat then
		instance.DiplomatIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_DIPLOMAT_OTHER_CIV_TT", strSpyRank, strSpyName, pCity:GetName());
	end

	-- Update strength
	instance.CityStrength:SetText(math.floor(pCity:GetStrengthValue() / 100));
	local iCityDamage = pCity:GetDamage();
	local iCityMaxHP = pCity:GetMaxHitPoints();
	local iCityCurrentHP = iCityMaxHP - iCityDamage;
	local ttText = L("TXT_KEY_UPANEL_SET_HITPOINTS_TT", iCityCurrentHP, iCityMaxHP) .. "[NEWLINE]" .. L("TXT_KEY_CITYVIEW_CITY_COMB_STRENGTH_TT");
	local iRange, bIndirect = pCity:GetBombardRange();
	if bIndirect then
		ttText = ttText ..
			": [ICON_RANGE_STRENGTH] " ..
			pCity:GetStrengthValue(true) / 100 ..
			"[NEWLINE][ICON_RANGE_STRENGTH] " ..
			L("TXT_KEY_COMBAT_RANGE_HEADING3_TITLE") ..
			": " ..
			iRange ..
			"[NEWLINE][COLOR_POSITIVE_TEXT]" .. L("TXT_KEY_PROMOTION_INDIRECT_FIRE") .. "[ENDCOLOR]";
	else
		ttText = ttText ..
			": [ICON_RANGE_STRENGTH] " ..
			pCity:GetStrengthValue(true) / 100 ..
			"[NEWLINE][ICON_RANGE_STRENGTH] " ..
			L("TXT_KEY_COMBAT_RANGE_HEADING3_TITLE") ..
			": " ..
			iRange ..
			"[NEWLINE][COLOR_NEGATIVE_TEXT]" .. L("TXT_KEY_PROMOTION_INDIRECT_FIRE") .. "[ENDCOLOR]";
	end
	instance.CityStrength:SetToolTipString(ttText);

	UpdateRangeStrikeButton(banner);

	-- Update population
	local cityPopulation = math.floor(pCity:GetPopulation());
	instance.CityPopulation:SetText(cityPopulation);

	-- Update Growth Time
	if (instance.CityGrowth) then
		local cityGrowth = pCity:GetFoodTurnsLeft();

		if (pCity:GetYieldRateTimes100(YieldTypes.YIELD_FOOD) == 0) then
			cityGrowth = "-";
			instance.CityBannerRightBackground:LocalizeAndSetToolTip("TXT_KEY_CITY_STOPPED_GROWING_TT", strCityName, cityPopulation);
		elseif pCity:GetYieldRateTimes100(YieldTypes.YIELD_FOOD) < 0 then
			cityGrowth = "[COLOR_WARNING_TEXT]-[ENDCOLOR]";
			instance.CityBannerRightBackground:LocalizeAndSetToolTip("TXT_KEY_CITY_STARVING_TT", strCityName);
		else
			instance.CityBannerRightBackground:LocalizeAndSetToolTip("TXT_KEY_CITY_WILL_GROW_TT", strCityName, cityPopulation, cityPopulation + 1, cityGrowth);
		end

		instance.CityGrowth:SetText(cityGrowth);
	end

	-- Update Production Time
	if instance.BuildGrowth then
		local buildGrowth = "-";

		if (pCity:IsProduction() and not pCity:IsProductionProcess()) then
			if (pCity:GetYieldRateTimes100(YieldTypes.YIELD_PRODUCTION) > 0) then
				buildGrowth = pCity:GetProductionTurnsLeft();
			end
		end

		instance.BuildGrowth:SetText(buildGrowth);
	end

	-- Update Growth Meter
	if instance.GrowthBar then
		local iCurrentFood = pCity:GetFood();
		local iFoodNeeded = pCity:GrowthThreshold();
		local iFoodPerTurn = pCity:FoodDifference();
		local iCurrentFoodPlusThisTurn = iCurrentFood + iFoodPerTurn;

		local fGrowthProgressPercent = iCurrentFood / iFoodNeeded;
		local fGrowthProgressPlusThisTurnPercent = iCurrentFoodPlusThisTurn / iFoodNeeded;
		if (fGrowthProgressPlusThisTurnPercent > 1) then
			fGrowthProgressPlusThisTurnPercent = 1
		end

		instance.GrowthBar:SetPercent(fGrowthProgressPercent);
		instance.GrowthBarShadow:SetPercent(fGrowthProgressPlusThisTurnPercent);
	end

	-- Update Production Meter
	if instance.ProductionBar then
		local iCurrentProduction = pCity:GetProductionTimes100() / 100;
		local iProductionNeeded = pCity:GetProductionNeeded();
		local iProductionPerTurn = pCity:GetYieldRateTimes100(YieldTypes.YIELD_PRODUCTION) / 100;
		local iCurrentProductionPlusThisTurn = iCurrentProduction + iProductionPerTurn;

		local fProductionProgressPercent = iCurrentProduction / iProductionNeeded;
		local fProductionProgressPlusThisTurnPercent = iCurrentProductionPlusThisTurn / iProductionNeeded;
		if fProductionProgressPlusThisTurnPercent > 1 then
			fProductionProgressPlusThisTurnPercent = 1;
		end

		instance.ProductionBar:SetPercent(fProductionProgressPercent);
		instance.ProductionBarShadow:SetPercent(fProductionProgressPlusThisTurnPercent);
	end

	-- Update Production Name
	local cityProductionName = pCity:GetProductionNameKey();
	if cityProductionName == nil or string.len(cityProductionName) == 0 then
		cityProductionName = "TXT_KEY_PRODUCTION_NO_PRODUCTION";
	end
	if instance.CityProductionName then
		local convertedKey = L(cityProductionName);
		instance.CityProductionName:SetText(convertedKey);
		if instance.CityBannerLeftBackground then
			if pCity:IsProductionProcess() then
				local cityProductionProcess = pCity:GetProductionProcess();
				local tooltipString = GetHelpTextForProcess(cityProductionProcess);
				instance.CityBannerLeftBackground:SetToolTipString(tooltipString);
			else
				if cityProductionName == "TXT_KEY_PRODUCTION_NO_PRODUCTION" then
					instance.CityBannerLeftBackground:SetToolTipString(L("TXT_KEY_CITY_NOT_PRODUCING", strCityName));
				else
					local productionTurnsLeft = pCity:GetProductionTurnsLeft();
					local tooltipString;
					if productionTurnsLeft > 99 then
						tooltipString = L("TXT_KEY_CITY_CURRENTLY_PRODUCING_99PLUS_TT", strCityName, cityProductionName);
					else
						tooltipString = L("TXT_KEY_CITY_CURRENTLY_PRODUCING_TT", strCityName, cityProductionName, productionTurnsLeft);
					end
					instance.CityBannerLeftBackground:SetToolTipString(tooltipString);
				end
			end
		end
	end

	-- Update Production icon
	if instance.CityBannerProductionImage then
		local unitProduction = pCity:GetProductionUnit();
		local buildingProduction = pCity:GetProductionBuilding();
		local projectProduction = pCity:GetProductionProject();
		local processProduction = pCity:GetProductionProcess();

		if unitProduction ~= -1 then
			local portraitOffset, portraitAtlas = UI.GetUnitPortraitIcon(unitProduction, pCity:GetOwner());
			if IconHookupOrDefault(portraitOffset, 45, portraitAtlas, instance.CityBannerProductionImage) then
				instance.CityBannerProductionImage:SetHide(false);
			else
				instance.CityBannerProductionImage:SetHide(true);
			end
		elseif buildingProduction ~= -1 then
			local thisBuildingInfo = GameInfo.Buildings[buildingProduction];
			if IconHookupOrDefault(thisBuildingInfo.PortraitIndex, 45, thisBuildingInfo.IconAtlas, instance.CityBannerProductionImage) then
				instance.CityBannerProductionImage:SetHide(false);
			else
				instance.CityBannerProductionImage:SetHide(true);
			end
		elseif projectProduction ~= -1 then
			local thisProjectInfo = GameInfo.Projects[projectProduction];
			if IconHookupOrDefault(thisProjectInfo.PortraitIndex, 45, thisProjectInfo.IconAtlas, instance.CityBannerProductionImage) then
				instance.CityBannerProductionImage:SetHide(false);
			else
				instance.CityBannerProductionImage:SetHide(true);
			end
		elseif processProduction ~= -1 then
			local thisProcessInfo = GameInfo.Processes[processProduction];
			if IconHookupOrDefault(thisProcessInfo.PortraitIndex, 45, thisProcessInfo.IconAtlas, instance.CityBannerProductionImage) then
				instance.CityBannerProductionImage:SetHide(false);
			else
				instance.CityBannerProductionImage:SetHide(true);
			end
		else -- really should have an error texture
			instance.CityBannerProductionImage:SetHide(true);
		end

		if bActivePlayer then
			instance.CityBannerProductionButton:RegisterCallback(Mouse.eLClick, OpenProductionPopup);
			instance.CityBannerProductionButton:SetVoid1(pCity:GetID());
			Enable(instance.BannerButton);
		end
	end

	-- This is another player's banner instance
	if (instance.MinorIndicator and instance.StatusIcon) then
		instance.StatusIcon:SetColor(vTextColor);
		local civType = pPlayer:GetCivilizationType();
		local civInfo = GameInfo.Civilizations[civType];

		if (bMinor) then
			SetUpMinorMeter(eActivePlayer, banner.PlayerID, instance, vTextColor);

			-- minor trait icon
			instance.StatusIcon:SetTexture(GameInfo.MinorCivTraits
				[GameInfo.MinorCivilizations[pPlayer:GetMinorCivType()].MinorCivTrait].TraitIcon);
			instance.StatusIcon:SetTextureOffsetVal(0, 0);
		else
			IconHookupOrDefault(civInfo.PortraitIndex, 32, civInfo.AlphaIconAtlas, instance.StatusIcon);
			instance.StatusIcon:SetOffsetX(0);
			instance.StatusIconBG:SetHide(true);
			instance.StatusMeterFrame:SetHide(true);
		end

		if (pOriginalOwner:IsMinorCiv()) then
			local _, originalColor = pOriginalOwner:GetPlayerColors();
			originalColor.w = 1;

			civType = pOriginalOwner:GetCivilizationType();
			civInfo = GameInfo.Civilizations[civType];
			IconHookupOrDefault(civInfo.PortraitIndex, 32, civInfo.AlphaIconAtlas, instance.MinorIndicator);

			instance.MinorIndicator:SetColor(originalColor);
			instance.MinorIndicator:SetHide(false);
		else
			instance.MinorIndicator:SetHide(true);
		end

		Refresh(instance.NameStack);
	end

	-- Refresh the damage bar too
	RefreshCityDamage(banner, iCityDamage, iCityMaxHP);

	Refresh(instance.NameStack, instance.IconsStack);
end

--- @param control Control
--- @param banner CityBanner
local function SetVoidValuesForControl(control, banner)
	control:SetVoid1(banner.PlayerID);
	control:SetVoid2(banner.CityID);
end

--- Shorthand to set void values (PlayerID, CityID) for all controls
--- @param instance ControlInstance
--- @param banner CityBanner
local function SetupVoidValues(instance, banner)
	-- Reuse tTooltipTextFunc here; the tooltip callbacks are the primary reason of using void values
	for strControl in pairs(tTooltipTextFunc) do
		if instance[strControl] then
			SetVoidValuesForControl(instance[strControl], banner);
		end
	end
end

--- Get a new instance from the respective instance manager depending on the active state.<br>
--- `banner.IsActiveTeam` must be finalized before calling this.
--- @param banner CityBanner
--- @return ControlInstance
local function GetNewBannerInstance(banner)
	local instanceManager = banner.IsActiveTeam and teamInstanceManager or otherInstanceManager;
	local instance = instanceManager:Acquire(Controls.CityBanners);
	local vWorld = HexToWorld(banner.Hex);

	SetupVoidValues(instance, banner);

	if banner.IsActiveTeam then
		SetVoidValuesForControl(instance.CityRangeStrikeButton, banner);

		local svInstance = svRangeStrikeInstanceManager:Acquire(Controls.StrategicViewStrikeButtons);
		svInstance.Anchor:SetWorldPosition(vWorld);
		SetVoidValuesForControl(svInstance.CityRangeStrikeButton, banner);
		banner.SVInstance = svInstance;
	end

	instance.Anchor:SetWorldPosition(VecAdd(vWorld, WORLD_POSITION_OFFSET));

	return instance;
end

--- Helper to set the visibility of a banner and refresh it if it was previously hidden
--- @param banner CityBanner
--- @param bVisible boolean
local function SetBannerVisibility(banner, bVisible)
	local bWasHidden = banner.Instance.Anchor:IsHidden();
	banner.Instance.Anchor:SetHide(not bVisible);

	if bVisible and bWasHidden then
		RefreshCityBanner(banner);
	end
end

--- Check the banner to see if it needs to be rebuilt (active player change)
--- @param banner CityBanner
local function CheckCityBannerRebuild(banner)
	local bWasActive = banner.IsActiveTeam;
	banner.IsActiveTeam = ShouldBannerBeActiveTeamVersion(banner);

	-- Nothing to do here
	if bWasActive == banner.IsActiveTeam then
		return;
	end

	local bWasHidden = banner.Instance.Anchor:IsHidden();
	-- print("Rebuilding banner for player: " .. tostring(banner.playerID) .. " city: " .. tostring(banner.cityID) .. " from active = " .. tostring(banner.IsActiveType) .. " to active = " .. tostring(bWantActive));

	if banner.IsActiveTeam then
		-- Release the old one
		otherInstanceManager:Recycle(banner.Instance);
	else
		-- Release the old one
		teamInstanceManager:Recycle(banner.Instance);

		if banner.SVInstance then
			svRangeStrikeInstanceManager:Recycle(banner.SVInstance);
			banner.SVInstance = nil;
		end
	end

	-- Create the new banner
	banner.Instance = GetNewBannerInstance(banner);

	-- Keep the hidden state.
	-- RefreshCityBanner() is called inside the function if the banner is shown.
	SetBannerVisibility(banner, not bWasHidden);
end

--- City is destroyed or captured, remove the banner
--- @param ePlayer PlayerId
--- @param iCityID CityId
local function RemoveBanner(_, ePlayer, iCityID)
	local banner = g_cityBanners[ePlayer][iCityID];
	if not banner then
		return;
	end

	if teamInstanceManager:HasInstance(banner.Instance) then
		teamInstanceManager:Recycle(banner.Instance);
	else
		otherInstanceManager:Recycle(banner.Instance);
	end

	if banner.SVInstance then
		svRangeStrikeInstanceManager:Recycle(banner.SVInstance);
		banner.SVInstance = nil;
	end

	g_cityBanners[ePlayer][iCityID] = nil;
end

Events.SerialEventCityCaptured.Add(RemoveBanner);
Events.SerialEventCityDestroyed.Add(RemoveBanner);

Events.SerialEventCitySetDamage.Add(function (ePlayer, iCityID, iDamage)
	local banner = g_cityBanners[ePlayer][iCityID];
	if not banner then
		return;
	end

	-- It is possible that the city is gone (an owner change deletes the city) by now, but the banner still exists as messages are played back.
	-- Get the max hit points from the city, but if it is not there get the global max as a dummy.
	local pCity = Players[ePlayer]:GetCityByID(iCityID);
	local iMaxHitPoints = pCity and pCity:GetMaxHitPoints() or GameDefines.MAX_CITY_HIT_POINTS;
	RefreshCityDamage(banner, iDamage, iMaxHitPoints);
end);

Events.SerialEventCityInfoDirty.Add(function ()
	-- Check all banners for need of update
	ForEachCityBanner(RefreshCityBanner);
end);

Events.SpecificCityInfoDirty.Add(function (ePlayer, iCityID, eUpdateType)
	if eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_BANNER or
	eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_ENEMY_IN_RANGE or
	eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_GARRISON then
		local banner = g_cityBanners[ePlayer][iCityID];
		if not banner then
			return;
		end

		if eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_ENEMY_IN_RANGE then
			UpdateRangeStrikeButton(banner);
		else
			RefreshCityBanner(banner);
		end
	end
end);

Events.HexFOWStateChanged.Add(function (vHex, eFow, bWholeMap)
	if bWholeMap then
		ForEachCityBanner(function (banner)
			SetBannerVisibility(banner, eFow ~= FOWStates.UNEXPLORED);
		end);
		return;
	end

	local pPlot = Map.GetPlot(ToGridFromHex(vHex.x, vHex.y));
	local pCity = pPlot and pPlot:GetPlotCity();
	if not pCity then
		return;
	end

	local banner = g_cityBanners[pCity:GetOwner()][pCity:GetID()];
	if not banner then
		return;
	end

	SetBannerVisibility(banner, eFow ~= FOWStates.UNEXPLORED);
end);

Events.InitCityRangeStrike.Add(function (ePlayer, iCityID)
	assert(ePlayer == Game.GetActivePlayer(), "City range strike initialized for non-active player");

	local pPlayer = Players[ePlayer];
	local pCity = pPlayer:GetCityByID(iCityID);

	UI.SelectCity(pCity);
	UI.SetInterfaceMode(InterfaceModeTypes.INTERFACEMODE_CITY_RANGE_ATTACK);
end);

Events.InterfaceModeChanged.Add(function (_, eNewInterface)
	local bDisabled = (eNewInterface ~= InterfaceModeTypes.INTERFACEMODE_SELECTION);
	ForEachCityBanner(function (banner)
		banner.Instance.BannerButton:SetDisabled(bDisabled);
		banner.Instance.BannerButton:EnableToolTip(not bDisabled);
	end);
end);

Events.StrategicViewStateChanged.Add(function (bStrategicView, bCityBanners)
	local bShowBanners = bCityBanners or not bStrategicView;
	Controls.CityBanners:SetHide(not bShowBanners);
	Controls.StrategicViewStrikeButtons:SetHide(bShowBanners);
end);

-- 'Active' (local human) player has changed
Events.GameplaySetActivePlayer.Add(function ()
	-- Check all banners for need of update
	ForEachCityBanner(CheckCityBannerRebuild);
end);

-- The active player's turn has begun; make sure their range strike icons are correct
Events.ActivePlayerTurnStart.Add(function ()
	local eActivePlayer = Game.GetActivePlayer();
	for _, banner in pairs(g_cityBanners[eActivePlayer]) do
		UpdateRangeStrikeButton(banner);
	end
end);

--- Initialize a city banner when a city is created. This is called for all cities, including those that are not on the active team.
--- @param vHex Vector2
--- @param ePlayer PlayerId
--- @param iCityID CityId
--- @param eFow FOWStates
local function InitCityBanner(vHex, ePlayer, iCityID, _, _, _, _, _, eFow)
	if g_cityBanners[ePlayer][iCityID] then
		return;
	end

	local banner = {
		PlayerID = ePlayer,
		CityID = iCityID,
		Hex = vHex,
	};

	banner.IsActiveTeam = ShouldBannerBeActiveTeamVersion(banner);
	banner.Instance = GetNewBannerInstance(banner);

	g_cityBanners[ePlayer][iCityID] = banner;

	-- Hide the banner if the city plot has not been explored.
	-- RefreshCityBanner() is called inside the function if the banner is shown.
	SetBannerVisibility(banner, eFow ~= FOWStates.UNEXPLORED);
end

-- Initialize banner on city creation
Events.SerialEventCityCreated.Add(InitCityBanner);

-- Initialize all city banners on hot load
if ContextPtr:IsHotLoad() then
	for ePlayer, pPlayer in pairs(Players) do
		if pPlayer:IsAlive() then
			for pCity in pPlayer:Cities() do
				InitCityBanner(ToHexFromGrid(Vector2(pCity:GetX(), pCity:GetY())), ePlayer, pCity:GetID(), nil, nil, nil, nil, nil, pCity:Plot():GetActiveFogOfWarMode());
			end
		end
	end
end
