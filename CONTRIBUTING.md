# Contributing to Vox Populi

## Before you open a PR

* One subject per PR. Say what changes for players, in multiplayer and for saves.
* If you change C++, build the DLL without new warnings in MSVC and clang ([how to build](DEVELOPMENT.md)) and play a few turns. The checks on GitHub build the DLL, but they don't play a game.
* When you add, move or remove a file of a mod, change the list in its `.civ5proj` and its `.modinfo`. Leave the md5 values in the `.modinfo`: the release script writes them.
* In multiplayer every machine must compute the same game. Use the game's own random numbers (`getJonRandNum`), and let nothing in the game depend on who the local player is, on the screen or on a memory address.

## Saves

In version X.Y.Z, a new Y may break saves and a new Z must not. A PR may break saves, but must say so, so that the next release gets a new Y.

| Your change | What happens to older saves |
|---|---|
| New saved field in the DLL | They break, unless you add a version to `SaveVersionTags` in `CvGlobals.h` and read the field only from saves that have it. `SAVE_VERSION_AI_OVERRIDES` is an example |
| Saved field removed, moved or with another type | They break |
| Row added, removed or moved in a table such as Buildings, Resources or Flavors | They can crash, or load with the wrong things: many arrays and IDs are saved by position |
| Only a number or a text | They load, but a running game can keep the old number |

## C++

* The DLL must build with Visual C++ 2008, so C++03 only: no `auto`, no `nullptr`.
* Follow the code around you: tabs, braces on their own line, `Type* pName`, `if (`, and the body of an `if` or a loop on its own line.
* Declare a variable where it gets its first value, and the variable of a loop in the loop. One per line, except a pair such as `int iX, iY;`.
* Don't reformat code that you aren't changing.

## Lua

* Add no `luacheck` warnings; the settings are in `.luacheckrc`. The Lua check on a PR lists new ones but stays green, so open it and look.
* If you copy a file of the game into the mod, all its warnings count as new. Add the unchanged copy in one commit and fix them in another.
* Older warnings in a file that you only change can stay.
* Don't change `UI_bc1`. Changes for EUI go to `(3a) VP - EUI Compatibility Files`.

## Translations

Texts are in English. A translation is a mod of its own.
