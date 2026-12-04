# Installation guide

Tested on the **Epic Games** version of Sifu (Windows). Steam and Linux: see the notes at the end.

`<Sifu>` = your Sifu folder:
- Epic: `C:\Program Files\Epic Games\Sifu`
- Steam: `C:\Program Files (x86)\Steam\steamapps\common\Sifu` (Linux: `~/.steam/steam/steamapps/common/Sifu`)

## Windows

1. Close Sifu.
2. Download **UE4SS v4.0.0** (`UE4SS_v4.0.0.zip`) from https://github.com/UE4SS-RE/RE-UE4SS/releases
3. Unzip it into `<Sifu>\Sifu\Binaries\Win64\` (you get `dwmapi.dll` and a `ue4ss` folder next to `Sifu-Win64-Shipping.exe`).
4. Open `Win64\ue4ss\UE4SS-settings.ini` and set `HookLoadMap = 0` (required: with 1 the game crashes at startup).
5. Copy this repo's `mod\InfiniteArena` folder into `Win64\ue4ss\Mods\`.
6. Download `CustomLevel_P.pak` from this repo's **Releases** page, and put it in `<Sifu>\Sifu\Content\Paks\~mods\` (create `~mods`).
7. In the same `~mods` folder, put a copy of `<Sifu>\Sifu\Content\Paks\pakchunk0-WindowsNoEditor.sig` renamed to `CustomLevel_P.sig`.
8. Put this repo in `Desktop\SifuMod` (the F6 settings window is looked up there).
9. Start Sifu → Arenas → first Dragon card → slot 1 = **Custom Level**. Press **F6** for the settings window.

## Linux (Steam / Proton)

1. Close Sifu.
2. Do Windows steps 2–7 in `<Sifu>` (Linux path above).
3. Steam → Sifu → Properties → Launch options: `WINEDLLOVERRIDES="dwmapi=n,b" %command%`
   (Epic via Heroic: add the environment variable `WINEDLLOVERRIDES` = `dwmapi=n,b` in the game's settings.)
4. Start Sifu → Arenas → first Dragon card → slot 1 = **Custom Level**.
5. The F6 settings window is Windows-only. Instead, write
   `Win64/ue4ss/Mods/InfiniteArena/customlevel.lua` by hand (the mod re-reads it every 2 s), for example:
   ```lua
   return {
       Infinite = true, Count = 50, MaxAtOnce = 8, Weapons = true, KeepBodies = false,
       Mix = { Servant = 40, Grunt = 25, Flashkick = 15, BigGuy = 10, Bodyguard = 10, Firedisciple = 0, SuperGrunt = 0 },
       WeaponMix = { Bottle = 15, WoodenStick = 15, WoodBat = 15, BoStaff = 15, MetalBat = 15, Knife = 15, Machete = 10 },
   }
   ```

## Uninstall

- Everything: delete `Win64\dwmapi.dll`, `Win64\ue4ss\` and `Content\Paks\~mods\`.
- Linux: also remove the launch option.
