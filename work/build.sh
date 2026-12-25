#!/bin/sh
# Full rebuild + install of the Custom Level pak mod. Run from Git Bash:  sh build.sh
# The game must be CLOSED (the pak is locked while it runs).
set -e
cd "$(dirname "$0")"
export DOTNET_ROLL_FORWARD=Major            # UAssetGUI is built for .NET 8; this PC has .NET 9
G=../tools/uassetgui/UAssetGUI.exe
R=../tools/repak/bin/repak.exe
P="/c/Program Files/Epic Games/Sifu/Sifu/Content/Paks"

python build.py
rm -rf stage out; mkdir -p out
C=stage/Sifu/Content
# json file (in json/) -> file in the pak
cat > stage_list.tmp <<'EOL'
CustomLevel_Wave                             Blueprints/Arena/Challenges/Custom/CustomLevel_Wave.uasset
CustomLevel_Rain                             Blueprints/Arena/Challenges/Custom/CustomLevel_Rain.uasset
BP_ArenaSettings_custom                      Blueprints/Arena/BP_ArenaSettings.uasset
Bank_CustomLevel_Tiers                       DB/Arena/ArchetypeBanks/TheDancefloor_Banks/Bank_CustomLevel_Tiers.uasset
ArchetypeBank_TheDancefloor_CustomLevel      DB/Arena/ArchetypeBanks/TheDancefloor_Banks/ArchetypeBank_TheDancefloor_CustomLevel.uasset
ArchetypeBank_TheRain_CustomLevel            DB/Arena/ArchetypeBanks/TheRain_Banks/ArchetypeBank_TheRain_CustomLevel.uasset
Arena_TheDanceFloor_CustomLevel              Maps/TU_3/H2_Arenas/DanceFloor/LD/Challenges/Arena_TheDanceFloor_CustomLevel.umap
Arena_Dancefloor_Main_custom                 Maps/TU_3/H2_Arenas/DanceFloor/Arena_Dancefloor_Main.umap
Arena_TheRain_CustomLevel                    Maps/TU_3/H3_Arenas/TheRain/LD/Challenges/Arena_TheRain_CustomLevel.umap
Arena_TheRain_main_custom                    Maps/TU_3/H3_Arenas/TheRain/Arena_TheRain_main.umap
EOL
while read -r js file; do mkdir -p "$C/$(dirname "$file")"; done < stage_list.tmp
# three at a time
xargs -P 3 -n 2 sh -c '"$0" fromjson "json/$2.json" "$1/$3" Sifu' "$G" "$C" < stage_list.tmp
# UAssetGUI fails without an error code: stop if one of the files wasn't written
ok=1
while read -r js file; do [ -s "$C/$file" ] || { echo "NOT CONVERTED: $file"; ok=0; }; done < stage_list.tmp
rm -f stage_list.tmp
[ "$ok" = 1 ] || { echo "BUILD FAILED"; exit 1; }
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
