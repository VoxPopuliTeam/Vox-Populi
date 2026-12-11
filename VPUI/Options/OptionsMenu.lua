-- The options screen. OptionsMenu.xml is the base game's, or EUI's when EUI is installed (only EUI's has Tooltip2TimerSlider).
-- This file is in VPUI so that it also loads at the main menu, where the mods are off.
if Controls.Tooltip2TimerSlider then
	include("OptionsMenuEUI");
else
	include("OptionsMenuBase");
end
