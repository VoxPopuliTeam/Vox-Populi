-------------------------------------------------
-- Multiplayer with the mods activated in the Mods menu
--
-- The engine turns Mods-menu mods off when a multiplayer room opens
-- (Modding.ActivateAllowedDLC) and again at the launch. The room screens call
-- ModdedMP.ActivateAllowedDLC instead, and the DLL keeps the mods through the
-- launch. Every player then plays with their own activated mods and DLC, so
-- they must be the same everywhere:
--
--   host -> players: PreGame game options, which the engine sends to everyone:
--     MODMP_MODS = number of mods; per mod (i = 1..n) MODMP_M<i>_G1..G6 = ID,
--     MODMP_M<i>_V = version, MODMP_M<i>_N1..N8 = start of the name,
--     MODMP_M<i>_P = place in the load order (0 if unknown);
--     MODMP_DLCS = number of DLC packages; MODMP_D<i>_G1..G6 = package ID.
--     A GUID is 32 hex digits, six numbers of up to 24 bits each.
--   player -> host: a chat line starting with CHAT_TAG, not shown in the chat:
--     "OK <hash>" after the player's own check passed, "?" from the host asks
--     everyone to send it again.
--
-- A player whose mods or DLC differ from the host's gets the list of
-- differences and leaves the room. The same mods must also load in the same
-- order: when two mods change the same data, the one loaded last wins. The
-- Mods menu puts the mods in one order on every computer (ModsMenu.lua); this
-- check catches a game where that did not happen.
-- The host cannot launch until every other human in the room has sent the
-- hash of the host's own list (mods, DLC and load order), so a player without
-- this check (no mods, or an older version) cannot be launched with.
-- Such a player sends nothing: after DROP_UNCHECKED seconds the host says so in
-- the room chat (which every version shows) and removes the player.
-- A game whose launch would drop the mods (the DLL cannot keep them: BIN_HOOKS
-- off or an unknown EXE) neither publishes nor confirms: it leaves the room.
-- The host's game also carries a short form of its list in the game browser
-- (LobbyValue), so the browser shows before joining whether the mods match.
-------------------------------------------------
ModdedMP = {};

local CHAT_TAG = "~MODMP~ ";
local NAME_INTS = 8;            -- 3 bytes each
local GUID_INTS = 6;
local WAIT_FOR_HOST = 20;       -- seconds before a host that publishes nothing counts as unmodded
local DROP_UNCHECKED = 20;      -- seconds before a player that sends nothing counts as having no check
local DROP_DELAY = 3;           -- full seconds between the chat notice and the removal
local POPUP_MAX = 255;          -- bytes of text that Events.FrontEndPopup shows; it cuts a longer text or shows none

local g_tConfirmed = {};        -- host: playerID -> hash the player sent
local g_fRoomTime = nil;        -- player: os.time() at room entry
local g_strSentHash = nil;      -- player: hash last sent to the host
local g_bLeaving = false;
local g_strLeaveText = nil;     -- player: leave on the next frame with this text
local g_bTickAdded = false;
local g_fnExit = nil;           -- player: the room's exit handler
local g_tWarned = {};           -- host: players already named as not confirmed
local g_tSeen = {};             -- host: playerID -> os.time() since it is in the room without a confirmation
local g_tDropAt = {};           -- host: playerID -> os.time() of the removal (false once removed)
local g_fNextHostCheck = 0;
local g_fNextPlayerCheck = 0;

-------------------------------------------------
-- Activated mods and active DLC of this machine
-------------------------------------------------
function ModdedMP.IsActive()
	return #Modding.GetActivatedMods() > 0;
end

local function NormalizeGuid(s)
	local hex = string.lower(tostring(s)):gsub("[^%x]", "");
	if #hex ~= 32 then
		return nil;
	end
	return hex;
end

