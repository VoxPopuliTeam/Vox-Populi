/*	-------------------------------------------------------------------------------------------------------
	© 1991-2013 Take-Two Interactive Software and its subsidiaries.  Developed by Firaxis Games.  
	Sid Meier's Civilization V, Civ, Civilization, 2K Games, Firaxis Games, Take-Two Interactive Software 
	and their respective logos are all trademarks of Take-Two interactive Software, Inc.  
	All other marks and trademarks are the property of their respective owners.  
	All rights reserved. 
	------------------------------------------------------------------------------------------------------- */

#ifndef CVTARGETING_H
#define CVTARGETING_H

#pragma once

class CvTargeting 
{
public:
	static bool CanSeeDisplacementPlot(int startX, int startY, int dx, int dy, int fromLevel);
	static bool CanMaybeSeeDisplacementPlot(int startX, int startY, int dx, int dy, int fromLevel, TeamTypes eTeam);
	// Highest level that the straight line from the centre of a square of levels to the displacement (dx, dy) in HEXSPACE passes,
	// not counting either end. aiLevels has iSide * iSide entries in rows of constant y, with the viewer in the middle (iSide = 2 * iHalf + 1).
	static int GetHighestLevelOnLine(const int* aiLevels, int iHalf, int dx, int dy);
};

#endif