# LuaSlice

(AI helped making this README.md file)

LuaSlice is a Friday Night Funkin' engine made from the official V-Slice source (the code the real game uses now), with Lua scripting and the Psych Engine Lua API added on top.
I made it for people who want to start modding FNF but don't know where to begin. You can make a mod with Lua, Haxe, Psych scripts or just JSON files.

![Title screen](docs/screenshots/titlemenu.png)

## The idea

Psych Engine got so many people into modding because it was easy. I want LuaSlice to be that, but on V-Slice, so you get all the new stuff from the base game too. Basically what Psych Engine wanted to be.

## What's in it right now

- A Lua API with 240+ functions. Drop a `.lua` file in your mod and it runs.
- The Psych Engine 1.0.4 Lua API. Rename your Psych scripts to `.luap` and they work.
- Haxe still works too: `.hxc`, `.ss` (SScript) and `.nx` (NxScript).
- Shift+F5 reloads your mod without restarting the game.
- Errors tell you the file and line that broke.
- The Mod Menu can import Psych mods (weeks, characters, scripts), and Psych week menus work.
- Editors: HUD Editor, Dialogue Editor, Shader Editor, Character Select Editor, Quick Panel editors, the chart editor and a modchart editor.
- Online 1v1 with a friend using a 6 letter room code.
- RGB note colours, splash and hold cover settings, Ghost Tapping.
- Windows, Android and Linux. iPhone/iPad works too, but you have to sign it yourself.

## Screenshots

| | |
| --- | --- |
| ![Main menu](docs/screenshots/mainmenu.png) | ![Story mode](docs/screenshots/storymode.png) |
| ![Options](docs/screenshots/options.png) | ![Online menu](docs/screenshots/onlinemenu.png) |
| ![Quick Panel](docs/screenshots/quickpanel1.png) | ![Quick Panel](docs/screenshots/quickpanel2.png) |

### Editors

| | |
| --- | --- |
| ![HUD Editor](docs/screenshots/hudeditor.png) | ![Dialogue Editor](docs/screenshots/dialogueeditor.png) |
| HUD Editor | Dialogue Editor |
| ![Shader Editor](docs/screenshots/shadereditor.png) | ![Character Select Editor](docs/screenshots/charselecteditor.png) |
| Shader Editor | Character Select Editor |
| ![Modchart Editor](docs/screenshots/modcharteditor.png) | |
| Modchart Editor | |

## Planned

- More modding stuff
- More editors
- More Psych support
- Better optimisation
- More beginner friendly stuff (guides, examples, easier setup)

## Script types

| Extension | What it is |
| --- | --- |
| `.lua` / `.luag` | LuaSlice Lua (own environment / global) |
| `.luap` / `.luapg` | Psych Lua (per song / global) |
| `.ss` / `.ssg` | SScript |
| `.nx` / `.nxg` | NxScript |
| `.hxc` | HScript (FNF's module system) |

## Links

- [Wiki](https://fla-man-max.github.io/LuaSlice-Wiki/)
- [Downloads](https://fla-man-max.github.io/LuaSlice-Wiki/#preview-releases)
- [Discord](https://discord.gg/sCr5rpPwBn)
- [GameBanana](https://gamebanana.com/tools/23050)

## Credits & usage

You are free to use LuaSlice for mods, ports, videos and showcases **without crediting me or LuaSlice**.

But **credit is required** if you use or change LuaSlice's engine source code in your own engine, fork or other project. Please also respect any third-party licenses.

Based on [Friday Night Funkin'](https://github.com/FunkinCrew/Funkin) by the Funkin' Crew.
