#!/bin/bash
# Runs Stackvane's automatic tests: bash Tests/run.sh
# 執行自動測試。用暫時的家目錄和假的指令，不會動到電腦上安裝的東西。
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d /tmp/stackvane.XXXXXX)   # 短路徑：本機 socket 的路徑最長 104 個字元
trap 'rm -rf "$T"' EXIT
swiftc -DDEBUG -target "$(uname -m)-apple-macos14.0" Sources/*.swift Tests/SelfTest.swift -o "$T/stackvane-tests" 2> "$T/build.log" || { grep error: "$T/build.log"; exit 1; }
mkdir -p "$T/gems/specifications" "$T/gems/gobin"; touch "$T/gems/gobin/one" "$T/gems/gobin/two" "$T/gems/gobin/local"; touch "$T/gems/specifications/nokogiri-1.16.0-arm64-darwin.gemspec"
export STACKVANE_TEST_PATH="$PWD/Tests/fake-bin" STACKVANE_TEST_GEMS="$T/gems"
SUITES="logic tools shell runner offline quit password fuzz bare replace recheck web"
for s in $SUITES; do
    mkdir -p "$T/home-$s/Library/Application Support/Stackvane"
    # 剛更新過的空索引：測試時不用下載對照資料
    echo '{}' > "$T/home-$s/Library/Application Support/Stackvane/cask-index.json"
    if [ $s = bare ]; then export STACKVANE_TEST_BARE=1; else unset STACKVANE_TEST_BARE; fi
    ( CFFIXED_USER_HOME="$T/home-$s" "$T/stackvane-tests" --self-test $s > "$T/$s.txt" 2>&1; echo $? > "$T/$s.code" ) &
done
wait
FAILED=0
for s in $SUITES; do cat "$T/$s.txt"; [ "$(cat "$T/$s.code")" = 0 ] || FAILED=1; done
[ $FAILED = 0 ] && echo "All tests passed" || { echo "Some tests FAILED"; exit 1; }
