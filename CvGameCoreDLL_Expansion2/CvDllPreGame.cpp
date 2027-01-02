/*	-------------------------------------------------------------------------------------------------------
	© 1991-2012 Take-Two Interactive Software and its subsidiaries.  Developed by Firaxis Games.  
	Sid Meier's Civilization V, Civ, Civilization, 2K Games, Firaxis Games, Take-Two Interactive Software 
	and their respective logos are all trademarks of Take-Two interactive Software, Inc.  
	All other marks and trademarks are the property of their respective owners.  
	All rights reserved. 
	------------------------------------------------------------------------------------------------------- */
#include "CvGameCoreDLLPCH.h"
#include "CvDllPreGame.h"
#include "CvDllContext.h"
#include "CvDllDlcPackageInfo.h"
#include "CvDllWorldInfo.h"
#include "CvPreGame.h"
#include "Exe/CvExe.h"

namespace
{
// The front end has no game Lua, so ModdedMultiplayer.lua reaches the DLL
// through these PreGame game option names. They are never stored, so never
// sent to other players.
//   GetGameOption("MODMP_CAN_KEEP"): 1 if this game keeps its Mods-menu mods
//     through a multiplayer launch, else 0
//   SetGameOption("MODMP_LOBBY_MODS=<value>", 0): the host publishes value
//   GetGameOption("MODMP_LOBBY_READ=<serverID>"): reads that listed game's
//     value, gives its length (0: none); nil if this EXE cannot
//   GetGameOption("MODMP_LOBBY_BYTES=<i>"): bytes 3i .. 3i+2 of the value
//     last read, as b1 * 65536 + b2 * 256 + b3 (0 past the end)
const char CAN_KEEP_MODS[] = "MODMP_CAN_KEEP";
const char LOBBY_MODS_PUBLISH[] = "MODMP_LOBBY_MODS=";
const char LOBBY_MODS_READ[] = "MODMP_LOBBY_READ=";
const char LOBBY_MODS_BYTES[] = "MODMP_LOBBY_BYTES=";

std::string s_strLobbyModsRead;

// The text after szPrefix, or NULL if szName does not start with it
const char* AfterPrefix(const char* szName, const char* szPrefix, size_t uiPrefixLength)
{
	if (szName == NULL || strncmp(szName, szPrefix, uiPrefixLength) != 0)
	{
		return NULL;
	}

	return szName + uiPrefixLength;
}

//! True if szName is one of the names above; then bResult and iValue are
//! the answer.
bool GetModdedMPOption(const char* szName, int& iValue, bool& bResult)
{
	if (szName != NULL && strcmp(szName, CAN_KEEP_MODS) == 0)
	{
		iValue = Exe::CanKeepModsAtLaunch() == Exe::REASON_OK ? 1 : 0;
		bResult = true;
		return true;
	}

	const char* szServerID = AfterPrefix(szName, LOBBY_MODS_READ, _countof(LOBBY_MODS_READ) - 1);

	if (szServerID != NULL)
	{
		bResult = Exe::TryReadLobbyMods(strtol(szServerID, NULL, 10), s_strLobbyModsRead) == Exe::REASON_OK;
		iValue = static_cast<int>(s_strLobbyModsRead.size());
		return true;
	}

	const char* szIndex = AfterPrefix(szName, LOBBY_MODS_BYTES, _countof(LOBBY_MODS_BYTES) - 1);

	if (szIndex != NULL)
	{
		const size_t uiFirst = static_cast<size_t>(strtoul(szIndex, NULL, 10)) * 3;
		iValue = 0;

		for (size_t ui = uiFirst; ui < uiFirst + 3; ++ui)
		{
			const BYTE byChar = ui < s_strLobbyModsRead.size() ? static_cast<BYTE>(s_strLobbyModsRead[ui]) : 0;
			iValue = iValue * 256 + byChar;
		}

		bResult = true;
		return true;
	}

	return false;
}
} // namespace

