export HOME=$PWD ANDROID_AVD_HOME=$PWD/avd TV_HOST=127.0.0.1
serial=emulator-5554

fail() {
  echo "FAIL: $*" >&2
  tv logcat -d -s AndroidRuntime:E tvhome:V | tail -n 40 >&2
  exit 1
}

tv() {
  adb -s "$serial" shell "$@" </dev/null | tr -d '\r'
}

press() {
  tv input keyevent "$@"
  sleep 1
}

front() {
  tv dumpsys activity activities | sed -n 's/.*topResumedActivity=//p'
}

expect_front() {
  for _ in {1..15}; do
    if [[ $(front) == *" $1/"* ]]; then return; fi
    sleep 1
  done
  fail "$1 is not in front: $(front)"
}

packages() {
  tv pm list packages "$@" | sort
}

services() {
  tv settings list secure | grep -E '^(enabled_accessibility_services|accessibility_enabled)=[^0]' || true
}

shot() {
  expect_front "$LAUNCHER"
  tv cmd alarm set-time "$(date -u -d "2029-01-09 09:41:00" +%s)000"
  sleep 1
  adb -s "$serial" exec-out screencap -p </dev/null >"$1.png"
  magick "$1.png" -resize 960x -strip -quality 88 "${out:?}/$1.jpg"
}

boot() {
  mkdir -p avd/tv.avd .android
  printf '%s\n' "path=$PWD/avd/tv.avd" "target=android-$PLATFORM" >avd/tv.ini
  printf '%s\n' "abi.type=$ABI" "hw.cpu.arch=$ABI" hw.cpu.ncore=2 hw.ramSize=2048 \
    hw.lcd.width=1920 hw.lcd.height=1080 hw.lcd.density=320 disk.dataPartition.size=2G \
    "image.sysdir.1=$IMAGE" >avd/tv.avd/config.ini
  adb start-server
  "$ANDROID_HOME/emulator/emulator" -avd tv -port 5554 -no-window -no-audio -no-boot-anim \
    -no-snapshot -no-metrics -gpu swiftshader_indirect >emulator.log 2>&1 &
  for _ in {1..240}; do
    if [[ $(tv getprop sys.boot_completed 2>/dev/null) == 1 ]]; then return; fi
    sleep 1
  done
  tail -n 40 emulator.log >&2
  fail "the emulator did not boot"
}

install_stubs() {
  local id label aapt2
  aapt2=$(echo "$ANDROID_HOME"/build-tools/*/aapt2)
  keytool -genkeypair -keystore stub.p12 -storepass password -alias stub -keyalg RSA -dname CN=stub 2>/dev/null
  while read -r id label; do
    [[ -n $id ]] || continue
    cat >AndroidManifest.xml <<XML
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="$id">
  <application android:hasCode="false" android:label="$label">
    <activity android:name="android.app.Activity" android:exported="true">
      <intent-filter>
        <action android:name="android.intent.action.MAIN" />
        <category android:name="android.intent.category.LEANBACK_LAUNCHER" />
      </intent-filter>
    </activity>
  </application>
</manifest>
XML
    "$aapt2" link -I "$ANDROID_HOME/platforms/android-$PLATFORM/android.jar" \
      --manifest AndroidManifest.xml --min-sdk-version "$PLATFORM" --target-sdk-version "$PLATFORM" -o stub.apk
    apksigner sign --ks stub.p12 --ks-pass pass:password stub.apk
    adb -s "$serial" install stub.apk </dev/null >/dev/null || fail "could not install $id"
  done <<<"$STUBS"
}

mkdir -p "${out:?}"
boot
install_stubs
tv settings put global auto_time 0
tv cmd alarm set-timezone UTC
before=$(packages)
before_off=$(packages -d)
before_services=$(services)

echo "== apply"
command tv apply || fail "apply"
command tv check || fail "check after apply"
[[ $(packages) != *com.example.unlisted* ]] || fail "unlisted app survived"
expect_front "$LAUNCHER"

echo "== launch"
press KEYCODE_DPAD_DOWN
press KEYCODE_DPAD_CENTER
expect_front com.disney.disneyplus
press KEYCODE_HOME
expect_front "$LAUNCHER"

echo "== remote button"
press KEYCODE_DPAD_CENTER
expect_front com.disney.disneyplus
cat >remote.json <<'JSON'
{"id":1,"command":"register","name":"Remote","vid":1,"pid":1,"bus":"usb","descriptor":[5,1,9,6,161,1,5,7,25,0,41,101,21,0,37,101,117,8,149,1,129,0,192]}
{"id":1,"command":"delay","duration":3000}
{"id":1,"command":"report","report":[69]}
{"id":1,"command":"delay","duration":120}
{"id":1,"command":"report","report":[0]}
{"id":1,"command":"delay","duration":1500}
JSON
adb -s "$serial" push remote.json /data/local/tmp/ >/dev/null
tv hid /data/local/tmp/remote.json
expect_front tv.twitch.android.app

echo "== themes"
line=0
for theme in $THEMES; do
  press KEYCODE_HOME
  press KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT
  press KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT
  press KEYCODE_DPAD_UP KEYCODE_DPAD_UP
  for ((i = 0; i < line; i++)); do press KEYCODE_DPAD_DOWN; done
  press KEYCODE_DPAD_CENTER
  shot "${theme}_system"
  press KEYCODE_BACK
  shot "${theme}_home"
  press KEYCODE_DPAD_RIGHT KEYCODE_DPAD_RIGHT
  shot "${theme}_apps"
  line=$((line + 1))
done
[[ $(sha256sum ./*_home.png | cut -d ' ' -f 1 | sort -u | wc -l) == "$line" ]] || fail "themes look the same"
if tv logcat -d -s AndroidRuntime:E | grep -F "$LAUNCHER" >/dev/null; then fail "the launcher crashed"; fi

echo "== restore"
command tv restore || fail "restore"
[[ $(packages) == "$before" ]] || fail "packages differ after restore"
[[ $(packages -d) == "$before_off" ]] || fail "disabled apps differ after restore"
[[ $(services) == "$before_services" ]] || fail "accessibility settings differ after restore"
press KEYCODE_HOME
expect_front com.google.android.tvlauncher

adb -s "$serial" emu kill
wait
