activity=$LAUNCHER/.HomeActivity
listener=$LAUNCHER/$LAUNCHER.MediaAccess
dream=$LAUNCHER/$LAUNCHER.ClockDream
remote_keys=$LAUNCHER/$LAUNCHER.RemoteKeys

device=
state=${XDG_STATE_HOME:-$HOME/.local/state}/tcl-tv
mkdir -p "$state/apks"
touch "$state/disabled"

mapfile -t allowed < <(printf %s "$ALLOW")
mapfile -t blocked < <(printf %s "$DISABLE")
mapfile -t stock < <(printf %s "$STOCK_HOME")

die() {
  echo "tv: $*" >&2
  exit 1
}

tv() {
  adb -s "$device" shell "$@" </dev/null | tr -d '\r'
}

matches() {
  adb connect "$1" >/dev/null || true
  [[ $(adb -s "$1" shell getprop ro.product.name </dev/null 2>/dev/null) == "$PRODUCT" ]]
}

connect() {
  local candidate
  if [[ -n ${TV_HOST:-} ]]; then
    device=$TV_HOST:5555
    if matches "$device"; then return; fi
  else
    adb start-server 2>/dev/null
    for _ in {1..10}; do
      while read -r candidate; do
        device=$candidate
        if matches "$device"; then return; fi
      done < <(adb mdns services | sed -n 's/.*_adb\._tcp[[:space:]]*//p')
      sleep 1
    done
  fi
  die "no $PRODUCT found; turn on USB debugging on the TV, accept this computer, or set TV_HOST"
}

read_packages() {
  installed=$(tv pm list packages | sed 's/^package://')
  off=$(tv pm list packages -d | sed 's/^package://')
  user=$(tv pm list packages -3 | sed 's/^package://')
  system=$(tv pm list packages -s | sed 's/^package://' | sort)
  [[ -n $installed && -n $system ]] || die "could not list packages"
}

is_installed() { grep -qxF "$1" <<<"$installed"; }
is_off() { grep -qxF "$1" <<<"$off"; }
unlisted() {
  grep -vxF -f <(printf '%s\n' "${allowed[@]}" "$LAUNCHER") <<<"$user" || true
}

is_ours() { grep -qxF "$1" "$state/disabled"; }

disable() {
  tv pm disable-user --user 0 "$1" | grep -q 'disabled-user' || die "could not disable $1"
  is_ours "$1" || echo "$1" >>"$state/disabled"
  echo "disabled $1"
}

enable() {
  tv pm enable --user 0 "$1" | grep -q 'enabled' || die "could not enable $1"
  sed -i "/^${1//./\\.}\$/d" "$state/disabled"
  echo "enabled $1"
}

save_apks() {
  local dir=$state/apks/$1 path
  local -a paths
  mapfile -t paths < <(tv pm path "$1" | sed 's/^package://')
  [[ -n ${paths[0]:-} ]] || die "no installer found for $1"
  rm -rf "$dir.new"
  mkdir -p "$dir.new"
  for path in "${paths[@]}"; do
    adb -s "$device" pull -q "$path" "$dir.new/" </dev/null || die "could not back up $1"
  done
  rm -rf "$dir"
  mv "$dir.new" "$dir"
}

current_home() {
  tv cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -n 1
}

launcher_id() {
  sha256sum "$APK" | cut -d' ' -f1
}

install_launcher() {
  local key=$state/launcher.p12 signed
  if is_installed "$LAUNCHER" && [[ $(cat "$state/launcher" 2>/dev/null) == "$(launcher_id)" ]]; then
    return
  fi
  if [[ ! -f $key ]]; then
    (umask 077 && keytool -genkeypair -keystore "$key" -storepass android -alias tv \
      -keyalg RSA -keysize 2048 -validity 10000 -dname CN=tv-home 2>/dev/null)
  fi
  signed=$(mktemp --suffix=.apk)
  apksigner sign --ks "$key" --ks-pass pass:android --v4-signing-enabled false --out "$signed" "$APK"
  adb -s "$device" install -r "$signed" </dev/null || die "launcher install failed"
  rm -f "$signed"
  tv cmd notification allow_listener "$listener"
  launcher_id >"$state/launcher"
  echo "installed launcher"
}

home_role() {
  tv cmd role get-role-holders android.app.role.HOME
}

# Stock home screens outrank the chosen one until they are disabled.
take_home() {
  local p
  if [[ $(home_role) != "$LAUNCHER" ]]; then
    tv cmd package set-home-activity "$activity" >/dev/null
    [[ $(home_role) == "$LAUNCHER" ]] || die "the TV refused the new home screen; nothing was replaced"
  fi
  if tv dumpsys wifi | grep -F 'cname=com.google.android.tungsten.setupwraith' >/dev/null; then
    die "the setup wizard owns a saved Wi-Fi network; forget it and join again in Settings first"
  fi
  for p in "${stock[@]}"; do
    if is_installed "$p" && ! is_off "$p"; then disable "$p"; fi
  done
  tv input keyevent KEYCODE_HOME
  sleep 3
  if [[ $(current_home) != "$activity" ]] ||
    ! tv dumpsys activity activities | grep 'topResumedActivity' | grep -F "$LAUNCHER/" >/dev/null; then
    give_back_home
    die "the new home screen did not open; the stock one is back"
  fi
}

