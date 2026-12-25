----------------------------------------------------
-- Mods Menu
----------------------------------------------------
include( "InstanceManager" );


g_InstanceManager = InstanceManager:new( "ModInstance", "Label", Controls.ModsStack );

--------------------------------------------------
-- CP: one load order on every machine
--------------------------------------------------
-- The game activates mods in the order of their rows in the mods database (cache\Civ5ModsDatabase.db), which is the order in which
-- this machine first saw each mod; its own sort by dependencies does not change that reliably. Two players with the same mods can
-- therefore load them in different orders, and two mods that change the same data then give each player different data.
-- Number the rows in one order instead: the enabled mods first (only their order matters, and it then depends only on them, which the
-- host and the players share), a mod that others depend on or refer to before them, otherwise by name, mod ID and version (with a new
-- install of VP this is the order the game already uses, so nothing changes); then the mods that are not enabled, by name.
-- Returns true if the game would now activate the enabled mods in another order.
local function Before(a, b) -- byte order, the same on every machine
	for i = 1, math.min(#a, #b) do
		local x, y = string.byte(a, i), string.byte(b, i);
		if x ~= y then return x < y; end
	end
	return #a < #b;
end
local function ModBefore(a, b)
	if a.Name ~= b.Name then return Before(a.Name, b.Name); end
	if a.ID ~= b.ID then return Before(a.ID, b.ID); end
	return a.Version < b.Version;
end
-- tMods: { Enabled, Name, ID, Version, After = { mods to number first } } -> the same mods in one order
local function OneOrder(tMods)
	local tOrder, tPlaced = {}, {};
	while #tOrder < #tMods do
		local kNext, bNextReady;
		for _, kMod in ipairs(tMods) do
			if not tPlaced[kMod] then
				local bReady = true;
				for _, kOther in ipairs(kMod.After) do
					if not tPlaced[kOther] then bReady = false; break; end
				end
				-- enabled first; then ready (mods that depend on each other: by name); then by name
				local bTake = not kNext;
				if kNext then
					if kMod.Enabled ~= kNext.Enabled then bTake = kMod.Enabled;
					elseif bReady ~= bNextReady then bTake = bReady;
					else bTake = ModBefore(kMod, kNext); end
				end
				if bTake then kNext, bNextReady = kMod, bReady; end
			end
		end
		tPlaced[kNext] = true;
		table.insert(tOrder, kNext);
	end
	return tOrder;
end
local function ActivationOrder()
	local tIDs = {};
	for _, v in ipairs(Modding.GetEnabledModsByActivationOrder()) do
		table.insert(tIDs, string.lower(v.ModID) .. ":" .. tostring(v.Version));
	end
	return table.concat(tIDs, ",");
end
local function NumberModsInOneOrder()
	local strBefore = ActivationOrder();
	local folder;
	for row in DB.Query("PRAGMA database_list") do
		if not folder and row.file and row.file ~= "" then
			folder = string.match(row.file, "^(.*[\\/])[^\\/]+$");
		end
	end
	if not folder then
		print("Mod load order: no database folder, order left as it is");
		return false;
	end
	local function Run(sql) for _ in DB.Query(sql) do end end
	Run("ATTACH DATABASE '" .. string.gsub(folder .. "Civ5ModsDatabase.db", "'", "''") .. "' AS ModOrder");
	local tMods, tByID = {}, {};
	for row in DB.Query("SELECT m.RowID, m.ModID, m.Version, m.Enabled, p.Value AS Name FROM ModOrder.Mods m LEFT JOIN ModOrder.ModProperties p ON p.ModID = m.ModID AND p.Version = m.Version AND p.Name = 'Name' ORDER BY m.RowID") do
		local kMod = { RowID = row.RowID, ID = string.lower(row.ModID), Version = tonumber(row.Version) or 0, Enabled = (row.Enabled == 1 or row.Enabled == true), Name = tostring(row.Name or ""), After = {} };
		table.insert(tMods, kMod);
		tByID[kMod.ID] = tByID[kMod.ID] or {};
		table.insert(tByID[kMod.ID], kMod);
	end
	-- Type 2 = Dependencies, 1 = References (-1 = Blocks: no order)
	for row in DB.Query("SELECT ModID, Version, RelModId FROM ModOrder.ModRelationships WHERE Type = 1 OR Type = 2") do
		for _, kMod in ipairs(tByID[string.lower(row.ModID)] or {}) do
			if kMod.Enabled and kMod.Version == (tonumber(row.Version) or 0) then
				for _, kOther in ipairs(tByID[string.lower(row.RelModId)] or {}) do
					if kOther.Enabled then table.insert(kMod.After, kOther); end
				end
			end
		end
	end
	local tOrder = OneOrder(tMods);
	local bMoved, bOrderChanged = false, false;
	for i, kMod in ipairs(tOrder) do
		if kMod ~= tMods[i] then bMoved = true; end
	end
	if bMoved then
		Run("BEGIN");
		Run("UPDATE ModOrder.Mods SET RowID = RowID + 1000000");
		for i, kMod in ipairs(tOrder) do
			Run(string.format("UPDATE ModOrder.Mods SET RowID = %d WHERE RowID = %d", i, kMod.RowID + 1000000));
		end
		Run("COMMIT");
		-- A failed COMMIT (the game holds the database) raises no error here: roll back what is left, then check the rows
		Run("ROLLBACK");
		local i, bSaved = 0, true;
		for row in DB.Query("SELECT RowID, ModID, Version FROM ModOrder.Mods ORDER BY RowID") do
			i = i + 1;
			local kMod = tOrder[i];
			if not kMod or row.RowID ~= i or string.lower(row.ModID) ~= kMod.ID or (tonumber(row.Version) or 0) ~= kMod.Version then bSaved = false; end
		end
		bSaved = bSaved and i == #tOrder;
		bOrderChanged = bSaved and ActivationOrder() ~= strBefore;
		print(string.format("Mod load order: %d mods numbered again: %s, activation order changed: %s", #tOrder, bSaved and "saved" or "NOT saved", tostring(bOrderChanged)));
	end
	Run("DETACH DATABASE ModOrder");
	return bOrderChanged;
end


--------------------------------------------------
-- Navigation Routines (Installed,Online,Back)
--------------------------------------------------
function NavigateBack()
	UIManager:SetUICursor( 1 );
	Modding.DeactivateMods();
	UIManager:DequeuePopup( ContextPtr );
	UIManager:SetUICursor( 0 );
	
	Events.SystemUpdateUI( SystemUpdateUIType.RestoreUI, "ModsBrowserReset" );
end

----------------------------------------------------
-- UI Event Handlers
----------------------------------------------------
function OnSinglePlayerClick()
	UIManager:QueuePopup( Controls.ModdingSinglePlayer, PopupPriority.ModdingSinglePlayer );
end
Controls.SinglePlayerButton:RegisterCallback(Mouse.eLClick, OnSinglePlayerClick);
----------------------------------------------------
function OnMultiPlayerClick()
	UIManager:QueuePopup( Controls.ModdingMultiplayer, PopupPriority.ModMultiplayerSelectScreen );
end
Controls.MultiPlayerButton:RegisterCallback(Mouse.eLClick, OnMultiPlayerClick);
----------------------------------------------------------------------
Controls.BackButton:RegisterCallback(Mouse.eLClick, NavigateBack);


--------------------------------------------------
-- Show/Hide Handler
--------------------------------------------------
ContextPtr:SetShowHideHandler(function(isHiding)
	if(not isHiding) then
		-- CP: if the mods were activated in another order than the one every machine uses, activate them again in that order (once)
		local bOk, bMoved = pcall(NumberModsInOneOrder);
		if not bOk then
			print("Mod load order: " .. tostring(bMoved));
			pcall(function() for _ in DB.Query("ROLLBACK") do end end);
			pcall(function() for _ in DB.Query("DETACH DATABASE ModOrder") do end end);
		elseif bMoved then
			-- ActivateEnabledMods does nothing while mods are active: switch them off first (as the Back button does)
			UIManager:SetUICursor( 1 );
			Modding.DeactivateMods();
			Modding.ActivateEnabledMods();
			UIManager:SetUICursor( 0 );
			Events.SystemUpdateUI( SystemUpdateUIType.RestoreUI, "ModsMenu" );
		end
		local supportsSinglePlayer = Modding.AllEnabledModsContainPropertyValue("SupportsSinglePlayer", 1);
		local supportsMultiplayer = Modding.AllEnabledModsContainPropertyValue("SupportsMultiplayer", 1);
		
		Controls.SinglePlayerButton:SetDisabled(not supportsSinglePlayer);
		-- CP: not if the launch would drop the mods (see ModdedMultiplayer.lua)
		local keepsMods = PreGame.GetGameOption("MODMP_CAN_KEEP") == 1;
		Controls.MultiPlayerButton:SetDisabled(not supportsMultiplayer or not keepsMods);
		Controls.MultiPlayerButton:SetToolTipString(keepsMods and "" or Locale.ConvertTextKey("TXT_KEY_MODMP_CANNOT_KEEP"));
		
		--if(supportsSinglePlayer and not supportsMultiplayer) then
			--OnSinglePlayerClick();
		--elseif(supportsMultiplayer and not supportsSinglePlayer) then
			--OnMultiPlayerClick();
		--end
		
		g_InstanceManager:ResetInstances();
		
		local mods = Modding.GetEnabledModsByActivationOrder();
		
		if(#mods == 0) then
			Controls.ModsInUseLabel:SetHide(true);
		else
			Controls.ModsInUseLabel:SetHide(false);
			for _,v in ipairs(mods) do
				local displayName = Modding.GetModProperty(v.ModID, v.Version, "Name");
				local displayNameVersion = string.format("[ICON_BULLET] %s (v. %i)", displayName, v.Version);			
				local listing = g_InstanceManager:GetInstance();
				listing.Label:SetText(displayNameVersion);
				listing.Label:SetToolTipString(displayNameVersion);
			end
		end
	end
end);
--------------------------------------------------
-- Input Handler
--------------------------------------------------
ContextPtr:SetInputHandler( function(uiMsg, wParam)

	if uiMsg == KeyEvents.KeyDown then
		if wParam == Keys.VK_ESCAPE then
			NavigateBack();
		end
	end

	return true;
end);

-- Multiplayer with these mods: see ModdedMultiplayer.lua