local function FormatGuid(hex)
	return string.format("%s-%s-%s-%s-%s", hex:sub(1, 8), hex:sub(9, 12), hex:sub(13, 16), hex:sub(17, 20), hex:sub(21, 32));
end

-- Place of each activated mod in the load order ("<ID>:<version>" -> 1..n), or
-- nil if it cannot be known. GetActivatedMods does not list the mods in load
-- order; GetEnabledModsByActivationOrder does, and the enabled mods are the
-- activated ones after the Mods menu activated them.
local function LoadPlaces(tActivated)
	local tOrder = Modding.GetEnabledModsByActivationOrder();
	if #tOrder ~= #tActivated then
		return nil;
	end
	local tPlace = {};
	for i, v in ipairs(tOrder) do
		tPlace[(NormalizeGuid(v.ModID) or "") .. ":" .. v.Version] = i;
	end
	for _, v in ipairs(tActivated) do
		if tPlace[(NormalizeGuid(v.ID) or "") .. ":" .. v.Version] == nil then
			return nil;
		end
	end
	return tPlace;
end

local function LocalMods()
	local tMods = {};
	local tActivated = Modding.GetActivatedMods();
	local tPlace = LoadPlaces(tActivated) or {};
	for _, v in ipairs(tActivated) do
		local hex = NormalizeGuid(v.ID);
		if hex then
			local strName = Modding.GetModProperty(v.ID, v.Version, "Name") or "";
			table.insert(tMods, { ID = hex, Version = v.Version, Name = strName, Place = tPlace[hex .. ":" .. v.Version] or 0 });
		end
	end
	table.sort(tMods, function(a, b) return a.ID < b.ID; end);
	return tMods;
end

local function OrderKnown(tMods)
	for _, m in ipairs(tMods) do
		if m.Place == 0 then
			return false;
		end
	end
	return true;
end

-- The mods in load order
local function InLoadOrder(tMods)
	local t = {};
	for _, m in ipairs(tMods) do
		table.insert(t, m);
	end
	table.sort(t, function(a, b) return a.Place < b.Place; end);
	return t;
end

local function LocalDLC()
	local tDLC = {};
	for _, id in ipairs(ContentManager.GetAllPackageIDs()) do
		local hex = NormalizeGuid(id);
		if hex and ContentManager.IsActive(id, ContentType.GAMEPLAY) then
			table.insert(tDLC, { ID = hex, PackageID = id });
		end
	end
	table.sort(tDLC, function(a, b) return a.ID < b.ID; end);
	return tDLC;
end

-- Two 31-bit sums, exact in Lua's doubles
local function Hash(s)
	local a, b = 5381, 0;
	for i = 1, #s do
		local c = s:byte(i);
		a = (a * 33 + c) % 2147483647;
		b = (b * 31 + c * 7 + 1) % 2147483629;
	end
	return string.format("%08x%08x", a, b);
end

-- bOrder: include the load order (if known)
local function ListHash(tMods, tDLC, bOrder)
	local t = {};
	for _, m in ipairs(tMods) do
		table.insert(t, m.ID .. ":" .. m.Version);
	end
	table.insert(t, "|");
	for _, d in ipairs(tDLC) do
		table.insert(t, d.ID);
	end
	table.insert(t, "|");
	if bOrder and OrderKnown(tMods) then
		for _, m in ipairs(InLoadOrder(tMods)) do
			table.insert(t, m.ID);
		end
	else
		table.insert(t, "?");
	end
	return Hash(table.concat(t, ";"));
end

-------------------------------------------------
-- PreGame game options
-------------------------------------------------
local function GetOption(strName)
	local iValue = PreGame.GetGameOption(strName);
	if iValue == nil or iValue < 0 then
		return nil;
	end
	return iValue;
end

local function SetGuid(strPrefix, hex)
	for i = 1, GUID_INTS do
		PreGame.SetGameOption(strPrefix .. i, tonumber(hex:sub(i * 6 - 5, i * 6), 16));
	end
end