give_back_home() {
  local i p previous
  for ((i = ${#stock[@]} - 1; i >= 0; i--)); do
    p=${stock[i]}
    if is_ours "$p"; then enable "$p"; fi
  done
  if [[ $(home_role) == "$LAUNCHER" ]]; then
    previous=$(tv cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.HOME |
      grep -F "${stock[-1]}/" | tr -d ' ' | head -n 1)
    [[ -n $previous ]] || die "no stock home screen found"
    tv cmd package set-home-activity "$previous" >/dev/null
  fi
}

other_services() {
  tv settings get secure enabled_accessibility_services | tr ':' '\n' | grep -vxF -e null -e "$remote_keys" -e "$LAUNCHER/.RemoteKeys" | paste -sd : || true
}

remote_keys_run() {
  tv dumpsys accessibility | sed -n '/Bound services/,/Enabled services/p' | grep -F "label=tv home," >/dev/null
}

take_remote_keys() {
  local others
  if remote_keys_run; then return; fi
  # TCL blocks background starts unless this is allowed; other TVs lack it.
  tv cmd appops set "$LAUNCHER" AUTO_START allow >/dev/null 2>&1 || true
  give_back_remote_keys
  others=$(other_services)
  tv settings put secure enabled_accessibility_services "${others:+$others:}$remote_keys"
  tv settings put secure accessibility_enabled 1
  for _ in {1..10}; do
    if remote_keys_run; then return; fi
    sleep 1
  done
}

give_back_remote_keys() {
  local others
  others=$(other_services)
  if [[ -n $others ]]; then
    tv settings put secure enabled_accessibility_services "$others"
  else
    tv settings delete secure enabled_accessibility_services >/dev/null
    tv settings put secure accessibility_enabled 0
  fi
}

take_screensaver() {
  if [[ ! -f $state/screensaver ]]; then
    tv settings get secure screensaver_components >"$state/screensaver"
  fi
  tv settings put secure screensaver_components "$dream"
}

give_back_screensaver() {
  [[ -f $state/screensaver ]] || return 0
  if [[ $(cat "$state/screensaver") == null ]]; then
    tv settings delete secure screensaver_components >/dev/null
  else
    tv settings put secure screensaver_components "$(cat "$state/screensaver")"
  fi
  rm "$state/screensaver"
}

apply() {
  local p
  for p in "${blocked[@]}"; do
    if is_installed "$p" && ! is_off "$p"; then disable "$p"; fi
  done
  while read -r p; do
    [[ " ${blocked[*]} ${stock[*]} " == *" $p "* ]] || enable "$p"
  done < <(cat "$state/disabled")
  while read -r p; do
    [[ -n $p ]] || continue
    save_apks "$p"
    adb -s "$device" uninstall "$p" </dev/null >/dev/null || die "could not uninstall $p"
    echo "uninstalled $p"
  done < <(unlisted)
  install_launcher
  take_remote_keys
  if [[ $TAKE_HOME == true ]]; then
    take_home
  elif [[ $(current_home) == "$activity" ]]; then
    give_back_home
  fi
  if [[ $CLOCK_SCREENSAVER == true ]]; then take_screensaver; else give_back_screensaver; fi
  read_packages
  check
}

check() {
  local p drift=0
  report() {
    echo "$*"
    drift=1
  }
  for p in "${blocked[@]}"; do
    if is_installed "$p" && ! is_off "$p"; then report "enabled again: $p"; fi
  done
  while read -r p; do
    if [[ -n $p ]]; then report "not in the config: $p"; fi
  done < <(unlisted)
  if [[ -f $state/system ]]; then
    while read -r p; do report "new system app: $p"; done < <(comm -13 "$state/system" - <<<"$system")
  fi
  if ! is_installed "$LAUNCHER"; then
    report "launcher missing"
  elif [[ $(cat "$state/launcher" 2>/dev/null) != "$(launcher_id)" ]]; then
    report "launcher out of date"
  fi
  remote_keys_run || report "remote buttons are off"
  if [[ $TAKE_HOME == true ]]; then
    [[ $(current_home) == "$activity" ]] || report "home is $(current_home)"
    for p in "${stock[@]}"; do
      if is_installed "$p" && ! is_off "$p"; then report "enabled again: $p"; fi
    done
  fi
  if ((drift)); then return 1; fi
  echo "TV matches the config"
}

restore() {
  local p dir failed=0
  give_back_home
  give_back_screensaver
  give_back_remote_keys
  while read -r p; do enable "$p"; done < <(cat "$state/disabled")
  if is_installed "$LAUNCHER"; then
    adb -s "$device" uninstall "$LAUNCHER" </dev/null >/dev/null || die "could not remove the launcher"
    rm -f "$state/launcher"
    echo "removed launcher"
  fi
  for dir in "$state"/apks/*/; do
    [[ -d $dir ]] || continue
    p=$(basename "$dir")
    if is_installed "$p"; then continue; fi
    if timeout 60 adb -s "$device" install-multiple "$dir"*.apk </dev/null >/dev/null 2>&1; then
      echo "reinstalled $p"
    else
      echo "not reinstalled: $p; check the TV for a Play Protect prompt, or use the Play Store" >&2
      failed=1
    fi
  done
  return "$failed"
}

case ${1:-} in
  apply | check | restore)
    connect
    read_packages
    "$1"
    ;;
  accept)
    connect
    read_packages
    echo "$system" >"$state/system"
    ;;
  *) die "usage: tv apply|check|accept|restore" ;;
esac
