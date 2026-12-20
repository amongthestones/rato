#!/bin/zsh
# Takes the real app screens used in the App Store images. Run from the project folder.
PHONE=60FDC4F3-91A8-40C2-A431-1A7FEB11E674 PAD=9554B70F-3E17-43EA-B387-95ED16D4AAEC
B=com.amongthestones.rato OUT=design/appstore/shots
shot() { # device name appearance lang args...
  local d=$1 n=$2 m=$3 l=$4; shift 4
  xcrun simctl ui $d appearance $m
  xcrun simctl terminate $d $B 2>/dev/null
  xcrun simctl launch $d $B -AppleLanguages "($l)" "$@" >/dev/null; sleep 4
  xcrun simctl io $d screenshot $OUT/$n-$l.png 2>/dev/null
}
for d in $PHONE $PAD; do
  xcrun simctl bootstatus $d -b >/dev/null
  xcrun simctl install $d build/Build/Products/Debug-iphonesimulator/Rato.app
done
xcrun simctl status_bar $PAD override --time 9:41 --batteryState charged --batteryLevel 100
sleep 3
for l in en es; do
  shot $PHONE pad-light light $l -demoConnected -demoFingers
  shot $PHONE pad-dark dark $l -demoConnected -demoFingers
  shot $PHONE media dark $l -demoConnected -demoMedia
  shot $PHONE gestures light $l -demoConnected -demoSettings -demoGestures
  shot $PAD ipad light $l -demoConnected
done
xcrun simctl status_bar $PAD clear
for d in $PHONE $PAD; do xcrun simctl ui $d appearance light; xcrun simctl uninstall $d $B; xcrun simctl shutdown $d; done