local function GetGuid(strPrefix)
	local t = {};
	for i = 1, GUID_INTS do
		local iValue = GetOption(strPrefix .. i);
		if iValue == nil then
			return nil;
		end
		table.insert(t, string.format(i < GUID_INTS and "%06x" or "%02x", iValue));
	end
	return table.concat(t);
end

local function SetName(strPrefix, strName)
	strName = strName:gsub("%[.-%]", ""):sub(1, NAME_INTS * 3);
	for i = 1, NAME_INTS do
		local b1, b2, b3 = strName:byte(i * 3 - 2, i * 3);
		PreGame.SetGameOption(strPrefix .. i, (b1 or 0) * 65536 + (b2 or 0) * 256 + (b3 or 0));
	end
end

local function GetName(strPrefix)
	local t = {};
	for i = 1, NAME_INTS do
		local iValue = GetOption(strPrefix .. i) or 0;
		for _, b in ipairs({ math.floor(iValue / 65536) % 256, math.floor(iValue / 256) % 256, iValue % 256 }) do
			if b == 0 then
				return table.concat(t);
			end
			table.insert(t, string.char(b));
		end
	end
	-- drop a cut UTF-8 sequence at the end
	return table.concat(t):gsub("[\192-\255][\128-\191]*$", "");
end

-- The host's list, or nil while the host has published none
local function HostList()
	local iMods = GetOption("MODMP_MODS");
	local iDLCs = GetOption("MODMP_DLCS");
	if iMods == nil or iDLCs == nil then
		return nil;
	end
	local tMods, tDLC = {}, {};
	for i = 1, iMods do
		local hex = GetGuid("MODMP_M" .. i .. "_G");
		if hex == nil then
			return nil;
		end
		table.insert(tMods, { ID = hex, Version = GetOption("MODMP_M" .. i .. "_V") or 0, Name = GetName("MODMP_M" .. i .. "_N"),
			Place = GetOption("MODMP_M" .. i .. "_P") or 0 });
	end
	for i = 1, iDLCs do
		local hex = GetGuid("MODMP_D" .. i .. "_G");
		if hex == nil then
			return nil;
		end
		table.insert(tDLC, { ID = hex });
	end
	return tMods, tDLC;
end

-------------------------------------------------
-- Game browser value
-------------------------------------------------
-- The host's game carries "<format>;<hash>;<number of mods>;<mods>" in the
-- game browser (LAN and Internet): hash = ListHash of the host's mods, DLC
-- and load order, mods = "<key>.<version>" per mod in load order, comma
-- separated, key = the first 8
-- hex digits of Hash(ID) (IDs made from a template often share their start
-- or end, so neither is used directly). The mods part
-- is left out if the value would be longer than LOBBY_MAX: a LAN game
-- answers the browser in one network packet of at most 1449 bytes, which
-- also carries the game name, map script path and DLC list (~1100 bytes at
-- most). Then the hash decides alone.
local LOBBY_FORMAT = "1";
local LOBBY_MAX = 300;
local LOBBY_KEY_DIGITS = 8;

local function LobbyModKey(hex)
	return Hash(hex):sub(1, LOBBY_KEY_DIGITS);
end

