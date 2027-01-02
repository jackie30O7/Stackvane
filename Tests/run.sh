#!/bin/bash
# Runs Stackvane's automatic tests: bash Tests/run.sh
# 執行自動測試。用暫時的家目錄和假的指令，不會動到電腦上安裝的東西。
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d /tmp/stackvane.XXXXXX)   # 短路徑：本機 socket 的路徑最長 104 個字元
# 偏好設定不跟著家目錄走，而是跟著程式名稱：每組測試用自己的名稱，才不會互相影響；前後都清掉
forget() { for s in $SUITES; do defaults delete "stackvane-tests-$s" >/dev/null 2>&1 || true; rm -f "$HOME/Library/Preferences/stackvane-tests-$s.plist"; done; }
SUITES="logic tools shell runner offline quit password fuzz bare replace recheck web settings uninstall cli"
trap 'forget; rm -rf "$T"' EXIT
forget
swiftc -DDEBUG -target "$(uname -m)-apple-macos14.0" Sources/*.swift Tests/SelfTest.swift -o "$T/stackvane-tests" 2> "$T/build.log" || { grep error: "$T/build.log"; exit 1; }
mkdir -p "$T/gems/specifications" "$T/gems/gobin"; touch "$T/gems/gobin/one" "$T/gems/gobin/two" "$T/gems/gobin/local"; touch "$T/gems/specifications/nokogiri-1.16.0-arm64-darwin.gemspec"
export STACKVANE_TEST_PATH="$PWD/Tests/fake-bin" STACKVANE_TEST_GEMS="$T/gems"
for s in $SUITES; do
    mkdir -p "$T/home-$s/Library/Application Support/Stackvane"
    # 剛更新過的空索引：測試時不用下載對照資料
    echo '{}' > "$T/home-$s/Library/Application Support/Stackvane/cask-index.json"
    if [ $s = bare ]; then export STACKVANE_TEST_BARE=1; else unset STACKVANE_TEST_BARE; fi
    EXE="$T/stackvane-tests-$s"
    # 換語言的測試要有翻譯檔：放在程式旁邊
    if [ $s = settings ]; then mkdir -p "$T/app"; cp -R Resources/*.lproj "$T/app/"; EXE="$T/app/stackvane-tests-$s"; fi
    # 附上食譜，測試時才不用從網路下載好幾百個檔案
    if [ $s = recheck ]; then mkdir -p "$T/recipes"; cp -R Resources/OpenUpdaterRecipes "$T/recipes/"; EXE="$T/recipes/stackvane-tests-$s"; fi
    cp "$T/stackvane-tests" "$EXE"
    ( CFFIXED_USER_HOME="$T/home-$s" "$EXE" --self-test $s > "$T/$s.txt" 2>&1 && C=0 || C=$?; echo $C > "$T/$s.code" ) &
done
wait
FAILED=0
for s in $SUITES; do cat "$T/$s.txt"; C=$(cat "$T/$s.code"); [ "$C" = 0 ] || { FAILED=1; echo "$s: exit code $C"; }; done
[ $FAILED = 0 ] && echo "All tests passed" || { echo "Some tests FAILED"; exit 1; }
