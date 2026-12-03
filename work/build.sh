#!/bin/sh
# Full rebuild + install of the Custom Level pak mod. Run from Git Bash:  sh build.sh
# The game must be CLOSED (the pak is locked while it runs).
set -e
cd "$(dirname "$0")"
export DOTNET_ROLL_FORWARD=Major            # UAssetGUI is built for .NET 8; this PC has .NET 9
G=../tools/uassetgui/UAssetGUI.exe
R=../tools/repak/bin/repak.exe
P="/c/Program Files/Epic Games/Sifu/Sifu/Content/Paks"
S=stage/Sifu/Content/Blueprints/Arena

python build.py
rm -rf stage out; mkdir -p "$S/Challenges/Custom" out
"$G" fromjson json/CustomLevel_Wave.json        "$S/Challenges/Custom/CustomLevel_Wave.uasset" Sifu
M=stage/Sifu/Content/Maps/TU_3/H2_Arenas/DanceFloor/LD/Challenges; mkdir -p "$M"  # CUSTOMLAYOUT
if [ -f json/Arena_TheDanceFloor_CustomLevel.json ]; then "$G" fromjson json/Arena_TheDanceFloor_CustomLevel.json "$M/Arena_TheDanceFloor_CustomLevel.umap" Sifu; fi
if [ -f json/Arena_Dancefloor_Main_custom.json ]; then "$G" fromjson json/Arena_Dancefloor_Main_custom.json "stage/Sifu/Content/Maps/TU_3/H2_Arenas/DanceFloor/Arena_Dancefloor_Main.umap" Sifu; fi
"$G" fromjson json/BP_ArenaSettings_custom.json "$S/BP_ArenaSettings.uasset" Sifu
# Super Grunt (2026-12-04): own scenario (starts as the Last Man) + own bank copy with its row
SG=stage/Sifu/Content/DB/AI/Archetypes/Grunt/_Arena/Generic; mkdir -p "$SG"
"$G" fromjson json/Grunt_Scenario_ArenaSuper.json "$SG/Grunt_Scenario_ArenaSuper.uasset" Sifu
BK=stage/Sifu/Content/DB/Arena/ArchetypeBanks/TheDancefloor_Banks; mkdir -p "$BK"
"$G" fromjson json/ArchetypeBank_TheDancefloor_CustomLevel.json "$BK/ArchetypeBank_TheDancefloor_CustomLevel.uasset" Sifu
"$R" pack --version V11 --mount-point ../../../ stage out/CustomLevel_P.pak
"$R" list out/CustomLevel_P.pak

if tasklist | grep -qi "Sifu-Win64-Shipping"; then
    echo "BUILT, NOT INSTALLED: close Sifu first, then run:  sh build.sh"
    exit 1
fi
mkdir -p "$P/~mods"
cp out/CustomLevel_P.pak "$P/~mods/"
cp "$P/pakchunk0-WindowsNoEditor.sig" "$P/~mods/CustomLevel_P.sig"
ls -l "$P/~mods"
echo "INSTALLED. Remove the mod = delete $P/~mods"
