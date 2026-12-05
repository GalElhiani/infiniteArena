# Installation guide

Repo: https://github.com/GalElhiani/infiniteArena

Tested on the **Epic Games** version of Sifu (Windows). **Steam is not tested yet** (it should work; please report back).
Linux: see the notes at the end.

`<Sifu>` = your Sifu folder. Defaults (yours may be elsewhere, e.g. another drive or Steam library; look for `Sifu-Win64-Shipping.exe`):
- Epic: `C:\Program Files\Epic Games\Sifu`
- Steam: `C:\Program Files (x86)\Steam\steamapps\common\Sifu` (Linux: `~/.steam/steam/steamapps/common/Sifu`)

> **Admin rights:** folders under `C:\Program Files` need administrator rights to write to. Run your terminal / file manager
> as administrator, or Windows will block the copy steps. (AI assistants: ask the user to start the terminal as administrator.)

## Windows

1. Close Sifu.
2. Download **UE4SS v4.0.0** (`UE4SS_v4.0.0.zip`) from https://github.com/UE4SS-RE/RE-UE4SS/releases
3. Unzip it into `<Sifu>\Sifu\Binaries\Win64\` (you get `dwmapi.dll` and a `ue4ss` folder next to `Sifu-Win64-Shipping.exe`).
4. Open `Win64\ue4ss\UE4SS-settings.ini` and set `HookLoadMap = 0` (required: with 1 the game crashes at startup).
5. Download this repo (green **Code** button → Download ZIP, or `git clone`) and copy its `mod\InfiniteArena` folder into
   `Win64\ue4ss\Mods\` (result: `Win64\ue4ss\Mods\InfiniteArena\Scripts\main.lua` and `...\InfiniteArena\tools\customlevel.ps1`).
   The repo itself can then be deleted or kept anywhere.
6. Download `CustomLevel_P.pak` from this repo's **Releases** page, and put it in `<Sifu>\Sifu\Content\Paks\~mods\` (create `~mods`).
7. In the same `~mods` folder, put a copy of `<Sifu>\Sifu\Content\Paks\pakchunk0-WindowsNoEditor.sig` renamed to `CustomLevel_P.sig`.
8. Start Sifu → Arenas → first Dragon card → slot 1 = **Custom Level**. Press **F6** for the settings window
   (or run `Win64\ue4ss\Mods\InfiniteArena\tools\customlevel.bat`).

### Check that it worked
- After the game reaches the main menu, `Win64\ue4ss\UE4SS.log` contains the line `[InfiniteArena] Loaded.`
- The files `dwmapi.dll`, `ue4ss\Mods\InfiniteArena\enabled.txt`, `Content\Paks\~mods\CustomLevel_P.pak` and
  `Content\Paks\~mods\CustomLevel_P.sig` all exist.
- In game: the Custom Level slot shows on the first Dragon card.

## Linux (Steam / Proton)

`<Sifu>` is usually `~/.local/share/Steam/steamapps/common/Sifu` (or `~/.steam/steam/steamapps/common/Sifu`, the same folder),
or `<library>/steamapps/common/Sifu` on an extra Steam library drive. No admin rights needed. Paths below use `/` instead of `\`.

0. Install tkinter (for the settings window; not installed by default on Linux Mint / Ubuntu): `sudo apt install python3-tk`
1. Close Sifu.
2. Do Windows steps 2–7 in `<Sifu>`: UE4SS into `<Sifu>/Sifu/Binaries/Win64/`, `HookLoadMap = 0`, the repo's `mod/InfiniteArena`
   into `Win64/ue4ss/Mods/`, the pak + your own `.sig` copy into `<Sifu>/Sifu/Content/Paks/~mods/`.
3. Steam → Sifu → Properties → Launch options: `WINEDLLOVERRIDES="dwmapi=n,b" %command%`
   (Epic via Heroic: add the environment variable `WINEDLLOVERRIDES` = `dwmapi=n,b` in the game's settings.)
   This has to be done by the player in Steam (an AI assistant can't click in Steam).
4. Start Sifu → Arenas → first Dragon card → slot 1 = **Custom Level**. It works with default settings right away
   (endless, 8 at once, weapons on), including the game's timer.
5. **Settings window on Linux:** the game can't start it on Linux, so start it yourself before playing:
   ```sh
   python3 "<Sifu>/Sifu/Binaries/Win64/ue4ss/Mods/InfiniteArena/tools/customlevel_linux.py" --install-launcher
   ```
   once, to add **"Sifu Custom Level settings"** to the app menu. From then on, start it from the menu (or run the same command
   without `--install-launcher`). Same sliders and Apply button as on Windows.
   - While Sifu runs, closing it (X / Alt+F4) only **hides** it; **F6** in game (or selecting the Custom Level card) brings it back.
     When Sifu isn't running, X closes it normally, and it closes by itself about 30 s after Sifu exits. **Quit** always closes it.
   - If F6 does nothing, the window isn't running: start it from the menu. (`UE4SS.log` shows the exact command with your path.)
   - If the window doesn't come up over the game in fullscreen: Alt+Tab to it, or set Sifu's display mode to **windowed**
     (or borderless windowed).
6. Check that it worked: `Win64/ue4ss/UE4SS.log` contains `[InfiniteArena] Loaded.` and
   `Linux (Proton/Wine) detected`.

**Known harmless messages / issues (Linux and Windows):**
- `UE4SS.log` shows an error from **BPModLoaderMod** ("UE4SS does not support loading mods for this game") with a stack
  traceback at every start. That's UE4SS's own built-in mod, not InfiniteArena, and it's harmless. To silence it, set
  `BPModLoaderMod : 0` in `Win64/ue4ss/Mods/mods.txt`.
- If the game crashes at startup after installing UE4SS: set `GuiConsoleEnabled = 0` in `UE4SS-settings.ini`.

Or, without the window, write `Win64/ue4ss/Mods/InfiniteArena/customlevel.lua` by hand (the mod re-reads it every 2 s), for example:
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