local function LobbyValue(tMods, tDLC)
	local tItems = {};
	for _, m in ipairs(InLoadOrder(tMods)) do
		table.insert(tItems, LobbyModKey(m.ID) .. "." .. m.Version);
	end
	local strHead = table.concat({ LOBBY_FORMAT, ListHash(tMods, tDLC, true), #tMods, "" }, ";");
	local strValue = strHead .. table.concat(tItems, ",");
	if #strValue > LOBBY_MAX then
		return strHead;
	end
	return strValue;
end

-------------------------------------------------
-- Room entry: keep the mods
-------------------------------------------------
-- Replaces Modding.ActivateAllowedDLC() in the room screens. With Mods-menu
-- mods active (the main menu's Multiplayer screen has already turned them off
-- otherwise), only makes PreGame allow every active DLC: a DLC change would
-- reload the game data without the mods.
function ModdedMP.ActivateAllowedDLC()
	if not ModdedMP.IsActive() then
		return Modding.ActivateAllowedDLC();
	end
	print("ModdedMP: " .. #Modding.GetActivatedMods() .. " mods active, DLC not changed");
	if Matchmaking.IsHost() or PreGame.IsHotSeatGame() then
		ModdedMP.AllowActiveDLC();
	end
	return false;
end

-- Host: PreGame allows exactly the active DLC. True if it changed anything.
function ModdedMP.AllowActiveDLC()
	local bChanged = false;
	local tActive = {};
	for _, d in ipairs(LocalDLC()) do
		tActive[d.ID] = true;
	end
	for _, id in ipairs(ContentManager.GetAllPackageIDs()) do
		local hex = NormalizeGuid(id);
		if hex then
			local bAllow = tActive[hex] == true;
			if PreGame.IsDLCAllowed(id) ~= bAllow then
				PreGame.SetDLCAllowed(id, bAllow);
				bChanged = true;
			end
		end
	end
	return bChanged;
end

-------------------------------------------------
-- Host
-------------------------------------------------
function ModdedMP.HostPublish()
	if not ModdedMP.IsActive() or not Matchmaking.IsHost() or PreGame.IsHotSeatGame() then
		return;
	end
	if ModdedMP.LeaveIfModsDrop() then
		return;
	end
	local tMods, tDLC = LocalMods(), LocalDLC();
	PreGame.SetGameOption("MODMP_LOBBY_MODS=" .. LobbyValue(tMods, tDLC), 0);
	local tOldMods, tOldDLC = HostList();
	local bChanged = ModdedMP.AllowActiveDLC();
	if tOldMods == nil or ListHash(tOldMods, tOldDLC, true) ~= ListHash(tMods, tDLC, true) then
		for i, m in ipairs(tMods) do
			SetGuid("MODMP_M" .. i .. "_G", m.ID);
			PreGame.SetGameOption("MODMP_M" .. i .. "_V", m.Version);
			SetName("MODMP_M" .. i .. "_N", m.Name);
			PreGame.SetGameOption("MODMP_M" .. i .. "_P", m.Place);
		end
		for i, d in ipairs(tDLC) do
			SetGuid("MODMP_D" .. i .. "_G", d.ID);
		end
		PreGame.SetGameOption("MODMP_MODS", #tMods);
		PreGame.SetGameOption("MODMP_DLCS", #tDLC);
		bChanged = true;
		print("ModdedMP: host published " .. #tMods .. " mods, " .. #tDLC .. " DLC, " .. ListHash(tMods, tDLC, true)
			.. (OrderKnown(tMods) and "" or " (load order unknown)"));
	end
	if bChanged then
		Network.BroadcastGameSettings();
		Network.SendChat(CHAT_TAG .. "?");
	end
end

-- The hash every player must send
local function HostHash()
	return ListHash(LocalMods(), LocalDLC(), true);
end

-- Host: may the game start? Also the players it still waits for.
function ModdedMP.CanLaunch()
	if not ModdedMP.IsActive() or not Matchmaking.IsHost() or PreGame.IsHotSeatGame() then
		return true, {};
	end
	local strHash = HostHash();
	local tWaiting = {};
	for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
		if i ~= Matchmaking.GetLocalID() and Network.IsPlayerConnected(i) then
			if g_tConfirmed[i] ~= strHash then
				table.insert(tWaiting, i);
			end
		end
	end
	return #tWaiting == 0, tWaiting;
end

function ModdedMP.OnPlayerDisconnected(playerID)
	g_tConfirmed[playerID] = nil;
	g_tWarned[playerID] = nil;
	g_tSeen[playerID] = nil;
	g_tDropAt[playerID] = nil;
end

local function PlayerName(playerID)
	for _, p in ipairs(Matchmaking.GetPlayerList() or {}) do
		if p.playerID == playerID then
			return p.playerName;
		end
	end
	return tostring(playerID);
end

-- Host, about once a second while the room is shown: a player that has sent
-- nothing (every player with this check confirms or leaves within seconds) is
-- told why in the room chat and removed, instead of holding the room.
local function HostTick()
	if not ModdedMP.IsActive() or not Matchmaking.IsHost() or PreGame.IsHotSeatGame()
		or PreGame.GameStarted() or ContextPtr:IsHidden() then
		return;
	end
	local fNow = os.time();
	if fNow < g_fNextHostCheck then
		return;
	end
	g_fNextHostCheck = fNow + 1;
	for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
		if i ~= Matchmaking.GetLocalID() and Network.IsPlayerConnected(i) and g_tConfirmed[i] == nil then
			g_tSeen[i] = g_tSeen[i] or fNow;
			if g_tDropAt[i] == nil and fNow - g_tSeen[i] > DROP_UNCHECKED then
				local strText = Locale.ConvertTextKey("TXT_KEY_MODMP_NO_CHECK", PlayerName(i));
				print("ModdedMP: player " .. i .. " sent no mod check in " .. DROP_UNCHECKED .. " s, removing: " .. strText);
				Network.SendChat(strText);
				g_tDropAt[i] = fNow + DROP_DELAY;
			elseif g_tDropAt[i] and fNow > g_tDropAt[i] then
				g_tDropAt[i] = false;
				print("ModdedMP: player " .. i .. " removed (no mod check)");
				Matchmaking.KickPlayer(i);
			end
		end
	end
end

-- Host: name a player that has not confirmed once, not on every update
function ModdedMP.ShouldWarn(playerID)
	if g_tWarned[playerID] then
		return false;
	end
	g_tWarned[playerID] = true;
	print("ModdedMP: launch held, player " .. playerID .. " has not confirmed the host's mods and DLC");
	return true;
end

-------------------------------------------------
-- Player
-------------------------------------------------
local function Describe(tMine, tTheirs, bMods)
	local tLines = {};
	local tByID = {};
	for _, v in ipairs(tTheirs) do
		tByID[v.ID] = v;
	end
	local tMineByID = {};
	for _, v in ipairs(tMine) do
		tMineByID[v.ID] = v;
		local h = tByID[v.ID];
		if h == nil then
			table.insert(tLines, Locale.ConvertTextKey(bMods and "TXT_KEY_MODMP_EXTRA_MOD" or "TXT_KEY_MODMP_EXTRA_DLC",
				bMods and (v.Name ~= "" and v.Name or FormatGuid(v.ID)) or ContentManager.GetPackageDescription(v.PackageID), v.Version or 0));
		elseif bMods and h.Version ~= v.Version then
			table.insert(tLines, Locale.ConvertTextKey("TXT_KEY_MODMP_OTHER_VERSION", v.Name, h.Version, v.Version));
		end
	end
	for _, h in ipairs(tTheirs) do
		if tMineByID[h.ID] == nil then
			local strName;
			if bMods then
				strName = h.Name ~= "" and h.Name or FormatGuid(h.ID);
			else
				strName = FormatGuid(h.ID);
				for _, id in ipairs(ContentManager.GetAllPackageIDs()) do
					if NormalizeGuid(id) == h.ID then
						strName = ContentManager.GetPackageDescription(id);
					end
				end
			end
			table.insert(tLines, Locale.ConvertTextKey(bMods and "TXT_KEY_MODMP_MISSING_MOD" or "TXT_KEY_MODMP_MISSING_DLC", strName, h.Version or 0));
		end
	end
	return tLines;
end

-- The same mods in another load order: log where each mod loads here and at
-- the host
local function LogOrder(tMine, tTheirs)
	local tByID = {};
	for _, v in ipairs(tTheirs) do
		tByID[v.ID] = v;
	end
	for _, v in ipairs(InLoadOrder(tMine)) do
		local h = tByID[v.ID];
		if h and h.Place ~= v.Place then
			print("ModdedMP: " .. v.Name .. " loads at place " .. v.Place .. ", at the host " .. h.Place);
		end
	end
end

-- The text for leaving because of the differences in tLines: as many lines as
-- the popup can show, then how many more there are.
local function MismatchText(tLines)
	local strText = Locale.ConvertTextKey("TXT_KEY_MODMP_MISMATCH") .. "[NEWLINE]";
	for i, strLine in ipairs(tLines) do
		local strMore = i < #tLines and "[NEWLINE]" .. Locale.ConvertTextKey("TXT_KEY_MODMP_MORE", #tLines - i) or "";
		if #strText + #"[NEWLINE]" + #strLine + #strMore > POPUP_MAX then
			return strText .. "[NEWLINE]" .. Locale.ConvertTextKey("TXT_KEY_MODMP_MORE", #tLines - i + 1);
		end
		strText = strText .. "[NEWLINE]" .. strLine;
	end
	return strText;
end

-- Player, about once a second while the room is shown: also notices a host that
-- publishes no mods, when nothing else changes in the room.
local function PlayerTick()
	if g_bLeaving or Matchmaking.IsHost() or PreGame.IsHotSeatGame() or ContextPtr:IsHidden() then
		return;
	end
	local fNow = os.time();
	if fNow < g_fNextPlayerCheck then
		return;
	end
	g_fNextPlayerCheck = fNow + 1;
	ModdedMP.CheckHost();
end

-- One per-frame handler for this screen: HostTick, PlayerTick and a pending leave (player)
local function AddTick()
	if g_bTickAdded then
		return;
	end
	g_bTickAdded = true;
	Events.LocalMachineAppUpdate.Add(function()
		HostTick();
		PlayerTick();
		if g_strLeaveText == nil then
			return;
		end
		local strLeave = g_strLeaveText;
		g_strLeaveText = nil;
		if g_fnExit then
			g_fnExit(); -- the room's own exit: leave the game and close the room
		else
			Matchmaking.LeaveMultiplayerGame();
		end
		Events.FrontEndPopup.CallImmediate(strLeave);
	end);
end

local function Leave(strText)
	if g_bLeaving then
		return;
	end
	g_bLeaving = true;
	print("ModdedMP: leaving: " .. strText);
	-- One frame later: the room may still be opening (JoiningRoom queues it and then closes itself),
	-- and closing it from inside that would bring the joining screen back, which re-enters the room.
	-- (Not ContextPtr:SetUpdate: the room's countdown code clears that.)
	g_strLeaveText = strText;
	AddTick();
end

-- Leaves the room if the launch would drop this game's mods (see
-- CvDllPreGame.cpp); true if it leaves.
function ModdedMP.LeaveIfModsDrop()
	if not ModdedMP.IsActive() or PreGame.GetGameOption("MODMP_CAN_KEEP") == 1 then
		return false;
	end
	Leave(Locale.ConvertTextKey("TXT_KEY_MODMP_CANNOT_KEEP"));
	return true;
end

-- Player (not host): compare with the host's list; leave on a difference.
function ModdedMP.CheckHost()
	if Matchmaking.IsHost() or PreGame.IsHotSeatGame() or g_bLeaving or ModdedMP.LeaveIfModsDrop() then
		return;
	end
	g_fRoomTime = g_fRoomTime or os.time();
	local tHostMods, tHostDLC = HostList();
	if tHostMods == nil then
		if os.time() - g_fRoomTime > WAIT_FOR_HOST then
			if ModdedMP.IsActive() then
				Leave(Locale.ConvertTextKey("TXT_KEY_MODMP_HOST_UNMODDED"));
			end
		end
		return;
	end
	local tMods, tDLC = LocalMods(), LocalDLC();
	-- The load order counts only if the host could publish it
	local strHash = ListHash(tMods, tDLC, OrderKnown(tHostMods));
	if strHash ~= ListHash(tHostMods, tHostDLC, true) then
		local tLines = Describe(tMods, tHostMods, true);
		for _, s in ipairs(Describe(tDLC, tHostDLC, false)) do
			table.insert(tLines, s);
		end
		if #tLines == 0 then
			-- Same mods, other load order. The remedy is the same whichever mods
			-- moved (and with one mod moved, all after it move), so the text gives
			-- only the remedy; the log has the places.
			LogOrder(tMods, tHostMods);
			print("ModdedMP: same mods as the host, other load order" .. (OrderKnown(tMods) and "" or " (own load order unknown)"));
			Leave(Locale.ConvertTextKey("TXT_KEY_MODMP_ORDER_MISMATCH"));
			return;
		end
		print("ModdedMP: differences from the host: " .. table.concat(tLines, " "));
		Leave(MismatchText(tLines));
		return;
	end
	-- Not to a running game: its host is out of the room and would see the line in the game's chat.
	if g_strSentHash ~= strHash and not PreGame.GameStarted() then
		g_strSentHash = strHash;
		Network.SendChat(CHAT_TAG .. "OK " .. strHash);
		print("ModdedMP: same mods and DLC as the host, " .. strHash);
	end
end

-- True once this room has decided to leave (until it is shown again)
function ModdedMP.IsLeaving()
	return g_bLeaving;
end

-- Room shown; fnExit leaves the game and closes the room
function ModdedMP.OnRoomShown(fnExit)
	g_fnExit = fnExit;
	g_fRoomTime = os.time();
	g_strSentHash = nil;
	g_bLeaving = false;
	g_tConfirmed = {};
	g_tWarned = {};
	g_tSeen = {};
	g_tDropAt = {};
	AddTick();
end

-------------------------------------------------
-- Chat: true if the line was ours (then it is not shown)
-------------------------------------------------
function ModdedMP.OnChat(fromPlayer, text)
	if type(text) ~= "string" or text:sub(1, #CHAT_TAG) ~= CHAT_TAG then
		return false;
	end
	local strBody = text:sub(#CHAT_TAG + 1);
	if strBody == "?" then
		if fromPlayer == Matchmaking.GetHostID() then
			g_strSentHash = nil;
			ModdedMP.CheckHost();
		end
	elseif Matchmaking.IsHost() then
		local strHash = strBody:match("^OK (%x+)$");
		if strHash then
			g_tConfirmed[fromPlayer] = strHash;
			print("ModdedMP: player " .. fromPlayer .. " confirmed " .. strHash .. (strHash == HostHash() and "" or " (differs)"));
		end
	end
	return true;
end

-------------------------------------------------
-- Game options summary: the mods the game runs
-------------------------------------------------
function ModdedMP.GetModsSummary()
	local tLines = {};
	for _, m in ipairs(LocalMods()) do
		table.insert(tLines, string.format("[ICON_BULLET] %s (v. %i)", m.Name, m.Version));
	end
	return tLines;
end

-------------------------------------------------
-- Game browser (Lobby.lua)
-------------------------------------------------
-- A listed game's value, "" if its host published none, or nil if this
-- game cannot read it (see CvDllPreGame.cpp)
local function ReadLobbyValue(serverID)
	local iLength = PreGame.GetGameOption("MODMP_LOBBY_READ=" .. serverID);
	if iLength == nil then
		return nil;
	end
	local t = {};
	for i = 0, math.ceil(iLength / 3) - 1 do
		local iValue = PreGame.GetGameOption("MODMP_LOBBY_BYTES=" .. i) or 0;
		table.insert(t, string.char(math.floor(iValue / 65536) % 256, math.floor(iValue / 256) % 256, iValue % 256));
	end
	return table.concat(t):sub(1, iLength);
end

-- The browser's Mods column for a listed game: { Caption, ToolTip, Sort,
-- Blocked }. Blocked: the room's check would send this player away, so
-- the browser does not offer to join.
function ModdedMP.LobbyCheck(serverID)
	local strValue = ReadLobbyValue(serverID);
	if strValue == "" then
		if ModdedMP.IsActive() then
			return { Caption = Locale.Lookup("TXT_KEY_MULTIPLAYER_LOBBY_NO"), ToolTip = Locale.Lookup("TXT_KEY_MODMP_HOST_UNMODDED"), Sort = 0, Blocked = true };
		end
		return { Caption = Locale.Lookup("TXT_KEY_MULTIPLAYER_LOBBY_NO"), ToolTip = "", Sort = 0, Blocked = false };
	end

	local strFormat, strHash, strCount, strItems = (strValue or ""):match("^([^;]*);(%x+);(%d+);(.*)$");
	if strFormat ~= LOBBY_FORMAT then
		-- This game cannot read it, or a later version wrote it: the room checks
		return { Caption = "?", ToolTip = Locale.Lookup("TXT_KEY_MODMP_LOBBY_UNKNOWN"), Sort = 1, Blocked = false };
	end

	local tMods, tDLC = LocalMods(), LocalDLC();
	-- A host whose load order is unknown publishes the hash without it, and the room then compares without it
	if strHash == ListHash(tMods, tDLC, true) or strHash == ListHash(tMods, tDLC, false) then
		return { Caption = Locale.Lookup("TXT_KEY_MODMP_LOBBY_MATCH"), ToolTip = Locale.Lookup("TXT_KEY_MODMP_LOBBY_MATCH_TT", #tMods), Sort = 3, Blocked = false };
	end

	local tLines = { Locale.Lookup("TXT_KEY_MODMP_LOBBY_DIFFER_TT") };
	local tHost = {};
	local tHostOrder = {};
	local iHostMods = 0;
	for strKey, strVersion in strItems:gmatch("(%x+)%.(%d+)") do
		tHost[strKey] = tonumber(strVersion);
		table.insert(tHostOrder, strKey);
		iHostMods = iHostMods + 1;
	end
	if iHostMods ~= tonumber(strCount) then
		table.insert(tLines, Locale.Lookup("TXT_KEY_MODMP_LOBBY_HOST_MODS", tonumber(strCount)));
	else
		local iMissing = iHostMods;
		local bModsDiffer = false;
		for _, m in ipairs(tMods) do
			local iHostVersion = tHost[LobbyModKey(m.ID)];
			if iHostVersion == nil then
				table.insert(tLines, Locale.Lookup("TXT_KEY_MODMP_EXTRA_MOD", m.Name, m.Version));
				bModsDiffer = true;
			else
				iMissing = iMissing - 1;
				if iHostVersion ~= m.Version then
					table.insert(tLines, Locale.Lookup("TXT_KEY_MODMP_OTHER_VERSION", m.Name, iHostVersion, m.Version));
					bModsDiffer = true;
				end
			end
		end
		if iMissing > 0 then
			table.insert(tLines, Locale.Lookup("TXT_KEY_MODMP_LOBBY_MISSING_MODS", iMissing));
		elseif not bModsDiffer then
			-- Same mods: their load order or the DLC differ
			local bOrderDiffers = false;
			for i, m in ipairs(InLoadOrder(tMods)) do
				if tHostOrder[i] ~= LobbyModKey(m.ID) then
					bOrderDiffers = true;
				end
			end
			table.insert(tLines, Locale.Lookup(bOrderDiffers and "TXT_KEY_MODMP_LOBBY_ORDER" or "TXT_KEY_MODMP_LOBBY_DLC"));
		end
	end
	return { Caption = Locale.Lookup("TXT_KEY_MODMP_LOBBY_DIFFER"), ToolTip = table.concat(tLines, "[NEWLINE]"), Sort = 2, Blocked = true };
end
