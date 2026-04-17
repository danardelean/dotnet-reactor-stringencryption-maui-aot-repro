#!/usr/bin/env bash
# Minimal reproduction of the .NET Reactor v7.5 -stringencryption 1 invalid-IL
# crash on Mono FullAOT (Android MAUI Release).
#
# Prerequisites:
#   - .NET SDK 10
#   - Android workload (`dotnet workload install android`)
#   - .NET Reactor v7.5 Full Version
#   - Running Android emulator / device (adb devices → has one device)
#
# Usage:
#   DOTNET_REACTOR_CMD=/path/to/dotNET_Reactor.Console ./repro.sh
#
set -euo pipefail
cd "$(dirname "$0")"

REACTOR="${DOTNET_REACTOR_CMD:-dotNET_Reactor.Console}"
APK_REL="bin/Release/net10.0-android/publish/com.companyname.reactorrepro-Signed.apk"

echo "=== 1. Clean ==="
rm -rf bin obj

echo
echo "=== 2. Publish with -stringencryption 1 ==="
dotnet publish -c Release -f net10.0-android \
    -p:DotNetReactorEnabled=true \
    -p:DotNetReactorCmd="$REACTOR" \
    -p:AndroidPackageFormats=apk \
  | tee /tmp/reactor-repro-build.log \
  | grep -iE "Successfully Protected|Error:|\[\.NET Reactor\]"

echo
echo "=== 3. Install and launch ==="
adb uninstall com.companyname.reactorrepro 2>/dev/null || true
adb install -r "$APK_REL"
adb logcat -c

# Launcher activity name (CRC hash of package name — change if package changes)
ACTIVITY="com.companyname.reactorrepro/$(aapt dump badging "$APK_REL" \
    | grep launchable-activity | sed -E "s/.*name='([^']+)'.*/\1/")"
adb shell am start -n "$ACTIVITY"

echo
echo "=== 4. Wait for crash ==="
for i in $(seq 1 30); do
    if adb logcat -d -s AndroidRuntime 2>/dev/null | grep -q "InvalidProgramException\|FATAL EXCEPTION"; then
        break
    fi
    sleep 1
done

echo
echo "=== 5. Dump the crash ==="
adb logcat -d -s AndroidRuntime 2>&1 | grep -A 3 "FATAL EXCEPTION\|InvalidProgram" | head -40

echo
echo "Full log saved to /tmp/reactor-repro-build.log"
echo "Obfuscated DLL:     obj/Release/net10.0-android/ReactorRepro.dll"
echo "Full IL dump:       ReactorRepro.il  (run: ikdasm obj/Release/.../ReactorRepro.dll > ReactorRepro.il)"
echo "Offending method:   LIKCEKLPJGFLBICDCNPHGANDLBGFGNJDEDPF.GFBGAMFPLEDLAABJKOIPOFFMKLLKJJDPOJLM::NFGICIGBCDHEMDLDMPEHJFBHIIBJAOMNAFKP"