CvDllPreGame::CvDllPreGame()
{
}
//------------------------------------------------------------------------------
CvDllPreGame::~CvDllPreGame()
{
}
//------------------------------------------------------------------------------
void* CvDllPreGame::QueryInterface(GUID guidInterface)
{
	if(guidInterface == ICvUnknown::GetInterfaceId() ||
		guidInterface == ICvPreGame1::GetInterfaceId() ||
		guidInterface == ICvPreGame2::GetInterfaceId())
	{
		return this;
	}

	return NULL;
}
//------------------------------------------------------------------------------
void CvDllPreGame::Destroy()
{
	Exe::OnPreGameDestroy(_ReturnAddress());
	delete this;
}
//------------------------------------------------------------------------------
void CvDllPreGame::operator delete(void* p)
{
	CvDllGameContext::Free(p);
}
//------------------------------------------------------------------------------
void* CvDllPreGame::operator new(size_t bytes)
{
	return CvDllGameContext::Allocate(bytes);
}
//------------------------------------------------------------------------------
PlayerTypes CvDllPreGame::activePlayer()
{
	return CvPreGame::activePlayer();
}
//------------------------------------------------------------------------------
int CvDllPreGame::advancedStartPoints()
{
	return -1;
}
//------------------------------------------------------------------------------
bool CvDllPreGame::autorun()
{
	return CvPreGame::autorun();
}
//------------------------------------------------------------------------------
float CvDllPreGame::autorunTurnDelay()
{
	return CvPreGame::autorunTurnDelay();
}
//------------------------------------------------------------------------------
int CvDllPreGame::autorunTurnLimit()
{
	return CvPreGame::autorunTurnLimit();
}
//------------------------------------------------------------------------------
CalendarTypes CvDllPreGame::calendar()
{
	return CvPreGame::calendar();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::canReadyLocalPlayer()
{
	return CvPreGame::canReadyLocalPlayer();
}
//------------------------------------------------------------------------------
CvString CvDllPreGame::civilizationAdjective(PlayerTypes p)
{
	return CvPreGame::civilizationAdjective(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::civilizationAdjectiveKey(PlayerTypes p)
{
	return CvPreGame::civilizationAdjectiveKey(p);
}
//------------------------------------------------------------------------------
CvString CvDllPreGame::civilizationDescription(PlayerTypes p)
{
	return CvPreGame::civilizationDescription(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::civilizationDescriptionKey(PlayerTypes p)
{
	return CvPreGame::civilizationDescriptionKey(p);
}
//------------------------------------------------------------------------------
CivilizationTypes CvDllPreGame::civilization(PlayerTypes p)
{
	return CvPreGame::civilization(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::civilizationPassword(PlayerTypes p)
{
	return CvPreGame::civilizationPassword(p);
}
//------------------------------------------------------------------------------
CvString CvDllPreGame::civilizationShortDescription(PlayerTypes p)
{
	return CvPreGame::civilizationShortDescription(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::civilizationShortDescriptionKey(PlayerTypes p)
{
	return CvPreGame::civilizationShortDescriptionKey(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::civilizationKey(PlayerTypes p)
{
	Exe::OnPreGameCivilizationKey(_ReturnAddress());
	return CvPreGame::civilizationKey(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::civilizationKeyAvailable(PlayerTypes p)
{
	return CvPreGame::civilizationKeyAvailable(p);
}
//------------------------------------------------------------------------------
const GUID CvDllPreGame:: civilizationKeyPackageID(PlayerTypes p)
{
	return CvPreGame:: civilizationKeyPackageID(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::clearDLCAllowed()
{
	CvPreGame::clearDLCAllowed();
}
//------------------------------------------------------------------------------
ClimateTypes CvDllPreGame::climate()
{
	return CvPreGame::climate();
}
//------------------------------------------------------------------------------
void CvDllPreGame::closeAllSlots()
{
	CvPreGame::closeAllSlots();
}
//------------------------------------------------------------------------------
void CvDllPreGame::closeInactiveSlots()
{
	CvPreGame::closeInactiveSlots();
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::emailAddress(PlayerTypes p)
{
	return CvPreGame::emailAddress(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::emailAddress()
{
	return CvPreGame::emailAddress();
}
//------------------------------------------------------------------------------
float CvDllPreGame::endTurnTimerLength()
{
	return CvPreGame::endTurnTimerLength();
}
//------------------------------------------------------------------------------
EraTypes CvDllPreGame::era()
{
	return CvPreGame::era();
}
//------------------------------------------------------------------------------
PlayerTypes CvDllPreGame::findPlayerByNickname(const char* const name)
{
	return CvPreGame::findPlayerByNickname(name);
}
//------------------------------------------------------------------------------
GameMode CvDllPreGame::gameMode()
{
	return CvPreGame::gameMode();
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::gameName()
{
	return CvPreGame::gameName();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::gameStarted()
{
	return CvPreGame::gameStarted();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::GetGameOption(const char* szOptionName, int& iValue)
{
	bool bResult = false;

	if (GetModdedMPOption(szOptionName, iValue, bResult))
	{
		return bResult;
	}

	return CvPreGame::GetGameOption(szOptionName, iValue);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::GetGameOption(GameOptionTypes eOption, int& iValue)
{
	return CvPreGame::GetGameOption(eOption, iValue);
}
//------------------------------------------------------------------------------
uint CvDllPreGame::GetGameOptionCount()
{
	return CvPreGame::GetGameOptions().size();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::GetGameOption(uint uiIndex, char* szOptionNameBuffer, uint nOptionNameBufferSize, int& iValue)
{
	const std::vector<CvPreGame::CustomOption>& kOptions = CvPreGame::GetGameOptions();
	if(uiIndex < kOptions.size())
	{
		size_t nSourceBufferSize = 0;
		const char* pszSourceBuffer = kOptions[uiIndex].GetName(nSourceBufferSize);
		if(nOptionNameBufferSize > nSourceBufferSize)
		{
			strcpy_s(szOptionNameBuffer, nOptionNameBufferSize, pszSourceBuffer);
			iValue = kOptions[uiIndex].GetValue();
			return true;
		}
	}
	return false;
}
//------------------------------------------------------------------------------
uint CvDllPreGame::GetMapOptionCount()
{
	return CvPreGame::GetMapOptions().size();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::GetMapOption(uint uiIndex, char* szOptionNameBuffer, uint nOptionNameBufferSize, int& iValue)
{
	const std::vector<CvPreGame::CustomOption>& kOptions = CvPreGame::GetMapOptions();
	if(uiIndex < kOptions.size())
	{
		size_t nSourceBufferSize = 0;
		const char* pszSourceBuffer = kOptions[uiIndex].GetName(nSourceBufferSize);
		if(nOptionNameBufferSize > nSourceBufferSize)
		{
			strcpy_s(szOptionNameBuffer, nOptionNameBufferSize, pszSourceBuffer);
			iValue = kOptions[uiIndex].GetValue();
			return true;
		}
	}
	return false;
}
//------------------------------------------------------------------------------
bool CvDllPreGame::GetMapOption(const char* szOptionName, int& iValue)
{
	return CvPreGame::GetMapOption(szOptionName, iValue);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::GetPersistSettings()
{
	return CvPreGame::GetPersistSettings();
}
//------------------------------------------------------------------------------
GameSpeedTypes CvDllPreGame::gameSpeed()
{
	return CvPreGame::gameSpeed();
}
//------------------------------------------------------------------------------
int CvDllPreGame::gameTurn()
{
	return CvPreGame::gameTurn();
}
//------------------------------------------------------------------------------
GameTypes CvDllPreGame::gameType()
{
	return CvPreGame::gameType();
}
//------------------------------------------------------------------------------
GameStartTypes CvDllPreGame::gameStartType()
{
	return CvPreGame::gameStartType();
}
//------------------------------------------------------------------------------
HandicapTypes CvDllPreGame::handicap(PlayerTypes p)
{
	return CvPreGame::handicap(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isDLCAllowed(const GUID& kDLCID)
{
	return CvPreGame::isDLCAllowed(kDLCID);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isDLCAvailable(PlayerTypes p, const GUID& kDLCID)
{
	return CvPreGame::isDLCAvailable(p, kDLCID);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isEarthMap()
{
	//This function is no longer used, it only exists for interface compatibility.
	return false;
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isHotSeat()
{
	return CvPreGame::isHotSeat();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isHotSeatGame()
{
	return CvPreGame::isHotSeatGame();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isHuman(PlayerTypes p)
{
	return CvPreGame::isHuman(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isInternetGame()
{
	return CvPreGame::isInternetGame();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isMinorCiv(PlayerTypes p)
{
	return CvPreGame::isMinorCiv(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isNetworkMultiplayerGame()
{
	return CvPreGame::isNetworkMultiplayerGame();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isPitBoss()
{
	return CvPreGame::isPitBoss();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isPlayable(PlayerTypes p)
{
	return CvPreGame::isPlayable(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isPlayByEmail()
{
	return CvPreGame::isPlayByEmail();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isReady(PlayerTypes p)
{
	return CvPreGame::isReady(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isVictory(VictoryTypes v)
{
	return CvPreGame::isVictory(v);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isWBMapScript()
{
	return CvPreGame::isWBMapScript();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isWhiteFlag(PlayerTypes p)
{
	return CvPreGame::isWhiteFlag(p);
}
//------------------------------------------------------------------------------
LeaderHeadTypes CvDllPreGame::leaderHead(PlayerTypes p)
{
	return CvPreGame::leaderHead(p);
}
//------------------------------------------------------------------------------
CvString CvDllPreGame::leaderName(PlayerTypes p)
{
	return CvPreGame::leaderName(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::leaderNameKey(PlayerTypes p)
{
	return CvPreGame::leaderNameKey(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::leaderKey(PlayerTypes p)
{
	return CvPreGame::leaderKey(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::leaderKeyAvailable(PlayerTypes p)
{
	return CvPreGame::leaderKeyAvailable(p);
}
//------------------------------------------------------------------------------
const GUID CvDllPreGame::leaderKeyPackageID(PlayerTypes p)
{
	return CvPreGame::leaderKeyPackageID(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::loadFileName()
{
	Exe::OnPreGameLoadFileName(_ReturnAddress());
	return CvPreGame::loadFileName();
}
//------------------------------------------------------------------------------
void CvDllPreGame::loadFromIni(FIGameIniParser& iniParser)
{
	CvPreGame::loadFromIni(iniParser);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::mapNoPlayers()
{
	return CvPreGame::mapNoPlayers();
}
//------------------------------------------------------------------------------
unsigned int CvDllPreGame::mapRandomSeed()
{
	return CvPreGame::mapRandomSeed();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::loadWBScenario()
{
	return CvPreGame::loadWBScenario();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::overrideScenarioHandicap()
{
	return CvPreGame::overrideScenarioHandicap();
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::mapScriptName()
{
	return CvPreGame::mapScriptName();
}
//------------------------------------------------------------------------------
int CvDllPreGame::maxCityElimination()
{
	return CvPreGame::maxCityElimination();
}
//------------------------------------------------------------------------------
int CvDllPreGame::maxTurns()
{
	return CvPreGame::maxTurns();
}
//------------------------------------------------------------------------------
MinorCivTypes CvDllPreGame::minorCivType(PlayerTypes p)
{
	return CvPreGame::minorCivType(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::multiplayerAIEnabled()
{
	return CvPreGame::multiplayerAIEnabled();
}
//------------------------------------------------------------------------------
int CvDllPreGame::netID(PlayerTypes p)
{
	return CvPreGame::netID(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::nickname(PlayerTypes p)
{
	return CvPreGame::nickname(p);
}
//------------------------------------------------------------------------------
const CvString CvDllPreGame::nicknameDisplayed(PlayerTypes p)
{
	return CvPreGame::nicknameDisplayed(p);
}
//------------------------------------------------------------------------------
int CvDllPreGame::numMinorCivs()
{
	return CvPreGame::numMinorCivs();
}
//------------------------------------------------------------------------------
PlayerColorTypes CvDllPreGame::playerColor(PlayerTypes p)
{
	return CvPreGame::playerColor(p);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::privateGame()
{
	return CvPreGame::privateGame();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::quickCombat()
{
	return CvPreGame::quickCombat();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::quickMovement()
{
	return CvPreGame::quickMovement();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::quickstart()
{
	return CvPreGame::quickstart();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::randomWorldSize()
{
	return CvPreGame::randomWorldSize();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::randomMapScript()
{
	return CvPreGame::randomMapScript();
}
//------------------------------------------------------------------------------
void CvDllPreGame::read(FDataStream& loadFrom, bool bReadVersion)
{
	CvPreGame::read(loadFrom, bReadVersion);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::readPlayerSlotInfo(FDataStream& loadFrom, bool bReadVersion)
{
	return CvPreGame::readPlayerSlotInfo(loadFrom, bReadVersion);
}
//------------------------------------------------------------------------------
void CvDllPreGame::resetGame()
{
	CvPreGame::resetGame();
}
//------------------------------------------------------------------------------
void CvDllPreGame::ResetGameOptions()
{
	CvPreGame::ResetGameOptions();
}
//------------------------------------------------------------------------------
void CvDllPreGame::ResetMapOptions()
{
	CvPreGame::ResetMapOptions();
}
//------------------------------------------------------------------------------
void CvDllPreGame::resetPlayer(PlayerTypes p)
{
	CvPreGame::resetPlayer(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::resetPlayers()
{
	CvPreGame::resetPlayers();
}
//------------------------------------------------------------------------------
void CvDllPreGame::resetSlots()
{
	CvPreGame::resetSlots();
}
//------------------------------------------------------------------------------
void CvDllPreGame::restoreSlots()
{
	CvPreGame::restoreSlots();
}
//------------------------------------------------------------------------------
void CvDllPreGame::saveSlots()
{
	CvPreGame::saveSlots();
}
//------------------------------------------------------------------------------
SeaLevelTypes CvDllPreGame::seaLevel()
{
	return CvPreGame::seaLevel();
}
//------------------------------------------------------------------------------
void CvDllPreGame::setActivePlayer(PlayerTypes p)
{
	CvPreGame::setActivePlayer(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setAdminPassword(const CvString& p)
{
	CvPreGame::setAdminPassword(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setAdvancedStartPoints(int a)
{
	// Disabled
}
//------------------------------------------------------------------------------
void CvDllPreGame::setAlias(const CvString& a)
{
	CvPreGame::setAlias(a);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setAutorun(bool isAutoStart)
{
	CvPreGame::setAutorun(isAutoStart);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setAutorunTurnDelay(float turnDelay)
{
	CvPreGame::setAutorunTurnDelay(turnDelay);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setAutorunTurnLimit(int turnLimit)
{
	CvPreGame::setAutorunTurnLimit(turnLimit);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setBandwidth(BandwidthType b)
{
	CvPreGame::setBandwidth(b);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setBandwidth(const CvString& b)
{
	CvPreGame::setBandwidth(b);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCalendar(CalendarTypes c)
{
	CvPreGame::setCalendar(c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCalendar(const CvString& c)
{
	CvPreGame::setCalendar(c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilization(PlayerTypes p, CivilizationTypes c)
{
	CvPreGame::setCivilization(p, c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilizationAdjective(PlayerTypes p, const CvString& a)
{
	CvPreGame::setCivilizationAdjective(p, a);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilizationDescription(PlayerTypes p, const CvString& d)
{
	CvPreGame::setCivilizationDescription(p, d);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilizationPassword(PlayerTypes p, const CvString& pwd)
{
	CvPreGame::setCivilizationPassword(p, pwd);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilizationShortDescription(PlayerTypes p, const CvString& d)
{
	CvPreGame::setCivilizationShortDescription(p, d);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilizationKey(PlayerTypes p, const CvString& d)
{
	CvPreGame::setCivilizationKey(p, d);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCivilizationKeyPackageID(PlayerTypes p, const GUID& kKey)
{
	CvPreGame::setCivilizationKeyPackageID(p, kKey);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setClimate(ClimateTypes c)
{
	CvPreGame::setClimate(c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setClimate(const CvString& c)
{
	CvPreGame::setClimate(c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setCustomWorldSize(int iWidth, int iHeight, int iPlayers, int iMinorCivs)
{
	CvPreGame::setCustomWorldSize(iWidth, iHeight, iPlayers, iMinorCivs);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setDLCAllowed(const GUID& kDLCID, bool bState)
{
	CvPreGame::setDLCAllowed(kDLCID, bState);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setEarthMap(bool bIsEarthMap)
{
	//This function is no longer used, it only exists for interface compatibility.
}
//------------------------------------------------------------------------------
void CvDllPreGame::setEmailAddress(PlayerTypes p, const CvString& a)
{
	CvPreGame::setEmailAddress(p, a);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setEmailAddress(const CvString& a)
{
	CvPreGame::setEmailAddress(a);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setEndTurnTimerLength(float f)
{
	CvPreGame::setEndTurnTimerLength(f);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setEra(EraTypes e)
{
	CvPreGame::setEra(e);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setEra(const CvString& e)
{
	CvPreGame::setEra(e);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameMode(GameMode g)
{
	CvPreGame::setGameMode(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameName(const CvString& g)
{
	CvPreGame::setGameName(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameSpeed(GameSpeedTypes g)
{
	CvPreGame::setGameSpeed(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameSpeed(const CvString& g)
{
	CvPreGame::setGameSpeed(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameStarted(bool bStarted)
{
	CvPreGame::setGameStarted(bStarted);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameTurn(int turn)
{
	CvPreGame::setGameTurn(turn);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::SetGameOption(const char* szOptionName, int iValue)
{
	const char* szLobbyMods = AfterPrefix(szOptionName, LOBBY_MODS_PUBLISH, _countof(LOBBY_MODS_PUBLISH) - 1);

	if (szLobbyMods != NULL)
	{
		return Exe::TryPublishLobbyMods(szLobbyMods) == Exe::REASON_OK;
	}

	return CvPreGame::SetGameOption(szOptionName, iValue);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::SetGameOption(GameOptionTypes eOption, int iValue)
{
	return CvPreGame::SetGameOption(eOption, iValue);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameType(GameTypes g)
{
	CvPreGame::setGameType(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameType(GameTypes g, GameStartTypes eStartType)
{
	CvPreGame::setGameType(g, eStartType);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameType(const CvString& g)
{
	CvPreGame::setGameType(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameStartType(GameStartTypes g)
{
	CvPreGame::setGameStartType(g);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setGameUpdateTime(int updateTime)
{
	CvPreGame::setGameUpdateTime(updateTime);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setHandicap(PlayerTypes p, HandicapTypes h)
{
	CvPreGame::setHandicap(p, h);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setInternetGame(bool isInternetGame)
{
	CvPreGame::setInternetGame(isInternetGame);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setLeaderHead(PlayerTypes p, LeaderHeadTypes l)
{
	CvPreGame::setLeaderHead(p, l);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setLeaderName(PlayerTypes p, const CvString& n)
{
	CvPreGame::setLeaderName(p, n);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setLeaderKey(PlayerTypes p, const CvString& n)
{
	CvPreGame::setLeaderKey(p, n);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setLeaderKeyPackageID(PlayerTypes p, const GUID& n)
{
	CvPreGame::setLeaderKeyPackageID(p, n);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setLoadFileName(const CvString& fileName)
{
	CvPreGame::setLoadFileName(fileName);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMapNoPlayers(bool p)
{
	CvPreGame::setMapNoPlayers(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMapRandomSeed(unsigned int newSeed)
{
	CvPreGame::setMapRandomSeed(newSeed);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setLoadWBScenario(bool b)
{
	CvPreGame::setLoadWBScenario(b);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setOverrideScenarioHandicap(bool b)
{
	CvPreGame::setOverrideScenarioHandicap(b);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMapScriptName(const CvString& s)
{
	CvPreGame::setMapScriptName(s);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::SetMapOption(const char* szOptionName, int iValue)
{
	return CvPreGame::SetMapOption(szOptionName, iValue);
}
//------------------------------------------------------------------------------
//bool CvDllPreGame::SetMapOptions(const std::vector<CustomOption>& mapOptions)
//{
//	CvPreGame::SetMapOptions();
//}
//------------------------------------------------------------------------------
void CvDllPreGame::setMaxCityElimination(int m)
{
	CvPreGame::setMaxCityElimination(m);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMaxTurns(int maxTurns)
{
	CvPreGame::setMaxTurns(maxTurns);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMinorCivType(PlayerTypes p, MinorCivTypes m)
{
	CvPreGame::setMinorCivType(p, m);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMinorCiv(PlayerTypes p, bool isMinor)
{
	CvPreGame::setMinorCiv(p, isMinor);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setMultiplayerAIEnabled(bool isEnabled)
{
	CvPreGame::setMultiplayerAIEnabled(isEnabled);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setNetID(PlayerTypes p, int id)
{
	CvPreGame::setNetID(p, id);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setNickname(PlayerTypes p, const CvString& n)
{
	CvPreGame::setNickname(p, n);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setNumMinorCivs(int n)
{
	CvPreGame::setNumMinorCivs(n);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setPersistSettings(bool bPersist)
{
	CvPreGame::setPersistSettings(bPersist);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setPlayable(PlayerTypes p, bool playable)
{
	CvPreGame::setPlayable(p, playable);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setPlayerColor(PlayerTypes p, PlayerColorTypes c)
{
	CvPreGame::setPlayerColor(p, c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setPrivateGame(bool isPrivateGame)
{
	CvPreGame::setPrivateGame(isPrivateGame);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setQuickCombat(bool isQuickCombat)
{
	CvPreGame::setQuickCombat(isQuickCombat);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setQuickMovement(bool isQuickMovement)
{
	CvPreGame::setQuickMovement(isQuickMovement);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setQuickHandicap(HandicapTypes h)
{
	CvPreGame::setQuickHandicap(h);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setQuickHandicap(const CvString& h)
{
	CvPreGame::setQuickHandicap(h);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setQuickstart(bool isQuickStart)
{
	CvPreGame::setQuickstart(isQuickStart);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setRandomWorldSize(bool isRandomWorldSize)
{
	CvPreGame::setRandomWorldSize(isRandomWorldSize);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setRandomMapScript(bool isRandomWorldScript)
{
	CvPreGame::setRandomMapScript(isRandomWorldScript);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setReady(PlayerTypes p, bool bIsReady)
{
	CvPreGame::setReady(p, bIsReady);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setSeaLevel(SeaLevelTypes s)
{
	CvPreGame::setSeaLevel(s);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setSeaLevel(const CvString& s)
{
	CvPreGame::setSeaLevel(s);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setSlotClaim(PlayerTypes p, SlotClaim c)
{
	CvPreGame::setSlotClaim(p, c);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setSlotStatus(PlayerTypes eID, SlotStatus eSlotStatus)
{
	CvPreGame::setSlotStatus(eID, eSlotStatus);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setSyncRandomSeed(unsigned int newSeed)
{
	CvPreGame::setSyncRandomSeed(newSeed);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTeamType(PlayerTypes p, TeamTypes t)
{
	CvPreGame::setTeamType(p, t);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTransferredMap(bool transferred)
{
	CvPreGame::setTransferredMap(transferred);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTurnTimer(TurnTimerTypes t)
{
	CvPreGame::setTurnTimer(t);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTurnTimer(const CvString& t)
{
	CvPreGame::setTurnTimer(t);
}
//------------------------------------------------------------------------------
void CvDllPreGame::SetCityScreenBlocked(bool bCityScreenBlocked)
{
	CvPreGame::SetCityScreenBlocked(bCityScreenBlocked);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setVersionString(const std::string& v)
{
	CvPreGame::setVersionString(v);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setVictory(VictoryTypes v, bool isValid)
{
	CvPreGame::setVictory(v, isValid);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setVictories(const std::vector<bool>& v)
{
	CvPreGame::setVictories(v);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setWhiteFlag(PlayerTypes p, bool flag)
{
	CvPreGame::setWhiteFlag(p, flag);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setWorldSize(WorldSizeTypes w, bool bResetSlots)
{
	CvPreGame::setWorldSize(w, bResetSlots);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setWorldSize(const CvString& w)
{
	CvPreGame::setWorldSize(w);
}
//------------------------------------------------------------------------------
SlotClaim CvDllPreGame::slotClaim(PlayerTypes p)
{
	return CvPreGame::slotClaim(p);
}
//------------------------------------------------------------------------------
SlotStatus CvDllPreGame::slotStatus(PlayerTypes eID)
{
	return CvPreGame::slotStatus(eID);
}
//------------------------------------------------------------------------------
unsigned int CvDllPreGame::syncRandomSeed()
{
	return CvPreGame::syncRandomSeed();
}
//------------------------------------------------------------------------------
bool CvDllPreGame::transferredMap()
{
	return CvPreGame::transferredMap();
}
//------------------------------------------------------------------------------
TeamTypes CvDllPreGame::teamType(PlayerTypes p)
{
	return CvPreGame::teamType(p);
}
//------------------------------------------------------------------------------
TurnTimerTypes CvDllPreGame::turnTimer()
{
	return CvPreGame::turnTimer();
}
//------------------------------------------------------------------------------
const std::string CvDllPreGame::versionString()
{
	return CvPreGame::versionString();
}
//------------------------------------------------------------------------------
WorldSizeTypes CvDllPreGame::worldSize()
{
	return CvPreGame::worldSize();
}
//------------------------------------------------------------------------------
ICvWorldInfo1* CvDllPreGame::GetWorldInfo()
{
	const CvWorldInfo& kWorldInfo = CvPreGame::worldInfo();
	const CvWorldInfo* pWorldInfo = &(kWorldInfo);
	return new CvDllWorldInfo(const_cast<CvWorldInfo*>(pWorldInfo));
}
//------------------------------------------------------------------------------
void CvDllPreGame::write(FDataStream& saveTo)
{
	CvPreGame::write(saveTo);
}
//------------------------------------------------------------------------------
int CvDllPreGame::getActiveSlotCount()
{
	return CvPreGame::getActiveSlotCount();
}
//------------------------------------------------------------------------------
int CvDllPreGame::readActiveSlotCountFromSaveGame(FDataStream& loadFrom, bool bReadVersion)
{
	return CvPreGame::readActiveSlotCountFromSaveGame(loadFrom, bReadVersion);
}
//------------------------------------------------------------------------------
StorageLocation CvDllPreGame::LoadFileStorage()
{
	return CvPreGame::loadFileStorage();
}
//------------------------------------------------------------------------------
void CvDllPreGame::SetLoadFileName(const char* szFileName, StorageLocation eStorage)
{
	CvString strFileName = szFileName;
	CvPreGame::setLoadFileName(strFileName, eStorage);
}
//------------------------------------------------------------------------------
ICvEnumerator* CvDllPreGame::GetDLCAllowed()
{
	Exe::OnPreGameGetDLCAllowed(_ReturnAddress());
	return new CvDllDlcPackageInfoList(CvPreGame::getDLCAllowed());
}
//------------------------------------------------------------------------------
ICvEnumerator* CvDllPreGame::GetDLCAvailable(PlayerTypes p)
{
	return new CvDllDlcPackageInfoList(CvPreGame::getDLCAvailable(p));
}
//------------------------------------------------------------------------------
void CvDllPreGame::SetDLCAvailable(PlayerTypes p, ICvEnumerator* pList)
{
	PackageIDList kDLCList;

	// Because CvEnumerator OWNS the pointer it's passed, use QueryInterface to
	// construct a new pointer.
	CvEnumerator<ICvDlcPackageInfo1> kEnum(pList->QueryInterface<ICvEnumerator>());
	while(kEnum.MoveNext())
	{
		CvInterfacePtr<ICvDlcPackageInfo1> pPackageInfo(kEnum.GetCurrent());
		if(pPackageInfo)
		{
			kDLCList.push_back(pPackageInfo->GetPackageID());
		}
	}

	CvPreGame::setDLCAvailable(p, kDLCList);
}
//------------------------------------------------------------------------------
int CvDllPreGame::pitBossTurnTime()
{
	return CvPreGame::pitBossTurnTime();
}
//------------------------------------------------------------------------------
void CvDllPreGame::setPitBossTurnTime(int turnTime)
{
	CvPreGame::setPitBossTurnTime(turnTime);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isTurnNotifySteamInvite(PlayerTypes p) const
{
	return CvPreGame::isTurnNotifySteamInvite(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTurnNotifySteamInvite(PlayerTypes p, bool wantsSteamInvite)
{
	CvPreGame::setTurnNotifySteamInvite(p, wantsSteamInvite);
}
//------------------------------------------------------------------------------
bool CvDllPreGame::isTurnNotifyEmail(PlayerTypes p) const
{
	return CvPreGame::isTurnNotifyEmail(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTurnNotifyEmail(PlayerTypes p, bool wantsEmail)
{
	CvPreGame::setTurnNotifyEmail(p, wantsEmail);
}
//------------------------------------------------------------------------------
const CvString& CvDllPreGame::getTurnNotifyEmailAddress(PlayerTypes p) const
{
	return CvPreGame::getTurnNotifyEmailAddress(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::setTurnNotifyEmailAddress(PlayerTypes p, const CvString& emailAddress)
{
	CvPreGame::setTurnNotifyEmailAddress(p, emailAddress);
}
//------------------------------------------------------------------------------
void CvDllPreGame::VerifyHandicap(PlayerTypes p)
{
	CvPreGame::VerifyHandicap(p);
}
//------------------------------------------------------------------------------
void CvDllPreGame::ReseatConnectedPlayers()
{
	CvPreGame::ReseatConnectedPlayers();
}


